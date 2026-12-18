<?php
/**
 * Booking helpers shared by bookings/create and bookings/update.
 */

require_once __DIR__ . '/promos.php';

/**
 * Resolves the posted time slot to a slot_id. Accepts slot_id (int) or the
 * v1 value "6:00 AM" that plan.html sends. Returns [slot_id, "6:00 AM"].
 */
function resolve_slot(PDO $pdo, array $payload): array
{
    $rows = $pdo->query("SELECT slot_id, TRIM(TIME_FORMAT(start_time, '%l:%i %p')) AS value FROM time_slots")->fetchAll();
    $want = isset($payload['slot_id']) ? (string) clean_int($payload['slot_id'], 0) : null;
    $time = clean_str($payload['time'] ?? '', 20);
    foreach ($rows as $r) {
        if ($want !== null ? $want === (string) $r['slot_id'] : strcasecmp($time, $r['value']) === 0) {
            return [(int) $r['slot_id'], $r['value']];
        }
    }
    json_error('Invalid time slot.', 'invalid_slot', 422);
}

/** "2026-12-20" → same string, or a 422 for anything that is not a real date. */
function clean_date($value): string
{
    $date = clean_str($value, 10);
    $d = DateTime::createFromFormat('!Y-m-d', $date);
    if (!$d || $d->format('Y-m-d') !== $date) {
        json_error('Invalid date format.', 'invalid_date', 422);
    }
    return $date;
}

/**
 * Capacity check. MUST run inside a transaction.
 *
 * Locks the tour row (SELECT … FOR UPDATE), so two requests booking the same
 * tour are serialized: the second waits until the first commits, then sees
 * its guests in the SUM. Without the lock both could read "28 of 30 taken"
 * and both add 2 (a lost update / overbooking race).
 *
 * Returns the locked tour row (tour_id, name, image, price_per_guest, …).
 */
function lock_tour_capacity(PDO $pdo, int $tourId, string $date, int $slotId, int $guests, int $excludeBookingId = 0): array
{
    $t = $pdo->prepare('
        SELECT tour_id, name, image, price_per_guest, max_guests_per_slot
        FROM tours WHERE tour_id = ? AND is_active = 1
        FOR UPDATE
    ');
    $t->execute([$tourId]);
    $tour = $t->fetch();
    if (!$tour) {
        $pdo->rollBack();
        json_error('Tour not found.', 404);
    }

    $s = $pdo->prepare("
        SELECT COALESCE(SUM(adults + children), 0)
        FROM bookings
        WHERE tour_id = ? AND tour_date = ? AND slot_id = ?
          AND status <> 'cancelled' AND booking_id <> ?
    ");
    $s->execute([$tourId, $date, $slotId, $excludeBookingId]);
    $taken = (int) $s->fetchColumn();

    $left = (int) $tour['max_guests_per_slot'] - $taken;
    if ($guests > $left) {
        $pdo->rollBack();
        json_error(
            $left > 0 ? "Only $left spot(s) left for this time slot." : 'This time slot is fully booked.',
            'slot_full', 409
        );
    }
    return $tour;
}
