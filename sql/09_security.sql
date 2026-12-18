-- ─────────────────────────────────────────────────────────────────────────────
-- Tara Pangasinan — Accounts, roles and privileges (handoff §4.9)
-- Run as root, after 00–08. Re-runnable: drops and recreates the accounts.
--
-- Principle: least privilege. Each account gets a ROLE that holds exactly the
-- privileges its job needs; the account only receives the role.
--
--   role_tara_app    → tara_app@localhost     the PHP API
--   role_tara_report → tara_report@localhost  read-only reporting / panel demo
--   role_tara_admin  → tara_admin@localhost   content manager (phpMyAdmin CRUD)
--
-- PASSWORDS below are placeholders. scripts/build-db.ps1 replaces tara_app's
-- password with the one in the git-ignored config/database.php right after
-- this file runs. Change the other two by hand for anything beyond a local demo:
--   ALTER USER 'tara_report'@'localhost' IDENTIFIED BY '…';
--
-- MariaDB 10.4 syntax. On MySQL 8 the last step is SET DEFAULT ROLE r TO u
-- (MariaDB: … FOR u) and CHECK violations are error 3819 instead of 4025.
-- ─────────────────────────────────────────────────────────────────────────────

DROP USER IF EXISTS 'tara_app'@'localhost', 'tara_report'@'localhost', 'tara_admin'@'localhost';
DROP ROLE IF EXISTS role_tara_app, role_tara_report, role_tara_admin;

CREATE ROLE role_tara_app;
CREATE ROLE role_tara_report;
CREATE ROLE role_tara_admin;

-- ═══ role_tara_app: what the web app may do ═════════════════════════════════

-- Read the catalog and reference data (no writes: catalog CRUD is an admin job).
GRANT SELECT ON tara_pangasinan.provinces                TO role_tara_app;
GRANT SELECT ON tara_pangasinan.districts                TO role_tara_app;
GRANT SELECT ON tara_pangasinan.municipalities           TO role_tara_app;
GRANT SELECT ON tara_pangasinan.municipality_populations TO role_tara_app;
GRANT SELECT ON tara_pangasinan.categories               TO role_tara_app;
GRANT SELECT ON tara_pangasinan.tourist_spots            TO role_tara_app;
GRANT SELECT ON tara_pangasinan.spot_fees                TO role_tara_app;
GRANT SELECT ON tara_pangasinan.spot_images              TO role_tara_app;
GRANT SELECT ON tara_pangasinan.spot_tips                TO role_tara_app;
GRANT SELECT ON tara_pangasinan.activities               TO role_tara_app;
GRANT SELECT ON tara_pangasinan.spot_activities          TO role_tara_app;
GRANT SELECT ON tara_pangasinan.delicacies               TO role_tara_app;
GRANT SELECT ON tara_pangasinan.festivals                TO role_tara_app;
GRANT SELECT ON tara_pangasinan.festival_activities      TO role_tara_app;
GRANT SELECT ON tara_pangasinan.tour_badges              TO role_tara_app;
GRANT SELECT ON tara_pangasinan.tours                    TO role_tara_app;
GRANT SELECT ON tara_pangasinan.tour_spots               TO role_tara_app;
GRANT SELECT ON tara_pangasinan.tour_inclusions          TO role_tara_app;
GRANT SELECT ON tara_pangasinan.time_slots               TO role_tara_app;
GRANT SELECT ON tara_pangasinan.addons                   TO role_tara_app;
GRANT SELECT ON tara_pangasinan.promos                   TO role_tara_app;

GRANT SELECT ON tara_pangasinan.v_spot_cards              TO role_tara_app;
GRANT SELECT ON tara_pangasinan.v_municipality_directory  TO role_tara_app;
GRANT SELECT ON tara_pangasinan.v_district_summary        TO role_tara_app;
GRANT SELECT ON tara_pangasinan.v_tour_cards              TO role_tara_app;
GRANT SELECT ON tara_pangasinan.v_festival_calendar       TO role_tara_app;
GRANT SELECT ON tara_pangasinan.v_municipality_activities TO role_tara_app;
GRANT SELECT ON tara_pangasinan.v_booking_details         TO role_tara_app;
GRANT SELECT ON tara_pangasinan.v_public_reviews          TO role_tara_app;

-- Write user-generated data, and only the statements the API actually runs.
-- (No DELETE on users: there is no delete-account endpoint.)
GRANT SELECT, INSERT, UPDATE         ON tara_pangasinan.users            TO role_tara_app;
GRANT SELECT, INSERT, UPDATE, DELETE ON tara_pangasinan.reviews          TO role_tara_app;
GRANT SELECT, INSERT, DELETE         ON tara_pangasinan.saved_spots      TO role_tara_app;
GRANT SELECT, INSERT, UPDATE, DELETE ON tara_pangasinan.bookings         TO role_tara_app;
GRANT SELECT, INSERT, DELETE         ON tara_pangasinan.booking_addons   TO role_tara_app;
GRANT SELECT, INSERT                 ON tara_pangasinan.contact_messages TO role_tara_app;
GRANT SELECT, INSERT                 ON tara_pangasinan.login_attempts   TO role_tara_app;

-- Routines run with their DEFINER's rights (SQL SECURITY DEFINER), so EXECUTE
-- is all the app needs to cancel a booking through the procedure's own checks.
GRANT EXECUTE ON FUNCTION  tara_pangasinan.fn_distance_km    TO role_tara_app;
GRANT EXECUTE ON PROCEDURE tara_pangasinan.sp_nearby_spots   TO role_tara_app;
GRANT EXECUTE ON PROCEDURE tara_pangasinan.sp_cancel_booking TO role_tara_app;

-- Deliberately NOT granted: anything on audit_log (the audit triggers write it
-- with the trigger DEFINER's rights, so the app can neither read nor tamper
-- with it), catalog writes, DDL (CREATE/ALTER/DROP), GRANT OPTION.

-- ═══ role_tara_report: read-only, views only ════════════════════════════════

GRANT SELECT ON tara_pangasinan.v_spot_cards              TO role_tara_report;
GRANT SELECT ON tara_pangasinan.v_municipality_directory  TO role_tara_report;
GRANT SELECT ON tara_pangasinan.v_district_summary        TO role_tara_report;
GRANT SELECT ON tara_pangasinan.v_tour_cards              TO role_tara_report;
GRANT SELECT ON tara_pangasinan.v_festival_calendar       TO role_tara_report;
GRANT SELECT ON tara_pangasinan.v_municipality_activities TO role_tara_report;
GRANT SELECT ON tara_pangasinan.v_public_reviews          TO role_tara_report;
-- v_booking_details is NOT granted: it carries customers' contact e-mail and
-- phone. Sales figures come from the procedure instead (aggregates only).
GRANT EXECUTE ON PROCEDURE tara_pangasinan.sp_sales_report TO role_tara_report;

-- Column-level privilege: the reporting role may see who a user is, but
-- never email, phone or password_hash (SELECT on those columns → error 1143).
GRANT SELECT (user_id, first_name, last_name, city, created_at)
    ON tara_pangasinan.users TO role_tara_report;

-- ═══ role_tara_admin: full control of this one database ═════════════════════

-- The "admin screen" the instructor said may be the DBMS itself (phpMyAdmin).
-- Scoped to tara_pangasinan.* only: no server-wide rights, no GRANT OPTION.
GRANT ALL PRIVILEGES ON tara_pangasinan.* TO role_tara_admin;

-- ═══ Accounts ═══════════════════════════════════════════════════════════════

CREATE USER 'tara_app'@'localhost'    IDENTIFIED BY 'CHANGE_ME_app';
CREATE USER 'tara_report'@'localhost' IDENTIFIED BY 'CHANGE_ME_report';
CREATE USER 'tara_admin'@'localhost'  IDENTIFIED BY 'CHANGE_ME_admin';

GRANT role_tara_app    TO 'tara_app'@'localhost';
GRANT role_tara_report TO 'tara_report'@'localhost';
GRANT role_tara_admin  TO 'tara_admin'@'localhost';

-- Activate the role automatically at login.
SET DEFAULT ROLE role_tara_app    FOR 'tara_app'@'localhost';
SET DEFAULT ROLE role_tara_report FOR 'tara_report'@'localhost';
SET DEFAULT ROLE role_tara_admin  FOR 'tara_admin'@'localhost';

FLUSH PRIVILEGES;
