# CLAUDE.md — Tara Pangasinan (DBA)

Orientation for Claude Code and any contributor: what the project is now, what to read first, and the conventions to preserve. Human-facing overview: [README.md](README.md).

---

## 1. Project Overview

**Tara Pangasinan** is a tourism web app for Pangasinan Province. It started as our Web Development (COMP-20163) project and is now being **redeveloped for Database Administration** (BSCS 4-3, PUP CCIS). The focus is the database: a normalized (3NF), secured, query-ready MariaDB schema organized as **Province → District → Municipality → spots / delicacies / festivals**. The web app is the way to show it working.

| Member | Role |
|---|---|
| Bacolor, James Clark | Frontend Lead & UI/UX |
| Caole, Stephanie | UI/UX Designer |
| Guarin, Pauline | Documentation Lead |
| Soriano, Shouma King | Backend Lead & UI/UX Designer |

**Status (2026-12-18):** The v2 database (`sql/00`–`09`, 62 CHECK constraints), its tests, the API migration, the Towns pages (municipality-first navigation), the 100-query pack (`sql/queries/01`–`10`), backup/restore scripts, the Phase 7 regression/fresh-clone tests and the Phase 8 submission docs (`docs/DBA/FINAL-REPORT.md`) are done, plus the presentation prep (offline except map tiles, SVG icons, town photos with credits in `CREDITS.md`, phpMyAdmin `tara_admin` login, rehearsed demo script). They were merged into `dba/v2-database` on `shousrn/tara-pangasinan-dba` (PR #1) on 2026-12-18, after the full test run passed on the presentation laptop, and `main` (the default branch) was fast-forwarded to it the same day. Live progress: [docs/DBA/SOLO_COMPLETION_PLAN.md](docs/DBA/SOLO_COMPLETION_PLAN.md). Rebuild + DB tests: `scripts/build-db.ps1 -Force`; API tests: `scripts/test-api.ps1 -Force` (rebuilds the DB before and after); query pack + `docs/DBA/03-QUERY-PACK.md`: `scripts/run-queries.ps1 -Force`; backup: `scripts/backup-db.ps1`, restore + verify: `scripts/restore-db.ps1` (default target `tara_pangasinan_restore`); data dictionary + ERD: `php scripts/gen-data-dictionary.php` (reads `information_schema`, so rebuild first); final report: `php scripts/build-report.php`. Catalog additions (19 sourced items, photos in `assets/images/added/`, credits in `CREDITS.md`): `sql/03b_seed_catalog_added.sql`. Hand-run test cases for phpMyAdmin: `sql/tests/try_it.sql` → `docs/DBA/07-TEST-SHEET.md` via `php scripts/build-test-sheet.php`. Full pre-presentation checklist: `docs/DBA/08-TEST-CHECKLIST.md`; database review and study guide: `docs/DBA/09-DB-REVIEW.md`.

---

## 2. Read First

1. **[docs/DBA/DBA_REDEVELOPMENT_HANDOFF.md](docs/DBA/DBA_REDEVELOPMENT_HANDOFF.md)** is the source of truth for all database work: the v1 audit, v2 table specs, views/routines/triggers, security, the query pack, the phased plan (section 9) and default decisions (section 12). **Where it conflicts with anything else, the handoff wins.**
2. **[docs/DBA/data/README.md](docs/DBA/data/README.md)**: the sourced CSVs (6 districts, 48 municipalities, 144 census rows, content candidates). Generate seeds from these; don't re-research or invent figures.
3. [docs/webdev/](docs/webdev/README.md) is the archive of the web-dev phase. It's useful for how the v1 code works, but its schema and setup steps are superseded.

---

## 3. Hard Constraints

- **No frameworks, no build step, no package managers.** Vanilla HTML/CSS/JS; native PHP 8 + PDO; served directly by Apache (XAMPP).
- **GET/POST only.** Every mutation is `POST`.
- **PDO prepared statements only.** Never concatenate user input into SQL. Keep `PDO::ATTR_EMULATE_PREPARES => false`.
- **`password_hash()` / `password_verify()` only.** Never store, log or compare plaintext passwords. Never write `password_hash` values into the audit log.
- **Target MariaDB 10.4 (XAMPP).** No `JSON_ARRAYAGG`, no `INSERT … RETURNING`, no system-versioned tables. Keep SQL portable to MySQL 8 where the handoff says so (section 11).
- **Never invent data.** Figures come from `docs/DBA/data/` or stay `NULL`.
- **Expected query results must be real output** captured by running the query against the seeded DB, never typed by hand.
- **Keep the slug-based API contract.** The DB uses integer surrogate keys; APIs still accept and return slugs (`hundred-islands`).

---

## 4. Local Environment

- Use XAMPP's own tools: `C:\xampp\mysql\bin\mysql.exe` and `mysqldump.exe`. The `mysql` on PATH may be a **MySQL 8** client, which doesn't match the XAMPP MariaDB server.
- Always pass `--default-character-set=utf8mb4`. Run scripts with `mysql … -e "source C:/full/path/file.sql"`, and take dumps with `--result-file=…`.
- **Never pipe or redirect SQL through PowerShell** (`>`, `Get-Content | mysql`). That's how `sql/seed-spots.sql` became UTF-16 and a copy got garbled (`₱` → `Γé▒`). The clean catalog source is `data/spots.json`.
- If MySQL isn't running, ask the user to start it from the XAMPP Control Panel.
- Demo account: `demo@panel.test` / `panelpass1`.

---

## 5. Project Structure

```
tara-pangasinan/
├── api/            auth/, bookings/, contact/, delicacies/, festivals/, locations/, profile/, promos/, reviews/, saved/, spots/ — JSON endpoints
├── assets/         icons/, images/ (photos by category, spots/, reviews/ uploads)
├── components/     navbar.html, footer.html (injected by js/components.js)
├── config/         database.php (local credentials)
├── css/, js/       api.js (Api.get/Api.post), components.js, main.js (page controllers)
├── data/           spots.json — clean UTF-8 seed source, never fetched by the browser
├── docs/
│   ├── DBA/        handoff + data/ (current project)
│   └── webdev/     web-dev archive
├── includes/       auth.php, db.php, db_errors.php, response.php, session.php, validation.php;
│                   shared per area: spots.php, bookings.php, promos.php, reviews.php, locations.php
├── scripts/        build-db.ps1, backup-db.ps1, restore-db.ps1, test-security.ps1, test-api.ps1, run-queries.ps1 (PowerShell, XAMPP client);
│                   gen-data-dictionary.php, build-report.php (docs generators, XAMPP PHP)
├── sql/            v1 scripts today; v2 scripts (00–09, queries/, tests/) per handoff section 8
└── *.html          app pages
```

---

## 6. Request Pipeline and API Conventions

```
click → js/main.js → Api.get/Api.post (js/api.js) → /api/<module>/<action>.php
      → includes/session.php → auth.php (require_login) → validation.php
      → PDO prepared statements → response.php (json_success / json_error) → DOM update
```

- **Envelope:** `{ "success": true, "data": …, "message": … }` or `{ "success": false, "error": …, "code": …, "details": … }`.
- **`json_error()` is polymorphic:** if the second argument is an `int`, it's the HTTP status (`json_error('Not found.', 404)`). Don't "tidy" this; about 35 call sites rely on it.
- **Ownership checks return 404, not 403**, to prevent ID enumeration.
- **Server-side recomputation:** booking totals are always recomputed from DB prices; client totals are ignored. In v2, spot ratings come from a view, so the old `UPDATE spots SET rating…` blocks are removed.
- **Transactions** for any multi-statement write. Uploaded review photos are unlinked when the transaction rolls back.
- DB errors become clean JSON via `includes/db_errors.php`: 1062 → 409, 1451/1452 → 409/422, 4025 (CHECK) → 422, 1644 (trigger `SIGNAL`) → 422, procedure errnos 50404/50409/50422 → 404/409/422. `includes/db.php` installs it as the exception handler, so an uncaught exception still returns JSON (500, details only in the server log). Use `json_db_error($e)` when an endpoint catches a `PDOException` itself. Never echo raw SQL errors.
- The app connects as `tara_app` (least privilege, `sql/09_security.sql`), never root. A query that needs a new privilege fails with 1142: add the grant to `09_security.sql`, don't widen the account by hand.
- `includes/db.php` sets `@app_user_id` for the audit triggers; call `db_set_app_user($pdo)` again right after login/registration changes the session user.

---

## 7. Database

- **v1 (current, being replaced):** 14 tables in `sql/schema.sql`. Known problems are audited in handoff section 3.
- **v2 (target):** 29 tables per handoff section 4.3. Integer surrogate keys + `slug` candidate keys, `<entity>_id` naming, snake_case plural table names, named constraints (`fk_…`, `chk_…`), `utf8mb4_unicode_ci`.
- Build order: schema → seeds → views → routines → **triggers after seeds** → security (handoff section 4.8).
- Catalog CRUD (municipalities, spots, delicacies, festivals, tours) happens in phpMyAdmin as the admin DB account. No admin UI is planned.

---

## 8. Frontend Conventions

- Script order on every page: `api.js` → `components.js` → `main.js` → inline scripts.
- Navbar/footer live only in `components/`. Don't inline them.
- Render user text with `.textContent` or `escapeHtml()`. Never `innerHTML = userInput`.
- `Api.post` accepts `FormData` for uploads (reviews with photos).
- **Design system: [docs/DESIGN.md](docs/DESIGN.md)** (tokens in `css/global/variables.css`, shared components in `css/global/components.css`). Use its tokens, type roles, components and breakpoints; no new hex values, `alert()` or inline styles for static markup. Check pages at 1366/834/390 px.
- Keep visual changes within that system: the instructor grades the database, not the visuals.

---

## 9. Pitfalls Already Hit

1. **Encoding:** see section 4. Verify with `SELECT … WHERE description LIKE '%Γ%'` returning 0 rows.
2. **Column drift:** canon is snake_case (`first_name`, `reference`). camelCase in PHP/JS SQL is a bug.
3. **`localStorage`:** only `tara_session` (a UI mirror) is allowed. Profile, bookings and saved spots come from the API.
4. **Script load order:** inline `Api.*` calls before `api.js` loads throw `ReferenceError`.
5. **Seeds with `NOW()`** make expected results drift. v2 seeds use fixed timestamps.
6. **Web-exposed files:** `sql/`, `config/`, `docs/` must be denied over HTTP (handoff Phase 0).
