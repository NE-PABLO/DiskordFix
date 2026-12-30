# DiscordFix 11.1 - automatic preset selection (beta)
# Launches each preset, probes Discord/YouTube HTTPS endpoints, scores and picks the best.
# UDP voice is NOT tested here - verify voice chat in Discord manually with the winning preset.
# Requires admin rights and no installed "zapret" service (run presets standalone).

param([string[]]$Presets)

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

if (-not $Presets -or $Presets.Count -eq 0) {
    $Presets = @(
        'DiscordFix v11.1.bat',
        'DiscordFix v11.1 (ALT).bat',
        'DiscordFix v11.bat',
        'DiscordFix v11 (ALT).bat',
        'UltimateFix v11.1.bat',
        'UltimateFix v11.bat'
    )
}
$Presets = $Presets | Where-Object { Test-Path (Join-Path $preconfigs $_) }
if ($Presets.Count -eq 0) {
    Write-Host "[ERROR] No presets found in pre-configs." -ForegroundColor Red
    exit 1
}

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

Log "=== DiscordFix 11.1 auto-selection $(Get-Date -Format 'yyyy-MM-dd HH:mm') ==="
Log "Presets: $($Presets -join ', ')"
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
foreach ($preset in $Presets) {
    Log "--- Testing: $preset ---" 'Cyan'
    Stop-Zapret
    $bat = Join-Path $preconfigs $preset
    Start-Process -FilePath 'cmd.exe' -ArgumentList "/c `"`"$bat`"`"" -WindowStyle Minimized
    Start-Sleep -Seconds 5

    $running = (Get-Process -Name 'winws','winws2' -ErrorAction SilentlyContinue)
    if (-not $running) {
        Log "  [WARN] engine did not start, skipping" 'Yellow'
        $scores += [pscustomobject]@{ Preset = $preset; Score = -1; TotalMs = 999999; Details = 'not started' }
        continue
    }

    $res = Test-Round
    $ok = 0; $totalMs = 0; $details = @()
    foreach ($name in $res.Keys) {
        $r = $res[$name]
        $totalMs += $r.Ms
        if ($r.Ok) { $ok++ }
        $mark = if ($r.Ok) { 'OK  ' } else { 'FAIL' }
        Log ("  {0,-16} {1}  {2}  {3} ms" -f $name, $mark, $r.Info, $r.Ms)
        $details += "$name=$mark"
    }
    Log ("  Score: $ok / $($endpoints.Count)  (total $totalMs ms)" 'Green')
    Log ""
    $scores += [pscustomobject]@{ Preset = $preset; Score = $ok; TotalMs = $totalMs; Details = ($details -join ' ') }
}

Stop-Zapret

Log "=== Results ===" 'Yellow'
$ranked = $scores | Sort-Object -Property @{Expression='Score';Descending=$true}, @{Expression='TotalMs';Descending=$false}
foreach ($s in $ranked) {
    Log ("  {0,-32} {1}/{2}  {3} ms" -f $s.Preset, $s.Score, $endpoints.Count, $s.TotalMs)
}

$best = $ranked | Select-Object -First 1
Log ""
if ($best.Score -le 0) {
    Log "No preset passed any HTTPS test. Check network/ISP, try ALT presets or blockcheck." 'Red'
} else {
    Log "BEST PRESET: $($best.Preset)" 'Green'
    Log "NOTE: UDP voice is not tested - join a Discord voice channel to verify." 'Yellow'
    Set-Content -Path (Join-Path $utilsDir 'best_preset.txt') -Value $best.Preset -Encoding UTF8
}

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