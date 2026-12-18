# Solo Completion Plan — progress tracker

> Central tracker for finishing the DBA project solo (James). Update after every phase.
> Target design: [DBA_REDEVELOPMENT_HANDOFF.md](DBA_REDEVELOPMENT_HANDOFF.md).
> Previous state: [SESSION_HANDOFF.md](SESSION_HANDOFF.md) (2026-12-11; superseded by this file for current status).
> Grading: correctness 30 % · requirements 30 % · UI 20 % · DB design 20 %.
> Submission document must contain: title page, background, **ERD**, data dictionary, queries, UI screenshots.

**Last updated:** 2026-12-16 · **Current phase:** all 8 phases done; pushed, PR open; presentation prep done (offline mode, issue 23, SVG icons, 14 town photos, phpMyAdmin `tara_admin` login, demo script rehearsed)

---

## 1. Verified status

| Item | Verified state |
|---|---|
| Repo / branch | `shousrn/tara-pangasinan-dba`, branch `dba/v2-database` (remote `dba` in James's checkout). Started from `6e233ed`. |
| Push access | `jamsSpiral` has **read-only** access to `shousrn/tara-pangasinan-dba`, so the branch is pushed to the fork `Oumazshin/tara-pangasinan-dba` (default branch set to `dba/v2-database` on 2026-12-14) and PR https://github.com/shousrn/tara-pangasinan-dba/pull/1 is open. |
| DB server | XAMPP 8.2.12 → **MariaDB 10.4.32 on port 3307** (MySQL 8 service `MySQL80` owns 3306 on this machine; untouched). |
| Web server | XAMPP Apache 2.4.58 + PHP 8.2.12, repo served at `http://localhost/tara-pangasinan/` via [setup/httpd-tara.conf.example](setup/httpd-tara.conf.example). |
| Schema + seeds | 29 tables, seeds 02–05 build cleanly. 32 named foreign keys and 62 named CHECK constraints (39 value/range rules + 23 data-domain rules added 2026-12-13: e-mail format, non-blank names, slug format, 0/1 flags, message length). |
| Views / routines / triggers | 8 views, 1 function + 3 procedures, 12 triggers (`06`–`08`). Build tests: 38 read-only checks in `verify.sql`, 14 in `behavior.sql`. |
| Security | `09_security.sql`: 3 roles/accounts. App connects as `tara_app` (no root). 25 allow/deny checks PASS. Total build checks: **77/77 PASS**. |
| API | All 22 v1 endpoints run on v2 (slug contract and response keys kept) + 6 new (`locations/*`, `delicacies/list`, `festivals/list`, `spots/nearby`). `scripts/test-api.ps1`: **124/124 PASS** (incl. 12 parallel bookings against one 30-place slot). |
| Live app | Province → District → Town → Spot navigation: `municipalities.html`, `municipality.html?slug=`, navbar **Towns**, home "Explore by District", Explore district/town filters, 4-level breadcrumb on details. Plan price preview = server rule. Walked through in the browser, desktop + 375 px. |
| Query pack | 100 queries in `sql/queries/01`–`10` (handoff §6 complete, plus DDL/DCL Q97–Q100 on scratch objects). `scripts/run-queries.ps1`: **100/100 checks PASS**, two consecutive runs byte-identical; output in [03-QUERY-PACK.md](03-QUERY-PACK.md). |
| Backup / restore | `scripts/backup-db.ps1` (dump + row-count/checksum manifest) and `scripts/restore-db.ps1` (default target `tara_pangasinan_restore`). Restore into a copy: **82/82 PASS** (2026-12-14); live database dropped and restored: **106/106 PASS** (2026-12-12, before the data-domain CHECKs). |
| Fresh clone | Clone of the pushed fork at `96cb8f5` into `C:\xampp\htdocs\tara-fresh`, [INSTALL.md](INSTALL.md) followed (2026-12-16): build 77/77, test-api 124/124, query pack 100/100 with a document identical to the main copy; Bolinao page with its photo, no console errors. Clone removed afterwards. |
| HTTP lockdown | `sql/`, `config/`, `includes/`, `docs/`, `scripts/` return **403** (verified). |

## 2. Machine-local setup (outside git) on James's PC

- `C:\xampp\mysql\bin\my.ini`: `port=3307` in `[client]` and `[mysqld]` (backup `my.ini.bak`).
- `C:\xampp\mysql\my.ini` (new): `[client] port=3307, protocol=TCP, default-character-set=utf8mb4`. Needed because XAMPP's `mysql.exe` does **not** read `bin\my.ini`; without it the client silently connects to MySQL 8 on 3306.
- `C:\xampp\phpMyAdmin\config.inc.php`: `port = '3307'` (backup `.bak`); since 2026-12-14 also the `tara_admin` server entry and a 32-character `blowfish_secret` (backup `config.inc.php.bak-20261214`).
- `C:\xampp\apache\conf\extra\httpd-tara.conf` + `Include` line at the end of `httpd.conf` (backup `httpd.conf.bak`).
- `config/database.php` (git-ignored): `tara_app`, a random local password, `port => 3307`. `build-db.ps1` applies that password to the account after `09_security.sql`.
- `C:\xampp\mysql\data_backup_20261213_aria\`: copy of the MariaDB data folder taken before the 2026-12-13 Aria repair (incident in [05-BACKUP-RECOVERY.md](05-BACKUP-RECOVERY.md)). Safe to delete once you're satisfied.
- `tara_report` / `tara_admin` keep the placeholder passwords from `09_security.sql` (local, `@localhost` only). Root keeps XAMPP's empty password (changing it breaks phpMyAdmin's default config — handoff §4.9).

Rebuild: `powershell -ExecutionPolicy Bypass -File scripts\build-db.ps1 -Force` (reads the port from `config/database.php`).

## 3. Phases

| # | Phase | Status | Acceptance |
|---|---|---|---|
| 1 | Environment & baseline | ✅ Done | Build script works; verify 30/30; 403s verified |
| 2 | Views, routines, triggers (`06`–`08`) | ✅ Done | Views return rows; CALLs work; past-date booking → 1644; illegal status change → 1644; cancel sets `cancelled_at`; audit rows written without password data |
| 3 | Security (`09_security.sql`, `db_errors.php`, `@app_user_id`, CORS removal) | ✅ Done | `SHOW GRANTS` per handoff §4.9; `tara_app` DELETE spot → 1142; `tara_report` SELECT `password_hash` → 1143; app runs as `tara_app` |
| 4 | API migration to v2 + new endpoints + `scripts/test-api.ps1` | ✅ Done | Every endpoint passes; DB effects checked |
| 5 | Frontend: Towns pages, navbar, breadcrumbs, filters | ✅ Done | Home → Towns → Town → Spot → review/save/book/cancel in browser, desktop + mobile, no console errors |
| 6 | Query pack `04`–`09` + finish `01`–`03`, real output in `03-QUERY-PACK.md` | ✅ Done | Fresh build + pack run twice → identical output |
| 7 | Testing, performance, backup/restore scripts, fresh-clone test | ✅ Done | Restore into `tara_pangasinan_restore` passes verify |
| 8 | Docs: ERD, data dictionary, security, backup, install, demo script, final report + screenshots | ✅ Done | All criteria-doc sections present; every figure from a real run |

## 4. Known issues / backlog

| # | Issue | Fix in |
|---|---|---|
| 1 | ~~`01_crud.sql` printed the AUTO_INCREMENT id of a rolled-back insert (15, then 16, 17… on re-runs)~~ | **Fixed** (Phase 6): no query prints a generated id; the pack doc explains why (AUTO_INCREMENT is not transactional) |
| 2 | ~~`03-QUERY-PACK.md` padding differed from real client output~~ | **Fixed** (Phase 6): the document is generated by `run-queries.ps1` |
| 3 | ~~`.htaccess` sends `Access-Control-Allow-Origin: *`~~ | **Fixed** (Phase 3): CORS block removed, security headers added. (`<IfModule mod_php.c>` was fine: it is PHP 8's module source name; verified — error bodies are empty although XAMPP's php.ini has `display_errors=On`.) |
| 4 | ~~`verify.sql` hard-coded `USE tara_pangasinan`~~ | **Fixed** (Phase 7): `verify.sql` and `behavior.sql` run against whichever database the caller selects |
| 5 | `data/spots.json` is web-readable (public catalog text only, no secrets). | Leave; note in security doc |
| 6 | ~~Seed bookings TPGS1T2U3, TPGB1C2D3, TPGQ7R8S9 had totals that ignored their add-ons~~ (₱3,600 / ₱680 / ₱1,200 vs the app's rule ₱5,400 / ₱1,530 / ₱3,300). | **Fixed** in `05_seed_demo.sql`; `verify.sql` now checks every total. Revenue numbers regenerated in Phase 6. |
| 7 | ~~`plan.html` previews a different price than the server charges~~ (children at 50 %, add-ons once per group). | **Fixed** (Phase 5): `computeTotal()` = (price + add-ons) × paying guests; checked against `booking_price()` (₱3,150 both) |
| 8 | ~~Demo password hash~~ copied from v1 `seed-demo.sql` did not verify against `panelpass1`: the demo login never worked. | **Fixed** (Phase 4): real bcrypt hash in `05_seed_demo.sql`; `test-api.ps1` logs in with it |
| 9 | ~~`details.html` "Nearby" filtered `spots/list` client-side; ratings of 0 rendered as 0 stars~~ | **Fixed** (Phase 5): Nearby from `sp_nearby_spots` with km; "No reviews yet" on cards and the details sidebar |
| 10 | ~~Write endpoints clamped bad numbers (`clean_int`): `review_id: 0` became 1 and deleted user 1's first review during the walkthrough; same for `booking_id` (cancel/delete/update), rating 9 → 5, adults 50 → 20~~ | **Fixed** (Phase 5): new `require_int()` returns 422; 13 write sites switched; read filters still clamp (harmless). Regression checks in `test-api.ps1` |
| 11 | ~~Saved spots mirrored in `localStorage` (`tara_saved`): v1 guest-save feature, against CLAUDE.md §9.3~~ | **Fixed** (Phase 7, James chose removal): saved ids live in memory, loaded from `saved/list.php`; guests get "Sign in to save spots" → login; `saved.html` asks guests to sign in; guest-merge removed from login/register; `main.js` deletes any old `tara_saved` key |
| 14 | ~~`tara_user` (name, e-mail) written to `localStorage` but never read~~ | **Fixed** (Phase 7): writes removed; `main.js` deletes old copies on load. `tara_session` is now the only key the app stores (CLAUDE.md §9.3) |
| 13 | `run-queries.ps1` wrote CRLF (captured client output) inside an LF document, mixing line endings | **Fixed** (Phase 7): one line ending, the one the checkout already uses |
| 12 | `Religious` category exists with 0 spots, so it never shows as a filter chip (chips come from the data). `map.html`/`saved.html` still list Festival/Food colours that no spot has (harmless). | Leave; content is out of scope |
| 15 | ~~Home and spot-page maps showed OpenStreetMap "403 Access blocked" tiles~~: the Phase 3 header `Referrer-Policy: same-origin` sent no `Referer`, which OSM's tile policy requires (tested: same tile without `Referer` = block image, with `Referer: http://localhost/` = real tile) | **Fixed** (2026-12-13): `strict-origin-when-cross-origin` in `.htaccess`; `map.html` (CARTO tiles) was never affected |
| 16 | ~~Landing page `index.html` showed hand-typed v1 figures~~ ("8+" destinations, "4.8★", "5" categories; the database has 14, 4.3, 3) | **Fixed** (2026-12-13): read from `api/spots/list.php` (rating = review-weighted average, the same 4.30 as `AVG(rating)` over the 40 reviews) |
| 17 | ~~`map.html` filter chips were typed in the HTML (All, Nature, Beach, Hist., Fest., Food); Festival and Food have no spots, so those two showed an empty map~~ | **Fixed** (2026-12-13): chips built from the categories of the loaded spots (All, Nature, Beach, Historical) |
| 18 | ~~Pages showed made-up content~~: Home banner "4.5 ★ (124 reviews)" (database: 4.3 from 6); About called the site an "official digital gateway" run by "passionate locals" with partner guides; Contact listed a Capitol address, `tarapangasinan.com` e-mails and a phone number; the booking page promised a confirmation e-mail that is never sent | **Fixed** (2026-12-13): banner rating from `api/spots/list.php`; About describes the student project, its data sources and the team; Contact says messages go to `contact_messages`; booking text points to My Profile |
| 19 | ~~14 tables had no data-domain rule: an invalid e-mail, a blank name, an upper-case slug or a flag of 2 could be stored through phpMyAdmin~~ | **Fixed** (2026-12-13): 23 named CHECKs in `01_schema.sql` (seed data checked against them first: 0 violations); `behavior.sql` test 11b expects error 4025 for each kind |
| 20 | ~~The query pack had no DDL (ALTER, CREATE/DROP INDEX, TRUNCATE) or DCL (GRANT/REVOKE) query of its own~~ | **Fixed** (2026-12-13): `sql/queries/10_ddl_dcl.sql`, Q97–Q100, on `demo_` tables and a throwaway role that are dropped again; report §7.10 shows real DDL excerpts |
| 21 | ~~`map.html` showed "API KEY REQUIRED" on every tile~~: CARTO's free basemap now needs a key (tested with and without a `Referer`) | **Fixed** (2026-12-14): OpenStreetMap tiles, like the other two maps |
| 22 | ~~UI drift and accessibility gaps~~: brand green `#1D9E75` failed AA for text and white-on-green buttons (3.4:1); 13 breakpoints; ~150 static inline styles; 18 images without `alt`; `outline:none` without a replacement; no `prefers-reduced-motion`; 9 `alert()` calls; the spot page clipped at 390 px; the closed mobile menu's links were still Tab stops; fake controls ("Remember me", "Forgot password?", Terms link to `#`, a "Leave a Review" that only showed a thank-you alert); Explore's fallback cards showed typed-in ratings | **Fixed** (2026-12-14, UI pass): one design system ([../DESIGN.md](../DESIGN.md)), tokens + shared components (`css/global/components.css`), AA contrast, focus rings, toasts, state blocks; "Leave a Review" opens the real review form. No PHP/SQL change |
| 23 | ~~10 of the 24 tours (festival and delicacy tours such as `bangus-festival`, `puto-calasiao`) have no spot with the same slug, so a booking of one of them made Profile's "View Details" / "Leave a Review" land on "Destination not found" (reviews belong to spots)~~ | **Fixed** (2026-12-14): `bookings/list` also returns `spot_slug` (the tour's first `tour_spots` stop, `NULL` for festival/food tours) and `town_slug`; Profile links to the spot, or to the town when there is none, and offers "Leave a Review" only for spot tours. The existing bookings/list check in `test-api.ps1` also books `bangus-festival` and checks both keys (still 124 checks) |
| 24 | ~~The app needed internet for more than the map tiles~~: Leaflet came from unpkg and the fonts from Google; offline, `L.map` threw and the spot page stopped before Nearby and the reviews | **Fixed** (2026-12-14): Leaflet 1.9.4 (hashes matched to its published SRI values) and the three fonts (WOFF2 + OFL) are served from `assets/`; `js/maps.js` guards every map and shows *Map tiles need an internet connection* in the map box. Tested with every host except localhost blocked |
| 25 | ~~phpMyAdmin logged in as root automatically~~, while the demo script said `tara_admin` | **Fixed** (2026-12-14): a second phpMyAdmin server entry with a login form, limited to `tara_pangasinan` ([setup/phpmyadmin-tara_admin.example.php](setup/phpmyadmin-tara_admin.example.php), INSTALL.md §3); root's entry is unchanged |
| 26 | ~~Demo script steps that could not happen as written~~: Bolinao has no delicacies or festivals; the demo user had already reviewed Patar Beach in the seed; the review form's "second review" step had no visible duplicate | **Fixed** (2026-12-14): [06-DEMO-SCRIPT.md](06-DEMO-SCRIPT.md) uses Patar Beach for the duplicate ("You have already reviewed this spot."), Bolinao Falls for the new review, a phpMyAdmin `INSERT` for `#1062 … uq_reviews_user_spot`, and adds a checklist for the presentation laptop and a no-signal note. Also found: the review form had lost its styles in the UI pass (`class="review-form"` missing), fixed |
| 27 | ~~Two inserts from the offline and icon commits landed in the wrong place~~: the Home map guard sat inside the `L.map({...})` options (a syntax error) and `.ui-icon` sat inside the `.map-offline-note` rule. Found while reviewing the unpushed commits; the working copy was already right, so the tests had run on fixed files | **Fixed** (2026-12-16, commit `93cb2b6`) before anything was pushed |

## 5. Decisions

| Date | Decision | Why |
|---|---|---|
| 2026-12-12 | XAMPP MariaDB on port 3307, not MySQL 8 | Matches the team target (10.4.32) exactly; leaves the existing MySQL 8 data untouched |
| 2026-12-12 | Work in the existing checkout with a `dba` remote | Clean tree; keeps the session folder; `origin` (teammate fork) left as is |
| 2026-12-12 | Content candidates deferred | Optional per handoff §12.3; required work first |
| 2026-12-12 | Views pre-aggregate in derived tables before joining | Prevents join fan-out (6 reviews × 3 fees would inflate counts) |
| 2026-12-12 | Procedures signal custom errnos 50404 / 50409 / 50422; triggers use default 1644 | Lets the API map DB rule violations to HTTP status without parsing messages; ownership failure = 50404 (same as "not found", no ID enumeration) |
| 2026-12-12 | `sp_cancel_booking` uses a conditional `UPDATE … AND status='upcoming'` + `ROW_COUNT()` | Atomic without an explicit transaction; two concurrent cancels can't both succeed |
| 2026-12-12 | Audit `db_user` = `USER()`, not `CURRENT_USER()` | Inside a trigger `CURRENT_USER()` is the DEFINER (root) — every row would say root |
| 2026-12-12 | Added `trg_reviews_bi_active_spot` and "new bookings start as upcoming" rule | Cheap cross-table / state rules a CHECK can't express |
| 2026-12-12 | `tara_app` grants follow the statements the API actually runs (e.g. no DELETE on users, SELECT+INSERT only on contact_messages) | Tighter than the handoff's "CRUD on 7 tables"; a missing grant shows up as 1142 in tests, then gets added deliberately |
| 2026-12-12 | `tara_report` gets no `v_booking_details` (contact e-mail/phone) but may `CALL sp_sales_report` | Reporting needs aggregates, not customer PII |
| 2026-12-12 | `includes/db.php` now requires `session.php`, installs the JSON exception handler and sets `@app_user_id` | One place covers every endpoint; fixes v1's fatal-error 500s with empty bodies |
| 2026-12-12 | CSRF: SameSite=Lax cookie + reject POSTs whose `Origin` host ≠ `Host` (in `session.php`); `session.use_strict_mode=1` | Cheap defence in depth; no token plumbing needed for a same-origin JSON API |
| 2026-12-12 | Shared include per area (`includes/spots.php`, `bookings.php`, `promos.php`, `reviews.php`, `locations.php`) | One formatter / price rule used by every endpoint, so `list`, `get`, `nearby` and the town page can't drift apart; v1 duplicated these |
| 2026-12-12 | Capacity check locks the **tour row** (`SELECT … FOR UPDATE`), then sums the slot | Serializes concurrent bookings for one tour with no gap-lock deadlocks; deadlock/lock timeout still maps to 409 |
| 2026-12-12 | Invalid promo / unknown add-on now **reject** the booking (422); v1 silently dropped them | The customer must never be charged something other than what they chose |
| 2026-12-12 | The "book at least one day ahead" rule is left to the trigger (PHP only checks the date format) | Shows DB-level enforcement; message reaches the user via 1644 → 422 |
| 2026-12-12 | Reviews list uses `v_public_reviews` ("Maria S." instead of the full name) | Less personal data on a public page |
| 2026-12-12 | `bookings/update` recomputes from the booking's own snapshots (`unit_price`, `price_charged`) | v1 used today's tour price; a later price change must not alter an existing booking |
| 2026-12-12 | Login throttle: 5 failures per e-mail in 15 min → 429 (`login_attempts`) | Handoff "Should"; cheap, uses the existing table and index |
| 2026-12-12 | `test-api.ps1` rebuilds the DB before and after | API writes are real; rebuild gives repeatable results and restores the seeded demo state |
| 2026-12-12 | Towns pages reuse the explore hero/controls/card CSS (`css/pages/towns/` adds only layout + district/town cards); `frontend-design` skill not used | CLAUDE.md: keep visual changes minimal; the instructor grades the database |
| 2026-12-12 | Explore category chips and district/town dropdowns are built from the API data; `explore.html?municipality=` / `?district=` / `?category=` deep-link | No hard-coded Festival/Food chips for categories that do not exist in `categories` |
| 2026-12-12 | The details "Book Tour" link passes the spot slug; `plan.html` maps it to the first tour that stops there (`tour_spots`) | Spot and tour slugs differ in v2 |
| 2026-12-12 | Script order fixed on every page (`api.js` → `components.js` → `main.js`) | CLAUDE.md §8; six pages had it reversed |
| 2026-12-12 | The query pack is **self-checking**: each query's `Expected:` line names a row count and/or error numbers, and `run-queries.ps1` compares them with the real output (unexpected errors fail too) | "Expected results" can't silently drift from reality; the first run caught 7 wrong expectations / 1 real query bug (see validation log) |
| 2026-12-12 | `03-QUERY-PACK.md` = hand-written intro (how to run, CRUD matrix, concept map) + a generated section between markers | Prose stays editable; results are never typed by hand |
| 2026-12-12 | Each query block runs in its own client session (`--force --unbuffered`), output captured via cmd's byte redirect into a file and read as UTF-8 | Intended errors don't stop the block; ₱ / — / emoji survive (PowerShell redirection is what corrupted `seed-spots.sql`) |
| 2026-12-12 | Two-session demos (dirty read, `FOR UPDATE` + 1205 lock timeout) are automated: session A in the background, B 1.5 s later | Locking is shown with real output, not described |
| 2026-12-12 | Security queries show `SHOW GRANTS` for the **roles**, and log in as each account for the denials; the runner masks any `IDENTIFIED BY PASSWORD` hash | `SHOW GRANTS FOR user` prints the password hash in MariaDB |
| 2026-12-12 | `run-queries.ps1` is pure ASCII (Unicode built with `[char]`) | Windows PowerShell 5.1 reads BOM-less scripts as ANSI; the em dash's 0x94 byte became a closing quote and broke parsing |
| 2026-12-12 | Guest saves removed; saving needs an account | The `saved_spots` table (and `saved/toggle` → 401) already require a user; one source of truth, no stale hearts after a rebuild or on a shared browser |
| 2026-12-12 | Backups are logical `mysqldump` files with **no database name** in them, plus a manifest of every table's row count and `CHECKSUM TABLE` | One dump restores under any name; the manifest proves a restore has the same data, not only the same row counts |
| 2026-12-12 | `restore-db.ps1` restores into `tara_pangasinan_restore` by default and backs up any existing target before dropping it | Restoring never overwrites live data by accident; even a deliberate overwrite is reversible |
| 2026-12-12 | A restore over `tara_pangasinan` re-runs `09_security.sql` | Accounts and grants live in the `mysql` schema, not in the dump: they survive `DROP DATABASE` on the same server (checked: 44 table + 4 routine grants remained) but don't exist on a new one |
| 2026-12-12 | Parallel booking test uses .NET `HttpClient` with cookies off | Real concurrency from one process; separate PHP sessions, so PHP's session file lock can't serialize the requests and hide a race |
| 2026-12-12 | No index changes in Phase 7 | Every API lookup EXPLAINed (`range`/`ref`, 1–2 rows); the remaining filesorts sort one user's handful of rows |
| 2026-12-12 | Behaviour tests use MariaDB anonymous blocks (`BEGIN NOT ATOMIC`) with handlers, rolled back | Turns expected errors into PASS/FAIL rows without leaving data behind (MariaDB-only syntax; acceptable since 10.4 is the target) |
| 2026-12-14 | UI pass **refines** the existing green identity instead of redesigning; one design-system document `docs/DESIGN.md` (CLAUDE.md §8 points to it) | UI is 20 % of the grade, but the database is what is graded; keep the look the team approved, fix contrast/consistency/states/accessibility |
| 2026-12-14 | Design skills (Interface Design, Impeccable, UI/UX Pro Max; Frontend Design already present) installed globally by sparse clone + junction under `~/.claude/`; no npx installers, hooks or the Impeccable engine binary; nothing added to the repo | Third-party code stays outside the project and nothing runs automatically |
| 2026-12-14 | Presentation on Shouma's laptop, offline-ready; no deployment | James's PC can't come and the venue's signal is uncertain; only the map tiles still need internet |
| 2026-12-14 | Emoji and symbol icons replaced by inline SVG (`TaraUI.icon`); the emoji in `time_slots.icon` stays in the database | The look is consistent and readable in every font; seeds and the query pack don't change |
| 2026-12-14 | Town header photos are visual only: files in `assets/images/towns/`, credits in `js/credits.js` / `CREDITS.md`, no new database rows | Photos come from Wikimedia Commons (public domain, CC0, CC BY, CC BY-SA, no watermark) and are used only when the file clearly shows the named town; 34 towns keep the plain header |
| 2026-12-14 | `tara_admin` / `CHANGE_ME_admin` kept as the documented placeholder password | A demo database; the presenter says it in one line |

## 6. Validation log

| Date | What | Result |
|---|---|---|
| 2026-12-12 | `scripts/build-db.ps1 -Force` on MariaDB 10.4.32 | 00–05 ok, verify **30 PASS / 0 FAIL** |
| 2026-12-12 | `queries/01–03` vs `03-QUERY-PACK.md` | `02_joins` identical; `01`, `03` same values (see backlog 1–2); Q04 fails with 1451 as intended |
| 2026-12-12 | HTTP: `home.html` 200; `sql/…`, `config/database.php`, `docs/…`, `includes/db.php`, `scripts/…` | 200 / all 403 |
| 2026-12-12 | `api/spots/list.php` | 500, body empty (no SQL leaked); log: table `spots` doesn't exist → expected until Phase 4 |
| 2026-12-12 | Phase 2 build (`00`–`08`) + tests | **51 PASS / 0 FAIL**; `behavior.sql` run twice more → 13/13 each time, `audit_log` still empty, seed rows unchanged |
| 2026-12-12 | `CALL sp_nearby_spots('hundred-islands', 30)` | 5 spots, nearest Tondol (10.91 km); `fn_distance_km` 0.1° latitude = 11.12 km |
| 2026-12-12 | `CALL sp_sales_report(2026)` | 6 rows (Feb–Sep), cancelled excluded |
| 2026-12-12 | Phase 3 build + all tests | **76 PASS / 0 FAIL** (38 verify, 13 behaviour, 25 security) |
| 2026-12-12 | HTTP: v1 endpoint as `tara_app` | `{"success":false,…,"code":"server_error"}` 500; log shows 1142 on `spots` → proves app is not root |
| 2026-12-12 | HTTP: POST with `Origin: http://evil.example` | 403 `bad_origin`; same-origin POST reaches validation (422) |
| 2026-12-12 | Response headers on `home.html` | `nosniff`, `SAMEORIGIN`, `same-origin` present; no `Access-Control-Allow-Origin`, no `X-Powered-By` |
| 2026-12-12 | `scripts/test-api.ps1 -Force` (all endpoints, guest + demo user, DB effects read back) | **113 PASS / 0 FAIL**; second run identical; DB restored (audit_log 0 rows, 15 bookings), no stray upload files, no PHP warnings in the log |
| 2026-12-12 | `build-db.ps1` after the seed hash fix | **76 PASS / 0 FAIL** |
| 2026-12-12 | Phase 5 browser walkthrough (built-in browser, desktop + 375 px) | Towns list: 48 towns, totals 3,188,540 / 1,364, search "san" → 9, no-match message; Bolinao: 6 facts, 5 spots, activities, 5 tours, empty delicacy/festival states; Asingan: all empty states; unknown slug → "Town not found"; `#festivals` / `#district-4` jump; details breadcrumb Pangasinan › 1st District › Bolinao › Patar Beach, Nearby with km; Sky Plaza "No reviews yet" → post 4★ → "4.0 (1 review)" → delete → "No reviews yet"; Explore `?municipality=bolinao` → district 1 + 5 spots; plan `?tour=patar-beach` preview ₱3,150 = server; no horizontal scroll at 375 px; no console errors except the intended 404 |
| 2026-12-12 | `test-api.ps1 -Force` after the `require_int` fix | **120 PASS / 0 FAIL**; DB restored |
| 2026-12-12 | `build-db.ps1 -Force` (final Phase 5 state) | **76 PASS / 0 FAIL** |
| 2026-12-12 | `run-queries.ps1 -Force`, first run | 89 / 96: Q45–Q46 hit error 1690 (UNSIGNED `population` minus a larger value; fixed with `CAST … AS SIGNED`); Q22, Q31, Q77, Q93 had wrong predicted counts, each re-derived from the data before correcting the Expected line; Q84 wording didn't name a row count |
| 2026-12-12 | Manual review of all 96 outputs against their Expected/Concept text | 3 Concept lines corrected to what the output shows (Q80, Q91 uses its index, Q95 variation selector); cross-checks agree: Q31 revenue = Q32 completed + upcoming (₱27,370), Q48 running total = Q68 sum (₱12,340), Q26 columns sum to 48 / 14 / 5 / 5, Q28–Q29 = official province totals |
| 2026-12-12 | `backup-db.ps1` | 140 KB dump + 29-table manifest in 1.8 s; UTF-8 intact (₱ present), no `CREATE DATABASE`/`USE`, 24 `DEFINER=root@localhost` clauses (12 triggers + views/routines) |
| 2026-12-12 | `restore-db.ps1` → `tara_pangasinan_restore` | **81/81 PASS**: 29/29 tables match row count + checksum, `verify.sql` 38/38, `behavior.sql` 13/13 |
| 2026-12-12 | Disaster recovery: `DROP DATABASE tara_pangasinan` (API → 500), then `restore-db.ps1 -Database tara_pangasinan` | **106/106 PASS** (81 + 25 account checks); API back to 200 |
| 2026-12-12 | `verify.sql` with no database selected | every statement fails with 1046 and no PASS row prints (the client keeps going after an error inside `source`; the scripts treat 0 PASS rows as failure) |
| 2026-12-12 | 12 parallel guest bookings × 5 guests, 30-place slot, **with** `FOR UPDATE` | 6 × 200, 6 × 409, 30 guests booked; 9–11 InnoDB row-lock waits per burst (the requests really collided) |
| 2026-12-12 | Same burst with `FOR UPDATE` temporarily removed (experiment, file restored, not committed) | 3 runs: **40, 35, 40 guests** booked into the 30-place slot — the lost-update race the lock prevents |
| 2026-12-12 | Full regression after Phase 7 | build-db 76/76, test-api 122/122, run-queries 96/96 (document unchanged) |
| 2026-12-12 | Fresh clone (`486ddae`) into `htdocs\tara-fresh`, README steps | build 76/76; test-api 122/122 (`-BaseUrl …/tara-fresh/api`); run-queries 96/96, document identical to this checkout's; `municipality.html?slug=bolinao` renders, no console errors; `sql/`, `config/`, `includes/`, `docs/`, `scripts/`, `backups/` 403; clone removed afterwards |
| 2026-12-12 | Backlog 11 browser walkthrough | Guest with stale `tara_saved`: key deleted on load, no filled hearts; heart / details Save → "Sign in to save spots" toast → login page, nothing stored; `saved.html` → sign-in prompt. Demo user: hearts = DB (`patar-beach`); save Bolinao Falls → DB row; details shows "Saved ✓" after reload, unsave → row gone; `saved.html` remove → row gone; home "Saved ✓" for Hundred Islands; logout → `localStorage` empty; no console errors. `test-api.ps1` 122/122 afterwards |
| 2026-12-12 | Backlog 14 browser check | Stale `tara_user` planted → deleted on the next `main.js` page (login/register don't load `main.js`; login redirects to home); demo login, profile (data from the API), registration of a test account → `localStorage` = `tara_session` only; logout → empty. `test-api.ps1` 122/122 afterwards, DB reseeded |
| 2026-12-12 | Slow logins during that check (1–13 s) | Not the change: the server's writes were briefly slow (a rolled-back INSERT took 0.6–1.6 s while reads took 50 ms; no lock holder, no stuck transaction, disk idle a minute later, then 80 ms). Login only looked broken because the test waited 3 s; both logins had succeeded (`login_attempts`, `last_login_at`). Likely a short I/O stall on the dev machine after repeated rebuilds; noted, not reproducible |
| 2026-12-13 | XAMPP MariaDB start | Aborted: Aria redo failed after an unclean shutdown. Data folder copied, `aria_log.*` moved aside, `mysqlcheck --repair mysql` (5 system tables; `tara_*` accounts lost), rebuild recreated them: **76/76 PASS** |
| 2026-12-13 | Column/table `COMMENT`s added to `01_schema.sql` (215 columns, 29 tables) | build **76/76**; `run-queries.ps1 -Force` **96/96**, `03-QUERY-PACK.md` byte-identical; `test-api.ps1 -Force` **122/122** |
| 2026-12-13 | `gen-data-dictionary.php` | 29 tables, 215 columns, 32 FKs, 39 CHECKs, 8 views, 4 routines, 12 triggers; no missing comment; ERD overview + 5 area diagrams rendered to PNG (headless Edge + Mermaid 10) |
| 2026-12-13 | `test-security.ps1` standalone | 25/25 PASS, exit 0 (now exits 1 on any FAIL: wrong `tara_report` password → 8 FAIL, exit 1) |
| 2026-12-13 | `backup-db.ps1 -Label phase8` + `restore-db.ps1 -Force` | 152 KB dump; restore **81/81 PASS**; copy dropped afterwards |
| 2026-12-13 | Demo-script facts against the server | 4025 and 1451 messages as quoted; Bolinao has 5 spots + 5 tours, no delicacies/festivals (script corrected) |
| 2026-12-13 | UI screenshots (headless Edge over DevTools, demo login through the real form) | 9 pages, 0 console errors; only `tara_session` in `localStorage` |
| 2026-12-13 | `build-report.php` | `FINAL-REPORT.md` 2,610 lines, sections 1–13, 32 selected queries, 32 relative links all resolve |
| 2026-12-13 | Follow-up fixes: placeholder weather card removed from `details.html`; registration minimum raised from 6 to 8 characters (same as a password change); income-class source caveat in the schema comment | build **76/76**; `test-api.ps1 -Force` **124/124** (new: 7-character password → 422, no user created); `run-queries.ps1 -Force` **96/96**, document unchanged; screenshots retaken, 0 console errors |
| 2026-12-13 | Map tiles + landing stats fix | `backup-db.ps1 -Label before-map-fix-tests` (153 KB); `test-api.ps1 -Force` **124/124**; `build-db.ps1 -Force` **76/76**; browser: Home map 12/12 tiles and spot map 6/6 tiles show real map images, Map page 16/16 tiles + 14 markers, landing reads 14 / 4.3★ / 3, 0 console errors |
| 2026-12-13 | Word/PDF export of `FINAL-REPORT.md` (`docs/DBA/submission/`, git-ignored) | 80 pages, Letter; opened and exported to PDF by Microsoft Word without errors; pages checked visually (title page, contents, ERD, data dictionary, queries, the 2 landscape result tables Q66/Q87, screenshots) |
| 2026-12-12 | `run-queries.ps1 -Force` twice in a row | **96/96 PASS** both times; documents identical (0 differing lines); DB left in seeded state (audit_log 0, 15 bookings, 40 reviews); no mojibake, password hash or local path in the doc |
| 2026-12-13 | Audit fixes: pages (#18), map chips (#17), footer Towns link, OSM URL without `{s}` | `backup-db.ps1 -Label before-audit-fixes` (153 KB); browser: Home banner "4.3 (6 reviews)" = API, map chips All/Nature/Beach/Historical (Historical → 4 markers), 0 console errors on 11 pages |
| 2026-12-13 | Data-domain CHECKs (#19) + `10_ddl_dcl.sql` (#20) | seed data against the new rules: 0 violations; `build-db.ps1 -Force` **77/77**; `information_schema` 62 CHECKs; `test-api.ps1 -Force` **124/124**; `run-queries.ps1 -Force` **100/100**, Q01–Q96 output unchanged; no `demo_` table or demo role left |
| 2026-12-14 | Full regression | `test-security.ps1` **25/25**; `run-queries.ps1 -Force` again: **100/100**, document byte-identical to the first run; `backup-db.ps1 -Label regression` (154 KB); `restore-db.ps1 -Force` **82/82** (copy dropped); `test-api.ps1 -Force` **124/124** |
| 2026-12-14 | Fresh clone of `db51ebc` into `htdocs\tara-fresh`, INSTALL.md steps | build **77/77**; test-api **124/124** (`-BaseUrl …/tara-fresh/api`); run-queries **100/100**, document identical to the main copy; clone removed |
| 2026-12-14 | Screenshots retaken (13, incl. landing, Map, phpMyAdmin browse + structure) | headless Edge; 0 console errors on every page; Map page shows real tiles after #21 |
| 2026-12-14 | UI refinement pass | scripted audit of 19 page states × 1366/834/390 (headless Edge): 0 console errors (except the deliberate `slug=nowhere` 404), 0 failed requests, 0 overflow/clipping, 0 contrast failures, 0 unlabeled inputs, 0 images without `alt`, 0 heading-level skips, `h1` on every page; small targets only the off-screen honeypot and the label-wrapped register checkbox. Browser flows: login error, Explore search/category/empty, save/unsave (server list checked), review post (keyboard stars) / edit / delete, photo preview + remove, 4-step booking → TPG ref, booking edit (total recomputed ₱4,500) / cancel, Profile "Leave a Review" → form focused, Towns search/empty, Map search/keyboard/popup/empty (12/12 tiles), contact send, register mismatch + 409 duplicate, mobile menu Escape/focus return. `test-api.ps1 -Force` **124/124**; `build-db.ps1 -Force` **77/77** (twice; seeded state restored after the flows); 13 report screenshots retaken (0 console errors); `FINAL-REPORT.md` + Word/PDF regenerated (90 pages; screenshot pages checked) |

| 2026-12-14 | Offline test (Edge with every host except localhost blocked), 10 pages | 0 JavaScript errors, 0 failed local requests; fonts local; only `tile.openstreetmap.org` failed and the map note showed on Home, the spot page and Map; spot page rendered Nearby (4) and reviews (5) |
| 2026-12-14 | Emoji scan over HTML/JS/CSS/PHP after the icon change | 0 hits; star picker: click on the SVG → 3, ArrowRight → 4 with focus moving; promo ✗/✓ messages and time-slot icons drawn as SVG |
| 2026-12-14 | Issue 23 | `test-api.ps1 -Force` **124/124** (`bangus-festival` → `spot_slug` null, `town_slug` set); Profile: festival booking links to its town, no review button |
| 2026-12-14 | Demo rehearsal: phpMyAdmin as `tara_admin` (server 2, only `tara_pangasinan` listed) and `mysql.exe` | duplicate review `INSERT` → `#1062 - Duplicate entry '1-7' for key 'uq_reviews_user_spot'`; `DELETE` Bolinao → 1451 on `fk_tourist_spots_municipality`; `income_class = 9` → 4025 `chk_municipalities_income`; two sessions: plain read 0.04 s, second `FOR UPDATE` → 1205 after 5 s, then succeeds once A commits; Bolinao Falls review posted in the app → `audit_log` row (INSERT, `app_user_id` 1, `tara_app@localhost`) |
| 2026-12-14 | UI audit, 19 page states × 1366/834/390 | clean, except the known: off-screen honeypot and register checkbox (small targets) and the deliberate `slug=nowhere` 404 |
| 2026-12-14 | 13 report screenshots retaken (headless Edge, demo login through the real form) | 0 console errors; Profile shows the 2 seeded bookings |
| 2026-12-16 | MariaDB start after the servers were stopped without a shutdown | InnoDB and Aria crash recovery finished with no errors |
| 2026-12-16 | Final regression | `build-db.ps1 -Force` **77/77**; `test-api.ps1 -Force` **124/124**; `test-security.ps1` **25/25**; `run-queries.ps1 -Force` **100/100**, `03-QUERY-PACK.md` byte-identical; offline test again with the 14 photos: 10 pages, 0 errors, only tiles failed; town headers at 375 px readable, no overflow |
| 2026-12-16 | Fresh clone of the pushed fork (`96cb8f5`) into `htdocs\tara-fresh`, INSTALL.md steps (random `tara_app` password, port 3307) | build **77/77**; test-api **124/124** (`-BaseUrl …/tara-fresh/api`); run-queries **100/100**, `03-QUERY-PACK.md` identical (clean `git status`); `municipality.html?slug=bolinao`: header photo, 5 spots, 0 console errors; clone removed, main database rebuilt (**77/77**) so `tara_app` has this checkout's password again |

## 7. Next action

1. James reviews the docs, in this order: [06-DEMO-SCRIPT.md](06-DEMO-SCRIPT.md), [INSTALL.md](INSTALL.md), [FINAL-REPORT.md](FINAL-REPORT.md), [../../CREDITS.md](../../CREDITS.md).
2. ~~Shouma merges https://github.com/shousrn/tara-pangasinan-dba/pull/1~~ **Done 2026-12-18.** Before merging, the checklist ran on Shouma's laptop (XAMPP MariaDB 10.4.32, port 3306): build 77/77, test-api 124/124, run-queries 100/100 (`03-QUERY-PACK.md` byte-identical), test-security 25/25, restore 82/82, phpMyAdmin `tara_admin` server added. Fixed in the demo script: Dagupan City is in the 4th District, not the 2nd.
3. By Friday 2026-12-18: set up Shouma's laptop with the "On the presentation laptop" checklist in [06-DEMO-SCRIPT.md](06-DEMO-SCRIPT.md), test a phone hotspot for the maps, and run the whole demo once.
4. Presentation: Saturday 2026-12-19. Submit `docs/DBA/submission/Tara-Pangasinan-DBA-Final-Report.pdf` (or the .docx) in the format the instructor asks for.
5. After Saturday: delete the backups (`backups/`, `C:\xampp\mysql\data_backup_20261213_aria`, branch `backup/before-reauthor-20261213`).
6. Slides are on hold.

The Word file is regenerated from `FINAL-REPORT.md` with a local converter (Node + the `docx` library, outside the repo, since the project has no package manager); if the Markdown changes, ask for a new export.
