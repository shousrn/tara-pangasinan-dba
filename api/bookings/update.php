<?php
/**
 * POST /api/bookings/update.php
 * Body: {
 *   "booking_id": 42,
 *   "adults": 2, "children": 1, "infants": 0,
 *   "contact_name": "Carlo Reyes",
 *   "contact_phone": "+63 917 234 5678",
 *   "requests": "Vegetarian meals please.",
 *   "date": "2026-12-20", "time": "8:00 AM"     (optional: reschedule)
 * }
 *
 * Edits an upcoming booking the user owns (404 otherwise) and recomputes the
 * total from the booking's own snapshots (unit_price, add-on price_charged)
 * and its promo, so a later change in tour prices does not touch it.
 * Capacity is re-checked under the tour lock. Rescheduling into the past is
 * blocked by trg_bookings_bu_status.
 */
require_once __DIR__ . '/../../includes/db.php';
require_once __DIR__ . '/../../includes/response.php';
require_once __DIR__ . '/../../includes/auth.php';
require_once __DIR__ . '/../../includes/validation.php';
require_once __DIR__ . '/../../includes/bookings.php';

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    json_error('Method not allowed.', 'method_not_allowed', 405);
}

$user_id = require_login();

$payload = read_json_body();
require_fields($payload, ['booking_id', 'adults', 'contact_name']);

$booking_id    = require_int($payload['booking_id'], 'booking_id');
$adults        = require_int($payload['adults'], 'adults', 1, 20);
$children      = require_int($payload['children'] ?? 0, 'children', 0, 20);
$infants       = require_int($payload['infants'] ?? 0, 'infants', 0, 20);
$contact_name  = clean_str($payload['contact_name'], 150);
$contact_phone = clean_str($payload['contact_phone'] ?? '', 30);
$requests      = clean_str($payload['requests'] ?? '', 1000);

if (mb_strlen($contact_name) < 2) {
    json_error('Name is too short.', 400);
}

$pdo->beginTransaction();

// Lock this booking row while we recompute it
$check = $pdo->prepare('
    SELECT booking_id, status, tour_id, slot_id, tour_date, unit_price, promo_code
    FROM bookings
    WHERE booking_id = ? AND user_id = ?
    FOR UPDATE
');
$check->execute([$booking_id, $user_id]);
$booking = $check->fetch();

if (!$booking) {
    $pdo->rollBack();
    json_error('Booking not found.', 404);
}
if ($booking['status'] !== 'upcoming') {
    $pdo->rollBack();
    json_error('Only upcoming bookings can be edited.', 'not_editable', 409);
}

$date    = isset($payload['date']) && $payload['date'] !== '' ? clean_date($payload['date']) : $booking['tour_date'];
$slot_id = (int) $booking['slot_id'];
if (!empty($payload['time']) || !empty($payload['slot_id'])) {
    [$slot_id] = resolve_slot($pdo, $payload);
}

lock_tour_capacity($pdo, (int) $booking['tour_id'], $date, $slot_id, $adults + $children, $booking_id);

$a_stmt = $pdo->prepare('SELECT price_charged FROM booking_addons WHERE booking_id = ?');
$a_stmt->execute([$booking_id]);
$addon_prices = $a_stmt->fetchAll(PDO::FETCH_COLUMN);

// The promo the booking was made with (even if it has expired since)
$promo_row = null;
if ($booking['promo_code'] !== null) {
    $p_stmt = $pdo->prepare('SELECT code, discount_type, value FROM promos WHERE code = ?');
    $p_stmt->execute([$booking['promo_code']]);
    $promo_row = $p_stmt->fetch() ?: null;
}

$price = booking_price((float) $booking['unit_price'], $addon_prices, $adults + $children, $promo_row);

$pdo->prepare('
    UPDATE bookings
    SET tour_date = ?, slot_id = ?,
        adults = ?, children = ?, infants = ?,
        discount = ?, total = ?,
        contact_name = ?, contact_phone = ?, special_requests = ?
    WHERE booking_id = ?
')->execute([
    $date, $slot_id,
    $adults, $children, $infants,
    $price['discount'], $price['total'],
    $contact_name, $contact_phone, $requests !== '' ? $requests : null,
    $booking_id,
]);

$pdo->commit();

json_success([
    'booking_id' => $booking_id,
    'total'      => $price['total'],
], 'Booking updated successfully.');
