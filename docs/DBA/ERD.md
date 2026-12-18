# Entity-Relationship Diagram

> **Generated** by `scripts/gen-data-dictionary.php` from the live database (do not edit by hand).
> Every entity, attribute and relationship below is read from `information_schema`; column meanings
> are in [02-DATA-DICTIONARY.md](02-DATA-DICTIONARY.md). Rendered images: `erd/erd-overview.png` and one `erd/erd-<area>.png` per area below.

**29 entities, 32 relationships** (one per foreign key). Notation (crow's foot): `||` exactly one, `o|` zero or one, `}o` zero or many. Every relationship is one-to-many from the referenced table; many-to-many relationships are resolved through junction tables (`spot_activities`, `festival_activities`, `saved_spots`, `tour_spots`, `booking_addons`). Labels name the foreign-key column.

The location hierarchy runs `provinces` → `districts` → `municipalities` → `tourist_spots` / `delicacies` / `festivals` / `tours`. `provinces.capital_municipality_id` points back down to `municipalities` (a circular reference, filled after the towns exist).

## Overview (keys, names and slugs)

```mermaid
erDiagram
    activities {
        smallint activity_id PK
        varchar name UK
        varchar slug UK
    }
    addons {
        tinyint addon_id PK
        varchar code UK
        varchar name
    }
    audit_log {
        bigint audit_id PK
    }
    bookings {
        int booking_id PK
        char reference UK
        int user_id FK
        smallint tour_id FK
        tinyint slot_id FK
        varchar promo_code FK
    }
    booking_addons {
        int booking_id PK, FK
        tinyint addon_id PK, FK
    }
    categories {
        tinyint category_id PK
        varchar name UK
        varchar slug UK
    }
    contact_messages {
        int message_id PK
        int user_id FK
    }
    delicacies {
        smallint delicacy_id PK
        smallint municipality_id FK
        varchar slug UK
        varchar name
    }
    districts {
        tinyint district_id PK
        tinyint province_id FK
        varchar name
    }
    festivals {
        smallint festival_id PK
        smallint municipality_id FK
        smallint featured_delicacy_id FK
        varchar slug UK
        varchar name
    }
    festival_activities {
        smallint festival_id PK, FK
        smallint activity_id PK, FK
    }
    login_attempts {
        bigint attempt_id PK
    }
    municipalities {
        smallint municipality_id PK
        tinyint district_id FK
        varchar name UK
        varchar slug UK
        char zip_code UK
    }
    municipality_populations {
        smallint municipality_id PK, FK
        smallint census_year PK
    }
    promos {
        varchar code PK
    }
    provinces {
        tinyint province_id PK
        varchar name UK
        smallint capital_municipality_id FK
    }
    reviews {
        int review_id PK
        int user_id FK
        smallint spot_id FK
    }
    saved_spots {
        int user_id PK, FK
        smallint spot_id PK, FK
    }
    spot_activities {
        smallint spot_id PK, FK
        smallint activity_id PK, FK
    }
    spot_fees {
        int fee_id PK
        smallint spot_id FK
    }
    spot_images {
        int image_id PK
        smallint spot_id FK
    }
    spot_tips {
        int tip_id PK
        smallint spot_id FK
    }
    time_slots {
        tinyint slot_id PK
        time start_time UK
    }
    tourist_spots {
        smallint spot_id PK
        smallint municipality_id FK
        tinyint category_id FK
        varchar slug UK
        varchar name
    }
    tours {
        smallint tour_id PK
        smallint municipality_id FK
        tinyint badge_id FK
        varchar slug UK
        varchar name
    }
    tour_badges {
        tinyint badge_id PK
        varchar label UK
    }
    tour_inclusions {
        int inclusion_id PK
        smallint tour_id FK
    }
    tour_spots {
        smallint tour_id PK, FK
        smallint spot_id PK, FK
    }
    users {
        int user_id PK
        varchar email UK
    }
    bookings }o--o| promos : "promo_code"
    bookings }o--|| time_slots : "slot_id"
    bookings }o--|| tours : "tour_id"
    bookings }o--o| users : "user_id"
    booking_addons }o--|| addons : "addon_id"
    booking_addons }o--|| bookings : "booking_id"
    contact_messages }o--o| users : "user_id"
    delicacies }o--|| municipalities : "municipality_id"
    districts }o--|| provinces : "province_id"
    festivals }o--o| delicacies : "featured_delicacy_id"
    festivals }o--|| municipalities : "municipality_id"
    festival_activities }o--|| activities : "activity_id"
    festival_activities }o--|| festivals : "festival_id"
    municipalities }o--|| districts : "district_id"
    municipality_populations }o--|| municipalities : "municipality_id"
    provinces }o--o| municipalities : "capital_municipality_id"
    reviews }o--|| tourist_spots : "spot_id"
    reviews }o--|| users : "user_id"
    saved_spots }o--|| tourist_spots : "spot_id"
    saved_spots }o--|| users : "user_id"
    spot_activities }o--|| activities : "activity_id"
    spot_activities }o--|| tourist_spots : "spot_id"
    spot_fees }o--|| tourist_spots : "spot_id"
    spot_images }o--|| tourist_spots : "spot_id"
    spot_tips }o--|| tourist_spots : "spot_id"
    tourist_spots }o--|| categories : "category_id"
    tourist_spots }o--|| municipalities : "municipality_id"
    tours }o--o| tour_badges : "badge_id"
    tours }o--|| municipalities : "municipality_id"
    tour_inclusions }o--|| tours : "tour_id"
    tour_spots }o--|| tourist_spots : "spot_id"
    tour_spots }o--|| tours : "tour_id"
```

## Diagrams by area (every attribute)

Tables from another area appear with their keys only, so each relationship that crosses areas is still shown.

### Geography

```mermaid
erDiagram
    provinces {
        tinyint province_id PK
        varchar name UK
        varchar region
        smallint capital_municipality_id FK
        text description
    }
    districts {
        tinyint district_id PK
        tinyint province_id FK
        tinyint district_no
        varchar name
        varchar description
    }
    municipalities {
        smallint municipality_id PK
        tinyint district_id FK
        varchar name UK
        varchar slug UK
        enum lgu_type
        varchar tagline
        text description
        decimal land_area_km2
        tinyint income_class
        smallint barangay_count
        char zip_code UK
        decimal lat
        decimal lng
        varchar image
        datetime created_at
        datetime updated_at
    }
    municipality_populations {
        smallint municipality_id PK, FK
        smallint census_year PK
        int population
        varchar source
    }
    delicacies {
        smallint delicacy_id PK
        smallint municipality_id FK
        varchar slug UK
        varchar name
    }
    festivals {
        smallint festival_id PK
        smallint municipality_id FK
        smallint featured_delicacy_id FK
        varchar slug UK
        varchar name
    }
    tourist_spots {
        smallint spot_id PK
        smallint municipality_id FK
        tinyint category_id FK
        varchar slug UK
        varchar name
    }
    tours {
        smallint tour_id PK
        smallint municipality_id FK
        tinyint badge_id FK
        varchar slug UK
        varchar name
    }
    delicacies }o--|| municipalities : "municipality_id"
    districts }o--|| provinces : "province_id"
    festivals }o--|| municipalities : "municipality_id"
    municipalities }o--|| districts : "district_id"
    municipality_populations }o--|| municipalities : "municipality_id"
    provinces }o--o| municipalities : "capital_municipality_id"
    tourist_spots }o--|| municipalities : "municipality_id"
    tours }o--|| municipalities : "municipality_id"
```

### Catalog

```mermaid
erDiagram
    categories {
        tinyint category_id PK
        varchar name UK
        varchar slug UK
        varchar icon
        varchar description
    }
    tourist_spots {
        smallint spot_id PK
        smallint municipality_id FK
        tinyint category_id FK
        varchar slug UK
        varchar name
        varchar spot_type
        varchar short_desc
        text description
        varchar image
        varchar address_line
        decimal lat
        decimal lng
        tinyint is_open_24h
        time opening_time
        time closing_time
        varchar schedule_note
        smallint year_established
        varchar best_time_to_visit
        varchar contact_phone
        varchar website
        tinyint is_active
        datetime created_at
        datetime updated_at
    }
    spot_fees {
        int fee_id PK
        smallint spot_id FK
        varchar fee_label
        decimal amount_min
        decimal amount_max
        varchar note
    }
    spot_images {
        int image_id PK
        smallint spot_id FK
        varchar image_url
        varchar caption
        tinyint sort_order
    }
    spot_tips {
        int tip_id PK
        smallint spot_id FK
        varchar tip
        tinyint sort_order
    }
    activities {
        smallint activity_id PK
        varchar name UK
        varchar slug UK
    }
    spot_activities {
        smallint spot_id PK, FK
        smallint activity_id PK, FK
    }
    delicacies {
        smallint delicacy_id PK
        smallint municipality_id FK
        varchar slug UK
        varchar name
        varchar delicacy_type
        varchar short_desc
        text description
        varchar image
        varchar price_note
        varchar where_to_buy
        datetime created_at
        datetime updated_at
    }
    festivals {
        smallint festival_id PK
        smallint municipality_id FK
        smallint featured_delicacy_id FK
        varchar slug UK
        varchar name
        varchar short_desc
        text description
        varchar image
        tinyint month_start
        tinyint month_end
        tinyint fixed_day
        varchar schedule_note
    }
    festival_activities {
        smallint festival_id PK, FK
        smallint activity_id PK, FK
    }
    municipalities {
        smallint municipality_id PK
        tinyint district_id FK
        varchar name UK
        varchar slug UK
        char zip_code UK
    }
    reviews {
        int review_id PK
        int user_id FK
        smallint spot_id FK
    }
    saved_spots {
        int user_id PK, FK
        smallint spot_id PK, FK
    }
    tour_spots {
        smallint tour_id PK, FK
        smallint spot_id PK, FK
    }
    delicacies }o--|| municipalities : "municipality_id"
    festivals }o--o| delicacies : "featured_delicacy_id"
    festivals }o--|| municipalities : "municipality_id"
    festival_activities }o--|| activities : "activity_id"
    festival_activities }o--|| festivals : "festival_id"
    reviews }o--|| tourist_spots : "spot_id"
    saved_spots }o--|| tourist_spots : "spot_id"
    spot_activities }o--|| activities : "activity_id"
    spot_activities }o--|| tourist_spots : "spot_id"
    spot_fees }o--|| tourist_spots : "spot_id"
    spot_images }o--|| tourist_spots : "spot_id"
    spot_tips }o--|| tourist_spots : "spot_id"
    tourist_spots }o--|| categories : "category_id"
    tourist_spots }o--|| municipalities : "municipality_id"
    tour_spots }o--|| tourist_spots : "spot_id"
```

### Users & engagement

```mermaid
erDiagram
    users {
        int user_id PK
        varchar email UK
        varchar password_hash
        varchar first_name
        varchar last_name
        varchar phone
        varchar city
        text bio
        varchar avatar_url
        tinyint is_active
        datetime last_login_at
        datetime created_at
        datetime updated_at
    }
    reviews {
        int review_id PK
        int user_id FK
        smallint spot_id FK
        tinyint rating
        text body
        varchar photo_url
        datetime created_at
        datetime updated_at
    }
    saved_spots {
        int user_id PK, FK
        smallint spot_id PK, FK
        datetime saved_at
    }
    bookings {
        int booking_id PK
        char reference UK
        int user_id FK
        smallint tour_id FK
        tinyint slot_id FK
        varchar promo_code FK
    }
    contact_messages {
        int message_id PK
        int user_id FK
    }
    tourist_spots {
        smallint spot_id PK
        smallint municipality_id FK
        tinyint category_id FK
        varchar slug UK
        varchar name
    }
    bookings }o--o| users : "user_id"
    contact_messages }o--o| users : "user_id"
    reviews }o--|| tourist_spots : "spot_id"
    reviews }o--|| users : "user_id"
    saved_spots }o--|| tourist_spots : "spot_id"
    saved_spots }o--|| users : "user_id"
```

### Tours & bookings

```mermaid
erDiagram
    tour_badges {
        tinyint badge_id PK
        varchar label UK
        char color_hex
    }
    tours {
        smallint tour_id PK
        smallint municipality_id FK
        tinyint badge_id FK
        varchar slug UK
        varchar name
        decimal duration_hours_min
        decimal duration_hours_max
        decimal price_per_guest
        smallint max_guests_per_slot
        varchar image
        varchar meeting_point
        tinyint is_active
        datetime created_at
    }
    tour_spots {
        smallint tour_id PK, FK
        smallint spot_id PK, FK
        tinyint stop_order
    }
    tour_inclusions {
        int inclusion_id PK
        smallint tour_id FK
        varchar item
        tinyint sort_order
    }
    time_slots {
        tinyint slot_id PK
        time start_time UK
        varchar label
        varchar icon
    }
    addons {
        tinyint addon_id PK
        varchar code UK
        varchar name
        varchar description
        decimal price
        tinyint is_active
    }
    promos {
        varchar code PK
        enum discount_type
        decimal value
        varchar label
        tinyint is_active
        datetime starts_at
        datetime expires_at
    }
    bookings {
        int booking_id PK
        char reference UK
        int user_id FK
        smallint tour_id FK
        tinyint slot_id FK
        date tour_date
        tinyint adults
        tinyint children
        tinyint infants
        decimal unit_price
        varchar promo_code FK
        decimal discount
        decimal total
        enum status
        varchar contact_name
        varchar contact_email
        varchar contact_phone
        text special_requests
        datetime booked_at
        datetime cancelled_at
    }
    booking_addons {
        int booking_id PK, FK
        tinyint addon_id PK, FK
        decimal price_charged
    }
    users {
        int user_id PK
        varchar email UK
    }
    municipalities {
        smallint municipality_id PK
        tinyint district_id FK
        varchar name UK
        varchar slug UK
        char zip_code UK
    }
    tourist_spots {
        smallint spot_id PK
        smallint municipality_id FK
        tinyint category_id FK
        varchar slug UK
        varchar name
    }
    bookings }o--o| promos : "promo_code"
    bookings }o--|| time_slots : "slot_id"
    bookings }o--|| tours : "tour_id"
    bookings }o--o| users : "user_id"
    booking_addons }o--|| addons : "addon_id"
    booking_addons }o--|| bookings : "booking_id"
    tours }o--o| tour_badges : "badge_id"
    tours }o--|| municipalities : "municipality_id"
    tour_inclusions }o--|| tours : "tour_id"
    tour_spots }o--|| tourist_spots : "spot_id"
    tour_spots }o--|| tours : "tour_id"
```

### Other

```mermaid
erDiagram
    contact_messages {
        int message_id PK
        int user_id FK
        varchar first_name
        varchar last_name
        varchar email
        varchar subject
        text message
        varchar ip_address
        tinyint is_read
        datetime submitted_at
    }
    audit_log {
        bigint audit_id PK
        varchar table_name
        varchar record_id
        enum action
        int app_user_id
        varchar db_user
        longtext old_values
        longtext new_values
        datetime changed_at
    }
    login_attempts {
        bigint attempt_id PK
        varchar email
        varchar ip_address
        tinyint succeeded
        datetime attempted_at
    }
    users {
        int user_id PK
        varchar email UK
    }
    contact_messages }o--o| users : "user_id"
```
