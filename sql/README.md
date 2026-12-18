# sql/ — setup, build order, and how to continue

Practical reference for this folder: what each file is, the order to run
them in, and the commands to use. For *project* status (what's done, what's
not, open decisions) see [docs/DBA/SESSION_HANDOFF.md](../docs/DBA/SESSION_HANDOFF.md).
For the *target design* (why the schema looks like this) see
[docs/DBA/DBA_REDEVELOPMENT_HANDOFF.md](../docs/DBA/DBA_REDEVELOPMENT_HANDOFF.md).

## Prerequisites

- XAMPP's MariaDB running (start it from the XAMPP Control Panel if
  `mysql.exe` below refuses to connect).
- **Use XAMPP's own client, not whatever `mysql` resolves to on PATH.**
  This machine also has a MySQL 8 client on PATH, which is a different
  product from the MariaDB 10.4 server XAMPP runs — mixing them causes
  confusing errors. Always use the full path:
  ```
  C:\xampp\mysql\bin\mysql.exe
  ```
- Always pass `--default-character-set=utf8mb4`. Every file in here is
  UTF-8 and contains `₱`, `–` and other non-ASCII characters; without this
  flag the client's own default charset can mangle them on the way in.

## ⚠️ Never pipe a `.sql` file through PowerShell

```powershell
# DON'T — this is exactly how sql/legacy/seed-spots.sql became UTF-16 and
# "₱" turned into "Γé▒" the first time around.
Get-Content file.sql | & C:\xampp\mysql\bin\mysql.exe ...
mysql.exe ... < file.sql
```

Always use MySQL's own `source` command instead, with a full Windows-style
path (forward slashes are fine):

```powershell
C:\xampp\mysql\bin\mysql.exe --default-character-set=utf8mb4 -u root -e "source C:/Users/Shouma/Desktop/Shouma/htdocs/tara-pangasinan/sql/01_schema.sql"
```

This applies to every `source` command below — swap in the absolute path on
whatever machine you're running on.

## Build order

Run these **in order**, every time you rebuild from scratch:

| # | File | What it does | Depends on |
|---|---|---|---|
| 1 | `00_database.sql` | `DROP DATABASE IF EXISTS` + `CREATE DATABASE tara_pangasinan` (utf8mb4) | — |
| 2 | `01_schema.sql` | All 29 tables, named FKs/CHECKs, indexes | `00` |
| 3 | `02_seed_reference.sql` | Province, districts, 48 municipalities, 144 census rows, categories, time_slots, addons, promos, tour_badges | `01` |
| 4 | `03_seed_catalog.sql` | 14 tourist_spots, 5 delicacies, 5 festivals, activities, fees, images, tips, junction tables (generated from `data/spots.json`) | `02` |
| 4b | `03b_seed_catalog_added.sql` | 11 more spots, 3 delicacies, 5 festivals from `docs/DBA/data/content_candidates.csv`, hand-written with a source page per row (25 spots, 8 delicacies, 10 festivals in total) | `03` |
| 5 | `04_seed_tours.sql` | 24 tours, tour_spots, tour_inclusions | `02` |
| 6 | `05_seed_demo.sql` | 10 users, 40 reviews, saved_spots, 15 bookings, booking_addons, contact_messages | `02`, `03`, `04` |
| 7 | `06_views.sql` | 8 views (`v_spot_cards`, `v_municipality_directory`, `v_district_summary`, …) | `01` |
| 8 | `07_routines.sql` | `fn_distance_km`, `sp_nearby_spots`, `sp_cancel_booking`, `sp_sales_report` | `06` |
| 9 | `08_triggers.sql` | Booking/review rules + audit triggers. **Must run after the seeds** (demo bookings have past dates the date trigger rejects) | `05` |
| 10 | `09_security.sql` | Roles + accounts `tara_app` / `tara_report` / `tara_admin` (least privilege). Runs as `root`; the build then sets `tara_app`'s password from `config/database.php` | `08` |
| — | `tests/verify.sql` | Read-only PASS/FAIL checks (data, views, routines, triggers exist) | all |
| — | `tests/behavior.sql` | Trigger/procedure tests inside rolled-back transactions | all |
| — | `../scripts/test-security.ps1` | Logs in as each account; allowed vs denied statements (1142/1143/1044) | `09` |

### One-shot rebuild

```powershell
powershell -ExecutionPolicy Bypass -File scripts\build-db.ps1 -Force
```

It runs every file above in order with the client's `source` command (never
piped), skips files not written yet, reads the port from
`config/database.php`, then runs both test files and prints
`N checks: N PASS, 0 FAIL`. Exit code 1 on any FAIL. Without `-Force` it asks
before dropping the database. As of 2026-12-14: **77 checks, all PASS**.

> Port note: on a machine where MySQL 8 already uses 3306, XAMPP's MariaDB can
> run on 3307 (see `docs/DBA/SOLO_COMPLETION_PLAN.md` §2). Then add
> `--port=3307` to the manual commands in this file, or create
> `C:\xampp\mysql\my.ini` with `[client] port=3307`.

## Folder map

```
sql/
├── 00_database.sql, 01_schema.sql     schema (Phase 2)
├── 02_seed_reference.sql ... 05_seed_demo.sql   seeds (Phase 3)
├── 06_views.sql, 07_routines.sql,     views, routines, triggers (Phase 4)
│   08_triggers.sql
├── 09_security.sql                     roles, accounts, grants (Phase 5)
├── queries/
│   ├── 01_crud.sql                     Q01–Q17  CRUD + the five integrity errors
│   ├── 02_joins.sql                    Q18–Q25
│   ├── 03_aggregates.sql               Q26–Q36  incl. province totals derived from towns
│   ├── 04_subqueries.sql               Q37–Q44
│   ├── 05_advanced.sql                 Q45–Q54  window functions, CTE, CASE, UNION, dates
│   ├── 06_views_routines.sql           Q55–Q69
│   ├── 07_transactions.sql             Q70–Q75  savepoints, two-session isolation + lock demos
│   ├── 08_security.sql                 Q76–Q85  grants, runs as each account, audit
│   ├── 09_performance.sql              Q86–Q96  EXPLAIN, FULLTEXT, utf8mb4
│   └── 10_ddl_dcl.sql                  Q97–Q100 ALTER/INDEX/TRUNCATE, GRANT/REVOKE on scratch objects
├── tests/
│   ├── verify.sql                      38 read-only checks
│   └── behavior.sql                    14 trigger/procedure/constraint tests (rolled back)
└── legacy/                             v1 schema/seeds, archived read-only —
                                         never run these against the live DB;
                                         they're the "before" for the presentation
```

`scripts/gen_reference_seed.php` and `scripts/gen_catalog_seed.php` (one
level up, in `scripts/`) are what *generated* `02_seed_reference.sql` and
`03_seed_catalog.sql`. Don't hand-edit those two seed files directly — edit
the CSVs in `docs/DBA/data/` or the `$OVERRIDES` table in
`gen_catalog_seed.php`, then regenerate:

```powershell
cd C:\Users\Shouma\Desktop\Shouma\htdocs\tara-pangasinan
php scripts/gen_reference_seed.php > sql/02_seed_reference.sql
php scripts/gen_catalog_seed.php > sql/03_seed_catalog.sql
```

`04_seed_tours.sql` and `05_seed_demo.sql` are hand-written (not generated) —
edit them directly.

## Running the query pack

The normal way: `scripts/run-queries.ps1 -Force` rebuilds the database, runs every
query, checks each `-- Expected:` line (row count and error numbers) against the
real output, and regenerates `docs/DBA/03-QUERY-PACK.md`. By hand, run a file after
a full rebuild with `--table` (and `--force`, so the intended errors don't stop it):

```powershell
C:\xampp\mysql\bin\mysql.exe --default-character-set=utf8mb4 -u root -P 3307 tara_pangasinan --table --force -e "source C:/.../sql/queries/01_crud.sql"
```

Queries that are **supposed to fail** say so in their `Expected:` line (for example
Q04: error 1451, deleting a municipality that still has tourist spots). A new
query needs the `-- ── Qnn · Title ──` / `-- Concept:` / `-- Expected:` header, an
`ORDER BY`, and — if it writes — `START TRANSACTION … ROLLBACK`, so the pack can be
re-run without changing the seeded data. Never print `NOW()`, `CURDATE()` or a new
AUTO_INCREMENT id (they change between runs). **Never type an expected result by
hand: rerun the script.**

## Continuing the work

All phases are done. Where things stand, what was verified and what is left are in
`docs/DBA/SOLO_COMPLETION_PLAN.md`. Before changing anything, rebuild with the steps
above so you work against a known-good state, and add a check to `tests/` for
whatever you add.
