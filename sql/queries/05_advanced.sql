-- ─────────────────────────────────────────────────────────────────────────────
-- Query pack 05 — Advanced SQL
-- Window functions (LAG, RANK, running SUM), CTEs, CASE, UNION and date
-- functions. MariaDB 10.2+ / MySQL 8.0+ syntax. Dates that would normally be
-- "today" are fixed (@as_of) so the output never changes between runs.
-- ─────────────────────────────────────────────────────────────────────────────

USE tara_pangasinan;

-- ── Q45 · LAG(): towns whose population fell between censuses ──
-- Concept: LAG() OVER (PARTITION BY town ORDER BY census_year) compares each census with the previous one. population is INT UNSIGNED, so it is CAST to SIGNED before subtracting (a negative result would otherwise be error 1690, out of range).
-- Expected: 6 rows — exactly Balungao and Santo Tomas declined 2015→2020; exactly Agno, Burgos, Sison and Sual declined 2020→2024.
WITH growth AS (
    SELECT m.name, mp.census_year, CAST(mp.population AS SIGNED) AS population,
           LAG(mp.census_year) OVER w AS prev_year,
           CAST(LAG(mp.population) OVER w AS SIGNED) AS prev_population
    FROM municipality_populations mp
    JOIN municipalities m ON m.municipality_id = mp.municipality_id
    WINDOW w AS (PARTITION BY mp.municipality_id ORDER BY mp.census_year)
)
SELECT CONCAT(prev_year, '→', census_year) AS period, name, prev_population, population,
       population - prev_population AS change_people
FROM growth
WHERE population < prev_population
ORDER BY census_year, name;

-- ── Q46 · Fastest-growing towns 2020→2024 ──
-- Concept: LAG() inside a CTE, then a percentage and ORDER BY … LIMIT on the result.
-- Expected: 5 rows.
WITH growth AS (
    SELECT m.name, mp.census_year, CAST(mp.population AS SIGNED) AS population,
           CAST(LAG(mp.population) OVER (PARTITION BY mp.municipality_id ORDER BY mp.census_year) AS SIGNED) AS prev_population
    FROM municipality_populations mp
    JOIN municipalities m ON m.municipality_id = mp.municipality_id
)
SELECT name, prev_population AS pop_2020, population AS pop_2024,
       ROUND(100 * (population - prev_population) / prev_population, 2) AS growth_pct
FROM growth
WHERE census_year = 2024
ORDER BY growth_pct DESC, name
LIMIT 5;

-- ── Q47 · CTE + RANK(): top-rated spot in each district ──
-- Concept: RANK() OVER (PARTITION BY district ORDER BY rating DESC); ties share a rank.
-- Expected: 3 rows (districts 1, 2 and 4; district 6's two spots have no reviews yet, so they are not ranked).
WITH ranked AS (
    SELECT district_no, district_name, name, avg_rating, review_count,
           RANK() OVER (PARTITION BY district_no ORDER BY avg_rating DESC) AS rnk
    FROM v_spot_cards
    WHERE review_count > 0
)
SELECT district_no, district_name, name AS top_spot, avg_rating, review_count
FROM ranked
WHERE rnk = 1
ORDER BY district_no, name;

-- ── Q48 · Running revenue by month (2026, cancelled excluded) ──
-- Concept: SUM() OVER (ORDER BY …) — a running total on top of a GROUP BY.
-- Expected: 6 rows; the last running total equals the year's revenue from sp_sales_report.
SELECT DATE_FORMAT(tour_date, '%Y-%m') AS month,
       COUNT(*) AS bookings,
       SUM(total) AS revenue,
       SUM(SUM(total)) OVER (ORDER BY DATE_FORMAT(tour_date, '%Y-%m')) AS running_revenue
FROM bookings
WHERE status <> 'cancelled' AND YEAR(tour_date) = 2026
GROUP BY DATE_FORMAT(tour_date, '%Y-%m')
ORDER BY month;

-- ── Q49 · CASE: tours grouped into price bands ──
-- Concept: CASE expression used as a GROUP BY key.
-- Expected: 3 rows (Budget, Standard, Premium).
SELECT CASE
           WHEN price_per_guest < 400 THEN '1 Budget (under ₱400)'
           WHEN price_per_guest < 800 THEN '2 Standard (₱400–799)'
           ELSE '3 Premium (₱800 and up)'
       END AS price_band,
       COUNT(*) AS tours,
       MIN(price_per_guest) AS cheapest,
       MAX(price_per_guest) AS dearest
FROM tours
GROUP BY price_band
ORDER BY price_band;

-- ── Q50 · UNION: everything to see and do in Bolinao ──
-- Concept: UNION ALL stacks spots, tours and activities into one list; the activity branch uses DISTINCT itself.
-- Expected: 21 rows (5 spots, 5 tours, 11 activities).
SELECT 'Spot' AS kind, ts.name
FROM tourist_spots ts JOIN municipalities m ON m.municipality_id = ts.municipality_id
WHERE m.slug = 'bolinao'
UNION ALL
SELECT 'Tour', t.name
FROM tours t JOIN municipalities m ON m.municipality_id = t.municipality_id
WHERE m.slug = 'bolinao'
UNION ALL
SELECT DISTINCT 'Activity', a.name
FROM spot_activities sa
JOIN activities a ON a.activity_id = sa.activity_id
JOIN tourist_spots ts ON ts.spot_id = sa.spot_id
JOIN municipalities m ON m.municipality_id = ts.municipality_id
WHERE m.slug = 'bolinao'
ORDER BY kind, name;

-- ── Q51 · UNION vs UNION ALL ──
-- Concept: UNION removes duplicates, UNION ALL keeps them — the same two lists counted both ways.
-- Expected: 1 row (towns with a spot or a festival: 12 distinct, 13 listed — Lingayen has both).
SELECT
    (SELECT COUNT(*) FROM (SELECT municipality_id FROM tourist_spots
                           UNION
                           SELECT municipality_id FROM festivals) u) AS with_union,
    (SELECT COUNT(*) FROM (SELECT DISTINCT municipality_id FROM tourist_spots
                           UNION ALL
                           SELECT DISTINCT municipality_id FROM festivals) ua) AS with_union_all;

-- ── Q52 · Date logic: festivals happening in May ──
-- Concept: month range test that also handles a one-month festival (month_end NULL).
-- Expected: 2 rows (Bangus Festival, Pista'y Dayat).
SET @month := 5;
SELECT name, municipality_name AS town, when_label
FROM v_festival_calendar
WHERE @month BETWEEN month_start AND COALESCE(month_end, month_start)
ORDER BY name;

-- ── Q53 · Date functions: upcoming bookings within 30 days of a fixed date ──
-- Concept: DATE_ADD, DATEDIFF, DAYNAME on a fixed "as of" date instead of CURDATE(), so the result is repeatable.
-- Expected: 2 rows (as of 2027-03-01; the 25 March booking is cancelled).
SET @as_of := DATE('2027-03-01');
SELECT reference, tour_name, tour_date, DAYNAME(tour_date) AS weekday,
       DATEDIFF(tour_date, @as_of) AS days_away
FROM v_booking_details
WHERE status = 'upcoming'
  AND tour_date BETWEEN @as_of AND DATE_ADD(@as_of, INTERVAL 30 DAY)
ORDER BY tour_date;

-- ── Q54 · Date functions: bookings made per month, with lead time ──
-- Concept: grouping by a formatted DATETIME; AVG(DATEDIFF()) = average days booked in advance.
-- Expected: 9 rows (the nine months between January and November 2026 in which bookings were made).
SELECT DATE_FORMAT(booked_at, '%Y-%m') AS booked_in,
       COUNT(*) AS bookings,
       ROUND(AVG(DATEDIFF(tour_date, booked_at)), 1) AS avg_days_ahead
FROM bookings
GROUP BY DATE_FORMAT(booked_at, '%Y-%m')
ORDER BY booked_in;
