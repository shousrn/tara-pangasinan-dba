<?php
/**
 * POST /api/bookings/delete.php
 * Body: { "booking_id": 42 }
 *
 * Permanently deletes a booking.
 * User can only delete their own bookings, and only if they are cancelled.
 */
require_once __DIR__ . '/../../includes/db.php';
require_once __DIR__ . '/../../includes/response.php';
require_once __DIR__ . '/../../includes/auth.php';
require_once __DIR__ . '/../../includes/validation.php';

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    json_error('Method not allowed.', 'method_not_allowed', 405);
}

require_login();

$payload = read_json_body();
require_fields($payload, ['booking_id']);

$booking_id = require_int($payload['booking_id'], 'booking_id');
$user_id    = $_SESSION['user_id'];

// Confirm booking belongs to this user
$check = $pdo->prepare("
    SELECT status FROM bookings
    WHERE booking_id = ? AND user_id = ?
");
$check->execute([$booking_id, $user_id]);
$row = $check->fetch();

if (!$row) {
    json_error('Booking not found.', 404);
}
if ($row['status'] !== 'cancelled') {
    json_error('Only cancelled bookings can be permanently deleted.', 'not_cancelled', 409);
}

// booking_addons rows go with it: fk_booking_addons_booking is ON DELETE
// CASCADE. trg_bookings_ad_audit keeps a copy of the deleted row.
$pdo->prepare("DELETE FROM bookings WHERE booking_id = ? AND user_id = ? AND status = 'cancelled'")
    ->execute([$booking_id, $user_id]);

json_success(['booking_id' => $booking_id], 'Booking permanently deleted.');
