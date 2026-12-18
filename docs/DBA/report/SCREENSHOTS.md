# User Interface Screenshots

> Captured on 2026-12-14 from the running app (`http://localhost/tara-pangasinan/`) and phpMyAdmin on the freshly built database, in headless Microsoft Edge at 1366 px wide (one view at 390 px for mobile). Every page loaded with no console errors. The logged-in pages use the seeded demo account. Places, towns, figures, ratings, prices and bookings come from the database through the API. Fixed page text, such as the home page's "Discover" cards, is static.

## 1. Landing page

![Landing page](../screenshots/10-landing.png)

`index.html`, the first page. Its four figures (14 destinations, 4.3★ average rating, 3 categories) are computed from `api/spots/list.php`; the rating is the review-weighted average of `v_spot_cards`, the same 4.30 as `AVG(rating)` over the 40 seeded reviews.

## 2. Home

![Home page](../screenshots/01-home.png)

The home page (top part). The "Explore by District" cards come from `api/locations/districts.php`. The "Discover Pangasinan" cards below them are fixed page content that link to the spots; further down, the category cards and the featured banner's rating come from `api/spots/list.php` (`v_spot_cards`).

## 3. Towns (municipality-first navigation)

![Towns and cities page](../screenshots/02-towns.png)

The entry point of the Province → District → Municipality hierarchy. The header totals (48 towns and cities, 6 districts, 3,188,540 people, 1,364 barangays, 14 spots) and each district's line (town count, 2024 population, spot count) are aggregates computed from the database (`v_district_summary`, `v_municipality_directory`). None of them are stored. Each card shows the town's 2024 census population, barangays, and how many spots, delicacies and festivals it has.

## 4. A town: Bolinao

![Bolinao municipality page](../screenshots/03-town-bolinao.png)

`municipality.html?slug=bolinao`. Breadcrumb Pangasinan › 1st District › Bolinao. The fact cards come from `municipalities` and `municipality_populations`; density is computed. Below them are the town's spots, empty-state cards for delicacies and festivals (Bolinao has none yet), things to do (`v_municipality_activities`) and the tours that start there.

## 5. A spot: Patar Beach

![Patar Beach details page](../screenshots/04-spot-patar-beach.png)

`details.html?id=patar-beach`. The rating (4.5 from 4 reviews) is derived from `reviews` by `v_spot_cards`, not stored. The fee comes from `spot_fees` and the activities from `spot_activities`. "Nearby Destinations" lists distances computed by `sp_nearby_spots` / `fn_distance_km`.

## 6. Explore

![Explore page with filters](../screenshots/05-explore.png)

All 14 spots from `api/spots/list.php`. The category chips and the district and town lists are built from that data, so they offer only categories and places that have spots.

## 7. Map

![Map page](../screenshots/11-map.png)

`map.html`: every spot from `api/spots/list.php` on an OpenStreetMap base map. The category chips are built from the spots, so each one shows at least one place.

## 8. Mobile layout

![Towns page at 390 px](../screenshots/06-towns-mobile.png)

The Towns page at phone width (top of the page).

## 9. Booking a tour

![Plan page, schedule step](../screenshots/07-plan-patar-beach.png)

`plan.html?tour=patar-beach`, signed in. The time slots come from `time_slots` and the price from `tours.price_per_guest`. The server recomputes the total when the booking is submitted, checks capacity under `SELECT … FOR UPDATE`, and stores the unit price as a snapshot.

## 10. Saved spots

![Saved destinations](../screenshots/08-saved.png)

The signed-in user's list from `saved_spots` (a many-to-many junction), read through the API, not from browser storage.

## 11. Account and booking history

![Profile page with booking history](../screenshots/09-profile-bookings.png)

Booking history from `v_booking_details`, with status (`upcoming`, `completed`) driven by the booking state machine. Cancel calls `sp_cancel_booking`, which checks ownership and status in the database.

## 12. Catalog management in phpMyAdmin

![tourist_spots browsed in phpMyAdmin](../screenshots/12-phpmyadmin-browse.png)

The instructor accepted managing the catalog in the DBMS instead of building an admin screen. Here `tourist_spots` is browsed in phpMyAdmin (XAMPP, MariaDB on port 3307); Edit, Copy and Delete act on the table directly, and the same foreign-key, CHECK and trigger rules apply as for the app. The screenshot uses the local install's `root` connection; the account meant for this work is `tara_admin` ([04-SECURITY.md](../04-SECURITY.md)).

## 13. Table structure in phpMyAdmin

![tourist_spots structure in phpMyAdmin](../screenshots/13-phpmyadmin-structure.png)

The Structure tab of `tourist_spots`: column types, NULL rules, defaults and the column comments from `sql/01_schema.sql`, with the indexes at the bottom (the primary key, the unique slug, the composite `idx_tourist_spots_municipality_category`, the category index and the FULLTEXT index used for search).
