-- ─────────────────────────────────────────────────────────────────────────────
-- Tara Pangasinan — Demo Data Seed (users, reviews, saves, bookings, contacts)
-- Every timestamp below is a fixed literal — never NOW() — so query results
-- captured for docs/DBA/03-QUERY-PACK.md never drift (handoff finding #23).
-- Run this BEFORE sql/08_triggers.sql: the date-validating trigger would
-- reject these past-dated "completed" bookings (handoff §4.8).
-- "Today" for the purposes of this seed is 2026-12-09 (the handoff date):
-- completed bookings are dated before it, upcoming/cancelled ones after it.
-- ─────────────────────────────────────────────────────────────────────────────

USE tara_pangasinan;

-- ─── Users ──────────────────────────────────────────────────────────────────
-- All ten share the documented demo password 'panelpass1' (one bcrypt hash,
-- generated with PHP password_hash and checked with password_verify).
-- The hash copied from sql/legacy/seed-demo.sql did NOT verify against
-- 'panelpass1', so the demo login never worked; replaced 2026-12-12.
INSERT INTO users (email, password_hash, first_name, last_name, phone, city, bio, created_at) VALUES
    ('demo@panel.test',  '$2y$12$BB1O5z7aM998IOX7Qh/9kuQPiAcIls9iM/25OHYOpIGgS.7XTGA8e', 'Demo',  'User',       '+63 917 000 0000', 'Dagupan City, Pangasinan',  'Test account for panel demonstration.',   '2026-01-05 09:00:00'),
    ('maria@test.com',   '$2y$12$BB1O5z7aM998IOX7Qh/9kuQPiAcIls9iM/25OHYOpIGgS.7XTGA8e', 'Maria', 'Santos',     '+63 918 111 2222', 'Alaminos City, Pangasinan', 'I love island hopping!',                  '2026-01-10 10:15:00'),
    ('juan@test.com',    '$2y$12$BB1O5z7aM998IOX7Qh/9kuQPiAcIls9iM/25OHYOpIGgS.7XTGA8e', 'Juan',  'dela Cruz',  '+63 919 333 4444', 'Lingayen, Pangasinan',      'Proud Pangasinanon.',                     '2026-01-18 14:30:00'),
    ('anna@test.com',    '$2y$12$BB1O5z7aM998IOX7Qh/9kuQPiAcIls9iM/25OHYOpIGgS.7XTGA8e', 'Anna',  'Reyes',      '+63 920 555 6666', 'Bolinao, Pangasinan',       'Nature photographer.',                    '2026-02-02 08:45:00'),
    ('carlo@test.com',   '$2y$12$BB1O5z7aM998IOX7Qh/9kuQPiAcIls9iM/25OHYOpIGgS.7XTGA8e', 'Carlo', 'Garcia',     '+63 921 777 8888', 'Dagupan City, Pangasinan',  'Food and travel enthusiast.',             '2026-02-14 16:00:00'),
    ('liza@test.com',    '$2y$12$BB1O5z7aM998IOX7Qh/9kuQPiAcIls9iM/25OHYOpIGgS.7XTGA8e', 'Liza',  'Fernandez',  '+63 922 123 4567', 'San Carlos City, Pangasinan','Weekend road-tripper.',                   '2026-03-01 11:20:00'),
    ('mark@test.com',    '$2y$12$BB1O5z7aM998IOX7Qh/9kuQPiAcIls9iM/25OHYOpIGgS.7XTGA8e', 'Mark',  'Villanueva', '+63 923 234 5678', 'Urdaneta City, Pangasinan', 'Hiking and trekking fan.',                '2026-03-15 09:40:00'),
    ('grace@test.com',   '$2y$12$BB1O5z7aM998IOX7Qh/9kuQPiAcIls9iM/25OHYOpIGgS.7XTGA8e', 'Grace', 'Tamayo',     '+63 924 345 6789', 'Calasiao, Pangasinan',      'Always hunting for local delicacies.',    '2026-04-02 13:10:00'),
    ('paolo@test.com',   '$2y$12$BB1O5z7aM998IOX7Qh/9kuQPiAcIls9iM/25OHYOpIGgS.7XTGA8e', 'Paolo', 'Ramos',      '+63 925 456 7890', 'Villasis, Pangasinan',      'First-time solo traveler.',               '2026-04-20 15:50:00'),
    ('jenny@test.com',   '$2y$12$BB1O5z7aM998IOX7Qh/9kuQPiAcIls9iM/25OHYOpIGgS.7XTGA8e', 'Jenny', 'Castro',     '+63 926 567 8901', 'Anda, Pangasinan',          'Beach person through and through.',       '2026-05-05 17:25:00');

-- ─── Reviews ────────────────────────────────────────────────────────────────
-- Spread across 11 of the 14 spots. saint-james-bolinao, sky-plaza and
-- tayug-sunflower are left with 0 reviews on purpose, for the
-- LEFT JOIN … IS NULL "spots with no reviews" query (handoff §5.4).
INSERT INTO reviews (user_id, spot_id, rating, body, created_at) VALUES
    ((SELECT user_id FROM users WHERE email='demo@panel.test'),  (SELECT spot_id FROM tourist_spots WHERE slug='hundred-islands'), 5, 'Absolutely breathtaking! The island hopping tour was the highlight of my Pangasinan trip. Crystal clear waters everywhere.', '2026-02-01 10:00:00'),
    ((SELECT user_id FROM users WHERE email='maria@test.com'),   (SELECT spot_id FROM tourist_spots WHERE slug='hundred-islands'), 4, 'Beautiful place, worth every peso. The kayaking around the smaller islands was fantastic. Bring sunscreen, the sun is brutal.', '2026-02-05 09:30:00'),
    ((SELECT user_id FROM users WHERE email='juan@test.com'),    (SELECT spot_id FROM tourist_spots WHERE slug='hundred-islands'), 5, 'One of the best national parks in the Philippines. The snorkeling was amazing and the water is incredibly clear.', '2026-02-10 14:00:00'),
    ((SELECT user_id FROM users WHERE email='anna@test.com'),    (SELECT spot_id FROM tourist_spots WHERE slug='hundred-islands'), 5, 'Went for the sunrise boat ride and it did not disappoint. Governor''s Island has the best viewpoint.', '2026-02-18 07:15:00'),
    ((SELECT user_id FROM users WHERE email='carlo@test.com'),   (SELECT spot_id FROM tourist_spots WHERE slug='hundred-islands'), 4, 'Great day trip from Dagupan. Boat fare felt a bit steep during the weekend but the islands make up for it.', '2026-03-02 11:45:00'),
    ((SELECT user_id FROM users WHERE email='liza@test.com'),    (SELECT spot_id FROM tourist_spots WHERE slug='hundred-islands'), 3, 'Nice but very crowded when we went. Would recommend a weekday visit instead.', '2026-03-10 16:20:00'),

    ((SELECT user_id FROM users WHERE email='demo@panel.test'),  (SELECT spot_id FROM tourist_spots WHERE slug='patar-beach'), 5, 'Golden sand that stretches for miles with barely anyone around. Watched the most incredible sunset here.', '2026-02-20 18:00:00'),
    ((SELECT user_id FROM users WHERE email='maria@test.com'),   (SELECT spot_id FROM tourist_spots WHERE slug='patar-beach'), 5, 'Hidden gem of Pangasinan! Perfect for camping overnight. Bring your own supplies, stores are limited nearby.', '2026-03-05 19:10:00'),
    ((SELECT user_id FROM users WHERE email='carlo@test.com'),   (SELECT spot_id FROM tourist_spots WHERE slug='patar-beach'), 4, 'ATV rentals along the sand dunes were a fun add-on. Sunset views live up to the hype.', '2026-03-22 17:40:00'),
    ((SELECT user_id FROM users WHERE email='grace@test.com'),   (SELECT spot_id FROM tourist_spots WHERE slug='patar-beach'), 4, 'Quiet on a weekday afternoon. The cottage rentals are affordable for a group.', '2026-04-08 15:00:00'),

    ((SELECT user_id FROM users WHERE email='anna@test.com'),    (SELECT spot_id FROM tourist_spots WHERE slug='bolinao-falls'), 5, 'Stunning tiered waterfalls surrounded by lush greenery. The water is refreshing after the long drive.', '2026-02-25 13:30:00'),
    ((SELECT user_id FROM users WHERE email='mark@test.com'),    (SELECT spot_id FROM tourist_spots WHERE slug='bolinao-falls'), 4, 'Peaceful and serene on a weekday morning. Pack a picnic and spend the whole day here.', '2026-03-12 12:00:00'),
    ((SELECT user_id FROM users WHERE email='paolo@test.com'),   (SELECT spot_id FROM tourist_spots WHERE slug='bolinao-falls'), 5, 'Multiple tiers to jump from. Life vests provided for non-swimmers made it very accessible.', '2026-04-01 10:45:00'),
    ((SELECT user_id FROM users WHERE email='jenny@test.com'),   (SELECT spot_id FROM tourist_spots WHERE slug='bolinao-falls'), 3, 'Pretty, but the entrance fee felt high for such a short visit.', '2026-04-15 09:20:00'),

    ((SELECT user_id FROM users WHERE email='juan@test.com'),    (SELECT spot_id FROM tourist_spots WHERE slug='enchanted-cave'), 4, 'The cave pool inside is magical, the light filtering through creates a beautiful blue glow.', '2026-03-01 11:00:00'),
    ((SELECT user_id FROM users WHERE email='liza@test.com'),    (SELECT spot_id FROM tourist_spots WHERE slug='enchanted-cave'), 4, 'Guide was knowledgeable. Gets crowded on weekends so go early in the morning.', '2026-03-18 14:50:00'),
    ((SELECT user_id FROM users WHERE email='grace@test.com'),   (SELECT spot_id FROM tourist_spots WHERE slug='enchanted-cave'), 5, 'Unique experience swimming inside an actual cave. Water was cool and refreshing.', '2026-04-05 13:15:00'),

    ((SELECT user_id FROM users WHERE email='anna@test.com'),    (SELECT spot_id FROM tourist_spots WHERE slug='cape-bolinao'), 5, 'Spectacular 360-degree view from the top! The lighthouse dates back to 1903.', '2026-03-08 16:30:00'),
    ((SELECT user_id FROM users WHERE email='mark@test.com'),    (SELECT spot_id FROM tourist_spots WHERE slug='cape-bolinao'), 4, 'The climb is worth it, bring water and comfortable shoes for the stairs.', '2026-03-25 10:10:00'),
    ((SELECT user_id FROM users WHERE email='demo@panel.test'),  (SELECT spot_id FROM tourist_spots WHERE slug='cape-bolinao'), 4, 'Great sunset viewpoint. Small entrance fee to climb is worth it for the view.', '2026-04-12 17:00:00'),

    ((SELECT user_id FROM users WHERE email='maria@test.com'),   (SELECT spot_id FROM tourist_spots WHERE slug='lingayen-gulf'), 5, 'Beautiful historical beach. Standing where the allied forces landed in 1945 gave me goosebumps.', '2026-03-14 08:00:00'),
    ((SELECT user_id FROM users WHERE email='liza@test.com'),    (SELECT spot_id FROM tourist_spots WHERE slug='lingayen-gulf'), 4, 'The boulevard area is great for an evening walk with seafood restaurants nearby.', '2026-03-28 18:30:00'),
    ((SELECT user_id FROM users WHERE email='jenny@test.com'),   (SELECT spot_id FROM tourist_spots WHERE slug='lingayen-gulf'), 4, 'Long gray sand beach, very relaxing at sunrise. Free entrance too.', '2026-04-10 06:30:00'),
    ((SELECT user_id FROM users WHERE email='carlo@test.com'),   (SELECT spot_id FROM tourist_spots WHERE slug='lingayen-gulf'), 3, 'Nice history but the beach itself is a bit rocky in some parts.', '2026-04-22 15:00:00'),

    ((SELECT user_id FROM users WHERE email='juan@test.com'),    (SELECT spot_id FROM tourist_spots WHERE slug='manaoag-church'), 4, 'Deeply moving experience for Catholic pilgrims. The basilica is grand and peaceful.', '2026-03-20 07:00:00'),
    ((SELECT user_id FROM users WHERE email='grace@test.com'),   (SELECT spot_id FROM tourist_spots WHERE slug='manaoag-church'), 5, 'Visit on a weekday to avoid the massive crowds. The souvenir shops have nice items.', '2026-04-03 09:15:00'),
    ((SELECT user_id FROM users WHERE email='paolo@test.com'),   (SELECT spot_id FROM tourist_spots WHERE slug='manaoag-church'), 4, 'Dress modestly, shorts are not allowed inside. Worth the trip regardless of faith.', '2026-04-18 11:30:00'),

    ((SELECT user_id FROM users WHERE email='mark@test.com'),    (SELECT spot_id FROM tourist_spots WHERE slug='cabongaoan-beach'), 5, 'The Death Pool at low tide is a must-try. Bring your own camping gear if staying overnight.', '2026-03-30 14:00:00'),
    ((SELECT user_id FROM users WHERE email='anna@test.com'),    (SELECT spot_id FROM tourist_spots WHERE slug='cabongaoan-beach'), 4, 'White sand and clear water, far less crowded than the usual tourist spots.', '2026-04-14 12:30:00'),
    ((SELECT user_id FROM users WHERE email='jenny@test.com'),   (SELECT spot_id FROM tourist_spots WHERE slug='cabongaoan-beach'), 5, 'Perfect beach camping weekend. Cautious of the tidal pool at high tide though.', '2026-04-29 16:45:00'),

    ((SELECT user_id FROM users WHERE email='liza@test.com'),    (SELECT spot_id FROM tourist_spots WHERE slug='tambobong-beach'), 5, 'A fantastic hidden gem. Hired a boat to Colibra Island and it was unforgettable.', '2026-04-06 10:00:00'),
    ((SELECT user_id FROM users WHERE email='paolo@test.com'),   (SELECT spot_id FROM tourist_spots WHERE slug='tambobong-beach'), 4, 'Fresh seafood straight from the local fishermen. Uncrowded even on a Saturday.', '2026-04-21 13:00:00'),
    ((SELECT user_id FROM users WHERE email='demo@panel.test'),  (SELECT spot_id FROM tourist_spots WHERE slug='tambobong-beach'), 4, 'Peaceful fishing village vibe. Resort fees vary so ask ahead before booking a cottage.', '2026-05-02 15:30:00'),

    ((SELECT user_id FROM users WHERE email='carlo@test.com'),   (SELECT spot_id FROM tourist_spots WHERE slug='tondol-beach'), 5, 'Walked the sandbar all the way to Tanduyong Island at low tide, amazing experience.', '2026-04-09 09:00:00'),
    ((SELECT user_id FROM users WHERE email='grace@test.com'),   (SELECT spot_id FROM tourist_spots WHERE slug='tondol-beach'), 4, 'Very safe for kids, the water is extremely shallow for a long stretch.', '2026-04-24 11:15:00'),
    ((SELECT user_id FROM users WHERE email='juan@test.com'),    (SELECT spot_id FROM tourist_spots WHERE slug='tondol-beach'), 5, 'One of the longest sandbars I have seen in the province. Bring a wide-brim hat.', '2026-05-06 10:40:00'),
    ((SELECT user_id FROM users WHERE email='mark@test.com'),    (SELECT spot_id FROM tourist_spots WHERE slug='tondol-beach'), 4, 'Great for a day trip from Alaminos. Minimal entrance fee for what you get.', '2026-05-19 14:20:00'),

    ((SELECT user_id FROM users WHERE email='anna@test.com'),    (SELECT spot_id FROM tourist_spots WHERE slug='pangasinan-capitol'), 4, 'Beautifully illuminated at night. The surrounding park is great for a stroll.', '2026-04-11 19:00:00'),
    ((SELECT user_id FROM users WHERE email='maria@test.com'),   (SELECT spot_id FROM tourist_spots WHERE slug='pangasinan-capitol'), 4, 'Neoclassical architecture right by the gulf, worth pairing with a Lingayen Beach visit.', '2026-04-27 17:30:00'),
    ((SELECT user_id FROM users WHERE email='jenny@test.com'),   (SELECT spot_id FROM tourist_spots WHERE slug='pangasinan-capitol'), 3, 'Nice building but not much to do if government offices are closed on your visit.', '2026-05-10 16:00:00');

-- ─── Saved spots ──────────────────────────────────────────────────────────────
INSERT INTO saved_spots (user_id, spot_id, saved_at) VALUES
    ((SELECT user_id FROM users WHERE email='demo@panel.test'),  (SELECT spot_id FROM tourist_spots WHERE slug='hundred-islands'), '2026-02-02 08:00:00'),
    ((SELECT user_id FROM users WHERE email='demo@panel.test'),  (SELECT spot_id FROM tourist_spots WHERE slug='patar-beach'),     '2026-02-21 09:00:00'),
    ((SELECT user_id FROM users WHERE email='maria@test.com'),   (SELECT spot_id FROM tourist_spots WHERE slug='lingayen-gulf'),   '2026-03-15 10:00:00'),
    ((SELECT user_id FROM users WHERE email='maria@test.com'),   (SELECT spot_id FROM tourist_spots WHERE slug='tondol-beach'),    '2026-04-10 11:00:00'),
    ((SELECT user_id FROM users WHERE email='juan@test.com'),    (SELECT spot_id FROM tourist_spots WHERE slug='manaoag-church'),  '2026-03-21 12:00:00'),
    ((SELECT user_id FROM users WHERE email='anna@test.com'),    (SELECT spot_id FROM tourist_spots WHERE slug='cape-bolinao'),    '2026-03-09 13:00:00'),
    ((SELECT user_id FROM users WHERE email='anna@test.com'),    (SELECT spot_id FROM tourist_spots WHERE slug='pangasinan-capitol'), '2026-04-12 14:00:00'),
    ((SELECT user_id FROM users WHERE email='carlo@test.com'),   (SELECT spot_id FROM tourist_spots WHERE slug='hundred-islands'), '2026-03-03 15:00:00'),
    ((SELECT user_id FROM users WHERE email='liza@test.com'),    (SELECT spot_id FROM tourist_spots WHERE slug='lingayen-gulf'),   '2026-03-29 16:00:00'),
    ((SELECT user_id FROM users WHERE email='mark@test.com'),    (SELECT spot_id FROM tourist_spots WHERE slug='bolinao-falls'),   '2026-03-13 17:00:00'),
    ((SELECT user_id FROM users WHERE email='mark@test.com'),    (SELECT spot_id FROM tourist_spots WHERE slug='tondol-beach'),    '2026-05-20 18:00:00'),
    ((SELECT user_id FROM users WHERE email='grace@test.com'),   (SELECT spot_id FROM tourist_spots WHERE slug='patar-beach'),     '2026-04-09 09:30:00'),
    ((SELECT user_id FROM users WHERE email='paolo@test.com'),   (SELECT spot_id FROM tourist_spots WHERE slug='bolinao-falls'),   '2026-04-02 10:30:00'),
    ((SELECT user_id FROM users WHERE email='paolo@test.com'),   (SELECT spot_id FROM tourist_spots WHERE slug='manaoag-church'),  '2026-04-19 11:30:00'),
    ((SELECT user_id FROM users WHERE email='jenny@test.com'),   (SELECT spot_id FROM tourist_spots WHERE slug='cabongaoan-beach'), '2026-04-30 12:30:00'),
    ((SELECT user_id FROM users WHERE email='jenny@test.com'),   (SELECT spot_id FROM tourist_spots WHERE slug='lingayen-gulf'),   '2026-04-11 13:30:00');

-- ─── Bookings ─────────────────────────────────────────────────────────────────
-- 6 completed (2026, past), 6 upcoming (2027-03..2027-06, after the expected
-- presentation), 2 cancelled, 1 guest (user_id NULL). One upcoming booking
-- combines a promo AND an add-on. See booking_addons below.
-- Totals follow the app's pricing rule (api/bookings/create.php):
--   subtotal = (unit_price + SUM(add-on price)) * (adults + children)   -- infants free
--   total    = subtotal - discount                                      -- percent promos: round(subtotal * value / 100)
-- tests/verify.sql checks every row against this rule.
INSERT INTO bookings
    (reference, user_id, tour_id, slot_id, tour_date, adults, children, infants,
     unit_price, promo_code, discount, total, status, contact_name, contact_email, contact_phone, booked_at, cancelled_at)
VALUES
    ('TPGA1B2C3', (SELECT user_id FROM users WHERE email='demo@panel.test'),
     (SELECT tour_id FROM tours WHERE slug='hundred-islands'), (SELECT slot_id FROM time_slots WHERE start_time='08:00:00'),
     '2026-02-14', 2, 1, 0, 1200.00, NULL, 0.00, 3600.00, 'completed', 'Demo User', 'demo@panel.test', '+63 917 000 0000', '2026-01-20 10:00:00', NULL),

    ('TPGD4E5F6', (SELECT user_id FROM users WHERE email='maria@test.com'),
     (SELECT tour_id FROM tours WHERE slug='patar-beach'), (SELECT slot_id FROM time_slots WHERE start_time='13:00:00'),
     '2026-03-20', 2, 0, 0, 800.00, 'TARA10', 160.00, 1440.00, 'completed', 'Maria Santos', 'maria@test.com', '+63 918 111 2222', '2026-02-25 09:00:00', NULL),

    ('TPGG7H8I9', (SELECT user_id FROM users WHERE email='juan@test.com'),
     (SELECT tour_id FROM tours WHERE slug='enchanted-cave'), (SELECT slot_id FROM time_slots WHERE start_time='06:00:00'),
     '2026-05-01', 2, 0, 0, 1500.00, NULL, 0.00, 3000.00, 'completed', 'Juan dela Cruz', 'juan@test.com', '+63 919 333 4444', '2026-04-10 11:00:00', NULL),

    ('TPGJ1K2L3', (SELECT user_id FROM users WHERE email='anna@test.com'),
     (SELECT tour_id FROM tours WHERE slug='cape-bolinao'), (SELECT slot_id FROM time_slots WHERE start_time='08:00:00'),
     '2026-06-15', 1, 1, 0, 700.00, NULL, 0.00, 1400.00, 'completed', 'Anna Reyes', 'anna@test.com', '+63 920 555 6666', '2026-05-20 14:00:00', NULL),

    ('TPGM4N5O6', (SELECT user_id FROM users WHERE email='carlo@test.com'),
     (SELECT tour_id FROM tours WHERE slug='pangasinan-bangus'), (SELECT slot_id FROM time_slots WHERE start_time='13:00:00'),
     '2026-08-10', 2, 0, 0, 450.00, NULL, 0.00, 900.00, 'completed', 'Carlo Garcia', 'carlo@test.com', '+63 921 777 8888', '2026-07-15 16:00:00', NULL),

    ('TPGP7Q8R9', (SELECT user_id FROM users WHERE email='liza@test.com'),
     (SELECT tour_id FROM tours WHERE slug='lingayen-gulf'), (SELECT slot_id FROM time_slots WHERE start_time='06:00:00'),
     '2026-09-22', 2, 2, 0, 500.00, NULL, 0.00, 2000.00, 'completed', 'Liza Fernandez', 'liza@test.com', '+63 922 123 4567', '2026-08-30 08:00:00', NULL),

    ('TPGS1T2U3', (SELECT user_id FROM users WHERE email='mark@test.com'),
     (SELECT tour_id FROM tours WHERE slug='hundred-islands'), (SELECT slot_id FROM time_slots WHERE start_time='08:00:00'),
     '2027-03-05', 3, 0, 0, 1200.00, NULL, 0.00, 5400.00, 'upcoming', 'Mark Villanueva', 'mark@test.com', '+63 923 234 5678', '2026-11-10 09:00:00', NULL),

    ('TPGV4W5X6', (SELECT user_id FROM users WHERE email='grace@test.com'),
     (SELECT tour_id FROM tours WHERE slug='manaoag-church'), (SELECT slot_id FROM time_slots WHERE start_time='08:00:00'),
     '2027-03-20', 2, 0, 0, 400.00, NULL, 0.00, 800.00, 'upcoming', 'Grace Tamayo', 'grace@test.com', '+63 924 345 6789', '2026-11-15 10:30:00', NULL),

    ('TPGY7Z8A9', (SELECT user_id FROM users WHERE email='paolo@test.com'),
     (SELECT tour_id FROM tours WHERE slug='bolinao-falls'), (SELECT slot_id FROM time_slots WHERE start_time='13:00:00'),
     '2027-04-10', 2, 1, 0, 600.00, NULL, 0.00, 1800.00, 'upcoming', 'Paolo Ramos', 'paolo@test.com', '+63 925 456 7890', '2026-11-18 13:00:00', NULL),

    ('TPGB1C2D3', (SELECT user_id FROM users WHERE email='jenny@test.com'),
     (SELECT tour_id FROM tours WHERE slug='tondol-beach'), (SELECT slot_id FROM time_slots WHERE start_time='06:00:00'),
     '2027-05-01', 2, 0, 0, 400.00, 'FIRSTTIME', 270.00, 1530.00, 'upcoming', 'Jenny Castro', 'jenny@test.com', '+63 926 567 8901', '2026-11-20 15:00:00', NULL),

    ('TPGE4F5G6', (SELECT user_id FROM users WHERE email='demo@panel.test'),
     (SELECT tour_id FROM tours WHERE slug='cabongaoan-beach'), (SELECT slot_id FROM time_slots WHERE start_time='08:00:00'),
     '2027-05-20', 1, 1, 1, 450.00, NULL, 0.00, 900.00, 'upcoming', 'Demo User', 'demo@panel.test', '+63 917 000 0000', '2026-11-22 10:00:00', NULL),

    ('TPGH7I8J9', NULL,
     (SELECT tour_id FROM tours WHERE slug='tambobong-beach'), (SELECT slot_id FROM time_slots WHERE start_time='13:00:00'),
     '2027-06-15', 2, 0, 0, 650.00, NULL, 0.00, 1300.00, 'upcoming', 'Rosa Dizon', 'rosa.guest@example.com', '+63 927 000 1111', '2026-11-25 12:00:00', NULL),

    ('TPGK1L2M3', (SELECT user_id FROM users WHERE email='maria@test.com'),
     (SELECT tour_id FROM tours WHERE slug='sky-plaza'), (SELECT slot_id FROM time_slots WHERE start_time='08:00:00'),
     '2027-04-01', 2, 0, 0, 550.00, NULL, 0.00, 1100.00, 'cancelled', 'Maria Santos', 'maria@test.com', '+63 918 111 2222', '2026-10-01 09:00:00', '2026-11-01 10:00:00'),

    ('TPGN4O5P6', (SELECT user_id FROM users WHERE email='juan@test.com'),
     (SELECT tour_id FROM tours WHERE slug='tayug-sunflower'), (SELECT slot_id FROM time_slots WHERE start_time='13:00:00'),
     '2027-03-25', 2, 0, 0, 350.00, NULL, 0.00, 700.00, 'cancelled', 'Juan dela Cruz', 'juan@test.com', '+63 919 333 4444', '2026-09-20 14:00:00', '2026-10-15 14:30:00'),

    ('TPGQ7R8S9', (SELECT user_id FROM users WHERE email='anna@test.com'),
     (SELECT tour_id FROM tours WHERE slug='pangasinan-capitol'), (SELECT slot_id FROM time_slots WHERE start_time='06:00:00'),
     '2027-06-01', 2, 1, 0, 400.00, NULL, 0.00, 3300.00, 'upcoming', 'Anna Reyes', 'anna@test.com', '+63 920 555 6666', '2026-11-28 11:00:00', NULL);

-- ─── Booking add-ons ────────────────────────────────────────────────────────
-- TPGB1C2D3 is the booking that combines a promo (FIRSTTIME, above) with an add-on.
INSERT INTO booking_addons (booking_id, addon_id, price_charged) VALUES
    ((SELECT booking_id FROM bookings WHERE reference='TPGS1T2U3'), (SELECT addon_id FROM addons WHERE code='transport'), 600.00),
    ((SELECT booking_id FROM bookings WHERE reference='TPGB1C2D3'), (SELECT addon_id FROM addons WHERE code='guide'), 500.00),
    ((SELECT booking_id FROM bookings WHERE reference='TPGQ7R8S9'), (SELECT addon_id FROM addons WHERE code='snorkel'), 250.00),
    ((SELECT booking_id FROM bookings WHERE reference='TPGQ7R8S9'), (SELECT addon_id FROM addons WHERE code='lunch'), 450.00);

-- ─── Contact messages ───────────────────────────────────────────────────────
INSERT INTO contact_messages (user_id, first_name, last_name, email, subject, message, ip_address, is_read, submitted_at) VALUES
    ((SELECT user_id FROM users WHERE email='demo@panel.test'), 'Demo', 'User', 'demo@panel.test', 'Question about Hundred Islands tour', 'Is the Hundred Islands tour available on weekdays during the rainy season?', '203.0.113.10', 1, '2026-06-01 10:00:00'),
    (NULL, 'Ricardo', 'Mendoza', 'ricardo.m@example.com', 'Group booking inquiry', 'We are a group of 15 planning a trip to Bolinao in May. Do you offer group discounts for the Enchanted Cave tour?', '203.0.113.21', 1, '2026-06-20 14:30:00'),
    (NULL, 'Sofia', 'Lim', 'sofia.lim@example.com', 'Lost item', 'I think I left my sunglasses at the Patar Beach cottage last weekend. Any way to check with the staff?', '203.0.113.33', 0, '2026-08-05 09:15:00'),
    ((SELECT user_id FROM users WHERE email='grace@test.com'), 'Grace', 'Tamayo', 'grace@test.com', 'Delicacy recommendations', 'Can you recommend where to buy fresh Puto Calasiao early in the morning?', '203.0.113.47', 0, '2026-09-12 08:00:00');
