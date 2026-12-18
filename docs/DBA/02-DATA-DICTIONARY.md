# 02 — Data Dictionary

> **Generated** by `scripts/gen-data-dictionary.php` from the live database's `information_schema`
> (do not edit by hand). Meanings are the `COMMENT`s in `sql/01_schema.sql`; row counts are the
> seeded database right after `scripts/build-db.ps1`. Diagram: [ERD.md](ERD.md).

Database `tara_pangasinan`: **29 tables, 215 columns, 32 foreign keys, 62 CHECK constraints, 8 views, 4 routines, 12 triggers.** Engine InnoDB, character set `utf8mb4`, collation `utf8mb4_unicode_ci` on every table.

**Conventions.** Plural snake_case table names; `<entity>_id` integer surrogate keys (`AUTO_INCREMENT`) plus a unique `slug` where the API needs a stable public key; one natural key on purpose (`promos.code`). Constraints are named `fk_<table>_<target>`, `uq_…`, `chk_…`, `idx_…`. Key column: **PK** primary key, **FK** foreign key (target and ON DELETE rule in the meaning), **UQ** member of a unique constraint, **IX** first column of a plain index.

**Data sources.** Districts, the 48 municipalities and the 144 census rows come from the sourced CSVs in [data/](data/README.md) (PSA census figures via PhilAtlas/Wikipedia; area, barangays, income class, ZIP codes). Catalog text (spots, delicacies, festivals, tours) comes from `data/spots.json` and the v1 lookup seeds; users, reviews and bookings are fixed demo data (`sql/05_seed_demo.sql`). Nothing is invented: a figure with no source stays `NULL`.

## Tables

| Group | Table | Rows (seeded) | Purpose |
|---|---|---:|---|
| Geography | [`provinces`](#provinces) | 1 | The province at the top of the location hierarchy (Pangasinan). |
| Geography | [`districts`](#districts) | 6 | Congressional districts of a province (Pangasinan has 6). |
| Geography | [`municipalities`](#municipalities) | 48 | Towns and cities (48 LGUs). Each belongs to one district; the province is reached through the district (3NF). |
| Geography | [`municipality_populations`](#municipality_populations) | 144 | Census population per town and census year (2015, 2020, 2024). A table instead of population_YYYY columns (1NF); province totals are summed, never stored. |
| Catalog | [`categories`](#categories) | 4 | Kinds of tourist spot (Nature, Beach, Historical, Religious). |
| Catalog | [`tourist_spots`](#tourist_spots) | 25 | Places to visit. Ratings are not stored here: v_spot_cards derives them from reviews. |
| Catalog | [`spot_fees`](#spot_fees) | 16 | Entrance and other fees of a spot, one row per fee (was one text column in v1: 1NF). |
| Catalog | [`spot_images`](#spot_images) | 51 | Gallery photos of a spot. |
| Catalog | [`spot_tips`](#spot_tips) | 32 | Visitor tips for a spot. |
| Catalog | [`activities`](#activities) | 42 | Things to do (Swimming, Photography...), shared by spots and festivals. |
| Catalog | [`spot_activities`](#spot_activities) | 65 | Which activities each spot offers (many-to-many junction). |
| Catalog | [`delicacies`](#delicacies) | 8 | Local food specialties, each from one town. |
| Catalog | [`festivals`](#festivals) | 10 | Town festivals with their usual month(s). |
| Catalog | [`festival_activities`](#festival_activities) | 15 | Which activities each festival offers (many-to-many junction). |
| Users & engagement | [`users`](#users) | 10 | Registered app users. Passwords are stored only as bcrypt hashes. |
| Users & engagement | [`reviews`](#reviews) | 40 | A user's rating and review of a spot; at most one per user per spot. |
| Users & engagement | [`saved_spots`](#saved_spots) | 16 | Spots a user saved to their list (many-to-many junction). |
| Tours & bookings | [`tour_badges`](#tour_badges) | 9 | Badge labels with their colour (badge_color depended on badge in v1: 3NF). |
| Tours & bookings | [`tours`](#tours) | 24 | Bookable guided tours, priced per guest. |
| Tours & bookings | [`tour_spots`](#tour_spots) | 16 | The spots a tour visits, in order (many-to-many junction). |
| Tours & bookings | [`tour_inclusions`](#tour_inclusions) | 96 | What a tour includes, one item per row (a JSON list in a text column in v1: 1NF). |
| Tours & bookings | [`time_slots`](#time_slots) | 3 | Departure times a tour can be booked for (was a hard-coded PHP list in v1). |
| Tours & bookings | [`addons`](#addons) | 5 | Optional extras a booking can add, priced per guest. |
| Tours & bookings | [`promos`](#promos) | 4 | Discount codes. Natural primary key: the code is typed by users and never changes. |
| Tours & bookings | [`bookings`](#bookings) | 15 | Tour bookings. Prices and contact details are snapshots taken at booking time, so later changes do not rewrite history. |
| Tours & bookings | [`booking_addons`](#booking_addons) | 4 | Extras added to a booking, with the price charged at the time. |
| Other | [`contact_messages`](#contact_messages) | 4 | Messages sent through the contact form. |
| Other | [`audit_log`](#audit_log) | 0 | Change history written by the triggers on bookings, reviews and users. No FK to users, so the trail survives deleted accounts. |
| Other | [`login_attempts`](#login_attempts) | 0 | Every login attempt, for throttling (5 failures per e-mail in 15 minutes = blocked). |

## Geography

### provinces

The province at the top of the location hierarchy (Pangasinan). *(1 row)*

| Column | Type | Null | Key | Default | Meaning |
|---|---|---|---|---|---|
| `province_id` | tinyint(3) unsigned | no | PK | auto_increment | Surrogate key. |
| `name` | varchar(100) | no | UQ |  | Province name; unique. |
| `region` | varchar(100) | no |  |  | Administrative region, e.g. Region I (Ilocos Region). |
| `capital_municipality_id` | smallint(5) unsigned | yes | FK |  | Capital town. FK to municipalities, SET NULL. Filled after the towns exist (circular reference). → `municipalities.municipality_id` |
| `description` | text | yes |  |  | Short introduction shown on the Towns page. |

**Constraints and indexes**

- `fk_provinces_capital`: FOREIGN KEY (`capital_municipality_id`) → `municipalities` (`municipality_id`) ON DELETE SET NULL ON UPDATE RESTRICT
- `PRIMARY`: PRIMARY KEY (province_id)
- `fk_provinces_capital`: index (capital_municipality_id)
- `uq_provinces_name`: UNIQUE (name)

### districts

Congressional districts of a province (Pangasinan has 6). *(6 rows)*

| Column | Type | Null | Key | Default | Meaning |
|---|---|---|---|---|---|
| `district_id` | tinyint(3) unsigned | no | PK | auto_increment | Surrogate key. |
| `province_id` | tinyint(3) unsigned | no | FK, UQ |  | Province the district belongs to. FK to provinces, RESTRICT. → `provinces.province_id` |
| `district_no` | tinyint(3) unsigned | no | UQ |  | District number (1-20), unique within the province. |
| `name` | varchar(50) | no |  |  | Display name, e.g. 1st District. |
| `description` | varchar(500) | yes |  |  | One-line description of the district. |

**Constraints and indexes**

- `fk_districts_province`: FOREIGN KEY (`province_id`) → `provinces` (`province_id`) ON DELETE RESTRICT ON UPDATE RESTRICT
- `chk_districts_no`: CHECK (`district_no` between 1 and 20)
- `PRIMARY`: PRIMARY KEY (district_id)
- `uq_districts_province_no`: UNIQUE (province_id, district_no)

### municipalities

Towns and cities (48 LGUs). Each belongs to one district; the province is reached through the district (3NF). *(48 rows)*

| Column | Type | Null | Key | Default | Meaning |
|---|---|---|---|---|---|
| `municipality_id` | smallint(5) unsigned | no | PK | auto_increment | Surrogate key. |
| `district_id` | tinyint(3) unsigned | no | FK |  | District the town belongs to. FK to districts, RESTRICT. → `districts.district_id` |
| `name` | varchar(100) | no | UQ |  | Official name; unique. |
| `slug` | varchar(80) | no | UQ |  | URL key used by the API (e.g. bolinao); unique. |
| `lgu_type` | enum('Municipality','Component City','Independent Component City') | no |  | 'Municipality' | Local government unit type: Municipality, Component City or Independent Component City. |
| `tagline` | varchar(150) | yes |  |  | One-line summary shown on town cards. |
| `description` | text | yes |  |  | Longer description for the town page. |
| `land_area_km2` | decimal(8,2) | yes |  |  | Land area in square kilometres; must be positive. |
| `income_class` | tinyint(3) unsigned | yes |  |  | LGU income class 1-6 (1 = highest income), from each town's Wikipedia infobox; the year is not stated, so check DOF-BLGF before citing it as current. |
| `barangay_count` | smallint(5) unsigned | yes |  |  | Number of barangays in the town. |
| `zip_code` | char(4) | yes | UQ |  | Four-digit postal code; unique. |
| `lat` | decimal(9,6) | yes |  |  | Latitude of the town centre (15.0-17.0). |
| `lng` | decimal(9,6) | yes |  |  | Longitude of the town centre (119.5-121.0). |
| `image` | varchar(255) | yes |  |  | Path of the town photo, if any. |
| `created_at` | datetime | no |  | current_timestamp() | When the row was created. |
| `updated_at` | datetime | no |  | current_timestamp() on update current_timestamp() | When the row was last changed (set automatically). |

**Constraints and indexes**

- `fk_municipalities_district`: FOREIGN KEY (`district_id`) → `districts` (`district_id`) ON DELETE RESTRICT ON UPDATE RESTRICT
- `chk_municipalities_area`: CHECK (`land_area_km2` is null or `land_area_km2` > 0)
- `chk_municipalities_income`: CHECK (`income_class` is null or `income_class` between 1 and 6)
- `chk_municipalities_lat`: CHECK (`lat` is null or `lat` between 15.0 and 17.0)
- `chk_municipalities_lng`: CHECK (`lng` is null or `lng` between 119.5 and 121.0)
- `chk_municipalities_slug`: CHECK (`slug` regexp '(?-i)^[a-z0-9]+(-[a-z0-9]+)*$')
- `PRIMARY`: PRIMARY KEY (municipality_id)
- `fk_municipalities_district`: index (district_id)
- `uq_municipalities_name`: UNIQUE (name)
- `uq_municipalities_slug`: UNIQUE (slug)
- `uq_municipalities_zip`: UNIQUE (zip_code)

### municipality_populations

Census population per town and census year (2015, 2020, 2024). A table instead of population_YYYY columns (1NF); province totals are summed, never stored. *(144 rows)*

| Column | Type | Null | Key | Default | Meaning |
|---|---|---|---|---|---|
| `municipality_id` | smallint(5) unsigned | no | PK, FK |  | Town. FK to municipalities, CASCADE. Part of the primary key. → `municipalities.municipality_id` |
| `census_year` | smallint(5) unsigned | no | PK |  | Census year (1900-2100). Part of the primary key. |
| `population` | int(10) unsigned | no |  |  | Population counted in that census; must be positive. |
| `source` | varchar(100) | no |  |  | Citation for the figure (PSA census, via PhilAtlas or Wikipedia). |

**Constraints and indexes**

- `fk_municipality_populations_municipality`: FOREIGN KEY (`municipality_id`) → `municipalities` (`municipality_id`) ON DELETE CASCADE ON UPDATE RESTRICT
- `chk_municipality_populations_value`: CHECK (`population` > 0)
- `chk_municipality_populations_year`: CHECK (`census_year` between 1900 and 2100)
- `PRIMARY`: PRIMARY KEY (municipality_id, census_year)

## Catalog

### categories

Kinds of tourist spot (Nature, Beach, Historical, Religious). *(4 rows)*

| Column | Type | Null | Key | Default | Meaning |
|---|---|---|---|---|---|
| `category_id` | tinyint(3) unsigned | no | PK | auto_increment | Surrogate key. |
| `name` | varchar(50) | no | UQ |  | Category name; unique. |
| `slug` | varchar(50) | no | UQ |  | URL key; unique. |
| `icon` | varchar(255) | yes |  |  | Path of the category icon. |
| `description` | varchar(300) | yes |  |  | Short description of the category. |

**Constraints and indexes**

- `chk_categories_slug`: CHECK (`slug` regexp '(?-i)^[a-z0-9]+(-[a-z0-9]+)*$')
- `PRIMARY`: PRIMARY KEY (category_id)
- `uq_categories_name`: UNIQUE (name)
- `uq_categories_slug`: UNIQUE (slug)

### tourist_spots

Places to visit. Ratings are not stored here: v_spot_cards derives them from reviews. *(25 rows)*

| Column | Type | Null | Key | Default | Meaning |
|---|---|---|---|---|---|
| `spot_id` | smallint(5) unsigned | no | PK | auto_increment | Surrogate key. |
| `municipality_id` | smallint(5) unsigned | no | FK |  | Town the spot is in. FK to municipalities, RESTRICT. → `municipalities.municipality_id` |
| `category_id` | tinyint(3) unsigned | no | FK |  | Kind of spot. FK to categories, RESTRICT. → `categories.category_id` |
| `slug` | varchar(80) | no | UQ |  | URL key used by the API (e.g. hundred-islands); unique. |
| `name` | varchar(150) | no |  |  | Display name. |
| `spot_type` | varchar(80) | yes |  |  | Finer description of the spot, e.g. Golden Sand Beach. |
| `short_desc` | varchar(300) | no |  |  | One-paragraph summary for cards. |
| `description` | text | no |  |  | Full description for the details page; part of the FULLTEXT index. |
| `image` | varchar(255) | no |  |  | Path of the main photo. |
| `address_line` | varchar(200) | yes |  |  | Barangay or landmark text. |
| `lat` | decimal(9,6) | yes |  |  | Latitude (15.0-17.0); used by fn_distance_km and the map. |
| `lng` | decimal(9,6) | yes |  |  | Longitude (119.5-121.0). |
| `is_open_24h` | tinyint(1) | no |  | 0 | 1 when the spot never closes; then opening/closing times must be NULL. |
| `opening_time` | time | yes |  |  | Daily opening time, if fixed. |
| `closing_time` | time | yes |  |  | Daily closing time; must be after opening_time. |
| `schedule_note` | varchar(150) | yes |  |  | Free-text schedule detail that does not fit the time columns. |
| `year_established` | smallint(5) unsigned | yes |  |  | Year built or founded (1500-2100), for historical spots. |
| `best_time_to_visit` | varchar(80) | yes |  |  | Recommended season or time of day. |
| `contact_phone` | varchar(30) | yes |  |  | Contact number, if published. |
| `website` | varchar(255) | yes |  |  | Official website, if any. |
| `is_active` | tinyint(1) | no |  | 1 | 0 hides the spot from the app (and blocks new reviews) without deleting it. |
| `created_at` | datetime | no |  | current_timestamp() | When the row was created. |
| `updated_at` | datetime | no |  | current_timestamp() on update current_timestamp() | When the row was last changed (set automatically). |

**Constraints and indexes**

- `fk_tourist_spots_category`: FOREIGN KEY (`category_id`) → `categories` (`category_id`) ON DELETE RESTRICT ON UPDATE RESTRICT
- `fk_tourist_spots_municipality`: FOREIGN KEY (`municipality_id`) → `municipalities` (`municipality_id`) ON DELETE RESTRICT ON UPDATE RESTRICT
- `chk_tourist_spots_24h`: CHECK (`is_open_24h` = 0 or `opening_time` is null and `closing_time` is null)
- `chk_tourist_spots_active_flag`: CHECK (`is_active` in (0,1))
- `chk_tourist_spots_hours`: CHECK (`opening_time` is null or `closing_time` is null or `closing_time` > `opening_time`)
- `chk_tourist_spots_lat`: CHECK (`lat` is null or `lat` between 15.0 and 17.0)
- `chk_tourist_spots_lng`: CHECK (`lng` is null or `lng` between 119.5 and 121.0)
- `chk_tourist_spots_open_24h_flag`: CHECK (`is_open_24h` in (0,1))
- `chk_tourist_spots_slug`: CHECK (`slug` regexp '(?-i)^[a-z0-9]+(-[a-z0-9]+)*$')
- `chk_tourist_spots_year`: CHECK (`year_established` is null or `year_established` between 1500 and 2100)
- `PRIMARY`: PRIMARY KEY (spot_id)
- `ft_tourist_spots_search`: FULLTEXT index (name, short_desc, description)
- `idx_tourist_spots_category`: index (category_id)
- `idx_tourist_spots_municipality_category`: index (municipality_id, category_id)
- `uq_tourist_spots_slug`: UNIQUE (slug)

### spot_fees

Entrance and other fees of a spot, one row per fee (was one text column in v1: 1NF). *(16 rows)*

| Column | Type | Null | Key | Default | Meaning |
|---|---|---|---|---|---|
| `fee_id` | int(10) unsigned | no | PK | auto_increment | Surrogate key. |
| `spot_id` | smallint(5) unsigned | no | FK, UQ |  | Spot the fee belongs to. FK to tourist_spots, CASCADE. → `tourist_spots.spot_id` |
| `fee_label` | varchar(60) | no | UQ |  | What the fee is for, e.g. Adults; unique per spot. |
| `amount_min` | decimal(8,2) | no |  |  | Fee in pesos (lowest amount when it is a range); 0 = free. |
| `amount_max` | decimal(8,2) | yes |  |  | Highest amount when the fee is a range, else NULL. |
| `note` | varchar(150) | yes |  |  | Extra detail about the fee. |

**Constraints and indexes**

- `fk_spot_fees_spot`: FOREIGN KEY (`spot_id`) → `tourist_spots` (`spot_id`) ON DELETE CASCADE ON UPDATE RESTRICT
- `chk_spot_fees_max`: CHECK (`amount_max` is null or `amount_max` >= `amount_min`)
- `chk_spot_fees_min`: CHECK (`amount_min` >= 0)
- `PRIMARY`: PRIMARY KEY (fee_id)
- `uq_spot_fees_spot_label`: UNIQUE (spot_id, fee_label)

### spot_images

Gallery photos of a spot. *(51 rows)*

| Column | Type | Null | Key | Default | Meaning |
|---|---|---|---|---|---|
| `image_id` | int(10) unsigned | no | PK | auto_increment | Surrogate key. |
| `spot_id` | smallint(5) unsigned | no | FK, UQ |  | Spot. FK to tourist_spots, CASCADE. → `tourist_spots.spot_id` |
| `image_url` | varchar(255) | no | UQ |  | Path of the photo; unique per spot. |
| `caption` | varchar(200) | yes |  |  | Optional caption. |
| `sort_order` | tinyint(3) unsigned | no |  | 0 | Display order in the gallery. |

**Constraints and indexes**

- `fk_spot_images_spot`: FOREIGN KEY (`spot_id`) → `tourist_spots` (`spot_id`) ON DELETE CASCADE ON UPDATE RESTRICT
- `PRIMARY`: PRIMARY KEY (image_id)
- `uq_spot_images_spot_url`: UNIQUE (spot_id, image_url)

### spot_tips

Visitor tips for a spot. *(32 rows)*

| Column | Type | Null | Key | Default | Meaning |
|---|---|---|---|---|---|
| `tip_id` | int(10) unsigned | no | PK | auto_increment | Surrogate key. |
| `spot_id` | smallint(5) unsigned | no | FK |  | Spot. FK to tourist_spots, CASCADE. → `tourist_spots.spot_id` |
| `tip` | varchar(500) | no |  |  | Tip text. |
| `sort_order` | tinyint(3) unsigned | no |  | 0 | Display order. |

**Constraints and indexes**

- `fk_spot_tips_spot`: FOREIGN KEY (`spot_id`) → `tourist_spots` (`spot_id`) ON DELETE CASCADE ON UPDATE RESTRICT
- `PRIMARY`: PRIMARY KEY (tip_id)
- `fk_spot_tips_spot`: index (spot_id)

### activities

Things to do (Swimming, Photography...), shared by spots and festivals. *(42 rows)*

| Column | Type | Null | Key | Default | Meaning |
|---|---|---|---|---|---|
| `activity_id` | smallint(5) unsigned | no | PK | auto_increment | Surrogate key. |
| `name` | varchar(80) | no | UQ |  | Activity name; unique. |
| `slug` | varchar(80) | no | UQ |  | URL key; unique. |

**Constraints and indexes**

- `chk_activities_slug`: CHECK (`slug` regexp '(?-i)^[a-z0-9]+(-[a-z0-9]+)*$')
- `PRIMARY`: PRIMARY KEY (activity_id)
- `uq_activities_name`: UNIQUE (name)
- `uq_activities_slug`: UNIQUE (slug)

### spot_activities

Which activities each spot offers (many-to-many junction). *(65 rows)*

| Column | Type | Null | Key | Default | Meaning |
|---|---|---|---|---|---|
| `spot_id` | smallint(5) unsigned | no | PK, FK |  | Spot. FK to tourist_spots, CASCADE. Part of the primary key. → `tourist_spots.spot_id` |
| `activity_id` | smallint(5) unsigned | no | PK, FK |  | Activity. FK to activities, RESTRICT. Part of the primary key. → `activities.activity_id` |

**Constraints and indexes**

- `fk_spot_activities_activity`: FOREIGN KEY (`activity_id`) → `activities` (`activity_id`) ON DELETE RESTRICT ON UPDATE RESTRICT
- `fk_spot_activities_spot`: FOREIGN KEY (`spot_id`) → `tourist_spots` (`spot_id`) ON DELETE CASCADE ON UPDATE RESTRICT
- `PRIMARY`: PRIMARY KEY (spot_id, activity_id)
- `idx_spot_activities_activity`: index (activity_id)

### delicacies

Local food specialties, each from one town. *(8 rows)*

| Column | Type | Null | Key | Default | Meaning |
|---|---|---|---|---|---|
| `delicacy_id` | smallint(5) unsigned | no | PK | auto_increment | Surrogate key. |
| `municipality_id` | smallint(5) unsigned | no | FK |  | Town the delicacy comes from. FK to municipalities, RESTRICT. → `municipalities.municipality_id` |
| `slug` | varchar(80) | no | UQ |  | URL key; unique. |
| `name` | varchar(150) | no |  |  | Display name. |
| `delicacy_type` | varchar(60) | yes |  |  | Kind of food, e.g. Rice cake. |
| `short_desc` | varchar(300) | no |  |  | One-paragraph summary. |
| `description` | text | no |  |  | Full description. |
| `image` | varchar(255) | no |  |  | Path of the photo. |
| `price_note` | varchar(100) | yes |  |  | Typical price, as text. |
| `where_to_buy` | varchar(200) | yes |  |  | Where visitors can buy it. |
| `created_at` | datetime | no |  | current_timestamp() | When the row was created. |
| `updated_at` | datetime | no |  | current_timestamp() on update current_timestamp() | When the row was last changed (set automatically). |

**Constraints and indexes**

- `fk_delicacies_municipality`: FOREIGN KEY (`municipality_id`) → `municipalities` (`municipality_id`) ON DELETE RESTRICT ON UPDATE RESTRICT
- `chk_delicacies_slug`: CHECK (`slug` regexp '(?-i)^[a-z0-9]+(-[a-z0-9]+)*$')
- `PRIMARY`: PRIMARY KEY (delicacy_id)
- `idx_delicacies_municipality`: index (municipality_id)
- `uq_delicacies_slug`: UNIQUE (slug)

### festivals

Town festivals with their usual month(s). *(10 rows)*

| Column | Type | Null | Key | Default | Meaning |
|---|---|---|---|---|---|
| `festival_id` | smallint(5) unsigned | no | PK | auto_increment | Surrogate key. |
| `municipality_id` | smallint(5) unsigned | no | FK |  | Host town. FK to municipalities, RESTRICT. → `municipalities.municipality_id` |
| `featured_delicacy_id` | smallint(5) unsigned | yes | FK |  | Delicacy the festival celebrates, if any. FK to delicacies, SET NULL. → `delicacies.delicacy_id` |
| `slug` | varchar(80) | no | UQ |  | URL key; unique. |
| `name` | varchar(150) | no |  |  | Display name. |
| `short_desc` | varchar(300) | no |  |  | One-paragraph summary. |
| `description` | text | no |  |  | Full description. |
| `image` | varchar(255) | no |  |  | Path of the photo. |
| `month_start` | tinyint(3) unsigned | yes | IX |  | Month the festival starts (1-12); NULL when the date varies. |
| `month_end` | tinyint(3) unsigned | yes |  |  | Last month when it spans months; requires month_start. |
| `fixed_day` | tinyint(3) unsigned | yes |  |  | Day of the month (1-31) when the date is fixed. |
| `schedule_note` | varchar(150) | yes |  |  | Free-text schedule detail. |

**Constraints and indexes**

- `fk_festivals_delicacy`: FOREIGN KEY (`featured_delicacy_id`) → `delicacies` (`delicacy_id`) ON DELETE SET NULL ON UPDATE RESTRICT
- `fk_festivals_municipality`: FOREIGN KEY (`municipality_id`) → `municipalities` (`municipality_id`) ON DELETE RESTRICT ON UPDATE RESTRICT
- `chk_festivals_fixed_day`: CHECK (`fixed_day` is null or `fixed_day` between 1 and 31)
- `chk_festivals_month_end`: CHECK (`month_end` is null or `month_end` between 1 and 12)
- `chk_festivals_month_order`: CHECK (`month_end` is null or `month_start` is not null)
- `chk_festivals_month_start`: CHECK (`month_start` is null or `month_start` between 1 and 12)
- `chk_festivals_slug`: CHECK (`slug` regexp '(?-i)^[a-z0-9]+(-[a-z0-9]+)*$')
- `PRIMARY`: PRIMARY KEY (festival_id)
- `fk_festivals_delicacy`: index (featured_delicacy_id)
- `idx_festivals_month`: index (month_start)
- `idx_festivals_municipality`: index (municipality_id)
- `uq_festivals_slug`: UNIQUE (slug)

### festival_activities

Which activities each festival offers (many-to-many junction). *(15 rows)*

| Column | Type | Null | Key | Default | Meaning |
|---|---|---|---|---|---|
| `festival_id` | smallint(5) unsigned | no | PK, FK |  | Festival. FK to festivals, CASCADE. Part of the primary key. → `festivals.festival_id` |
| `activity_id` | smallint(5) unsigned | no | PK, FK |  | Activity. FK to activities, RESTRICT. Part of the primary key. → `activities.activity_id` |

**Constraints and indexes**

- `fk_festival_activities_activity`: FOREIGN KEY (`activity_id`) → `activities` (`activity_id`) ON DELETE RESTRICT ON UPDATE RESTRICT
- `fk_festival_activities_festival`: FOREIGN KEY (`festival_id`) → `festivals` (`festival_id`) ON DELETE CASCADE ON UPDATE RESTRICT
- `PRIMARY`: PRIMARY KEY (festival_id, activity_id)
- `idx_festival_activities_activity`: index (activity_id)

## Users & engagement

### users

Registered app users. Passwords are stored only as bcrypt hashes. *(10 rows)*

| Column | Type | Null | Key | Default | Meaning |
|---|---|---|---|---|---|
| `user_id` | int(10) unsigned | no | PK | auto_increment | Surrogate key. |
| `email` | varchar(255) | no | UQ |  | Login e-mail; unique. |
| `password_hash` | varchar(255) | no |  |  | password_hash() bcrypt hash; never logged or shown. |
| `first_name` | varchar(100) | no |  |  | First name. |
| `last_name` | varchar(100) | no |  |  | Last name. |
| `phone` | varchar(30) | yes |  |  | Phone number, optional. |
| `city` | varchar(150) | yes |  |  | Home city, optional. |
| `bio` | text | yes |  |  | Short profile text, optional. |
| `avatar_url` | varchar(255) | yes |  |  | Path of the profile picture, optional. |
| `is_active` | tinyint(1) | no |  | 1 | 0 disables the account without deleting it. |
| `last_login_at` | datetime | yes |  |  | Time of the last successful login. |
| `created_at` | datetime | no |  | current_timestamp() | When the account was created. |
| `updated_at` | datetime | no |  | current_timestamp() on update current_timestamp() | When the row was last changed (set automatically). |

**Constraints and indexes**

- `chk_users_active_flag`: CHECK (`is_active` in (0,1))
- `chk_users_email`: CHECK (`email` regexp '^[^@[:space:]]+@[^@[:space:]]+\\.[^@[:space:]]+$')
- `chk_users_first_name`: CHECK (char_length(trim(`first_name`)) > 0)
- `chk_users_last_name`: CHECK (char_length(trim(`last_name`)) > 0)
- `PRIMARY`: PRIMARY KEY (user_id)
- `uq_users_email`: UNIQUE (email)

### reviews

A user's rating and review of a spot; at most one per user per spot. *(40 rows)*

| Column | Type | Null | Key | Default | Meaning |
|---|---|---|---|---|---|
| `review_id` | int(10) unsigned | no | PK | auto_increment | Surrogate key. |
| `user_id` | int(10) unsigned | no | FK, UQ |  | Author. FK to users, CASCADE (deleting a user deletes their reviews). → `users.user_id` |
| `spot_id` | smallint(5) unsigned | no | FK, UQ |  | Reviewed spot. FK to tourist_spots, CASCADE. → `tourist_spots.spot_id` |
| `rating` | tinyint(3) unsigned | no |  |  | Stars, 1-5. |
| `body` | text | no |  |  | Review text, 10-1000 characters. |
| `photo_url` | varchar(255) | yes |  |  | Path of an uploaded photo, optional. |
| `created_at` | datetime | no |  | current_timestamp() | When the review was written. |
| `updated_at` | datetime | yes |  |  | When it was last edited; NULL if never. |

**Constraints and indexes**

- `fk_reviews_spot`: FOREIGN KEY (`spot_id`) → `tourist_spots` (`spot_id`) ON DELETE CASCADE ON UPDATE RESTRICT
- `fk_reviews_user`: FOREIGN KEY (`user_id`) → `users` (`user_id`) ON DELETE CASCADE ON UPDATE RESTRICT
- `chk_reviews_body_length`: CHECK (char_length(`body`) between 10 and 1000)
- `chk_reviews_rating`: CHECK (`rating` between 1 and 5)
- `PRIMARY`: PRIMARY KEY (review_id)
- `idx_reviews_spot_created`: index (spot_id, created_at)
- `uq_reviews_user_spot`: UNIQUE (user_id, spot_id)

### saved_spots

Spots a user saved to their list (many-to-many junction). *(16 rows)*

| Column | Type | Null | Key | Default | Meaning |
|---|---|---|---|---|---|
| `user_id` | int(10) unsigned | no | PK, FK |  | User. FK to users, CASCADE. Part of the primary key. → `users.user_id` |
| `spot_id` | smallint(5) unsigned | no | PK, FK |  | Saved spot. FK to tourist_spots, CASCADE. Part of the primary key. → `tourist_spots.spot_id` |
| `saved_at` | datetime | no |  |  | When it was saved. |

**Constraints and indexes**

- `fk_saved_spots_spot`: FOREIGN KEY (`spot_id`) → `tourist_spots` (`spot_id`) ON DELETE CASCADE ON UPDATE RESTRICT
- `fk_saved_spots_user`: FOREIGN KEY (`user_id`) → `users` (`user_id`) ON DELETE CASCADE ON UPDATE RESTRICT
- `PRIMARY`: PRIMARY KEY (user_id, spot_id)
- `idx_saved_spots_spot`: index (spot_id)

## Tours & bookings

### tour_badges

Badge labels with their colour (badge_color depended on badge in v1: 3NF). *(9 rows)*

| Column | Type | Null | Key | Default | Meaning |
|---|---|---|---|---|---|
| `badge_id` | tinyint(3) unsigned | no | PK | auto_increment | Surrogate key. |
| `label` | varchar(40) | no | UQ |  | Badge text, e.g. Most Popular; unique. |
| `color_hex` | char(7) | no |  |  | Badge colour as #RRGGBB. |

**Constraints and indexes**

- `chk_tour_badges_color`: CHECK (`color_hex` regexp '^#[0-9A-Fa-f]{6}$')
- `PRIMARY`: PRIMARY KEY (badge_id)
- `uq_tour_badges_label`: UNIQUE (label)

### tours

Bookable guided tours, priced per guest. *(24 rows)*

| Column | Type | Null | Key | Default | Meaning |
|---|---|---|---|---|---|
| `tour_id` | smallint(5) unsigned | no | PK | auto_increment | Surrogate key. |
| `municipality_id` | smallint(5) unsigned | no | FK |  | Town the tour starts in. FK to municipalities, RESTRICT. → `municipalities.municipality_id` |
| `badge_id` | tinyint(3) unsigned | yes | FK |  | Optional badge. FK to tour_badges, SET NULL. → `tour_badges.badge_id` |
| `slug` | varchar(80) | no | UQ |  | URL key used by the API; unique. |
| `name` | varchar(200) | no |  |  | Display name. |
| `duration_hours_min` | decimal(3,1) | no |  |  | Shortest duration in hours; must be positive. |
| `duration_hours_max` | decimal(3,1) | yes |  |  | Longest duration in hours when it is a range. |
| `price_per_guest` | decimal(10,2) | no |  |  | Current price in pesos per paying guest (adults and children). |
| `max_guests_per_slot` | smallint(5) unsigned | no |  | 30 | Capacity per date and time slot; checked under a row lock when booking. |
| `image` | varchar(255) | no |  |  | Path of the photo. |
| `meeting_point` | varchar(200) | no |  |  | Where guests meet. |
| `is_active` | tinyint(1) | no |  | 1 | 0 stops new bookings without deleting the tour. |
| `created_at` | datetime | no |  | current_timestamp() | When the row was created. |

**Constraints and indexes**

- `fk_tours_badge`: FOREIGN KEY (`badge_id`) → `tour_badges` (`badge_id`) ON DELETE SET NULL ON UPDATE RESTRICT
- `fk_tours_municipality`: FOREIGN KEY (`municipality_id`) → `municipalities` (`municipality_id`) ON DELETE RESTRICT ON UPDATE RESTRICT
- `chk_tours_active_flag`: CHECK (`is_active` in (0,1))
- `chk_tours_duration_max`: CHECK (`duration_hours_max` is null or `duration_hours_max` >= `duration_hours_min`)
- `chk_tours_duration_min`: CHECK (`duration_hours_min` > 0)
- `chk_tours_max_guests`: CHECK (`max_guests_per_slot` > 0)
- `chk_tours_price`: CHECK (`price_per_guest` >= 0)
- `chk_tours_slug`: CHECK (`slug` regexp '(?-i)^[a-z0-9]+(-[a-z0-9]+)*$')
- `PRIMARY`: PRIMARY KEY (tour_id)
- `fk_tours_badge`: index (badge_id)
- `fk_tours_municipality`: index (municipality_id)
- `uq_tours_slug`: UNIQUE (slug)

### tour_spots

The spots a tour visits, in order (many-to-many junction). *(16 rows)*

| Column | Type | Null | Key | Default | Meaning |
|---|---|---|---|---|---|
| `tour_id` | smallint(5) unsigned | no | PK, FK, UQ |  | Tour. FK to tours, CASCADE. Part of the primary key. → `tours.tour_id` |
| `spot_id` | smallint(5) unsigned | no | PK, FK |  | Visited spot. FK to tourist_spots, RESTRICT. Part of the primary key. → `tourist_spots.spot_id` |
| `stop_order` | tinyint(3) unsigned | no | UQ |  | Position of the stop in the tour; unique per tour. |

**Constraints and indexes**

- `fk_tour_spots_spot`: FOREIGN KEY (`spot_id`) → `tourist_spots` (`spot_id`) ON DELETE RESTRICT ON UPDATE RESTRICT
- `fk_tour_spots_tour`: FOREIGN KEY (`tour_id`) → `tours` (`tour_id`) ON DELETE CASCADE ON UPDATE RESTRICT
- `PRIMARY`: PRIMARY KEY (tour_id, spot_id)
- `fk_tour_spots_spot`: index (spot_id)
- `uq_tour_spots_order`: UNIQUE (tour_id, stop_order)

### tour_inclusions

What a tour includes, one item per row (a JSON list in a text column in v1: 1NF). *(96 rows)*

| Column | Type | Null | Key | Default | Meaning |
|---|---|---|---|---|---|
| `inclusion_id` | int(10) unsigned | no | PK | auto_increment | Surrogate key. |
| `tour_id` | smallint(5) unsigned | no | FK, UQ |  | Tour. FK to tours, CASCADE. → `tours.tour_id` |
| `item` | varchar(150) | no | UQ |  | Included item, e.g. Life vest; unique per tour. |
| `sort_order` | tinyint(3) unsigned | no |  | 0 | Display order. |

**Constraints and indexes**

- `fk_tour_inclusions_tour`: FOREIGN KEY (`tour_id`) → `tours` (`tour_id`) ON DELETE CASCADE ON UPDATE RESTRICT
- `PRIMARY`: PRIMARY KEY (inclusion_id)
- `uq_tour_inclusions_tour_item`: UNIQUE (tour_id, item)

### time_slots

Departure times a tour can be booked for (was a hard-coded PHP list in v1). *(3 rows)*

| Column | Type | Null | Key | Default | Meaning |
|---|---|---|---|---|---|
| `slot_id` | tinyint(3) unsigned | no | PK | auto_increment | Surrogate key. |
| `start_time` | time | no | UQ |  | Departure time; unique. |
| `label` | varchar(40) | no |  |  | Display name, e.g. Sunrise Tour. |
| `icon` | varchar(8) | yes |  |  | Emoji shown next to the label (needs utf8mb4). |

**Constraints and indexes**

- `PRIMARY`: PRIMARY KEY (slot_id)
- `uq_time_slots_start`: UNIQUE (start_time)

### addons

Optional extras a booking can add, priced per guest. *(5 rows)*

| Column | Type | Null | Key | Default | Meaning |
|---|---|---|---|---|---|
| `addon_id` | tinyint(3) unsigned | no | PK | auto_increment | Surrogate key. |
| `code` | varchar(40) | no | UQ |  | Code the API uses, e.g. snorkel; unique. |
| `name` | varchar(150) | no |  |  | Display name. |
| `description` | varchar(500) | no |  |  | What the extra includes. |
| `price` | decimal(10,2) | no |  |  | Current price in pesos per paying guest. |
| `is_active` | tinyint(1) | no |  | 1 | 0 hides the extra from new bookings. |

**Constraints and indexes**

- `chk_addons_active_flag`: CHECK (`is_active` in (0,1))
- `chk_addons_price`: CHECK (`price` >= 0)
- `PRIMARY`: PRIMARY KEY (addon_id)
- `uq_addons_code`: UNIQUE (code)

### promos

Discount codes. Natural primary key: the code is typed by users and never changes. *(4 rows)*

| Column | Type | Null | Key | Default | Meaning |
|---|---|---|---|---|---|
| `code` | varchar(40) | no | PK |  | Promo code (natural primary key), e.g. TARA10. |
| `discount_type` | enum('percent','fixed') | no |  |  | percent or fixed. |
| `value` | decimal(10,2) | no |  |  | Percent (at most 100) or peso amount; must be positive. |
| `label` | varchar(120) | no |  |  | Display text, e.g. 10% off. |
| `is_active` | tinyint(1) | no |  | 1 | 0 disables the code. |
| `starts_at` | datetime | yes |  |  | Start of the validity window, optional. |
| `expires_at` | datetime | yes |  |  | End of the validity window, optional; after starts_at. |

**Constraints and indexes**

- `chk_promos_active_flag`: CHECK (`is_active` in (0,1))
- `chk_promos_dates`: CHECK (`starts_at` is null or `expires_at` is null or `expires_at` > `starts_at`)
- `chk_promos_percent_bound`: CHECK (`discount_type` = 'fixed' or `value` <= 100)
- `chk_promos_value`: CHECK (`value` > 0)
- `PRIMARY`: PRIMARY KEY (code)

### bookings

Tour bookings. Prices and contact details are snapshots taken at booking time, so later changes do not rewrite history. *(15 rows)*

| Column | Type | Null | Key | Default | Meaning |
|---|---|---|---|---|---|
| `booking_id` | int(10) unsigned | no | PK | auto_increment | Surrogate key. |
| `reference` | char(10) | no | UQ |  | Booking reference shown to the customer (e.g. TPG-3F9A1C); unique. |
| `user_id` | int(10) unsigned | yes | FK |  | Account that booked; NULL for guest bookings or deleted users. FK to users, SET NULL. → `users.user_id` |
| `tour_id` | smallint(5) unsigned | no | FK |  | Booked tour. FK to tours, RESTRICT. → `tours.tour_id` |
| `slot_id` | tinyint(3) unsigned | no | FK |  | Departure time. FK to time_slots, RESTRICT. → `time_slots.slot_id` |
| `tour_date` | date | no |  |  | Date of the tour; must be at least one day ahead (trigger). |
| `adults` | tinyint(3) unsigned | no |  |  | Number of adults, 1-20. |
| `children` | tinyint(3) unsigned | no |  | 0 | Number of children, 0-20; they pay the guest price. |
| `infants` | tinyint(3) unsigned | no |  | 0 | Number of infants, 0-20; free. |
| `unit_price` | decimal(10,2) | no |  |  | Snapshot of tours.price_per_guest at booking time. |
| `promo_code` | varchar(40) | yes | FK |  | Promo used, if any. FK to promos, SET NULL. → `promos.code` |
| `discount` | decimal(10,2) | no |  | 0.00 | Discount in pesos taken off the subtotal. |
| `total` | decimal(10,2) | no |  |  | Amount charged: (unit_price + add-ons) x (adults + children) - discount. |
| `status` | enum('upcoming','completed','cancelled') | no |  | 'upcoming' | upcoming, completed or cancelled; completed and cancelled are final (trigger). |
| `contact_name` | varchar(150) | no |  |  | Contact name for this booking (snapshot). |
| `contact_email` | varchar(255) | no |  |  | Contact e-mail for this booking (snapshot). |
| `contact_phone` | varchar(30) | no |  |  | Contact phone for this booking (snapshot). |
| `special_requests` | text | yes |  |  | Free-text requests, optional. |
| `booked_at` | datetime | no |  |  | When the booking was made. |
| `cancelled_at` | datetime | yes |  |  | When it was cancelled; set exactly when status is cancelled. |

**Constraints and indexes**

- `fk_bookings_promo`: FOREIGN KEY (`promo_code`) → `promos` (`code`) ON DELETE SET NULL ON UPDATE RESTRICT
- `fk_bookings_slot`: FOREIGN KEY (`slot_id`) → `time_slots` (`slot_id`) ON DELETE RESTRICT ON UPDATE RESTRICT
- `fk_bookings_tour`: FOREIGN KEY (`tour_id`) → `tours` (`tour_id`) ON DELETE RESTRICT ON UPDATE RESTRICT
- `fk_bookings_user`: FOREIGN KEY (`user_id`) → `users` (`user_id`) ON DELETE SET NULL ON UPDATE RESTRICT
- `chk_bookings_adults`: CHECK (`adults` between 1 and 20)
- `chk_bookings_cancelled_at`: CHECK (`status` = 'cancelled' = (`cancelled_at` is not null))
- `chk_bookings_children`: CHECK (`children` <= 20)
- `chk_bookings_contact_email`: CHECK (`contact_email` regexp '^[^@[:space:]]+@[^@[:space:]]+\\.[^@[:space:]]+$')
- `chk_bookings_discount`: CHECK (`discount` >= 0)
- `chk_bookings_infants`: CHECK (`infants` <= 20)
- `chk_bookings_total`: CHECK (`total` >= 0)
- `chk_bookings_unit_price`: CHECK (`unit_price` >= 0)
- `PRIMARY`: PRIMARY KEY (booking_id)
- `fk_bookings_promo`: index (promo_code)
- `fk_bookings_slot`: index (slot_id)
- `idx_bookings_tour_date_slot`: index (tour_id, tour_date, slot_id)
- `idx_bookings_user_status`: index (user_id, status)
- `uq_bookings_reference`: UNIQUE (reference)

### booking_addons

Extras added to a booking, with the price charged at the time. *(4 rows)*

| Column | Type | Null | Key | Default | Meaning |
|---|---|---|---|---|---|
| `booking_id` | int(10) unsigned | no | PK, FK |  | Booking. FK to bookings, CASCADE. Part of the primary key. → `bookings.booking_id` |
| `addon_id` | tinyint(3) unsigned | no | PK, FK |  | Extra. FK to addons, RESTRICT. Part of the primary key. → `addons.addon_id` |
| `price_charged` | decimal(10,2) | no |  |  | Snapshot of addons.price per guest at booking time. |

**Constraints and indexes**

- `fk_booking_addons_addon`: FOREIGN KEY (`addon_id`) → `addons` (`addon_id`) ON DELETE RESTRICT ON UPDATE RESTRICT
- `fk_booking_addons_booking`: FOREIGN KEY (`booking_id`) → `bookings` (`booking_id`) ON DELETE CASCADE ON UPDATE RESTRICT
- `chk_booking_addons_price`: CHECK (`price_charged` >= 0)
- `PRIMARY`: PRIMARY KEY (booking_id, addon_id)
- `fk_booking_addons_addon`: index (addon_id)

## Other

### contact_messages

Messages sent through the contact form. *(4 rows)*

| Column | Type | Null | Key | Default | Meaning |
|---|---|---|---|---|---|
| `message_id` | int(10) unsigned | no | PK | auto_increment | Surrogate key. |
| `user_id` | int(10) unsigned | yes | FK |  | Sender account, if logged in. FK to users, SET NULL. → `users.user_id` |
| `first_name` | varchar(100) | no |  |  | Sender first name. |
| `last_name` | varchar(100) | no |  |  | Sender last name. |
| `email` | varchar(255) | no |  |  | Reply e-mail. |
| `subject` | varchar(80) | no |  |  | Topic chosen on the form. |
| `message` | text | no |  |  | Message text. |
| `ip_address` | varchar(45) | yes | IX |  | Sender IP, used for the rate limit. |
| `is_read` | tinyint(1) | no |  | 0 | 1 once staff have read it. |
| `submitted_at` | datetime | no | IX |  | When it was sent. |

**Constraints and indexes**

- `fk_contact_messages_user`: FOREIGN KEY (`user_id`) → `users` (`user_id`) ON DELETE SET NULL ON UPDATE RESTRICT
- `chk_contact_messages_email`: CHECK (`email` regexp '^[^@[:space:]]+@[^@[:space:]]+\\.[^@[:space:]]+$')
- `chk_contact_messages_first_name`: CHECK (char_length(trim(`first_name`)) > 0)
- `chk_contact_messages_last_name`: CHECK (char_length(trim(`last_name`)) > 0)
- `chk_contact_messages_length`: CHECK (char_length(`message`) between 10 and 2000)
- `chk_contact_messages_read_flag`: CHECK (`is_read` in (0,1))
- `PRIMARY`: PRIMARY KEY (message_id)
- `fk_contact_messages_user`: index (user_id)
- `idx_contact_messages_ip_submitted`: index (ip_address, submitted_at)
- `idx_contact_messages_submitted`: index (submitted_at)

### audit_log

Change history written by the triggers on bookings, reviews and users. No FK to users, so the trail survives deleted accounts. *(0 rows)*

| Column | Type | Null | Key | Default | Meaning |
|---|---|---|---|---|---|
| `audit_id` | bigint(20) unsigned | no | PK | auto_increment | Surrogate key. |
| `table_name` | varchar(64) | no | IX |  | Table that changed. |
| `record_id` | varchar(64) | no |  |  | Primary key of the changed row. |
| `action` | enum('INSERT','UPDATE','DELETE') | no |  |  | INSERT, UPDATE or DELETE. |
| `app_user_id` | int(10) unsigned | yes |  |  | App user who made the change (@app_user_id set by the API); no FK on purpose. |
| `db_user` | varchar(100) | no |  |  | Database account that ran the statement (USER()). |
| `old_values` | longtext | yes |  |  | Row before the change, as JSON (never the password hash). |
| `new_values` | longtext | yes |  |  | Row after the change, as JSON (never the password hash). |
| `changed_at` | datetime(3) | no | IX | current_timestamp(3) | When the change happened (millisecond precision). |

**Constraints and indexes**

- `chk_audit_log_new_json`: CHECK (`new_values` is null or json_valid(`new_values`))
- `chk_audit_log_old_json`: CHECK (`old_values` is null or json_valid(`old_values`))
- `PRIMARY`: PRIMARY KEY (audit_id)
- `idx_audit_log_changed_at`: index (changed_at)
- `idx_audit_log_table_record`: index (table_name, record_id)

### login_attempts

Every login attempt, for throttling (5 failures per e-mail in 15 minutes = blocked). *(0 rows)*

| Column | Type | Null | Key | Default | Meaning |
|---|---|---|---|---|---|
| `attempt_id` | bigint(20) unsigned | no | PK | auto_increment | Surrogate key. |
| `email` | varchar(255) | no | IX |  | E-mail that was tried. |
| `ip_address` | varchar(45) | no | IX |  | Client IP. |
| `succeeded` | tinyint(1) | no |  |  | 1 if the password was right. |
| `attempted_at` | datetime | no |  |  | When the attempt happened. |

**Constraints and indexes**

- `chk_login_attempts_succeeded_flag`: CHECK (`succeeded` in (0,1))
- `PRIMARY`: PRIMARY KEY (attempt_id)
- `idx_login_attempts_email`: index (email, attempted_at)
- `idx_login_attempts_ip`: index (ip_address, attempted_at)

## Views

Defined in `sql/06_views.sql`. Columns as the database reports them:

| View | Columns |
|---|---|
| `v_booking_details` | `booking_id`, `reference`, `user_id`, `user_name`, `tour_id`, `tour_slug`, `tour_name`, `tour_image`, `tour_municipality`, `slot_id`, `start_time`, `slot_time_label`, `slot_label`, `tour_date`, `adults`, `children`, `infants`, `paying_guests`, `unit_price`, `addon_price_per_guest`, `addon_names`, `promo_code`, `discount`, `total`, `status`, `contact_name`, `contact_email`, `contact_phone`, `special_requests`, `booked_at`, `cancelled_at` |
| `v_district_summary` | `district_id`, `district_no`, `district_name`, `description`, `province_name`, `municipality_count`, `city_count`, `total_population`, `total_land_area_km2`, `total_barangays`, `spot_count`, `delicacy_count`, `festival_count`, `avg_spot_rating`, `review_count` |
| `v_festival_calendar` | `festival_id`, `slug`, `name`, `short_desc`, `description`, `image`, `month_start`, `month_end`, `fixed_day`, `schedule_note`, `when_label`, `municipality_id`, `municipality_slug`, `municipality_name`, `district_no`, `featured_delicacy_slug`, `featured_delicacy_name` |
| `v_municipality_activities` | `municipality_id`, `municipality_slug`, `municipality_name`, `activity_id`, `activity_name`, `activity_slug`, `source_type`, `source_slug`, `source_name` |
| `v_municipality_directory` | `municipality_id`, `slug`, `name`, `lgu_type`, `tagline`, `description`, `land_area_km2`, `income_class`, `barangay_count`, `zip_code`, `lat`, `lng`, `image`, `district_id`, `district_no`, `district_name`, `population_year`, `population`, `density_per_km2`, `spot_count`, `delicacy_count`, `festival_count` |
| `v_public_reviews` | `review_id`, `spot_id`, `spot_slug`, `spot_name`, `user_id`, `reviewer_name`, `rating`, `body`, `photo_url`, `created_at`, `updated_at` |
| `v_spot_cards` | `spot_id`, `slug`, `name`, `spot_type`, `short_desc`, `description`, `image`, `address_line`, `lat`, `lng`, `is_open_24h`, `opening_time`, `closing_time`, `schedule_note`, `year_established`, `best_time_to_visit`, `contact_phone`, `website`, `is_active`, `category_id`, `category_name`, `category_slug`, `municipality_id`, `municipality_slug`, `municipality_name`, `lgu_type`, `district_id`, `district_no`, `district_name`, `avg_rating`, `review_count`, `save_count`, `min_fee`, `max_fee`, `is_free` |
| `v_tour_cards` | `tour_id`, `slug`, `name`, `duration_hours_min`, `duration_hours_max`, `price_per_guest`, `max_guests_per_slot`, `image`, `meeting_point`, `is_active`, `municipality_id`, `municipality_slug`, `municipality_name`, `district_no`, `badge_label`, `badge_color`, `inclusions`, `stop_count`, `stop_slugs`, `avg_rating`, `review_count` |

## Stored routines

Defined in `sql/07_routines.sql`.

| Routine | Type | Parameters | Returns |
|---|---|---|---|
| `fn_distance_km` | FUNCTION | IN p_lat1 decimal(9,6), IN p_lng1 decimal(9,6), IN p_lat2 decimal(9,6), IN p_lng2 decimal(9,6) | decimal(8,2) |
| `sp_cancel_booking` | PROCEDURE | IN p_booking_id int(10) unsigned, IN p_user_id int(10) unsigned | — |
| `sp_nearby_spots` | PROCEDURE | IN p_slug varchar(80), IN p_radius_km decimal(6,2) | — |
| `sp_sales_report` | PROCEDURE | IN p_year smallint(5) unsigned | — |

## Triggers

Defined in `sql/08_triggers.sql` (created after the seeds).

| Trigger | Table | Timing | Event |
|---|---|---|---|
| `trg_bookings_bi_validate` | `bookings` | BEFORE | INSERT |
| `trg_bookings_bu_status` | `bookings` | BEFORE | UPDATE |
| `trg_bookings_ai_audit` | `bookings` | AFTER | INSERT |
| `trg_bookings_au_audit` | `bookings` | AFTER | UPDATE |
| `trg_bookings_ad_audit` | `bookings` | AFTER | DELETE |
| `trg_reviews_bi_active_spot` | `reviews` | BEFORE | INSERT |
| `trg_reviews_ai_audit` | `reviews` | AFTER | INSERT |
| `trg_reviews_au_audit` | `reviews` | AFTER | UPDATE |
| `trg_reviews_ad_audit` | `reviews` | AFTER | DELETE |
| `trg_users_ai_audit` | `users` | AFTER | INSERT |
| `trg_users_au_audit` | `users` | AFTER | UPDATE |
| `trg_users_ad_audit` | `users` | AFTER | DELETE |
