-- ─────────────────────────────────────────────────────────────────────────────
-- Tara Pangasinan — Triggers (handoff §4.8)
-- MUST run AFTER the seeds: the demo data contains completed bookings with past
-- tour dates, which trg_bookings_bi_validate would reject. Re-runnable.
--
-- Two kinds of trigger:
--   1. Business rules a CHECK constraint cannot express
--        - "tour date must be in the future": CURDATE() is non-deterministic,
--          so it is not allowed inside a CHECK.
--        - the booking status state machine: a CHECK sees only the NEW row, but
--          the rule depends on OLD → NEW.
--        - "no reviews on hidden spots": a CHECK cannot read another table.
--      These SIGNAL SQLSTATE '45000' (errno 1644) with a readable message.
--   2. Audit triggers (AFTER INSERT/UPDATE/DELETE on bookings, reviews, users)
--      that append a JSON snapshot to audit_log.
--        - app_user_id comes from @app_user_id, which the PHP API sets per request
--          (NULL for guests, phpMyAdmin and scripts).
--        - db_user uses USER() (the account that connected, e.g. tara_app@localhost).
--          Not CURRENT_USER(): inside a trigger that returns the trigger's DEFINER.
--        - password_hash is NEVER copied into the log; users updates record
--          "password_changed": true/false instead.
--      Triggers run with their DEFINER's privileges, so the app account needs no
--      INSERT privilege on audit_log: the log stays append-only from the app side.
-- ─────────────────────────────────────────────────────────────────────────────

USE tara_pangasinan;

DROP TRIGGER IF EXISTS trg_bookings_bi_validate;
DROP TRIGGER IF EXISTS trg_bookings_bu_status;
DROP TRIGGER IF EXISTS trg_reviews_bi_active_spot;
DROP TRIGGER IF EXISTS trg_bookings_ai_audit;
DROP TRIGGER IF EXISTS trg_bookings_au_audit;
DROP TRIGGER IF EXISTS trg_bookings_ad_audit;
DROP TRIGGER IF EXISTS trg_reviews_ai_audit;
DROP TRIGGER IF EXISTS trg_reviews_au_audit;
DROP TRIGGER IF EXISTS trg_reviews_ad_audit;
DROP TRIGGER IF EXISTS trg_users_ai_audit;
DROP TRIGGER IF EXISTS trg_users_au_audit;
DROP TRIGGER IF EXISTS trg_users_ad_audit;

DELIMITER $$

-- ═══ Business-rule triggers ═════════════════════════════════════════════════

CREATE TRIGGER trg_bookings_bi_validate
BEFORE INSERT ON bookings
FOR EACH ROW
BEGIN
    IF NEW.tour_date <= CURDATE() THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Tours must be booked at least one day in advance.';
    END IF;
    IF NEW.status <> 'upcoming' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'New bookings must start as upcoming.';
    END IF;
END$$

-- State machine: upcoming → completed | cancelled. completed and cancelled are final.
CREATE TRIGGER trg_bookings_bu_status
BEFORE UPDATE ON bookings
FOR EACH ROW
BEGIN
    IF NEW.status <> OLD.status THEN
        IF OLD.status <> 'upcoming' THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Completed and cancelled bookings cannot change status.';
        END IF;
        IF NEW.status = 'cancelled' AND NEW.cancelled_at IS NULL THEN
            SET NEW.cancelled_at = NOW();
        END IF;
    END IF;

    -- Rescheduling an upcoming booking must also move it into the future.
    IF NEW.status = 'upcoming' AND NEW.tour_date <> OLD.tour_date AND NEW.tour_date <= CURDATE() THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Tours must be booked at least one day in advance.';
    END IF;
END$$

CREATE TRIGGER trg_reviews_bi_active_spot
BEFORE INSERT ON reviews
FOR EACH ROW
BEGIN
    IF (SELECT is_active FROM tourist_spots WHERE spot_id = NEW.spot_id) = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'This spot is not open for reviews.';
    END IF;
END$$

-- ═══ Audit triggers: bookings ═══════════════════════════════════════════════

CREATE TRIGGER trg_bookings_ai_audit
AFTER INSERT ON bookings
FOR EACH ROW
INSERT INTO audit_log (table_name, record_id, action, app_user_id, db_user, old_values, new_values)
VALUES ('bookings', NEW.booking_id, 'INSERT', @app_user_id, USER(), NULL,
        JSON_OBJECT('reference', NEW.reference, 'user_id', NEW.user_id, 'tour_id', NEW.tour_id,
                    'slot_id', NEW.slot_id, 'tour_date', NEW.tour_date, 'adults', NEW.adults,
                    'children', NEW.children, 'infants', NEW.infants, 'unit_price', NEW.unit_price,
                    'promo_code', NEW.promo_code, 'discount', NEW.discount, 'total', NEW.total,
                    'status', NEW.status, 'cancelled_at', NEW.cancelled_at))$$

CREATE TRIGGER trg_bookings_au_audit
AFTER UPDATE ON bookings
FOR EACH ROW
INSERT INTO audit_log (table_name, record_id, action, app_user_id, db_user, old_values, new_values)
VALUES ('bookings', NEW.booking_id, 'UPDATE', @app_user_id, USER(),
        JSON_OBJECT('slot_id', OLD.slot_id, 'tour_date', OLD.tour_date, 'adults', OLD.adults,
                    'children', OLD.children, 'infants', OLD.infants, 'discount', OLD.discount,
                    'total', OLD.total, 'status', OLD.status, 'cancelled_at', OLD.cancelled_at),
        JSON_OBJECT('slot_id', NEW.slot_id, 'tour_date', NEW.tour_date, 'adults', NEW.adults,
                    'children', NEW.children, 'infants', NEW.infants, 'discount', NEW.discount,
                    'total', NEW.total, 'status', NEW.status, 'cancelled_at', NEW.cancelled_at))$$

CREATE TRIGGER trg_bookings_ad_audit
AFTER DELETE ON bookings
FOR EACH ROW
INSERT INTO audit_log (table_name, record_id, action, app_user_id, db_user, old_values, new_values)
VALUES ('bookings', OLD.booking_id, 'DELETE', @app_user_id, USER(),
        JSON_OBJECT('reference', OLD.reference, 'user_id', OLD.user_id, 'tour_id', OLD.tour_id,
                    'tour_date', OLD.tour_date, 'total', OLD.total, 'status', OLD.status),
        NULL)$$

-- ═══ Audit triggers: reviews ════════════════════════════════════════════════

CREATE TRIGGER trg_reviews_ai_audit
AFTER INSERT ON reviews
FOR EACH ROW
INSERT INTO audit_log (table_name, record_id, action, app_user_id, db_user, old_values, new_values)
VALUES ('reviews', NEW.review_id, 'INSERT', @app_user_id, USER(), NULL,
        JSON_OBJECT('user_id', NEW.user_id, 'spot_id', NEW.spot_id, 'rating', NEW.rating,
                    'body', NEW.body, 'photo_url', NEW.photo_url))$$

CREATE TRIGGER trg_reviews_au_audit
AFTER UPDATE ON reviews
FOR EACH ROW
INSERT INTO audit_log (table_name, record_id, action, app_user_id, db_user, old_values, new_values)
VALUES ('reviews', NEW.review_id, 'UPDATE', @app_user_id, USER(),
        JSON_OBJECT('rating', OLD.rating, 'body', OLD.body, 'photo_url', OLD.photo_url),
        JSON_OBJECT('rating', NEW.rating, 'body', NEW.body, 'photo_url', NEW.photo_url))$$

CREATE TRIGGER trg_reviews_ad_audit
AFTER DELETE ON reviews
FOR EACH ROW
INSERT INTO audit_log (table_name, record_id, action, app_user_id, db_user, old_values, new_values)
VALUES ('reviews', OLD.review_id, 'DELETE', @app_user_id, USER(),
        JSON_OBJECT('user_id', OLD.user_id, 'spot_id', OLD.spot_id, 'rating', OLD.rating,
                    'body', OLD.body, 'photo_url', OLD.photo_url),
        NULL)$$

-- ═══ Audit triggers: users (never log password_hash) ════════════════════════

CREATE TRIGGER trg_users_ai_audit
AFTER INSERT ON users
FOR EACH ROW
INSERT INTO audit_log (table_name, record_id, action, app_user_id, db_user, old_values, new_values)
VALUES ('users', NEW.user_id, 'INSERT', @app_user_id, USER(), NULL,
        JSON_OBJECT('email', NEW.email, 'first_name', NEW.first_name, 'last_name', NEW.last_name,
                    'phone', NEW.phone, 'city', NEW.city, 'is_active', NEW.is_active))$$

CREATE TRIGGER trg_users_au_audit
AFTER UPDATE ON users
FOR EACH ROW
INSERT INTO audit_log (table_name, record_id, action, app_user_id, db_user, old_values, new_values)
VALUES ('users', NEW.user_id, 'UPDATE', @app_user_id, USER(),
        JSON_OBJECT('email', OLD.email, 'first_name', OLD.first_name, 'last_name', OLD.last_name,
                    'phone', OLD.phone, 'city', OLD.city, 'bio', OLD.bio, 'avatar_url', OLD.avatar_url,
                    'is_active', OLD.is_active, 'last_login_at', OLD.last_login_at),
        JSON_OBJECT('email', NEW.email, 'first_name', NEW.first_name, 'last_name', NEW.last_name,
                    'phone', NEW.phone, 'city', NEW.city, 'bio', NEW.bio, 'avatar_url', NEW.avatar_url,
                    'is_active', NEW.is_active, 'last_login_at', NEW.last_login_at,
                    'password_changed', OLD.password_hash <> NEW.password_hash))$$  -- JSON true/false, never the hash

CREATE TRIGGER trg_users_ad_audit
AFTER DELETE ON users
FOR EACH ROW
INSERT INTO audit_log (table_name, record_id, action, app_user_id, db_user, old_values, new_values)
VALUES ('users', OLD.user_id, 'DELETE', @app_user_id, USER(),
        JSON_OBJECT('email', OLD.email, 'first_name', OLD.first_name, 'last_name', OLD.last_name),
        NULL)$$

DELIMITER ;
