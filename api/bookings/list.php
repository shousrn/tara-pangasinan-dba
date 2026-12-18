<?php
/**
 * GET /api/bookings/list.php
 *
 * The current user's bookings, newest first, from the view v_booking_details
 * (booking + tour + municipality + time slot in one place), with add-ons.
 * Keys kept from v1: id, ref, tour_id (slug), tour_time ("8:00 AM"), name,
 * email, phone, requests, created_at, tour_location, addons[].
 * Also spot_slug (the tour's first stop in tour_spots; NULL for festival and
 * food tours, which visit no spot) and town_slug (the tour's municipality),
 * so the Profile page can link a booking to its spot or its town.
 */
require_once __DIR__ . '/../../includes/db.php';
require_once __DIR__ . '/../../includes/response.php';
require_once __DIR__ . '/../../includes/auth.php';

$user_id = require_login();

$b_stmt = $pdo->prepare("
    SELECT
        booking_id        AS id,
        reference         AS ref,
        tour_slug         AS tour_id,
        tour_date,
        TRIM(slot_time_label) AS tour_time,
        slot_id, slot_label,
        adults, children, infants,
        unit_price, promo_code, discount, total, status,
        contact_name      AS name,
        contact_email     AS email,
        contact_phone     AS phone,
        special_requests  AS requests,
        booked_at         AS created_at,
        cancelled_at,
        tour_name, tour_image,
        tour_municipality AS tour_location,
        (SELECT s.slug
           FROM tours t
           JOIN tour_spots tsp   ON tsp.tour_id = t.tour_id
           JOIN tourist_spots s  ON s.spot_id   = tsp.spot_id
          WHERE t.slug = v.tour_slug
          ORDER BY tsp.stop_order
          LIMIT 1)        AS spot_slug,
        (SELECT m.slug
           FROM tours t
           JOIN municipalities m ON m.municipality_id = t.municipality_id
          WHERE t.slug = v.tour_slug) AS town_slug
    FROM v_booking_details v
    WHERE user_id = ?
    ORDER BY booked_at DESC, booking_id DESC
");
$b_stmt->execute([$user_id]);
$bookings = $b_stmt->fetchAll();

if (!$bookings) {
    json_success(['bookings' => []]);
}

// Add-ons for all bookings in one query (no N+1)
$ids = array_map('intval', array_column($bookings, 'id'));
$in  = implode(',', array_fill(0, count($ids), '?'));
$a_stmt = $pdo->prepare("
    SELECT ba.booking_id, a.code AS addon_id, a.name, ba.price_charged AS price
    FROM booking_addons ba
    JOIN addons a ON a.addon_id = ba.addon_id
    WHERE ba.booking_id IN ($in)
    ORDER BY ba.booking_id, a.name
");
$a_stmt->execute($ids);
$addons_by_booking = [];
foreach ($a_stmt->fetchAll() as $a) {
    $a['booking_id'] = (int) $a['booking_id'];
    $a['price']      = (int) $a['price'];
    $addons_by_booking[$a['booking_id']][] = $a;
}

foreach ($bookings as &$b) {
    foreach (['id', 'slot_id', 'adults', 'children', 'infants'] as $k) $b[$k] = (int) $b[$k];
    foreach (['unit_price', 'discount', 'total'] as $k) $b[$k] = (int) $b[$k];
    $b['addons'] = $addons_by_booking[$b['id']] ?? [];
}
unset($b);

json_success(['bookings' => $bookings]);
