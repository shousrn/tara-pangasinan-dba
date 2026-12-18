<?php
/**
 * POST /api/bookings/cancel.php
 * Body: { "booking_id": 42 }
 *
 * Cancels through the stored procedure sp_cancel_booking, which owns the
 * rules: only the owner's upcoming bookings, atomically, stamping
 * cancelled_at. Its SIGNALs map to HTTP via includes/db_errors.php:
 *   50404 → 404 not found (also for someone else's booking: no enumeration)
 *   50409 → 409 already cancelled / already completed
 */
require_once __DIR__ . '/../../includes/db.php';
require_once __DIR__ . '/../../includes/response.php';
require_once __DIR__ . '/../../includes/auth.php';
require_once __DIR__ . '/../../includes/validation.php';

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    json_error('Method not allowed.', 'method_not_allowed', 405);
}

$user_id = require_login();

$payload = read_json_body();
require_fields($payload, ['booking_id']);
$booking_id = require_int($payload['booking_id'], 'booking_id');

$stmt = $pdo->prepare('CALL sp_cancel_booking(?, ?)');
$stmt->execute([$booking_id, $user_id]);
$stmt->closeCursor();

json_success(['booking_id' => $booking_id], 'Booking cancelled.');
