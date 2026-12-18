# 04 — Security

How the database and the web app protect the data. Two layers: the **database** decides what each account may touch at all, and the **application** decides what each logged-in user may do with their own rows. Neither layer trusts the other: a bug in the PHP code still cannot delete a tourist spot, because the account it connects with has no `DELETE` on that table.

Sources: [`sql/09_security.sql`](../../sql/09_security.sql), [`sql/08_triggers.sql`](../../sql/08_triggers.sql), [`includes/`](../../includes/), [`.htaccess`](../../.htaccess). Tests: [`scripts/test-security.ps1`](../../scripts/test-security.ps1) (database privileges) and [`scripts/test-api.ps1`](../../scripts/test-api.ps1) (application rules).

---

## 1. Accounts and roles (least privilege)

Every account receives exactly one **role**, and the role holds the privileges. To change what the app may do, change the role and every account that uses it follows. All three accounts are `@'localhost'` only: they cannot log in from another machine.

| Account | Role | Used by | May do | May not do |
|---|---|---|---|---|
| `tara_app` | `role_tara_app` | The PHP API (`config/database.php`) | `SELECT` on the 21 catalog/reference tables and all 8 views; `INSERT`/`UPDATE`/`DELETE` only on user-generated tables and only the statements the API runs; `EXECUTE` on `fn_distance_km`, `sp_nearby_spots`, `sp_cancel_booking` | Change the catalog; delete users; read or write `audit_log`; any DDL; `GRANT`; other databases |
| `tara_report` | `role_tara_report` | Read-only reporting, panel demo | `SELECT` on 7 public views; `EXECUTE sp_sales_report`; `SELECT` on 5 named columns of `users` | Read `email`, `phone`, `password_hash`; read `bookings` or `v_booking_details` (customer contacts); write anything |
| `tara_admin` | `role_tara_admin` | Content manager in phpMyAdmin (catalog CRUD) | `ALL PRIVILEGES` on `tara_pangasinan.*` | Anything outside this database: other databases, `mysql.user`, server administration, `GRANT OPTION` |
| `root` | — | Building the database (`build-db.ps1`), backups | Everything | Never used by the app |

**Write privileges of `role_tara_app`** (from `09_security.sql`; each line matches an API endpoint):

| Table | Privileges | Why |
|---|---|---|
| `users` | SELECT, INSERT, UPDATE | register, login (`last_login_at`), profile update. No DELETE: there is no delete-account endpoint. |
| `reviews` | SELECT, INSERT, UPDATE, DELETE | write, edit and delete your own review |
| `saved_spots` | SELECT, INSERT, DELETE | save / unsave |
| `bookings` | SELECT, INSERT, UPDATE, DELETE | book, cancel (through `sp_cancel_booking`) |
| `booking_addons` | SELECT, INSERT, DELETE | add-ons of a booking |
| `contact_messages` | SELECT, INSERT | contact form (+ its rate limit query) |
| `login_attempts` | SELECT, INSERT | login throttle |

### Column-level privilege

`tara_report` may identify a user but never contact or impersonate them:

```sql
GRANT SELECT (user_id, first_name, last_name, city, created_at)
    ON tara_pangasinan.users TO role_tara_report;
```

`SELECT email FROM users` as `tara_report` fails with **1143** (column access denied). `SELECT *` fails the same way, because `*` includes the hidden columns.

### Why the app cannot read the audit log

`role_tara_app` has no privilege at all on `audit_log`. The audit triggers still write to it on every booking, review and user change, because a trigger runs with the rights of its **DEFINER** (the account that created it, `root@localhost`), not those of the account whose statement fired it. The result is an audit trail that the app writes without being able to read, edit or delete it, even if an attacker takes over the PHP code. `tara_admin` can read it in phpMyAdmin.

`sp_cancel_booking` works the same way (routines default to `SQL SECURITY DEFINER`): the app only needs `EXECUTE`, and the procedure does its own ownership and state checks before it changes a row.

### Passwords of the accounts

`09_security.sql` creates the accounts with placeholder passwords (`CHANGE_ME_…`), so the file can live in git. `build-db.ps1` immediately sets `tara_app`'s real password from the git-ignored `config/database.php`, passing it through a temporary file rather than the command line. `tara_report` and `tara_admin` keep their placeholders on a local demo machine. Before any shared deployment, change them:

```sql
ALTER USER 'tara_report'@'localhost' IDENTIFIED BY '…';
ALTER USER 'tara_admin'@'localhost'  IDENTIFIED BY '…';
```

XAMPP's `root` keeps its empty password locally, because phpMyAdmin's default XAMPP configuration logs in as passwordless root (handoff §4.9). That is acceptable only on a development machine where the MySQL port is not reachable from the network. Every account is `@localhost`, so a login from another machine is refused even though XAMPP's MariaDB listens on all interfaces (see the hardening tip in [09-DB-REVIEW.md](09-DB-REVIEW.md#7-weak-spots-and-what-to-say)).

---

## 2. Privilege tests

`scripts/test-security.ps1` logs in as each account and runs 25 statements: allowed ones inside `START TRANSACTION … ROLLBACK` (nothing changes), denied ones expecting a specific error number. It is also part of `build-db.ps1`, so every rebuild re-checks the privileges.

| Error | Meaning |
|---|---|
| 1142 | Table-level privilege denied (`SELECT`/`INSERT`/`UPDATE`/`DELETE`/`DROP`/`CREATE` command denied) |
| 1143 | Column-level privilege denied |
| 1044 | Database-level access denied |

Real output of the latest run is in [section 6](#6-evidence).

---

## 3. Data integrity rules enforced by the database

The database rejects bad data itself, whatever client sends it (the app, phpMyAdmin, a script):

| Rule | Mechanism | Error |
|---|---|---|
| A row must reference an existing parent; a referenced parent cannot be deleted (e.g. Bolinao while it has spots) | 32 named foreign keys (`RESTRICT`, `CASCADE` or `SET NULL` chosen per relationship) | 1452 / 1451 |
| No duplicate e-mail, slug, review per user and spot, booking reference… | `UNIQUE` constraints | 1062 |
| Ratings 1–5, review length 10–1000, coordinates inside Pangasinan, prices ≥ 0, 1–20 adults, `cancelled_at` set exactly when cancelled… | Named `CHECK` constraints | 4025 |
| Data domain: e-mail format (users, bookings, contact messages), no blank names, lower-case slugs (`hundred-islands`), yes/no flags only 0 or 1, contact message 10–2000 characters | Named `CHECK` constraints (62 in all), so phpMyAdmin or a script cannot store what the API would reject | 4025 |
| Tours must be booked at least one day ahead; new bookings start `upcoming`; completed/cancelled bookings are final; no reviews on inactive spots | `BEFORE` triggers with `SIGNAL SQLSTATE '45000'` | 1644 |
| Only the owner can cancel, only upcoming bookings; valid radius and year arguments | `SIGNAL` in `sp_cancel_booking`, `sp_nearby_spots`, `sp_sales_report` | 50404 / 50409 / 50422 |
| A tour slot never exceeds `max_guests_per_slot` | `SELECT … FOR UPDATE` on the tour row inside the booking transaction ([05-BACKUP-RECOVERY.md §5](05-BACKUP-RECOVERY.md#5-concurrency-check)) | 409 from the API |

The full lists, with every constraint's definition, are in [02-DATA-DICTIONARY.md](02-DATA-DICTIONARY.md).

---

## 4. Audit trail

Nine `AFTER` triggers (INSERT, UPDATE and DELETE on `bookings`, `reviews` and `users`) write one `audit_log` row per change:

| Column | Filled from |
|---|---|
| `table_name`, `record_id`, `action` | the trigger |
| `old_values`, `new_values` | `JSON_OBJECT(...)` of the row before/after (validated by `CHECK (JSON_VALID(...))`) |
| `app_user_id` | `@app_user_id`, set by `includes/db.php` on every request (`NULL` for guests), and again right after login/registration |
| `db_user` | `USER()`: the database account that ran the statement (`tara_app@localhost` for the app, `root@localhost` for phpMyAdmin as root). `CURRENT_USER()` would return the trigger's DEFINER instead. |
| `changed_at` | `CURRENT_TIMESTAMP(3)` (milliseconds) |

**The password hash is never logged.** The `users` triggers list their columns explicitly and leave `password_hash` out. A password change is recorded only as `"password_changed": true` in `new_values`:

```sql
'password_changed', OLD.password_hash <> NEW.password_hash  -- JSON true/false, never the hash
```

`audit_log.app_user_id` has **no foreign key** on purpose: the trail must survive the deletion of the user it names.

---

## 5. Application hardening

| Threat | Protection | Where |
|---|---|---|
| SQL injection | Every query with user input is a PDO prepared statement; `PDO::ATTR_EMULATE_PREPARES => false` so the values travel separately from the SQL text to the server | `includes/db.php`, every endpoint |
| Stolen passwords | `password_hash()` (bcrypt, `PASSWORD_DEFAULT`) on register and password change; `password_verify()` on login. Both require at least 8 characters (one rule, tested in `test-api.ps1`). Plaintext is never stored or logged. Changing the password requires the current one. | `api/auth/register.php`, `api/auth/login.php`, `api/profile/update.php` |
| Password guessing | Every attempt is recorded in `login_attempts`; 5 failures for one e-mail within 15 minutes → `429 rate_limited` until the window passes. Index `idx_login_attempts_email (email, attempted_at)` serves the check. | `api/auth/login.php` |
| User enumeration | Login answers the same `invalid_credentials` for an unknown e-mail and a wrong password | `api/auth/login.php` |
| Session fixation / theft | `session.use_strict_mode=1`; `session_regenerate_id(true)` after login and registration; cookie `HttpOnly` (no JavaScript access) and `SameSite=Lax` | `includes/session.php` |
| Cross-site request forgery | `SameSite=Lax` cookie, every mutation is `POST` with a JSON body, and a `POST` whose `Origin` header names another host is rejected with `403 bad_origin` | `includes/session.php` |
| Cross-site scripting | User text is rendered with `textContent` or `escapeHtml()`, never `innerHTML = userInput`; `X-Content-Type-Options: nosniff` | `js/main.js`, pages, `.htaccess` |
| Clickjacking | `X-Frame-Options: SAMEORIGIN` | `.htaccess` |
| Page addresses leaking to other sites | `Referrer-Policy: strict-origin-when-cross-origin`: other sites see only the origin (`http://localhost/`), never a page path or query string. The stricter `same-origin` sent no `Referer` at all, and OpenStreetMap's tile servers answer that with "403 Access blocked" images, so the maps broke | `.htaccess` |
| Cross-origin API use | No CORS headers (v1 sent `Access-Control-Allow-Origin: *`, audit finding #24) | `.htaccess` |
| ID enumeration (reading another user's booking) | Ownership is part of the `WHERE` clause; a booking that exists but is not yours returns **404**, the same as one that does not exist | `api/bookings/*`, `sp_cancel_booking` |
| Tampered prices | Booking totals are recomputed on the server from `tours.price_per_guest`, `addons.price` and the promo rules; the client's total is ignored. Prices are snapshotted into the booking. | `includes/bookings.php` |
| Malicious uploads | Review photos: max 5 MB, type detected from the file content (`finfo`), not the name; saved under a random name with the extension chosen from the detected type. The file is deleted if the transaction rolls back. | `includes/reviews.php` |
| Contact-form spam | Max 5 messages per IP address per hour | `api/contact/submit.php` |
| Leaked error details | DB errors become clean JSON (below); PHP `display_errors Off`, details only in the server log | `includes/db_errors.php`, `.htaccess` |
| Exposed source / credentials / dumps | `sql/`, `config/`, `includes/`, `docs/`, `scripts/`, `backups/` and `data/` each carry `Require all denied` (HTTP 403); the repository folder `.git/` (and `.claude/`, `.vscode/`) answers **404**; dotfiles and `*.md`, `*.ps1`, `*.sql`, `*.log`, `*.bak` anywhere are denied; directory listing off. Checked 2026-12-18: before this rule `.git/config` was readable over HTTP | `.htaccess`, `*/.htaccess` |
| Scripts smuggled in as uploads | Besides the `finfo` check, `assets/images/reviews/.htaccess` turns the PHP engine off and denies script extensions in the upload folder (a test `.php` file there returns 403) | `assets/images/reviews/.htaccess` |
| Data in the browser | `localStorage` holds only `tara_session` (a UI hint). Profile, bookings and saved spots always come from the API; the v1 keys `tara_saved` and `tara_user` are deleted on load. | `js/main.js` |

### Database errors → HTTP

`includes/db_errors.php` maps the database's own rule violations to clean JSON, so the database stays the single source of truth for the rules:

| Errno | Meaning | HTTP | Response code |
|---|---|---|---|
| 1062 | duplicate key | 409 | `duplicate` |
| 1451 | parent row still referenced | 409 | `in_use` |
| 1452 | referenced row missing | 422 | `invalid_reference` |
| 4025 (3819 on MySQL 8) | CHECK violated | 422 | `constraint_violation` |
| 1644 | trigger `SIGNAL` | 422 | `rule_violation` + the trigger's message |
| 1205 / 1213 | lock wait timeout / deadlock | 409 | `busy` (retry) |
| 50404 / 50409 / 50422 | procedure `SIGNAL` | 404 / 409 / 422 | + the procedure's message |
| anything else | — | 500 | generic message; details only in the log |

An uncaught exception goes through the same mapping (`set_exception_handler`) after rolling back any open transaction.

### Known limits

- The session cookie has `secure => false` because the local demo runs on plain HTTP. On HTTPS it must be `true`.
- `tara_report` / `tara_admin` placeholder passwords and passwordless `root` are local-demo settings (section 1).

---

## 6. Evidence

Output of `scripts\test-security.ps1` on 2026-12-13 against the freshly built database (MariaDB 10.4.32, port 3307), copied verbatim. The script exits 0 because every check passed; it exits 1 if any line ends in `FAIL` (checked by running it with a wrong `tara_report` password: 8 FAIL, exit 1).

```text
tara_app: read view -> expect ok, got ok  PASS
tara_app: read catalog table -> expect ok, got ok  PASS
tara_app: EXECUTE procedure -> expect ok, got ok  PASS
tara_app: write saved_spots -> expect ok, got ok  PASS
tara_app: update review (audit trigger writes audit_log as DEFINER) -> expect ok, got ok  PASS
tara_app: delete catalog row -> expect 1142, got 1142  PASS
tara_app: update catalog row -> expect 1142, got 1142  PASS
tara_app: delete user -> expect 1142, got 1142  PASS
tara_app: read audit_log -> expect 1142, got 1142  PASS
tara_app: tamper with audit_log -> expect 1142, got 1142  PASS
tara_app: DDL: DROP TABLE -> expect 1142, got 1142  PASS
tara_app: DDL: CREATE TABLE -> expect 1142, got 1142  PASS
tara_app: read mysql.user -> expect 1142, got 1142  PASS
tara_report: read public view -> expect ok, got ok  PASS
tara_report: read granted user columns -> expect ok, got ok  PASS
tara_report: EXECUTE sales report -> expect ok, got ok  PASS
tara_report: read users.password_hash -> expect 1143, got 1143  PASS
tara_report: read users.email -> expect 1143, got 1143  PASS
tara_report: read bookings table -> expect 1142, got 1142  PASS
tara_report: read booking contacts view -> expect 1142, got 1142  PASS
tara_report: write users -> expect 1142, got 1142  PASS
tara_admin: read audit_log -> expect ok, got ok  PASS
tara_admin: update catalog -> expect ok, got ok  PASS
tara_admin: read mysql.user -> expect 1142, got 1142  PASS
tara_admin: create another database -> expect 1044, got 1044  PASS
```

The same 25 checks run at the end of `scripts/build-db.ps1` (77 checks in all) and after every restore into the live database name (`scripts/restore-db.ps1`).
