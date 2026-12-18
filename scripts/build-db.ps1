<#
.SYNOPSIS
  Rebuilds the tara_pangasinan database from sql/00..09, then runs sql/tests/verify.sql
  (read-only checks) and sql/tests/behavior.sql (trigger/procedure tests, rolled back).

.DESCRIPTION
  DESTRUCTIVE: sql/00_database.sql drops and recreates tara_pangasinan.
  Back up first (scripts/backup-db.ps1) if the database holds anything you need.

  Every file is executed with the client's own `source` command, never piped
  through PowerShell (piping re-encodes the files and corrupts characters such as the peso sign).
  Missing files are skipped, so the script works while later phases are still unwritten.
  Order matters: 08_triggers.sql runs after the seeds because the demo bookings
  have past dates that the date-validation trigger would reject.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File scripts\build-db.ps1 -Force
#>
param(
    [string]$MysqlExe = 'C:\xampp\mysql\bin\mysql.exe',
    [string]$PhpExe   = 'C:\xampp\php\php.exe',
    [string]$User     = 'root',     # the build runs as root; the app never does
    [string]$Password = '',
    [int]$Port        = 0,          # 0 = 'port' from config/database.php, else 3306
    [switch]$Force                 # skip the "drop the database?" confirmation
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$sql  = (Join-Path $repo 'sql') -replace '\\', '/'

if (-not (Test-Path $MysqlExe)) { throw "MariaDB client not found: $MysqlExe" }

# The app's own settings (config/database.php is git-ignored; copy the .example).
$appCfg = $null
$cfgFile = Join-Path $repo 'config\database.php'
if ((Test-Path $cfgFile) -and (Test-Path $PhpExe)) {
    $json = & $PhpExe -r 'echo json_encode(require $argv[1]);' $cfgFile
    if ($LASTEXITCODE -eq 0) { $appCfg = $json | ConvertFrom-Json }
}
if ($Port -eq 0) { $Port = if ($appCfg -and $appCfg.port) { [int]$appCfg.port } else { 3306 } }

$base = @("--default-character-set=utf8mb4", "--protocol=TCP", "--host=127.0.0.1", "--port=$Port", "--user=$User")
if ($Password -ne '') { $base += "--password=$Password" }

$version = & $MysqlExe @base --batch --skip-column-names -e "SELECT VERSION()"
if ($LASTEXITCODE -ne 0) { throw "Cannot connect to the database server on port $Port. Is MySQL started in XAMPP?" }
Write-Host "Server: $version (port $Port)"

if (-not $Force) {
    $answer = Read-Host "This DROPS and rebuilds database tara_pangasinan. Type YES to continue"
    if ($answer -ne 'YES') { Write-Host 'Aborted.'; exit 1 }
}

$files = '00_database.sql', '01_schema.sql', '02_seed_reference.sql', '03_seed_catalog.sql', '03b_seed_catalog_added.sql',
         '04_seed_tours.sql', '05_seed_demo.sql', '06_views.sql', '07_routines.sql',
         '08_triggers.sql', '09_security.sql'

foreach ($f in $files) {
    if (-not (Test-Path (Join-Path $repo "sql\$f"))) { Write-Host "  skip  $f (not written yet)"; continue }
    $sw = [Diagnostics.Stopwatch]::StartNew()
    & $MysqlExe @base -e "source $sql/$f"
    if ($LASTEXITCODE -ne 0) { throw "$f failed (exit $LASTEXITCODE). Build stopped." }
    Write-Host ("  ok    {0} ({1:N1}s)" -f $f, $sw.Elapsed.TotalSeconds)
}

# 09_security.sql creates tara_app with a placeholder password. Give it the real
# one from config/database.php so the app can connect. The statement goes
# through a temp file (deleted right after) so the password never appears on a
# command line or in the repo.
if ((Test-Path (Join-Path $repo 'sql\09_security.sql')) -and $appCfg -and
    $appCfg.user -eq 'tara_app' -and "$($appCfg.password)" -ne '') {
    $pw  = "$($appCfg.password)" -replace '\\', '\\\\' -replace "'", "''"
    $tmp = Join-Path ([IO.Path]::GetTempPath()) ("tara_pw_{0}.sql" -f [guid]::NewGuid())
    [IO.File]::WriteAllText($tmp, "ALTER USER 'tara_app'@'localhost' IDENTIFIED BY '$pw';", (New-Object Text.UTF8Encoding $false))
    try {
        & $MysqlExe @base -e "source $($tmp -replace '\\', '/')"
        if ($LASTEXITCODE -ne 0) { throw "Setting the tara_app password failed." }
    } finally { Remove-Item $tmp -Force }
    Write-Host "  ok    tara_app password set from config/database.php"
} elseif (Test-Path (Join-Path $repo 'sql\09_security.sql')) {
    Write-Host "  note  config/database.php does not use tara_app; tara_app keeps its placeholder password"
}

$out = @()
foreach ($t in 'verify.sql', 'behavior.sql') {
    if (-not (Test-Path (Join-Path $repo "sql\tests\$t"))) { continue }
    Write-Host "`nRunning tests/$t ..."
    $out += & $MysqlExe @base --batch --skip-column-names tara_pangasinan -e "source $sql/tests/$t"
    if ($LASTEXITCODE -ne 0) { throw "$t failed to run (exit $LASTEXITCODE)." }
}

if ((Test-Path (Join-Path $repo 'sql\09_security.sql')) -and $appCfg -and $appCfg.user -eq 'tara_app') {
    Write-Host "`nRunning scripts/test-security.ps1 (logs in as each account) ..."
    $out += & (Join-Path $PSScriptRoot 'test-security.ps1') -MysqlExe $MysqlExe -PhpExe $PhpExe
}

$rows = @($out | Where-Object { $_ -match "`t(PASS|FAIL)$" })
$fail = @($rows | Where-Object { $_ -match "`tFAIL$" })
$rows | ForEach-Object { Write-Host ("  " + ($_ -replace "`t", '  ')) }
Write-Host ("`n{0} checks: {1} PASS, {2} FAIL" -f $rows.Count, ($rows.Count - $fail.Count), $fail.Count)
if ($fail.Count -gt 0 -or $rows.Count -eq 0) { exit 1 }
exit 0   # explicit: otherwise callers see the exit code of the last denied mysql check
