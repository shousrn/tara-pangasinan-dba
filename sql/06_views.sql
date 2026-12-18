-- ─────────────────────────────────────────────────────────────────────────────
-- Tara Pangasinan — Views (handoff §4.6)
-- Run after 05_seed_demo.sql. Re-runnable (CREATE OR REPLACE).
--
-- Why views:
--   * Derived data (ratings, counts, latest population) is COMPUTED here, never
--     stored in base tables — this is what keeps the schema in 3NF (v1 finding #11).
--   * The API reads cards from one view instead of repeating 5-table joins.
--   * Security: the read-only reporting role is granted SELECT on views only, so
--     it never touches base tables (see 09_security.sql).
--
-- Aggregates are computed in derived tables BEFORE joining, so a spot with
-- 6 reviews and 3 fees does not fan out into 18 rows and inflate the counts.
-- MariaDB 10.4 has no JSON_ARRAYAGG: lists use GROUP_CONCAT(... SEPARATOR '||').
-- ─────────────────────────────────────────────────────────────────────────────

USE tara_pangasinan;

-- ── v_spot_cards: one row per tourist spot with location, category and live stats ──
CREATE OR REPLACE VIEW v_spot_cards AS
SELECT
    s.spot_id,
    s.slug,
    s.name,
    s.spot_type,
    s.short_desc,
    s.description,
    s.image,
    s.address_line,
    s.lat,
    s.lng,
    s.is_open_24h,
    s.opening_time,
    s.closing_time,
    s.schedule_note,
    s.year_established,
    s.best_time_to_visit,
    s.contact_phone,
    s.website,
    s.is_active,
    c.category_id,
    c.name               AS category_name,
    c.slug               AS category_slug,
    m.municipality_id,
    m.slug               AS municipality_slug,
    m.name               AS municipality_name,
    m.lgu_type,
    d.district_id,
    d.district_no,
    d.name               AS district_name,
    ROUND(r.avg_rating, 2)        AS avg_rating,     -- NULL = no reviews yet
    COALESCE(r.review_count, 0)   AS review_count,
    COALESCE(sv.save_count, 0)    AS save_count,
    f.min_fee,
    f.max_fee,
    CASE WHEN f.min_fee IS NULL THEN NULL             -- no fee data recorded
         WHEN f.min_fee = 0     THEN 1 ELSE 0 END    AS is_free
FROM tourist_spots s
JOIN categories     c ON c.category_id     = s.category_id
JOIN municipalities m ON m.municipality_id = s.municipality_id
JOIN districts      d ON d.district_id     = m.district_id
LEFT JOIN (SELECT spot_id, AVG(rating) AS avg_rating, COUNT(*) AS review_count
           FROM reviews GROUP BY spot_id) r  ON r.spot_id  = s.spot_id
LEFT JOIN (SELECT spot_id, COUNT(*) AS save_count
           FROM saved_spots GROUP BY spot_id) sv ON sv.spot_id = s.spot_id
LEFT JOIN (SELECT spot_id, MIN(amount_min) AS min_fee,
                  MAX(COALESCE(amount_max, amount_min)) AS max_fee
           FROM spot_fees GROUP BY spot_id) f  ON f.spot_id  = s.spot_id;

-- ── v_municipality_directory: the "Towns" page — every LGU with its latest census ──
CREATE OR REPLACE VIEW v_municipality_directory AS
SELECT
    m.municipality_id,
    m.slug,
    m.name,
    m.lgu_type,
    m.tagline,
    m.description,
    m.land_area_km2,
    m.income_class,
    m.barangay_count,
    m.zip_code,
    m.lat,
    m.lng,
    m.image,
    d.district_id,
    d.district_no,
    d.name                         AS district_name,
    p.census_year                  AS population_year,
    p.population,
    ROUND(p.population / m.land_area_km2, 1) AS density_per_km2,
    COALESCE(sc.spot_count, 0)     AS spot_count,
    COALESCE(dc.delicacy_count, 0) AS delicacy_count,
    COALESCE(fc.festival_count, 0) AS festival_count
FROM municipalities m
JOIN districts d ON d.district_id = m.district_id
LEFT JOIN (SELECT municipality_id, MAX(census_year) AS census_year
           FROM municipality_populations GROUP BY municipality_id) lp
       ON lp.municipality_id = m.municipality_id
LEFT JOIN municipality_populations p
       ON p.municipality_id = lp.municipality_id AND p.census_year = lp.census_year
LEFT JOIN (SELECT municipality_id, COUNT(*) AS spot_count
           FROM tourist_spots WHERE is_active = 1 GROUP BY municipality_id) sc
       ON sc.municipality_id = m.municipality_id
LEFT JOIN (SELECT municipality_id, COUNT(*) AS delicacy_count
           FROM delicacies GROUP BY municipality_id) dc
       ON dc.municipality_id = m.municipality_id
LEFT JOIN (SELECT municipality_id, COUNT(*) AS festival_count
           FROM festivals GROUP BY municipality_id) fc
       ON fc.municipality_id = m.municipality_id;

-- ── v_district_summary: one row per district, totals derived from its towns ──
-- Built on v_municipality_directory (a view over a view) so "latest census" and
-- "active spots" are defined in exactly one place.
CREATE OR REPLACE VIEW v_district_summary AS
SELECT
    d.district_id,
    d.district_no,
    d.name                              AS district_name,
    d.description,
    pr.name                             AS province_name,
    COUNT(md.municipality_id)           AS municipality_count,
    SUM(md.lgu_type <> 'Municipality')  AS city_count,
    SUM(md.population)                  AS total_population,
    SUM(md.land_area_km2)               AS total_land_area_km2,
    SUM(md.barangay_count)              AS total_barangays,
    SUM(md.spot_count)                  AS spot_count,
    SUM(md.delicacy_count)              AS delicacy_count,
    SUM(md.festival_count)              AS festival_count,
    ROUND(dr.avg_rating, 2)             AS avg_spot_rating,
    COALESCE(dr.review_count, 0)        AS review_count
FROM districts d
JOIN provinces pr ON pr.province_id = d.province_id
LEFT JOIN v_municipality_directory md ON md.district_id = d.district_id
LEFT JOIN (SELECT m.district_id, AVG(r.rating) AS avg_rating, COUNT(*) AS review_count
           FROM reviews r
           JOIN tourist_spots  s ON s.spot_id = r.spot_id AND s.is_active = 1
           JOIN municipalities m ON m.municipality_id = s.municipality_id
           GROUP BY m.district_id) dr ON dr.district_id = d.district_id
GROUP BY d.district_id, d.district_no, d.name, d.description, pr.name,
         dr.avg_rating, dr.review_count;

-- ── v_tour_cards: tours for plan.html, with badge, inclusions and stops ──
-- The tour "rating" is derived from reviews of the spots it visits (v1 stored
-- made-up numbers, finding #12). Festival/food tours have no stops → NULL.
CREATE OR REPLACE VIEW v_tour_cards AS
SELECT
    t.tour_id,
    t.slug,
    t.name,
    t.duration_hours_min,
    t.duration_hours_max,
    t.price_per_guest,
    t.max_guests_per_slot,
    t.image,
    t.meeting_point,
    t.is_active,
    m.municipality_id,
    m.slug                      AS municipality_slug,
    m.name                      AS municipality_name,
    d.district_no,
    b.label                     AS badge_label,
    b.color_hex                 AS badge_color,
    inc.inclusions,                                  -- 'item||item||…' in sort order
    COALESCE(st.stop_count, 0)  AS stop_count,
    st.stop_slugs,                                   -- 'slug||slug' in stop order
    ROUND(rv.avg_rating, 2)     AS avg_rating,
    COALESCE(rv.review_count, 0) AS review_count
FROM tours t
JOIN municipalities m ON m.municipality_id = t.municipality_id
JOIN districts      d ON d.district_id     = m.district_id
LEFT JOIN tour_badges b ON b.badge_id = t.badge_id
LEFT JOIN (SELECT tour_id,
                  GROUP_CONCAT(item ORDER BY sort_order, inclusion_id SEPARATOR '||') AS inclusions
           FROM tour_inclusions GROUP BY tour_id) inc ON inc.tour_id = t.tour_id
LEFT JOIN (SELECT ts.tour_id, COUNT(*) AS stop_count,
                  GROUP_CONCAT(s.slug ORDER BY ts.stop_order SEPARATOR '||') AS stop_slugs
           FROM tour_spots ts JOIN tourist_spots s ON s.spot_id = ts.spot_id
           GROUP BY ts.tour_id) st ON st.tour_id = t.tour_id
LEFT JOIN (SELECT ts.tour_id, AVG(r.rating) AS avg_rating, COUNT(*) AS review_count
           FROM tour_spots ts JOIN reviews r ON r.spot_id = ts.spot_id
           GROUP BY ts.tour_id) rv ON rv.tour_id = t.tour_id;

-- ── v_festival_calendar: festivals with a readable "when" label ──
CREATE OR REPLACE VIEW v_festival_calendar AS
SELECT
    f.festival_id,
    f.slug,
    f.name,
    f.short_desc,
    f.description,
    f.image,
    f.month_start,
    f.month_end,
    f.fixed_day,
    f.schedule_note,
    CASE
        WHEN f.month_start IS NULL
            THEN COALESCE(f.schedule_note, 'Date varies')
        WHEN f.month_end IS NOT NULL AND f.month_end <> f.month_start
            THEN CONCAT(ELT(f.month_start, 'January','February','March','April','May','June','July',
                            'August','September','October','November','December'),
                        ' – ',
                        ELT(f.month_end, 'January','February','March','April','May','June','July',
                            'August','September','October','November','December'))
        WHEN f.fixed_day IS NOT NULL
            THEN CONCAT(ELT(f.month_start, 'January','February','March','April','May','June','July',
                            'August','September','October','November','December'),
                        ' ', f.fixed_day)
        ELSE ELT(f.month_start, 'January','February','March','April','May','June','July',
                 'August','September','October','November','December')
    END                          AS when_label,
    m.municipality_id,
    m.slug                       AS municipality_slug,
    m.name                       AS municipality_name,
    d.district_no,
    dl.slug                      AS featured_delicacy_slug,
    dl.name                      AS featured_delicacy_name
FROM festivals f
JOIN municipalities m ON m.municipality_id = f.municipality_id
JOIN districts      d ON d.district_id     = m.district_id
LEFT JOIN delicacies dl ON dl.delicacy_id  = f.featured_delicacy_id;

-- ── v_municipality_activities: "things to do" per town ──
-- Not a table: it is derived from spot activities UNION festival activities.
CREATE OR REPLACE VIEW v_municipality_activities AS
SELECT m.municipality_id, m.slug AS municipality_slug, m.name AS municipality_name,
       a.activity_id, a.name AS activity_name, a.slug AS activity_slug,
       'spot' AS source_type, s.slug AS source_slug, s.name AS source_name
FROM spot_activities sa
JOIN activities     a ON a.activity_id     = sa.activity_id
JOIN tourist_spots  s ON s.spot_id         = sa.spot_id AND s.is_active = 1
JOIN municipalities m ON m.municipality_id = s.municipality_id
UNION
SELECT m.municipality_id, m.slug, m.name,
       a.activity_id, a.name, a.slug,
       'festival', f.slug, f.name
FROM festival_activities fa
JOIN activities     a ON a.activity_id     = fa.activity_id
JOIN festivals      f ON f.festival_id     = fa.festival_id
JOIN municipalities m ON m.municipality_id = f.municipality_id;

-- ── v_booking_details: a booking with everything the profile page shows ──
CREATE OR REPLACE VIEW v_booking_details AS
SELECT
    b.booking_id,
    b.reference,
    b.user_id,
    CONCAT(u.first_name, ' ', u.last_name)    AS user_name,     -- NULL for guest bookings
    t.tour_id,
    t.slug                                    AS tour_slug,
    t.name                                    AS tour_name,
    t.image                                   AS tour_image,
    m.name                                    AS tour_municipality,
    ts.slot_id,
    ts.start_time,
    TIME_FORMAT(ts.start_time, '%l:%i %p')    AS slot_time_label, -- '8:00 AM' (v1 API value)
    ts.label                                  AS slot_label,
    b.tour_date,
    b.adults,
    b.children,
    b.infants,
    b.adults + b.children                     AS paying_guests,
    b.unit_price,
    COALESCE(ad.addon_price_per_guest, 0)     AS addon_price_per_guest,
    ad.addon_names,
    b.promo_code,
    b.discount,
    b.total,
    b.status,
    b.contact_name,
    b.contact_email,
    b.contact_phone,
    b.special_requests,
    b.booked_at,
    b.cancelled_at
FROM bookings b
JOIN tours          t  ON t.tour_id          = b.tour_id
JOIN municipalities m  ON m.municipality_id  = t.municipality_id
JOIN time_slots     ts ON ts.slot_id         = b.slot_id
LEFT JOIN users     u  ON u.user_id          = b.user_id
LEFT JOIN (SELECT ba.booking_id,
                  SUM(ba.price_charged) AS addon_price_per_guest,
                  GROUP_CONCAT(a.name ORDER BY a.addon_id SEPARATOR '||') AS addon_names
           FROM booking_addons ba JOIN addons a ON a.addon_id = ba.addon_id
           GROUP BY ba.booking_id) ad ON ad.booking_id = b.booking_id;

-- ── v_public_reviews: reviews safe to show anyone (no email, last initial only) ──
CREATE OR REPLACE VIEW v_public_reviews AS
SELECT
    r.review_id,
    r.spot_id,
    s.slug                                         AS spot_slug,
    s.name                                         AS spot_name,
    r.user_id,
    CONCAT(u.first_name, ' ', LEFT(u.last_name, 1), '.') AS reviewer_name,
    r.rating,
    r.body,
    r.photo_url,
    r.created_at,
    r.updated_at
FROM reviews r
JOIN users         u ON u.user_id = r.user_id
JOIN tourist_spots s ON s.spot_id = r.spot_id;
