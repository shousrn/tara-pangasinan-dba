<?php
/**
 * POST /api/reviews/update.php   (multipart)
 * Body: review_id=14, rating=4, body=..., photo=<file, optional>, remove_photo=1 (optional)
 *
 * Updates a review owned by the current user (404 otherwise, to avoid ID
 * enumeration). Old/new photo files are only deleted once the database
 * change has succeeded, so a failed update never loses a photo.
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

$payload = $_POST;
require_fields($payload, ['review_id', 'rating', 'body']);

$review_id    = require_int($payload['review_id'], 'review_id');
$rating       = require_int($payload['rating'], 'rating', 1, 5);
$body         = clean_str($payload['body'], 2000);
$remove_photo = ($payload['remove_photo'] ?? '') === '1';

$body_len = mb_strlen($body);
if ($body_len < 10) {
    json_error('Review must be at least 10 characters.', 400);
}
if ($body_len > 1000) {
    json_error('Review cannot exceed 1000 characters.', 400);
}

// ── Verify ownership ─────────────────────────────────────────
$check = $pdo->prepare('SELECT spot_id, photo_url FROM reviews WHERE review_id = ? AND user_id = ?');
$check->execute([$review_id, $user_id]);
$row = $check->fetch();
if (!$row) {
    json_error('Review not found.', 404);
}
$old_photo = $row['photo_url'];

$uploaded  = $remove_photo ? null : save_review_photo();
$new_photo = $remove_photo ? null : ($uploaded ?? $old_photo);

try {
    $upd = $pdo->prepare('
        UPDATE reviews
        SET rating = ?, body = ?, photo_url = ?, updated_at = NOW()
        WHERE review_id = ? AND user_id = ?
    ');
    $upd->execute([$rating, $body, $new_photo, $review_id, $user_id]);
} catch (PDOException $e) {
    delete_review_photo($uploaded);
    json_db_error($e);
}

if ($old_photo !== null && $old_photo !== $new_photo) {
    delete_review_photo($old_photo);
}

json_success(['review_id' => $review_id] + spot_rating($pdo, (int) $row['spot_id']), 'Review updated.');
