# 09 — Database Review and Study Guide

A review of the Tara Pangasinan database as it stands on 2026-12-18, written for the presenters. It sums up what the database does, how each Database Administration topic shows up in it, where it is weak and what to say about that, and the numbers to know by heart. Each section links to the detailed document.

**Contents:** [1 Verdict](#1-verdict-against-the-rubric) · [2 Numbers to know](#2-numbers-to-know) · [3 Design](#3-design-the-schema-and-normalization) · [4 Integrity](#4-integrity-the-database-enforces-the-rules) · [5 Objects](#5-views-routines-triggers-indexes) · [6 Admin](#6-administration-security-transactions-backup) · [7 Weak spots](#7-weak-spots-and-what-to-say) · [8 Glossary](#8-dba-terms-with-our-own-examples)

---

## 1. Verdict against the rubric

| Criterion (weight) | State | Evidence |
|---|---|---|
| **Correctness (30%)** | Strong. Every expected result is real output, checked by scripts, not typed by hand | `build-db` 77/77, `run-queries` 100/100, `test-api` 124/124, `restore-db` 82/82, test sheet 15/15 (all re-run 2026-12-18) |
| **Requirements (30%)** | Met: CRUD, joins, aggregates, subqueries, views, procedures, triggers, transactions, security, backup | [03-QUERY-PACK.md](03-QUERY-PACK.md) (100 queries, 10 topics), [07-TEST-SHEET.md](07-TEST-SHEET.md) |
| **UI (20%)** | Working app on the live database; every town, spot, delicacy and festival now has a photo | [08-TEST-CHECKLIST.md](08-TEST-CHECKLIST.md) §B. The report's **screenshots are out of date** (taken before the redesign): retake them |
| **DB design (20%)** | 3NF across 29 tables, with two documented snapshot exceptions | [01-NORMALIZATION.md](01-NORMALIZATION.md), [ERD.md](ERD.md), [02-DATA-DICTIONARY.md](02-DATA-DICTIONARY.md) |

Required documents: Title Page, Background, ERD, Data Dictionary, Queries and UI Screenshots are all in `FINAL-REPORT.md`. Only the screenshots need refreshing.

---

## 2. Numbers to know

| | |
|---|---|
| DBMS | MariaDB 10.4.32 (XAMPP), InnoDB, `utf8mb4_unicode_ci` throughout |
| Tables / columns | **29** tables, 215 columns (v1 had 14 tables) |
| Hierarchy | 1 province → **6** districts → **48** towns and cities → 25 spots, 8 delicacies, 10 festivals, 24 tours |
| Census | 144 rows (48 towns × 2015, 2020, 2024); province 2024 total **3,188,540**, 1,364 barangays, 5,450.59 km² |
| Foreign keys | **32**: 13 `CASCADE`, 13 `RESTRICT`, 6 `SET NULL` |
| CHECK constraints | **62** (v1 had 1) |
| UNIQUE keys | 23 besides the primary keys |
| Indexes | 81 in all, including 1 `FULLTEXT` |
| Views | **8** (`v_spot_cards`, `v_district_summary`, `v_municipality_directory`, …) |
| Routines | 1 function (`fn_distance_km`) + 3 procedures (`sp_nearby_spots`, `sp_cancel_booking`, `sp_sales_report`) |
| Triggers | **12**: 3 rule triggers + 9 audit triggers |
| Accounts | `tara_app` (web app), `tara_report` (read-only), `tara_admin` (content manager), each through its own role |
| Queries | 100 in the query pack, 15 in the test sheet |

---

## 3. Design: the schema and normalization

**Shape.** Four groups of tables:

- **Geography:** `provinces`, `districts`, `municipalities`, `municipality_populations`.
- **Catalog:** `tourist_spots` and its fees, images, tips and activities; `delicacies`; `festivals`; `categories`; `activities`.
- **Tours:** `tours`, `tour_spots`, `tour_inclusions`, `tour_badges`, `time_slots`, `addons`, `promos`.
- **Users and activity:** `users`, `reviews`, `saved_spots`, `bookings`, `booking_addons`, `contact_messages`, `login_attempts`, `audit_log`.

**Keys.** Every table has an integer surrogate primary key (`<entity>_id`). Things that appear in URLs also have a `slug` as a `UNIQUE` candidate key (`hundred-islands`). Junction tables (`saved_spots`, `spot_activities`, `tour_spots`, …) use a composite primary key.

**Normalization, in one sentence each** (full walk in [01-NORMALIZATION.md](01-NORMALIZATION.md)):

- **1NF**, atomic values and no repeating groups. v1 kept tour inclusions as a JSON array in a text column and prices as `"₱200 Adults / ₱100 Children"`. v2 moves inclusions to `tour_inclusions` (one row each) and fees to `spot_fees` (one row per fee). Census years are rows in `municipality_populations`, not columns `population_2015/2020/2024`.
- **2NF**, no partial dependency on part of a composite key. In `saved_spots(user_id, spot_id, saved_at)`, `saved_at` depends on the pair, not on either column alone. An add-on's name lives in `addons`, never in `booking_addons`.
- **3NF**, no non-key column depending on another non-key column. A town stores `district_id` only, and the province is reached through the district (no `province_id` on towns). v1's `badge → badge_color` moved to its own table. Ratings are not stored at all: `v_spot_cards` computes them from `reviews`.

**Justified exceptions** (say these before the panel finds them):

- `bookings.unit_price`, `bookings.total` and `booking_addons.price_charged` copy prices. A booking is a receipt, and it must keep what was charged even if the tour's price changes later. `verify.sql` checks every total against the price rule.
- `audit_log.old_data/new_data` hold JSON. A log is a snapshot of a row at one moment, not a fact you query by column. It is validated with `JSON_VALID` and written only by triggers.

---

## 4. Integrity: the database enforces the rules

The rules live in the database, so they hold for the app, for phpMyAdmin and for any future client alike.

| Kind | Example | Error when broken | Try it |
|---|---|---|---|
| Entity (PK, UNIQUE) | one review per user per spot, `uq_reviews_user_spot` | 1062 | T10, Q11 |
| Referential (FK) | a spot must be in an existing town | 1452 | T11, Q15 |
| `ON DELETE RESTRICT` | can't delete a town that still has content | 1451 | T08, Q04 |
| `ON DELETE CASCADE` | deleting a spot removes its photos and activities | — | T07, Q05 |
| `ON DELETE SET NULL` | deleting a user keeps their bookings with `user_id = NULL` | — | Q08 |
| Domain (CHECK) | rating 1–5, income class 1–6, coordinates inside Pangasinan, closing after opening, month 1–12 | 4025 | T09, Q07, Q12 |
| Rule needing today's date (trigger) | a booking must be at least one day ahead | 1644 | T12, Q14 |
| Rule across tables (trigger) | no reviews on a hidden spot; booking status can't go back from completed | 1644 | Q16 |

`includes/db_errors.php` turns each error number into a clean HTTP answer (1062 → 409, 4025 → 422, …), so the app never duplicates these rules in PHP.

---

## 5. Views, routines, triggers, indexes

- **Views** give the app ready-made read models and hide joins: `v_spot_cards` (spot + town + district + computed rating), `v_district_summary` (counts and population per district), `v_public_reviews` (reviewer shown as "Juan D."). The reporting account may read views but not the base tables behind some of them.
- **`fn_distance_km`** is the Haversine formula. **`sp_nearby_spots(slug, km)`** lists spots within a radius and rejects bad input with its own error codes (50404 / 50422).
- **`sp_cancel_booking(user, booking)`** checks ownership and state inside the database. The app only needs `EXECUTE`, not `UPDATE` rights on every booking.
- **`sp_sales_report(year)`** gives monthly revenue for the reporting account.
- **Triggers:** `BEFORE` triggers validate (booking date, status transitions, active spot). `AFTER` triggers write `audit_log` for `users`, `reviews` and `bookings`. A password change is logged as `"password_changed": true`, never as the hash.
- **Indexes:** every foreign key is indexed. `(municipality_id, category_id)` on spots serves the town page, and `(tour_id, tour_date, slot_id)` on bookings serves the capacity check. A `FULLTEXT` index serves search. Q87–Q93 show the `EXPLAIN` plans, including `LIKE '%…%'` (full scan) versus `MATCH … AGAINST` (index).

---

## 6. Administration: security, transactions, backup

**Least privilege** ([04-SECURITY.md](04-SECURITY.md)):

| Account | Can | Cannot |
|---|---|---|
| `tara_app` | read the catalog and views; write only users' own data (reviews, saved spots, bookings, contact, login attempts); run 3 routines | change the catalog, delete users, read or write `audit_log`, any DDL |
| `tara_report` | read 7 public views, 5 named columns of `users`, run the sales report | read `email`, `phone`, `password_hash`, bookings, or write anything |
| `tara_admin` | everything inside `tara_pangasinan` (catalog CRUD in phpMyAdmin) | other databases, `mysql.user`, `GRANT` |

Privileges go to **roles**, and each account gets one role. The app can't read the audit trail it writes, because triggers run as their DEFINER. 25 automated tests prove each "can" and "cannot".

**Web layer, checked 2026-12-18:** prepared statements only; bcrypt passwords; a login throttle (5 failures per 15 minutes); HttpOnly SameSite cookies; an Origin check on POST; ownership checks that answer 404; prices recomputed on the server; uploads checked by content. `config/`, `sql/`, `docs/`, `scripts/`, `backups/`, `data/` and `.git/` are not served over HTTP, and the upload folder can't run scripts.

**Transactions and concurrency:** every multi-statement write is one transaction. Booking locks the tour row with `SELECT … FOR UPDATE`, sums seats taken, then inserts. 12 parallel requests for a 30-seat slot sell exactly 30 seats; without the lock, 35–40 were sold (Q74, [05-BACKUP-RECOVERY.md](05-BACKUP-RECOVERY.md)). Default isolation is `REPEATABLE READ`. Savepoints and rollback are in Q70–Q73.

**Backup and recovery:** `backup-db.ps1` uses `mysqldump --single-transaction --routines --triggers --events` (a consistent snapshot without locking the tables). `restore-db.ps1` restores into a separate database and verifies all 29 tables by row count and checksum, plus the full test suite (82 checks).

**Real incident (2026-12-18):** an unclean shutdown corrupted MariaDB's own system tables. The steps were: copy the data folder, start with `--skip-grant-tables`, `REPAIR TABLE`, rebuild a damaged InnoDB system table, rebuild the database, re-run every test. This is written up in [05-BACKUP-RECOVERY.md](05-BACKUP-RECOVERY.md) and is a good story for "have you ever had to recover?".

---

## 7. Weak spots and what to say

| Weak spot | What to say |
|---|---|
| `root` has no password; `tara_report` / `tara_admin` use documented placeholder passwords | Local demo settings from XAMPP's defaults. Every account is `@localhost`, so another machine can't log in. For a real deployment: set passwords, add `bind-address=127.0.0.1` in `C:\xampp\mysql\bin\my.ini` (MariaDB currently listens on all interfaces), and use HTTPS with a `secure` cookie |
| The web app is reachable from the local network (Apache `Require all granted`), while phpMyAdmin is `Require local` | Fine for a demo. For a public site it would sit behind HTTPS |
| Census `source` repeats for every row of a year | Each number keeps its own source, because a corrected figure would cite a different page. Strictly, it could move to a `censuses(year, source)` table |
| Many towns have no spots yet (Q19: 30 towns) | Nothing is invented. Content comes only from cited sources, and the schema already holds any amount. Every town still shows its census facts and a photo |
| Five photos are stand-ins (e.g. lemang for binungey) | No free photo of the item exists. `CREDITS.md` marks each one **Stand-in** and says what it shows |
| Some spots have no coordinates (e.g. Calasiao Church) | The source's coordinates were wrong (they pointed near Lingayen), so the column is `NULL` rather than wrong; the map skips it |
| No admin web page | On purpose: an admin page would need an app account with catalog write rights, which breaks least privilege. Catalog CRUD is done in phpMyAdmin as `tara_admin` |
| Tours, bookings and reviews are demo data | Stated in the report. Geography and catalog are sourced |

---

## 8. DBA terms with our own examples

| Term | In this project |
|---|---|
| Surrogate vs candidate key | `spot_id` (surrogate PK) vs `slug` (UNIQUE candidate key used in URLs) |
| Composite key | `saved_spots (user_id, spot_id)` |
| Referential action | `RESTRICT` town deletion, `CASCADE` spot photos, `SET NULL` booking user |
| Derived attribute | rating = `AVG(reviews.rating)` in `v_spot_cards`, never stored |
| Weak or junction entity | `tour_spots`, `spot_activities`, `festival_activities` |
| Transitive dependency | v1 `badge → badge_color`, fixed with `tour_badges` |
| View as a security layer | `tara_report` reads `v_public_reviews`, never `users.email` |
| Stored procedure | `sp_cancel_booking` does ownership + state checks + update in one call |
| Trigger | `trg_bookings_bi_validate` (past dates), `trg_*_audit` (audit trail) |
| ACID | Atomicity Q72, Consistency (CHECK/FK), Isolation Q73–Q74, Durability (InnoDB redo log + backups) |
| Row-level locking | `SELECT … FOR UPDATE` in the booking API; demo in [06-DEMO-SCRIPT.md §5](06-DEMO-SCRIPT.md#5-two-session-lock-demo--2-min) |
| MVCC | session B's plain `SELECT` is not blocked by A's lock |
| Role-based access control | `role_tara_app`, `role_tara_report`, `role_tara_admin` |
| Column-level privilege | `GRANT SELECT (user_id, first_name, …) ON users` → `email` gives 1143 |
| Index / EXPLAIN | Q86–Q93 |
| Logical backup | `mysqldump` → `.sql` file; restore verified by checksum |
| Character set | `utf8mb4` stores `₱`, `ñ` and emoji (Q95); the UTF-16 mojibake lesson from v1 |
