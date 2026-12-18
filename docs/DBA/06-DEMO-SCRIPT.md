# 06 — Demo Script

Run-sheet for the live presentation on **Shouma's laptop** (about 20–25 minutes). Each step says what to do, what the panel should see, and which DBA concept it shows. Updated 2026-12-18 for the district and town redesign, the 19 added spots, delicacies and festivals, the "Did you know?" facts, and the phpMyAdmin test sheet ([07-TEST-SHEET.md](07-TEST-SHEET.md)); later the same day for photos on every town and item and the extra security rules. Before the day, work through the full checklist in [08-TEST-CHECKLIST.md](08-TEST-CHECKLIST.md); for the panel's questions, read [09-DB-REVIEW.md](09-DB-REVIEW.md).

**Contents:** [Who presents what](#who-presents-what) · [Tonight](#tonight-the-day-before) · [Morning of](#morning-of-the-presentation) · [1 App](#1-the-app-on-the-database--6-min) · [2 phpMyAdmin + test sheet](#2-phpmyadmin-crud-and-the-rules-with-the-test-sheet--6-min) · [3 Query pack](#3-the-query-pack--3-min) · [4 Security](#4-security--3-min) · [5 Locking](#5-two-session-lock-demo--2-min) · [6 Backup](#6-backup--restore--verify--2-min) · [Questions](#7-questions-the-panel-may-ask) · [If something goes wrong](#8-if-something-goes-wrong) · [After](#after-the-demo)

---

## Who presents what

A suggested split by role; agree on it at the rehearsal.

| Part | Suggested presenter | Why |
|---|---|---|
| Opening: what the project is, the v1 → v2 story (report §1, §5) | Guarin (Documentation Lead) | Owns the report and the normalization write-up |
| 1. The app on the database | Bacolor (Frontend Lead) or Caole (UI/UX) | The pages they built |
| 2. phpMyAdmin + test sheet, 3. Query pack | Soriano (Backend Lead) | Database, constraints, queries |
| 4. Security, 5. Locking, 6. Backup | Soriano, or whoever rehearses it best | Accounts, transactions, recovery |
| Questions | Everyone; Shouma for database questions | See section 7 for prepared answers |

---

## Tonight (the day before)

- [ ] **Start XAMPP:** open the XAMPP Control Panel, click **Start** for Apache and MySQL, and wait until both stay green.
- [ ] **Rebuild and check** (PowerShell in the project folder `C:\Users\Shouma\Desktop\Shouma\htdocs\tara-pangasinan`):
  ```powershell
  powershell -ExecutionPolicy Bypass -File scripts\build-db.ps1 -Force
  ```
  Last line must be `77 checks: 77 PASS, 0 FAIL`.
- [ ] **Hard-refresh the browser** once with **Ctrl+F5** on the home page, so it loads today's files.
- [ ] **phpMyAdmin logins:** open `http://localhost/phpmyadmin`, choose the server **tara_pangasinan (tara_admin)**, log in as `tara_admin` / `CHANGE_ME_admin`. Log out, then log in once as `tara_report` / `CHANGE_ME_report` (needed for test T15).
- [ ] **Offline test:** turn Wi-Fi off and open the app. Every page should work; the three maps show *Map tiles need an internet connection*. Then try a phone hotspot so the tiles load.
- [ ] **Rehearse** sections 1–6 once as a team, then rebuild (first command above) so the data is clean again.
- [ ] **Report file:** get the Word/PDF of `FINAL-REPORT.md` from James (it's git-ignored, only on his PC). Its screenshots still show the old district cards; say so if asked, the data and queries are what's graded.
- [ ] **Read section 7** (prepared answers), [04-SECURITY.md](04-SECURITY.md) and report section 5 (normalization).
- [ ] **Before closing the laptop: click Stop for MySQL and Apache in XAMPP.** An unclean stop is what corrupted MariaDB's system tables on 2026-12-18 (section 8).

## Morning of the presentation

```powershell
powershell -ExecutionPolicy Bypass -File scripts\build-db.ps1 -Force          # expect 77 checks: 77 PASS
powershell -ExecutionPolicy Bypass -File scripts\backup-db.ps1 -Label before-demo
```

Open and arrange, in this order:

1. Browser tab 1: `http://localhost/tara-pangasinan/` (logged out).
2. Browser tab 2: `http://localhost/phpmyadmin`, server **tara_pangasinan (tara_admin)**, logged in as `tara_admin` / `CHANGE_ME_admin`. If asked about the password: it's the documented placeholder from `sql/09_security.sql`, kept for a local demo ([04-SECURITY.md](04-SECURITY.md#passwords-of-the-accounts)).
3. [07-TEST-SHEET.md](07-TEST-SHEET.md) open in an editor, to copy cases from (the SQL is also in `sql/tests/try_it.sql`).
4. [03-QUERY-PACK.md](03-QUERY-PACK.md) open for section 3.
5. Two PowerShell windows for section 5, each with the client ready:
   ```powershell
   C:\xampp\mysql\bin\mysql.exe --default-character-set=utf8mb4 -u root tara_pangasinan
   ```

Demo account: `demo@panel.test` / `panelpass1`.

---

## 1. The app on the database (≈ 6 min)

| Do | Show | Concept |
|---|---|---|
| **Home**, scroll to **Explore by District** | Six photo cards, one per district, each naming its main towns and only the content it has | `v_district_summary` (aggregates per district) |
| Wait a few seconds | A **Did you know?** card slides in at the bottom left, e.g. which town has the most barangays. Click **Another fact** once | Every fact is worked out from the census rows in the database, not typed in: the province total is a `SUM()` over 48 towns, never stored |
| Click the **3rd District** card | Towns page filtered to the 3rd District: photo banner with towns, people, barangays and spots, then the 6 town cards | Province → District → Municipality hierarchy; `v_municipality_directory` |
| Open **Calasiao** | Town facts (population, area, density, barangays, income class, ZIP) and its spot, delicacy (Puto Calasiao) and festival | One town, three kinds of content, each row with a `municipality_id` foreign key |
| Open **Calasiao Church** | Breadcrumb *Pangasinan › 3rd District › Calasiao › Calasiao Church*; "Entrance fee: Not listed"; **Browse Tours** (no tour stops here yet) | One of the 19 items added on 2026-12-18 from `content_candidates.csv`, each with a source page; unknown facts stay `NULL` instead of being invented |
| Back to **Towns**, pick **6th District**, open **Umingan** | One line: nothing is listed for Umingan yet, then *Spots to see in the 6th District* | A town with no content still has its census facts; the page falls back to its district's spots |
| **Towns → 1st District → Bolinao → Patar Beach** | Breadcrumb; rating; "Nearby" spots with distances | Joins up the hierarchy; the rating is computed by `v_spot_cards`, never stored; `sp_nearby_spots` + `fn_distance_km` |
| Log in as the demo user. On Patar Beach, submit the review form | *You have already reviewed this spot.* | One review per user per spot: `uq_reviews_user_spot` (`UNIQUE`, error 1062 → HTTP 409). Section 2 shows the raw error |
| Breadcrumb → **Bolinao** → **Bolinao Falls**, write a review (rating + at least 10 characters) | Review appears; average and count update | `INSERT` with `CHECK (rating BETWEEN 1 AND 5)` and the length check |
| Save the spot (heart), open **Saved** | It is listed | Junction table `saved_spots` |
| **Plan** → book *Patar Beach Sunset Experience*, tomorrow or later, any slot, an add-on, promo `TARA10` | Booking reference and total | One transaction: tour row locked `FOR UPDATE`, capacity summed, prices snapshotted, total recomputed on the server |
| **Profile → Bookings** → cancel it | Status *cancelled* | `sp_cancel_booking` checks ownership and state; the status trigger sets `cancelled_at`; the audit trigger records it |

Every town, spot, delicacy and festival has a free-licensed photo (credits in `CREDITS.md` and on the About page). Where no free photo of the item itself exists, the closest one is used and marked **Stand-in** in `CREDITS.md`: Binungey shows lemang (the same bamboo rice dish), Mangaldan Pindang, Kankanen, the Galila and Begnas festivals show related scenes.

## 2. phpMyAdmin: CRUD and the rules, with the test sheet (≈ 6 min)

Show the structure first, then run test cases from [07-TEST-SHEET.md](07-TEST-SHEET.md): in phpMyAdmin click **tara_pangasinan → SQL**, paste one case, press **Go**, and compare with the real output in the sheet. Cases that change data end in `ROLLBACK`, so nothing is kept.

**Structure (no SQL needed):**

| Do | Show | Concept |
|---|---|---|
| Open `provinces`, `districts`, `municipalities` | 1 → 6 → 48 rows; `municipalities` has `district_id` but **no** `province_id` | 3NF: the province is reached through the district |
| Open `municipality_populations` | 3 rows per town (2015, 2020, 2024) | 1NF: a census table instead of `population_2015/2020/2024` columns |
| Open `audit_log` | Rows from section 1: the Bolinao Falls review, the booking and its cancellation, with `app_user_id`, `db_user = tara_app@localhost` and before/after JSON | Audit triggers: the app wrote them but cannot read them |

**Test cases (pick what time allows; the bold ones first):**

| Case | What happens | Concept |
|---|---|---|
| **T03** Read | Calasiao Church → Calasiao → 3rd District → Pangasinan, one row | 4-table `INNER JOIN` along the foreign keys |
| **T04** Read | 6 rows: towns, people, spots, delicacies, festivals per district | `GROUP BY` over a view |
| **T02** Create | A test spot with a fee and an activity appears in `v_spot_cards`, then rolls back | Multi-table `INSERT` in one transaction |
| T01 Create | A test festival appears in the calendar view as "May" | `INSERT` + view |
| **T05** Update | Calasiao Church gets opening hours, 1 row changed | `UPDATE … WHERE`; CHECK on closing > opening |
| T06 Update | A new review moves Calasiao Church from no rating to 5.00 | Derived data computed by a view, never stored |
| **T07** Delete | Mount Balungao's photo and 3 activities disappear with it | `ON DELETE CASCADE` |
| **T08** Delete refused | `#1451` deleting Bolinao; MariaDB names the first foreign key it checks, `fk_delicacies_municipality` | `ON DELETE RESTRICT` |
| **T09** CHECK | `#4025` rating 6 | `CHECK` constraint |
| **T10** UNIQUE | `#1062 Duplicate entry '1-7'` (user 1 = demo user, spot 7 = Patar Beach) | `UNIQUE (user_id, spot_id)` |
| T11 Foreign key | `#1452` spot in town 9999 | A child row needs its parent |
| **T12** Trigger | `#1644 Tours must be booked at least one day in advance.` | `BEFORE INSERT` trigger (a CHECK can't use `CURDATE()`) |
| **T13** Procedure | Booking TPGE4F5G6 becomes *cancelled*; `audit_log` shows upcoming → cancelled | `sp_cancel_booking` + two triggers |
| T14 Procedure | 3 spots within 30 km of Dagupan Cathedral, nearest first | `sp_nearby_spots` + Haversine function |
| **T15** Security | Log out, log in as `tara_report` / `CHANGE_ME_report`: names work, `email` gives `#1143` | Column-level privileges |

Also, by hand in the grid (no SQL): edit Bolinao, set `income_class` to `9` → `#4025 - CONSTRAINT chk_municipalities_income failed`. Edit its `tagline`, save, then set it back: catalog CRUD is an admin job, not the app's.

## 3. The query pack (≈ 3 min)

```powershell
powershell -ExecutionPolicy Bypass -File scripts\run-queries.ps1 -Force
```

Expected: `100 queries: 100 PASS, 0 FAIL`. The script rebuilds the database, runs all 100 queries and compares each result with its expectation. Explain a few from [03-QUERY-PACK.md](03-QUERY-PACK.md):

- **Q18**: breadcrumb join, spot → municipality → district → province.
- **Q19**: `LEFT JOIN … IS NULL`: the 30 towns that have no tourist spot yet.
- **Q26**: counts per district (`GROUP BY`, `LEFT JOIN`): 48 towns, 25 spots, 8 delicacies, 10 festivals.
- **Q45**: `LAG()` window function: towns whose population fell between censuses.
- **Q47**: CTE + `RANK()`: top-rated spot in each district.
- **Q72**: atomicity: one failed statement and the whole unit is rolled back.
- **Q92 / Q93**: `EXPLAIN` of `LIKE '%…%'` (full scan) versus `FULLTEXT`.

The pack rebuilds the database, so section 1–2 changes are gone afterwards. That's intended.

## 4. Security (≈ 3 min)

```powershell
powershell -ExecutionPolicy Bypass -File scripts\test-security.ps1
```

Expected: 25 lines ending in `PASS`. Point at:

- `tara_app: delete catalog row -> expect 1142`: the web app cannot change the catalog.
- `tara_app: read audit_log -> expect 1142`: nor read or tamper with the audit trail.
- `tara_report: read users.password_hash -> expect 1143`: column-level privilege (T15 showed the same in phpMyAdmin).
- `tara_admin: create another database -> expect 1044`: admin of one database, not the server.

Optionally show the web side in the browser: `…/tara-pangasinan/config/database.php` and `…/sql/09_security.sql` answer **403**, `…/.git/config` answers **404** (the repository is not served).

Then **Q84** (audit trail of a cancellation) and **Q85** (a password change is audited as `"password_changed": true`, never the hash) in [03-QUERY-PACK.md](03-QUERY-PACK.md). Details: [04-SECURITY.md](04-SECURITY.md).

## 5. Two-session lock demo (≈ 2 min)

In the two PowerShell windows (session **A** left, session **B** right):

| Step | Session A | Session B | What happens |
|---|---|---|---|
| 1 | `START TRANSACTION;`<br>`SELECT slug, max_guests_per_slot FROM tours WHERE slug = 'tondol-beach' FOR UPDATE;` | | A holds a row lock on the tour (as the booking API does). |
| 2 | | `SELECT slug, max_guests_per_slot FROM tours WHERE slug = 'tondol-beach';` | Returns at once: plain reads are not blocked (MVCC snapshot). |
| 3 | | `SET SESSION innodb_lock_wait_timeout = 5;`<br>`SELECT slug FROM tours WHERE slug = 'tondol-beach' FOR UPDATE;` | B **waits**. Leave it 5 s: `ERROR 1205 Lock wait timeout exceeded`. |
| 4 | | Run the `FOR UPDATE` again, then within 5 s switch to A | B waits again… |
| 5 | `COMMIT;` | | …and B gets the row the moment A commits. |

This is why two people booking the last seats of a slot cannot both succeed. The automated version (12 parallel bookings, exactly 30 of 30 seats sold) and the experiment without the lock (35–40 seats sold) are in [05-BACKUP-RECOVERY.md §5](05-BACKUP-RECOVERY.md#5-concurrency-check). The scripted version is **Q74**.

## 6. Backup → restore → verify (≈ 2 min)

```powershell
powershell -ExecutionPolicy Bypass -File scripts\backup-db.ps1
powershell -ExecutionPolicy Bypass -File scripts\restore-db.ps1 -Force
```

Expected: the restore into `tara_pangasinan_restore` ends with `82 checks: 82 PASS, 0 FAIL`: all 29 tables match the backup's row counts and checksums, and `verify.sql` + `behavior.sql` pass on the copy. Mention the UTF-16 lesson (`₱` → `Γé▒`) from [05-BACKUP-RECOVERY.md §4](05-BACKUP-RECOVERY.md#4-the-utf-16-lesson).

---

## 7. Questions the panel may ask

| Question | Answer |
|---|---|
| Is it really 3NF? | Yes, all 29 tables. Every table has a primary key and single values (1NF); the 6 tables with a two-column key have no column that depends on only part of it (2NF); no non-key column decides another (3NF). Report §5 walks v1's `hundred-islands` record from UNF to 3NF. |
| In `municipality_populations`, every 2015 row has the same `source`. Isn't that a 2NF problem? | `source` records where *each number* was read. The 2024 figures were read from 48 different town pages, and a corrected figure for one town would cite its own source, so the census year doesn't decide it. If you want it strict, it moves to a `censuses(census_year, source)` table with no change to the numbers. |
| Bookings store the price and total. Isn't that duplication? | A booking is a receipt: if a tour's price changes next month, past bookings must still show what was charged. `verify.sql` checks every total against the price rule (report §5, "justified exceptions"). |
| Why is the rating not a column? | v1 stored ratings, and they drifted from the reviews (4,948 "reviews" with 3 real rows). Now `v_spot_cards` computes `AVG()` and `COUNT()` from `reviews` on every request (test T06). |
| Why no admin page? | The instructor said the DBMS is enough. An admin page would need a database account that can change the catalog, which would weaken the least-privilege design: the app's account `tara_app` can't. Catalog CRUD is done in phpMyAdmin as `tara_admin` (section 2). |
| Where does the data come from? | `docs/DBA/data/`: PSA census figures via PhilAtlas and each town's Wikipedia page, with every source listed. The 19 items added on 2026-12-18 each cite their source page in `sql/03b_seed_catalog_added.sql`. Nothing is invented: unknown hours, fees and coordinates stay `NULL`. |
| Are all the photos of the real places? | All 48 town photos and most item photos are. Five items had no free photo at all, so they show the closest free photo, marked **Stand-in** in `CREDITS.md` with what it really shows. Every photo is free-licensed and credited. |
| Deleting Bolinao fails on the *delicacies* key, not the spots key. Why? | `ON DELETE RESTRICT` on every content table; Bolinao has spots, a delicacy (Binungey) and tours. MariaDB reports the first foreign key it checks; any of them blocks the delete. |
| Why is `users.city` not a foreign key? | It's free profile text and users can live outside Pangasinan; a foreign key to the 48 towns would reject valid input. |
| Isn't the JSON in `audit_log` a 1NF violation? | A log keeps a copy of the row as it was, a document rather than a fact to query by column. It's checked with `JSON_VALID`, written only by triggers, and has no foreign key so history survives deletes. |
| How secure is it outside this laptop? | Each account is `@localhost` only and each has only what it needs. For a real deployment we would set the placeholder passwords, bind MariaDB to 127.0.0.1 and serve over HTTPS ([09-DB-REVIEW.md §7](09-DB-REVIEW.md#7-weak-spots-and-what-to-say)). |
| Is the ERD in the report? | Yes, report §4 (and `docs/DBA/ERD.md`): 29 tables and 32 relationships, generated from the live schema. |
| How do you know the expected results are right? | They're never typed by hand: `run-queries.ps1` runs each query and checks its row count and errors; the test sheet is generated by `scripts/build-test-sheet.php` from real runs. |

## 8. If something goes wrong

| Problem | Fix |
|---|---|
| Maps show *Map tiles need an internet connection* | No signal: use the phone hotspot, or carry on; everything else works offline. |
| A page looks like the old design | Press **Ctrl+F5** (the browser kept old files). |
| Every page says *Database connection failed* | Run `build-db.ps1 -Force` again; it re-applies the app account's password from `config/database.php`. |
| *Too many failed attempts* at login | 5 wrong passwords in 15 minutes for that e-mail. Rebuild the database (it clears `login_attempts`). |
| A script says *running scripts is disabled* | Start it exactly as shown, with `powershell -ExecutionPolicy Bypass -File …`. |
| MySQL turns green in XAMPP, then stops by itself | The data was damaged by an unclean stop (happened on 2026-12-18). First copy `C:\xampp\mysql\data` to a backup folder. Then follow [05-BACKUP-RECOVERY.md](05-BACKUP-RECOVERY.md) (repair the `mysql` system tables, then rebuild). XAMPP's own log on this laptop doesn't show crash messages; running `C:\xampp\mysql\bin\mysqld.exe --defaults-file=C:\xampp\mysql\bin\my.ini --console` shows the real error. |
| The build prints `ok` but the checks fail | Trust the last line (`77 checks: … PASS`), not the `ok` lines: errors inside a SQL file don't always stop the client. |

## After the demo

```powershell
powershell -ExecutionPolicy Bypass -File scripts\build-db.ps1 -Force
```

Returns everything to the seeded state (removes the demo review, booking and audit rows). Uploaded review photos stay in `assets/images/reviews/`; delete any the demo added. **Then click Stop for MySQL and Apache in XAMPP before shutting the laptop down.**
