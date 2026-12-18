-- ─────────────────────────────────────────────────────────────────────────────
-- Tara Pangasinan — Schema v2
-- Target  : MariaDB 10.4 (XAMPP). Portable to MySQL 8 per handoff §11.
-- Engine  : InnoDB everywhere (FKs + transactions).
-- Charset : utf8mb4 / utf8mb4_unicode_ci everywhere.
-- Run     : mysql --default-character-set=utf8mb4 -u root -e "source C:/full/path/01_schema.sql"
-- Order   : see docs/DBA/DBA_REDEVELOPMENT_HANDOFF.md §4.3. Views/routines/triggers/security
--           are separate files (06-09) and run after this one and after the seeds.
-- ─────────────────────────────────────────────────────────────────────────────

USE tara_pangasinan;

SET FOREIGN_KEY_CHECKS = 0;

DROP TABLE IF EXISTS login_attempts;
DROP TABLE IF EXISTS audit_log;
DROP TABLE IF EXISTS contact_messages;
DROP TABLE IF EXISTS booking_addons;
DROP TABLE IF EXISTS bookings;
DROP TABLE IF EXISTS promos;
DROP TABLE IF EXISTS addons;
DROP TABLE IF EXISTS time_slots;
DROP TABLE IF EXISTS tour_inclusions;
DROP TABLE IF EXISTS tour_spots;
DROP TABLE IF EXISTS tours;
DROP TABLE IF EXISTS tour_badges;
DROP TABLE IF EXISTS saved_spots;
DROP TABLE IF EXISTS reviews;
DROP TABLE IF EXISTS users;
DROP TABLE IF EXISTS festival_activities;
DROP TABLE IF EXISTS festivals;
DROP TABLE IF EXISTS delicacies;
DROP TABLE IF EXISTS spot_activities;
DROP TABLE IF EXISTS activities;
DROP TABLE IF EXISTS spot_tips;
DROP TABLE IF EXISTS spot_images;
DROP TABLE IF EXISTS spot_fees;
DROP TABLE IF EXISTS tourist_spots;
DROP TABLE IF EXISTS categories;
DROP TABLE IF EXISTS municipality_populations;
DROP TABLE IF EXISTS municipalities;
DROP TABLE IF EXISTS districts;
DROP TABLE IF EXISTS provinces;

SET FOREIGN_KEY_CHECKS = 1;

-- ═══════════════════════════════════════════════════════════════════════════
-- GEOGRAPHY: provinces → districts → municipalities
-- ═══════════════════════════════════════════════════════════════════════════

-- provinces.capital_municipality_id is a forward reference to municipalities,
-- which itself references districts → provinces: a circular reference. Create
-- the table without that FK, then ALTER it in after municipalities exists
-- (see bottom of this section). Seed order: province (capital NULL) → districts
-- → municipalities → UPDATE provinces SET capital_municipality_id.
CREATE TABLE provinces (
    province_id             TINYINT UNSIGNED AUTO_INCREMENT PRIMARY KEY COMMENT 'Surrogate key.',
    name                    VARCHAR(100) NOT NULL COMMENT 'Province name; unique.',
    region                  VARCHAR(100) NOT NULL COMMENT 'Administrative region, e.g. Region I (Ilocos Region).',
    capital_municipality_id SMALLINT UNSIGNED NULL COMMENT 'Capital town. FK to municipalities, SET NULL. Filled after the towns exist (circular reference).',
    description             TEXT NULL COMMENT 'Short introduction shown on the Towns page.',
    CONSTRAINT uq_provinces_name UNIQUE (name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    COMMENT='The province at the top of the location hierarchy (Pangasinan).';

CREATE TABLE districts (
    district_id TINYINT UNSIGNED AUTO_INCREMENT PRIMARY KEY COMMENT 'Surrogate key.',
    province_id TINYINT UNSIGNED NOT NULL COMMENT 'Province the district belongs to. FK to provinces, RESTRICT.',
    district_no TINYINT UNSIGNED NOT NULL COMMENT 'District number (1-20), unique within the province.',
    name        VARCHAR(50) NOT NULL COMMENT 'Display name, e.g. 1st District.',
    description VARCHAR(500) NULL COMMENT 'One-line description of the district.',
    CONSTRAINT uq_districts_province_no UNIQUE (province_id, district_no),
    CONSTRAINT chk_districts_no CHECK (district_no BETWEEN 1 AND 20),
    CONSTRAINT fk_districts_province FOREIGN KEY (province_id)
        REFERENCES provinces (province_id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    COMMENT='Congressional districts of a province (Pangasinan has 6).';

-- No province_id column here: it would be transitive through district_id (3NF).
-- No population column here either: see municipality_populations below.
CREATE TABLE municipalities (
    municipality_id SMALLINT UNSIGNED AUTO_INCREMENT PRIMARY KEY COMMENT 'Surrogate key.',
    district_id     TINYINT UNSIGNED NOT NULL COMMENT 'District the town belongs to. FK to districts, RESTRICT.',
    name            VARCHAR(100) NOT NULL COMMENT 'Official name; unique.',
    slug            VARCHAR(80) NOT NULL COMMENT 'URL key used by the API (e.g. bolinao); unique.',
    lgu_type        ENUM('Municipality', 'Component City', 'Independent Component City')
                        NOT NULL DEFAULT 'Municipality' COMMENT 'Local government unit type: Municipality, Component City or Independent Component City.',
    tagline         VARCHAR(150) NULL COMMENT 'One-line summary shown on town cards.',
    description     TEXT NULL COMMENT 'Longer description for the town page.',
    land_area_km2   DECIMAL(8,2) NULL COMMENT 'Land area in square kilometres; must be positive.',
    income_class    TINYINT UNSIGNED NULL COMMENT 'LGU income class 1-6 (1 = highest income), from each town''s Wikipedia infobox; the year is not stated, so check DOF-BLGF before citing it as current.',
    barangay_count  SMALLINT UNSIGNED NULL COMMENT 'Number of barangays in the town.',
    zip_code        CHAR(4) NULL COMMENT 'Four-digit postal code; unique.',
    lat             DECIMAL(9,6) NULL COMMENT 'Latitude of the town centre (15.0-17.0).',
    lng             DECIMAL(9,6) NULL COMMENT 'Longitude of the town centre (119.5-121.0).',
    image           VARCHAR(255) NULL COMMENT 'Path of the town photo, if any.',
    created_at      DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT 'When the row was created.',
    updated_at      DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT 'When the row was last changed (set automatically).',
    CONSTRAINT uq_municipalities_name UNIQUE (name),
    CONSTRAINT uq_municipalities_slug UNIQUE (slug),
    CONSTRAINT uq_municipalities_zip UNIQUE (zip_code),
    CONSTRAINT chk_municipalities_area CHECK (land_area_km2 IS NULL OR land_area_km2 > 0),
    CONSTRAINT chk_municipalities_income CHECK (income_class IS NULL OR income_class BETWEEN 1 AND 6),
    CONSTRAINT chk_municipalities_lat CHECK (lat IS NULL OR lat BETWEEN 15.0 AND 17.0),
    CONSTRAINT chk_municipalities_lng CHECK (lng IS NULL OR lng BETWEEN 119.5 AND 121.0),
    CONSTRAINT fk_municipalities_district FOREIGN KEY (district_id)
        REFERENCES districts (district_id) ON DELETE RESTRICT,
    -- Data domain: formats and allowed values the column type alone does not enforce.
    CONSTRAINT chk_municipalities_slug CHECK (slug REGEXP '(?-i)^[a-z0-9]+(-[a-z0-9]+)*$')
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    COMMENT='Towns and cities (48 LGUs). Each belongs to one district; the province is reached through the district (3NF).';

ALTER TABLE provinces
    ADD CONSTRAINT fk_provinces_capital FOREIGN KEY (capital_municipality_id)
        REFERENCES municipalities (municipality_id) ON DELETE SET NULL;

-- Census history: one row per town per census year. A population_2015/2020/2024
-- column layout would be a repeating group (1NF) and need ALTER TABLE every
-- census; this table avoids both. Province totals are SUM()'d, never stored.
CREATE TABLE municipality_populations (
    municipality_id SMALLINT UNSIGNED NOT NULL COMMENT 'Town. FK to municipalities, CASCADE. Part of the primary key.',
    census_year     SMALLINT UNSIGNED NOT NULL COMMENT 'Census year (1900-2100). Part of the primary key.',
    population      INT UNSIGNED NOT NULL COMMENT 'Population counted in that census; must be positive.',
    source          VARCHAR(100) NOT NULL COMMENT 'Citation for the figure (PSA census, via PhilAtlas or Wikipedia).',
    PRIMARY KEY (municipality_id, census_year),
    CONSTRAINT chk_municipality_populations_year CHECK (census_year BETWEEN 1900 AND 2100),
    CONSTRAINT chk_municipality_populations_value CHECK (population > 0),
    CONSTRAINT fk_municipality_populations_municipality FOREIGN KEY (municipality_id)
        REFERENCES municipalities (municipality_id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    COMMENT='Census population per town and census year (2015, 2020, 2024). A table instead of population_YYYY columns (1NF); province totals are summed, never stored.';

-- ═══════════════════════════════════════════════════════════════════════════
-- CATALOG: categories, tourist_spots (+ fees/images/tips/activities),
--          delicacies, festivals (+ activities)
-- ═══════════════════════════════════════════════════════════════════════════

CREATE TABLE categories (
    category_id TINYINT UNSIGNED AUTO_INCREMENT PRIMARY KEY COMMENT 'Surrogate key.',
    name        VARCHAR(50) NOT NULL COMMENT 'Category name; unique.',
    slug        VARCHAR(50) NOT NULL COMMENT 'URL key; unique.',
    icon        VARCHAR(255) NULL COMMENT 'Path of the category icon.',
    description VARCHAR(300) NULL COMMENT 'Short description of the category.',
    CONSTRAINT uq_categories_name UNIQUE (name),
    CONSTRAINT uq_categories_slug UNIQUE (slug),
    -- Data domain: formats and allowed values the column type alone does not enforce.
    CONSTRAINT chk_categories_slug CHECK (slug REGEXP '(?-i)^[a-z0-9]+(-[a-z0-9]+)*$')
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    COMMENT='Kinds of tourist spot (Nature, Beach, Historical, Religious).';

CREATE TABLE tourist_spots (
    spot_id            SMALLINT UNSIGNED AUTO_INCREMENT PRIMARY KEY COMMENT 'Surrogate key.',
    municipality_id    SMALLINT UNSIGNED NOT NULL COMMENT 'Town the spot is in. FK to municipalities, RESTRICT.',
    category_id        TINYINT UNSIGNED NOT NULL COMMENT 'Kind of spot. FK to categories, RESTRICT.',
    slug               VARCHAR(80) NOT NULL COMMENT 'URL key used by the API (e.g. hundred-islands); unique.',
    name               VARCHAR(150) NOT NULL COMMENT 'Display name.',
    spot_type          VARCHAR(80) NULL COMMENT 'Finer description of the spot, e.g. Golden Sand Beach.',
    short_desc         VARCHAR(300) NOT NULL COMMENT 'One-paragraph summary for cards.',
    description        TEXT NOT NULL COMMENT 'Full description for the details page; part of the FULLTEXT index.',
    image              VARCHAR(255) NOT NULL COMMENT 'Path of the main photo.',
    address_line       VARCHAR(200) NULL COMMENT 'Barangay or landmark text.',
    lat                DECIMAL(9,6) NULL COMMENT 'Latitude (15.0-17.0); used by fn_distance_km and the map.',
    lng                DECIMAL(9,6) NULL COMMENT 'Longitude (119.5-121.0).',
    is_open_24h        BOOLEAN NOT NULL DEFAULT 0 COMMENT '1 when the spot never closes; then opening/closing times must be NULL.',
    opening_time       TIME NULL COMMENT 'Daily opening time, if fixed.',
    closing_time       TIME NULL COMMENT 'Daily closing time; must be after opening_time.',
    schedule_note      VARCHAR(150) NULL COMMENT 'Free-text schedule detail that does not fit the time columns.',
    year_established   SMALLINT UNSIGNED NULL COMMENT 'Year built or founded (1500-2100), for historical spots.',
    best_time_to_visit VARCHAR(80) NULL COMMENT 'Recommended season or time of day.',
    contact_phone      VARCHAR(30) NULL COMMENT 'Contact number, if published.',
    website            VARCHAR(255) NULL COMMENT 'Official website, if any.',
    is_active          BOOLEAN NOT NULL DEFAULT 1 COMMENT '0 hides the spot from the app (and blocks new reviews) without deleting it.',
    created_at         DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT 'When the row was created.',
    updated_at         DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT 'When the row was last changed (set automatically).',
    CONSTRAINT uq_tourist_spots_slug UNIQUE (slug),
    CONSTRAINT chk_tourist_spots_lat CHECK (lat IS NULL OR lat BETWEEN 15.0 AND 17.0),
    CONSTRAINT chk_tourist_spots_lng CHECK (lng IS NULL OR lng BETWEEN 119.5 AND 121.0),
    CONSTRAINT chk_tourist_spots_year CHECK (year_established IS NULL OR year_established BETWEEN 1500 AND 2100),
    CONSTRAINT chk_tourist_spots_24h CHECK (is_open_24h = 0 OR (opening_time IS NULL AND closing_time IS NULL)),
    CONSTRAINT chk_tourist_spots_hours CHECK (opening_time IS NULL OR closing_time IS NULL OR closing_time > opening_time),
    CONSTRAINT fk_tourist_spots_municipality FOREIGN KEY (municipality_id)
        REFERENCES municipalities (municipality_id) ON DELETE RESTRICT,
    CONSTRAINT fk_tourist_spots_category FOREIGN KEY (category_id)
        REFERENCES categories (category_id) ON DELETE RESTRICT,
    INDEX idx_tourist_spots_municipality_category (municipality_id, category_id),
    INDEX idx_tourist_spots_category (category_id),
    FULLTEXT INDEX ft_tourist_spots_search (name, short_desc, description),
    -- Data domain: formats and allowed values the column type alone does not enforce.
    CONSTRAINT chk_tourist_spots_slug CHECK (slug REGEXP '(?-i)^[a-z0-9]+(-[a-z0-9]+)*$'),
    CONSTRAINT chk_tourist_spots_open_24h_flag CHECK (is_open_24h IN (0, 1)),
    CONSTRAINT chk_tourist_spots_active_flag CHECK (is_active IN (0, 1))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    COMMENT='Places to visit. Ratings are not stored here: v_spot_cards derives them from reviews.';

CREATE TABLE spot_fees (
    fee_id     INT UNSIGNED AUTO_INCREMENT PRIMARY KEY COMMENT 'Surrogate key.',
    spot_id    SMALLINT UNSIGNED NOT NULL COMMENT 'Spot the fee belongs to. FK to tourist_spots, CASCADE.',
    fee_label  VARCHAR(60) NOT NULL COMMENT 'What the fee is for, e.g. Adults; unique per spot.',
    amount_min DECIMAL(8,2) NOT NULL COMMENT 'Fee in pesos (lowest amount when it is a range); 0 = free.',
    amount_max DECIMAL(8,2) NULL COMMENT 'Highest amount when the fee is a range, else NULL.',
    note       VARCHAR(150) NULL COMMENT 'Extra detail about the fee.',
    CONSTRAINT uq_spot_fees_spot_label UNIQUE (spot_id, fee_label),
    CONSTRAINT chk_spot_fees_min CHECK (amount_min >= 0),
    CONSTRAINT chk_spot_fees_max CHECK (amount_max IS NULL OR amount_max >= amount_min),
    CONSTRAINT fk_spot_fees_spot FOREIGN KEY (spot_id)
        REFERENCES tourist_spots (spot_id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    COMMENT='Entrance and other fees of a spot, one row per fee (was one text column in v1: 1NF).';

CREATE TABLE spot_images (
    image_id   INT UNSIGNED AUTO_INCREMENT PRIMARY KEY COMMENT 'Surrogate key.',
    spot_id    SMALLINT UNSIGNED NOT NULL COMMENT 'Spot. FK to tourist_spots, CASCADE.',
    image_url  VARCHAR(255) NOT NULL COMMENT 'Path of the photo; unique per spot.',
    caption    VARCHAR(200) NULL COMMENT 'Optional caption.',
    sort_order TINYINT UNSIGNED NOT NULL DEFAULT 0 COMMENT 'Display order in the gallery.',
    CONSTRAINT uq_spot_images_spot_url UNIQUE (spot_id, image_url),
    CONSTRAINT fk_spot_images_spot FOREIGN KEY (spot_id)
        REFERENCES tourist_spots (spot_id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    COMMENT='Gallery photos of a spot.';

CREATE TABLE spot_tips (
    tip_id     INT UNSIGNED AUTO_INCREMENT PRIMARY KEY COMMENT 'Surrogate key.',
    spot_id    SMALLINT UNSIGNED NOT NULL COMMENT 'Spot. FK to tourist_spots, CASCADE.',
    tip        VARCHAR(500) NOT NULL COMMENT 'Tip text.',
    sort_order TINYINT UNSIGNED NOT NULL DEFAULT 0 COMMENT 'Display order.',
    CONSTRAINT fk_spot_tips_spot FOREIGN KEY (spot_id)
        REFERENCES tourist_spots (spot_id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    COMMENT='Visitor tips for a spot.';

CREATE TABLE activities (
    activity_id SMALLINT UNSIGNED AUTO_INCREMENT PRIMARY KEY COMMENT 'Surrogate key.',
    name        VARCHAR(80) NOT NULL COMMENT 'Activity name; unique.',
    slug        VARCHAR(80) NOT NULL COMMENT 'URL key; unique.',
    CONSTRAINT uq_activities_name UNIQUE (name),
    CONSTRAINT uq_activities_slug UNIQUE (slug),
    -- Data domain: formats and allowed values the column type alone does not enforce.
    CONSTRAINT chk_activities_slug CHECK (slug REGEXP '(?-i)^[a-z0-9]+(-[a-z0-9]+)*$')
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    COMMENT='Things to do (Swimming, Photography...), shared by spots and festivals.';

CREATE TABLE spot_activities (
    spot_id     SMALLINT UNSIGNED NOT NULL COMMENT 'Spot. FK to tourist_spots, CASCADE. Part of the primary key.',
    activity_id SMALLINT UNSIGNED NOT NULL COMMENT 'Activity. FK to activities, RESTRICT. Part of the primary key.',
    PRIMARY KEY (spot_id, activity_id),
    CONSTRAINT fk_spot_activities_spot FOREIGN KEY (spot_id)
        REFERENCES tourist_spots (spot_id) ON DELETE CASCADE,
    CONSTRAINT fk_spot_activities_activity FOREIGN KEY (activity_id)
        REFERENCES activities (activity_id) ON DELETE RESTRICT,
    INDEX idx_spot_activities_activity (activity_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    COMMENT='Which activities each spot offers (many-to-many junction).';

CREATE TABLE delicacies (
    delicacy_id     SMALLINT UNSIGNED AUTO_INCREMENT PRIMARY KEY COMMENT 'Surrogate key.',
    municipality_id SMALLINT UNSIGNED NOT NULL COMMENT 'Town the delicacy comes from. FK to municipalities, RESTRICT.',
    slug            VARCHAR(80) NOT NULL COMMENT 'URL key; unique.',
    name            VARCHAR(150) NOT NULL COMMENT 'Display name.',
    delicacy_type   VARCHAR(60) NULL COMMENT 'Kind of food, e.g. Rice cake.',
    short_desc      VARCHAR(300) NOT NULL COMMENT 'One-paragraph summary.',
    description     TEXT NOT NULL COMMENT 'Full description.',
    image           VARCHAR(255) NOT NULL COMMENT 'Path of the photo.',
    price_note      VARCHAR(100) NULL COMMENT 'Typical price, as text.',
    where_to_buy    VARCHAR(200) NULL COMMENT 'Where visitors can buy it.',
    created_at      DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT 'When the row was created.',
    updated_at      DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT 'When the row was last changed (set automatically).',
    CONSTRAINT uq_delicacies_slug UNIQUE (slug),
    CONSTRAINT fk_delicacies_municipality FOREIGN KEY (municipality_id)
        REFERENCES municipalities (municipality_id) ON DELETE RESTRICT,
    INDEX idx_delicacies_municipality (municipality_id),
    -- Data domain: formats and allowed values the column type alone does not enforce.
    CONSTRAINT chk_delicacies_slug CHECK (slug REGEXP '(?-i)^[a-z0-9]+(-[a-z0-9]+)*$')
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    COMMENT='Local food specialties, each from one town.';

CREATE TABLE festivals (
    festival_id          SMALLINT UNSIGNED AUTO_INCREMENT PRIMARY KEY COMMENT 'Surrogate key.',
    municipality_id      SMALLINT UNSIGNED NOT NULL COMMENT 'Host town. FK to municipalities, RESTRICT.',
    featured_delicacy_id SMALLINT UNSIGNED NULL COMMENT 'Delicacy the festival celebrates, if any. FK to delicacies, SET NULL.',
    slug                 VARCHAR(80) NOT NULL COMMENT 'URL key; unique.',
    name                 VARCHAR(150) NOT NULL COMMENT 'Display name.',
    short_desc           VARCHAR(300) NOT NULL COMMENT 'One-paragraph summary.',
    description          TEXT NOT NULL COMMENT 'Full description.',
    image                VARCHAR(255) NOT NULL COMMENT 'Path of the photo.',
    month_start          TINYINT UNSIGNED NULL COMMENT 'Month the festival starts (1-12); NULL when the date varies.',
    month_end            TINYINT UNSIGNED NULL COMMENT 'Last month when it spans months; requires month_start.',
    fixed_day            TINYINT UNSIGNED NULL COMMENT 'Day of the month (1-31) when the date is fixed.',
    schedule_note        VARCHAR(150) NULL COMMENT 'Free-text schedule detail.',
    CONSTRAINT uq_festivals_slug UNIQUE (slug),
    CONSTRAINT chk_festivals_month_start CHECK (month_start IS NULL OR month_start BETWEEN 1 AND 12),
    CONSTRAINT chk_festivals_month_end CHECK (month_end IS NULL OR month_end BETWEEN 1 AND 12),
    CONSTRAINT chk_festivals_fixed_day CHECK (fixed_day IS NULL OR fixed_day BETWEEN 1 AND 31),
    CONSTRAINT chk_festivals_month_order CHECK (month_end IS NULL OR month_start IS NOT NULL),
    CONSTRAINT fk_festivals_municipality FOREIGN KEY (municipality_id)
        REFERENCES municipalities (municipality_id) ON DELETE RESTRICT,
    CONSTRAINT fk_festivals_delicacy FOREIGN KEY (featured_delicacy_id)
        REFERENCES delicacies (delicacy_id) ON DELETE SET NULL,
    INDEX idx_festivals_municipality (municipality_id),
    INDEX idx_festivals_month (month_start),
    -- Data domain: formats and allowed values the column type alone does not enforce.
    CONSTRAINT chk_festivals_slug CHECK (slug REGEXP '(?-i)^[a-z0-9]+(-[a-z0-9]+)*$')
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    COMMENT='Town festivals with their usual month(s).';

CREATE TABLE festival_activities (
    festival_id SMALLINT UNSIGNED NOT NULL COMMENT 'Festival. FK to festivals, CASCADE. Part of the primary key.',
    activity_id SMALLINT UNSIGNED NOT NULL COMMENT 'Activity. FK to activities, RESTRICT. Part of the primary key.',
    PRIMARY KEY (festival_id, activity_id),
    CONSTRAINT fk_festival_activities_festival FOREIGN KEY (festival_id)
        REFERENCES festivals (festival_id) ON DELETE CASCADE,
    CONSTRAINT fk_festival_activities_activity FOREIGN KEY (activity_id)
        REFERENCES activities (activity_id) ON DELETE RESTRICT,
    INDEX idx_festival_activities_activity (activity_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    COMMENT='Which activities each festival offers (many-to-many junction).';

-- ═══════════════════════════════════════════════════════════════════════════
-- USERS & ENGAGEMENT
-- ═══════════════════════════════════════════════════════════════════════════

CREATE TABLE users (
    user_id       INT UNSIGNED AUTO_INCREMENT PRIMARY KEY COMMENT 'Surrogate key.',
    email         VARCHAR(255) NOT NULL COMMENT 'Login e-mail; unique.',
    password_hash VARCHAR(255) NOT NULL COMMENT 'password_hash() bcrypt hash; never logged or shown.',
    first_name    VARCHAR(100) NOT NULL COMMENT 'First name.',
    last_name     VARCHAR(100) NOT NULL COMMENT 'Last name.',
    phone         VARCHAR(30) NULL COMMENT 'Phone number, optional.',
    city          VARCHAR(150) NULL COMMENT 'Home city, optional.',
    bio           TEXT NULL COMMENT 'Short profile text, optional.',
    avatar_url    VARCHAR(255) NULL COMMENT 'Path of the profile picture, optional.',
    is_active     BOOLEAN NOT NULL DEFAULT 1 COMMENT '0 disables the account without deleting it.',
    last_login_at DATETIME NULL COMMENT 'Time of the last successful login.',
    created_at    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT 'When the account was created.',
    updated_at    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT 'When the row was last changed (set automatically).',
    -- UNIQUE already creates an index; no separate idx_email (v1 finding #15).
    CONSTRAINT uq_users_email UNIQUE (email),
    -- Data domain: formats and allowed values the column type alone does not enforce.
    CONSTRAINT chk_users_email CHECK (email REGEXP '^[^@[:space:]]+@[^@[:space:]]+\\.[^@[:space:]]+$'),
    CONSTRAINT chk_users_first_name CHECK (CHAR_LENGTH(TRIM(first_name)) > 0),
    CONSTRAINT chk_users_last_name CHECK (CHAR_LENGTH(TRIM(last_name)) > 0),
    CONSTRAINT chk_users_active_flag CHECK (is_active IN (0, 1))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    COMMENT='Registered app users. Passwords are stored only as bcrypt hashes.';

CREATE TABLE reviews (
    review_id  INT UNSIGNED AUTO_INCREMENT PRIMARY KEY COMMENT 'Surrogate key.',
    user_id    INT UNSIGNED NOT NULL COMMENT 'Author. FK to users, CASCADE (deleting a user deletes their reviews).',
    spot_id    SMALLINT UNSIGNED NOT NULL COMMENT 'Reviewed spot. FK to tourist_spots, CASCADE.',
    rating     TINYINT UNSIGNED NOT NULL COMMENT 'Stars, 1-5.',
    body       TEXT NOT NULL COMMENT 'Review text, 10-1000 characters.',
    photo_url  VARCHAR(255) NULL COMMENT 'Path of an uploaded photo, optional.',
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT 'When the review was written.',
    updated_at DATETIME NULL COMMENT 'When it was last edited; NULL if never.',
    CONSTRAINT uq_reviews_user_spot UNIQUE (user_id, spot_id),
    CONSTRAINT chk_reviews_rating CHECK (rating BETWEEN 1 AND 5),
    CONSTRAINT chk_reviews_body_length CHECK (CHAR_LENGTH(body) BETWEEN 10 AND 1000),
    CONSTRAINT fk_reviews_user FOREIGN KEY (user_id)
        REFERENCES users (user_id) ON DELETE CASCADE,
    CONSTRAINT fk_reviews_spot FOREIGN KEY (spot_id)
        REFERENCES tourist_spots (spot_id) ON DELETE CASCADE,
    INDEX idx_reviews_spot_created (spot_id, created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    COMMENT='A user''s rating and review of a spot; at most one per user per spot.';

CREATE TABLE saved_spots (
    user_id  INT UNSIGNED NOT NULL COMMENT 'User. FK to users, CASCADE. Part of the primary key.',
    spot_id  SMALLINT UNSIGNED NOT NULL COMMENT 'Saved spot. FK to tourist_spots, CASCADE. Part of the primary key.',
    saved_at DATETIME NOT NULL COMMENT 'When it was saved.',
    PRIMARY KEY (user_id, spot_id),
    CONSTRAINT fk_saved_spots_user FOREIGN KEY (user_id)
        REFERENCES users (user_id) ON DELETE CASCADE,
    CONSTRAINT fk_saved_spots_spot FOREIGN KEY (spot_id)
        REFERENCES tourist_spots (spot_id) ON DELETE CASCADE,
    -- Serves "most saved spots" queries without a full scan.
    INDEX idx_saved_spots_spot (spot_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    COMMENT='Spots a user saved to their list (many-to-many junction).';

-- ═══════════════════════════════════════════════════════════════════════════
-- TOURS & BOOKINGS
-- ═══════════════════════════════════════════════════════════════════════════

CREATE TABLE tour_badges (
    badge_id  TINYINT UNSIGNED AUTO_INCREMENT PRIMARY KEY COMMENT 'Surrogate key.',
    label     VARCHAR(40) NOT NULL COMMENT 'Badge text, e.g. Most Popular; unique.',
    color_hex CHAR(7) NOT NULL COMMENT 'Badge colour as #RRGGBB.',
    CONSTRAINT uq_tour_badges_label UNIQUE (label),
    CONSTRAINT chk_tour_badges_color CHECK (color_hex REGEXP '^#[0-9A-Fa-f]{6}$')
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    COMMENT='Badge labels with their colour (badge_color depended on badge in v1: 3NF).';

CREATE TABLE tours (
    tour_id             SMALLINT UNSIGNED AUTO_INCREMENT PRIMARY KEY COMMENT 'Surrogate key.',
    municipality_id     SMALLINT UNSIGNED NOT NULL COMMENT 'Town the tour starts in. FK to municipalities, RESTRICT.',
    badge_id            TINYINT UNSIGNED NULL COMMENT 'Optional badge. FK to tour_badges, SET NULL.',
    slug                VARCHAR(80) NOT NULL COMMENT 'URL key used by the API; unique.',
    name                VARCHAR(200) NOT NULL COMMENT 'Display name.',
    duration_hours_min  DECIMAL(3,1) NOT NULL COMMENT 'Shortest duration in hours; must be positive.',
    duration_hours_max  DECIMAL(3,1) NULL COMMENT 'Longest duration in hours when it is a range.',
    price_per_guest     DECIMAL(10,2) NOT NULL COMMENT 'Current price in pesos per paying guest (adults and children).',
    max_guests_per_slot SMALLINT UNSIGNED NOT NULL DEFAULT 30 COMMENT 'Capacity per date and time slot; checked under a row lock when booking.',
    image               VARCHAR(255) NOT NULL COMMENT 'Path of the photo.',
    meeting_point       VARCHAR(200) NOT NULL COMMENT 'Where guests meet.',
    is_active           BOOLEAN NOT NULL DEFAULT 1 COMMENT '0 stops new bookings without deleting the tour.',
    created_at          DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT 'When the row was created.',
    CONSTRAINT uq_tours_slug UNIQUE (slug),
    CONSTRAINT chk_tours_duration_min CHECK (duration_hours_min > 0),
    CONSTRAINT chk_tours_duration_max CHECK (duration_hours_max IS NULL OR duration_hours_max >= duration_hours_min),
    CONSTRAINT chk_tours_price CHECK (price_per_guest >= 0),
    CONSTRAINT chk_tours_max_guests CHECK (max_guests_per_slot > 0),
    CONSTRAINT fk_tours_municipality FOREIGN KEY (municipality_id)
        REFERENCES municipalities (municipality_id) ON DELETE RESTRICT,
    CONSTRAINT fk_tours_badge FOREIGN KEY (badge_id)
        REFERENCES tour_badges (badge_id) ON DELETE SET NULL,
    -- Data domain: formats and allowed values the column type alone does not enforce.
    CONSTRAINT chk_tours_slug CHECK (slug REGEXP '(?-i)^[a-z0-9]+(-[a-z0-9]+)*$'),
    CONSTRAINT chk_tours_active_flag CHECK (is_active IN (0, 1))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    COMMENT='Bookable guided tours, priced per guest.';

CREATE TABLE tour_spots (
    tour_id    SMALLINT UNSIGNED NOT NULL COMMENT 'Tour. FK to tours, CASCADE. Part of the primary key.',
    spot_id    SMALLINT UNSIGNED NOT NULL COMMENT 'Visited spot. FK to tourist_spots, RESTRICT. Part of the primary key.',
    stop_order TINYINT UNSIGNED NOT NULL COMMENT 'Position of the stop in the tour; unique per tour.',
    PRIMARY KEY (tour_id, spot_id),
    CONSTRAINT uq_tour_spots_order UNIQUE (tour_id, stop_order),
    CONSTRAINT fk_tour_spots_tour FOREIGN KEY (tour_id)
        REFERENCES tours (tour_id) ON DELETE CASCADE,
    CONSTRAINT fk_tour_spots_spot FOREIGN KEY (spot_id)
        REFERENCES tourist_spots (spot_id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    COMMENT='The spots a tour visits, in order (many-to-many junction).';

CREATE TABLE tour_inclusions (
    inclusion_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY COMMENT 'Surrogate key.',
    tour_id      SMALLINT UNSIGNED NOT NULL COMMENT 'Tour. FK to tours, CASCADE.',
    item         VARCHAR(150) NOT NULL COMMENT 'Included item, e.g. Life vest; unique per tour.',
    sort_order   TINYINT UNSIGNED NOT NULL DEFAULT 0 COMMENT 'Display order.',
    CONSTRAINT uq_tour_inclusions_tour_item UNIQUE (tour_id, item),
    CONSTRAINT fk_tour_inclusions_tour FOREIGN KEY (tour_id)
        REFERENCES tours (tour_id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    COMMENT='What a tour includes, one item per row (a JSON list in a text column in v1: 1NF).';

CREATE TABLE time_slots (
    slot_id    TINYINT UNSIGNED AUTO_INCREMENT PRIMARY KEY COMMENT 'Surrogate key.',
    start_time TIME NOT NULL COMMENT 'Departure time; unique.',
    label      VARCHAR(40) NOT NULL COMMENT 'Display name, e.g. Sunrise Tour.',
    icon       VARCHAR(8) NULL COMMENT 'Emoji shown next to the label (needs utf8mb4).',
    CONSTRAINT uq_time_slots_start UNIQUE (start_time)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    COMMENT='Departure times a tour can be booked for (was a hard-coded PHP list in v1).';

CREATE TABLE addons (
    addon_id    TINYINT UNSIGNED AUTO_INCREMENT PRIMARY KEY COMMENT 'Surrogate key.',
    code        VARCHAR(40) NOT NULL COMMENT 'Code the API uses, e.g. snorkel; unique.',
    name        VARCHAR(150) NOT NULL COMMENT 'Display name.',
    description VARCHAR(500) NOT NULL COMMENT 'What the extra includes.',
    price       DECIMAL(10,2) NOT NULL COMMENT 'Current price in pesos per paying guest.',
    is_active   BOOLEAN NOT NULL DEFAULT 1 COMMENT '0 hides the extra from new bookings.',
    CONSTRAINT uq_addons_code UNIQUE (code),
    CONSTRAINT chk_addons_price CHECK (price >= 0),
    -- Data domain: formats and allowed values the column type alone does not enforce.
    CONSTRAINT chk_addons_active_flag CHECK (is_active IN (0, 1))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    COMMENT='Optional extras a booking can add, priced per guest.';

-- Natural primary key on purpose: immutable and user-typed, unlike every other
-- entity here (handoff §4.2).
CREATE TABLE promos (
    code          VARCHAR(40) PRIMARY KEY COMMENT 'Promo code (natural primary key), e.g. TARA10.',
    discount_type ENUM('percent', 'fixed') NOT NULL COMMENT 'percent or fixed.',
    value         DECIMAL(10,2) NOT NULL COMMENT 'Percent (at most 100) or peso amount; must be positive.',
    label         VARCHAR(120) NOT NULL COMMENT 'Display text, e.g. 10% off.',
    is_active     BOOLEAN NOT NULL DEFAULT 1 COMMENT '0 disables the code.',
    starts_at     DATETIME NULL COMMENT 'Start of the validity window, optional.',
    expires_at    DATETIME NULL COMMENT 'End of the validity window, optional; after starts_at.',
    CONSTRAINT chk_promos_value CHECK (value > 0),
    CONSTRAINT chk_promos_percent_bound CHECK (discount_type = 'fixed' OR value <= 100),
    CONSTRAINT chk_promos_dates CHECK (starts_at IS NULL OR expires_at IS NULL OR expires_at > starts_at),
    -- Data domain: formats and allowed values the column type alone does not enforce.
    CONSTRAINT chk_promos_active_flag CHECK (is_active IN (0, 1))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    COMMENT='Discount codes. Natural primary key: the code is typed by users and never changes.';

-- unit_price/discount/total/contact_* are deliberate snapshots of facts at
-- booking time, not a 3NF violation — see docs/DBA/01-NORMALIZATION.md §2.
-- "tour_date must be in the future" is enforced by a trigger, not a CHECK,
-- because CURDATE() is non-deterministic (handoff §4.8, §11).
CREATE TABLE bookings (
    booking_id       INT UNSIGNED AUTO_INCREMENT PRIMARY KEY COMMENT 'Surrogate key.',
    reference        CHAR(10) NOT NULL COMMENT 'Booking reference shown to the customer (e.g. TPG-3F9A1C); unique.',
    user_id          INT UNSIGNED NULL COMMENT 'Account that booked; NULL for guest bookings or deleted users. FK to users, SET NULL.',
    tour_id          SMALLINT UNSIGNED NOT NULL COMMENT 'Booked tour. FK to tours, RESTRICT.',
    slot_id          TINYINT UNSIGNED NOT NULL COMMENT 'Departure time. FK to time_slots, RESTRICT.',
    tour_date        DATE NOT NULL COMMENT 'Date of the tour; must be at least one day ahead (trigger).',
    adults           TINYINT UNSIGNED NOT NULL COMMENT 'Number of adults, 1-20.',
    children         TINYINT UNSIGNED NOT NULL DEFAULT 0 COMMENT 'Number of children, 0-20; they pay the guest price.',
    infants          TINYINT UNSIGNED NOT NULL DEFAULT 0 COMMENT 'Number of infants, 0-20; free.',
    unit_price       DECIMAL(10,2) NOT NULL COMMENT 'Snapshot of tours.price_per_guest at booking time.',
    promo_code       VARCHAR(40) NULL COMMENT 'Promo used, if any. FK to promos, SET NULL.',
    discount         DECIMAL(10,2) NOT NULL DEFAULT 0 COMMENT 'Discount in pesos taken off the subtotal.',
    total            DECIMAL(10,2) NOT NULL COMMENT 'Amount charged: (unit_price + add-ons) x (adults + children) - discount.',
    status           ENUM('upcoming', 'completed', 'cancelled') NOT NULL DEFAULT 'upcoming' COMMENT 'upcoming, completed or cancelled; completed and cancelled are final (trigger).',
    contact_name     VARCHAR(150) NOT NULL COMMENT 'Contact name for this booking (snapshot).',
    contact_email    VARCHAR(255) NOT NULL COMMENT 'Contact e-mail for this booking (snapshot).',
    contact_phone    VARCHAR(30) NOT NULL COMMENT 'Contact phone for this booking (snapshot).',
    special_requests TEXT NULL COMMENT 'Free-text requests, optional.',
    booked_at        DATETIME NOT NULL COMMENT 'When the booking was made.',
    cancelled_at     DATETIME NULL COMMENT 'When it was cancelled; set exactly when status is cancelled.',
    CONSTRAINT uq_bookings_reference UNIQUE (reference),
    CONSTRAINT chk_bookings_adults CHECK (adults BETWEEN 1 AND 20),
    CONSTRAINT chk_bookings_children CHECK (children <= 20),
    CONSTRAINT chk_bookings_infants CHECK (infants <= 20),
    CONSTRAINT chk_bookings_unit_price CHECK (unit_price >= 0),
    CONSTRAINT chk_bookings_discount CHECK (discount >= 0),
    CONSTRAINT chk_bookings_total CHECK (total >= 0),
    CONSTRAINT chk_bookings_cancelled_at CHECK ((status = 'cancelled') = (cancelled_at IS NOT NULL)),
    CONSTRAINT fk_bookings_user FOREIGN KEY (user_id)
        REFERENCES users (user_id) ON DELETE SET NULL,
    CONSTRAINT fk_bookings_tour FOREIGN KEY (tour_id)
        REFERENCES tours (tour_id) ON DELETE RESTRICT,
    CONSTRAINT fk_bookings_slot FOREIGN KEY (slot_id)
        REFERENCES time_slots (slot_id) ON DELETE RESTRICT,
    CONSTRAINT fk_bookings_promo FOREIGN KEY (promo_code)
        REFERENCES promos (code) ON DELETE SET NULL,
    INDEX idx_bookings_user_status (user_id, status),
    INDEX idx_bookings_tour_date_slot (tour_id, tour_date, slot_id),
    -- Data domain: formats and allowed values the column type alone does not enforce.
    CONSTRAINT chk_bookings_contact_email CHECK (contact_email REGEXP '^[^@[:space:]]+@[^@[:space:]]+\\.[^@[:space:]]+$')
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    COMMENT='Tour bookings. Prices and contact details are snapshots taken at booking time, so later changes do not rewrite history.';

CREATE TABLE booking_addons (
    booking_id    INT UNSIGNED NOT NULL COMMENT 'Booking. FK to bookings, CASCADE. Part of the primary key.',
    addon_id      TINYINT UNSIGNED NOT NULL COMMENT 'Extra. FK to addons, RESTRICT. Part of the primary key.',
    price_charged DECIMAL(10,2) NOT NULL COMMENT 'Snapshot of addons.price per guest at booking time.',
    PRIMARY KEY (booking_id, addon_id),
    CONSTRAINT chk_booking_addons_price CHECK (price_charged >= 0),
    CONSTRAINT fk_booking_addons_booking FOREIGN KEY (booking_id)
        REFERENCES bookings (booking_id) ON DELETE CASCADE,
    CONSTRAINT fk_booking_addons_addon FOREIGN KEY (addon_id)
        REFERENCES addons (addon_id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    COMMENT='Extras added to a booking, with the price charged at the time.';

-- ═══════════════════════════════════════════════════════════════════════════
-- OTHER: contact, audit, (optional) login throttling
-- ═══════════════════════════════════════════════════════════════════════════

CREATE TABLE contact_messages (
    message_id   INT UNSIGNED AUTO_INCREMENT PRIMARY KEY COMMENT 'Surrogate key.',
    user_id      INT UNSIGNED NULL COMMENT 'Sender account, if logged in. FK to users, SET NULL.',
    first_name   VARCHAR(100) NOT NULL COMMENT 'Sender first name.',
    last_name    VARCHAR(100) NOT NULL COMMENT 'Sender last name.',
    email        VARCHAR(255) NOT NULL COMMENT 'Reply e-mail.',
    subject      VARCHAR(80) NOT NULL COMMENT 'Topic chosen on the form.',
    message      TEXT NOT NULL COMMENT 'Message text.',
    ip_address   VARCHAR(45) NULL COMMENT 'Sender IP, used for the rate limit.',
    is_read      BOOLEAN NOT NULL DEFAULT 0 COMMENT '1 once staff have read it.',
    submitted_at DATETIME NOT NULL COMMENT 'When it was sent.',
    CONSTRAINT fk_contact_messages_user FOREIGN KEY (user_id)
        REFERENCES users (user_id) ON DELETE SET NULL,
    INDEX idx_contact_messages_submitted (submitted_at),
    INDEX idx_contact_messages_ip_submitted (ip_address, submitted_at),
    -- Data domain: formats and allowed values the column type alone does not enforce.
    CONSTRAINT chk_contact_messages_email CHECK (email REGEXP '^[^@[:space:]]+@[^@[:space:]]+\\.[^@[:space:]]+$'),
    CONSTRAINT chk_contact_messages_first_name CHECK (CHAR_LENGTH(TRIM(first_name)) > 0),
    CONSTRAINT chk_contact_messages_last_name CHECK (CHAR_LENGTH(TRIM(last_name)) > 0),
    CONSTRAINT chk_contact_messages_length CHECK (CHAR_LENGTH(message) BETWEEN 10 AND 2000),
    CONSTRAINT chk_contact_messages_read_flag CHECK (is_read IN (0, 1))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    COMMENT='Messages sent through the contact form.';

-- app_user_id has NO FK on purpose: the audit trail must survive the deletion
-- of the user it names (handoff §4.3). db_user is set by the audit triggers
-- (08_triggers.sql) from USER(), the connected DB account (CURRENT_USER()
-- would return the trigger's DEFINER), independent of the app-level app_user_id.
CREATE TABLE audit_log (
    audit_id    BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY COMMENT 'Surrogate key.',
    table_name  VARCHAR(64) NOT NULL COMMENT 'Table that changed.',
    record_id   VARCHAR(64) NOT NULL COMMENT 'Primary key of the changed row.',
    action      ENUM('INSERT', 'UPDATE', 'DELETE') NOT NULL COMMENT 'INSERT, UPDATE or DELETE.',
    app_user_id INT UNSIGNED NULL COMMENT 'App user who made the change (@app_user_id set by the API); no FK on purpose.',
    db_user     VARCHAR(100) NOT NULL COMMENT 'Database account that ran the statement (USER()).',
    old_values  LONGTEXT NULL COMMENT 'Row before the change, as JSON (never the password hash).',
    new_values  LONGTEXT NULL COMMENT 'Row after the change, as JSON (never the password hash).',
    changed_at  DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT 'When the change happened (millisecond precision).',
    CONSTRAINT chk_audit_log_old_json CHECK (old_values IS NULL OR JSON_VALID(old_values)),
    CONSTRAINT chk_audit_log_new_json CHECK (new_values IS NULL OR JSON_VALID(new_values)),
    INDEX idx_audit_log_table_record (table_name, record_id),
    INDEX idx_audit_log_changed_at (changed_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    COMMENT='Change history written by the triggers on bookings, reviews and users. No FK to users, so the trail survives deleted accounts.';

-- Should-level (handoff §4.3): supports login throttling (max N failed
-- attempts per email per window), the same pattern as the contact-form
-- rate limit that already exists in the app.
CREATE TABLE login_attempts (
    attempt_id   BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY COMMENT 'Surrogate key.',
    email        VARCHAR(255) NOT NULL COMMENT 'E-mail that was tried.',
    ip_address   VARCHAR(45) NOT NULL COMMENT 'Client IP.',
    succeeded    BOOLEAN NOT NULL COMMENT '1 if the password was right.',
    attempted_at DATETIME NOT NULL COMMENT 'When the attempt happened.',
    INDEX idx_login_attempts_email (email, attempted_at),
    INDEX idx_login_attempts_ip (ip_address, attempted_at),
    -- Data domain: formats and allowed values the column type alone does not enforce.
    CONSTRAINT chk_login_attempts_succeeded_flag CHECK (succeeded IN (0, 1))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    COMMENT='Every login attempt, for throttling (5 failures per e-mail in 15 minutes = blocked).';
