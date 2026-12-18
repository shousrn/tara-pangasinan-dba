# 08 — Full Test Checklist

Everything to test before the presentation, in one place: the automated suites, the web app page by page, the database in phpMyAdmin, and security. Tick each box on the presentation laptop. Written 2026-12-18.

How the pieces fit:

| Document | What it is |
|---|---|
| **This file** | The checklist: what to try and what you should see |
| [06-DEMO-SCRIPT.md](06-DEMO-SCRIPT.md) | The run-sheet for the live presentation (what to show, in what order) |
| [07-TEST-SHEET.md](07-TEST-SHEET.md) | 15 hand-run SQL cases (CRUD, constraints, triggers, procedures, privileges) with their real output |
| [03-QUERY-PACK.md](03-QUERY-PACK.md) | The 100 queries with their real output |
| [09-DB-REVIEW.md](09-DB-REVIEW.md) | Review of the database and what to know for the panel |

Demo account: `demo@panel.test` / `panelpass1`. phpMyAdmin: `tara_admin` / `CHANGE_ME_admin`, `tara_report` / `CHANGE_ME_report`.

---

## A. Automated suites (15 minutes, run first)

Start Apache and MySQL in XAMPP, then in PowerShell in the project folder:

| ✓ | Command | Must end with |
|---|---|---|
| [ ] | `powershell -ExecutionPolicy Bypass -File scripts\build-db.ps1 -Force` | `77 checks: 77 PASS, 0 FAIL` (schema, seeds, data checks, behaviour tests, 25 privilege tests) |
| [ ] | `powershell -ExecutionPolicy Bypass -File scripts\run-queries.ps1 -Force` | `100 queries: 100 PASS, 0 FAIL` |
| [ ] | `powershell -ExecutionPolicy Bypass -File scripts\test-api.ps1 -Force` | `124 checks: 124 PASS, 0 FAIL` (every endpoint, auth, bookings, capacity under 12 parallel requests) |
| [ ] | `powershell -ExecutionPolicy Bypass -File scripts\backup-db.ps1` then `powershell -ExecutionPolicy Bypass -File scripts\restore-db.ps1 -Force` | `82 checks: 82 PASS, 0 FAIL` |
| [ ] | `C:\xampp\php\php.exe scripts\build-test-sheet.php` | `Written: docs/DBA/07-TEST-SHEET.md (15 cases)` |

Trust the **last line** of each script, not the `ok` lines above it. Results on 2026-12-18 (this laptop): all five green.

Finish with `build-db.ps1 -Force` again so the data is in its seeded state.

---

## B. The web app, page by page

Open `http://localhost/tara-pangasinan/` and press **Ctrl+F5** once. Check at full width, then once at phone width (browser dev tools, 390 px): nothing should spill sideways.

### Browsing (logged out)

| ✓ | Page / action | Expected |
|---|---|---|
| [ ] | **Landing** (`index.html`) → enter | Home page loads; navbar and footer appear on every page |
| [ ] | **Home → Explore by District** | 6 district cards, each with a photo, its main towns and only the counts it has |
| [ ] | Wait ~4 s on Home or Towns | **Did you know?** card slides in; **Another fact** changes it; × closes it |
| [ ] | Click a district card | Towns page filtered to that district (`?district=N` in the address), photo banner with towns / people / barangays / spots |
| [ ] | **Towns**: all districts | Stats bar shows 48 towns, 6 districts, 3,188,540 people, 1,364 barangays, 25 spots; **every one of the 48 town cards has a photo** |
| [ ] | Towns: search `san` | Only matching towns; clearing the box brings all back |
| [ ] | Towns: district drop-down | Same filter as clicking a district card |
| [ ] | Open **Bolinao** | Census facts (population, area, density, barangays, income class, ZIP), its spots, Binungey, activities |
| [ ] | Open **Umingan** (a town with no content) | Banner photo; one line saying nothing is listed yet; "Spots to see in the 6th District" |
| [ ] | Open **Asingan** | Kankanen (delicacy) and Kankanen Festival, both with photos |
| [ ] | Open a spot: **Patar Beach** | Breadcrumb Pangasinan › 1st District › Bolinao › Patar Beach; gallery; rating and review count; fees; tips; nearby spots with km |
| [ ] | Open **Umbrella Rocks** (added item) | Photo; "Entrance fee: Not listed"; hours "Contact for hours"; button **Browse Tours** (no tour stops there) |
| [ ] | Breadcrumb links | Each level opens the right page |
| [ ] | **Explore**: category chips (Beach, Nature, Religious, …) and search `falls` | Only matching spots |
| [ ] | **Map** | Pins for spots with coordinates; clicking one opens its popup and link. Offline: the map area says tiles need internet, the rest works |
| [ ] | **About** | Team, credits list loads (photos from `js/credits.js`) |
| [ ] | **Contact**: send a message as a guest | Success message. A 6th message from the same PC within an hour is refused (rate limit) |
| [ ] | Open `details.html?id=does-not-exist` | Friendly "not found", no broken page |

### Account

| ✓ | Action | Expected |
|---|---|---|
| [ ] | **Register** with a 7-character password | Refused: at least 8 characters |
| [ ] | Register with a new e-mail and a good password | Logged in, navbar shows your name |
| [ ] | Register again with the same e-mail | "already registered" (database `UNIQUE`, HTTP 409) |
| [ ] | Log out, log in with a wrong password | "Invalid e-mail or password" (same message for an unknown e-mail) |
| [ ] | Wrong password 5 times for one e-mail | 6th attempt: "Too many failed attempts" (429). Rebuild the DB to clear it |
| [ ] | Log in as `demo@panel.test` / `panelpass1` | Logged in |
| [ ] | **Profile → update city** | Saved; still there after reload |
| [ ] | Profile → change password with a wrong current password | Refused |
| [ ] | Open `profile.html` while logged out | Sent to the login page (fixed 2026-12-18: it showed an error toast instead) |

### Reviews, saved spots, bookings (logged in as demo)

| ✓ | Action | Expected |
|---|---|---|
| [ ] | **Patar Beach** → write a review | "You have already reviewed this spot" (one review per user per spot) |
| [ ] | **Bolinao Falls** → review, rating 5, at least 10 characters, optional photo | Appears at once; average and count update |
| [ ] | Review with fewer than 10 characters | Refused |
| [ ] | Upload a `.txt` renamed to `.jpg` as the photo | Refused (type checked from the file's content) |
| [ ] | Edit your review, change rating; then delete it | Rating and count follow each change |
| [ ] | Heart a spot → **Saved** | Listed; un-heart removes it |
| [ ] | **Plan** → *Patar Beach Sunset Experience*, tomorrow or later, a time slot, an add-on, promo `TARA10` | Booking reference; total = (price + add-ons) × guests − 10% |
| [ ] | Book a date in the past | Refused ("at least one day in advance" — database trigger) |
| [ ] | Promo `SUMMER2026` | Refused (inactive) |
| [ ] | **Profile → Bookings**: change guests, then cancel | Total recomputed on the server; status *cancelled*. Deleting is allowed only once a booking is cancelled (an upcoming one is refused, 409) |

Afterwards: `build-db.ps1 -Force` (removes the test review, booking, user and audit rows; delete any review photo you uploaded from `assets/images/reviews/` except the one tracked in git).

---

## C. The database in phpMyAdmin

`http://localhost/phpmyadmin` → server **tara_pangasinan (tara_admin)** → log in as `tara_admin`.

| ✓ | Check | Expected |
|---|---|---|
| [ ] | Database `tara_pangasinan` → table list | 29 tables + 8 views |
| [ ] | **Designer** tab (or `docs/DBA/ERD.md`) | Relationships between the tables |
| [ ] | `provinces` / `districts` / `municipalities` | 1 / 6 / 48 rows; `municipalities` has `district_id`, no `province_id` (3NF) |
| [ ] | `municipality_populations` | 144 rows, 3 census years per town (1NF) |
| [ ] | `tourist_spots` → **Structure** → Indexes | `PRIMARY`, `UNIQUE slug`, FULLTEXT on name/description, foreign-key indexes |
| [ ] | Run test cases **T01–T15** from [07-TEST-SHEET.md](07-TEST-SHEET.md) (SQL tab, paste, Go) | Each result matches the sheet; the changing cases end in `ROLLBACK` |
| [ ] | Grid edit: Bolinao `income_class` = 9 | `#4025 CONSTRAINT chk_municipalities_income failed` |
| [ ] | Grid edit: Bolinao `tagline`, save, set it back | Saves (catalog CRUD is the admin's job) |
| [ ] | `audit_log` after section B | Rows for the review, booking and cancel, with `app_user_id` and `db_user = tara_app@localhost` |
| [ ] | Log out, log in as `tara_report`; `SELECT email FROM users;` | `#1143` column access denied (T15) |

---

## D. Security

| ✓ | Check | How | Expected |
|---|---|---|---|
| [ ] | Privilege tests | Part of `build-db.ps1` (or `scripts\test-security.ps1`) | 25 PASS: `tara_app` can't change the catalog, read `audit_log` or run DDL; `tara_report` can't read e-mails or hashes; `tara_admin` can't touch other databases |
| [ ] | Secret files are not served | Open in the browser: `…/config/database.php`, `…/sql/09_security.sql`, `…/docs/DBA/04-SECURITY.md`, `…/data/spots.json`, `…/CLAUDE.md` | 403 Forbidden |
| [ ] | The git repository is not served | `…/.git/config` | 404 Not Found (fixed 2026-12-18; it used to be readable) |
| [ ] | No folder listings | `…/assets/images/reviews/`, `…/api/` | 403 |
| [ ] | No scripts in the upload folder | (tested 2026-12-18 with a throwaway `.php` file) | 403 |
| [ ] | SQL injection | `…/api/spots/list.php?search=' UNION SELECT password_hash FROM users--` and `…/api/spots/get.php?id=hundred-islands' OR 1=1--` | Empty list / "A valid spot id is required." — never data or an SQL error |
| [ ] | Cross-site POST | Part of `test-api.ps1` (`POST from another site (Origin check) -> 403`) | 403 |
| [ ] | Other users' data | Part of `test-api.ps1` (update/cancel/delete someone else's booking or review) | 404, row untouched |
| [ ] | Passwords | phpMyAdmin → `users.password_hash` | `$2y$…` bcrypt hashes only; `audit_log` shows `"password_changed": true`, never a hash (Q85) |
| [ ] | Session cookie | Browser dev tools → Application → Cookies | `PHPSESSID` with HttpOnly and SameSite=Lax |
| [ ] | Response headers | Dev tools → Network → any page | `X-Content-Type-Options: nosniff`, `X-Frame-Options: SAMEORIGIN`, `Referrer-Policy`; no `X-Powered-By` |
| [ ] | Error details hidden | `…/api/reviews/list.php?spot=x'` | Clean JSON error, no SQL text or stack trace |

---

## E. Recovery and resilience

| ✓ | Check | Expected |
|---|---|---|
| [ ] | Backup + restore (section A) | 82/82 PASS on the copy `tara_pangasinan_restore` |
| [ ] | Two-session lock demo ([06-DEMO-SCRIPT.md §5](06-DEMO-SCRIPT.md#5-two-session-lock-demo--2-min)) | Session B waits for A's `FOR UPDATE`, then `ERROR 1205` after 5 s |
| [ ] | Wi-Fi off | Every page works; only map tiles are missing |
| [ ] | Stop MySQL in XAMPP, reload a page | Clean "Database connection failed" message, no PHP error text. Start MySQL again |
| [ ] | **Before closing the laptop** | Click **Stop** for MySQL and Apache in XAMPP (an unclean stop damaged MariaDB on 2026-12-18) |

---

## F. Documents to hand in (rubric: Title Page, Background, ERD, Data Dictionary, Queries, UI Screenshots)

| ✓ | Item | Where |
|---|---|---|
| [ ] | Title page, background, objectives | `FINAL-REPORT.md` §1–2 |
| [ ] | ERD | `FINAL-REPORT.md` §4, `ERD.md` |
| [ ] | Normalization 1NF–3NF | `FINAL-REPORT.md` §5, `01-NORMALIZATION.md` |
| [ ] | Data dictionary | `FINAL-REPORT.md` §6, `02-DATA-DICTIONARY.md` |
| [ ] | Queries with output | `03-QUERY-PACK.md` (100), `07-TEST-SHEET.md` (15) |
| [ ] | **UI screenshots** | `docs/DBA/screenshots/` was taken **before** the district/town redesign and the new photos. Retake 01-home, 02-towns, 03-town-bolinao, 06-towns-mobile (and any others that changed) and update the Word/PDF |
| [ ] | Word/PDF version | From James; check it matches the current counts (25 spots, 8 delicacies, 10 festivals) |
