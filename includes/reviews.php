<?php
/**
 * Helpers for the review endpoints: photo files and the spot's live rating.
 *
 * Ratings are no longer stored on the spot (v1 kept rating/reviews_count
 * columns and updated them by hand; they drifted). The view v_spot_cards
 * computes them, so after any review change we simply read it back.
 */

const REVIEW_PHOTO_DIR = __DIR__ . '/../assets/images/reviews/';

/**
 * Saves the uploaded $_FILES['photo'] (JPG/PNG/WEBP, ≤ 5 MB) and returns
 * its relative URL, or null when no file was sent. Ends the request with a
 * JSON error for a bad upload.
 */
function save_review_photo(): ?string
{
    if (!isset($_FILES['photo']) || $_FILES['photo']['error'] === UPLOAD_ERR_NO_FILE) {
        return null;
    }
    $file = $_FILES['photo'];
    if ($file['error'] !== UPLOAD_ERR_OK) {
        json_error('Error uploading photo.', 400);
    }
    if ($file['size'] > 5 * 1024 * 1024) {
        json_error('Photo must be less than 5MB.', 400);
    }
    // MIME type from the file's bytes, never from the browser's claim
    $mime    = (new finfo(FILEINFO_MIME_TYPE))->file($file['tmp_name']);
    $allowed = ['image/jpeg' => 'jpg', 'image/png' => 'png', 'image/webp' => 'webp'];
    if (!isset($allowed[$mime])) {
        json_error('Photo must be a JPG, PNG, or WEBP image.', 400);
    }
    if (!is_dir(REVIEW_PHOTO_DIR)) {
        mkdir(REVIEW_PHOTO_DIR, 0755, true);
    }
    $name = 'rev_' . time() . '_' . bin2hex(random_bytes(4)) . '.' . $allowed[$mime];
    if (!move_uploaded_file($file['tmp_name'], REVIEW_PHOTO_DIR . $name)) {
        json_error('Failed to save uploaded photo.', 500);
    }
    return 'assets/images/reviews/' . $name;
}

/** Deletes a stored review photo (only files inside the reviews folder). */
function delete_review_photo(?string $url): void
{
    if ($url === null || strpos($url, 'assets/images/reviews/') !== 0) {
        return;
    }
    $path = REVIEW_PHOTO_DIR . basename($url);
    if (is_file($path)) {
        unlink($path);
    }
}

/** Live rating for the details page after a review change. */
function spot_rating(PDO $pdo, int $spotId): array
{
    $stmt = $pdo->prepare('SELECT avg_rating, review_count FROM v_spot_cards WHERE spot_id = ?');
    $stmt->execute([$spotId]);
    $r = $stmt->fetch();
    return [
        'new_rating'    => $r && $r['avg_rating'] !== null ? (float) $r['avg_rating'] : 0.0,
        'reviews_count' => $r ? (int) $r['review_count'] : 0,
    ];
}
