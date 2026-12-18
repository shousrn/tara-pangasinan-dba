<!--
  Template of docs/DBA/FINAL-REPORT.md. Edit this file, then rebuild:
    C:\xampp\php\php.exe scripts\build-report.php
  Directives, each alone on a line, written as an HTML comment:
    include: FILE       the whole of docs/DBA/FILE, minus its title and header
                        note, with every heading moved down one level
    queries: Q01 Q02    those query sections of 03-QUERY-PACK.md, with their
                        real captured output
  build-report.php drops this note from the output.
-->
<div align="center">

# Tara Pangasinan

## A Normalized Tourism Database for the Province of Pangasinan

**Final Project in Database Administration**

BSCS 4-3 · College of Computing and Information Sciences
Polytechnic University of the Philippines

| Member | Role |
|---|---|
| Bacolor, James Clark | Frontend Lead & UI/UX |
| Caole, Stephanie | UI/UX Designer |
| Guarin, Pauline | Documentation Lead |
| Soriano, Shouma King | Backend Lead & UI/UX Designer |

December 2026

</div>

---

## Contents

1. Background
2. Objectives and Scope
3. System Overview
4. Entity-Relationship Diagram
5. Normalization
6. Data Dictionary
7. Queries and Results
8. User Interface
9. Security
10. Backup and Recovery
11. Testing Summary
12. Installation
13. Limitations and Future Work

---

## 1. Background

Pangasinan is a province in Region I (Ilocos Region) with its capital at Lingayen. It has **48 local government units** (44 municipalities and 4 cities) in **6 congressional districts**, **1,364 barangays** and **5,450.59 km²** of land, and counted **3,188,540 people** in the 2024 census. These figures are not typed into this report: each one is a `SUM()` over the 48 town rows of the database (queries Q28 and Q29, section 7). They match the published PSA totals.

**Tara Pangasinan** began as our Web Development (COMP-20163) project: a tourism web app where visitors browse spots, read and write reviews, save favourites and book guided tours. Its database (version 1, 14 tables) did its job for the web app. It was not designed as a database, though. An audit found 24 problems, including:

- **Packed values.** Entrance fees were stored as text such as `"₱200 Adults / ₱100 Children"` and tour inclusions as a JSON array in one column (1NF violations).
- **Transitive dependencies.** A tour's badge colour depended on its badge, not on the tour (3NF).
- **No locations.** Places were free text (`"Alaminos City"` in one row, `"Alaminos"` in another), with no list of towns.
- **Stored ratings that had drifted** from the reviews they summarised.
- **Weak integrity.** One `CHECK` constraint in the whole schema.
- **No security.** The app connected as `root` with no password, and nothing recorded who changed what.

For Database Administration, the instructor asked us to keep the app but make the database the focus:

- proper normalization from 1NF to 3NF;
- support for different queries, especially CRUD;
- organise content geographically, from the province down to its towns and only then to tourist spots, delicacies and activities;
- some security.

Database version 2, described in this report, is that redevelopment. It has 29 tables in 3NF, organised as **Province → District → Municipality → tourist spots / delicacies / festivals / tours**, with constraints, views, stored routines, triggers, least-privilege accounts, an audit trail, and tested backup and recovery. The web app runs on it unchanged in look, with new pages for browsing by district and town.

## 2. Objectives and Scope

**Objectives**

1. Redesign the database in **third normal form**, documenting the walk from the unnormalized record to 3NF and every table's reason to exist.
2. Model the **geographic hierarchy** of Pangasinan with real, sourced data: 6 districts, 48 towns and 144 census figures, with no invented values.
3. Enforce **integrity in the database itself**: primary, foreign and unique keys, `CHECK` constraints and triggers, so the rules hold for every client, not just the web app.
4. Provide a **query pack** of 100 queries (CRUD for every main entity, joins, aggregates, subqueries, window functions, views, routines, transactions, security, performance, and DDL/DCL), each with its real output.
5. **Secure** the database: least-privilege roles and accounts, column-level privileges, an audit trail the app cannot tamper with, and a hardened application layer.
6. Make the data **recoverable**: scripted backup and restore that prove the restored data is identical.

**Scope**

- MariaDB 10.4 (XAMPP), kept portable to MySQL 8 where practical.
- The existing web app (HTML/CSS/JavaScript + PHP 8/PDO), migrated to the new schema with its slug-based API kept.
- Catalog management (towns, spots, delicacies, festivals, tours) is done in phpMyAdmin by the admin account. The instructor confirmed that no admin screen is needed.
- Tourism content: the original app’s 14 spots, 5 delicacies, 5 festivals and 24 tours, plus 19 sourced additions (11 spots, 3 delicacies, 5 festivals; `sql/03b_seed_catalog_added.sql`) so that every district has tourist spots: 25 spots, 8 delicacies and 10 festivals in all. About 90 further sourced candidates remain in `docs/DBA/data/content_candidates.csv`.

## 3. System Overview

```text
Browser (HTML/CSS/JS)
   │  fetch(): GET for reads, POST + JSON for every change
   ▼
PHP API  (api/<module>/<action>.php)
   │  session → login check → input validation → PDO prepared statements
   │  connects as tara_app (least privilege), sets @app_user_id for the audit triggers
   ▼
MariaDB 10.4: database tara_pangasinan
   29 tables · 8 views · 1 function + 3 procedures · 12 triggers · 3 roles/accounts
```

| Layer | Technology | Notes |
|---|---|---|
| Database | MariaDB 10.4.32 (XAMPP 8.2.12) | InnoDB, `utf8mb4_unicode_ci` throughout |
| Server side | PHP 8.2 with PDO, Apache 2.4 | JSON API, 28 endpoints, no framework |
| Client side | HTML, CSS, vanilla JavaScript; Leaflet + OpenStreetMap for maps | No build step |
| Administration | phpMyAdmin (as `tara_admin`), PowerShell scripts with XAMPP's `mysql.exe` / `mysqldump.exe` | Build, test, query pack, backup, restore |

The database is built by one script, `scripts/build-db.ps1`, which runs the SQL files in order:

| File | Contents |
|---|---|
| `00_database.sql` | `CREATE DATABASE tara_pangasinan` (utf8mb4) |
| `01_schema.sql` | 29 tables with keys, constraints, indexes and comments |
| `02`–`05` seeds | reference data (geography, census, lookups), catalog, tours, demo users/reviews/bookings with fixed timestamps |
| `06_views.sql` | 8 views |
| `07_routines.sql` | `fn_distance_km`, `sp_nearby_spots`, `sp_cancel_booking`, `sp_sales_report` |
| `08_triggers.sql` | 3 validation triggers + 9 audit triggers, created after the seeds |
| `09_security.sql` | roles, accounts, grants |
| `tests/verify.sql`, `tests/behavior.sql` | 51 automated checks, plus 25 privilege checks from `test-security.ps1` |

## 4. Entity-Relationship Diagram

The diagrams are generated from the live database's `information_schema` (`scripts/gen-data-dictionary.php`), so they show exactly the schema that builds. The Mermaid source is in [ERD.md](ERD.md).

**Overview (keys, names and slugs)**

![ERD overview](erd/erd-overview.png)

The full diagram is split by area so every attribute stays readable. Each area shows its own tables in full; tables it links to in another area appear with their keys only.

**Geography**

![ERD: geography](erd/erd-geography.png)

**Catalog**

![ERD: catalog](erd/erd-catalog.png)

**Users and engagement**

![ERD: users and engagement](erd/erd-users.png)

**Tours and bookings**

![ERD: tours and bookings](erd/erd-tours.png)

**Other (contact, audit, login throttling)**

![ERD: other](erd/erd-other.png)

How to read it: each line is one foreign key, labelled with the FK column. `||` exactly one, `o|` zero or one, `}o` zero or many. All relationships are one-to-many; many-to-many relationships go through junction tables (`spot_activities`, `festival_activities`, `saved_spots`, `tour_spots`, `booking_addons`).

## 5. Normalization

<!-- include: 01-NORMALIZATION.md -->

## 6. Data Dictionary

<!-- include: 02-DATA-DICTIONARY.md -->

## 7. Queries and Results

The full query pack has **100 queries** in `sql/queries/01`–`10`, documented with their real output in [03-QUERY-PACK.md](03-QUERY-PACK.md). `scripts/run-queries.ps1` rebuilds the database, runs every query, checks each result against its stated expectation, and writes that document. The last run gave 100/100 PASS, and two consecutive runs produced byte-identical output. Queries that change data run inside `START TRANSACTION … ROLLBACK`, so the pack can run any number of times.

A selection follows, one or more per DBA concept. Every output below is copied by `scripts/build-report.php` from 03-QUERY-PACK.md, which holds the captured client output.

### 7.1 CRUD and integrity

<!-- queries: Q01 Q04 Q07 Q09 Q12 Q14 -->

### 7.2 Joins

<!-- queries: Q18 Q19 Q25 -->

### 7.3 Aggregates

<!-- queries: Q26 Q28 Q29 Q35 -->

### 7.4 Subqueries

<!-- queries: Q38 Q40 -->

### 7.5 Window functions, CTEs, CASE and UNION

<!-- queries: Q45 Q47 Q49 Q50 -->

### 7.6 Views and stored routines

<!-- queries: Q57 Q59 Q66 Q69 -->

### 7.7 Transactions and locking

<!-- queries: Q71 Q72 Q74 -->

### 7.8 Security

<!-- queries: Q81 Q82 Q84 Q85 -->

### 7.9 Performance

<!-- queries: Q87 Q92 -->

### 7.10 Data definition and data control (DDL, DCL)

The schema itself is built with DDL. Below are some of the statements, copied by `scripts/build-report.php` straight from the build scripts, so they always match what runs. The other DDL and DCL statements (`ALTER TABLE`, `CREATE INDEX`, `TRUNCATE`, `REVOKE`) follow, run on scratch copies that each query creates and drops itself.

A table with its keys, foreign keys and CHECK rules (the data domain):

<!-- excerpt: sql/01_schema.sql | CREATE TABLE tourist_spots ( | ; -->

A view that computes the per-district figures instead of storing them:

<!-- excerpt: sql/06_views.sql | CREATE OR REPLACE VIEW v_district_summary AS | ; -->

A trigger that enforces the booking state machine:

<!-- excerpt: sql/08_triggers.sql | CREATE TRIGGER trg_bookings_bu_status | END$$ -->

A stored procedure that checks ownership and state before cancelling:

<!-- excerpt: sql/07_routines.sql | CREATE PROCEDURE sp_cancel_booking( | END$$ -->

Roles for least privilege (the full grants are in section 9):

<!-- excerpt: sql/09_security.sql | CREATE ROLE role_tara_app; | role_tara_admin; -->

<!-- queries: Q97 Q98 Q99 Q100 -->

## 8. User Interface

<!-- include: report/SCREENSHOTS.md -->

## 9. Security

<!-- include: 04-SECURITY.md -->

## 10. Backup and Recovery

<!-- include: 05-BACKUP-RECOVERY.md -->

## 11. Testing Summary

All results come from real runs of the scripts in `scripts/`.

| Suite | What it checks | Result |
|---|---|---|
| `build-db.ps1` (`verify.sql`, `behavior.sql`, `test-security.ps1`) | 38 structure and data checks (row counts, published totals, encoding), 14 behaviour checks (constraints, triggers, procedures, audit), 25 account privilege checks | **77 / 77 PASS** |
| `test-api.ps1` | Every API endpoint as guest and as the demo user, with the database effects read back; 12 parallel bookings against one 30-seat slot | **124 / 124 PASS** |
| `run-queries.ps1` | The 100-query pack against its stated expectations | **100 / 100 PASS**, output byte-identical on re-run |
| `restore-db.ps1` | Restore into a copy: 29 tables' row counts and checksums plus `verify.sql` and `behavior.sql` | **82 / 82 PASS** |
| Disaster recovery | Drop the live database, restore it, re-check privileges (2026-12-12, before the data-domain CHECKs) | **106 / 106 PASS** |
| Fresh clone | Clone into a new folder, follow section 12 literally (2026-12-14) | build 77/77, API 124/124, queries 100/100 |
| Browser walkthrough | Home → Towns → District → Town → Spot → review → save → book → cancel, desktop and 375 px mobile | no console errors |

## 12. Installation

<!-- include: INSTALL.md -->

## 13. Limitations and Future Work

- **Content.** The catalog has 25 spots, 8 delicacies and 10 festivals, but 30 of the 48 towns still have no tourist spot (query Q19 lists them). About 90 more sourced candidates are ready in `docs/DBA/data/content_candidates.csv`. Adding them is data entry in phpMyAdmin, with no schema change.
- **Point-in-time recovery.** Backups are full logical dumps. Recovering to a moment between backups would need MariaDB's binary log, which XAMPP leaves off.
- **Deployment settings.** The local demo runs on HTTP with placeholder passwords for `tara_report` and `tara_admin` and a passwordless XAMPP `root`. A real deployment needs HTTPS (secure session cookie) and real passwords (section 9).
- **Income class.** The income classes come from each town's Wikipedia infobox, which gives no year. They should be checked against DOF-BLGF before being cited as current.
- **Portability.** The SQL targets MariaDB 10.4 and avoids features MySQL 8 lacks. Two differences remain: `SET DEFAULT ROLE … FOR` (MySQL: `TO`) and the CHECK error number (MySQL: 3819), which the API already maps.

The live presentation follows [06-DEMO-SCRIPT.md](06-DEMO-SCRIPT.md).
