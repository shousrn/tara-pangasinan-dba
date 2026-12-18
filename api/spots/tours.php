<?php
/**
 * GET /api/spots/tours.php
 *
 * Active tours, add-ons and time slots in one payload; plan.html builds the
 * booking wizard from it. Everything comes from the database (v1 hard-coded
 * the time slots and stored inclusions as a JSON string).
 *
 * tours[]:      id (slug), name, location, municipality{}, duration, price,
 *               image, badge, badge_color, rating, reviews_count,
 *               meeting_point, includes[], max_guests_per_slot, stops[]
 * addons[]:     id (code), name, description, price
 * time_slots[]: slot_id, value ("6:00 AM"), label, icon
 */
require_once __DIR__ . '/../../includes/session.php';
require_once __DIR__ . '/../../includes/response.php';
require_once __DIR__ . '/../../includes/db.php';

/** 6.0, 8.0 → "6–8 hours"; 2.5, null → "2.5 hours" */
function duration_label(string $min, ?string $max): string
{
    $n = function ($v) { return rtrim(rtrim(number_format((float) $v, 1, '.', ''), '0'), '.'); };
    $text = $max !== null && (float) $max !== (float) $min ? $n($min) . '–' . $n($max) : $n($min);
    return $text . ((float) ($max ?? $min) === 1.0 ? ' hour' : ' hours');
}

$tours = [];
foreach ($pdo->query('
    SELECT * FROM v_tour_cards
    WHERE is_active = 1
    ORDER BY review_count DESC, avg_rating DESC, name
') as $t) {
    $tours[] = [
        'id'                  => $t['slug'],
        'name'                => $t['name'],
        'location'            => $t['municipality_name'],
        'municipality'        => ['slug' => $t['municipality_slug'], 'name' => $t['municipality_name']],
        'duration'            => duration_label($t['duration_hours_min'], $t['duration_hours_max']),
        'price'               => (int) $t['price_per_guest'],
        'image'               => $t['image'],
        'badge'               => $t['badge_label'],
        'badge_color'         => $t['badge_color'],
        'rating'              => $t['avg_rating'] !== null ? (float) $t['avg_rating'] : 0.0,
        'reviews_count'       => (int) $t['review_count'],
        'meeting_point'       => $t['meeting_point'],
        'includes'            => $t['inclusions'] !== null ? explode('||', $t['inclusions']) : [],
        'max_guests_per_slot' => (int) $t['max_guests_per_slot'],
        'stops'               => $t['stop_slugs'] !== null ? explode('||', $t['stop_slugs']) : [],
    ];
}

$addons = [];
foreach ($pdo->query('SELECT code, name, description, price FROM addons WHERE is_active = 1 ORDER BY price, name') as $a) {
    $addons[] = [
        'id'          => $a['code'],
        'name'        => $a['name'],
        'description' => $a['description'],
        'price'       => (int) $a['price'],
    ];
}

$slots = [];
foreach ($pdo->query("SELECT slot_id, TIME_FORMAT(start_time, '%l:%i %p') AS value, label, icon FROM time_slots ORDER BY start_time") as $s) {
    $slots[] = [
        'slot_id' => (int) $s['slot_id'],
        'value'   => trim($s['value']),
        'label'   => $s['label'],
        'icon'    => $s['icon'],
    ];
}

json_success([
    'tours'      => $tours,
    'addons'     => $addons,
    'time_slots' => $slots,
]);
