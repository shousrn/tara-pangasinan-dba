<?php
/**
 * POST /api/bookings/create.php
 *
 * Body:
 * {
 *   "tour_id":   "hundred-islands",          (tour slug)
 *   "date":      "2026-07-15",
 *   "time":      "8:00 AM",                  (or "slot_id": 2)
 *   "adults":    2,
 *   "children":  1,
 *   "infants":   0,
 *   "addon_ids": ["snorkel", "lunch"],       (add-on codes)
 *   "promo_code": "TARA10" | null,
 *   "name":      "Carlo Reyes",
 *   "email":     "carlo@example.com",
 *   "phone":     "+63 917 234 5678",
 *   "requests":  "Vegetarian meals please."
 * }
 *
 * Guests may book without logging in (user_id NULL). Prices are always
 * recomputed from the database (includes/promos.php); client totals are
 * ignored. One transaction: lock tour → capacity check → insert booking →
 * insert add-ons. "At least one day ahead" is enforced by the trigger
 * trg_bookings_bi_validate (SIGNAL → 422 via db_errors.php).
 */
require_once __DIR__ . '/../../includes/db.php';
require_once __DIR__ . '/../../includes/response.php';
require_once __DIR__ . '/../../includes/session.php';
require_once __DIR__ . '/../../includes/validation.php';
require_once __DIR__ . '/../../includes/bookings.php';

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    json_error('Method not allowed.', 'method_not_allowed', 405);
}

$payload = read_json_body();
require_fields($payload, ['tour_id', 'date', 'adults', 'name', 'email']);

$tour_slug = clean_str($payload['tour_id'], 80);
$date      = clean_date($payload['date']);
$adults    = require_int($payload['adults'], 'adults', 1, 20);
$children  = require_int($payload['children'] ?? 0, 'children', 0, 20);
$infants   = require_int($payload['infants'] ?? 0, 'infants', 0, 20);
$addon_ids = is_array($payload['addon_ids'] ?? null) ? $payload['addon_ids'] : [];
$promo     = strtoupper(clean_str($payload['promo_code'] ?? '', 40));
$name      = clean_str($payload['name'], 150);
$email     = strtolower(clean_str($payload['email'], 255));
$phone     = clean_str($payload['phone'] ?? '', 30);
$requests  = clean_str($payload['requests'] ?? '', 1000);
$user_id   = current_user_id();   // NULL for guest bookings

if (!valid_slug($tour_slug))  json_error('Invalid tour.', 400);
if (!valid_email($email))     json_error('Invalid email address.', 400);
if (mb_strlen($name) < 2)     json_error('Name is too short.', 400);

[$slot_id, $time_label] = resolve_slot($pdo, $payload);

// ── Slug → tour_id ───────────────────────────────────────────
$t = $pdo->prepare('SELECT tour_id FROM tours WHERE slug = ? AND is_active = 1');
$t->execute([$tour_slug]);
$tour_id = $t->fetchColumn();
if ($tour_id === false) {
    json_error('Tour not found.', 404);
}

// ── Add-on codes → rows (unknown or retired codes are rejected) ──
$codes = array_values(array_unique(array_filter(array_map(function ($c) {
    return clean_str($c, 40);
}, $addon_ids), 'valid_slug')));
$addons = [];
if ($codes) {
    $in = implode(',', array_fill(0, count($codes), '?'));
    $a  = $pdo->prepare("SELECT addon_id, price FROM addons WHERE code IN ($in) AND is_active = 1");
    $a->execute($codes);
    $addons = $a->fetchAll();
    if (count($addons) !== count($codes) || count($codes) !== count($addon_ids)) {
        json_error('One of the selected add-ons is not available.', 'invalid_addon', 422);
    }
}

// ── Promo (must still be valid at booking time) ──────────────
$promo_row = null;
if ($promo !== '') {
    $promo_row = find_promo($pdo, $promo);
    if (!$promo_row) {
        json_error('Promo code not found or expired.', 'invalid_promo', 422);
    }
}

$guests    = $adults + $children;   // infants ride free
$reference = 'TPG-' . strtoupper(bin2hex(random_bytes(3)));   // CHAR(10), e.g. TPG-3F9A1C

$pdo->beginTransaction();

$tour  = lock_tour_capacity($pdo, (int) $tour_id, $date, $slot_id, $guests);
$price = booking_price((float) $tour['price_per_guest'], array_column($addons, 'price'), $guests, $promo_row);

$ins = $pdo->prepare("
    INSERT INTO bookings (
        reference, user_id, tour_id, slot_id, tour_date,
        adults, children, infants, unit_price,
        promo_code, discount, total, status,
        contact_name, contact_email, contact_phone, special_requests, booked_at
    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'upcoming', ?, ?, ?, ?, NOW())
");
$ins->execute([
    $reference, $user_id, $tour_id, $slot_id, $date,
    $adults, $children, $infants, $tour['price_per_guest'],
    $promo_row['code'] ?? null, $price['discount'], $price['total'],
    $name, $email, $phone, $requests !== '' ? $requests : null,
]);
$booking_id = (int) $pdo->lastInsertId();

// Add-on prices are snapshotted per guest, like unit_price.
$ba = $pdo->prepare('INSERT INTO booking_addons (booking_id, addon_id, price_charged) VALUES (?, ?, ?)');
foreach ($addons as $a) {
    $ba->execute([$booking_id, $a['addon_id'], $a['price']]);
}

$pdo->commit();

// API field is `ref` (plan.html expects it); the column is `reference`.
json_success([
    'ref'        => $reference,
    'booking_id' => $booking_id,
    'tour_name'  => $tour['name'],
    'tour_image' => $tour['image'],
    'tour_date'  => $date,
    'tour_time'  => $time_label,
    'guests'     => $guests,
    'subtotal'   => $price['subtotal'],
    'discount'   => $price['discount'],
    'total'      => $price['total'],
    'email'      => $email,
], 'Booking confirmed.');
