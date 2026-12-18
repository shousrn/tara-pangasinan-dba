<?php
/**
 * GET /api/spots/nearby.php?id=<slug>&km=30
 *
 * Active spots within km (default 30, max 200) of the given spot, nearest
 * first. Distance comes from the stored procedure sp_nearby_spots
 * (haversine in fn_distance_km); each item has the usual spot shape plus
 * distance_km.
 * Error codes: invalid_id (422) | not_found (404) | invalid_request (422)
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
$km = filter_var($_GET['km'] ?? 30, FILTER_VALIDATE_FLOAT);
if ($km === false) {
    json_error('km must be a number.', 'invalid_request', 422);
}

// The procedure validates the radius (50422) and the slug (50404); both
// surface through includes/db_errors.php as 422 / 404.
$stmt = $pdo->prepare('CALL sp_nearby_spots(?, ?)');
$stmt->execute([$slug, $km]);
$near = $stmt->fetchAll();
$stmt->closeCursor();   // a CALL leaves a second (status) result set behind

if (!$near) {
    json_success([]);
}

// The procedure returns slug + distance; the full cards come from the view.
$distance = array_column($near, 'distance_km', 'slug');
$in   = implode(',', array_fill(0, count($distance), '?'));
$stmt = $pdo->prepare("SELECT * FROM v_spot_cards WHERE slug IN ($in)");
$stmt->execute(array_keys($distance));
$rows = $stmt->fetchAll();
foreach ($rows as &$r) {
    $r['distance_km'] = $distance[$r['slug']];
}
unset($r);
usort($rows, function ($a, $b) {
    return [(float) $a['distance_km'], $a['name']] <=> [(float) $b['distance_km'], $b['name']];
});

json_success(format_spots($pdo, $rows, ['distance_km']));
