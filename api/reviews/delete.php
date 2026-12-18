<?php
/**
 * POST /api/reviews/delete.php
 * Body: { "review_id": 14 }
 *
 * Deletes a review owned by the current user (404 otherwise). The audit
 * trigger trg_reviews_ad_audit records the deleted row. The photo file is
 * removed only after the row is gone.
 */
require_once __DIR__ . '/../../includes/db.php';
require_once __DIR__ . '/../../includes/response.php';
require_once __DIR__ . '/../../includes/auth.php';
require_once __DIR__ . '/../../includes/validation.php';
require_once __DIR__ . '/../../includes/reviews.php';

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    json_error('Method not allowed.', 'method_not_allowed', 405);
}

$user_id = require_login();

$payload = read_json_body();
require_fields($payload, ['review_id']);
$review_id = require_int($payload['review_id'], 'review_id');

$check = $pdo->prepare('SELECT spot_id, photo_url FROM reviews WHERE review_id = ? AND user_id = ?');
$check->execute([$review_id, $user_id]);
$row = $check->fetch();
if (!$row) {
    json_error('Review not found.', 404);
}

$pdo->prepare('DELETE FROM reviews WHERE review_id = ? AND user_id = ?')->execute([$review_id, $user_id]);
delete_review_photo($row['photo_url']);

json_success(['review_id' => $review_id] + spot_rating($pdo, (int) $row['spot_id']), 'Review deleted.');
