-- ─────────────────────────────────────────────────────────────────────────────
-- Query pack 01 — CRUD
-- Create / read / update / delete on every main entity, plus the five
-- integrity errors the schema must raise (1451, 1452, 1062, 4025, 1644).
-- Every write runs inside START TRANSACTION … ROLLBACK, so the pack can run
-- any number of times without changing the seeded data. Generated ids are
-- never printed: AUTO_INCREMENT is not transactional, so a rolled-back insert
-- still uses up an id and the number would differ on every run.
-- ─────────────────────────────────────────────────────────────────────────────

USE tara_pangasinan;

-- ── Q01 · CREATE: a tourist spot with its fees and activities in one transaction ──
-- Concept: multi-table INSERT; LAST_INSERT_ID() links the child rows; FK lookups by slug (candidate key).
-- Expected: 1 row with 2 fees and 2 activities; after ROLLBACK the spot is gone (count 0, 1 row).
START TRANSACTION;
INSERT INTO tourist_spots
    (municipality_id, category_id, slug, name, short_desc, description, image, is_open_24h)
VALUES
    ((SELECT municipality_id FROM municipalities WHERE slug = 'mangatarem'),
     (SELECT category_id FROM categories WHERE slug = 'nature'),
     'demo-test-spot', 'Demo Test Spot', 'A temporary row for the CRUD demo.',
     'Inserted only to demonstrate CREATE, then rolled back.', 'assets/images/nature/demo.jpg', 0);
SET @spot := LAST_INSERT_ID();
INSERT INTO spot_fees (spot_id, fee_label, amount_min) VALUES (@spot, 'Adult', 50), (@spot, 'Child', 25);
INSERT INTO spot_activities (spot_id, activity_id)
    SELECT @spot, activity_id FROM activities WHERE slug IN ('hiking', 'photography');
SELECT ts.slug, m.name AS municipality, c.name AS category,
       (SELECT COUNT(*) FROM spot_fees f WHERE f.spot_id = ts.spot_id) AS fees,
       (SELECT GROUP_CONCAT(a.name ORDER BY a.name SEPARATOR ', ')
          FROM spot_activities sa JOIN activities a ON a.activity_id = sa.activity_id
         WHERE sa.spot_id = ts.spot_id) AS activities
FROM tourist_spots ts
JOIN municipalities m ON m.municipality_id = ts.municipality_id
JOIN categories c ON c.category_id = ts.category_id
WHERE ts.slug = 'demo-test-spot';
ROLLBACK;
SELECT COUNT(*) AS demo_spots_after_rollback FROM tourist_spots WHERE slug = 'demo-test-spot';

-- ── Q02 · READ: a municipality's full profile ──
-- Concept: READ across five tables; scalar subqueries count each child table.
-- Expected: 1 row (Bolinao: 5 spots, no delicacy, no festival).
SELECT
    m.name AS municipality,
    d.name AS district,
    m.lgu_type,
    (SELECT population FROM municipality_populations mp
      WHERE mp.municipality_id = m.municipality_id AND mp.census_year = 2024) AS population_2024,
    (SELECT COUNT(*) FROM tourist_spots ts WHERE ts.municipality_id = m.municipality_id) AS spots,
    (SELECT COUNT(*) FROM delicacies dl WHERE dl.municipality_id = m.municipality_id) AS delicacies,
    (SELECT COUNT(*) FROM festivals fe WHERE fe.municipality_id = m.municipality_id) AS festivals
FROM municipalities m
JOIN districts d ON d.district_id = m.district_id
WHERE m.slug = 'bolinao';

-- ── Q03 · UPDATE: change a spot's short description, then roll back ──
-- Concept: UPDATE with before/after SELECTs; ROW_COUNT() reports the rows changed.
-- Expected: 1 row changed; the last SELECT shows the original text again (1 row).
START TRANSACTION;
UPDATE tourist_spots SET short_desc = 'UPDATED FOR DEMO — golden sand beach.' WHERE slug = 'patar-beach';
SELECT ROW_COUNT() AS rows_changed;
SELECT slug, short_desc FROM tourist_spots WHERE slug = 'patar-beach';
ROLLBACK;
SELECT slug, short_desc FROM tourist_spots WHERE slug = 'patar-beach';

-- ── Q04 · DELETE blocked: a municipality that still has tourist spots ──
-- Concept: FK ON DELETE RESTRICT protects child rows.
-- Expected: error 1451 (Bolinao has 5 tourist_spots rows).
DELETE FROM municipalities WHERE slug = 'bolinao';

-- ── Q05 · DELETE with CASCADE: a municipality with no content ──
-- Concept: ON DELETE CASCADE removes the census rows with their town; ON DELETE SET NULL would clear a capital reference.
-- Expected: Umingan's 3 census rows go with it (3 before, 0 after, 1 row); rolled back.
START TRANSACTION;
SELECT COUNT(*) AS census_rows_before FROM municipality_populations
 WHERE municipality_id = (SELECT municipality_id FROM municipalities WHERE slug = 'umingan');
SET @town := (SELECT municipality_id FROM municipalities WHERE slug = 'umingan');
DELETE FROM municipalities WHERE municipality_id = @town;
SELECT COUNT(*) AS census_rows_after FROM municipality_populations WHERE municipality_id = @town;
ROLLBACK;

-- ── Q06 · CREATE / UPDATE / DELETE: a delicacy ──
-- Concept: the full write cycle on one row, each step checked with a SELECT.
-- Expected: inserted, price note updated, then deleted (count 0, 1 row); rolled back.
START TRANSACTION;
INSERT INTO delicacies (municipality_id, slug, name, delicacy_type, short_desc, description, image)
VALUES ((SELECT municipality_id FROM municipalities WHERE slug = 'dagupan-city'),
        'demo-delicacy', 'Demo Delicacy', 'Seafood', 'A temporary row for the CRUD demo.',
        'Inserted only to demonstrate CREATE, then rolled back.', 'assets/images/food/demo.jpg');
UPDATE delicacies SET price_note = '₱100 per pack (demo)' WHERE slug = 'demo-delicacy';
SELECT d.slug, d.name, m.name AS municipality, d.price_note
FROM delicacies d JOIN municipalities m ON m.municipality_id = d.municipality_id
WHERE d.slug = 'demo-delicacy';
DELETE FROM delicacies WHERE slug = 'demo-delicacy';
SELECT COUNT(*) AS demo_delicacies_left FROM delicacies WHERE slug = 'demo-delicacy';
ROLLBACK;

-- ── Q07 · UPDATE rejected by CHECK: a festival in month 13 ──
-- Concept: CHECK constraint chk_festivals_month_start (MariaDB error 4025; MySQL 8 uses 3819).
-- Expected: error 4025; the festival keeps month 12 (1 row).
UPDATE festivals SET month_start = 13 WHERE slug = 'puto-festival';
SELECT slug, month_start FROM festivals WHERE slug = 'puto-festival';

-- ── Q08 · CREATE / DELETE a user: CASCADE and SET NULL in action ──
-- Concept: deleting a user CASCADEs to reviews and saved spots but only SET NULLs bookings (sales history is kept).
-- Expected: Maria has 4 reviews, 2 saved spots and 2 bookings; after DELETE: 0, 0, and 2 bookings with user_id NULL (1 row).
START TRANSACTION;
SELECT
    (SELECT COUNT(*) FROM reviews     WHERE user_id = 2) AS reviews,
    (SELECT COUNT(*) FROM saved_spots WHERE user_id = 2) AS saved,
    (SELECT COUNT(*) FROM bookings    WHERE user_id = 2) AS bookings;
DELETE FROM users WHERE email = 'maria@test.com';
SELECT
    (SELECT COUNT(*) FROM reviews     WHERE user_id = 2) AS reviews,
    (SELECT COUNT(*) FROM saved_spots WHERE user_id = 2) AS saved,
    (SELECT COUNT(*) FROM bookings WHERE reference IN ('TPGD4E5F6', 'TPGK1L2M3') AND user_id IS NULL) AS orphaned_bookings_kept;
ROLLBACK;

-- ── Q09 · CREATE rejected: duplicate e-mail ──
-- Concept: UNIQUE constraint uq_users_email (candidate key).
-- Expected: error 1062.
INSERT INTO users (email, password_hash, first_name, last_name)
VALUES ('demo@panel.test', '$2y$12$placeholder.hash.for.the.duplicate.demo.only.xxxxxxxxxx', 'Second', 'Demo');

-- ── Q10 · CREATE / UPDATE / DELETE: a review ──
-- Concept: review write cycle; the spot's rating is derived by v_spot_cards, never stored.
-- Expected: Sky Plaza goes from 0 reviews to 1 review (avg 4.00), then 5.00 after the UPDATE, then back to 0 (1 row).
START TRANSACTION;
INSERT INTO reviews (user_id, spot_id, rating, body, created_at)
VALUES (1, (SELECT spot_id FROM tourist_spots WHERE slug = 'sky-plaza'), 4,
        'Windy viewpoint with a wide view of the valley. (demo)', '2026-12-01 09:00:00');
SELECT slug, review_count, avg_rating FROM v_spot_cards WHERE slug = 'sky-plaza';
UPDATE reviews SET rating = 5
 WHERE user_id = 1 AND spot_id = (SELECT spot_id FROM tourist_spots WHERE slug = 'sky-plaza');
SELECT slug, review_count, avg_rating FROM v_spot_cards WHERE slug = 'sky-plaza';
DELETE FROM reviews
 WHERE user_id = 1 AND spot_id = (SELECT spot_id FROM tourist_spots WHERE slug = 'sky-plaza');
SELECT slug, review_count, avg_rating FROM v_spot_cards WHERE slug = 'sky-plaza';
ROLLBACK;

-- ── Q11 · CREATE rejected: second review of the same spot ──
-- Concept: composite UNIQUE (user_id, spot_id) = one review per user per spot.
-- Expected: error 1062 (the demo user already reviewed Hundred Islands).
INSERT INTO reviews (user_id, spot_id, rating, body)
VALUES (1, (SELECT spot_id FROM tourist_spots WHERE slug = 'hundred-islands'), 5, 'Trying to review the same spot twice.');

-- ── Q12 · CREATE rejected: rating 6 ──
-- Concept: CHECK chk_reviews_rating (rating BETWEEN 1 AND 5).
-- Expected: error 4025.
INSERT INTO reviews (user_id, spot_id, rating, body)
VALUES (1, (SELECT spot_id FROM tourist_spots WHERE slug = 'sky-plaza'), 6, 'Six stars is not a valid rating.');

-- ── Q13 · CREATE: a booking with two add-ons, in one transaction ──
-- Concept: parent + child INSERTs commit or roll back together (atomicity); prices are snapshotted.
-- Expected: 1 booking row, 2 add-ons, total = (1,200 + 250 + 450) × 3 = 5,700; nothing left after ROLLBACK (count 0, 1 row).
START TRANSACTION;
INSERT INTO bookings
    (reference, user_id, tour_id, slot_id, tour_date, adults, children, infants,
     unit_price, discount, total, status, contact_name, contact_email, contact_phone, booked_at)
SELECT 'TPGDEMO01', 1, t.tour_id, 2, '2030-01-15', 2, 1, 0,
       t.price_per_guest, 0, (t.price_per_guest + 250 + 450) * 3, 'upcoming',
       'Demo User', 'demo@panel.test', '0917 000 0000', '2026-12-01 10:00:00'
FROM tours t WHERE t.slug = 'hundred-islands';
SET @booking := LAST_INSERT_ID();
INSERT INTO booking_addons (booking_id, addon_id, price_charged)
    SELECT @booking, addon_id, price FROM addons WHERE code IN ('snorkel', 'lunch');
SELECT reference, tour_name, tour_date, paying_guests, unit_price, addon_price_per_guest, addon_names, total
FROM v_booking_details WHERE reference = 'TPGDEMO01';
ROLLBACK;
SELECT COUNT(*) AS demo_bookings_after_rollback FROM bookings WHERE reference = 'TPGDEMO01';

-- ── Q14 · CREATE rejected by trigger: a booking in the past ──
-- Concept: BEFORE INSERT trigger trg_bookings_bi_validate SIGNALs (a CHECK cannot use CURDATE()).
-- Expected: error 1644 "Tours must be booked at least one day in advance."
INSERT INTO bookings
    (reference, user_id, tour_id, slot_id, tour_date, adults, unit_price, total,
     contact_name, contact_email, contact_phone, booked_at)
VALUES ('TPGDEMO02', 1, 1, 2, '2020-01-15', 2, 1200, 2400,
        'Demo User', 'demo@panel.test', '0917 000 0000', '2026-12-01 10:00:00');

-- ── Q15 · CREATE rejected: a child row whose parent does not exist ──
-- Concept: FK fk_bookings_tour — tour 999 does not exist.
-- Expected: error 1452.
INSERT INTO bookings
    (reference, user_id, tour_id, slot_id, tour_date, adults, unit_price, total,
     contact_name, contact_email, contact_phone, booked_at)
VALUES ('TPGDEMO03', 1, 999, 2, '2030-01-15', 2, 1200, 2400,
        'Demo User', 'demo@panel.test', '0917 000 0000', '2026-12-01 10:00:00');

-- ── Q16 · UPDATE rejected by trigger: reopening a completed booking ──
-- Concept: BEFORE UPDATE trigger enforces the state machine upcoming → completed | cancelled.
-- Expected: error 1644; booking TPGA1B2C3 stays completed (1 row).
UPDATE bookings SET status = 'upcoming' WHERE reference = 'TPGA1B2C3';
SELECT reference, status FROM bookings WHERE reference = 'TPGA1B2C3';

-- ── Q17 · CREATE / DELETE: save and unsave a spot ──
-- Concept: junction table with a composite PRIMARY KEY (user_id, spot_id); saving twice is a 1062.
-- Expected: 1 row after saving, error 1062 on the second save, count 0 after the DELETE (1 row).
START TRANSACTION;
INSERT INTO saved_spots (user_id, spot_id, saved_at)
VALUES (1, (SELECT spot_id FROM tourist_spots WHERE slug = 'tayug-sunflower'), '2026-12-01 10:00:00');
SELECT u.first_name, s.name AS saved_spot
FROM saved_spots ss JOIN users u ON u.user_id = ss.user_id JOIN tourist_spots s ON s.spot_id = ss.spot_id
WHERE ss.user_id = 1 AND s.slug = 'tayug-sunflower';
INSERT INTO saved_spots (user_id, spot_id, saved_at)
VALUES (1, (SELECT spot_id FROM tourist_spots WHERE slug = 'tayug-sunflower'), '2026-12-01 10:05:00');
DELETE FROM saved_spots
 WHERE user_id = 1 AND spot_id = (SELECT spot_id FROM tourist_spots WHERE slug = 'tayug-sunflower');
SELECT COUNT(*) AS still_saved FROM saved_spots
 WHERE user_id = 1 AND spot_id = (SELECT spot_id FROM tourist_spots WHERE slug = 'tayug-sunflower');
ROLLBACK;
