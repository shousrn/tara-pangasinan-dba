<?php
/**
 * Spot card builder shared by spots/list, spots/get, spots/nearby and
 * locations/municipality.
 *
 * Input: rows from the view v_spot_cards (or anything with its columns).
 * Output: the JSON shape the frontend has used since v1 (data/spots.json):
 *   id (slug), title, location, category, rating, reviews, shortDesc, …,
 *   activities[], gallery[], tips[], stats[]
 * plus the v2 additions municipality{}, district{}, fees[].
 *
 * The four child tables are fetched with one IN (…) query each, so a page
 * of N spots costs 5 queries, not 1 + 4N (the N+1 problem).
 */

/** Rows of $sql (with one IN placeholder list) grouped by spot_id. */
function spot_children(PDO $pdo, string $sql, array $ids): array
{
    $in   = implode(',', array_fill(0, count($ids), '?'));
    $stmt = $pdo->prepare(str_replace('{ids}', $in, $sql));
    $stmt->execute($ids);
    $out = [];
    foreach ($stmt->fetchAll() as $row) {
        $out[(int) $row['spot_id']][] = $row;
    }
    return $out;
}

/** "07:00:00" → "7AM", "07:30:00" → "7:30AM" */
function spot_clock(string $time): string
{
    $ts = strtotime($time);
    return date(date('i', $ts) === '00' ? 'gA' : 'g:iA', $ts);
}

/** 200.00 → "₱200", 0 → "Free", (30, 50) → "₱30 – ₱50" */
function spot_peso(string $min, ?string $max): string
{
    $fmt = function ($n) {
        return '₱' . number_format((float) $n, fmod((float) $n, 1.0) == 0.0 ? 0 : 2);
    };
    if ($max !== null) return $fmt($min) . ' – ' . $fmt($max);
    return (float) $min == 0.0 ? 'Free' : $fmt($min);
}

/**
 * Turns v_spot_cards rows into API spot objects (order preserved).
 * Extra columns on a row (e.g. distance_km from sp_nearby_spots) are passed
 * through when listed in $extra.
 */
function format_spots(PDO $pdo, array $rows, array $extra = []): array
{
    if (!$rows) return [];

    $ids = array_map('intval', array_column($rows, 'spot_id'));

    $activities = spot_children($pdo,
        'SELECT sa.spot_id, a.name
           FROM spot_activities sa JOIN activities a ON a.activity_id = sa.activity_id
          WHERE sa.spot_id IN ({ids}) ORDER BY sa.spot_id, a.name', $ids);
    $gallery = spot_children($pdo,
        'SELECT spot_id, image_url FROM spot_images
          WHERE spot_id IN ({ids}) ORDER BY spot_id, sort_order', $ids);
    $tips = spot_children($pdo,
        'SELECT spot_id, tip FROM spot_tips
          WHERE spot_id IN ({ids}) ORDER BY spot_id, sort_order', $ids);
    $fees = spot_children($pdo,
        'SELECT spot_id, fee_label, amount_min, amount_max, note FROM spot_fees
          WHERE spot_id IN ({ids}) ORDER BY spot_id, fee_id', $ids);

    $out = [];
    foreach ($rows as $s) {
        $id      = (int) $s['spot_id'];
        $reviews = (int) $s['review_count'];
        $rating  = $s['avg_rating'] !== null ? (float) $s['avg_rating'] : 0.0;

        // Opening hours, built from the typed columns (v1 stored free text).
        if ((int) $s['is_open_24h'] === 1) {
            $hours = 'Open 24 hours';
        } elseif ($s['opening_time'] !== null && $s['closing_time'] !== null) {
            $hours = 'Open Daily ' . spot_clock($s['opening_time']) . ' – ' . spot_clock($s['closing_time']);
        } else {
            $hours = $s['schedule_note'];
        }

        $feeRows  = $fees[$id] ?? [];
        $entrance = $feeRows ? implode(' / ', array_map(function ($f) {
            return $f['fee_label'] . ': ' . spot_peso($f['amount_min'], $f['amount_max']);
        }, $feeRows)) : null;

        // "Quick facts" strip on the details page, derived from columns.
        $stats = [['label' => 'Location', 'value' => $s['municipality_name']],
                  ['label' => 'Type',     'value' => $s['spot_type'] ?: $s['category_name']]];
        if ($s['year_established'] !== null) $stats[] = ['label' => 'Built', 'value' => (string) $s['year_established']];
        if ($s['best_time_to_visit'] !== null) $stats[] = ['label' => 'Best Time', 'value' => $s['best_time_to_visit']];
        if ($reviews > 0) $stats[] = ['label' => 'Rating', 'value' => number_format($rating, 1) . ' / 5.0'];

        $spot = [
            'id'           => $s['slug'],
            'title'        => $s['name'],
            'location'     => $s['municipality_name'],
            'category'     => $s['category_name'],
            'categorySlug' => $s['category_slug'],
            'rating'       => $rating,          // 0 when there are no reviews yet
            'reviews'      => $reviews,
            'shortDesc'    => $s['short_desc'],
            'description'  => $s['description'],
            'image'        => $s['image'],
            'lat'          => $s['lat'] !== null ? (float) $s['lat'] : null,
            'lng'          => $s['lng'] !== null ? (float) $s['lng'] : null,
            'hours'        => $hours,
            'entrance'     => $entrance,
            'contact'      => $s['contact_phone'],
            'website'      => $s['website'],
            'address'      => $s['address_line'],
            'activities'   => array_column($activities[$id] ?? [], 'name'),
            'gallery'      => array_column($gallery[$id] ?? [], 'image_url'),
            'tips'         => array_column($tips[$id] ?? [], 'tip'),
            'stats'        => $stats,
            'fees'         => array_map(function ($f) {
                return [
                    'label' => $f['fee_label'],
                    'min'   => (float) $f['amount_min'],
                    'max'   => $f['amount_max'] !== null ? (float) $f['amount_max'] : null,
                    'note'  => $f['note'],
                ];
            }, $feeRows),
            'municipality' => ['slug' => $s['municipality_slug'], 'name' => $s['municipality_name']],
            'district'     => ['no' => (int) $s['district_no'], 'name' => $s['district_name']],
        ];
        foreach ($extra as $col) {
            $spot[$col] = is_numeric($s[$col]) ? (float) $s[$col] : $s[$col];
        }
        $out[] = $spot;
    }
    return $out;
}
