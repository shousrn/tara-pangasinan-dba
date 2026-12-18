-- ─────────────────────────────────────────────────────────────────────────────
-- Query pack 04 — Subqueries
-- Scalar, IN, EXISTS / NOT EXISTS, ALL, correlated and derived-table
-- subqueries, each answering a question a tourism admin would ask.
-- ─────────────────────────────────────────────────────────────────────────────

USE tara_pangasinan;

-- ── Q37 · Spots rated above the province average ──
-- Concept: scalar subquery in WHERE (computed once, compared with every row).
-- Expected: 8 rows (the province average over all 40 reviews is 4.30).
SELECT name, municipality_name AS town, avg_rating, review_count,
       (SELECT ROUND(AVG(rating), 2) FROM reviews) AS province_avg
FROM v_spot_cards
WHERE avg_rating > (SELECT AVG(rating) FROM reviews)
ORDER BY avg_rating DESC, name;

-- ── Q38 · EXISTS / NOT EXISTS: users who booked but never wrote a review ──
-- Concept: semi-join (EXISTS) and anti-join (NOT EXISTS) — stop at the first matching row.
-- Expected: 1 row showing 0 — every user who booked has also written a review.
SELECT COUNT(*) AS booked_but_never_reviewed
FROM users u
WHERE EXISTS (SELECT 1 FROM bookings b WHERE b.user_id = u.user_id)
  AND NOT EXISTS (SELECT 1 FROM reviews r WHERE r.user_id = u.user_id);

-- ── Q39 · NOT EXISTS: spots nobody has saved yet ──
-- Concept: anti-join with a correlated NOT EXISTS.
-- Expected: 16 rows.
SELECT ts.name, m.name AS town
FROM tourist_spots ts
JOIN municipalities m ON m.municipality_id = ts.municipality_id
WHERE NOT EXISTS (SELECT 1 FROM saved_spots ss WHERE ss.spot_id = ts.spot_id)
ORDER BY ts.name;

-- ── Q40 · Correlated subquery: each town's best-rated spot ──
-- Concept: the inner query re-runs per outer row (per town) and returns that town's top rating.
-- Expected: 7 rows, one per town with a reviewed spot (a tie would show both spots).
SELECT c.municipality_name AS town, c.name AS best_spot, c.avg_rating
FROM v_spot_cards c
WHERE c.avg_rating = (SELECT MAX(c2.avg_rating) FROM v_spot_cards c2
                       WHERE c2.municipality_id = c.municipality_id)
ORDER BY c.avg_rating DESC, town;

-- ── Q41 · IN: festivals held in towns that also have a beach ──
-- Concept: IN (subquery) returning a set of keys.
-- Expected: 3 rows (two in Lingayen, one in Dagupan City).
SELECT f.name AS festival, m.name AS town
FROM festivals f
JOIN municipalities m ON m.municipality_id = f.municipality_id
WHERE f.municipality_id IN (SELECT ts.municipality_id
                              FROM tourist_spots ts
                              JOIN categories c ON c.category_id = ts.category_id
                             WHERE c.slug = 'beach')
ORDER BY f.name;

-- ── Q42 · ALL: tours that cost more than every festival tour ──
-- Concept: comparison with ALL (subquery) — greater than the subquery's maximum.
-- Expected: 5 rows (festival tours cost at most ₱600).
SELECT t.name AS tour, t.price_per_guest
FROM tours t
WHERE t.price_per_guest > ALL (SELECT t2.price_per_guest
                                 FROM tours t2
                                 JOIN tour_badges b ON b.badge_id = t2.badge_id
                                WHERE b.label = 'Festival')
ORDER BY t.price_per_guest DESC;

-- ── Q43 · Scalar subquery in SELECT: each district's share of the province ──
-- Concept: subquery in the SELECT list for a denominator; percentages that add up to 100.
-- Expected: 6 rows.
SELECT district_no, district_name, total_population,
       ROUND(100 * total_population / (SELECT SUM(total_population) FROM v_district_summary), 2) AS pct_of_province
FROM v_district_summary
ORDER BY district_no;

-- ── Q44 · Derived table: users who spent more than the average customer ──
-- Concept: subquery in FROM (derived table) aggregated first, then compared with another aggregate.
-- Expected: 4 rows.
SELECT u.first_name, u.last_name, spent.bookings, spent.total_spent
FROM (SELECT user_id, COUNT(*) AS bookings, SUM(total) AS total_spent
        FROM bookings
       WHERE status <> 'cancelled' AND user_id IS NOT NULL
       GROUP BY user_id) spent
JOIN users u ON u.user_id = spent.user_id
WHERE spent.total_spent > (SELECT AVG(per_user) FROM (SELECT SUM(total) AS per_user
                                                        FROM bookings
                                                       WHERE status <> 'cancelled' AND user_id IS NOT NULL
                                                       GROUP BY user_id) a)
ORDER BY spent.total_spent DESC;
