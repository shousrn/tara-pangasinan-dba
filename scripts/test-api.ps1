<#
.SYNOPSIS
  End-to-end test of every JSON endpoint under api/, through Apache, as a
  guest and as the demo user. Each check prints "<label><TAB>PASS|FAIL".

.DESCRIPTION
  The checks assert the HTTP status, the JSON envelope and, for every write,
  the row it left in the database (read back as root with XAMPP's client).

  Writes are real (bookings, reviews with a photo upload, saved spots,
  contact messages, a new account, login attempts, audit rows), so the
  script REBUILDS the database before and after the run with
  scripts/build-db.ps1: results are repeatable and the seeded demo data is
  restored. Without -Force it asks first.

  Needs Apache + MySQL running and the app at $BaseUrl.

.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File scripts\test-api.ps1 -Force
#>
param(
    [string]$BaseUrl  = 'http://localhost/tara-pangasinan/api',
    [string]$MysqlExe = 'C:\xampp\mysql\bin\mysql.exe',
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$repo  = Split-Path -Parent $PSScriptRoot
$build = Join-Path $PSScriptRoot 'build-db.ps1'

if (-not $Force) {
    $answer = Read-Host "This rebuilds database tara_pangasinan before and after the test. Type YES to continue"
    if ($answer -ne 'YES') { Write-Host 'Aborted.'; exit 1 }
}

function Reset-Database {
    & $build -Force 6>$null | Out-Null     # 6>$null hides build-db's Write-Host lines
    if ($LASTEXITCODE -ne 0) { throw "Database rebuild failed (run scripts\build-db.ps1 to see why)." }
}

# ── helpers ──────────────────────────────────────────────────────────────────
$tmp      = Join-Path ([IO.Path]::GetTempPath()) ("tara_api_" + [guid]::NewGuid())
New-Item -ItemType Directory $tmp | Out-Null
$jar      = Join-Path $tmp 'cookies.txt'
$bodyFile = Join-Path $tmp 'body.json'
$utf8     = New-Object Text.UTF8Encoding $false
$port     = (& 'C:\xampp\php\php.exe' -r 'echo json_encode(require $argv[1]);' (Join-Path $repo 'config\database.php') | ConvertFrom-Json).port
$results  = New-Object System.Collections.Generic.List[string]

# One scalar from the database, as root (read-only checks).
function Get-Db([string]$Sql) {
    $out = & $MysqlExe --protocol=TCP --host=127.0.0.1 --port=$port --user=root --default-character-set=utf8mb4 `
        --batch --skip-column-names tara_pangasinan -e $Sql
    if ($LASTEXITCODE -ne 0) { throw "DB query failed: $Sql" }
    return ($out | Select-Object -First 1)
}

# Calls the API with curl (cookie jar = the browser session).
# -Json: hashtable sent as a JSON body.  -Form: multipart fields; a
# [IO.FileInfo] value is uploaded as a file.  Returns @{ Status; Body; Raw }.
function Invoke-Api([string]$Method, [string]$Path, $Json = $null, $Form = $null, [string]$Origin = '') {
    $a = @('-s', '-b', $jar, '-c', $jar, '-w', "`n%{http_code}", '-X', $Method)
    if ($Origin) { $a += @('-H', "Origin: $Origin") }
    if ($null -ne $Json) {
        [IO.File]::WriteAllText($bodyFile, ($Json | ConvertTo-Json -Depth 6 -Compress), $utf8)
        $a += @('-H', 'Content-Type: application/json', '--data-binary', "@$bodyFile")
    }
    if ($null -ne $Form) {
        foreach ($k in $Form.Keys) {
            $v = $Form[$k]
            if ($v -is [IO.FileInfo]) { $a += @('-F', "$k=@$($v.FullName)") }
            else { $a += @('--form-string', "$k=$v") }
        }
    }
    $lines  = @(& curl.exe @a "$BaseUrl/$Path")
    $status = [int]$lines[-1]
    $raw    = ($lines[0..($lines.Count - 2)] -join "`n")
    $body   = $null
    try { $body = $raw | ConvertFrom-Json } catch { }
    return @{ Status = $status; Body = $body; Raw = $raw }
}

function Check([string]$Label, [bool]$Ok, [string]$Detail = '') {
    $line = "{0}`t{1}" -f $Label, ($(if ($Ok) { 'PASS' } else { 'FAIL' }))
    if (-not $Ok -and $Detail) { $line = "{0}  [{1}]`t{2}" -f $Label, $Detail, 'FAIL' }
    $results.Add($line); Write-Host $line
    if ($Label -like 'auth/login demo user*' -and -not $Ok) { throw 'Demo login failed; the remaining checks need a session.' }
}

# Status + success flag in one check; returns the response for more checks.
function Expect([string]$Label, [int]$Status, $Resp) {
    $ok = $Resp.Status -eq $Status -and $null -ne $Resp.Body -and $Resp.Body.success -eq ($Status -lt 300)
    $raw = $Resp.Raw; if ($raw.Length -gt 160) { $raw = $raw.Substring(0, 160) }
    Check "$Label -> $Status" $ok ("got {0}: {1}" -f $Resp.Status, $raw)
    return $Resp
}

Write-Host 'Rebuilding the database (seeded state) ...'
Reset-Database

try {
    $future  = (Get-Date).AddDays(7).ToString('yyyy-MM-dd')
    $future2 = (Get-Date).AddDays(8).ToString('yyyy-MM-dd')
    $past    = (Get-Date).AddDays(-1).ToString('yyyy-MM-dd')

    # ═══ Guest: catalog (read-only) ═══════════════════════════════════════
    $r = Expect 'spots/list' 200 (Invoke-Api GET 'spots/list.php')
    $s = $r.Body.data
    Check 'spots/list: 14 active spots' ($s.Count -eq 14) "got $($s.Count)"
    $keys = 'id','title','location','category','rating','reviews','shortDesc','image','lat','lng','hours','entrance','activities','gallery','tips','stats','municipality','district','fees'
    $missing = $keys | Where-Object { $s[0].PSObject.Properties.Name -notcontains $_ }
    Check 'spots/list: v1 keys kept + municipality/district/fees' (-not $missing) ($missing -join ',')
    $hi = $s | Where-Object { $_.id -eq 'hundred-islands' }
    Check 'spots/list: rating/reviews come from the reviews table' (
        $hi.reviews -eq [int](Get-Db "SELECT COUNT(*) FROM reviews WHERE spot_id = 1") -and
        $hi.rating  -eq [double](Get-Db "SELECT ROUND(AVG(rating), 2) FROM reviews WHERE spot_id = 1"))

    $r = Expect 'spots/list?category=Beach' 200 (Invoke-Api GET 'spots/list.php?category=Beach')
    Check 'spots/list?category=Beach: only beaches' (@($r.Body.data | Where-Object { $_.category -ne 'Beach' }).Count -eq 0 -and $r.Body.data.Count -gt 0)
    $r = Expect 'spots/list?municipality=bolinao' 200 (Invoke-Api GET 'spots/list.php?municipality=bolinao')
    Check 'spots/list?municipality=bolinao: 5 spots' ($r.Body.data.Count -eq 5)
    $r = Expect 'spots/list?search=hund (FULLTEXT prefix)' 200 (Invoke-Api GET 'spots/list.php?search=hund')
    Check 'spots/list?search=hund: hundred-islands' ($r.Body.data.Count -eq 1 -and $r.Body.data[0].id -eq 'hundred-islands')

    $r = Expect 'spots/get?id=hundred-islands' 200 (Invoke-Api GET 'spots/get.php?id=hundred-islands')
    Check 'spots/get: municipality + district' ($r.Body.data.municipality.slug -eq 'alaminos-city' -and $r.Body.data.district.no -eq 1)
    Expect 'spots/get unknown slug' 404 (Invoke-Api GET 'spots/get.php?id=no-such-spot') | Out-Null
    Expect 'spots/get invalid slug' 422 (Invoke-Api GET 'spots/get.php?id=Bad%20Slug') | Out-Null

    $r = Expect 'spots/nearby (sp_nearby_spots)' 200 (Invoke-Api GET 'spots/nearby.php?id=hundred-islands&km=30')
    $d = @($r.Body.data | ForEach-Object { [double]$_.distance_km })
    Check 'spots/nearby: nearest first, within 30 km' ($r.Body.data[0].id -eq 'tondol-beach' -and
        (($d | Sort-Object) -join ',') -eq ($d -join ',') -and ($d | Measure-Object -Maximum).Maximum -le 30)
    Expect 'spots/nearby radius 500 (SIGNAL 50422)' 422 (Invoke-Api GET 'spots/nearby.php?id=hundred-islands&km=500') | Out-Null
    Expect 'spots/nearby unknown slug (SIGNAL 50404)' 404 (Invoke-Api GET 'spots/nearby.php?id=no-such-spot') | Out-Null

    $r = Expect 'spots/tours' 200 (Invoke-Api GET 'spots/tours.php')
    Check 'spots/tours: tours, add-ons and slots from the DB' (
        $r.Body.data.tours.Count -eq [int](Get-Db 'SELECT COUNT(*) FROM tours WHERE is_active = 1') -and
        $r.Body.data.addons.Count -eq [int](Get-Db 'SELECT COUNT(*) FROM addons WHERE is_active = 1') -and
        (($r.Body.data.time_slots | ForEach-Object { $_.value }) -join '|') -eq '6:00 AM|8:00 AM|1:00 PM')

    $r = Expect 'locations/districts' 200 (Invoke-Api GET 'locations/districts.php')
    Check 'locations/districts: 6 districts, 48 towns, census total' ($r.Body.data.districts.Count -eq 6 -and
        $r.Body.data.province.totals.municipalities -eq 48 -and
        $r.Body.data.province.totals.population -eq [int](Get-Db 'SELECT SUM(population) FROM v_municipality_directory'))
    $r = Expect 'locations/municipalities?district=1' 200 (Invoke-Api GET 'locations/municipalities.php?district=1')
    Check 'locations/municipalities?district=1: count matches DB' ($r.Body.data.Count -eq [int](Get-Db 'SELECT COUNT(*) FROM v_municipality_directory WHERE district_no = 1'))
    $r = Expect 'locations/municipality?slug=bolinao' 200 (Invoke-Api GET 'locations/municipality.php?slug=bolinao')
    Check 'locations/municipality: profile + spots + activities' ($r.Body.data.municipality.name -eq 'Bolinao' -and
        $r.Body.data.spots.Count -eq 5 -and $r.Body.data.activities.Count -gt 0)
    Expect 'locations/municipality unknown' 404 (Invoke-Api GET 'locations/municipality.php?slug=atlantis') | Out-Null
    $r = Expect 'delicacies/list' 200 (Invoke-Api GET 'delicacies/list.php')
    Check 'delicacies/list: all delicacies' ($r.Body.data.Count -eq [int](Get-Db 'SELECT COUNT(*) FROM delicacies'))
    $r = Expect 'festivals/list?month=5' 200 (Invoke-Api GET 'festivals/list.php?month=5')
    Check 'festivals/list?month=5: Bangus + Pista''y Dayat' ((($r.Body.data | ForEach-Object { $_.id }) -join ',') -eq 'bangus-festival,pista-y-dayat')

    $r = Expect 'reviews/list' 200 (Invoke-Api GET 'reviews/list.php?spot_id=hundred-islands')
    Check 'reviews/list: total matches DB, no e-mail or user id leaked' (
        $r.Body.data.total -eq [int](Get-Db 'SELECT COUNT(*) FROM reviews WHERE spot_id = 1') -and
        $r.Raw -notmatch '@' -and $r.Raw -notmatch '"user_id"')

    $r = Expect 'promos/validate TARA10' 200 (Invoke-Api POST 'promos/validate.php' @{ code = 'TARA10' })
    Check 'promos/validate: 10 percent' ($r.Body.data.discount_type -eq 'percent' -and $r.Body.data.discount_value -eq 10)
    Expect 'promos/validate inactive SUMMER2026' 404 (Invoke-Api POST 'promos/validate.php' @{ code = 'SUMMER2026' }) | Out-Null

    # ═══ Guest: access control and input rules ═══════════════════════════
    $r = Expect 'auth/session (guest)' 200 (Invoke-Api GET 'auth/session.php')
    Check 'auth/session: logged_in false' ($r.Body.data.logged_in -eq $false)
    Expect 'saved/toggle as guest' 401 (Invoke-Api POST 'saved/toggle.php' @{ spot_id = 'bolinao-falls' }) | Out-Null
    Expect 'bookings/list as guest' 401 (Invoke-Api GET 'bookings/list.php') | Out-Null
    Expect 'reviews/create as guest' 401 (Invoke-Api POST 'reviews/create.php' $null @{ spot_id = 'sky-plaza'; rating = '5'; body = 'Guests cannot review.' }) | Out-Null
    Expect 'bookings/create via GET' 405 (Invoke-Api GET 'bookings/create.php') | Out-Null
    Expect 'POST from another site (Origin check)' 403 (Invoke-Api POST 'promos/validate.php' @{ code = 'TARA10' } -Origin 'http://evil.example') | Out-Null
    Expect 'auth/login wrong password' 401 (Invoke-Api POST 'auth/login.php' @{ email = 'demo@panel.test'; password = 'wrong-password' }) | Out-Null
    Check 'auth/login: failed attempt logged' ((Get-Db "SELECT COUNT(*) FROM login_attempts WHERE email = 'demo@panel.test' AND succeeded = 0") -eq '1')

    $before = [int](Get-Db 'SELECT COUNT(*) FROM contact_messages')
    $r = Expect 'contact/submit (guest)' 200 (Invoke-Api POST 'contact/submit.php' @{ fname = 'Api'; lname = 'Tester'; email = 'api.tester@example.com'; subject = 'other'; message = 'Guest message from test-api.ps1' })
    Check 'contact/submit: stored with user_id NULL' ((Get-Db "SELECT COUNT(*) FROM contact_messages WHERE email = 'api.tester@example.com' AND user_id IS NULL") -eq '1')

    # Guest booking: user_id NULL, price recomputed on the server
    $r = Expect 'bookings/create (guest)' 200 (Invoke-Api POST 'bookings/create.php' @{
        tour_id = 'tondol-beach'; date = $future; time = '6:00 AM'; adults = 1; children = 0; infants = 0
        addon_ids = @(); promo_code = $null; name = 'Guest Booker'; email = 'guest@example.com'; phone = '0917 000 0000'; requests = ''
        total = 1 })   # a client-sent total is ignored
    Check 'bookings/create (guest): user_id NULL, total from DB price' (
        (Get-Db "SELECT CONCAT(IFNULL(user_id, 'NULL'), '/', total) FROM bookings WHERE reference = '$($r.Body.data.ref)'") -eq 'NULL/400.00')

    # Concurrency: 12 guest bookings of 5 people sent at the same moment for one
    # 30-place slot. lock_tour_capacity() (SELECT ... FOR UPDATE) must serialize
    # them: exactly 6 succeed, 6 get 409, never more than 30 places taken.
    # HttpClient without cookies, so PHP's per-session file lock can't serialize them instead.
    Add-Type -AssemblyName System.Net.Http
    [Net.ServicePointManager]::DefaultConnectionLimit = 64
    $parDate = (Get-Date).AddDays(9).ToString('yyyy-MM-dd')
    $parCap  = [int](Get-Db "SELECT max_guests_per_slot FROM tours WHERE slug = 'cape-bolinao'")
    $parN = 12; $parEach = 5; $parFit = [math]::Floor($parCap / $parEach)
    $waits0  = [long](Get-Db "SELECT VARIABLE_VALUE FROM information_schema.GLOBAL_STATUS WHERE VARIABLE_NAME = 'INNODB_ROW_LOCK_WAITS'")
    $handler = New-Object Net.Http.HttpClientHandler
    $handler.UseCookies = $false
    $client  = New-Object Net.Http.HttpClient($handler)
    try {
        $tasks = foreach ($i in 1..$parN) {
            $json = @{ tour_id = 'cape-bolinao'; date = $parDate; time = '8:00 AM'; adults = $parEach
                       name = "Parallel Guest $i"; email = "parallel$i@example.com" } | ConvertTo-Json -Compress
            $client.PostAsync("$BaseUrl/bookings/create.php", (New-Object Net.Http.StringContent($json, [Text.Encoding]::UTF8, 'application/json')))
        }
        [Threading.Tasks.Task]::WaitAll([Threading.Tasks.Task[]]$tasks)
        $codes = @($tasks | ForEach-Object { [int]$_.Result.StatusCode })
    } finally { $client.Dispose() }
    $ok200 = @($codes | Where-Object { $_ -eq 200 }).Count
    $full  = @($codes | Where-Object { $_ -eq 409 }).Count
    $taken = Get-Db "SELECT COALESCE(SUM(adults + children), 0) FROM bookings b JOIN tours t USING (tour_id) WHERE t.slug = 'cape-bolinao' AND tour_date = '$parDate' AND slot_id = 2 AND status <> 'cancelled'"
    $waits = [long](Get-Db "SELECT VARIABLE_VALUE FROM information_schema.GLOBAL_STATUS WHERE VARIABLE_NAME = 'INNODB_ROW_LOCK_WAITS'") - $waits0
    Check "capacity under $parN parallel requests: $parFit accepted, $($parN - $parFit) rejected with 409" ($ok200 -eq $parFit -and $full -eq ($parN - $parFit)) "codes: $($codes -join ',')"
    Check "capacity under parallel requests: slot holds exactly $parCap guests" ($taken -eq "$parCap") "taken $taken"
    Write-Host "  (info) InnoDB row-lock waits during the burst: $waits"

    # ═══ Logged in as the demo user ══════════════════════════════════════
    $r = Expect 'auth/login demo user' 200 (Invoke-Api POST 'auth/login.php' @{ email = 'demo@panel.test'; password = 'panelpass1' })
    Check 'auth/login: last_login_at set + success logged' (
        (Get-Db 'SELECT last_login_at IS NOT NULL FROM users WHERE user_id = 1') -eq '1' -and
        (Get-Db "SELECT COUNT(*) FROM login_attempts WHERE email = 'demo@panel.test' AND succeeded = 1") -eq '1')
    Check 'auth/login: audit row attributed to user 1 (@app_user_id)' (
        (Get-Db "SELECT app_user_id FROM audit_log WHERE table_name = 'users' AND record_id = '1' ORDER BY audit_id DESC LIMIT 1") -eq '1')
    $r = Expect 'auth/session (logged in)' 200 (Invoke-Api GET 'auth/session.php')
    Check 'auth/session: user 1' ($r.Body.data.logged_in -eq $true -and $r.Body.data.user.id -eq 1)
    $r = Expect 'profile/get' 200 (Invoke-Api GET 'profile/get.php')
    $u = $r.Body.data.user
    Check 'profile/get: demo e-mail, no password hash' ($u.email -eq 'demo@panel.test' -and $r.Raw -notmatch 'password')
    $r = Expect 'profile/update (city)' 200 (Invoke-Api POST 'profile/update.php' @{ first_name = $u.first_name; last_name = $u.last_name; email = $u.email; phone = "$($u.phone)"; city = 'Dagupan City'; bio = "$($u.bio)" })
    Check 'profile/update: stored' ((Get-Db 'SELECT city FROM users WHERE user_id = 1') -eq 'Dagupan City')
    Expect 'profile/update wrong current password' 401 (Invoke-Api POST 'profile/update.php' @{ first_name = $u.first_name; last_name = $u.last_name; email = $u.email; current_password = 'nope-nope'; new_password = 'newpassword1' }) | Out-Null

    # Saved spots: slug in, slug out, integer spot_id in the table
    Expect 'saved/toggle save bolinao-falls' 200 (Invoke-Api POST 'saved/toggle.php' @{ spot_id = 'bolinao-falls' }) | Out-Null
    $r = Expect 'saved/list' 200 (Invoke-Api GET 'saved/list.php')
    Check 'saved/list: slugs, newest first' ($r.Body.data.saved_ids[0] -eq 'bolinao-falls' -and
        (Get-Db 'SELECT COUNT(*) FROM saved_spots WHERE user_id = 1 AND spot_id = 2') -eq '1')
    $r = Expect 'saved/toggle again (remove)' 200 (Invoke-Api POST 'saved/toggle.php' @{ spot_id = 'bolinao-falls' })
    Check 'saved/toggle: row removed' ($r.Body.data.saved -eq $false -and (Get-Db 'SELECT COUNT(*) FROM saved_spots WHERE user_id = 1 AND spot_id = 2') -eq '0')
    Expect 'saved/toggle unknown spot' 404 (Invoke-Api POST 'saved/toggle.php' @{ spot_id = 'no-such-spot' }) | Out-Null

    # Bookings: create → list → update → cancel → delete
    $price = [double](Get-Db "SELECT price_per_guest FROM tours WHERE slug = 'hundred-islands'")
    $snork = [double](Get-Db "SELECT price FROM addons WHERE code = 'snorkel'")
    $sub   = ($price + $snork) * 3
    $want  = $sub - [math]::Round($sub * 10 / 100)
    $r = Expect 'bookings/create' 200 (Invoke-Api POST 'bookings/create.php' @{
        tour_id = 'hundred-islands'; date = $future; time = '8:00 AM'; adults = 2; children = 1; infants = 1
        addon_ids = @('snorkel'); promo_code = 'TARA10'; name = 'Demo User'; email = 'demo@panel.test'; phone = '0917 111 2222'; requests = 'Test booking' })
    $ref = $r.Body.data.ref
    $bid = [int]$r.Body.data.booking_id
    Check 'bookings/create: server total = (price + add-ons) x 3 - 10%' ([double]$r.Body.data.total -eq $want) "got $($r.Body.data.total), want $want"
    Check 'bookings/create: row has slot 2, unit_price snapshot, user 1' (
        (Get-Db "SELECT CONCAT(slot_id, '/', unit_price, '/', user_id, '/', total) FROM bookings WHERE booking_id = $bid") -eq ("2/{0:F2}/1/{1:F2}" -f $price, $want))
    Check 'bookings/create: add-on price snapshotted' ((Get-Db "SELECT price_charged FROM booking_addons WHERE booking_id = $bid") -eq ('{0:F2}' -f $snork))
    Check 'bookings/create: audit INSERT row for user 1' ((Get-Db "SELECT COUNT(*) FROM audit_log WHERE table_name = 'bookings' AND record_id = '$bid' AND action = 'INSERT' AND app_user_id = 1") -eq '1')

    Expect 'bookings/create past date (trigger 1644)' 422 (Invoke-Api POST 'bookings/create.php' @{ tour_id = 'hundred-islands'; date = $past; time = '8:00 AM'; adults = 1; name = 'Demo User'; email = 'demo@panel.test' }) | Out-Null
    Expect 'bookings/create unknown time slot' 422 (Invoke-Api POST 'bookings/create.php' @{ tour_id = 'hundred-islands'; date = $future; time = '9:00 AM'; adults = 1; name = 'Demo User'; email = 'demo@panel.test' }) | Out-Null
    Expect 'bookings/create unknown add-on' 422 (Invoke-Api POST 'bookings/create.php' @{ tour_id = 'hundred-islands'; date = $future; time = '8:00 AM'; adults = 1; addon_ids = @('jetpack'); name = 'Demo User'; email = 'demo@panel.test' }) | Out-Null
    Expect 'bookings/create expired promo' 422 (Invoke-Api POST 'bookings/create.php' @{ tour_id = 'hundred-islands'; date = $future; time = '8:00 AM'; adults = 1; promo_code = 'SUMMER2026'; name = 'Demo User'; email = 'demo@panel.test' }) | Out-Null
    Expect 'bookings/create unknown tour' 404 (Invoke-Api POST 'bookings/create.php' @{ tour_id = 'no-such-tour'; date = $future; time = '8:00 AM'; adults = 1; name = 'Demo User'; email = 'demo@panel.test' }) | Out-Null

    # Capacity: fill the 1:00 PM slot on $future2 exactly, then one more guest
    $cap = [int](Get-Db "SELECT max_guests_per_slot FROM tours WHERE slug = 'tondol-beach'")
    $left = $cap
    while ($left -gt 0) {
        $n = [math]::Min(20, $left)
        Invoke-Api POST 'bookings/create.php' @{ tour_id = 'tondol-beach'; date = $future2; time = '1:00 PM'; adults = $n; name = 'Group Lead'; email = 'group@example.com' } | Out-Null
        $left -= $n
    }
    Check "capacity: slot filled to $cap guests" ((Get-Db "SELECT SUM(adults + children) FROM bookings b JOIN tours t USING (tour_id) WHERE t.slug = 'tondol-beach' AND tour_date = '$future2' AND slot_id = 3") -eq "$cap")
    Expect 'bookings/create over capacity' 409 (Invoke-Api POST 'bookings/create.php' @{ tour_id = 'tondol-beach'; date = $future2; time = '1:00 PM'; adults = 1; name = 'Late Comer'; email = 'late@example.com' }) | Out-Null

    # A festival tour visits no spot: its booking links to the town, not a spot
    $fest = Invoke-Api POST 'bookings/create.php' @{ tour_id = 'bangus-festival'; date = $future; time = '8:00 AM'; adults = 1; name = 'Demo User'; email = 'demo@panel.test' }
    $festTown = Get-Db "SELECT m.slug FROM tours t JOIN municipalities m USING (municipality_id) WHERE t.slug = 'bangus-festival'"

    $r = Expect 'bookings/list' 200 (Invoke-Api GET 'bookings/list.php')
    $mine = $r.Body.data.bookings | Where-Object { $_.ref -eq $ref }
    $festRow = $r.Body.data.bookings | Where-Object { $_.ref -eq $fest.Body.data.ref }
    Check 'bookings/list: new booking with v1 keys, spot/town links' ($null -ne $mine -and $mine.tour_id -eq 'hundred-islands' -and
        $mine.tour_time -eq '8:00 AM' -and $mine.addons[0].addon_id -eq 'snorkel' -and $mine.tour_location -eq 'Alaminos City' -and
        $mine.spot_slug -eq 'hundred-islands' -and $null -ne $festRow -and $null -eq $festRow.spot_slug -and $festRow.town_slug -eq $festTown)
    Check 'bookings/list: only own bookings' (@($r.Body.data.bookings).Count -eq [int](Get-Db 'SELECT COUNT(*) FROM bookings WHERE user_id = 1'))

    $sub1  = ($price + $snork) * 1
    $want1 = $sub1 - [math]::Round($sub1 * 10 / 100)
    $r = Expect 'bookings/update guests 3 -> 1' 200 (Invoke-Api POST 'bookings/update.php' @{ booking_id = $bid; adults = 1; children = 0; infants = 0; contact_name = 'Demo User'; contact_phone = '0917 111 2222'; requests = '' })
    Check 'bookings/update: total recomputed from snapshots' ((Get-Db "SELECT total FROM bookings WHERE booking_id = $bid") -eq ('{0:F2}' -f $want1))
    Expect 'bookings/update reschedule into the past (trigger)' 422 (Invoke-Api POST 'bookings/update.php' @{ booking_id = $bid; adults = 1; contact_name = 'Demo User'; date = $past }) | Out-Null
    $other = Get-Db "SELECT booking_id FROM bookings WHERE user_id = 7 AND status = 'upcoming' LIMIT 1"
    Expect "bookings/update someone else's booking" 404 (Invoke-Api POST 'bookings/update.php' @{ booking_id = [int]$other; adults = 1; contact_name = 'Demo User' }) | Out-Null

    # Bad numbers are rejected, never clamped (booking 1 belongs to user 1)
    Expect 'bookings/cancel booking_id 0' 422 (Invoke-Api POST 'bookings/cancel.php' @{ booking_id = 0 }) | Out-Null
    Expect 'bookings/delete booking_id "abc"' 422 (Invoke-Api POST 'bookings/delete.php' @{ booking_id = 'abc' }) | Out-Null
    Check 'bad booking ids: booking 1 untouched' ((Get-Db 'SELECT status FROM bookings WHERE booking_id = 1') -eq 'completed')
    Expect 'bookings/update adults 50' 422 (Invoke-Api POST 'bookings/update.php' @{ booking_id = $bid; adults = 50; contact_name = 'Demo User' }) | Out-Null

    Expect 'bookings/delete while upcoming' 409 (Invoke-Api POST 'bookings/delete.php' @{ booking_id = $bid }) | Out-Null
    Expect 'bookings/cancel (sp_cancel_booking)' 200 (Invoke-Api POST 'bookings/cancel.php' @{ booking_id = $bid }) | Out-Null
    Check 'bookings/cancel: status + cancelled_at set' ((Get-Db "SELECT CONCAT(status, '/', cancelled_at IS NOT NULL) FROM bookings WHERE booking_id = $bid") -eq 'cancelled/1')
    Expect 'bookings/cancel again (SIGNAL 50409)' 409 (Invoke-Api POST 'bookings/cancel.php' @{ booking_id = $bid }) | Out-Null
    Expect "bookings/cancel someone else's booking (SIGNAL 50404)" 404 (Invoke-Api POST 'bookings/cancel.php' @{ booking_id = [int]$other }) | Out-Null
    Check "bookings/cancel: other user's booking untouched" ((Get-Db "SELECT status FROM bookings WHERE booking_id = $other") -eq 'upcoming')
    Expect 'bookings/delete cancelled booking' 200 (Invoke-Api POST 'bookings/delete.php' @{ booking_id = $bid }) | Out-Null
    Check 'bookings/delete: row and add-ons gone (CASCADE), audit kept' (
        (Get-Db "SELECT COUNT(*) FROM bookings WHERE booking_id = $bid") -eq '0' -and
        (Get-Db "SELECT COUNT(*) FROM booking_addons WHERE booking_id = $bid") -eq '0' -and
        (Get-Db "SELECT COUNT(*) FROM audit_log WHERE table_name = 'bookings' AND record_id = '$bid' AND action = 'DELETE'") -eq '1')

    # Reviews: create (with photo) → duplicate → update → delete
    $photo = Get-Item (Join-Path $repo 'assets\images\beaches\tambobong-beach.jpg')
    $r = Expect 'reviews/create with photo' 200 (Invoke-Api POST 'reviews/create.php' $null @{ spot_id = 'bolinao-falls'; rating = '5'; body = 'Lovely falls, cold clear water. (test-api)'; photo = $photo })
    $rid = [int]$r.Body.data.review_id
    $photoUrl = Get-Db "SELECT photo_url FROM reviews WHERE review_id = $rid"
    Check 'reviews/create: new rating read back from the view' (
        $r.Body.data.reviews_count -eq [int](Get-Db 'SELECT COUNT(*) FROM reviews WHERE spot_id = 2') -and
        [double]$r.Body.data.new_rating -eq [double](Get-Db 'SELECT ROUND(AVG(rating), 2) FROM reviews WHERE spot_id = 2'))
    Check 'reviews/create: photo stored' ($photoUrl -like 'assets/images/reviews/rev_*' -and (Test-Path (Join-Path $repo $photoUrl)))
    Expect 'reviews/create duplicate' 409 (Invoke-Api POST 'reviews/create.php' $null @{ spot_id = 'bolinao-falls'; rating = '4'; body = 'Second review attempt here.' }) | Out-Null
    Expect 'reviews/create too short' 400 (Invoke-Api POST 'reviews/create.php' $null @{ spot_id = 'sky-plaza'; rating = '4'; body = 'Short' }) | Out-Null
    Expect 'reviews/create text file as photo' 400 (Invoke-Api POST 'reviews/create.php' $null @{ spot_id = 'sky-plaza'; rating = '4'; body = 'This upload is not an image.'; photo = (Get-Item (Join-Path $repo 'README.md')) }) | Out-Null
    Check 'reviews/create rejected: no row left' ((Get-Db "SELECT COUNT(*) FROM reviews r JOIN tourist_spots s USING (spot_id) WHERE r.user_id = 1 AND s.slug = 'sky-plaza'") -eq '0')

    Expect 'reviews/update + remove photo' 200 (Invoke-Api POST 'reviews/update.php' $null @{ review_id = "$rid"; rating = '3'; body = 'Updated: crowded on weekends. (test-api)'; remove_photo = '1' }) | Out-Null
    Check 'reviews/update: rating 3, updated_at set, photo file deleted' (
        (Get-Db "SELECT CONCAT(rating, '/', updated_at IS NOT NULL, '/', photo_url IS NULL) FROM reviews WHERE review_id = $rid") -eq '3/1/1' -and
        -not (Test-Path (Join-Path $repo $photoUrl)))
    Expect "reviews/update someone else's review" 404 (Invoke-Api POST 'reviews/update.php' $null @{ review_id = '2'; rating = '1'; body = 'Trying to edit another review.' }) | Out-Null
    Expect "reviews/delete someone else's review" 404 (Invoke-Api POST 'reviews/delete.php' @{ review_id = 2 }) | Out-Null
    # Regression: review_id 0 used to be clamped to 1 and deleted user 1's first review
    Expect 'reviews/delete review_id 0' 422 (Invoke-Api POST 'reviews/delete.php' @{ review_id = 0 }) | Out-Null
    Check 'reviews/delete review_id 0: review 1 untouched' ((Get-Db 'SELECT COUNT(*) FROM reviews WHERE review_id = 1 AND user_id = 1') -eq '1')
    Expect 'reviews/update rating 9' 422 (Invoke-Api POST 'reviews/update.php' $null @{ review_id = "$rid"; rating = '9'; body = 'Rating out of range attempt.' }) | Out-Null
    $r = Expect 'reviews/delete own review' 200 (Invoke-Api POST 'reviews/delete.php' @{ review_id = $rid })
    Check 'reviews/delete: row gone, count back' ((Get-Db "SELECT COUNT(*) FROM reviews WHERE review_id = $rid") -eq '0' -and
        $r.Body.data.reviews_count -eq [int](Get-Db 'SELECT COUNT(*) FROM reviews WHERE spot_id = 2'))

    Expect 'contact/submit (logged in)' 200 (Invoke-Api POST 'contact/submit.php' @{ fname = 'Demo'; lname = 'User'; email = 'demo@panel.test'; subject = 'tour'; message = 'Logged-in message from test-api.ps1' }) | Out-Null
    Check 'contact/submit: linked to user 1' ((Get-Db "SELECT user_id FROM contact_messages WHERE message LIKE 'Logged-in message%'") -eq '1')

    Expect 'auth/logout' 200 (Invoke-Api POST 'auth/logout.php' @{}) | Out-Null
    $r = Invoke-Api GET 'auth/session.php'
    Check 'auth/logout: session ended' ($r.Body.data.logged_in -eq $false)

    # ═══ Registration and login throttling ═══════════════════════════════
    Expect 'auth/register 7-character password' 422 (Invoke-Api POST 'auth/register.php' @{ name = 'Api Tester'; email = 'api.short@example.com'; password = 'short77' }) | Out-Null
    Check 'auth/register short password: no user created' ((Get-Db "SELECT COUNT(*) FROM users WHERE email = 'api.short@example.com'") -eq '0')
    $r = Expect 'auth/register' 200 (Invoke-Api POST 'auth/register.php' @{ name = 'Api Tester'; email = 'api.tester@example.com'; password = 'testpass123' })
    $newId = [int]$r.Body.data.user.id
    Check 'auth/register: hashed password, logged in' (
        (Get-Db "SELECT password_hash LIKE '\$2y\$%' FROM users WHERE user_id = $newId") -eq '1' -and
        (Invoke-Api GET 'auth/session.php').Body.data.user.id -eq $newId)
    Invoke-Api POST 'auth/logout.php' @{} | Out-Null
    Expect 'auth/register duplicate e-mail' 409 (Invoke-Api POST 'auth/register.php' @{ name = 'Api Tester'; email = 'api.tester@example.com'; password = 'testpass123' }) | Out-Null
    1..5 | ForEach-Object { Invoke-Api POST 'auth/login.php' @{ email = 'api.tester@example.com'; password = "wrong$_" } | Out-Null }
    Expect 'auth/login after 5 failures (throttled)' 429 (Invoke-Api POST 'auth/login.php' @{ email = 'api.tester@example.com'; password = 'testpass123' }) | Out-Null
}
finally {
    Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
    Write-Host 'Restoring the seeded database ...'
    Reset-Database
}

$pass = @($results | Where-Object { $_ -match "`tPASS$" }).Count
$fail = @($results | Where-Object { $_ -match "`tFAIL$" }).Count
Write-Host ("`n{0} checks: {1} PASS, {2} FAIL" -f ($pass + $fail), $pass, $fail)
if ($fail -gt 0 -or $pass -eq 0) { exit 1 }
