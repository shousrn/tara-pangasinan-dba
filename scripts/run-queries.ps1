<#
.SYNOPSIS
  Runs the query pack (sql/queries/NN_*.sql) against a freshly built database,
  checks every query's "-- Expected:" line against the real output, and
  regenerates the results part of docs/DBA/03-QUERY-PACK.md.

.DESCRIPTION
  DESTRUCTIVE unless -NoRebuild: the database is first rebuilt with
  build-db.ps1 (sql/00 drops tara_pangasinan), so the output is always taken
  from the seeded state and is identical on every run.

  Query file format (one block per query):
      -- (two box-drawing dashes) Q01 (middle dot) Title (dashes)
      -- Concept: what the query demonstrates
      -- Expected: what the output must show
      -- @as tara_app            (optional: run while logged in as this account)
      <SQL ...>
      -- @session A / -- @session B   (optional: A runs in the background, B starts 1.5 s later)

  Each block runs in its own client session with --force, so an intended error
  does not stop the rest of the block. Checks taken from the Expected line:
    "error NNNN"   that error must appear; any other error is a failure
    "N row(s)"     the LAST result table printed must have N rows (the last such phrase counts)

  Output is captured with cmd's byte-for-byte redirection into a file and read
  back as UTF-8 (PowerShell's own pipeline would re-encode it and garble the peso sign and dashes).
  Error lines lose their temp-file path; any password hash is masked.
  Passwords travel in MYSQL_PWD, never on a command line or in a file.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File scripts\run-queries.ps1 -Force
#>
param(
    [string]$MysqlExe       = 'C:\xampp\mysql\bin\mysql.exe',
    [string]$PhpExe         = 'C:\xampp\php\php.exe',
    [string]$ReportPassword = 'CHANGE_ME_report',
    [string]$AdminPassword  = 'CHANGE_ME_admin',
    [switch]$NoRebuild,              # run against the database as it is
    [switch]$Force,                  # skip the "rebuild?" confirmation
    [string]$Doc = ''                # default docs/DBA/03-QUERY-PACK.md
)

$ErrorActionPreference = 'Stop'
# PowerShell 5.1 reads this file as ANSI, so it stays pure ASCII; the Unicode characters it needs are built here.
$EM = [string][char]0x2014; $EN = [string][char]0x2013; $BOX = [string][char]0x2500; $DOT = [string][char]0x00B7
$reHeader = '^-- ' + $BOX + $BOX + ' (Q\d+) ' + $DOT + ' (.+?)[\s' + $BOX + ']*$'
$reIntro  = '^-- (?!' + $BOX + ')(.*)$'
$repo = Split-Path -Parent $PSScriptRoot
if ($Doc -eq '') { $Doc = Join-Path $repo 'docs\DBA\03-QUERY-PACK.md' }
$utf8 = New-Object System.Text.UTF8Encoding($false)
$tmp  = Join-Path $env:TEMP 'tara-run-queries'
New-Item -ItemType Directory -Force $tmp | Out-Null

$cfg  = & $PhpExe -r 'echo json_encode(require $argv[1]);' (Join-Path $repo 'config\database.php') | ConvertFrom-Json
$port = if ($cfg.port) { [int]$cfg.port } else { 3306 }
$pass = @{ root = ''; tara_app = "$($cfg.password)"; tara_report = $ReportPassword; tara_admin = $AdminPassword }

# -- 1. Fresh, seeded database --
if (-not $NoRebuild) {
    if (-not $Force) {
        $answer = Read-Host 'This DROPS and rebuilds database tara_pangasinan first. Type YES to continue'
        if ($answer -ne 'YES') { Write-Host 'Aborted.'; exit 1 }
    }
    Write-Host 'Rebuilding the database (seeded state) ...'
    $build = & (Join-Path $PSScriptRoot 'build-db.ps1') -MysqlExe $MysqlExe -PhpExe $PhpExe -Force 6>&1 | Out-String
    if ($build -notmatch '(\d+) checks: \1 PASS, 0 FAIL') { Write-Host $build; throw 'build-db.ps1 did not pass; query pack not run.' }
}

# -- 2. Helpers --
function New-MysqlBatch([string]$Account, [string]$Sql) {
    # Writes the SQL and a one-line .cmd that runs it; returns the output path and the .cmd path.
    $id  = [guid]::NewGuid().ToString('N').Substring(0, 10)
    $in  = Join-Path $tmp "$id.sql"
    $out = Join-Path $tmp "$id.out"
    $bat = Join-Path $tmp "$id.cmd"
    [IO.File]::WriteAllText($in, $Sql, $utf8)
    $line = "@`"$MysqlExe`" --protocol=TCP --host=localhost --port=$port --user=$Account " +
            "--default-character-set=utf8mb4 --table --force --unbuffered tara_pangasinan " +
            "-e `"source $($in -replace '\\', '/')`" > `"$out`" 2>&1"
    [IO.File]::WriteAllText($bat, $line, [Text.Encoding]::ASCII)
    return @{ Out = $out; Bat = $bat; In = $in }
}

function Read-Output($job) {
    $text = [IO.File]::ReadAllText($job.Out, $utf8)
    Remove-Item $job.Out, $job.Bat, $job.In -ErrorAction SilentlyContinue
    $text = $text -replace "`r`n", "`n"
    $text = $text -replace " at line \d+ in file: '[^']*'", ''
    $text = $text -replace "IDENTIFIED BY PASSWORD '[^']*'", "IDENTIFIED BY PASSWORD '<hidden>'"
    return $text.TrimEnd()
}

function Set-Password([string]$Account) {
    if ($pass[$Account]) { $env:MYSQL_PWD = $pass[$Account] } else { Remove-Item Env:MYSQL_PWD -ErrorAction SilentlyContinue }
}

function Invoke-Block($block) {
    Set-Password $block.As
    try {
        $body = $block.Body -join "`n"
        if ($body -notmatch '(?m)^-- @session A') {
            $job = New-MysqlBatch $block.As $body
            cmd /c $job.Bat | Out-Null
            return Read-Output $job
        }
        # Two concurrent sessions: A in the background, B 1.5 s later.
        $parts = [regex]::Split($body, '(?m)^-- @session B\s*$')
        $jobA = New-MysqlBatch $block.As ($parts[0] -replace '(?m)^-- @session A\s*$', '')
        $jobB = New-MysqlBatch $block.As $parts[1]
        $procA = Start-Process -FilePath 'cmd.exe' -ArgumentList '/c', $jobA.Bat -NoNewWindow -PassThru
        Start-Sleep -Milliseconds 1500
        cmd /c $jobB.Bat | Out-Null
        $procA.WaitForExit()
        return "-- session A`n" + (Read-Output $jobA) + "`n-- session B`n" + (Read-Output $jobB)
    } finally {
        Remove-Item Env:MYSQL_PWD -ErrorAction SilentlyContinue
    }
}

function Get-LastTableRows([string]$Out) {
    # --table output: +---+ border, | header |, +---+ border, | rows |, +---+ border.
    $counts = @(); $inTable = $false; $borders = 0; $rows = 0
    foreach ($l in $Out -split "`n") {
        if ($l -match '^\+[-+]+\+$') {
            if (-not $inTable) { $inTable = $true; $borders = 1; $rows = 0 }
            else { $borders++; if ($borders -eq 3) { $counts += $rows; $inTable = $false } }
        } elseif ($inTable -and $borders -eq 2 -and $l.StartsWith('|')) { $rows++ }
    }
    if ($counts.Count -eq 0) { return 0 }
    return $counts[-1]
}

function Test-Block($block, [string]$Out) {
    $problems = @()
    $want = @([regex]::Matches($block.Expected, 'error (\d{4,5})') | ForEach-Object { $_.Groups[1].Value })
    $got  = @([regex]::Matches($Out, '(?m)^ERROR (\d+)') | ForEach-Object { $_.Groups[1].Value })
    foreach ($e in $want) { if ($got -notcontains $e) { $problems += "expected error $e did not occur" } }
    foreach ($e in ($got | Select-Object -Unique)) { if ($want -notcontains $e) { $problems += "unexpected error $e" } }
    $rowPhrases = [regex]::Matches($block.Expected, '(\d+) rows?\b')
    if ($rowPhrases.Count -gt 0) {
        $wantRows = [int]$rowPhrases[$rowPhrases.Count - 1].Groups[1].Value
        $gotRows  = Get-LastTableRows $Out
        if ($gotRows -ne $wantRows) { $problems += "expected $wantRows row(s) in the last result, got $gotRows" }
    }
    if ($want.Count -eq 0 -and $rowPhrases.Count -eq 0) { $problems += 'Expected line names no row count or error to check' }
    return $problems
}

function Read-PackFile([string]$Path) {
    $lines = ([IO.File]::ReadAllText($Path, $utf8) -replace "`r`n", "`n") -split "`n"
    $intro = @(); $blocks = @(); $cur = $null; $field = $null
    foreach ($line in $lines) {
        if ($line -match $reHeader) {
            $cur = @{ Id = $Matches[1]; Title = $Matches[2]; Concept = ''; Expected = ''; As = 'root'; Body = @() }
            $blocks += $cur; $field = $null
            continue
        }
        if ($null -eq $cur) {
            if ($line -match $reIntro) { $intro += $Matches[1].Trim() }
            continue
        }
        if ($cur.Body.Count -eq 0) {
            if ($line -match '^-- Concept:\s*(.*)$')  { $cur.Concept  = $Matches[1]; $field = 'Concept';  continue }
            if ($line -match '^-- Expected:\s*(.*)$') { $cur.Expected = $Matches[1]; $field = 'Expected'; continue }
            if ($line -match '^-- @as\s+(\w+)')       { $cur.As = $Matches[1]; continue }
            if ($field -and $line -match '^--\s{2,}(.*)$') { $cur[$field] += ' ' + $Matches[1]; continue }
            if ($line.Trim() -eq '') { continue }
        }
        $cur.Body += $line
    }
    foreach ($b in $blocks) {   # drop trailing blank lines
        $n = $b.Body.Count
        while ($n -gt 0 -and $b.Body[$n - 1].Trim() -eq '') { $n-- }
        $b.Body = @($b.Body | Select-Object -First $n)
    }
    return @{ Title = $intro[0]; Intro = (($intro | Select-Object -Skip 1) -join ' '); Blocks = $blocks }
}

# -- 3. Run every file --
$version = (& $MysqlExe --protocol=TCP --host=localhost --port=$port --user=root --batch --skip-column-names -e 'SELECT VERSION()').Trim()
$files   = Get-ChildItem (Join-Path $repo 'sql\queries') -Filter '*.sql' | Where-Object { $_.Name -match '^\d\d_' } | Sort-Object Name
$md      = New-Object System.Text.StringBuilder
$total = 0; $failed = 0; $summary = @()

foreach ($f in $files) {
    $pack = Read-PackFile $f.FullName
    $summary += "| [``$($f.Name)``](#$($f.BaseName -replace '_', '-')) | $($pack.Title -replace ('^Query pack \d+ ' + $EM + ' '), '') | $($pack.Blocks[0].Id)$EN$($pack.Blocks[-1].Id) |"
    [void]$md.AppendLine("<a id=`"$($f.BaseName -replace '_', '-')`"></a>")
    [void]$md.AppendLine("## $($pack.Title -replace '^Query pack ', '') (``sql/queries/$($f.Name)``)")
    [void]$md.AppendLine()
    [void]$md.AppendLine($pack.Intro)
    [void]$md.AppendLine()

    foreach ($b in $pack.Blocks) {
        $total++
        $out = Invoke-Block $b
        $problems = Test-Block $b $out
        $ok = $problems.Count -eq 0
        if (-not $ok) { $failed++ }
        Write-Host ("{0}  {1}  {2}{3}" -f $b.Id, $(if ($ok) { 'PASS' } else { 'FAIL' }), $b.Title, $(if ($ok) { '' } else { "  <- $($problems -join '; ')" }))

        [void]$md.AppendLine("### $($b.Id) $EM $($b.Title)")
        [void]$md.AppendLine()
        [void]$md.AppendLine("**Concept:** $($b.Concept)  ")
        [void]$md.AppendLine("**Expected:** $($b.Expected)  ")
        if ($b.As -ne 'root') { [void]$md.AppendLine("**Runs as:** ``$($b.As)``  ") }
        [void]$md.AppendLine("**Check:** $(if ($ok) { "PASS $EM the output below matches" } else { "FAIL $EM " + ($problems -join '; ') })")
        [void]$md.AppendLine()
        [void]$md.AppendLine('```sql')
        [void]$md.AppendLine(($b.Body -join "`n"))
        [void]$md.AppendLine('```')
        [void]$md.AppendLine()
        [void]$md.AppendLine('```text')
        [void]$md.AppendLine($(if ($out -eq '') { '(no output: the result set is empty)' } else { $out }))
        [void]$md.AppendLine('```')
        [void]$md.AppendLine()
    }
}

# -- 4. Write the generated part of the document --
$head = @(
    "<!-- BEGIN GENERATED by scripts/run-queries.ps1 $EM edit the .sql files, not this part -->",
    '',
    "Server: **$version**. Database rebuilt from ``sql/00``$EN``09`` immediately before the run.",
    "Result: **$total queries, $($total - $failed) checks PASS, $failed FAIL.**",
    '',
    '| File | Topic | Queries |',
    '|---|---|---|'
) + $summary + @('', '')
$generated = ($head -join "`n") + $md.ToString().TrimEnd() + "`n`n<!-- END GENERATED -->"

$docText = if (Test-Path $Doc) { [IO.File]::ReadAllText($Doc, $utf8) } else { '' }
$useCrlf = $docText.Contains("`r`n")   # keep the checkout's line endings (git autocrlf)
$docText = $docText -replace "`r`n", "`n"
$pattern = '(?s)<!-- BEGIN GENERATED.*?<!-- END GENERATED -->'
if ($docText -match $pattern) {
    $docText = [regex]::Replace($docText, $pattern, { param($m) $generated })
} else {
    $docText = $docText.TrimEnd() + "`n`n" + $generated + "`n"
}
# Captured client output carries CRLF; normalise once so the file has one line ending.
$docText = $docText -replace "`r`n", "`n"
if ($useCrlf) { $docText = $docText -replace "`n", "`r`n" }
[IO.File]::WriteAllText($Doc, $docText, $utf8)

Write-Host ''
Write-Host "$total queries: $($total - $failed) PASS, $failed FAIL"
Write-Host "Written: $Doc"
if ($failed -gt 0) { exit 1 }
exit 0
