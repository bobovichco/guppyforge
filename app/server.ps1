# GuppyForge: a look editor for GuppyScreen. Reachable only from this computer.
param([int]$Port = 8317, [switch]$NoBrowser)
$ErrorActionPreference = 'Stop'
$App = Split-Path -Parent $MyInvocation.MyCommand.Path
$Root = Split-Path -Parent $App
$Printer = Join-Path $Root 'printer'
$Themes = Join-Path $Printer 'themes'
$Settings = Join-Path $App 'settings.json'
$Url = "http://localhost:$Port/"
$KeyFile = $env:GF_KEY; if (-not $KeyFile) { $KeyFile = Join-Path $env:USERPROFILE '.ssh\guppyforge_ecdsa' }
$Utf8 = New-Object System.Text.UTF8Encoding($false)
try { [Console]::OutputEncoding = $Utf8 } catch {}

function Read-Text($p) { [IO.File]::ReadAllText($p, $Utf8) }
# Write next to the file first and replace it after, so that a failure never leaves half a file
function Write-Text($p, $t) {
  $tmp = "$p.tmp"
  [IO.File]::WriteAllText($tmp, $t, $Utf8)
  Move-Item -LiteralPath $tmp -Destination $p -Force
}
function Test-Address($a) { $a -is [string] -and $a -match '\A[A-Za-z0-9][A-Za-z0-9.-]{0,62}\z' }
function Test-Theme($n) { $n -is [string] -and $n -match '\A[A-Za-z0-9_-]{1,24}\z' }
function Read-Settings {
  if (Test-Path -LiteralPath $Settings) { try { return (ConvertFrom-Json (Read-Text $Settings)) } catch {} }
}
function Get-Address { $a = (Read-Settings).address; if (Test-Address $a) { return $a }; '' }
function Get-Lang {
  $l = (Read-Settings).lang
  if ($l -ceq 'uk' -or $l -ceq 'en') { return $l }
  'en'
}
function Save-Settings { Write-Text $Settings (ConvertTo-Json @{ address = $script:Addr; lang = $script:Lang }) }
$Addr = Get-Address
$Lang = Get-Lang
# The page translates errors by itself, so Fail always gets the Ukrainian text
function L($uk, $en) { if ($script:Lang -eq 'uk') { $uk } else { $en } }
function Fail($m) { throw (New-Object System.InvalidOperationException($m)) }

$Listener = New-Object System.Net.HttpListener
$Listener.Prefixes.Add($Url)
try { $Listener.Start() } catch {
  $mine = $false
  try { $mine = (Invoke-WebRequest -UseBasicParsing -TimeoutSec 3 -Uri ($Url + 'ping')).Content -eq 'guppy' } catch {}
  if ($mine) { Write-Host (L 'GuppyForge уже запущено, відкриваю.' 'GuppyForge is already running, opening it.'); if (-not $NoBrowser) { Start-Process $Url }; exit 0 }
  Write-Host ((L "Не вдалося запустити на порту ${Port}: " "Could not start on port ${Port}: ") + $_.Exception.Message); Read-Host (L 'Enter, щоб закрити' 'Enter to close'); exit 1
}

# Without this key other sites in the browser cannot save or install anything
$bytes = New-Object byte[] 24
$rng = [Security.Cryptography.RandomNumberGenerator]::Create(); $rng.GetBytes($bytes)
$Token = -join ($bytes | ForEach-Object { $_.ToString('x2') })
$Job = $null; $JobKind = ''

function Save-Files($d) {
  if (-not (Test-Theme $d.name)) { Fail 'Неправильна назва теми.' }
  try { $c = ConvertFrom-Json $d.config; $t = ConvertFrom-Json $d.theme } catch { Fail 'Дані не читаються як JSON.' }
  if (-not $c.printers -or -not $c.default_printer) { Fail 'Немає розділу з принтером. Спершу відкрийте guppyconfig.json.' }
  if (-not $t.primary_color) { Fail 'У темі немає кольорів.' }
  [void][IO.Directory]::CreateDirectory($Themes)
  $cfg = Join-Path $Printer 'guppyconfig.json'
  if (Test-Path -LiteralPath $cfg) { Copy-Item -LiteralPath $cfg -Destination (Join-Path $App 'guppyconfig.previous.json') -Force }
  Write-Text (Join-Path $Themes "$($d.name).json") $d.theme
  Write-Text $cfg $d.config
}

# Boot logo: the printer script together with the picture; ssh sends it as one file
function Save-Logo($d) {
  if ('install', 'restore', 'status' -cnotcontains $d.action) { Fail 'Неправильна дія.' }
  $jpg = ''; $sum = ''
  if ($d.action -eq 'install') {
    if ($d.jpg -isnot [string] -or $d.jpg.Length -gt 14600 -or $d.jpg -notmatch '\A[A-Za-z0-9+/]{100,}={0,2}\z') { Fail 'Картинка має непідхожий формат.' }
    $jpg = $d.jpg
    $sum = -join ([Security.Cryptography.MD5]::Create().ComputeHash([Convert]::FromBase64String($jpg)) | ForEach-Object { $_.ToString('x2') })
  }
  $re = 'False'; if ($d.reboot -eq $true) { $re = 'True' }
  $py = (Read-Text (Join-Path $App 'bootlogo.py')).Replace("`r`n", "`n")
  Write-Text (Join-Path $App 'bootlogo.tmp') ($py + "`nmain('$($d.action)', '$Lang', $re, '$jpg', '$sum')`n")
}

# Boot animation: frames arrive as raw bytes, because ConvertFrom-Json in Windows PowerShell stops at 2 MB
function Get-Sum($b) { -join ([Security.Cryptography.MD5]::Create().ComputeHash([byte[]]$b) | ForEach-Object { $_.ToString('x2') }) }
function Read-Body($q) { $ms = New-Object IO.MemoryStream; $q.InputStream.CopyTo($ms); if ($ms.Length -ne $q.ContentLength64) { Fail 'Завеликий запит.' }; , $ms.ToArray() }
# action=both: the logo bytes first (logo = how many), then the frames
function Save-Anim($q) {
  $s = $q.QueryString; $act = $s['action']
  if ('install', 'remove', 'both' -cnotcontains $act) { Fail 'Неправильна дія.' }
  $n = 0, 0, 0; $data = ''; $sum = ''
  if ($act -ne 'remove') {
    $i = 0
    foreach ($k in 'n0', 'n1', 'fps') { if ($s[$k] -notmatch '\A[0-9]{1,3}\z') { Fail 'Кадри мають непідхожий формат.' }; $n[$i++] = [int]$s[$k] }
    $b = Read-Body $q; $at = 0
    if ($act -eq 'both') {
      if ($s['logo'] -notmatch '\A[0-9]{3,5}\z' -or [int]$s['logo'] -gt 10899 -or [int]$s['logo'] -ge $b.Length) { Fail 'Картинка має непідхожий формат.' }
      $at = [int]$s['logo']; $lg = New-Object byte[] $at; [Array]::Copy($b, $lg, $at)
    }
    if ($b.Length - $at -lt 1000) { Fail 'Кадри мають непідхожий формат.' }
    $fr = New-Object byte[] ($b.Length - $at); [Array]::Copy($b, $at, $fr, 0, $fr.Length)
    $data = [Convert]::ToBase64String($fr); $sum = Get-Sum $fr
  }
  $re = 'False'; if ($s['reboot'] -eq '1') { $re = 'True' }
  $py = ((Read-Text (Join-Path $App 'bootlogo.py')) + "`n" + (Read-Text (Join-Path $App 'bootanim.py'))).Replace("`r`n", "`n")
  if ($act -eq 'both') {
    Write-Text (Join-Path $App 'bootlogo.tmp') ($py + "`nbmain('$Lang', $re, '$([Convert]::ToBase64String($lg))', '$(Get-Sum $lg)', $($n[0]), $($n[1]), $($n[2]), '$data', '$sum')`n"); return
  }
  Write-Text (Join-Path $App 'bootlogo.tmp') ($py + "`namain('$act', '$Lang', $re, $($n[0]), $($n[1]), $($n[2]), '$data', '$sum')`n")
}

# Backups: a script for the printer; the archive comes back through ssh into the backup folder
$BackupDir = Join-Path $Root 'backup'; $PackDir = Join-Path $Root 'packs'
function Test-Backup($n) { $n -is [string] -and $n -match '\A[A-Za-z0-9_-]{1,60}\.tgz\z' }
function Get-Script($files) { ((($files | ForEach-Object { Read-Text (Join-Path $App $_) }) -join "`n") + "`n").Replace("`r`n", "`n") }
function Get-Backups {
  $l = @()
  if (Test-Path -LiteralPath $BackupDir) {
    foreach ($f in Get-ChildItem -LiteralPath $BackupDir -Filter '*.tgz' | Sort-Object LastWriteTime -Descending) {
      if (Test-Backup $f.Name) { $l += @{ name = $f.Name; size = $f.Length; time = $f.LastWriteTime.ToString('yyyy-MM-dd HH:mm') } }
    }
  }
  @{ list = $l }
}
function Start-Backup($addr) {
  Test-Free
  [void][IO.Directory]::CreateDirectory($BackupDir)
  $name = "guppyforge-$(Get-Date -Format 'yyyyMMdd-HHmmss').tgz"
  Write-Text (Join-Path $App 'bootlogo.tmp') ((Get-Script 'bootlogo.py', 'bootanim.py', 'backup.py') + "backup_main('$Lang')`n")
  $env:GF_FILE = Join-Path $BackupDir $name
  Start-Job2 'backup' $addr
  @{ ok = $true; name = $name }
}
function Start-Restore($d) {
  Test-Free
  if (-not (Test-Backup $d.name)) { Fail 'Неправильна назва файлу.' }
  $f = Join-Path $BackupDir $d.name
  if (-not (Test-Path -LiteralPath $f)) { Fail 'Цієї копії вже немає в папці backup.' }
  $p = @($d.parts | Where-Object { 'klipper', 'look', 'boot' -ccontains $_ } | Select-Object -Unique)
  if (-not $p.Count) { Fail 'Виберіть, що відновити.' }
  $s = $Utf8.GetBytes((Get-Script 'bootlogo.py', 'bootanim.py', 'backup.py') + "restore_main('$Lang', ['$($p -join "', '")'])`n")
  # one stream: the length of the script, the script, the archive
  $o = [IO.File]::Create((Join-Path $App 'restore.tmp'))
  try {
    $n = $Utf8.GetBytes("$($s.Length)`n"); $o.Write($n, 0, $n.Length); $o.Write($s, 0, $s.Length)
    $i = [IO.File]::OpenRead($f); try { $i.CopyTo($o) } finally { $i.Dispose() }
  } finally { $o.Dispose() }
  Start-Job2 'restore' $d.address
}
function Test-Free { if ($script:Job -and -not $script:Job.HasExited) { Fail 'Вікно встановлення вже відкрите. Завершіть його.' } }

# The end of klippy.log, without ssh
function Get-Log($addr) {
  if (-not (Test-Address $addr)) { Fail 'Неправильна адреса принтера.' }
  try {
    $w = [Net.HttpWebRequest]::Create("http://${addr}:7125/server/files/logs/klippy.log")
    $w.Timeout = 8000; $w.ReadWriteTimeout = 30000; $w.AddRange([long]-8000000)
    $r = $w.GetResponse(); try { $ms = New-Object IO.MemoryStream; $r.GetResponseStream().CopyTo($ms) } finally { $r.Close() }
    [Text.Encoding]::UTF8.GetString($ms.ToArray())
  } catch { Fail 'Не вдалося прочитати журнал. Перевірте, чи принтер увімкнено.' }
}

function Get-PrintState($addr) {
  try {
    $r = Invoke-WebRequest -UseBasicParsing -TimeoutSec 6 -Uri "http://${addr}:7125/printer/objects/query?print_stats"
    $body = $r.Content; if ($body -is [byte[]]) { $body = $Utf8.GetString($body) }
    (ConvertFrom-Json $body).result.status.print_stats.state
  } catch { '' }
}

# State of Klipper from Moonraker; with -Restart it also sends FIRMWARE_RESTART
function Get-Klipper($addr, [switch]$Restart) {
  if (-not (Test-Address $addr)) { Fail 'Неправильна адреса принтера.' }
  $u = "http://${addr}:7125/"
  try { $i = (Invoke-RestMethod -TimeoutSec 6 -Uri ($u + 'server/info')).result } catch { if ($Restart) { Fail 'Принтер не відповідає.' }; return @{ state = 'offline'; message = '' } }
  $s = "$($i.klippy_state)"; $msg = ''
  if ($Restart) {
    if ($s -eq 'ready' -and (Get-PrintState $addr) -in 'printing', 'paused') { Fail 'Зараз іде друк. Спробуйте після його завершення.' }
    # Moonraker answers only after Klipper is back, so a timeout here is normal
    try { $null = Invoke-RestMethod -Method Post -TimeoutSec 4 -Uri ($u + 'printer/firmware_restart') } catch {}
    return @{ state = 'restarting'; message = '' }
  }
  if ($s -ne 'ready') { try { $msg = "$((Invoke-RestMethod -TimeoutSec 6 -Uri ($u + 'printer/info')).result.state_message)" } catch {} }
  @{ state = $s; message = $msg }
}

function Start-Job2($kind, $addr) {
  if ($script:Job -and -not $script:Job.HasExited) { Fail 'Вікно встановлення вже відкрите. Завершіть його.' }
  if (-not (Test-Address $addr)) { Fail 'Неправильна адреса принтера.' }
  if ($kind -eq 'install') {
    foreach ($f in 'guppyscreen', 'install.sh', 'rollback.sh', 'merge.py', 'guppyconfig.json') {
      if (-not (Test-Path -LiteralPath (Join-Path $Printer $f))) { Fail "У папці printer немає файлу $f." }
    }
  }
  if ($kind -like 'svc-*' -and -not (Test-Path -LiteralPath (Join-Path $App 'service.sh'))) { Fail 'У папці app немає файлу service.sh.' }
  $script:Addr = $addr; Save-Settings
  if ($kind -notlike 'key-*' -and (Get-PrintState $addr) -in 'printing', 'paused') { Fail 'Зараз іде друк. Спробуйте після його завершення.' }
  $cmd = Join-Path $App 'remote.cmd'
  $script:Job = Start-Process -FilePath $cmd -ArgumentList $kind, $addr, $Lang -WorkingDirectory $Root -PassThru
  [void]$script:Job.Handle
  $script:JobKind = $kind
}

# Fans and pins of the printer from Moonraker, to show exact commands and suggest IDs
function Get-Pins($addr) {
  if (-not (Test-Address $addr)) { Fail 'Неправильна адреса принтера.' }
  $u = "http://${addr}:7125/printer/objects/"
  $r = @()
  foreach ($p in 'query?configfile', 'list') {
    try { $r += (Invoke-RestMethod -TimeoutSec 5 -Uri ($u + $p)).result } catch { Fail 'Принтер не відповідає.' }
  }
  $set = $r[0].status.configfile.settings
  $pins = @{}
  foreach ($n in $r[1].objects) {
    if ($n -notmatch '^(output_pin |fan$|fan_generic |led |extruder|heater_bed$|heater_generic |temperature_sensor |temperature_fan )') { continue }
    $x = $set.($n.ToLowerInvariant())
    $scale = 1; if ($x -and $x.scale) { $scale = [double]$x.scale }
    $pins[$n] = @{ max = $scale; on_off = [bool]($n -like 'output_pin *' -and $x -and $x.pwm -eq $false) }
  }
  @{ pins = $pins }
}

function Get-State {
  $cfg = ''
  foreach ($p in (Join-Path $Printer 'guppyconfig.json'), (Join-Path $Root 'guppyconfig.json')) {
    if (Test-Path -LiteralPath $p) { $cfg = Read-Text $p; break }
  }
  $th = @{}
  if (Test-Path -LiteralPath $Themes) {
    foreach ($f in Get-ChildItem -LiteralPath $Themes -Filter '*.json') { if (Test-Theme $f.BaseName) { $th[$f.BaseName] = Read-Text $f.FullName } }
  }
  @{ config = $cfg; themes = $th; address = $Addr; key = (Test-Path -LiteralPath $KeyFile) }
}

function Send($ctx, $code, $type, $text) {
  $b = $Utf8.GetBytes($text)
  $ctx.Response.StatusCode = $code
  $ctx.Response.ContentType = "$type; charset=utf-8"
  $ctx.Response.Headers['Cache-Control'] = 'no-store'
  $ctx.Response.Headers['X-Frame-Options'] = 'DENY'
  $ctx.Response.ContentLength64 = $b.Length
  $ctx.Response.OutputStream.Write($b, 0, $b.Length)
  $ctx.Response.Close()
}

function Show-Banner {
  Write-Host ''
  Write-Host (L '  GuppyForge працює.' '  GuppyForge is running.')
  Write-Host (L "  Якщо браузер не відкрився: $Url" "  If the browser did not open: $Url")
  Write-Host (L '  Не закривайте це вікно, поки користуєтесь GuppyForge.' '  Keep this window open while you use GuppyForge.')
  Write-Host ''
}
Show-Banner
if (-not $NoBrowser) { Start-Process $Url }

while ($Listener.IsListening) {
  $ctx = $Listener.GetContext()
  try {
    $q = $ctx.Request; $path = $q.Url.AbsolutePath; $m = $q.HttpMethod
    if ($q.UserHostName -ne "localhost:$Port") { Send $ctx 403 'text/plain' 'no'; continue }
    if ($m -eq 'GET' -and $path -eq '/') {
      Send $ctx 200 'text/html' (Read-Text (Join-Path $Root 'guppy-constructor.html')).Replace('@@TOKEN@@', $Token).Replace('@@LANG@@', $Lang); continue
    }
    if ($m -eq 'GET' -and $path -eq '/ping') { Send $ctx 200 'text/plain' 'guppy'; continue }
    if ($q.Headers['X-Guppy'] -ne $Token) { Send $ctx 403 'application/json' '{"error":"Оновіть сторінку (F5): програму перезапущено."}'; continue }
    $d = $null
    if ($path -eq '/boot') {   # the last installed logo and animation, the boot folder
      $dir = Join-Path $Root 'boot'; $f = $q.QueryString['name']
      if ('logo.json', 'logo.png', 'animation.json' -cnotcontains $f) { Fail 'Неправильна назва файлу.' }
      if ($m -eq 'GET') { $t = '{}'; if (Test-Path -LiteralPath (Join-Path $dir $f)) { $t = Read-Text (Join-Path $dir $f) }; Send $ctx 200 'application/json' $t; continue }
      if ($m -ne 'POST' -or $q.ContentLength64 -lt 2 -or $q.ContentLength64 -gt 40MB) { Fail 'Завеликий запит.' }
      $b = Read-Body $q; [void][IO.Directory]::CreateDirectory($dir); $f = Join-Path $dir $f
      [IO.File]::WriteAllBytes("$f.tmp", $b); Move-Item -LiteralPath "$f.tmp" -Destination $f -Force
      Send $ctx 200 'application/json' '{"ok":true}'; continue
    }
    if ($path -eq '/pack') {   # look, logo and animation in one file, the packs folder
      $f = $q.QueryString['name']; if (-not (Test-Theme $f)) { Fail 'У назві набору лише латиниця, цифри, _ і -.' }
      $f = Join-Path $PackDir "$f.guppyforge.json"
      if ($m -eq 'GET') { if (-not (Test-Path -LiteralPath $f)) { Fail 'Цього набору вже немає в папці packs.' }; Send $ctx 200 'application/json' (Read-Text $f); continue }
      if ($m -eq 'DELETE') { if (Test-Path -LiteralPath $f) { Remove-Item -LiteralPath $f }; Send $ctx 200 'application/json' '{"ok":true}'; continue }
      if ($m -ne 'POST' -or $q.ContentLength64 -lt 2 -or $q.ContentLength64 -gt 40MB) { Fail 'Завеликий запит.' }
      $b = Read-Body $q; [void][IO.Directory]::CreateDirectory($PackDir)
      [IO.File]::WriteAllBytes("$f.tmp", $b); Move-Item -LiteralPath "$f.tmp" -Destination $f -Force
      Send $ctx 200 'application/json' '{"ok":true}'; continue
    }
    if ($m -eq 'POST' -and $path -eq '/anim') {
      if ($q.ContentLength64 -lt 0 -or $q.ContentLength64 -gt 6MB) { Fail 'Завеликий запит.' }
      if ($Job -and -not $Job.HasExited) { Fail 'Вікно встановлення вже відкрите. Завершіть його.' }
      Save-Anim $q; Start-Job2 "anim-$($q.QueryString['action'])" $q.QueryString['address']
      Send $ctx 200 'application/json' '{"ok":true}'; continue
    }
    if ($m -eq 'POST') {
      if ($q.ContentLength64 -lt 0 -or $q.ContentLength64 -gt 2MB) { Fail 'Завеликий запит.' }
      $sr = New-Object IO.StreamReader($q.InputStream, $Utf8); $d = ConvertFrom-Json $sr.ReadToEnd()
    }
    $out = @{ ok = $true }
    switch ("$m $path") {
      'GET /state' { $out = Get-State }
      'GET /job' {
        $run = [bool]($Job -and -not $Job.HasExited)
        if (-not $run -and $JobKind -eq 'restore') { Remove-Item -LiteralPath (Join-Path $App 'restore.tmp') -ErrorAction SilentlyContinue }
        $out = @{ running = $run; kind = $JobKind; code = $(if ($Job -and -not $run) { $Job.ExitCode } else { $null }); key = (Test-Path -LiteralPath $KeyFile) }
      }
      'POST /save' { Save-Files $d; Write-Host "  $(Get-Date -Format HH:mm:ss) $(L 'збережено:' 'saved:') $($d.name).json, guppyconfig.json" }
      'GET /packs' { $out = @{ list = @(if (Test-Path -LiteralPath $PackDir) { Get-ChildItem -LiteralPath $PackDir -Filter '*.guppyforge.json' | ForEach-Object { $_.Name -replace '\.guppyforge\.json$' } | Where-Object { Test-Theme $_ } }) } }
      'GET /backups' { $out = Get-Backups }
      'POST /backup' { $out = Start-Backup $d.address }
      'POST /restore' { Start-Restore $d }
      'POST /log' { Send $ctx 200 'text/plain' (Get-Log $d.address); $out = $null }
      'POST /pins' { $out = Get-Pins $d.address }
      'POST /lang' { if ($d.lang -ceq 'uk' -or $d.lang -ceq 'en') { if ($Lang -cne $d.lang) { $Lang = $d.lang; Save-Settings; Show-Banner } } }
      'POST /theme' {
        if (-not (Test-Theme $d.name)) { Fail 'Неправильна назва теми.' }
        $f = Join-Path $Themes "$($d.name).json"
        if ($d.delete) { if (Test-Path -LiteralPath $f) { Remove-Item -LiteralPath $f } }
        else { [void](ConvertFrom-Json $d.theme); [void][IO.Directory]::CreateDirectory($Themes); Write-Text $f $d.theme }
      }
      'POST /install' { Save-Files $d; Start-Job2 'install' $d.address }
      'POST /logo' { if ($Job -and -not $Job.HasExited) { Fail 'Вікно встановлення вже відкрите. Завершіть його.' }; Save-Logo $d; Start-Job2 "logo-$($d.action)" $d.address }
      'POST /rollback' { Start-Job2 'rollback' $d.address }
      'POST /service' {
        if ('svc-camera', 'svc-screen', 'key-add', 'key-remove' -cnotcontains $d.action) { Fail 'Неправильна дія.' }
        Start-Job2 $d.action $d.address
      }
      'POST /klipper' { $out = Get-Klipper $d.address -Restart:($d.restart -eq $true) }
      default { Send $ctx 404 'application/json' '{"error":"404"}'; $out = $null }
    }
    if ($null -ne $out) { Send $ctx 200 'application/json' (ConvertTo-Json $out -Depth 5 -Compress) }
  } catch {
    $msg = $_.Exception.Message
    Write-Host (L "  Помилка: $msg" '  Error, see the message in the browser.')
    try { Send $ctx 400 'application/json' (ConvertTo-Json @{ error = $msg } -Compress) } catch {}
  }
}
