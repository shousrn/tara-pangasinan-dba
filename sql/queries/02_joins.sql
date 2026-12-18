-- ─────────────────────────────────────────────────────────────────────────────
-- Query pack 02 — Joins
-- Walking the hierarchy Province → District → Municipality → content, INNER
-- vs LEFT joins, junction tables and self-explanatory reporting joins.
-- ─────────────────────────────────────────────────────────────────────────────

USE tara_pangasinan;

-- ── Q18 · Breadcrumb: spot → municipality → district → province ──
-- Concept: 4-table INNER JOIN chain along the foreign keys.
-- Expected: 1 row (Pangasinan › 1st District › Bolinao › Patar Beach).
SELECT
    p.name AS province,
    d.name AS district,
    m.name AS municipality,
    ts.name AS spot
FROM tourist_spots ts
JOIN municipalities m ON m.municipality_id = ts.municipality_id
JOIN districts d ON d.district_id = m.district_id
JOIN provinces p ON p.province_id = d.province_id
WHERE ts.slug = 'patar-beach';

-- ── Q19 · INNER vs LEFT JOIN: municipalities with no tourist spot ──
-- Concept: LEFT JOIN … IS NULL finds the "no match" rows an INNER JOIN would hide.
-- Expected: 39 rows (only 9 of the 48 towns have a spot in the seed).
SELECT m.name, d.name AS district
FROM municipalities m
JOIN districts d ON d.district_id = m.district_id
LEFT JOIN tourist_spots ts ON ts.municipality_id = m.municipality_id
WHERE ts.spot_id IS NULL
ORDER BY d.district_no, m.name;

-- ── Q20 · Towns with no content of any kind ──
-- Concept: three LEFT JOINs combined with AND … IS NULL; the counts show the INNER/LEFT difference.
-- Expected: 1 row: 48 towns, 9 with a spot (INNER JOIN, DISTINCT), 36 with no spot, delicacy or festival.
SELECT
    (SELECT COUNT(*) FROM municipalities) AS all_towns,
    (SELECT COUNT(DISTINCT m.municipality_id)
       FROM municipalities m JOIN tourist_spots ts ON ts.municipality_id = m.municipality_id) AS towns_with_spots,
    (SELECT COUNT(*)
       FROM municipalities m
       LEFT JOIN tourist_spots ts ON ts.municipality_id = m.municipality_id
       LEFT JOIN delicacies   dl ON dl.municipality_id = m.municipality_id
       LEFT JOIN festivals    fe ON fe.municipality_id = m.municipality_id
      WHERE ts.spot_id IS NULL AND dl.delicacy_id IS NULL AND fe.festival_id IS NULL) AS towns_without_content;

-- ── Q21 · Tours with their stops in order ──
-- Concept: many-to-many through the junction table tour_spots, ordered by its stop_order column.
-- Expected: 16 rows (12 one-stop tours + 2 two-stop tours; festival and food tours have no stops).
SELECT t.name AS tour, tsp.stop_order, sp.name AS spot, m.name AS spot_town
FROM tours t
JOIN tour_spots tsp ON tsp.tour_id = t.tour_id
JOIN tourist_spots sp ON sp.spot_id = tsp.spot_id
JOIN municipalities m ON m.municipality_id = sp.municipality_id
ORDER BY t.name, tsp.stop_order;

-- ── Q22 · Tours that visit no spot ──
-- Concept: anti-join with LEFT JOIN on the junction table.
-- Expected: 10 rows (5 festival tours and 5 food tours).
SELECT t.name AS tour, m.name AS town, b.label AS badge
FROM tours t
JOIN municipalities m ON m.municipality_id = t.municipality_id
LEFT JOIN tour_badges b ON b.badge_id = t.badge_id
LEFT JOIN tour_spots tsp ON tsp.tour_id = t.tour_id
WHERE tsp.tour_id IS NULL
ORDER BY t.name;

-- ── Q23 · Bookings with their add-on names ──
-- Concept: LEFT JOIN keeps bookings without add-ons; GROUP_CONCAT folds the many side into one column.
-- Expected: 15 rows, one per booking.
SELECT b.reference, t.name AS tour, b.status,
       COALESCE(GROUP_CONCAT(a.name ORDER BY a.name SEPARATOR ', '), '—') AS addons
FROM bookings b
JOIN tours t ON t.tour_id = b.tour_id
LEFT JOIN booking_addons ba ON ba.booking_id = b.booking_id
LEFT JOIN addons a ON a.addon_id = ba.addon_id
GROUP BY b.booking_id, b.reference, t.name, b.status
ORDER BY b.booking_id;

-- ── Q24 · Festivals with their featured delicacy ──
-- Concept: optional FK (featured_delicacy_id, ON DELETE SET NULL) read with LEFT JOIN; same-table join path to two towns.
-- Expected: 5 rows; 2 festivals feature a delicacy.
SELECT f.name AS festival, fm.name AS festival_town, d.name AS featured_delicacy, dm.name AS delicacy_town
FROM festivals f
JOIN municipalities fm ON fm.municipality_id = f.municipality_id
LEFT JOIN delicacies d ON d.delicacy_id = f.featured_delicacy_id
LEFT JOIN municipalities dm ON dm.municipality_id = d.municipality_id
ORDER BY f.name;

-- ── Q25 · Self-join: towns in the same district as Bolinao ──
-- Concept: a table joined to itself under two aliases.
-- Expected: 9 rows (the other 1st District towns).
SELECT other.name AS same_district_as_bolinao, other.lgu_type
FROM municipalities bol
JOIN municipalities other ON other.district_id = bol.district_id AND other.municipality_id <> bol.municipality_id
WHERE bol.slug = 'bolinao'
ORDER BY other.name;
