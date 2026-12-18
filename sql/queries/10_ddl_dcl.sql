-- ─────────────────────────────────────────────────────────────────────────────
-- Query pack 10 — Data definition (DDL) and data control (DCL)
-- The real schema is built by sql/01_schema.sql (CREATE TABLE), 06_views.sql,
-- 07_routines.sql, 08_triggers.sql and 09_security.sql (CREATE ROLE, GRANT).
-- These queries show the remaining DDL/DCL statements on scratch copies.
-- DDL commits on its own (it cannot be rolled back), so every query works on
-- a demo_ table or role that it creates and drops itself; the real tables and
-- accounts are never touched, and the pack can run any number of times.
-- ─────────────────────────────────────────────────────────────────────────────

USE tara_pangasinan;

-- ── Q97 · CREATE TABLE … LIKE, then ALTER TABLE ADD COLUMN ──
-- Concept: DDL. LIKE copies a table's columns, keys and CHECKs (not its data or foreign keys); ALTER TABLE changes the structure afterwards.
-- Expected: 3 rows (spot_id, name and the new visitor_note column, in table order).
DROP TABLE IF EXISTS demo_spots;
CREATE TABLE demo_spots LIKE tourist_spots;
ALTER TABLE demo_spots ADD COLUMN visitor_note VARCHAR(100) NULL AFTER name;
SELECT COLUMN_NAME AS column_name, COLUMN_TYPE AS column_type, IS_NULLABLE AS nullable
FROM information_schema.COLUMNS
WHERE TABLE_SCHEMA = 'tara_pangasinan' AND TABLE_NAME = 'demo_spots'
  AND COLUMN_NAME IN ('spot_id', 'name', 'visitor_note')
ORDER BY ORDINAL_POSITION;
DROP TABLE demo_spots;

-- ── Q98 · CREATE INDEX and DROP INDEX ──
-- Concept: CREATE TABLE … AS SELECT copies data but no keys; CREATE INDEX adds one, DROP INDEX removes it.
-- Expected: 1 row (the new index is the only one on the copy).
DROP TABLE IF EXISTS demo_fees;
CREATE TABLE demo_fees AS SELECT * FROM spot_fees;
CREATE INDEX idx_demo_fees_amount ON demo_fees (amount_min);
SELECT INDEX_NAME AS index_name, COLUMN_NAME AS column_name, NON_UNIQUE AS non_unique
FROM information_schema.STATISTICS
WHERE TABLE_SCHEMA = 'tara_pangasinan' AND TABLE_NAME = 'demo_fees';
DROP INDEX idx_demo_fees_amount ON demo_fees;
DROP TABLE demo_fees;

-- ── Q99 · TRUNCATE TABLE ──
-- Concept: TRUNCATE empties a table in one step (DDL: commits at once, resets AUTO_INCREMENT, fires no DELETE triggers), unlike DELETE.
-- Expected: 1 row (rows_after = 0, while rows_before is the number copied).
DROP TABLE IF EXISTS demo_messages;
CREATE TABLE demo_messages AS SELECT * FROM contact_messages;
SELECT (SELECT COUNT(*) FROM demo_messages) AS rows_before INTO @before;
TRUNCATE TABLE demo_messages;
SELECT @before AS rows_before, COUNT(*) AS rows_after FROM demo_messages;
DROP TABLE demo_messages;

-- ── Q100 · GRANT and REVOKE on a throwaway role ──
-- Concept: DCL. GRANT gives a privilege and REVOKE takes it back; SHOW GRANTS lists what is left.
-- Expected: 2 rows (USAGE, plus SELECT on municipalities; the SELECT on districts was revoked).
DROP ROLE IF EXISTS role_demo_reader;
CREATE ROLE role_demo_reader;
GRANT SELECT ON tara_pangasinan.municipalities TO role_demo_reader;
GRANT SELECT ON tara_pangasinan.districts TO role_demo_reader;
REVOKE SELECT ON tara_pangasinan.districts FROM role_demo_reader;
SHOW GRANTS FOR role_demo_reader;
DROP ROLE role_demo_reader;
