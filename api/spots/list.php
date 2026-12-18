<?php
/**
 * GET /api/spots/list.php
 *
 * Returns active tourist spots from the view v_spot_cards (ratings and review
 * counts are computed there, never stored). Response shape: see
 * includes/spots.php.
 *
 * Query parameters (all optional):
 *   category      — category name or slug (from the categories table)
 *   municipality  — municipality slug, e.g. "bolinao"
 *   district      — district number 1–6
 *   search        — FULLTEXT on name/short_desc/description, or municipality
 *                   name; terms under 3 characters fall back to LIKE
 *   sort          — popular (default) | rating | name
 */

require_once __DIR__ . '/../../includes/session.php';
require_once __DIR__ . '/../../includes/response.php';
require_once __DIR__ . '/../../includes/validation.php';
require_once __DIR__ . '/../../includes/db.php';
require_once __DIR__ . '/../../includes/spots.php';

$category     = clean_str($_GET['category'] ?? '', 50);
$municipality = clean_str($_GET['municipality'] ?? '', 80);
$district     = clean_int($_GET['district'] ?? 0, 0, 20);
$search       = clean_str($_GET['search'] ?? '', 100);
$sort         = clean_str($_GET['sort'] ?? 'popular', 20);

$where  = ['is_active = 1'];
$params = [];

if ($category !== '') {
    $where[]  = '(category_slug = ? OR category_name = ?)';
    $params[] = $category;
    $params[] = $category;
}
if ($municipality !== '') {
    if (!valid_slug($municipality)) json_error('Invalid municipality.', 'invalid_municipality', 422);
    $where[]  = 'municipality_slug = ?';
    $params[] = $municipality;
}
if ($district > 0) {
    $where[]  = 'district_no = ?';
    $params[] = $district;
}
if ($search !== '') {
    // Words of 3+ letters use the FULLTEXT index (prefix match: "hund*").
    // Boolean-mode operators are stripped so user input is only ever words.
    $words = array_filter(preg_split('/[^\p{L}\p{N}]+/u', $search), function ($w) {
        return mb_strlen($w) >= 3;
    });
    $like = '%' . $search . '%';
    if ($words) {
        $against  = implode(' ', array_map(function ($w) { return '+' . $w . '*'; }, $words));
        $where[]  = '(spot_id IN (SELECT spot_id FROM tourist_spots
                                   WHERE MATCH(name, short_desc, description) AGAINST (? IN BOOLEAN MODE))
                      OR municipality_name LIKE ?)';
        $params[] = $against;
        $params[] = $like;
    } else {
        $where[]  = '(name LIKE ? OR municipality_name LIKE ?)';
        $params[] = $like;
        $params[] = $like;
    }
}

$orders = [
    'popular' => 'review_count DESC, avg_rating DESC, name',
    'rating'  => 'avg_rating DESC, review_count DESC, name',
    'name'    => 'name',
];
$orderBy = $orders[$sort] ?? $orders['popular'];

$stmt = $pdo->prepare('SELECT * FROM v_spot_cards WHERE ' . implode(' AND ', $where) . ' ORDER BY ' . $orderBy);
$stmt->execute($params);

json_success(format_spots($pdo, $stmt->fetchAll()));
