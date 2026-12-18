<?php
/**
 * GET /api/festivals/list.php?month=5&municipality=dagupan-city
 *
 * Festival calendar from v_festival_calendar, in calendar order (festivals
 * with no fixed month last).
 *   month        — 1–12: festivals running in that month, including ranges
 *                  that wrap the new year (e.g. December – January)
 *   municipality — town slug
 */
require_once __DIR__ . '/../../includes/session.php';
require_once __DIR__ . '/../../includes/response.php';
require_once __DIR__ . '/../../includes/validation.php';
require_once __DIR__ . '/../../includes/db.php';
require_once __DIR__ . '/../../includes/locations.php';

$month        = clean_int($_GET['month'] ?? 0, 0, 12);
$municipality = clean_str($_GET['municipality'] ?? '', 80);

$where  = [];
$params = [];
if ($month > 0) {
    $where[] = '(CASE
                   WHEN month_start IS NULL THEN 0
                   WHEN COALESCE(month_end, month_start) >= month_start
                        THEN ? BETWEEN month_start AND COALESCE(month_end, month_start)
                   ELSE ? >= month_start OR ? <= month_end
                 END)';
    array_push($params, $month, $month, $month);
}
if ($municipality !== '') {
    if (!valid_slug($municipality)) json_error('Invalid municipality.', 'invalid_municipality', 422);
    $where[]  = 'municipality_slug = ?';
    $params[] = $municipality;
}

$stmt = $pdo->prepare('SELECT * FROM v_festival_calendar'
    . ($where ? ' WHERE ' . implode(' AND ', $where) : '')
    . ' ORDER BY month_start IS NULL, month_start, fixed_day, name');
$stmt->execute($params);

json_success(array_map('format_festival', $stmt->fetchAll()));
