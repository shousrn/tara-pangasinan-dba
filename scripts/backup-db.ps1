<#
.SYNOPSIS
  Takes a full logical backup of tara_pangasinan into backups\ (git-ignored,
  denied over HTTP): one .sql dump plus a .manifest.txt with every table's row
  count and CHECKSUM TABLE value, so a restore can prove it got the same data.

.DESCRIPTION
  mysqldump options and why:
    --single-transaction   consistent InnoDB snapshot without locking the app out
    --routines --triggers --events
                           functions/procedures, triggers and events travel with the data
    --hex-blob             binary columns survive any client character set
    --default-character-set=utf8mb4
                           peso sign, dashes and emoji round-trip unchanged
    --result-file          the client writes the file itself; nothing is piped
                           or redirected through PowerShell (that re-encodes text)
  The dump names no database (no CREATE DATABASE / USE), so restore-db.ps1 can
  load it into any database name, e.g. tara_pangasinan_restore.
  Accounts, roles and grants live in the mysql system schema, not in this dump:
  sql/09_security.sql recreates them (restore-db.ps1 does that when restoring
  over tara_pangasinan).

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File scripts\backup-db.ps1
  powershell -ExecutionPolicy Bypass -File scripts\backup-db.ps1 -Label before-demo
#>
param(
    [string]$Database = 'tara_pangasinan',
    [string]$Label    = '',              # optional suffix, e.g. before-restore
    [string]$OutDir   = '',              # default: <repo>\backups
    [string]$MysqlExe = 'C:\xampp\mysql\bin\mysql.exe',
    [string]$DumpExe  = 'C:\xampp\mysql\bin\mysqldump.exe',
    [string]$PhpExe   = 'C:\xampp\php\php.exe',
    [string]$User     = 'root',
    [string]$Password = '',
    [int]$Port        = 0               # 0 = 'port' from config/database.php, else 3306
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
if ($OutDir -eq '') { $OutDir = Join-Path $repo 'backups' }
foreach ($exe in $MysqlExe, $DumpExe) { if (-not (Test-Path $exe)) { throw "Not found: $exe" } }

if ($Port -eq 0) {
    $Port = 3306
    $cfgFile = Join-Path $repo 'config\database.php'
    if ((Test-Path $cfgFile) -and (Test-Path $PhpExe)) {
        $cfg = & $PhpExe -r 'echo json_encode(require $argv[1]);' $cfgFile | ConvertFrom-Json
        if ($cfg.port) { $Port = [int]$cfg.port }
    }
}
$conn = @("--protocol=TCP", "--host=127.0.0.1", "--port=$Port", "--user=$User", "--default-character-set=utf8mb4")
if ($Password -ne '') { $env:MYSQL_PWD = $Password }   # never on the command line

try {
    $exists = & $MysqlExe @conn --batch --skip-column-names -e "SELECT COUNT(*) FROM information_schema.schemata WHERE schema_name = '$Database'"
    if ($LASTEXITCODE -ne 0) { throw "Cannot connect on port $Port. Is MySQL started in XAMPP?" }
    if ("$exists".Trim() -ne '1') { throw "Database $Database does not exist." }

    New-Item -ItemType Directory -Force $OutDir | Out-Null
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $name  = if ($Label -ne '') { "${Database}_${stamp}_$Label" } else { "${Database}_$stamp" }
    $dump  = Join-Path $OutDir "$name.sql"
    $mani  = Join-Path $OutDir "$name.manifest.txt"

    $sw = [Diagnostics.Stopwatch]::StartNew()
    & $DumpExe @conn --single-transaction --routines --triggers --events --hex-blob `
        "--result-file=$dump" $Database
    if ($LASTEXITCODE -ne 0) { throw "mysqldump failed (exit $LASTEXITCODE)." }
    $tail = [IO.File]::ReadAllLines($dump) | Select-Object -Last 1
    if ($tail -notmatch '^-- Dump completed') { throw "Dump looks truncated: last line is '$tail'." }

    # Manifest: one line per base table, "<table><TAB><rows><TAB><checksum>".
    # Views are left out (no data of their own); restore-db.ps1 counts objects.
    $tables = & $MysqlExe @conn --batch --skip-column-names -e "SELECT table_name FROM information_schema.tables WHERE table_schema = '$Database' AND table_type = 'BASE TABLE' ORDER BY table_name"
    $lines = foreach ($t in $tables) {
        $n  = & $MysqlExe @conn --batch --skip-column-names $Database -e "SELECT COUNT(*) FROM ``$t``"
        $ck = & $MysqlExe @conn --batch --skip-column-names $Database -e "CHECKSUM TABLE ``$t``"
        "{0}`t{1}`t{2}" -f $t, "$n".Trim(), ("$ck" -split "`t")[1]
    }
    [IO.File]::WriteAllLines($mani, [string[]]$lines, (New-Object Text.UTF8Encoding $false))

    $kb = [math]::Round((Get-Item $dump).Length / 1KB)
    Write-Host ("Backup:   {0} ({1} KB, {2:N1}s)" -f $dump, $kb, $sw.Elapsed.TotalSeconds)
    Write-Host ("Manifest: {0} ({1} tables)" -f $mani, @($lines).Count)
} finally {
    Remove-Item Env:MYSQL_PWD -ErrorAction SilentlyContinue
}
