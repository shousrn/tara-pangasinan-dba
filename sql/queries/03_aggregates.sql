-- ─────────────────────────────────────────────────────────────────────────────
-- Query pack 03 — Aggregates
-- GROUP BY / HAVING, and the province totals DERIVED from the towns: the
-- schema never stores a total that can be computed (3NF), so these sums must
-- reproduce the official figures in docs/DBA/data/README.md exactly.
-- ─────────────────────────────────────────────────────────────────────────────

USE tara_pangasinan;

-- ── Q26 · Counts per district ──
-- Concept: GROUP BY with COUNT(DISTINCT …) across LEFT JOINs (DISTINCT stops the join fan-out from inflating counts).
-- Expected: 6 rows, one per district; the columns add up to 48 towns, 25 spots, 8 delicacies, 10 festivals.
SELECT
    d.district_no,
    d.name AS district,
    COUNT(DISTINCT m.municipality_id) AS towns,
    COUNT(DISTINCT ts.spot_id) AS spots,
    COUNT(DISTINCT dl.delicacy_id) AS delicacies,
    COUNT(DISTINCT fe.festival_id) AS festivals
FROM districts d
JOIN municipalities m ON m.district_id = d.district_id
LEFT JOIN tourist_spots ts ON ts.municipality_id = m.municipality_id
LEFT JOIN delicacies dl ON dl.municipality_id = m.municipality_id
LEFT JOIN festivals fe ON fe.municipality_id = m.municipality_id
GROUP BY d.district_id, d.district_no, d.name
ORDER BY d.district_no;

-- ── Q27 · HAVING: towns with 2 or more spots ──
-- Concept: HAVING filters groups after aggregation; WHERE filters rows before it.
-- Expected: 3 rows (Bolinao 5, Lingayen 3, Dagupan City 2).
SELECT m.name, COUNT(*) AS spots
FROM municipalities m
JOIN tourist_spots ts ON ts.municipality_id = m.municipality_id
GROUP BY m.municipality_id, m.name
HAVING COUNT(*) >= 2
ORDER BY spots DESC, m.name;

-- ── Q28 · Province population per census year ──
-- Concept: SUM() derives the province total from the towns. Must equal 2,956,726 / 3,163,190 / 3,188,540.
-- Expected: 3 rows.
SELECT census_year, COUNT(*) AS towns, SUM(population) AS province_total
FROM municipality_populations
GROUP BY census_year
ORDER BY census_year;

-- ── Q29 · Province land area and barangays ──
-- Concept: SUM over the base table; must equal 5,450.59 km² and 1,364 barangays.
-- Expected: 1 row.
SELECT COUNT(*) AS towns,
       SUM(lgu_type <> 'Municipality') AS cities,
       SUM(land_area_km2) AS land_area_km2,
       SUM(barangay_count) AS barangays
FROM municipalities;

-- ── Q30 · Average rating per category ──
-- Concept: AVG over a JOIN; categories without reviews still appear thanks to LEFT JOIN (AVG of no rows is NULL).
-- Expected: 4 rows (Religious has no spot, so no reviews).
SELECT c.name AS category,
       COUNT(DISTINCT ts.spot_id) AS spots,
       COUNT(r.review_id) AS reviews,
       ROUND(AVG(r.rating), 2) AS avg_rating
FROM categories c
LEFT JOIN tourist_spots ts ON ts.category_id = c.category_id
LEFT JOIN reviews r ON r.spot_id = ts.spot_id
GROUP BY c.category_id, c.name
ORDER BY avg_rating DESC, c.name;

-- ── Q31 · Revenue per tour, cancelled bookings excluded ──
-- Concept: conditional filtering before aggregation; SUM / COUNT / AVG on money columns.
-- Expected: 12 rows (13 non-cancelled bookings over 12 tours).
SELECT t.name AS tour,
       COUNT(*) AS bookings,
       SUM(b.adults + b.children) AS paying_guests,
       SUM(b.total) AS revenue
FROM bookings b
JOIN tours t ON t.tour_id = b.tour_id
WHERE b.status <> 'cancelled'
GROUP BY t.tour_id, t.name
ORDER BY revenue DESC, t.name;

-- ── Q32 · Revenue by booking status ──
-- Concept: GROUP BY with ROLLUP adds a grand-total row (status NULL).
-- Expected: 4 rows (completed, upcoming, cancelled, and the ROLLUP total).
SELECT status, COUNT(*) AS bookings, SUM(total) AS amount
FROM bookings
GROUP BY status WITH ROLLUP;

-- ── Q33 · Most-saved spots ──
-- Concept: COUNT per group, then ORDER BY the aggregate and LIMIT.
-- Expected: 5 rows (top 5; Lingayen Gulf first with 3 saves).
SELECT ts.name AS spot, COUNT(*) AS saves
FROM saved_spots ss
JOIN tourist_spots ts ON ts.spot_id = ss.spot_id
GROUP BY ts.spot_id, ts.name
ORDER BY saves DESC, ts.name
LIMIT 5;

-- ── Q34 · Population density per town (top 10) ──
-- Concept: arithmetic on aggregated / joined columns: 2024 population ÷ land area.
-- Expected: 10 rows (Dagupan City is the densest).
SELECT m.name, mp.population, m.land_area_km2,
       ROUND(mp.population / m.land_area_km2, 1) AS people_per_km2
FROM municipalities m
JOIN municipality_populations mp ON mp.municipality_id = m.municipality_id AND mp.census_year = 2024
ORDER BY people_per_km2 DESC
LIMIT 10;

-- ── Q35 · Most populous town per district ──
-- Concept: "greatest per group" with a derived table of MAX() joined back to the rows.
-- Expected: 6 rows, one per district.
SELECT d.district_no, d.name AS district, m.name AS most_populous, mp.population
FROM municipality_populations mp
JOIN municipalities m ON m.municipality_id = mp.municipality_id
JOIN districts d ON d.district_id = m.district_id
JOIN (SELECT m2.district_id, MAX(mp2.population) AS max_pop
        FROM municipality_populations mp2
        JOIN municipalities m2 ON m2.municipality_id = mp2.municipality_id
       WHERE mp2.census_year = 2024
       GROUP BY m2.district_id) top ON top.district_id = m.district_id AND top.max_pop = mp.population
WHERE mp.census_year = 2024
ORDER BY d.district_no;

-- ── Q36 · Largest town by land area per district ──
-- Concept: the same question answered with a correlated subquery instead of a derived table.
-- Expected: 6 rows.
SELECT d.district_no, m.name AS largest_town, m.land_area_km2
FROM municipalities m
JOIN districts d ON d.district_id = m.district_id
WHERE m.land_area_km2 = (SELECT MAX(m2.land_area_km2) FROM municipalities m2 WHERE m2.district_id = m.district_id)
ORDER BY d.district_no;
