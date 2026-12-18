# 05 — Backup and Recovery

How to back up `tara_pangasinan`, restore it, and prove the restore holds the same data. Scripts: [`scripts/backup-db.ps1`](../../scripts/backup-db.ps1) and [`scripts/restore-db.ps1`](../../scripts/restore-db.ps1). Both use XAMPP's own `mysqldump.exe` / `mysql.exe` and read the port from `config/database.php`.

---

## 1. Strategy

| Question | Answer |
|---|---|
| What kind of backup? | **Logical** full backup with `mysqldump`: a `.sql` file of `CREATE TABLE` + `INSERT` statements plus views, routines and triggers. Readable, portable between MariaDB versions and to MySQL 8, and small for this database (about 140 KB). |
| Consistent while the app runs? | Yes. `--single-transaction` takes one InnoDB snapshot (`REPEATABLE READ`), so every table is dumped as of the same moment without locking out bookings. |
| How is a restore proven correct? | Each backup comes with a **manifest**: every table's row count and `CHECKSUM TABLE` value. After a restore, both must match for all 29 tables, and the database's own test suites (`verify.sql`, `behavior.sql`, and the privilege tests for the live database) must pass. |
| Where do backups go? | `backups\` in the repo: git-ignored and denied over HTTP (`backups/.htaccess` → 403). For real use, copy them off the machine as well. |
| When? | Before every demo, before a restore, and before any destructive change. `restore-db.ps1` takes one automatically before it overwrites a database. |

Accounts, roles and grants are **not** in the dump: they live in the server's `mysql` system schema. [`sql/09_security.sql`](../../sql/09_security.sql) recreates them, and `restore-db.ps1` runs it when restoring the live database.

---

## 2. Taking a backup

```powershell
powershell -ExecutionPolicy Bypass -File scripts\backup-db.ps1
powershell -ExecutionPolicy Bypass -File scripts\backup-db.ps1 -Label before-demo
```

Produces `backups\tara_pangasinan_<yyyyMMdd-HHmmss>[_label].sql` and a matching `.manifest.txt`. The command it runs:

```text
mysqldump --default-character-set=utf8mb4 --single-transaction --routines --triggers --events
          --hex-blob --result-file=<file> tara_pangasinan
```

| Option | Why |
|---|---|
| `--single-transaction` | consistent snapshot without table locks (InnoDB) |
| `--routines --triggers --events` | the function, procedures and triggers travel with the data |
| `--hex-blob` | binary values survive any client character set |
| `--default-character-set=utf8mb4` | `₱`, en dashes and emoji round-trip unchanged |
| `--result-file` | `mysqldump` writes the file itself (see section 4) |
| no `--databases` | the dump contains no `CREATE DATABASE` / `USE`, so it can be restored under any name |

The script fails unless the last line of the dump is `-- Dump completed`, which `mysqldump` writes only after a complete run. The root password, if any, goes in the `MYSQL_PWD` environment variable, never on the command line.

---

## 3. Restoring

```powershell
# Test restore into a separate copy (default target: tara_pangasinan_restore)
powershell -ExecutionPolicy Bypass -File scripts\restore-db.ps1

# A specific file
powershell -ExecutionPolicy Bypass -File scripts\restore-db.ps1 -File backups\tara_pangasinan_20261212-145022.sql

# Disaster recovery: replace the live database
powershell -ExecutionPolicy Bypass -File scripts\restore-db.ps1 -Database tara_pangasinan
```

Steps the script takes:

1. **Protects existing data.** If the target database exists, it is backed up first (`-Label before-restore`), and the script asks for confirmation (skip with `-Force`). Only then is it dropped.
2. `CREATE DATABASE … CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci`, then load the dump with the client's own `source` command.
3. Restoring over `tara_pangasinan`: re-run `09_security.sql` and set `tara_app`'s password from `config/database.php`. On the same server the grants survive `DROP DATABASE` (checked: 44 table and 4 routine grants remained); on a new server they don't exist yet. Re-running the script gives the right result in both cases.
4. **Verifies:** manifest (row count + checksum per table), `verify.sql`, `behavior.sql`, and for the live database `test-security.ps1`. Any mismatch → non-zero exit.

### Recovery objectives (this database, this machine)

| | Value |
|---|---|
| Recovery point (data you can lose) | Everything since the last backup. With a daily backup, at most a day of bookings and reviews. Point-in-time recovery would need the binary log, which XAMPP leaves off. |
| Recovery time | The measured disaster-recovery run below: one command, a few seconds of restore plus the checks. |

---

## 4. The UTF-16 lesson

In the web-dev phase, `sql/seed-spots.sql` was produced with a PowerShell `>` redirect, and Windows PowerShell 5.1 writes `>` output as **UTF-16**. A converted copy then had a byte-order mark and mojibake: the peso sign had become `Γé▒` and the en dash `ΓÇô`. That is what happens when the three UTF-8 bytes of `₱` (`E2 82 B1`) are read one by one as code page 437 characters. Neither file was reused (handoff finding #18). The v2 catalog seed is generated from `data/spots.json`, which is valid UTF-8.

Rules that came out of it, used by every script in this project:

- Never pipe or redirect SQL through PowerShell (`>`, `Get-Content … | mysql`).
- Dumps are written with `--result-file=…`; scripts are loaded with `mysql -e "source C:/full/path/file.sql"`.
- Always pass `--default-character-set=utf8mb4`.
- Check after a load: `SELECT COUNT(*) FROM tourist_spots WHERE description LIKE '%Γ%'` must return 0. `verify.sql` includes this check.

---

## 5. Concurrency check

A backup protects against losing data. Row locking protects against corrupting it while it is being written. The booking API checks capacity inside a transaction:

```sql
START TRANSACTION;
SELECT max_guests_per_slot FROM tours
 WHERE tour_id = ? AND is_active = 1 FOR UPDATE;                    -- lock the tour row
SELECT COALESCE(SUM(adults + children), 0) FROM bookings           -- seats taken (infants ride free)
 WHERE tour_id = ? AND tour_date = ? AND slot_id = ? AND status <> 'cancelled';
-- not enough seats left → ROLLBACK and 409 slot_full; otherwise INSERT the booking
COMMIT;
```

`FOR UPDATE` makes concurrent bookings for the same tour wait for each other, so the second request sums the slot only after the first has committed. `scripts/test-api.ps1` sends **12 bookings of 5 guests at the same moment** against one 30-place slot:

| Run | Result |
|---|---|
| With `FOR UPDATE` (the committed code) | 6 accepted (200), 6 rejected (409), **exactly 30 guests** booked. InnoDB reported 9–11 row-lock waits per burst, so the requests really did collide. |
| Experiment: `FOR UPDATE` temporarily removed (not committed) | 3 runs booked **40, 35 and 40 guests** into the 30-place slot: the lost-update race the lock prevents. |

---

## 6. Evidence

Results from Phase 7 (2026-12-12), all from real runs:

| Test | Result |
|---|---|
| `backup-db.ps1` | 140 KB dump + 29-table manifest in 1.8 s; `₱` intact; no `CREATE DATABASE`/`USE`; 24 `DEFINER` clauses (section 7) |
| `restore-db.ps1` → `tara_pangasinan_restore` | **81/81 PASS**: 29/29 tables match row count + checksum, `verify.sql` 38/38, `behavior.sql` 13/13 |
| Disaster recovery: `DROP DATABASE tara_pangasinan` (the API answered 500), then `restore-db.ps1 -Database tara_pangasinan` | **106/106 PASS** (the 81 above + 25 account privilege checks); API back to 200 |
| Fresh clone into another folder, install steps followed literally | build 76/76, API tests 122/122, query pack 96/96 with an identical document |

Latest run, 2026-12-13, after rebuilding with the commented schema:

| Step | Result |
|---|---|
| `backup-db.ps1 -Label phase8` | `backups\tara_pangasinan_20261213-190900_phase8.sql` (152 KB, 22.5 s) and its manifest (29 tables, row counts and `CHECKSUM TABLE` values) |
| `restore-db.ps1 -Force` into `tara_pangasinan_restore` | 29 of 29 tables match the manifest; **81 checks: 81 PASS, 0 FAIL**; exit code 0 |

Latest run, 2026-12-14, after adding the data-domain CHECK constraints:

| Step | Result |
|---|---|
| `backup-db.ps1 -Label regression` | `backups\tara_pangasinan_20261214-000000_regression.sql` (154 KB, 1.8 s) and its 29-table manifest |
| `restore-db.ps1 -Force` into `tara_pangasinan_restore` | 29 of 29 tables match the manifest; `verify.sql` 38 + `behavior.sql` 14; **82 checks: 82 PASS, 0 FAIL**; copy dropped afterwards |
| Fresh clone (`db51ebc`) into `C:\xampp\htdocs\tara-fresh`, [INSTALL.md](INSTALL.md) followed | build 77/77, API 124/124 (`-BaseUrl …/tara-fresh/api`), query pack 100/100 with a document identical to the main copy; clone removed afterwards |

### Incident: MariaDB would not start (2026-12-13)

A real recovery case, handled during Phase 8. The previous MariaDB process had not been shut down cleanly, and on the next start the server aborted:

```text
[ERROR] mysqld.exe: Aria engine: Redo phase failed
[ERROR] mysqld.exe: Aria recovery failed. Please run aria_chk -r on all Aria tables and delete all aria_log.######## files
[ERROR] Could not open mysql.plugin table. Some plugins may be not loaded
[ERROR] Aborting
```

In MariaDB 10.4 the `mysql` system tables (accounts, grants, routines) use the **Aria** engine, which keeps its own crash-recovery log (`aria_log.*`), separate from InnoDB's redo log. The project tables are InnoDB, so only the system tables were at risk. What was done, in order:

1. **Protect first.** The whole data folder (96 MB) was copied to `C:\xampp\mysql\data_backup_20261213_aria` before anything was changed.
2. Moved `aria_log.00000001` and `aria_log_control` into that copy (not deleted), so the change could be undone.
3. Started MariaDB: it came up and InnoDB recovered normally (`tara_pangasinan` intact, 14 spots).
4. `mysqlcheck --check mysql` found 5 corrupt system tables (`global_priv`, `roles_mapping`, `tables_priv`, `procs_priv`, `proc`). `mysqlcheck --repair mysql` repaired them; the re-check was clean. The repair could not save every row: `global_priv` went from 10 to 7 rows, losing the `tara_app`, `tara_report` and `tara_admin` accounts.
5. Rebuilt with `build-db.ps1 -Force`. `09_security.sql` recreated the three accounts and their grants from source, and all 76 checks passed, including the 25 privilege checks.

Lesson: accounts and grants live in the server, not in a database dump, so they must be reproducible from a script. Here `09_security.sql` was that script, and recovery took minutes. Stopping MariaDB from the XAMPP Control Panel (a clean shutdown) avoids the problem.

### Incident: MariaDB crashed at start and during a rebuild (2026-12-18, presentation laptop)

The same root cause on another machine: MariaDB had been stopped without a clean shutdown. XAMPP's `mysql_error.log` on this laptop holds its output back and showed no crash message, so the real errors were read by running `mysqld.exe --defaults-file=C:\xampp\mysql\bin\my.ini --console` and from Windows' Application log (exception `0x80000003` in `mysqld.exe`).

1. **Protect first.** The data folder (106 MB) was copied to `C:\xampp\mysql\data_backup_20261218_aria`.
2. **Startup crash:** the log showed `.\mysql\db could not be opened: Error: 130`; `db.MAI`, the index of the `mysql.db` grant table, had been cut to 130 bytes. MariaDB was started once with `--skip-grant-tables --bind-address=127.0.0.1`, then `REPAIR TABLE mysql.db USE_FRM` rebuilt the index from the table definition, `mysqlcheck --repair mysql` repaired five more system tables flagged "from another system", and the server was shut down with `mysqladmin shutdown`.
3. **Crash during `DROP DATABASE`:** the console showed `InnoDB: Space id and page no stored in the page … should be [space=4, page number=2]`. Tablespace 4 was `mysql.gtid_slave_pos`, an empty replication table (7 MB instead of about 64 KB). It was dropped and recreated with its exact definition from `SHOW CREATE TABLE`.
4. The next start logged no errors; `build-db.ps1 -Force` passed **77/77** and the API tests **124/124**.

Lesson, again: stop MySQL from the XAMPP Control Panel before shutting the computer down. And `build-db.ps1` printed `ok` for `00_database.sql` although the server died during it, because the client hides errors inside `source`: judge a build by its final `PASS` count, not the `ok` lines.

---

## 7. Caveats

- **DEFINER.** Views, routines and triggers are dumped with their `DEFINER` set to `root@localhost`. Restoring on a server without that account succeeds, but each object fails with error **1449** at first use until the account exists or the definers are changed. XAMPP always has `root@localhost`.
- **Accounts are separate.** A dump restored on a new server has no `tara_app`; run `09_security.sql` (the restore script does this for the live database).
- **AUTO_INCREMENT counters** are restored as dumped, so new ids continue after the highest backed-up id.
- **Uploaded review photos** live in `assets/images/reviews/`, not in the database. Back that folder up together with the dump; `reviews.photo_url` points into it.
