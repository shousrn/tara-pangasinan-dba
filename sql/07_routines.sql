-- ─────────────────────────────────────────────────────────────────────────────
-- Tara Pangasinan — Stored functions & procedures (handoff §4.7)
-- Run after 06_views.sql. Re-runnable (DROP … IF EXISTS first).
-- phpMyAdmin: paste the bodies with the SQL tab's "Delimiter" box set to $$.
--
-- Error convention for procedures the API calls (SIGNAL SQLSTATE '45000'):
--   MYSQL_ERRNO 50404 → not found (also used for "not yours", to avoid ID enumeration)
--   MYSQL_ERRNO 50409 → conflict with the current state
--   MYSQL_ERRNO 50422 → invalid argument
-- includes/db_errors.php turns errno 50xxx into HTTP status xxx with MESSAGE_TEXT.
-- Triggers (08_triggers.sql) use the default errno 1644 → HTTP 422.
-- ─────────────────────────────────────────────────────────────────────────────

USE tara_pangasinan;

DROP FUNCTION  IF EXISTS fn_distance_km;
DROP PROCEDURE IF EXISTS sp_nearby_spots;
DROP PROCEDURE IF EXISTS sp_cancel_booking;
DROP PROCEDURE IF EXISTS sp_sales_report;

DELIMITER $$

-- Great-circle distance between two coordinates (haversine formula, Earth
-- radius 6371 km). DETERMINISTIC: same inputs always give the same output.
-- Any NULL coordinate gives NULL.
CREATE FUNCTION fn_distance_km(
    p_lat1 DECIMAL(9,6), p_lng1 DECIMAL(9,6),
    p_lat2 DECIMAL(9,6), p_lng2 DECIMAL(9,6)
) RETURNS DECIMAL(8,2)
DETERMINISTIC
NO SQL
COMMENT 'Haversine distance in km between two lat/lng points'
BEGIN
    RETURN ROUND(6371 * 2 * ASIN(SQRT(
        POWER(SIN(RADIANS(p_lat2 - p_lat1) / 2), 2) +
        COS(RADIANS(p_lat1)) * COS(RADIANS(p_lat2)) *
        POWER(SIN(RADIANS(p_lng2 - p_lng1) / 2), 2)
    )), 2);
END$$

-- Active spots within p_radius_km of the spot p_slug, nearest first.
-- Used by api/spots/nearby.php for the "Nearby" section of details.html.
CREATE PROCEDURE sp_nearby_spots(IN p_slug VARCHAR(80), IN p_radius_km DECIMAL(6,2))
READS SQL DATA
COMMENT 'Spots within N km of a spot, nearest first'
BEGIN
    DECLARE v_spot_id SMALLINT UNSIGNED;
    DECLARE v_lat DECIMAL(9,6);
    DECLARE v_lng DECIMAL(9,6);

    IF p_radius_km IS NULL OR p_radius_km <= 0 OR p_radius_km > 200 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Radius must be between 0 and 200 km.', MYSQL_ERRNO = 50422;
    END IF;

    SELECT spot_id, lat, lng INTO v_spot_id, v_lat, v_lng
    FROM tourist_spots
    WHERE slug = p_slug AND is_active = 1;

    IF v_spot_id IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Spot not found.', MYSQL_ERRNO = 50404;
    END IF;

    SELECT c.slug, c.name, c.municipality_slug, c.municipality_name, c.category_name,
           c.image, c.short_desc, c.avg_rating, c.review_count,
           fn_distance_km(v_lat, v_lng, c.lat, c.lng) AS distance_km
    FROM v_spot_cards c
    WHERE c.is_active = 1
      AND c.spot_id <> v_spot_id
      AND c.lat IS NOT NULL AND c.lng IS NOT NULL
      AND fn_distance_km(v_lat, v_lng, c.lat, c.lng) <= p_radius_km
    ORDER BY distance_km, c.name;
END$$

-- Cancels a booking owned by p_user_id. The ownership + state rules live in
-- the database, so phpMyAdmin, scripts and the app all obey the same rules.
-- The UPDATE is conditional (… AND status = 'upcoming'), so two concurrent
-- cancels cannot both succeed: the second one changes 0 rows and is reported
-- as a conflict. trg_bookings_bu_status stamps cancelled_at.
CREATE PROCEDURE sp_cancel_booking(IN p_booking_id INT UNSIGNED, IN p_user_id INT UNSIGNED)
MODIFIES SQL DATA
COMMENT 'Cancel an upcoming booking that belongs to the given user'
BEGIN
    DECLARE v_status VARCHAR(10);

    UPDATE bookings
    SET status = 'cancelled'
    WHERE booking_id = p_booking_id
      AND user_id    = p_user_id
      AND status     = 'upcoming';

    IF ROW_COUNT() = 0 THEN
        SELECT status INTO v_status
        FROM bookings
        WHERE booking_id = p_booking_id AND user_id = p_user_id;

        IF v_status IS NULL THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Booking not found.', MYSQL_ERRNO = 50404;
        ELSEIF v_status = 'cancelled' THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Booking already cancelled.', MYSQL_ERRNO = 50409;
        ELSE
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Cannot cancel a completed tour.', MYSQL_ERRNO = 50409;
        END IF;
    END IF;
END$$

-- Monthly sales per tour for one year (by tour date), excluding cancelled bookings.
CREATE PROCEDURE sp_sales_report(IN p_year SMALLINT UNSIGNED)
READS SQL DATA
COMMENT 'Monthly bookings, guests and revenue per tour for a year'
BEGIN
    IF p_year IS NULL OR p_year NOT BETWEEN 2000 AND 2100 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Year must be between 2000 and 2100.', MYSQL_ERRNO = 50422;
    END IF;

    SELECT MONTH(b.tour_date)             AS month_no,
           MONTHNAME(b.tour_date)         AS month_name,
           t.slug                         AS tour_slug,
           t.name                         AS tour_name,
           COUNT(*)                       AS bookings,
           SUM(b.adults + b.children)     AS paying_guests,
           SUM(b.total)                   AS revenue
    FROM bookings b
    JOIN tours t ON t.tour_id = b.tour_id
    WHERE b.status <> 'cancelled'
      AND b.tour_date >= MAKEDATE(p_year, 1)
      AND b.tour_date <  MAKEDATE(p_year + 1, 1)
    GROUP BY month_no, month_name, t.tour_id, t.slug, t.name
    ORDER BY month_no, revenue DESC, t.slug;
END$$

DELIMITER ;
