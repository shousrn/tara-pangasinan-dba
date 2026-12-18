-- ─────────────────────────────────────────────────────────────────────────────
-- Query pack 09 — Indexes, EXPLAIN, full-text search, character set
-- Honest caveat: with 25 spots and 15 bookings every table fits in one page,
-- so the optimizer may prefer a full scan even when an index exists. Read
-- possible_keys (what COULD be used) as well as key (what WAS used); the
-- difference grows with the data.
-- ─────────────────────────────────────────────────────────────────────────────

USE tara_pangasinan;

-- ── Q86 · Indexes per table ──
-- Concept: PRIMARY / UNIQUE / secondary / FULLTEXT indexes; InnoDB adds one for every FK that has none.
-- Expected: 10 rows (the ten tables with the most indexes).
SELECT TABLE_NAME AS table_name,
       COUNT(DISTINCT INDEX_NAME) AS indexes,
       GROUP_CONCAT(DISTINCT INDEX_NAME ORDER BY INDEX_NAME SEPARATOR ', ') AS index_names
FROM information_schema.STATISTICS
WHERE TABLE_SCHEMA = 'tara_pangasinan'
GROUP BY TABLE_NAME
ORDER BY indexes DESC, table_name
LIMIT 10;

-- ── Q87 · EXPLAIN: spots in a town and category ──
-- Concept: composite index idx_tourist_spots_municipality_category (municipality_id, category_id) — leftmost-prefix rule.
-- Expected: 1 row (type ref on the composite index).
EXPLAIN SELECT spot_id, name FROM tourist_spots WHERE municipality_id = 5 AND category_id = 2;

-- ── Q88 · EXPLAIN: the same index used by its leftmost column only ──
-- Concept: an index on (a, b) also serves WHERE a = ?; a WHERE on b alone cannot use it.
-- Expected: two plans of 1 row each (municipality only → composite index; category only → its own index).
EXPLAIN SELECT spot_id FROM tourist_spots WHERE municipality_id = 5;
EXPLAIN SELECT spot_id FROM tourist_spots WHERE category_id = 2;

-- ── Q89 · EXPLAIN: bookings for a tour, date and slot (the capacity check) ──
-- Concept: idx_bookings_tour_date_slot matches the WHERE exactly, so the capacity SUM reads only that slot's rows.
-- Expected: 2 rows (tours by unique slug → const; bookings → ref on the composite index).
EXPLAIN SELECT SUM(b.adults + b.children)
FROM bookings b JOIN tours t ON t.tour_id = b.tour_id
WHERE t.slug = 'tondol-beach' AND b.tour_date = '2027-05-10' AND b.slot_id = 3;

-- ── Q90 · EXPLAIN: newest reviews of a spot ──
-- Concept: idx_reviews_spot_created (spot_id, created_at) filters AND sorts — no filesort needed.
-- Expected: 1 row.
EXPLAIN SELECT review_id, rating FROM reviews WHERE spot_id = 1 ORDER BY created_at DESC LIMIT 5;

-- ── Q91 · EXPLAIN: festivals by month ──
-- Concept: idx_festivals_month turns WHERE month_start = 5 into an index lookup (type ref) instead of reading every festival.
-- Expected: 1 row.
EXPLAIN SELECT name FROM festivals WHERE month_start = 5;

-- ── Q92 · EXPLAIN: LIKE '%…%' versus FULLTEXT ──
-- Concept: a leading wildcard cannot use a B-tree index (type ALL); MATCH … AGAINST uses the FULLTEXT index.
-- Expected: two plans of 1 row each (type ALL, then type fulltext).
EXPLAIN SELECT name FROM tourist_spots WHERE description LIKE '%falls%';
EXPLAIN SELECT name FROM tourist_spots WHERE MATCH(name, short_desc, description) AGAINST ('falls');

-- ── Q93 · FULLTEXT versus LIKE: whole words and relevance ──
-- Concept: LIKE '%beach%' matches any substring ("beaches" too) and only says yes/no; MATCH … AGAINST matches whole words and ranks them by relevance.
-- Expected: 8 rows found by LIKE; Hundred Islands only says "beaches", so its FULLTEXT relevance is 0.
SELECT name,
       CONCAT_WS(' ', name, short_desc, description) LIKE '%beach%' AS like_match,
       ROUND(MATCH(name, short_desc, description) AGAINST ('beach'), 4) AS fulltext_relevance
FROM tourist_spots
WHERE CONCAT_WS(' ', name, short_desc, description) LIKE '%beach%'
ORDER BY fulltext_relevance DESC, name;

-- ── Q94 · FULLTEXT boolean mode: prefix search as the API uses it ──
-- Concept: '+hund*' = must contain a word starting with "hund"; tokens under innodb_ft_min_token_size (3) are ignored, so the API keeps a LIKE fallback.
-- Expected: 1 row.
SELECT name, @@innodb_ft_min_token_size AS min_token_size
FROM tourist_spots
WHERE MATCH(name, short_desc, description) AGAINST ('+hund*' IN BOOLEAN MODE)
ORDER BY name;

-- ── Q95 · Character set: utf8mb4 stores 4-byte characters ──
-- Concept: CHAR_LENGTH counts characters, LENGTH counts bytes. 🌅 is one 4-byte character, which MySQL's old 3-byte "utf8" cannot store; ☀️ and 🌤️ are a symbol plus an invisible variation selector (U+FE0F, 3 bytes), so they count as 2 characters.
-- Expected: 3 rows.
SELECT label, icon, CHAR_LENGTH(icon) AS chars, LENGTH(icon) AS bytes, HEX(icon) AS hex_bytes
FROM time_slots
ORDER BY start_time;

-- ── Q96 · One collation for the whole schema ──
-- Concept: every table uses utf8mb4_unicode_ci, so joins never mix collations (no "illegal mix of collations" error).
-- Expected: 1 row (29 tables).
SELECT TABLE_COLLATION AS collation_name, COUNT(*) AS tables
FROM information_schema.TABLES
WHERE TABLE_SCHEMA = 'tara_pangasinan' AND TABLE_TYPE = 'BASE TABLE'
GROUP BY TABLE_COLLATION;
