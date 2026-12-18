<#
.SYNOPSIS
  Restores a backup made by scripts/backup-db.ps1 and proves the restore is good.

.DESCRIPTION
  Default target is a separate copy, tara_pangasinan_restore, so restoring
  never touches the live database unless you ask for it with
  -Database tara_pangasinan.

  Steps:
    1. If the target database already exists, back it up first
       (backup-db.ps1 -Label before-restore). Then it is dropped.
    2. CREATE DATABASE (utf8mb4_unicode_ci) and load the dump with the client's
       own `source` command (never piped through PowerShell).
    3. Restoring over tara_pangasinan: re-run sql/09_security.sql and set
       tara_app's password from config/database.php. Accounts and grants live
       in the mysql system schema, not in the dump: on the same server they
       survive DROP DATABASE (checked), on a new server they don't exist yet.
       Re-running the script gives the same result in both cases.
    4. Verify:
       - every table's row count and CHECKSUM TABLE equal the backup's manifest
       - sql/tests/verify.sql and behavior.sql pass against the restored database
       - for tara_pangasinan, scripts/test-security.ps1 passes as well.

  DEFINER caveat: views, routines and triggers are dumped with
  DEFINER=`root`@`localhost`. On a server without that account they fail at
  first use (error 1449) until the account exists or the definers are changed.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File scripts\restore-db.ps1
  powershell -ExecutionPolicy Bypass -File scripts\restore-db.ps1 -File backups\tara_pangasinan_20261212-145022.sql
  powershell -ExecutionPolicy Bypass -File scripts\restore-db.ps1 -Database tara_pangasinan   # disaster recovery
#>
param(
    [string]$File     = '',                        # default: newest backups\*.sql
    [string]$Database = 'tara_pangasinan_restore',
    [string]$MysqlExe = 'C:\xampp\mysql\bin\mysql.exe',
    [string]$PhpExe   = 'C:\xampp\php\php.exe',
    [string]$User     = 'root',
    [string]$Password = '',
    [int]$Port        = 0,                         # 0 = 'port' from config/database.php, else 3306
    [switch]$Force                                 # skip the confirmation prompt
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
if (-not (Test-Path $MysqlExe)) { throw "MariaDB client not found: $MysqlExe" }
if ($Database -notmatch '^[A-Za-z0-9_]+$') { throw "Database name may only contain letters, digits and _." }

# ---- backup file and its manifest -------------------------------------------
if ($File -eq '') {
    $latest = Get-ChildItem (Join-Path $repo 'backups') -Filter '*.sql' -ErrorAction SilentlyContinue |
              Sort-Object LastWriteTime | Select-Object -Last 1
    if (-not $latest) { throw "No backups\*.sql found. Run scripts\backup-db.ps1 first." }
    $File = $latest.FullName
}
$File = (Resolve-Path $File).Path
$tail = [IO.File]::ReadAllLines($File) | Select-Object -Last 1
if ($tail -notmatch '^-- Dump completed') { throw "Not a complete mysqldump file (last line: '$tail')." }
$manifest = $File -replace '\.sql$', '.manifest.txt'
if (-not (Test-Path $manifest)) { $manifest = $null }

# ---- connection --------------------------------------------------------------
$appCfg = $null
$cfgFile = Join-Path $repo 'config\database.php'
if ((Test-Path $cfgFile) -and (Test-Path $PhpExe)) {
    $appCfg = & $PhpExe -r 'echo json_encode(require $argv[1]);' $cfgFile | ConvertFrom-Json
}
if ($Port -eq 0) { $Port = if ($appCfg -and $appCfg.port) { [int]$appCfg.port } else { 3306 } }
$base = @("--default-character-set=utf8mb4", "--protocol=TCP", "--host=127.0.0.1", "--port=$Port", "--user=$User")
if ($Password -ne '') { $base += "--password=$Password" }

function Invoke-Scalar([string]$Sql, [string]$Db = '') {
    $a = $base + @('--batch', '--skip-column-names')
    if ($Db -ne '') { $a += $Db }
    $r = & $MysqlExe @a -e $Sql
    if ($LASTEXITCODE -ne 0) { throw "Query failed: $Sql" }
    return "$r".Trim()
}

$version = Invoke-Scalar 'SELECT VERSION()'
Write-Host "Server:  $version (port $Port)"
Write-Host "Backup:  $File"
Write-Host "Target:  $Database"

$exists = (Invoke-Scalar "SELECT COUNT(*) FROM information_schema.schemata WHERE schema_name = '$Database'") -eq '1'
if (-not $Force) {
    $what = if ($exists) { "DROPS database $Database (a safety backup is taken first) and restores" } else { "creates database $Database from" }
    $answer = Read-Host "This $what the backup above. Type YES to continue"
    if ($answer -ne 'YES') { Write-Host 'Aborted.'; exit 1 }
}

# ---- 1. protect what is there ------------------------------------------------
if ($exists) {
    Write-Host "`n1. $Database exists: taking a safety backup first ..."
    & (Join-Path $PSScriptRoot 'backup-db.ps1') -Database $Database -Label 'before-restore' `
        -MysqlExe $MysqlExe -PhpExe $PhpExe -User $User -Password $Password -Port $Port
} else {
    Write-Host "`n1. $Database does not exist yet: nothing to protect."
}

# ---- 2. recreate and load -----------------------------------------------------
$sw = [Diagnostics.Stopwatch]::StartNew()
& $MysqlExe @base -e "DROP DATABASE IF EXISTS ``$Database``; CREATE DATABASE ``$Database`` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
if ($LASTEXITCODE -ne 0) { throw "Could not recreate $Database." }
& $MysqlExe @base $Database -e "source $($File -replace '\\', '/')"
if ($LASTEXITCODE -ne 0) { throw "Loading the dump failed (exit $LASTEXITCODE)." }
Write-Host ("2. Loaded into {0} ({1:N1}s)" -f $Database, $sw.Elapsed.TotalSeconds)

# ---- 3. accounts and grants (live database only) -----------------------------
$isLive = $Database -eq 'tara_pangasinan'
if ($isLive) {
    $sql = (Join-Path $repo 'sql') -replace '\\', '/'
    & $MysqlExe @base -e "source $sql/09_security.sql"
    if ($LASTEXITCODE -ne 0) { throw "09_security.sql failed." }
    if ($appCfg -and $appCfg.user -eq 'tara_app' -and "$($appCfg.password)" -ne '') {
        # Same as build-db.ps1: the password goes through a temp file, never a command line.
        $pw  = "$($appCfg.password)" -replace '\\', '\\\\' -replace "'", "''"
        $tmp = Join-Path ([IO.Path]::GetTempPath()) ("tara_pw_{0}.sql" -f [guid]::NewGuid())
        [IO.File]::WriteAllText($tmp, "ALTER USER 'tara_app'@'localhost' IDENTIFIED BY '$pw';", (New-Object Text.UTF8Encoding $false))
        try {
            & $MysqlExe @base -e "source $($tmp -replace '\\', '/')"
            if ($LASTEXITCODE -ne 0) { throw "Setting the tara_app password failed." }
        } finally { Remove-Item $tmp -Force }
    }
    Write-Host "3. Accounts, roles and grants re-applied (09_security.sql)"
} else {
    Write-Host "3. Copy only: the app accounts keep their grants on tara_pangasinan, none on $Database"
}

# ---- 4. verify ---------------------------------------------------------------
Write-Host "`n4. Verifying $Database ..."
$out = @()

if ($manifest) {
    $want = @{}
    foreach ($l in [IO.File]::ReadAllLines($manifest)) {
        $p = $l -split "`t"
        if ($p.Count -eq 3) { $want[$p[0]] = $p }
    }
    $have = & $MysqlExe @base --batch --skip-column-names -e "SELECT table_name FROM information_schema.tables WHERE table_schema = '$Database' AND table_type = 'BASE TABLE' ORDER BY table_name"
    $have = @($have)
    $out += "manifest: same tables ($($want.Count) in backup, $($have.Count) restored)`t" +
            $(if ($want.Count -eq $have.Count -and @($have | Where-Object { -not $want.ContainsKey($_) }).Count -eq 0) { 'PASS' } else { 'FAIL' })
    foreach ($t in $have) {
        if (-not $want.ContainsKey($t)) { continue }
        $n  = Invoke-Scalar "SELECT COUNT(*) FROM ``$t``" $Database
        $ck = ((Invoke-Scalar "CHECKSUM TABLE ``$t``" $Database) -split "`t")[1]
        $ok = ($n -eq $want[$t][1]) -and ($ck -eq $want[$t][2])
        $out += "manifest: $t rows $n / checksum $ck`t" + $(if ($ok) { 'PASS' } else { 'FAIL' })
    }
} else {
    Write-Host "   (no manifest next to the dump: skipping the row-count / checksum comparison)"
}

$sqlDir = (Join-Path $repo 'sql\tests') -replace '\\', '/'
foreach ($t in 'verify.sql', 'behavior.sql') {
    $out += & $MysqlExe @base --batch --skip-column-names $Database -e "source $sqlDir/$t"
    if ($LASTEXITCODE -ne 0) { throw "$t failed to run against $Database (exit $LASTEXITCODE)." }
}
if ($isLive -and $appCfg -and $appCfg.user -eq 'tara_app') {
    $out += & (Join-Path $PSScriptRoot 'test-security.ps1') -MysqlExe $MysqlExe -PhpExe $PhpExe
}

$rows = @($out | Where-Object { $_ -match "`t(PASS|FAIL)$" })
$fail = @($rows | Where-Object { $_ -match "`tFAIL$" })
$rows | ForEach-Object { Write-Host ("  " + ($_ -replace "`t", '  ')) }
Write-Host ("`n{0} checks: {1} PASS, {2} FAIL" -f $rows.Count, ($rows.Count - $fail.Count), $fail.Count)
if (-not $isLive) { Write-Host "When done inspecting: DROP DATABASE $Database;" }
if ($fail.Count -gt 0 -or $rows.Count -eq 0) { exit 1 }
exit 0
