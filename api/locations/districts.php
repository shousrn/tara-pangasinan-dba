<?php
/**
 * GET /api/locations/districts.php
 *
 * The province and its six congressional districts with totals, from the
 * view v_district_summary (sums over the municipalities; nothing stored).
 *
 * { province: {name, region, description, capital{slug,name}, totals{…}},
 *   districts: [ {no, name, description, municipality_count, city_count,
 *                 population, land_area_km2, barangays, spot_count,
 *                 delicacy_count, festival_count, avg_rating, review_count} ] }
 */
require_once __DIR__ . '/../../includes/session.php';
require_once __DIR__ . '/../../includes/response.php';
require_once __DIR__ . '/../../includes/db.php';

$districts = [];
$totals = ['municipalities' => 0, 'cities' => 0, 'population' => 0, 'land_area_km2' => 0.0,
           'barangays' => 0, 'spots' => 0, 'delicacies' => 0, 'festivals' => 0];

foreach ($pdo->query('SELECT * FROM v_district_summary ORDER BY district_no') as $d) {
    $districts[] = [
        'no'                 => (int) $d['district_no'],
        'name'               => $d['district_name'],
        'description'        => $d['description'],
        'municipality_count' => (int) $d['municipality_count'],
        'city_count'         => (int) $d['city_count'],
        'population'         => (int) $d['total_population'],
        'land_area_km2'      => (float) $d['total_land_area_km2'],
        'barangays'          => (int) $d['total_barangays'],
        'spot_count'         => (int) $d['spot_count'],
        'delicacy_count'     => (int) $d['delicacy_count'],
        'festival_count'     => (int) $d['festival_count'],
        'avg_rating'         => $d['avg_spot_rating'] !== null ? (float) $d['avg_spot_rating'] : null,
        'review_count'       => (int) $d['review_count'],
    ];
    $totals['municipalities'] += (int) $d['municipality_count'];
    $totals['cities']         += (int) $d['city_count'];
    $totals['population']     += (int) $d['total_population'];
    $totals['land_area_km2']  += (float) $d['total_land_area_km2'];
    $totals['barangays']      += (int) $d['total_barangays'];
    $totals['spots']          += (int) $d['spot_count'];
    $totals['delicacies']     += (int) $d['delicacy_count'];
    $totals['festivals']      += (int) $d['festival_count'];
}
$totals['land_area_km2'] = round($totals['land_area_km2'], 2);

$p = $pdo->query('
    SELECT p.name, p.region, p.description, m.slug AS capital_slug, m.name AS capital_name
    FROM provinces p
    LEFT JOIN municipalities m ON m.municipality_id = p.capital_municipality_id
    ORDER BY p.province_id
    LIMIT 1
')->fetch();

json_success([
    'province' => $p ? [
        'name'        => $p['name'],
        'region'      => $p['region'],
        'description' => $p['description'],
        'capital'     => $p['capital_slug'] !== null ? ['slug' => $p['capital_slug'], 'name' => $p['capital_name']] : null,
        'totals'      => $totals,
    ] : null,
    'districts' => $districts,
]);
