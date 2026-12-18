<#
.SYNOPSIS
  Logs in as tara_app, tara_report and tara_admin and checks that each account
  can do exactly what sql/09_security.sql allows, and gets the right error for
  everything else. Prints one "<check><TAB>PASS|FAIL" line per test.

.DESCRIPTION
  Nothing is changed: denied statements never run, and allowed writes run
  inside START TRANSACTION ... ROLLBACK. Passwords travel in the MYSQL_PWD
  environment variable, never on the command line.
  tara_app's password comes from config/database.php; the other two default
  to the placeholders in 09_security.sql.

  Expected error numbers:
    1142 table-level privilege denied   1143 column-level privilege denied
    1044 database-level access denied
#>
param(
    [string]$MysqlExe       = 'C:\xampp\mysql\bin\mysql.exe',
    [string]$PhpExe         = 'C:\xampp\php\php.exe',
    [string]$ReportPassword = 'CHANGE_ME_report',
    [string]$AdminPassword  = 'CHANGE_ME_admin'
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$cfg  = & $PhpExe -r 'echo json_encode(require $argv[1]);' (Join-Path $repo 'config\database.php') | ConvertFrom-Json
$pass = @{ tara_app = "$($cfg.password)"; tara_report = $ReportPassword; tara_admin = $AdminPassword }

$script:failed = 0

function Test-Stmt([string]$Account, [string]$Sql, [string]$Expect, [string]$Label) {
    $env:MYSQL_PWD = $pass[$Account]
    try {
        $out = cmd /c "`"$MysqlExe`" --protocol=TCP --host=localhost --port=$($cfg.port) --user=$Account --default-character-set=utf8mb4 --batch tara_pangasinan -e `"$Sql`" 2>&1"
    } finally { Remove-Item Env:MYSQL_PWD -ErrorAction SilentlyContinue }
    $got = if (($out -join "`n") -match 'ERROR (\d+)') { $Matches[1] } else { 'ok' }
    $result = if ($got -eq $Expect) { 'PASS' } else { $script:failed++; 'FAIL' }
    "{0}: {1} -> expect {2}, got {3}`t{4}" -f $Account, $Label, $Expect, $got, $result
}

# ── tara_app: the API ───────────────────────────────────────────────────────
Test-Stmt tara_app 'SELECT COUNT(*) FROM v_spot_cards'                         ok   'read view'
Test-Stmt tara_app 'SELECT COUNT(*) FROM tourist_spots'                        ok   'read catalog table'
Test-Stmt tara_app "CALL sp_nearby_spots('hundred-islands', 30)"               ok   'EXECUTE procedure'
Test-Stmt tara_app 'START TRANSACTION; INSERT INTO saved_spots (user_id, spot_id, saved_at) VALUES (1, 12, NOW()); ROLLBACK' ok 'write saved_spots'
Test-Stmt tara_app 'START TRANSACTION; UPDATE reviews SET rating = rating WHERE review_id = 1; ROLLBACK' ok 'update review (audit trigger writes audit_log as DEFINER)'
Test-Stmt tara_app 'DELETE FROM tourist_spots WHERE spot_id = 0'               1142 'delete catalog row'
Test-Stmt tara_app "UPDATE municipalities SET name = name WHERE municipality_id = 0" 1142 'update catalog row'
Test-Stmt tara_app 'DELETE FROM users WHERE user_id = 0'                       1142 'delete user'
Test-Stmt tara_app 'SELECT COUNT(*) FROM audit_log'                            1142 'read audit_log'
Test-Stmt tara_app 'DELETE FROM audit_log WHERE audit_id = 0'                  1142 'tamper with audit_log'
Test-Stmt tara_app 'DROP TABLE reviews'                                        1142 'DDL: DROP TABLE'
Test-Stmt tara_app 'CREATE TABLE t_probe (id INT)'                             1142 'DDL: CREATE TABLE'
Test-Stmt tara_app 'SELECT COUNT(*) FROM mysql.user'                           1142 'read mysql.user'

# ── tara_report: read-only reporting ────────────────────────────────────────
Test-Stmt tara_report 'SELECT COUNT(*) FROM v_public_reviews'                  ok   'read public view'
Test-Stmt tara_report 'SELECT user_id, first_name, last_name, city FROM users' ok   'read granted user columns'
Test-Stmt tara_report 'CALL sp_sales_report(2026)'                             ok   'EXECUTE sales report'
Test-Stmt tara_report 'SELECT password_hash FROM users'                        1143 'read users.password_hash'
Test-Stmt tara_report 'SELECT email FROM users'                                1143 'read users.email'
Test-Stmt tara_report 'SELECT * FROM bookings'                                 1142 'read bookings table'
Test-Stmt tara_report 'SELECT * FROM v_booking_details'                        1142 'read booking contacts view'
Test-Stmt tara_report "UPDATE users SET city = 'x' WHERE user_id = 0"          1142 'write users'

# ── tara_admin: content manager, this database only ────────────────────────
Test-Stmt tara_admin 'SELECT COUNT(*) FROM audit_log'                          ok   'read audit_log'
Test-Stmt tara_admin 'START TRANSACTION; UPDATE tourist_spots SET name = name WHERE spot_id = 1; ROLLBACK' ok 'update catalog'
Test-Stmt tara_admin 'SELECT COUNT(*) FROM mysql.user'                         1142 'read mysql.user'
Test-Stmt tara_admin 'CREATE DATABASE tara_probe'                              1044 'create another database'

# Exit code: 0 when every check passed, 1 otherwise.
exit [int]($script:failed -gt 0)
