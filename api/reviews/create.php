<?php
/**
 * POST /api/reviews/create.php   (multipart: Api.post sends FormData)
 * Body: spot_id=hundred-islands, rating=5, body=..., photo=<file, optional>
 *
 * Requires login. One review per user per spot (uq_reviews_user_spot → 409).
 * The spot's rating is not updated here: v_spot_cards computes it, and the
 * response reads the new value back from that view.
 */
require_once __DIR__ . '/../../includes/db.php';
require_once __DIR__ . '/../../includes/response.php';
require_once __DIR__ . '/../../includes/auth.php';
require_once __DIR__ . '/../../includes/validation.php';
require_once __DIR__ . '/../../includes/reviews.php';

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    json_error('Method not allowed.', 'method_not_allowed', 405);
}

$user_id = require_login(); // 401 if not authenticated

$payload = $_POST;
require_fields($payload, ['spot_id', 'rating', 'body']);

$slug   = clean_str($payload['spot_id'], 80);
$rating = require_int($payload['rating'], 'rating', 1, 5);
$body   = clean_str($payload['body'], 2000);

// ── Validation (chk_reviews_body_length enforces 10–1000 too) ──
if (!valid_slug($slug)) {
    json_error('Invalid spot_id.', 400);
}
$body_len = mb_strlen($body);
if ($body_len < 10) {
    json_error('Review must be at least 10 characters.', 400);
}
if ($body_len > 1000) {
    json_error('Review cannot exceed 1000 characters.', 400);
}

// ── Slug → spot_id (hidden spots are also blocked by trg_reviews_bi_active_spot)
$find = $pdo->prepare('SELECT spot_id FROM tourist_spots WHERE slug = ? AND is_active = 1');
$find->execute([$slug]);
$spot_id = $find->fetchColumn();
if ($spot_id === false) {
    json_error('Spot not found.', 404);
}
$spot_id = (int) $spot_id;

// ── Friendly duplicate check (the UNIQUE key is the real guarantee) ──
$dup = $pdo->prepare('SELECT 1 FROM reviews WHERE user_id = ? AND spot_id = ?');
$dup->execute([$user_id, $spot_id]);
if ($dup->fetchColumn()) {
    json_error('You have already reviewed this spot.', 409);
}

$photo_url = save_review_photo();

try {
    $ins = $pdo->prepare('
        INSERT INTO reviews (user_id, spot_id, rating, body, photo_url, created_at)
        VALUES (?, ?, ?, ?, ?, NOW())
    ');
    $ins->execute([$user_id, $spot_id, $rating, $body, $photo_url]);
    $review_id = (int) $pdo->lastInsertId();
} catch (PDOException $e) {
    delete_review_photo($photo_url);   // the row was not stored, so neither is the file
    if ((int) ($e->errorInfo[1] ?? 0) === 1062) {   // lost a race with a double submit
        json_error('You have already reviewed this spot.', 409);
    }
    json_db_error($e);
}

json_success(['review_id' => $review_id] + spot_rating($pdo, $spot_id), 'Review posted successfully.');
