# DiscordFix 11.2 - automatic preset selection (beta)
# Finds a preset that works on YOUR ISP for BOTH Discord and YouTube at the same time.
# Wave 1: current v11/v11.1 presets. If none passes both services, wave 2 runs the
# legacy UltimateFix/RussiaFix strategies (the ones howdyho's auto-search used).
# UDP voice is NOT tested here - verify voice chat in Discord manually with the winner.
# Requires admin rights and no installed "zapret" service (run presets standalone).

param([string[]]$Presets, [switch]$Extended)

$ErrorActionPreference = 'Continue'
$root = Split-Path $PSScriptRoot
$preconfigs = Join-Path $root 'pre-configs'
$utilsDir = Join-Path $root 'utils'

function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    (New-Object Security.Principal.WindowsPrincipal $id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

if (-not (Test-Admin)) {
    Write-Host "[ERROR] Run as administrator (use the wrapper bat)." -ForegroundColor Red
    exit 1
}

$svc = Get-Service -Name 'zapret' -ErrorAction SilentlyContinue
if ($svc -and $svc.Status -eq 'Running') {
    Write-Host "[ERROR] The 'zapret' service is running. Remove it first (service.bat -> Remove Services)," -ForegroundColor Red
    Write-Host "        then run auto-selection again." -ForegroundColor Red
    exit 1
}

$wave1 = @(
    'UltimateFix v11.1.bat',
    'UltimateFix v11.bat',
    'DiscordFix v11.1.bat',
    'DiscordFix v11.1 (ALT).bat',
    'DiscordFix v11.bat',
    'DiscordFix v11 (ALT).bat'
)
$wave2 = @(
    'UltimateFix v9.3.bat',
    'UltimateFix v9.2.bat',
    'UltimateFix v9.2 (voice fix).bat',
    'UltimateFix.bat',
    'UltimateFix_ALT.bat',
    'UltimateFix_ALT_v2.bat',
    'UltimateFix_ALT_v3.bat',
    'UltimateFix_ALT_v4.bat',
    'UltimateFix_ALT_v5.bat',
    'UltimateFix_ALT_EXTENDED.bat',
    'UltimateFix (для Билайн, Ростелеком, Инфолинк).bat',
    'UltimateFix (для МГТС).bat',
    'RussiaFix (ALT).bat'
)
if ($Presets -and $Presets.Count -gt 0) {
    $wave1 = $Presets
    $wave2 = @()
}
if ($Extended) { $wave1 = $wave1 + $wave2; $wave2 = @() }

# HTTPS endpoints: any HTTP response (even 4xx) means the TLS handshake got through the DPI.
$endpoints = [ordered]@{
    'Discord API'    = 'https://discord.com/api/v9/gateway'
    'Discord Gateway'= 'https://gateway.discord.gg/?v=9&encoding=json'
    'Discord CDN'    = 'https://cdn.discordapp.com/'
    'Discord Media'  = 'https://media.discordapp.net/'
    'Discord Main'   = 'https://discord.com/'
    'YouTube'        = 'https://www.youtube.com/'
    'GoogleVideo'    = 'https://redirector.googlevideo.com/'
}
$groups = [ordered]@{
    'Discord' = @('Discord API','Discord Gateway','Discord CDN','Discord Media','Discord Main')
    'YouTube' = @('YouTube','GoogleVideo')
}

[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
[Net.ServicePointManager]::ServerCertificateValidationCallback = { $true }

function Test-Endpoint {
    param([string]$Url)
    $sw = [Diagnostics.Stopwatch]::StartNew()
    try {
        $req = [Net.HttpWebRequest]::Create($Url)
        $req.Timeout = 8000
        $req.ReadWriteTimeout = 8000
        $req.UserAgent = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)'
        $req.AllowAutoRedirect = $false
        $resp = $req.GetResponse()
        $code = [int]$resp.StatusCode
        $resp.Close()
        $sw.Stop()
        return @{ Ok = $true; Ms = $sw.ElapsedMilliseconds; Info = "HTTP $code" }
    } catch [Net.WebException] {
        $sw.Stop()
        if ($_.Exception.Response) {
            $code = [int]$_.Exception.Response.StatusCode
            $_.Exception.Response.Close()
            return @{ Ok = $true; Ms = $sw.ElapsedMilliseconds; Info = "HTTP $code" }
        }
        return @{ Ok = $false; Ms = $sw.ElapsedMilliseconds; Info = $_.Exception.Status.ToString() }
    } catch {
        $sw.Stop()
        return @{ Ok = $false; Ms = $sw.ElapsedMilliseconds; Info = 'Error' }
    }
}

function Stop-Zapret {
    taskkill /IM winws.exe /F >$null 2>&1
    taskkill /IM winws2.exe /F >$null 2>&1
    Start-Sleep -Seconds 1
}

function Test-Round {
    $res = [ordered]@{}
    foreach ($name in $endpoints.Keys) {
        $res[$name] = Test-Endpoint -Url $endpoints[$name]
        Start-Sleep -Milliseconds 300
    }
    return $res
}

$report = New-Object System.Collections.Generic.List[string]
function Log {
    param([string]$msg, [string]$color = 'Gray')
    Write-Host $msg -ForegroundColor $color
    $report.Add($msg)
}

function Test-Preset {
    param([string]$Preset)
    Log "--- Testing: $Preset ---" 'Cyan'
    Stop-Zapret
    $bat = Join-Path $preconfigs $Preset
    Start-Process -FilePath 'cmd.exe' -ArgumentList "/c `"`"$bat`"`"" -WindowStyle Minimized
    Start-Sleep -Seconds 5

    $running = (Get-Process -Name 'winws','winws2' -ErrorAction SilentlyContinue)
    if (-not $running) {
        Log "  [WARN] engine did not start, skipping" 'Yellow'
        return [pscustomobject]@{ Preset = $Preset; Score = -1; GroupsFull = 0; GroupOk = @{}; TotalMs = 999999 }
    }

    $res = Test-Round
    $ok = 0; $totalMs = 0; $groupOk = @{}
    foreach ($name in $res.Keys) {
        $r = $res[$name]
        $totalMs += $r.Ms
        if ($r.Ok) { $ok++ }
        $mark = if ($r.Ok) { 'OK  ' } else { 'FAIL' }
        Log ("  {0,-16} {1}  {2}  {3} ms" -f $name, $mark, $r.Info, $r.Ms)
    }
    $groupsFull = 0
    foreach ($g in $groups.Keys) {
        $passed = @($groups[$g] | Where-Object { $res[$_].Ok }).Count
        $total = $groups[$g].Count
        $groupOk[$g] = "$passed/$total"
        if ($passed -eq $total) { $groupsFull++ }
        $color = if ($passed -eq $total) { 'Green' } elseif ($passed -gt 0) { 'Yellow' } else { 'Red' }
        Log ("  {0,-8} {1}/{2}" -f $g, $passed, $total) $color
    }
    Log ("  Score: $ok / $($endpoints.Count)  (total $totalMs ms)") 'Green'
    Log ""
    return [pscustomobject]@{ Preset = $Preset; Score = $ok; GroupsFull = $groupsFull; GroupOk = $groupOk; TotalMs = $totalMs }
}

function Rank-Scores {
    param($Scores)
    $Scores | Sort-Object -Property @{Expression='GroupsFull';Descending=$true}, @{Expression='Score';Descending=$true}, @{Expression='TotalMs';Descending=$false}
}

Log "=== DiscordFix auto-selection $(Get-Date -Format 'yyyy-MM-dd HH:mm') ==="
Log "Goal: a preset where BOTH Discord and YouTube work on your ISP."
Log ""

Stop-Zapret
Log "--- Baseline (no bypass) ---" 'Yellow'
$baseline = Test-Round
foreach ($name in $baseline.Keys) {
    $r = $baseline[$name]
    $mark = if ($r.Ok) { 'OK  ' } else { 'FAIL' }
    Log ("  {0,-16} {1}  {2}  {3} ms" -f $name, $mark, $r.Info, $r.Ms)
}
Log ""

$scores = @()
foreach ($p in ($wave1 | Where-Object { Test-Path (Join-Path $preconfigs $_) })) {
    $scores += Test-Preset -Preset $p
}

$best = Rank-Scores $scores | Select-Object -First 1
if ($best.GroupsFull -lt 2 -and $wave2.Count -gt 0) {
    Log "=== No preset passed BOTH services. Wave 2: legacy strategies ===" 'Yellow'
    Log ""
    foreach ($p in ($wave2 | Where-Object { Test-Path (Join-Path $preconfigs $_) })) {
        $scores += Test-Preset -Preset $p
    }
}

Stop-Zapret

Log "=== Results (ranked: both services first, then score, then speed) ===" 'Yellow'
$ranked = Rank-Scores $scores
foreach ($s in $ranked) {
    $g = ($s.GroupOk.GetEnumerator() | ForEach-Object { "$($_.Key) $($_.Value)" }) -join '  '
    Log ("  {0,-52} {1}/{2}  {3}  {4} ms" -f $s.Preset, $s.Score, $endpoints.Count, $g, $s.TotalMs)
}

$best = $ranked | Select-Object -First 1
Log ""
if ($best.Score -le 0) {
    Log "No preset passed any HTTPS test. Check network/ISP, DNS (1.1.1.1), disable VPN/WARP," 'Red'
    Log "or run blockcheck.cmd for a deep probe." 'Red'
} elseif ($best.GroupsFull -eq 2) {
    Log "BEST PRESET (Discord + YouTube both OK): $($best.Preset)" 'Green'
    Set-Content -Path (Join-Path $utilsDir 'best_preset.txt') -Value $best.Preset -Encoding UTF8
} else {
    Log "BEST PARTIAL PRESET: $($best.Preset) - not all services passed." 'Yellow'
    Log "Try it live; if voice/video still fails, run blockcheck.cmd or report your ISP." 'Yellow'
    Set-Content -Path (Join-Path $utilsDir 'best_preset.txt') -Value $best.Preset -Encoding UTF8
}
Log "NOTE: UDP voice is not tested - join a Discord voice channel to verify." 'Yellow'

$reportPath = Join-Path $utilsDir 'autoselect_report.txt'
$report | Set-Content -Path $reportPath -Encoding UTF8
Write-Host ""
Write-Host "Report saved: $reportPath"

if ($best.Score -gt 0) {
    $answer = Read-Host "Launch the best preset now? (Y/N)"
    if ($answer -match '^[Yy]') {
        $bat = Join-Path $preconfigs $best.Preset
        Start-Process -FilePath 'cmd.exe' -ArgumentList "/c `"`"$bat`"`"" -WindowStyle Minimized
        Write-Host "Started. To install it as a service (autostart): service.bat -> Install as Service." -ForegroundColor Green
    }
}