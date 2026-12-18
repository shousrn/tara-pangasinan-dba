# 06 — Demo Script

Run-sheet for the live presentation (about 15–20 minutes). Each step says what to do, what the audience should see, and which DBA concept it shows. Follows the outline in [DBA_REDEVELOPMENT_HANDOFF.md §13](DBA_REDEVELOPMENT_HANDOFF.md#13-presentation-material-outline).

## On the presentation laptop (at least a day before)

The demo runs on a laptop that has never had the project, so set it up early and run every check once:

1. Install XAMPP 8.2.x and Git. Clone the repository into `C:\xampp\htdocs\tara-pangasinan` and follow [INSTALL.md](INSTALL.md) section 2 (`config/database.php`, then `build-db.ps1`: expect `77 checks: 77 PASS`). Keep port 3306 unless something else owns it (INSTALL.md section 4).
2. Paste the `tara_admin` server block into phpMyAdmin's `config.inc.php` ([setup/phpmyadmin-tara_admin.example.php](setup/phpmyadmin-tara_admin.example.php)) and log in once through *tara_pangasinan (tara_admin)*.
3. Run the checks from INSTALL.md section 3: `test-api.ps1 -Force` (124), `run-queries.ps1 -Force` (100), `test-security.ps1` (25), then `backup-db.ps1` and `restore-db.ps1` (82).
4. Open the app with Wi-Fi off. Every page should work; the three maps show *Map tiles need an internet connection*. With a phone hotspot the tiles load.
5. Walk through sections 1–6 below once, then run `build-db.ps1 -Force` to reset.

## Before the demo

```powershell
powershell -ExecutionPolicy Bypass -File scripts\build-db.ps1 -Force        # fresh seeded state; expect 77/77 PASS
powershell -ExecutionPolicy Bypass -File scripts\backup-db.ps1 -Label before-demo
```

Open and arrange:

- Browser tab 1: `http://localhost/tara-pangasinan/` (logged out).
- Browser tab 2: `http://localhost/phpmyadmin`: choose the server **tara_pangasinan (tara_admin)** and log in as **`tara_admin`** / `CHANGE_ME_admin`. If asked about the password: it is the documented placeholder from `sql/09_security.sql`, kept for a local demo and listed for change in [04-SECURITY.md](04-SECURITY.md#passwords-of-the-accounts).
- Two PowerShell windows for step 5, each with the XAMPP client ready:
  ```powershell
  C:\xampp\mysql\bin\mysql.exe --default-character-set=utf8mb4 -u root tara_pangasinan
  ```
- [03-QUERY-PACK.md](03-QUERY-PACK.md) open for step 3.

Demo account: `demo@panel.test` / `panelpass1`.

**No signal?** Only the map tiles need internet. The maps show a short note instead; the towns, spots, reviews, bookings, phpMyAdmin and every script work offline.

---

## 1. The app on the database (≈ 5 min)

| Do | Show | Concept |
|---|---|---|
| Home → **Towns** | 6 districts with town counts and census totals | `v_district_summary`, aggregates over `municipality_populations` |
| Open **1st District** → **Bolinao** | Town facts (area, barangays, income class, ZIP, population per census), its 5 spots and things to do. Bolinao has no delicacies or festivals in the seed, so those sections say so; **Dagupan City** (4th District) has both | Province → District → Municipality hierarchy; `v_municipality_directory`, `v_municipality_activities` |
| Open **Patar Beach** | Breadcrumb *Pangasinan › 1st District › Bolinao › Patar Beach*; rating; "Nearby" spots | Joins up the hierarchy; rating computed by the `v_spot_cards` view, not stored; `sp_nearby_spots` + `fn_distance_km` |
| Log in as the demo user. On Patar Beach (already reviewed by the demo user in the seed), submit the review form | *You have already reviewed this spot.* | One review per user per spot: the API checks first, and `uq_reviews_user_spot` (`UNIQUE`) backs it up (1062 → HTTP 409). Section 2 shows the constraint itself |
| Breadcrumb → **Bolinao** → **Bolinao Falls**, write a review (rating + at least 10 characters) | Review appears; average and count update; the form hides | `INSERT` with `CHECK (rating BETWEEN 1 AND 5)` and the length check |
| Save the spot (heart), open **Saved** | It is listed | Junction table `saved_spots` |
| **Plan** → book *Patar Beach Sunset Experience*, tomorrow or later, any slot, an add-on, promo `TARA10` | Booking reference and total | Transaction: tour row locked `FOR UPDATE`, capacity summed, prices snapshotted, total recomputed on the server |
| **Profile → Bookings** → cancel it | Status *cancelled* | `sp_cancel_booking` checks ownership and state; the status trigger sets `cancelled_at` |

## 2. phpMyAdmin as `tara_admin` (≈ 3 min)

| Do | Show | Concept |
|---|---|---|
| Open `provinces`, `districts`, `municipalities` | 1 → 6 → 48 rows; `municipalities` has `district_id` but **no** `province_id` | 3NF: the province is reached through the district |
| Open `municipality_populations` | 3 rows per town (2015, 2020, 2024) | 1NF: a census table instead of `population_2015/2020/2024` columns |
| Edit Bolinao's `tagline`, save, then set it back | Update succeeds | Catalog CRUD is an admin job, not the app's |
| Edit Bolinao, set `income_class` to `9` | `` #4025 - CONSTRAINT `chk_municipalities_income` failed for `tara_pangasinan`.`municipalities` `` | `CHECK` constraint |
| SQL tab: `INSERT INTO reviews (user_id, spot_id, rating, body) VALUES (1, 7, 5, 'A second review of the same spot.');` (user 1 = the demo user, spot 7 = Patar Beach) | `#1062 - Duplicate entry '1-7' for key 'uq_reviews_user_spot'` | The `UNIQUE` constraint the app relies on |
| SQL tab: `DELETE FROM municipalities WHERE slug = 'bolinao';` | `#1451 - Cannot delete or update a parent row: a foreign key constraint fails …` (Bolinao still has 5 spots and 5 tours) | Referential integrity, `ON DELETE RESTRICT` |
| Open `audit_log` | Rows for the Bolinao Falls review, the booking and its cancellation from step 1, with `app_user_id`, `db_user = tara_app@localhost`, before/after JSON | Audit triggers; the app wrote them but cannot read them |

## 3. The query pack (≈ 3 min)

```powershell
powershell -ExecutionPolicy Bypass -File scripts\run-queries.ps1 -Force
```

Expected: `100 queries: 100 PASS, 0 FAIL`. The script rebuilds the database first, runs all 100 queries, and compares each result with its expectation. Pick a few from [03-QUERY-PACK.md](03-QUERY-PACK.md) to explain:

- **Q18**: breadcrumb join, spot → municipality → district → province.
- **Q26**: counts per district (`GROUP BY`, `LEFT JOIN`).
- **Q45**: `LAG()` window function: towns whose population fell between censuses.
- **Q47**: CTE + `RANK()`: top-rated spot in each district.
- **Q72**: atomicity: one failed statement and the whole unit is rolled back.
- **Q92 / Q93**: `EXPLAIN` of `LIKE '%…%'` (full scan) versus `FULLTEXT`.

The pack rebuilds the database, so steps 1–2's changes are gone afterwards. That's intended.

## 4. Security (≈ 3 min)

```powershell
powershell -ExecutionPolicy Bypass -File scripts\test-security.ps1
```

Expected: 25 lines ending in `PASS`. Point at:

- `tara_app: delete catalog row -> expect 1142`: the web app cannot change the catalog.
- `tara_app: read audit_log -> expect 1142`: nor read or tamper with the audit trail.
- `tara_report: read users.password_hash -> expect 1143`: column-level privilege.
- `tara_admin: create another database -> expect 1044`: admin of one database, not the server.

Then show **Q84** (audit trail of a cancellation) and **Q85** (a password change is audited as `"password_changed": true`, never the hash) in [03-QUERY-PACK.md](03-QUERY-PACK.md). Details: [04-SECURITY.md](04-SECURITY.md).

## 5. Two-session lock demo (≈ 2 min)

In the two PowerShell windows opened before the demo (session **A** left, session **B** right):

| Step | Session A | Session B | What happens |
|---|---|---|---|
| 1 | `START TRANSACTION;`<br>`SELECT slug, max_guests_per_slot FROM tours WHERE slug = 'tondol-beach' FOR UPDATE;` | | A holds a row lock on the tour (as the booking API does). |
| 2 | | `SELECT slug, max_guests_per_slot FROM tours WHERE slug = 'tondol-beach';` | Returns at once: plain reads are not blocked (MVCC snapshot). |
| 3 | | `SET SESSION innodb_lock_wait_timeout = 5;`<br>`SELECT slug FROM tours WHERE slug = 'tondol-beach' FOR UPDATE;` | B **waits**. Leave it 5 s: `ERROR 1205 Lock wait timeout exceeded`. |
| 4 | | Run the `FOR UPDATE` again, then within 5 s switch to A | B waits again… |
| 5 | `COMMIT;` | | …and B gets the row the moment A commits. |

This is why two people booking the last seats of a slot cannot both succeed. The automated version (12 parallel bookings, exactly 30 of 30 seats sold) and the experiment without the lock (35–40 seats sold) are in [05-BACKUP-RECOVERY.md §5](05-BACKUP-RECOVERY.md#5-concurrency-check). The scripted version of this table is **Q74** in the query pack.

## 6. Backup → restore → verify (≈ 2 min)

```powershell
powershell -ExecutionPolicy Bypass -File scripts\backup-db.ps1
powershell -ExecutionPolicy Bypass -File scripts\restore-db.ps1 -Force
```

Expected: the restore into `tara_pangasinan_restore` ends with `82 checks: 82 PASS, 0 FAIL`: all 29 tables match the backup's row counts and checksums, and `verify.sql` + `behavior.sql` pass on the copy. Mention the UTF-16 lesson (`₱` → `Γé▒`) from [05-BACKUP-RECOVERY.md §4](05-BACKUP-RECOVERY.md#4-the-utf-16-lesson).

## After the demo

```powershell
powershell -ExecutionPolicy Bypass -File scripts\build-db.ps1 -Force
```

Returns everything to the seeded state (removes the demo review, booking and audit rows). Uploaded review photos stay in `assets/images/reviews/`; delete any that the demo added.
