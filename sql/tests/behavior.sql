-- ─────────────────────────────────────────────────────────────────────────────
-- Tara Pangasinan — Behaviour tests for triggers, procedures and constraints
-- Run after a full build (00–08). Each test is a MariaDB anonymous block
-- (BEGIN NOT ATOMIC … END) that:
--   * opens a transaction, does something that should succeed or fail,
--   * captures the error number with a CONTINUE HANDLER + GET DIAGNOSTICS,
--   * ROLLs BACK, so no seeded data changes,
--   * prints one PASS/FAIL row.
-- Note: AUTO_INCREMENT values used inside a rolled-back transaction are not
-- given back (InnoDB). That is expected and harmless.
-- ─────────────────────────────────────────────────────────────────────────────

-- No USE statement: the caller picks the database (build-db.ps1 passes tara_pangasinan,
-- restore-db.ps1 the restored copy), so the same checks verify a restore. By hand:
--   mysql.exe … tara_pangasinan -e "source C:/…/sql/tests/behavior.sql"
-- Without a database every statement fails with error 1046 and no PASS row is printed;
-- the scripts count zero PASS rows as a failed run.

SET @audit_rows_before = (SELECT COUNT(*) FROM audit_log);

DELIMITER $$

-- 1. A booking dated in the past is rejected by trg_bookings_bi_validate.
BEGIN NOT ATOMIC
    DECLARE v_err INT DEFAULT 0;
    DECLARE CONTINUE HANDLER FOR SQLEXCEPTION GET DIAGNOSTICS CONDITION 1 v_err = MYSQL_ERRNO;
    START TRANSACTION;
    INSERT INTO bookings (reference, user_id, tour_id, slot_id, tour_date, adults, unit_price, total,
                          contact_name, contact_email, contact_phone, booked_at)
    VALUES ('TPGTEST001', 1, (SELECT tour_id FROM tours WHERE slug = 'hundred-islands'), 1,
            CURDATE() - INTERVAL 1 DAY, 1, 1200, 1200, 'Test', 'test@example.com', '0917', NOW());
    ROLLBACK;
    SELECT 'Past-date booking rejected (1644)' AS check_name, IF(v_err = 1644, 'PASS', 'FAIL') AS result;
END$$

-- 2. A future booking is accepted and audited with the app user and DB login.
BEGIN NOT ATOMIC
    DECLARE v_err INT DEFAULT 0;
    DECLARE v_n INT DEFAULT 0;
    DECLARE CONTINUE HANDLER FOR SQLEXCEPTION GET DIAGNOSTICS CONDITION 1 v_err = MYSQL_ERRNO;
    SET @app_user_id = 1;
    START TRANSACTION;
    INSERT INTO bookings (reference, user_id, tour_id, slot_id, tour_date, adults, unit_price, total,
                          contact_name, contact_email, contact_phone, booked_at)
    VALUES ('TPGTEST002', 1, (SELECT tour_id FROM tours WHERE slug = 'hundred-islands'), 1,
            CURDATE() + INTERVAL 30 DAY, 1, 1200, 1200, 'Test', 'test@example.com', '0917', NOW());
    SELECT COUNT(*) INTO v_n
    FROM audit_log a JOIN bookings b ON a.record_id = b.booking_id
    WHERE b.reference = 'TPGTEST002' AND a.table_name = 'bookings' AND a.action = 'INSERT'
      AND a.app_user_id = 1 AND a.db_user = USER()
      AND JSON_UNQUOTE(JSON_EXTRACT(a.new_values, '$.reference')) = 'TPGTEST002';
    ROLLBACK;
    SET @app_user_id = NULL;
    SELECT 'Future booking accepted + audit row (app user, db user)' AS check_name,
           IF(v_err = 0 AND v_n = 1, 'PASS', 'FAIL') AS result;
END$$

-- 3. A new booking cannot start as completed.
BEGIN NOT ATOMIC
    DECLARE v_err INT DEFAULT 0;
    DECLARE CONTINUE HANDLER FOR SQLEXCEPTION GET DIAGNOSTICS CONDITION 1 v_err = MYSQL_ERRNO;
    START TRANSACTION;
    INSERT INTO bookings (reference, user_id, tour_id, slot_id, tour_date, adults, unit_price, total,
                          status, contact_name, contact_email, contact_phone, booked_at)
    VALUES ('TPGTEST003', 1, (SELECT tour_id FROM tours WHERE slug = 'hundred-islands'), 1,
            CURDATE() + INTERVAL 30 DAY, 1, 1200, 1200, 'completed', 'Test', 'test@example.com', '0917', NOW());
    ROLLBACK;
    SELECT 'New booking must start as upcoming (1644)' AS check_name, IF(v_err = 1644, 'PASS', 'FAIL') AS result;
END$$

-- 4. State machine: a completed booking cannot go back to upcoming.
BEGIN NOT ATOMIC
    DECLARE v_err INT DEFAULT 0;
    DECLARE CONTINUE HANDLER FOR SQLEXCEPTION GET DIAGNOSTICS CONDITION 1 v_err = MYSQL_ERRNO;
    START TRANSACTION;
    UPDATE bookings SET status = 'upcoming' WHERE reference = 'TPGA1B2C3';
    ROLLBACK;
    SELECT 'completed -> upcoming blocked (1644)' AS check_name, IF(v_err = 1644, 'PASS', 'FAIL') AS result;
END$$

-- 5. Rescheduling an upcoming booking into the past is blocked.
BEGIN NOT ATOMIC
    DECLARE v_err INT DEFAULT 0;
    DECLARE CONTINUE HANDLER FOR SQLEXCEPTION GET DIAGNOSTICS CONDITION 1 v_err = MYSQL_ERRNO;
    START TRANSACTION;
    UPDATE bookings SET tour_date = CURDATE() - INTERVAL 1 DAY WHERE reference = 'TPGS1T2U3';
    ROLLBACK;
    SELECT 'Reschedule into the past blocked (1644)' AS check_name, IF(v_err = 1644, 'PASS', 'FAIL') AS result;
END$$

-- 6. sp_cancel_booking cancels the owner's upcoming booking; the trigger stamps
--    cancelled_at and the audit log records the old and new status.
BEGIN NOT ATOMIC
    DECLARE v_err INT DEFAULT 0;
    DECLARE v_id INT UNSIGNED;
    DECLARE v_user INT UNSIGNED;
    DECLARE v_status VARCHAR(10);
    DECLARE v_cancelled DATETIME;
    DECLARE v_audit INT DEFAULT 0;
    DECLARE CONTINUE HANDLER FOR SQLEXCEPTION GET DIAGNOSTICS CONDITION 1 v_err = MYSQL_ERRNO;
    SELECT booking_id, user_id INTO v_id, v_user FROM bookings WHERE reference = 'TPGS1T2U3';
    START TRANSACTION;
    CALL sp_cancel_booking(v_id, v_user);
    SELECT status, cancelled_at INTO v_status, v_cancelled FROM bookings WHERE booking_id = v_id;
    SELECT COUNT(*) INTO v_audit FROM audit_log
    WHERE table_name = 'bookings' AND record_id = v_id AND action = 'UPDATE'
      AND JSON_UNQUOTE(JSON_EXTRACT(old_values, '$.status')) = 'upcoming'
      AND JSON_UNQUOTE(JSON_EXTRACT(new_values, '$.status')) = 'cancelled';
    ROLLBACK;
    SELECT 'sp_cancel_booking: cancelled + cancelled_at + audit' AS check_name,
           IF(v_err = 0 AND v_status = 'cancelled' AND v_cancelled IS NOT NULL AND v_audit = 1,
              'PASS', 'FAIL') AS result;
END$$

-- 7. Cancelling someone else's booking looks exactly like "not found".
BEGIN NOT ATOMIC
    DECLARE v_err INT DEFAULT 0;
    DECLARE v_id INT UNSIGNED;
    DECLARE CONTINUE HANDLER FOR SQLEXCEPTION GET DIAGNOSTICS CONDITION 1 v_err = MYSQL_ERRNO;
    SELECT booking_id INTO v_id FROM bookings WHERE reference = 'TPGS1T2U3';   -- belongs to Mark
    START TRANSACTION;
    CALL sp_cancel_booking(v_id, (SELECT user_id FROM users WHERE email = 'demo@panel.test'));
    ROLLBACK;
    SELECT 'Cancel other user''s booking -> not found (50404)' AS check_name,
           IF(v_err = 50404, 'PASS', 'FAIL') AS result;
END$$

-- 8. Completed and already-cancelled bookings cannot be cancelled.
BEGIN NOT ATOMIC
    DECLARE v_err1 INT DEFAULT 0;
    DECLARE v_err2 INT DEFAULT 0;
    DECLARE v_id INT UNSIGNED;
    DECLARE v_user INT UNSIGNED;
    DECLARE v_which TINYINT DEFAULT 1;
    DECLARE CONTINUE HANDLER FOR SQLEXCEPTION
    BEGIN
        IF v_which = 1 THEN GET DIAGNOSTICS CONDITION 1 v_err1 = MYSQL_ERRNO;
        ELSE                GET DIAGNOSTICS CONDITION 1 v_err2 = MYSQL_ERRNO;
        END IF;
    END;
    START TRANSACTION;
    SELECT booking_id, user_id INTO v_id, v_user FROM bookings WHERE reference = 'TPGA1B2C3'; -- completed
    CALL sp_cancel_booking(v_id, v_user);
    SET v_which = 2;
    SELECT booking_id, user_id INTO v_id, v_user FROM bookings WHERE reference = 'TPGK1L2M3'; -- cancelled
    CALL sp_cancel_booking(v_id, v_user);
    ROLLBACK;
    SELECT 'Cancel completed / cancelled booking -> conflict (50409)' AS check_name,
           IF(v_err1 = 50409 AND v_err2 = 50409, 'PASS', 'FAIL') AS result;
END$$

-- 9. Password changes are audited as a flag; the hash never reaches audit_log.
BEGIN NOT ATOMIC
    DECLARE v_old_hash VARCHAR(255);
    DECLARE v_flag VARCHAR(5);
    DECLARE v_leak INT;
    SELECT password_hash INTO v_old_hash FROM users WHERE email = 'maria@test.com';
    START TRANSACTION;
    UPDATE users SET password_hash = '$2y$10$abcdefghijklmnopqrstuvTESTHASHONLYxxxxxxxxxxxxxxxxxxx'
    WHERE email = 'maria@test.com';
    SELECT JSON_EXTRACT(new_values, '$.password_changed') INTO v_flag
    FROM audit_log WHERE table_name = 'users' AND action = 'UPDATE'
    ORDER BY audit_id DESC LIMIT 1;
    SELECT COUNT(*) INTO v_leak FROM audit_log
    WHERE LOCATE(v_old_hash, CONCAT_WS('', old_values, new_values)) > 0
       OR LOCATE('TESTHASHONLY', CONCAT_WS('', old_values, new_values)) > 0;
    ROLLBACK;
    SELECT 'Password change audited as flag, hash never logged' AS check_name,
           IF(v_flag = 'true' AND v_leak = 0, 'PASS', 'FAIL') AS result;
END$$

-- 10. Reviews on a hidden (is_active = 0) spot are rejected.
BEGIN NOT ATOMIC
    DECLARE v_err INT DEFAULT 0;
    DECLARE CONTINUE HANDLER FOR SQLEXCEPTION GET DIAGNOSTICS CONDITION 1 v_err = MYSQL_ERRNO;
    START TRANSACTION;
    UPDATE tourist_spots SET is_active = 0 WHERE slug = 'sky-plaza';
    INSERT INTO reviews (user_id, spot_id, rating, body)
    VALUES (1, (SELECT spot_id FROM tourist_spots WHERE slug = 'sky-plaza'), 5, 'A behaviour test review.');
    ROLLBACK;
    SELECT 'Review on hidden spot rejected (1644)' AS check_name, IF(v_err = 1644, 'PASS', 'FAIL') AS result;
END$$

-- 11. CHECK constraints still apply alongside the triggers.
BEGIN NOT ATOMIC
    DECLARE v_err INT DEFAULT 0;
    DECLARE CONTINUE HANDLER FOR SQLEXCEPTION GET DIAGNOSTICS CONDITION 1 v_err = MYSQL_ERRNO;
    START TRANSACTION;
    INSERT INTO reviews (user_id, spot_id, rating, body)
    VALUES (1, (SELECT spot_id FROM tourist_spots WHERE slug = 'sky-plaza'), 6, 'Rating out of range test.');
    ROLLBACK;
    SELECT 'Review rating 6 rejected by CHECK (4025)' AS check_name, IF(v_err = 4025, 'PASS', 'FAIL') AS result;
END$$

-- 11b. Data-domain CHECKs: bad e-mail, blank name, upper-case slug, flag 2, short message.
BEGIN NOT ATOMIC
    DECLARE v_fails INT DEFAULT 0;
    DECLARE v_err INT DEFAULT 0;
    DECLARE CONTINUE HANDLER FOR SQLEXCEPTION GET DIAGNOSTICS CONDITION 1 v_err = MYSQL_ERRNO;
    START TRANSACTION;
    SET v_err = 0; UPDATE users SET email = 'not-an-email' WHERE user_id = 1;               IF v_err = 4025 THEN SET v_fails = v_fails + 1; END IF;
    SET v_err = 0; UPDATE users SET first_name = '   ' WHERE user_id = 1;                   IF v_err = 4025 THEN SET v_fails = v_fails + 1; END IF;
    SET v_err = 0; UPDATE tourist_spots SET slug = 'Sky-Plaza' WHERE slug = 'sky-plaza';     IF v_err = 4025 THEN SET v_fails = v_fails + 1; END IF;
    SET v_err = 0; UPDATE tours SET is_active = 2 WHERE slug = 'hundred-islands';            IF v_err = 4025 THEN SET v_fails = v_fails + 1; END IF;
    SET v_err = 0; INSERT INTO contact_messages (first_name, last_name, email, subject, message, submitted_at)
                   VALUES ('Test', 'Sender', 'test@example.com', 'other', 'short', NOW());   IF v_err = 4025 THEN SET v_fails = v_fails + 1; END IF;
    ROLLBACK;
    SELECT 'Data-domain CHECKs reject 5 bad values (4025 each)' AS check_name, IF(v_fails = 5, 'PASS', 'FAIL') AS result;
END$$

-- 12. Procedure argument validation.
BEGIN NOT ATOMIC
    DECLARE v_err1 INT DEFAULT 0;
    DECLARE v_err2 INT DEFAULT 0;
    DECLARE v_which TINYINT DEFAULT 1;
    DECLARE CONTINUE HANDLER FOR SQLEXCEPTION
    BEGIN
        IF v_which = 1 THEN GET DIAGNOSTICS CONDITION 1 v_err1 = MYSQL_ERRNO;
        ELSE                GET DIAGNOSTICS CONDITION 1 v_err2 = MYSQL_ERRNO;
        END IF;
    END;
    CALL sp_nearby_spots('hundred-islands', 0);
    SET v_which = 2;
    CALL sp_nearby_spots('no-such-spot', 30);
    SELECT 'sp_nearby_spots: bad radius 50422, unknown slug 50404' AS check_name,
           IF(v_err1 = 50422 AND v_err2 = 50404, 'PASS', 'FAIL') AS result;
END$$

DELIMITER ;

-- 13. Nothing above left data behind.
SELECT 'Behaviour tests left no rows behind' AS check_name,
       IF((SELECT COUNT(*) FROM audit_log) = @audit_rows_before
          AND (SELECT COUNT(*) FROM bookings WHERE reference LIKE 'TPGTEST%') = 0
          AND (SELECT status FROM bookings WHERE reference = 'TPGS1T2U3') = 'upcoming'
          AND (SELECT is_active FROM tourist_spots WHERE slug = 'sky-plaza') = 1,
          'PASS', 'FAIL') AS result;
