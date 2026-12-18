-- ─────────────────────────────────────────────────────────────────────────────
-- Query pack 07 — Transactions, isolation and locking (ACID)
-- Q73–Q75 need TWO connections at the same time. scripts/run-queries.ps1 runs
-- "-- @session A" in the background and "-- @session B" one second later.
-- By hand: open two phpMyAdmin SQL tabs (or two mysql windows) and run A's
-- statements in the first tab, B's in the second, in the order shown.
-- ─────────────────────────────────────────────────────────────────────────────

USE tara_pangasinan;

-- ── Q70 · Isolation level and autocommit ──
-- Concept: InnoDB's default isolation is REPEATABLE READ; autocommit = 1 makes every statement its own transaction.
-- Expected: 1 row.
SELECT @@tx_isolation AS isolation_level, @@autocommit AS autocommit, @@innodb_lock_wait_timeout AS lock_wait_timeout_s;

-- ── Q71 · Savepoints: undo part of a transaction ──
-- Concept: START TRANSACTION → booking → SAVEPOINT → add-ons → ROLLBACK TO SAVEPOINT → only the add-ons are undone.
-- Expected: 2 add-ons before the partial rollback, 0 after, the booking still there; nothing left after the final ROLLBACK (1 row).
START TRANSACTION;
INSERT INTO bookings
    (reference, user_id, tour_id, slot_id, tour_date, adults, unit_price, total,
     contact_name, contact_email, contact_phone, booked_at)
SELECT 'TPGDEMO07', 1, tour_id, 1, '2030-02-01', 2, price_per_guest, price_per_guest * 2,
       'Demo User', 'demo@panel.test', '0917 000 0000', '2026-12-01 10:00:00'
FROM tours WHERE slug = 'patar-beach';
SET @booking := LAST_INSERT_ID();
SAVEPOINT after_booking;
INSERT INTO booking_addons (booking_id, addon_id, price_charged)
    SELECT @booking, addon_id, price FROM addons WHERE code IN ('snorkel', 'photo');
SELECT 'before ROLLBACK TO' AS step,
       (SELECT COUNT(*) FROM bookings WHERE booking_id = @booking) AS booking_rows,
       (SELECT COUNT(*) FROM booking_addons WHERE booking_id = @booking) AS addon_rows;
ROLLBACK TO SAVEPOINT after_booking;
SELECT 'after ROLLBACK TO' AS step,
       (SELECT COUNT(*) FROM bookings WHERE booking_id = @booking) AS booking_rows,
       (SELECT COUNT(*) FROM booking_addons WHERE booking_id = @booking) AS addon_rows;
ROLLBACK;  -- in the app this would be COMMIT
SELECT 'after ROLLBACK' AS step, COUNT(*) AS booking_rows FROM bookings WHERE reference = 'TPGDEMO07';

-- ── Q72 · Atomicity: one failed statement, the whole unit is rolled back ──
-- Concept: the app's pattern — any error inside the transaction → ROLLBACK, so no booking exists without its add-ons.
-- Expected: error 1452 for the unknown add-on (id 999); after ROLLBACK there is no half-written booking (count 0, 1 row).
START TRANSACTION;
INSERT INTO bookings
    (reference, user_id, tour_id, slot_id, tour_date, adults, unit_price, total,
     contact_name, contact_email, contact_phone, booked_at)
SELECT 'TPGDEMO08', 1, tour_id, 1, '2030-02-01', 2, price_per_guest, price_per_guest * 2,
       'Demo User', 'demo@panel.test', '0917 000 0000', '2026-12-01 10:00:00'
FROM tours WHERE slug = 'patar-beach';
INSERT INTO booking_addons (booking_id, addon_id, price_charged) VALUES (LAST_INSERT_ID(), 999, 100);
ROLLBACK;
SELECT COUNT(*) AS half_written_bookings FROM bookings WHERE reference = 'TPGDEMO08';

-- ── Q73 · Isolation: no dirty reads ──
-- Concept: session B cannot see a row session A has inserted but not committed.
-- Expected: B counts 0 saved Sky Plaza rows while A's insert is uncommitted (1 row).
-- @session A
START TRANSACTION;
INSERT INTO saved_spots (user_id, spot_id, saved_at)
VALUES (1, (SELECT spot_id FROM tourist_spots WHERE slug = 'sky-plaza'), '2026-12-01 10:00:00');
SELECT 'A: inserted, not committed' AS step, COUNT(*) AS rows_visible_to_A
FROM saved_spots WHERE spot_id = (SELECT spot_id FROM tourist_spots WHERE slug = 'sky-plaza');
DO SLEEP(3);
ROLLBACK;
-- @session B
SELECT 'B: reads while A is open' AS step, COUNT(*) AS rows_visible_to_B
FROM saved_spots WHERE spot_id = (SELECT spot_id FROM tourist_spots WHERE slug = 'sky-plaza');

-- ── Q74 · Locking: SELECT … FOR UPDATE makes a second writer wait ──
-- Concept: the booking capacity check locks the tour row; B's plain read is not blocked (MVCC), B's locking read times out (1205), and succeeds once A ends.
-- Expected: B reads the row at once, gets error 1205 while A holds the lock, then locks it after A finishes (1 row).
-- @session A
START TRANSACTION;
SELECT 'A: locked' AS step, slug, max_guests_per_slot FROM tours WHERE slug = 'tondol-beach' FOR UPDATE;
DO SLEEP(4);
ROLLBACK;
-- @session B
SET SESSION innodb_lock_wait_timeout = 1;
SELECT 'B: plain read' AS step, slug, max_guests_per_slot FROM tours WHERE slug = 'tondol-beach';
START TRANSACTION;
SELECT 'B: locking read' AS step, slug FROM tours WHERE slug = 'tondol-beach' FOR UPDATE;
ROLLBACK;
DO SLEEP(4);
START TRANSACTION;
SELECT 'B: locking read after A' AS step, slug FROM tours WHERE slug = 'tondol-beach' FOR UPDATE;
ROLLBACK;

-- ── Q75 · The capacity check the booking API runs ──
-- Concept: inside one transaction, lock the tour, sum the guests already booked for the slot, compare with the limit.
-- Expected: 1 row (Tondol Beach, 10 May 2027, 1 PM: 30-guest limit, 0 booked).
START TRANSACTION;
SELECT max_guests_per_slot INTO @cap FROM tours WHERE slug = 'tondol-beach' FOR UPDATE;
SELECT @cap AS slot_limit,
       COALESCE(SUM(b.adults + b.children), 0) AS already_booked,
       @cap - COALESCE(SUM(b.adults + b.children), 0) AS places_left,
       IF(@cap - COALESCE(SUM(b.adults + b.children), 0) >= 3, 'accept 3 guests', 'reject: slot full') AS decision
FROM bookings b
JOIN tours t ON t.tour_id = b.tour_id
WHERE t.slug = 'tondol-beach' AND b.tour_date = '2027-05-10' AND b.slot_id = 3 AND b.status <> 'cancelled';
COMMIT;
