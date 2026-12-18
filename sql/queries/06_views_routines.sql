-- ─────────────────────────────────────────────────────────────────────────────
-- Query pack 06 — Views, stored routines and triggers
-- Every view in 06_views.sql is queried; every routine in 07_routines.sql is
-- called, including the error paths the API maps to HTTP 404 / 409 / 422.
-- ─────────────────────────────────────────────────────────────────────────────

USE tara_pangasinan;

-- ── Q55 · The database objects: views, routines and triggers ──
-- Concept: the data dictionary (information_schema) describes the schema itself.
-- Expected: 1 row: 8 views, 1 function, 3 procedures, 12 triggers.
SELECT
    (SELECT COUNT(*) FROM information_schema.VIEWS    WHERE TABLE_SCHEMA = 'tara_pangasinan') AS views,
    (SELECT COUNT(*) FROM information_schema.ROUTINES WHERE ROUTINE_SCHEMA = 'tara_pangasinan' AND ROUTINE_TYPE = 'FUNCTION') AS functions,
    (SELECT COUNT(*) FROM information_schema.ROUTINES WHERE ROUTINE_SCHEMA = 'tara_pangasinan' AND ROUTINE_TYPE = 'PROCEDURE') AS procedures,
    (SELECT COUNT(*) FROM information_schema.TRIGGERS WHERE TRIGGER_SCHEMA = 'tara_pangasinan') AS triggers;

-- ── Q56 · Triggers and the events they fire on ──
-- Concept: BEFORE triggers validate, AFTER triggers audit.
-- Expected: 12 rows.
SELECT EVENT_OBJECT_TABLE AS on_table, ACTION_TIMING AS timing, EVENT_MANIPULATION AS event, TRIGGER_NAME
FROM information_schema.TRIGGERS
WHERE TRIGGER_SCHEMA = 'tara_pangasinan'
ORDER BY on_table, FIELD(ACTION_TIMING, 'BEFORE', 'AFTER'), FIELD(EVENT_MANIPULATION, 'INSERT', 'UPDATE', 'DELETE');

-- ── Q57 · v_spot_cards: top-rated spots ──
-- Concept: view hiding a 6-table join; rating and counts are computed, never stored.
-- Expected: 5 rows.
SELECT name, category_name, municipality_name, district_no, avg_rating, review_count, save_count, min_fee, max_fee
FROM v_spot_cards
ORDER BY avg_rating DESC, review_count DESC, name
LIMIT 5;

-- ── Q58 · v_municipality_directory: the 1st District ──
-- Concept: view that picks each town's LATEST census row and derives density.
-- Expected: 10 rows.
SELECT name, lgu_type, population_year, population, land_area_km2, density_per_km2, spot_count
FROM v_municipality_directory
WHERE district_no = 1
ORDER BY name;

-- ── Q59 · v_district_summary ──
-- Concept: a view built on another view; province totals roll up from towns.
-- Expected: 6 rows.
SELECT district_no, district_name, municipality_count, city_count, total_population,
       total_land_area_km2, total_barangays, spot_count, avg_spot_rating
FROM v_district_summary
ORDER BY district_no;

-- ── Q60 · v_tour_cards: the five most expensive tours ──
-- Concept: GROUP_CONCAT('||') lists (MariaDB 10.4 has no JSON_ARRAYAGG) and a rating derived from the stops' reviews.
-- Expected: 5 rows.
SELECT name, municipality_name, price_per_guest, badge_label, stop_count, stop_slugs, avg_rating
FROM v_tour_cards
ORDER BY price_per_guest DESC, name
LIMIT 5;

-- ── Q61 · v_festival_calendar ──
-- Concept: CASE builds a readable "when" label from month_start / month_end / fixed_day.
-- Expected: 10 rows.
SELECT name, municipality_name, month_start, month_end, fixed_day, when_label, featured_delicacy_name
FROM v_festival_calendar
ORDER BY COALESCE(month_start, 13), name;

-- ── Q62 · v_municipality_activities: things to do in Lingayen ──
-- Concept: a view defined as a UNION (spot activities + festival activities).
-- Expected: 14 rows.
SELECT activity_name, source_type, source_name
FROM v_municipality_activities
WHERE municipality_slug = 'lingayen'
ORDER BY activity_name, source_type, source_name;

-- ── Q63 · v_booking_details: upcoming bookings ──
-- Concept: view joining bookings, tours, slots, users and add-ons for the "My bookings" page.
-- Expected: 7 rows.
SELECT reference, user_name, tour_name, tour_date, slot_time_label, paying_guests, addon_names, total
FROM v_booking_details
WHERE status = 'upcoming'
ORDER BY tour_date, reference;

-- ── Q64 · v_public_reviews: reviewer names shortened for a public page ──
-- Concept: a view as a privacy layer ("Maria S.", no e-mail, no full surname).
-- Expected: 6 rows (Hundred Islands).
SELECT reviewer_name, rating, LEFT(body, 50) AS review, created_at
FROM v_public_reviews
WHERE spot_slug = 'hundred-islands'
ORDER BY created_at, review_id;

-- ── Q65 · fn_distance_km(): straight-line distance between two places ──
-- Concept: deterministic stored FUNCTION (haversine) usable inside SELECT.
-- Expected: 1 row.
SELECT a.name AS from_spot, b.name AS to_spot,
       ROUND(fn_distance_km(a.lat, a.lng, b.lat, b.lng), 2) AS km
FROM tourist_spots a, tourist_spots b
WHERE a.slug = 'pangasinan-capitol' AND b.slug = 'hundred-islands';

-- ── Q66 · sp_nearby_spots(): spots within 30 km of Hundred Islands ──
-- Concept: stored PROCEDURE returning a result set; the API's "Nearby" list.
-- Expected: 5 rows, nearest first.
CALL sp_nearby_spots('hundred-islands', 30);

-- ── Q67 · sp_nearby_spots(): rejected input ──
-- Concept: SIGNAL with custom error numbers — 50422 (bad radius) and 50404 (unknown spot), mapped by the API to 422 / 404.
-- Expected: error 50422 and error 50404.
CALL sp_nearby_spots('hundred-islands', 500);
CALL sp_nearby_spots('no-such-spot', 30);

-- ── Q68 · sp_sales_report(): monthly revenue for 2026 ──
-- Concept: reporting procedure (the only booking data the read-only report account may see).
-- Expected: 6 rows (February–September; cancelled bookings excluded).
CALL sp_sales_report(2026);

-- ── Q69 · sp_cancel_booking(): owner cancels, then the error paths ──
-- Concept: procedure enforcing ownership (50404) and state (50409); the status trigger stamps cancelled_at. Rolled back.
-- Expected: the booking becomes cancelled with cancelled_at set (1 row); a second cancel is error 50409; another user's attempt is error 50404.
START TRANSACTION;
SET @b := (SELECT booking_id FROM bookings WHERE reference = 'TPGS1T2U3');
CALL sp_cancel_booking(@b, 7);
SELECT reference, status, cancelled_at IS NOT NULL AS cancelled_at_set FROM bookings WHERE booking_id = @b;
CALL sp_cancel_booking(@b, 7);
SET @other := (SELECT booking_id FROM bookings WHERE reference = 'TPGV4W5X6');  -- Grace's booking
CALL sp_cancel_booking(@other, 7);
ROLLBACK;
