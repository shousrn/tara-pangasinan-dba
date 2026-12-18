<?php
/**
 * GET /api/spots/get.php?id=<slug>
 *
 * Returns one active tourist spot (same shape as list.php items).
 * Error codes: invalid_id (422) | not_found (404)
 */

require_once __DIR__ . '/../../includes/session.php';
require_once __DIR__ . '/../../includes/response.php';
require_once __DIR__ . '/../../includes/validation.php';
require_once __DIR__ . '/../../includes/db.php';
require_once __DIR__ . '/../../includes/spots.php';

$slug = clean_str($_GET['id'] ?? '', 80);
if ($slug === '' || !valid_slug($slug)) {
    json_error('A valid spot id is required.', 'invalid_id', 422);
}

$stmt = $pdo->prepare('SELECT * FROM v_spot_cards WHERE slug = ? AND is_active = 1');
$stmt->execute([$slug]);
$rows = $stmt->fetchAll();

if (!$rows) {
    json_error('Destination not found.', 'not_found', 404);
}

json_success(format_spots($pdo, $rows)[0]);
