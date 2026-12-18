-- ─────────────────────────────────────────────────────────────────────────────
-- Tara Pangasinan — Seed Verification
-- Run after a full build (00 → 08; scripts/build-db.ps1 does this). Each check
-- prints PASS or FAIL; none of them mutate data. Behaviour tests that need to
-- write (triggers, procedures) live in tests/behavior.sql. Figures compared against
-- docs/DBA/data/README.md (never typed by hand beyond that one source).
-- ─────────────────────────────────────────────────────────────────────────────

-- No USE statement: the caller picks the database (build-db.ps1 passes tara_pangasinan,
-- restore-db.ps1 the restored copy), so the same checks verify a restore. By hand:
--   mysql.exe … tara_pangasinan -e "source C:/…/sql/tests/verify.sql"
-- Without a database every statement fails with error 1046 and no PASS row is printed;
-- the scripts count zero PASS rows as a failed run.

-- ── Row counts per table ──────────────────────────────────────────────────────
SELECT 'provinces row count'              AS check_name, IF(COUNT(*) = 1,  'PASS', 'FAIL') AS result FROM provinces
UNION ALL SELECT 'districts row count',               IF(COUNT(*) = 6,  'PASS', 'FAIL') FROM districts
UNION ALL SELECT 'municipalities row count',           IF(COUNT(*) = 48, 'PASS', 'FAIL') FROM municipalities
UNION ALL SELECT 'municipality_populations row count', IF(COUNT(*) = 144,'PASS', 'FAIL') FROM municipality_populations
UNION ALL SELECT 'categories row count',               IF(COUNT(*) = 4,  'PASS', 'FAIL') FROM categories
UNION ALL SELECT 'tourist_spots row count',            IF(COUNT(*) = 25, 'PASS', 'FAIL') FROM tourist_spots
UNION ALL SELECT 'delicacies row count',               IF(COUNT(*) = 8,  'PASS', 'FAIL') FROM delicacies
UNION ALL SELECT 'festivals row count',                IF(COUNT(*) = 10, 'PASS', 'FAIL') FROM festivals
UNION ALL SELECT 'tours row count',                    IF(COUNT(*) = 24, 'PASS', 'FAIL') FROM tours
UNION ALL SELECT 'users row count',                    IF(COUNT(*) = 10, 'PASS', 'FAIL') FROM users
UNION ALL SELECT 'bookings row count',                 IF(COUNT(*) = 15, 'PASS', 'FAIL') FROM bookings;

-- ── Geography totals (docs/DBA/data/README.md) ───────────────────────────────
SELECT 'ZIP codes all distinct (48)' AS check_name,
       IF(COUNT(DISTINCT zip_code) = 48, 'PASS', 'FAIL') AS result
FROM municipalities;

SELECT 'SUM land_area_km2 = 5450.59' AS check_name,
       IF(SUM(land_area_km2) = 5450.59, 'PASS', 'FAIL') AS result
FROM municipalities;

SELECT 'SUM barangay_count = 1364' AS check_name,
       IF(SUM(barangay_count) = 1364, 'PASS', 'FAIL') AS result
FROM municipalities;

SELECT 'SUM population 2015 = 2956726' AS check_name,
       IF(SUM(population) = 2956726, 'PASS', 'FAIL') AS result
FROM municipality_populations WHERE census_year = 2015;

SELECT 'SUM population 2020 = 3163190' AS check_name,
       IF(SUM(population) = 3163190, 'PASS', 'FAIL') AS result
FROM municipality_populations WHERE census_year = 2020;

SELECT 'SUM population 2024 = 3188540' AS check_name,
       IF(SUM(population) = 3188540, 'PASS', 'FAIL') AS result
FROM municipality_populations WHERE census_year = 2024;

SELECT 'Every coordinate inside bounds' AS check_name,
       IF(COUNT(*) = 0, 'PASS', 'FAIL') AS result
FROM municipalities
WHERE lat NOT BETWEEN 15.0 AND 17.0 OR lng NOT BETWEEN 119.5 AND 121.0;

-- ── Orphan checks: every FK's child row must find its parent ─────────────────
SELECT 'No orphan municipalities.district_id' AS check_name,
       IF(COUNT(*) = 0, 'PASS', 'FAIL') AS result
FROM municipalities m LEFT JOIN districts d ON d.district_id = m.district_id WHERE d.district_id IS NULL;

SELECT 'No orphan tourist_spots.municipality_id' AS check_name,
       IF(COUNT(*) = 0, 'PASS', 'FAIL') AS result
FROM tourist_spots ts LEFT JOIN municipalities m ON m.municipality_id = ts.municipality_id WHERE m.municipality_id IS NULL;

SELECT 'No orphan tourist_spots.category_id' AS check_name,
       IF(COUNT(*) = 0, 'PASS', 'FAIL') AS result
FROM tourist_spots ts LEFT JOIN categories c ON c.category_id = ts.category_id WHERE c.category_id IS NULL;

SELECT 'No orphan reviews.spot_id' AS check_name,
       IF(COUNT(*) = 0, 'PASS', 'FAIL') AS result
FROM reviews r LEFT JOIN tourist_spots ts ON ts.spot_id = r.spot_id WHERE ts.spot_id IS NULL;

SELECT 'No orphan reviews.user_id' AS check_name,
       IF(COUNT(*) = 0, 'PASS', 'FAIL') AS result
FROM reviews r LEFT JOIN users u ON u.user_id = r.user_id WHERE u.user_id IS NULL;

SELECT 'No orphan bookings.tour_id' AS check_name,
       IF(COUNT(*) = 0, 'PASS', 'FAIL') AS result
FROM bookings b LEFT JOIN tours t ON t.tour_id = b.tour_id WHERE t.tour_id IS NULL;

SELECT 'No orphan tour_spots.spot_id' AS check_name,
       IF(COUNT(*) = 0, 'PASS', 'FAIL') AS result
FROM tour_spots tsp LEFT JOIN tourist_spots ts ON ts.spot_id = tsp.spot_id WHERE ts.spot_id IS NULL;

SELECT 'No orphan festivals.featured_delicacy_id' AS check_name,
       IF(COUNT(*) = 0, 'PASS', 'FAIL') AS result
FROM festivals f LEFT JOIN delicacies dl ON dl.delicacy_id = f.featured_delicacy_id
WHERE f.featured_delicacy_id IS NOT NULL AND dl.delicacy_id IS NULL;

-- ── Content sanity ────────────────────────────────────────────────────────────
SELECT 'Every spot has >= 1 image' AS check_name,
       IF((SELECT COUNT(*) FROM tourist_spots ts WHERE NOT EXISTS (
             SELECT 1 FROM spot_images si WHERE si.spot_id = ts.spot_id)) = 0,
          'PASS', 'FAIL') AS result;

SELECT 'No mojibake in tourist_spots text' AS check_name,
       IF((SELECT COUNT(*) FROM tourist_spots
           WHERE name LIKE '%Γ%' OR short_desc LIKE '%Γ%' OR description LIKE '%Γ%') = 0,
          'PASS', 'FAIL') AS result;

SELECT 'No mojibake in delicacies/festivals text' AS check_name,
       IF((SELECT COUNT(*) FROM delicacies WHERE name LIKE '%Γ%' OR short_desc LIKE '%Γ%' OR description LIKE '%Γ%') +
          (SELECT COUNT(*) FROM festivals  WHERE name LIKE '%Γ%' OR short_desc LIKE '%Γ%' OR description LIKE '%Γ%') = 0,
          'PASS', 'FAIL') AS result;

SELECT 'Bookings: cancelled_at matches status' AS check_name,
       IF((SELECT COUNT(*) FROM bookings WHERE (status = 'cancelled') != (cancelled_at IS NOT NULL)) = 0,
          'PASS', 'FAIL') AS result;

-- Same rule as api/bookings/create.php: (unit_price + add-ons per guest) × paying guests − discount.
SELECT 'Bookings: total = (price + add-ons) x guests - discount' AS check_name,
       IF(COUNT(*) = 0, 'PASS', 'FAIL') AS result
FROM (SELECT b.booking_id
      FROM bookings b
      LEFT JOIN booking_addons ba ON ba.booking_id = b.booking_id
      GROUP BY b.booking_id, b.unit_price, b.adults, b.children, b.discount, b.total
      HAVING (b.unit_price + COALESCE(SUM(ba.price_charged), 0)) * (b.adults + b.children)
             - b.discount <> b.total) bad;

-- ── Views, routines, triggers (06–08) ────────────────────────────────────────
SELECT 'Views: 8 exist' AS check_name,
       IF(COUNT(*) = 8, 'PASS', 'FAIL') AS result
FROM information_schema.views WHERE table_schema = DATABASE();

SELECT 'Routines: 1 function + 3 procedures exist' AS check_name,
       IF(SUM(routine_type = 'FUNCTION') = 1 AND SUM(routine_type = 'PROCEDURE') = 3, 'PASS', 'FAIL') AS result
FROM information_schema.routines WHERE routine_schema = DATABASE();

SELECT 'Triggers: 12 exist' AS check_name,
       IF(COUNT(*) = 12, 'PASS', 'FAIL') AS result
FROM information_schema.triggers WHERE trigger_schema = DATABASE();

SELECT 'View row counts (25/48/6/24/10/15/40 + activities > 0)' AS check_name,
       IF((SELECT COUNT(*) FROM v_spot_cards) = 25
          AND (SELECT COUNT(*) FROM v_municipality_directory) = 48
          AND (SELECT COUNT(*) FROM v_district_summary) = 6
          AND (SELECT COUNT(*) FROM v_tour_cards) = 24
          AND (SELECT COUNT(*) FROM v_festival_calendar) = 10
          AND (SELECT COUNT(*) FROM v_booking_details) = 15
          AND (SELECT COUNT(*) FROM v_public_reviews) = 40
          AND (SELECT COUNT(*) FROM v_municipality_activities) > 0,
          'PASS', 'FAIL') AS result;

SELECT 'v_spot_cards ratings equal AVG/COUNT of reviews' AS check_name,
       IF(COUNT(*) = 0, 'PASS', 'FAIL') AS result
FROM v_spot_cards c
LEFT JOIN (SELECT spot_id, ROUND(AVG(rating), 2) AS a, COUNT(*) AS n FROM reviews GROUP BY spot_id) r
       ON r.spot_id = c.spot_id
WHERE NOT (c.avg_rating <=> r.a) OR c.review_count <> COALESCE(r.n, 0);

SELECT 'v_district_summary population = province 2024 total' AS check_name,
       IF(SUM(total_population) = 3188540 AND SUM(municipality_count) = 48, 'PASS', 'FAIL') AS result
FROM v_district_summary;

SELECT 'fn_distance_km: zero for same point, symmetric' AS check_name,
       IF(fn_distance_km(16.0, 120.0, 16.0, 120.0) = 0
          AND fn_distance_km(16.0, 120.0, 16.5, 120.3) = fn_distance_km(16.5, 120.3, 16.0, 120.0),
          'PASS', 'FAIL') AS result;
