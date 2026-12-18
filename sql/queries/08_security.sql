-- ─────────────────────────────────────────────────────────────────────────────
-- Query pack 08 — Security: accounts, roles, least privilege, auditing
-- Blocks marked "-- @as <account>" are run by scripts/run-queries.ps1 while
-- logged in as that account (by hand: log in to phpMyAdmin or mysql as it).
-- SHOW GRANTS is shown for the ROLES: for a user, MariaDB also prints the
-- password hash, which does not belong in a document.
-- ─────────────────────────────────────────────────────────────────────────────

USE tara_pangasinan;

-- ── Q76 · The application accounts and their default roles ──
-- Concept: one account per job (web app, reporting, content admin), each with one role.
-- Expected: 3 rows.
SELECT u.User AS account, u.Host AS host, u.default_role, r.Role AS granted_role
FROM mysql.user u
JOIN mysql.roles_mapping r ON r.User = u.User AND r.Host = u.Host
WHERE u.User LIKE 'tara\_%'
ORDER BY u.User;

-- ── Q77 · Privileges of role_tara_app (the web app) ──
-- Concept: least privilege — SELECT on the catalog, writes only on the tables the API changes, EXECUTE on three routines, nothing on audit_log.
-- Expected: 40 rows (USAGE, then one line per table, view or routine).
SHOW GRANTS FOR role_tara_app;

-- ── Q78 · Privileges of role_tara_report (read-only reporting) ──
-- Concept: views instead of tables, a COLUMN-level grant on users (no e-mail, no password hash), one reporting procedure.
-- Expected: 10 rows.
SHOW GRANTS FOR role_tara_report;

-- ── Q79 · Privileges of role_tara_admin (content manager) ──
-- Concept: full rights on this one database only — no global privileges, no other databases.
-- Expected: 2 rows.
SHOW GRANTS FOR role_tara_admin;

-- ── Q80 · Table-level privileges per role, summarised ──
-- Concept: information_schema.TABLE_PRIVILEGES is the queryable form of the grants above.
-- Expected: 2 rows, both role_tara_app (role_tara_report never writes; role_tara_admin's rights are database-level, so neither has table rows here).
SELECT GRANTEE AS role, PRIVILEGE_TYPE AS privilege, COUNT(*) AS tables
FROM information_schema.TABLE_PRIVILEGES
WHERE TABLE_SCHEMA = 'tara_pangasinan' AND PRIVILEGE_TYPE IN ('INSERT', 'DELETE') AND GRANTEE LIKE '%role_tara%'
GROUP BY GRANTEE, PRIVILEGE_TYPE
ORDER BY role, privilege;

-- ── Q81 · As tara_app: what the web app may and may not do ──
-- @as tara_app
-- Concept: the app can read views and catalog tables but cannot delete catalog rows, read the audit log or run DDL (1142).
-- Expected: 1 row read, then error 1142 three times.
SELECT CURRENT_USER() AS logged_in_as, CURRENT_ROLE() AS active_role, COUNT(*) AS spots_visible FROM v_spot_cards;
DELETE FROM tourist_spots WHERE slug = 'hundred-islands';
SELECT COUNT(*) FROM audit_log;
DROP TABLE reviews;

-- ── Q82 · As tara_report: column privileges ──
-- @as tara_report
-- Concept: granted columns can be read; password_hash and email cannot (1143), base tables cannot (1142).
-- Expected: 3 rows of names, then error 1143 twice and error 1142.
SELECT user_id, first_name, city FROM users WHERE user_id <= 3 ORDER BY user_id;
SELECT password_hash FROM users;
SELECT email FROM users;
SELECT * FROM bookings;

-- ── Q83 · As tara_admin: inside its database only ──
-- @as tara_admin
-- Concept: database-scoped ALL PRIVILEGES — it can read the audit log but cannot read mysql.user (1142) or create a database (1044).
-- Expected: 1 row, then error 1142 and error 1044.
SELECT CURRENT_USER() AS logged_in_as, COUNT(*) AS audit_rows_readable FROM audit_log;
SELECT COUNT(*) FROM mysql.user;
CREATE DATABASE tara_probe;

-- ── Q84 · Audit trail of a cancellation ──
-- Concept: AFTER UPDATE trigger writes who (app user + DB account), what and before/after values as JSON. Rolled back.
-- Expected: 1 row: the cancellation, status upcoming → cancelled, app user 7, DB account root@localhost.
START TRANSACTION;
SET @app_user_id := 7;
SET @b := (SELECT booking_id FROM bookings WHERE reference = 'TPGS1T2U3');
CALL sp_cancel_booking(@b, 7);
SELECT table_name, record_id = @b AS is_this_booking, action, app_user_id, db_user,
       JSON_VALUE(old_values, '$.status') AS old_status,
       JSON_VALUE(new_values, '$.status') AS new_status
FROM audit_log
WHERE table_name = 'bookings' AND record_id = @b
ORDER BY audit_id;
ROLLBACK;

-- ── Q85 · Password changes are audited without the hash ──
-- Concept: the users audit trigger records a password_changed flag; password_hash never reaches audit_log.
-- Expected: 1 row (password_changed true, no "password_hash" text anywhere in the JSON).
START TRANSACTION;
SET @app_user_id := 1;
UPDATE users SET password_hash = '$2y$12$another.placeholder.hash.for.the.audit.demo.only.xxxxxx' WHERE user_id = 1;
SELECT action, app_user_id,
       JSON_VALUE(new_values, '$.password_changed') AS password_changed,
       (old_values LIKE '%password_hash%' OR new_values LIKE '%password_hash%') AS hash_in_log
FROM audit_log
WHERE table_name = 'users' AND record_id = 1
ORDER BY audit_id;
ROLLBACK;
