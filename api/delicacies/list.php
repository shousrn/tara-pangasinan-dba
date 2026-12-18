<?php
/**
 * GET /api/delicacies/list.php?municipality=dagupan-city&district=4
 *
 * Local delicacies with the town they come from. Both filters optional.
 */
require_once __DIR__ . '/../../includes/session.php';
require_once __DIR__ . '/../../includes/response.php';
require_once __DIR__ . '/../../includes/validation.php';
require_once __DIR__ . '/../../includes/db.php';
require_once __DIR__ . '/../../includes/locations.php';

$municipality = clean_str($_GET['municipality'] ?? '', 80);
$district     = clean_int($_GET['district'] ?? 0, 0, 20);

$where  = [];
$params = [];
if ($municipality !== '') {
    if (!valid_slug($municipality)) json_error('Invalid municipality.', 'invalid_municipality', 422);
    $where[]  = 'm.slug = ?';
    $params[] = $municipality;
}
if ($district > 0) {
    $where[]  = 'm.district_id IN (SELECT district_id FROM districts WHERE district_no = ?)';
    $params[] = $district;
}

$stmt = $pdo->prepare(DELICACY_SELECT
    . ($where ? ' WHERE ' . implode(' AND ', $where) : '')
    . ' ORDER BY d.name');
$stmt->execute($params);

json_success(array_map('format_delicacy', $stmt->fetchAll()));
