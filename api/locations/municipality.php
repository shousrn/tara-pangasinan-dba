<?php
/**
 * GET /api/locations/municipality.php?slug=bolinao
 *
 * Everything for one town page: the profile (v_municipality_directory),
 * its active tourist spots (v_spot_cards), delicacies, festivals
 * (v_festival_calendar), things to do (v_municipality_activities) and the
 * tours that start there (v_tour_cards). Empty lists for towns without
 * content yet.
 * Error codes: invalid_slug (422) | not_found (404)
 */
require_once __DIR__ . '/../../includes/session.php';
require_once __DIR__ . '/../../includes/response.php';
require_once __DIR__ . '/../../includes/validation.php';
require_once __DIR__ . '/../../includes/db.php';
require_once __DIR__ . '/../../includes/spots.php';
require_once __DIR__ . '/../../includes/locations.php';

$slug = clean_str($_GET['slug'] ?? '', 80);
if (!valid_slug($slug)) {
    json_error('A valid municipality slug is required.', 'invalid_slug', 422);
}

$m = $pdo->prepare('SELECT * FROM v_municipality_directory WHERE slug = ?');
$m->execute([$slug]);
$town = $m->fetch();
if (!$town) {
    json_error('Municipality not found.', 'not_found', 404);
}

$s = $pdo->prepare('SELECT * FROM v_spot_cards WHERE municipality_slug = ? AND is_active = 1 ORDER BY review_count DESC, name');
$s->execute([$slug]);

$d = $pdo->prepare(DELICACY_SELECT . ' WHERE m.slug = ? ORDER BY d.name');
$d->execute([$slug]);

$f = $pdo->prepare('SELECT * FROM v_festival_calendar WHERE municipality_slug = ? ORDER BY month_start IS NULL, month_start, name');
$f->execute([$slug]);

// One row per (activity, source); group into activity → where you can do it.
$a = $pdo->prepare('
    SELECT activity_slug, activity_name, source_type, source_slug, source_name
    FROM v_municipality_activities
    WHERE municipality_slug = ?
    ORDER BY activity_name, source_type, source_name
');
$a->execute([$slug]);
$activities = [];
foreach ($a->fetchAll() as $row) {
    $key = $row['activity_slug'];
    if (!isset($activities[$key])) {
        $activities[$key] = ['slug' => $key, 'name' => $row['activity_name'], 'where' => []];
    }
    $activities[$key]['where'][] = ['type' => $row['source_type'], 'id' => $row['source_slug'], 'name' => $row['source_name']];
}

$t = $pdo->prepare('SELECT slug, name, image, price_per_guest FROM v_tour_cards WHERE municipality_slug = ? AND is_active = 1 ORDER BY name');
$t->execute([$slug]);
$tours = array_map(function ($r) {
    return ['id' => $r['slug'], 'name' => $r['name'], 'image' => $r['image'], 'price' => (int) $r['price_per_guest']];
}, $t->fetchAll());

json_success([
    'municipality' => format_municipality($town),
    'spots'        => format_spots($pdo, $s->fetchAll()),
    'delicacies'   => array_map('format_delicacy', $d->fetchAll()),
    'festivals'    => array_map('format_festival', $f->fetchAll()),
    'activities'   => array_values($activities),
    'tours'        => $tours,
]);
