<?php
/**
 * Row → JSON shapes for the geography endpoints (locations/*, delicacies/*,
 * festivals/*), so a municipality or festival looks the same everywhere.
 */

function num_or_null($v, bool $int = false)
{
    if ($v === null) return null;
    return $int ? (int) $v : (float) $v;
}

/** A v_municipality_directory row → municipality card. */
function format_municipality(array $m): array
{
    return [
        'slug'           => $m['slug'],
        'name'           => $m['name'],
        'lgu_type'       => $m['lgu_type'],
        'is_city'        => $m['lgu_type'] !== 'Municipality',
        'tagline'        => $m['tagline'],
        'description'    => $m['description'],
        'image'          => $m['image'],
        'district'       => ['no' => (int) $m['district_no'], 'name' => $m['district_name']],
        'population'     => num_or_null($m['population'], true),
        'population_year'=> num_or_null($m['population_year'], true),
        'land_area_km2'  => num_or_null($m['land_area_km2']),
        'density_per_km2'=> num_or_null($m['density_per_km2']),
        'income_class'   => num_or_null($m['income_class'], true),
        'barangay_count' => num_or_null($m['barangay_count'], true),
        'zip_code'       => $m['zip_code'],
        'lat'            => num_or_null($m['lat']),
        'lng'            => num_or_null($m['lng']),
        'spot_count'     => (int) $m['spot_count'],
        'delicacy_count' => (int) $m['delicacy_count'],
        'festival_count' => (int) $m['festival_count'],
    ];
}

/** A delicacies row joined with its municipality → delicacy card. */
function format_delicacy(array $d): array
{
    return [
        'id'           => $d['slug'],
        'name'         => $d['name'],
        'type'         => $d['delicacy_type'],
        'shortDesc'    => $d['short_desc'],
        'description'  => $d['description'],
        'image'        => $d['image'],
        'price_note'   => $d['price_note'],
        'where_to_buy' => $d['where_to_buy'],
        'municipality' => ['slug' => $d['municipality_slug'], 'name' => $d['municipality_name']],
    ];
}

/** A v_festival_calendar row → festival card. */
function format_festival(array $f): array
{
    return [
        'id'            => $f['slug'],
        'name'          => $f['name'],
        'shortDesc'     => $f['short_desc'],
        'description'   => $f['description'],
        'image'         => $f['image'],
        'when'          => $f['when_label'],
        'month_start'   => num_or_null($f['month_start'], true),
        'month_end'     => num_or_null($f['month_end'], true),
        'fixed_day'     => num_or_null($f['fixed_day'], true),
        'municipality'  => ['slug' => $f['municipality_slug'], 'name' => $f['municipality_name']],
        'featured_delicacy' => $f['featured_delicacy_slug'] !== null
            ? ['id' => $f['featured_delicacy_slug'], 'name' => $f['featured_delicacy_name']]
            : null,
    ];
}

/** SQL for delicacies with their municipality (append WHERE / ORDER BY). */
const DELICACY_SELECT = '
    SELECT d.slug, d.name, d.delicacy_type, d.short_desc, d.description, d.image,
           d.price_note, d.where_to_buy,
           m.slug AS municipality_slug, m.name AS municipality_name
    FROM delicacies d
    JOIN municipalities m ON m.municipality_id = d.municipality_id';
