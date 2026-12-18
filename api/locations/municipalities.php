<?php
/**
 * GET /api/locations/municipalities.php?district=1&search=bol&sort=name
 *
 * Municipality cards from v_municipality_directory (latest census
 * population, density and content counts are computed in the view).
 *   district — district number (optional)
 *   search   — substring of the name (optional)
 *   sort     — district (default: district, then name) | name | population
 */
require_once __DIR__ . '/../../includes/session.php';
require_once __DIR__ . '/../../includes/response.php';
require_once __DIR__ . '/../../includes/validation.php';
require_once __DIR__ . '/../../includes/db.php';
require_once __DIR__ . '/../../includes/locations.php';

$district = clean_int($_GET['district'] ?? 0, 0, 20);
$search   = clean_str($_GET['search'] ?? '', 100);
$sort     = clean_str($_GET['sort'] ?? 'district', 20);

$where  = [];
$params = [];
if ($district > 0) {
    $where[]  = 'district_no = ?';
    $params[] = $district;
}
if ($search !== '') {
    $where[]  = 'name LIKE ?';
    $params[] = '%' . $search . '%';
}

$orders = [
    'district'   => 'district_no, name',
    'name'       => 'name',
    'population' => 'population DESC, name',
];

$sql = 'SELECT * FROM v_municipality_directory'
     . ($where ? ' WHERE ' . implode(' AND ', $where) : '')
     . ' ORDER BY ' . ($orders[$sort] ?? $orders['district']);
$stmt = $pdo->prepare($sql);
$stmt->execute($params);

json_success(array_map('format_municipality', $stmt->fetchAll()));
