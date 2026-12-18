# Tara Pangasinan — Database Administration Project

**A tourism database for Pangasinan Province, with a web app on top**

> Database Administration · BSCS 4-3
> Polytechnic University of the Philippines · College of Computer and Information Sciences

---

## Group Members

| Member | Role |
|---|---|
| Bacolor, James Clark | Frontend Lead & UI/UX |
| Caole, Stephanie | UI/UX Designer |
| Guarin, Pauline | Documentation Lead |
| Soriano, Shouma King | Backend Lead & UI/UX Designer |

---

## About the Project

**Tara Pangasinan** began as our Web Development project: a tourism site where visitors browse destinations, write reviews, save spots and book tours. For **Database Administration**, we are rebuilding its database to apply DBA fundamentals, while the web app stays as the way to see the database working.

The redevelopment follows our instructor's consultation:

- **Start from the general, then go specific.** Data is organized as **Province → District → Municipality/City**. Each town then has its **tourist spots, delicacies, festivals and activities**, so every record has a location.
- **Proper normalization (1NF → 3NF).** The original schema is audited and rebuilt, adding the entities that were missing.
- **Capable of many kinds of queries, especially CRUD,** with a ready query pack and its expected results.
- **Security at the database level.** Least-privilege accounts, roles and an audit trail.
- **No separate admin screen.** Catalog data is managed directly in the DBMS (phpMyAdmin).

The name *"Tara"* is Filipino for *"Let's go."*

---

## Status

| Stage | State |
|---|---|
| Consultation and redevelopment plan | ✔ Done: [`docs/DBA/DBA_REDEVELOPMENT_HANDOFF.md`](docs/DBA/DBA_REDEVELOPMENT_HANDOFF.md) |
| Reference dataset (districts, municipalities, census) | ✔ Done: [`docs/DBA/data/`](docs/DBA/data/README.md) |
| Prep, normalization write-up, v2 schema (29 tables), sourced seeds | ✔ Done |
| Views, stored routines, triggers, least-privilege security | ✔ Done |
| API and pages on the v2 database (Towns pages: Province → District → Municipality) | ✔ Done |
| Query pack: 100 queries with their real output | ✔ Done: [`docs/DBA/03-QUERY-PACK.md`](docs/DBA/03-QUERY-PACK.md) |
| Backup/restore, regression and fresh-clone tests | ✔ Done |
| Final report (title page, background, ERD, data dictionary, queries, screenshots) | ✔ Done: [`docs/DBA/FINAL-REPORT.md`](docs/DBA/FINAL-REPORT.md) |

Last full check (2026-12-14): build 77/77, API 124/124, query pack 100/100, restore 82/82, and a fresh clone passing all three. Details: [`docs/DBA/SOLO_COMPLETION_PLAN.md`](docs/DBA/SOLO_COMPLETION_PLAN.md).

---

## The Database at a Glance

| | v1 (web-dev) | v2 (DBA) |
|---|---|---|
| Tables | 14 | 29 |
| Location model | Free-text `location` ("Alaminos" vs "Alaminos City") | `provinces` → `districts` → `municipalities`, linked by foreign keys |
| Content types | Spots, food and festivals mixed in one table | `tourist_spots`, `delicacies`, `festivals`, `activities` |
| Normal form | Several 1NF/3NF violations (JSON lists in a column, transitive dependencies, stored aggregates) | 3NF, with each fix documented |
| Integrity | One CHECK constraint | CHECK constraints, named FKs with deliberate `RESTRICT` / `CASCADE` / `SET NULL`, triggers |
| Access | App connects as `root` | Separate app, read-only and admin accounts with least privilege |

**DBA concepts covered:** normalization, keys (surrogate, natural, candidate, composite), integrity constraints, CRUD, joins/aggregates/subqueries, CTEs and window functions, views, stored procedures and functions, triggers, auditing, transactions and locking, indexing with `EXPLAIN`, user accounts/roles/`GRANT`, and backup and recovery.

### Reference dataset

[`docs/DBA/data/`](docs/DBA/data/README.md) holds sourced CSVs for all **6 legislative districts and 48 LGUs** (44 municipalities + 4 cities). It includes town facts (type, income class, area, barangays, ZIP, coordinates), **2015 / 2020 / 2024 census** populations, and 126 spot/delicacy/festival candidates. The town rows add up exactly to the published province totals, e.g. 3,188,540 people in 2024, 5,450.59 km² and 1,364 barangays.

---

## Technology Stack

| Layer | Technology |
|---|---|
| Database | MariaDB 10.4 (XAMPP), InnoDB, `utf8mb4_unicode_ci` |
| Administration | phpMyAdmin, MariaDB command-line client |
| Server logic | PHP 8 with PDO (prepared statements only) |
| Client | HTML5, CSS3, vanilla JavaScript, Fetch API |
| Map | Leaflet.js + OpenStreetMap |

No frameworks, no build step, no package managers. The project runs on a stock XAMPP install.

---

## Getting Started

1. Clone the project into your web root, e.g. `C:\xampp\htdocs\tara-pangasinan\`. (Anywhere else works too, with the Apache alias in [`docs/DBA/setup/httpd-tara.conf.example`](docs/DBA/setup/httpd-tara.conf.example).)
2. Start **Apache** and **MySQL** from the XAMPP Control Panel.
3. Copy `config/database.example.php` to `config/database.php`. Choose a password for `tara_app`, and change `port` if your MariaDB doesn't listen on 3306.
4. Build the database. This drops and recreates `tara_pangasinan`, runs `sql/00`–`09`, then all tests; expect `77 checks: 77 PASS, 0 FAIL`:
   ```powershell
   powershell -ExecutionPolicy Bypass -File scripts\build-db.ps1
   ```
5. Open `http://localhost/tara-pangasinan/` (or your clone's folder name).

Optional checks: `scripts\test-api.ps1 -Force` (every endpoint), `scripts\run-queries.ps1 -Force` (the 96-query pack). Backups: `scripts\backup-db.ps1`, then `scripts\restore-db.ps1` (restores into `tara_pangasinan_restore` and verifies it).

Use XAMPP's own client tools (`C:\xampp\mysql\bin\mysql.exe`, `mysqldump.exe`) with `--default-character-set=utf8mb4`. Don't pipe `.sql` files through PowerShell: it re-encodes them and breaks characters like `₱` and `–`.

**Demo account:** `demo@panel.test` / `panelpass1` (from the demo seed).

---

## Project Structure

```
tara-pangasinan/
├── api/              PHP endpoints (JSON), grouped by module
├── assets/           Icons and destination photos
├── components/       Shared navbar and footer
├── config/           Database credentials
├── css/, js/         Frontend styles and scripts
├── data/spots.json   Clean UTF-8 source for the catalog seed
├── docs/
│   ├── DBA/          Current project: redevelopment plan + reference dataset
│   └── webdev/       Archive of the Web Development deliverables
├── includes/         Shared PHP helpers (PDO, sessions, validation, responses)
├── sql/              v2 database scripts 00–09, queries/ (96-query pack), tests/ (v1 scripts kept for reference)
└── *.html            App pages
```

---

## Documentation

| Document | Purpose |
|---|---|
| [`docs/DBA/DBA_REDEVELOPMENT_HANDOFF.md`](docs/DBA/DBA_REDEVELOPMENT_HANDOFF.md) | The full plan: v1 audit, v2 schema, query pack, security, phases |
| [`docs/DBA/data/README.md`](docs/DBA/data/README.md) | Dataset sources, verification and conflict notes |
| [`docs/DBA/FINAL-REPORT.md`](docs/DBA/FINAL-REPORT.md) | The submission report (generated by `scripts/build-report.php` from `docs/DBA/report/REPORT.template.md`) |
| [`docs/DBA/INSTALL.md`](docs/DBA/INSTALL.md) | Installation on XAMPP, step by step |
| [`docs/DBA/01-NORMALIZATION.md`](docs/DBA/01-NORMALIZATION.md) – [`06-DEMO-SCRIPT.md`](docs/DBA/06-DEMO-SCRIPT.md) | Normalization, [data dictionary](docs/DBA/02-DATA-DICTIONARY.md), [query pack with real output](docs/DBA/03-QUERY-PACK.md), [security](docs/DBA/04-SECURITY.md), [backup and recovery](docs/DBA/05-BACKUP-RECOVERY.md), demo script |
| [`docs/DBA/ERD.md`](docs/DBA/ERD.md) | Entity-relationship diagrams (Mermaid source; PNGs in `docs/DBA/erd/`) |
| [`docs/webdev/`](docs/webdev/README.md) | Web Development phase: architecture, modules, defense materials |
| [`CLAUDE.md`](CLAUDE.md) | Orientation and conventions for contributors and AI assistants |

---

## Acknowledgments

- **Philippine Statistics Authority** census figures, via **PhilAtlas**, and **Wikipedia** municipality articles, for the reference dataset. Sources are listed per file in `docs/DBA/data/`.
- **Leaflet** and **OpenStreetMap** contributors for the map (ODbL).
- **Unsplash** photographers whose images appear in destination galleries, used under the Unsplash License.
- Our Web Development and Database Administration instructors at PUP CCIS for their feedback.

---

## Academic Use

This project is submitted in partial fulfillment of the Database Administration course requirements at the Polytechnic University of the Philippines. It builds on our earlier Web Development (COMP-20163) project. It is not intended for commercial use.

*Tara! Let's go explore Pangasinan.*
