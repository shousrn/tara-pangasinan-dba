# Installation Guide

Sets up Tara Pangasinan on a Windows PC from a fresh clone. A clone set up with these steps on 2026-12-14 passed every check (build 77/77, API 124/124, query pack 100/100).

## 1. Requirements

| Software | Version used | Notes |
|---|---|---|
| Windows | 10 / 11 | The helper scripts are Windows PowerShell 5.1 (built in). |
| XAMPP | 8.2.12 | Bundles **MariaDB 10.4.32**, Apache 2.4.58, PHP 8.2.12 and phpMyAdmin. The schema targets MariaDB 10.4. |
| Git | any | To clone the repository. |
| Browser | any current one | Everything runs offline (Leaflet and the fonts are in `assets/`) except the map **tiles**, which come from OpenStreetMap. Without internet the maps show a note and every other part of the page still works. |

No Node, Composer or build step: the app is plain HTML/CSS/JavaScript and PHP.

## 2. Steps

1. **Clone** into Apache's web root:
   ```powershell
   git clone <repository-url> C:\xampp\htdocs\tara-pangasinan
   ```
   To keep the clone somewhere else, use the Apache alias in [setup/httpd-tara.conf.example](setup/httpd-tara.conf.example) (instructions inside the file). The folder name doesn't matter: the app uses relative paths.

2. **Start Apache and MySQL** from the XAMPP Control Panel.

3. **Create `config/database.php`** from the template:
   ```powershell
   Copy-Item config\database.example.php config\database.php
   ```
   Edit it: choose a long random `password` for the `tara_app` account (the build script applies it to the account), and set `port` to the port MariaDB listens on (3306 by default; see section 4 if something else owns 3306). The file is git-ignored.

4. **Build the database.** This drops and recreates `tara_pangasinan`, runs `sql/00`–`09` in order, applies the `tara_app` password, and runs all tests:
   ```powershell
   powershell -ExecutionPolicy Bypass -File scripts\build-db.ps1
   ```
   Expected last line: `77 checks: 77 PASS, 0 FAIL`. The script asks before dropping an existing database; `-Force` skips the question. If root has a password, pass `-Password <root password>`.

5. **Open the app:** `http://localhost/tara-pangasinan/` (use your folder name if different).
   Demo account: `demo@panel.test` / `panelpass1`.

## 3. Optional checks

```powershell
powershell -ExecutionPolicy Bypass -File scripts\test-api.ps1 -Force      # every endpoint, 124 checks; rebuilds the DB before and after
powershell -ExecutionPolicy Bypass -File scripts\run-queries.ps1 -Force   # the 100-query pack; regenerates docs/DBA/03-QUERY-PACK.md
powershell -ExecutionPolicy Bypass -File scripts\test-security.ps1        # 25 account privilege checks
powershell -ExecutionPolicy Bypass -File scripts\backup-db.ps1            # backup into backups\
powershell -ExecutionPolicy Bypass -File scripts\restore-db.ps1           # restore into tara_pangasinan_restore and verify
```

To try the database by hand, follow [07-TEST-SHEET.md](07-TEST-SHEET.md): 15 cases (create, read, update, delete, rules that refuse bad data, a trigger, stored procedures and a denied account) to paste into phpMyAdmin's SQL tab, each with its real output. Regenerate it with `C:\xampp\php\php.exe scripts\build-test-sheet.php` after a rebuild.

`test-api.ps1` targets `http://localhost/tara-pangasinan/api` by default; for another folder name pass `-BaseUrl http://localhost/<folder>/api`.

Database accounts created by the build:

| Account | Password | Purpose |
|---|---|---|
| `tara_app` | from `config/database.php` | the web app (least privilege) |
| `tara_report` | `CHANGE_ME_report` | read-only reporting |
| `tara_admin` | `CHANGE_ME_admin` | catalog management in phpMyAdmin (`http://localhost/phpmyadmin`) |

Change the two placeholder passwords for anything beyond a local demo ([04-SECURITY.md](04-SECURITY.md#passwords-of-the-accounts)).

**phpMyAdmin as `tara_admin`.** XAMPP's phpMyAdmin logs in as root automatically. To log in as `tara_admin` instead, paste the server block from [setup/phpmyadmin-tara_admin.example.php](setup/phpmyadmin-tara_admin.example.php) into `C:\xampp\phpMyAdmin\config.inc.php` (back it up first; steps inside the file). The login page then offers a second server, *tara_pangasinan (tara_admin)*, limited to the project database.

## 4. When port 3306 is taken

On the development PC used for this project, a MySQL 8 service already owned port 3306, so XAMPP's MariaDB was moved to **3307**:

| File | Change |
|---|---|
| `C:\xampp\mysql\bin\my.ini` | `port=3307` under both `[client]` and `[mysqld]` |
| `C:\xampp\mysql\my.ini` (new file) | `[client]` with `port=3307`, `protocol=TCP`, `default-character-set=utf8mb4`. XAMPP's `mysql.exe` does **not** read `bin\my.ini`; without this file it silently connects to whatever owns 3306. |
| `C:\xampp\phpMyAdmin\config.inc.php` | `$cfg['Servers'][$i]['port'] = '3307';` |
| `config/database.php` | `'port' => 3307` |

All scripts read the port from `config/database.php`.

## 5. Troubleshooting

| Symptom | Cause / fix |
|---|---|
| `ERROR 2002 … (10061)` | MariaDB is not running: start MySQL in the XAMPP Control Panel. Check the port (section 4). |
| Build connects but versions look wrong (`8.0.x`) | You are talking to another MySQL server. Use `C:\xampp\mysql\bin\mysql.exe`, not the `mysql` on `PATH`, and check the port. |
| `₱` shows as `Γé▒` | A SQL file was piped or redirected through PowerShell. Rebuild with `build-db.ps1`, which loads files with `source` ([05-BACKUP-RECOVERY.md §4](05-BACKUP-RECOVERY.md#4-the-utf-16-lesson)). |
| Every API call returns `Database connection failed.` | `config/database.php` is missing, or its password/port doesn't match. Re-run `build-db.ps1` after editing it (it re-applies the password). |
| `403 Forbidden` on the whole site | With the alias setup: the `<Directory>` path doesn't match the clone path, or `AllowOverride All` is missing. |
| `…cannot be loaded because running scripts is disabled` | Run scripts as shown, with `powershell -ExecutionPolicy Bypass -File …`. |
| Login says "Too many failed attempts" | 5 failures within 15 minutes for that e-mail. Wait, or rebuild the database (clears `login_attempts`). |
