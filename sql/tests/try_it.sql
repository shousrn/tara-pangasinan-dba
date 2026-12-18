-- ─────────────────────────────────────────────────────────────────────────────
-- Tara Pangasinan — "Try it" test cases for phpMyAdmin
--
-- Paste one case at a time into phpMyAdmin's SQL tab (server
-- "tara_pangasinan (tara_admin)", database tara_pangasinan) and press Go.
-- Every case that changes data runs inside START TRANSACTION … ROLLBACK,
-- so the database is the same afterwards and the cases can be repeated.
--
-- docs/DBA/07-TEST-SHEET.md shows each case with its REAL output, produced by
-- scripts/build-test-sheet.php (never typed by hand). Format of a case:
--   -- ══ Tnn · Title ══
--   -- Account: tara_admin | tara_report
--   -- Shows: what to look at
--   -- Expected: what should happen
--   SQL …
-- ─────────────────────────────────────────────────────────────────────────────

-- ══ T01 · CREATE: add a festival and see it in the calendar view ══
-- Account: tara_admin
-- Shows: INSERT with a foreign key looked up by slug; the view picks the new row up at once.
-- Expected: 1 row for Umingan in v_festival_calendar, with the label "May"; rolled back.
START TRANSACTION;
INSERT INTO festivals (municipality_id, slug, name, short_desc, description, image, month_start)
VALUES ((SELECT municipality_id FROM municipalities WHERE slug = 'umingan'),
        'test-festival', 'Test Festival', 'A test row.', 'Inserted by test case T01.',
        'assets/images/added/placeholder.svg', 5);
SELECT name, municipality_name, when_label FROM v_festival_calendar WHERE municipality_name = 'Umingan';
ROLLBACK;

-- ══ T02 · CREATE: a tourist spot with a fee and an activity, in one transaction ══
-- Account: tara_admin
-- Shows: three INSERTs that only make sense together (spot, fee, activity link) and how the view joins them.
-- Expected: 1 row: Test Falls in Umingan, 6th District, min_fee 50.00, 0 reviews; rolled back.
START TRANSACTION;
INSERT INTO tourist_spots (municipality_id, category_id, slug, name, short_desc, description, image)
VALUES ((SELECT municipality_id FROM municipalities WHERE slug = 'umingan'),
        (SELECT category_id FROM categories WHERE slug = 'nature'),
        'test-falls', 'Test Falls', 'A test row.', 'Inserted by test case T02.', 'assets/images/added/placeholder.svg');
SET @spot := LAST_INSERT_ID();
INSERT INTO spot_fees (spot_id, fee_label, amount_min) VALUES (@spot, 'Entrance', 50);
INSERT INTO spot_activities (spot_id, activity_id) VALUES (@spot, (SELECT activity_id FROM activities WHERE name = 'Swimming'));
SELECT name, municipality_name, district_name, category_name, min_fee, review_count FROM v_spot_cards WHERE slug = 'test-falls';
ROLLBACK;

-- ══ T03 · READ: one spot up the whole hierarchy ══
-- Account: tara_admin
-- Shows: a four-table INNER JOIN along the foreign keys: spot → town → district → province.
-- Expected: 1 row: Pangasinan, 3rd District, Calasiao, Calasiao Church.
SELECT p.name AS province, d.name AS district, m.name AS town, ts.name AS spot
FROM tourist_spots ts
JOIN municipalities m ON m.municipality_id = ts.municipality_id
JOIN districts d      ON d.district_id     = m.district_id
JOIN provinces p      ON p.province_id     = d.province_id
WHERE ts.slug = 'calasiao-church';

-- ══ T04 · READ: what each district has ══
-- Account: tara_admin
-- Shows: GROUP BY with counts from three tables; every district now has tourist spots.
-- Expected: 6 rows; spots 10 / 5 / 1 / 3 / 2 / 4 (25 in total).
SELECT district_name, COUNT(*) AS towns, SUM(population) AS people,
       SUM(spot_count) AS spots, SUM(delicacy_count) AS delicacies, SUM(festival_count) AS festivals
FROM v_municipality_directory
GROUP BY district_no, district_name
ORDER BY district_no;

-- ══ T05 · UPDATE: change a spot's opening hours ══
-- Account: tara_admin
-- Shows: UPDATE … WHERE on one row; the CHECK rule allows it because closing time is after opening time.
-- Expected: 1 row changed; Calasiao Church shows 06:00:00 – 18:00:00; rolled back.
START TRANSACTION;
UPDATE tourist_spots SET opening_time = '06:00:00', closing_time = '18:00:00' WHERE slug = 'calasiao-church';
SELECT ROW_COUNT() AS rows_changed;
SELECT name, opening_time, closing_time FROM tourist_spots WHERE slug = 'calasiao-church';
ROLLBACK;

-- ══ T06 · UPDATE through a review: the rating is computed, not stored ══
-- Account: tara_admin
-- Shows: a new review changes the spot's average at once, because v_spot_cards computes AVG() from reviews.
-- Expected: before 0 reviews and no rating; after 1 review, rating 5.0; rolled back.
START TRANSACTION;
SELECT name, review_count, avg_rating FROM v_spot_cards WHERE slug = 'calasiao-church';
INSERT INTO reviews (user_id, spot_id, rating, body)
VALUES ((SELECT user_id FROM users WHERE email = 'demo@panel.test'),
        (SELECT spot_id FROM tourist_spots WHERE slug = 'calasiao-church'),
        5, 'Test review written by test case T06.');
SELECT name, review_count, avg_rating FROM v_spot_cards WHERE slug = 'calasiao-church';
ROLLBACK;

-- ══ T07 · DELETE with CASCADE: a spot takes its photos and activities with it ══
-- Account: tara_admin
-- Shows: ON DELETE CASCADE on spot_images and spot_activities.
-- Expected: before 1 photo and 3 activities, after 0 and 0; rolled back.
START TRANSACTION;
SET @spot := (SELECT spot_id FROM tourist_spots WHERE slug = 'mount-balungao');
SELECT (SELECT COUNT(*) FROM spot_images WHERE spot_id = @spot) AS photos_before,
       (SELECT COUNT(*) FROM spot_activities WHERE spot_id = @spot) AS activities_before;
DELETE FROM tourist_spots WHERE spot_id = @spot;
SELECT (SELECT COUNT(*) FROM spot_images WHERE spot_id = @spot) AS photos_after,
       (SELECT COUNT(*) FROM spot_activities WHERE spot_id = @spot) AS activities_after;
ROLLBACK;

-- ══ T08 · DELETE blocked by RESTRICT: a town that still has spots ══
-- Account: tara_admin
-- Shows: ON DELETE RESTRICT protects Bolinao's spots, delicacy and tours: the DELETE is refused.
-- Expected: error 1451 (Cannot delete or update a parent row). MariaDB names the first foreign key it checks (here fk_delicacies_municipality: Bolinao's Binungey).
DELETE FROM municipalities WHERE slug = 'bolinao';

-- ══ T09 · CHECK rule: a rating outside 1–5 ══
-- Account: tara_admin
-- Shows: the database itself rejects bad values, whatever the app does.
-- Expected: error 4025 (CONSTRAINT chk_reviews_rating failed).
INSERT INTO reviews (user_id, spot_id, rating, body)
VALUES ((SELECT user_id FROM users WHERE email = 'demo@panel.test'),
        (SELECT spot_id FROM tourist_spots WHERE slug = 'calasiao-church'),
        6, 'A rating of six is not allowed.');

-- ══ T10 · UNIQUE rule: a second review of the same spot ══
-- Account: tara_admin
-- Shows: UNIQUE (user_id, spot_id): one review per user per spot. The demo user already reviewed Patar Beach.
-- Expected: error 1062 (Duplicate entry … for key 'uq_reviews_user_spot').
INSERT INTO reviews (user_id, spot_id, rating, body)
VALUES ((SELECT user_id FROM users WHERE email = 'demo@panel.test'),
        (SELECT spot_id FROM tourist_spots WHERE slug = 'patar-beach'),
        4, 'A second review of the same spot.');

-- ══ T11 · FOREIGN KEY: a spot in a town that doesn't exist ══
-- Account: tara_admin
-- Shows: a child row can't point to a missing parent.
-- Expected: error 1452 (Cannot add or update a child row) on fk_tourist_spots_municipality.
INSERT INTO tourist_spots (municipality_id, category_id, slug, name, short_desc, description, image)
VALUES (9999, (SELECT category_id FROM categories WHERE slug = 'nature'),
        'nowhere-falls', 'Nowhere Falls', 'A test row.', 'Town 9999 does not exist.', 'assets/images/added/placeholder.svg');

-- ══ T12 · TRIGGER: a booking in the past ══
-- Account: tara_admin
-- Shows: a CHECK can't use CURDATE(), so a BEFORE INSERT trigger enforces "book at least a day ahead".
-- Expected: error 1644 "Tours must be booked at least one day in advance."
INSERT INTO bookings (reference, tour_id, slot_id, tour_date, adults, unit_price, total,
                      contact_name, contact_email, contact_phone, booked_at)
VALUES ('TPGTEST01', (SELECT tour_id FROM tours WHERE slug = 'hundred-islands'),
        (SELECT slot_id FROM time_slots WHERE start_time = '08:00:00'),
        '2026-01-01', 1, 1200, 1200, 'Test Guest', 'guest@example.com', '+63 900 000 0000', '2026-12-18 10:00:00');

-- ══ T13 · STORED PROCEDURE: cancel a booking, then read the audit log ══
-- Account: tara_admin
-- Shows: sp_cancel_booking checks the owner and status; the BEFORE UPDATE trigger stamps cancelled_at; the AFTER UPDATE trigger writes audit_log.
-- Expected: the booking becomes cancelled with a cancelled_at time, and 1 audit_log row (UPDATE on bookings); rolled back.
START TRANSACTION;
SET @user := (SELECT user_id FROM users WHERE email = 'demo@panel.test');
SET @booking := (SELECT booking_id FROM bookings WHERE reference = 'TPGE4F5G6');
CALL sp_cancel_booking(@booking, @user);
SELECT reference, status, cancelled_at IS NOT NULL AS has_cancelled_at FROM bookings WHERE booking_id = @booking;
SELECT table_name, action, JSON_VALUE(old_values, '$.status') AS old_status, JSON_VALUE(new_values, '$.status') AS new_status
FROM audit_log WHERE table_name = 'bookings' AND record_id = @booking;
ROLLBACK;

-- ══ T14 · STORED PROCEDURE: spots within 30 km of Dagupan Cathedral ══
-- Account: tara_admin
-- Shows: sp_nearby_spots + fn_distance_km (Haversine distance). Spots without coordinates are left out.
-- Expected: 3 rows, nearest first: Lingayen Gulf Beach, Pangasinan Provincial Capitol, Manaoag Church.
CALL sp_nearby_spots('dagupan-cathedral', 30);

-- ══ T15 · SECURITY: the reporting account can't read e-mails ══
-- Account: tara_report
-- Shows: a column-level grant: tara_report may read some users columns but not email or password_hash. Log in to phpMyAdmin as tara_report (password CHANGE_ME_report) for this one.
-- Expected: the first SELECT works (3 rows); the second fails with error 1143 (SELECT command denied … for column 'email').
SELECT user_id, first_name, city FROM tara_pangasinan.users ORDER BY user_id LIMIT 3;
SELECT email FROM tara_pangasinan.users LIMIT 1;
