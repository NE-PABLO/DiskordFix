# DiscordFix 11.5 - БЫСТРАЯ НАСТРОЙКА
# Быстрый прогон пресетов и три рекомендации:
#   1) лучший ТОЛЬКО для YouTube
#   2) лучший для Discord С ВОЙСОМ (учитываются только пресеты с войс-портами UDP 19294-19344)
#   3) лучший для Discord + войс + YouTube ОДНОВРЕМЕННО (среди полностью прошедших приоритет у пресетов с войс-портами)
# Ускорение против АВТОПОДБОР: все 7 HTTPS-проверок идут ПАРАЛЛЕЛЬНО (runspace pool),
# таймаут 4.5 с вместо 8, старт движка ожидается опросом вместо фиксированных 5 с,
# UDP/STUN-проба выполняется одновременно с HTTPS-проверками.
# Волна 2 (старые стратегии) запускается только если хотя бы одна категория без полного победителя.
# Каждый победитель можно просто запустить или запустить + добавить в автозапуск (служба).
# Требования: админ. Если служба "zapret" запущена - скрипт предложит остановить и удалить её.

param([string[]]$Presets, [switch]$NoLegacy)

$ErrorActionPreference = 'Continue'
$root = Split-Path $PSScriptRoot
$preconfigs = Join-Path $root 'pre-configs'
$utilsDir = Join-Path $root 'utils'

function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    (New-Object Security.Principal.WindowsPrincipal $id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

if (-not (Test-Admin)) {
    Write-Host '[ОШИБКА] Запусти от имени администратора (используй БЫСТРАЯ НАСТРОЙКА.bat).' -ForegroundColor Red
    exit 1
}


$wave1 = @(
    'UltimateFix v11.1.bat',
    'UltimateFix v11.bat',
    'UltimateFix v9.2 (voice fix).bat',
    'DiscordFix v11.1.bat',
    'DiscordFix v11.1 (ALT).bat',
    'DiscordFix v11.bat',
    'DiscordFix v11 (ALT).bat',
    'YoutubeFix v11.1.bat',
    'YoutubeFix v11.bat'
)
$wave2 = @(
    'UltimateFix v9.3.bat',
    'UltimateFix v9.2.bat',
    'UltimateFix.bat',
    'UltimateFix_ALT.bat',
    'UltimateFix_ALT_v2.bat',
    'UltimateFix_ALT_v3.bat',
    'UltimateFix_ALT_v4.bat',
    'UltimateFix_ALT_v5.bat',
    'UltimateFix_ALT_EXTENDED.bat',
    'UltimateFix (для Билайн, Ростелеком, Инфолинк).bat',
    'UltimateFix (для МГТС).bat',
    'RussiaFix (ALT).bat',
    'DiscordFix v9.3.bat',
    'DiscordFix v9.2.bat',
    'discord-voice-only.bat'
)
if ($Presets -and $Presets.Count -gt 0) {
    $wave1 = $Presets
    $wave2 = @()
}
if ($NoLegacy) { $wave2 = @() }

# Любой HTTP-ответ (даже 4xx) = TLS-рукопожатие прошло через DPI.
$endpoints = [ordered]@{
    'Discord API'    = 'https://discord.com/api/v9/gateway'
    'Discord Gateway'= 'https://gateway.discord.gg/?v=9&encoding=json'
    'Discord CDN'    = 'https://cdn.discordapp.com/'
    'Discord Media'  = 'https://media.discordapp.net/'
    'Discord Main'   = 'https://discord.com/'
    'YouTube'        = 'https://www.youtube.com/'
    'GoogleVideo'    = 'https://redirector.googlevideo.com/'
}
$dcNames = @('Discord API','Discord Gateway','Discord CDN','Discord Media','Discord Main')
$ytNames = @('YouTube','GoogleVideo')

[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
[Net.ServicePointManager]::DefaultConnectionLimit = 16

$report = New-Object System.Collections.Generic.List[string]
function Log {
    param([string]$msg, [string]$color = 'Gray')
    Write-Host $msg -ForegroundColor $color
    $report.Add($msg)
}

# --- параллельные HTTPS-проверки ---
$epScript = {
    param($url)
    $sw = [Diagnostics.Stopwatch]::StartNew()
    try {
        $req = [Net.HttpWebRequest]::Create($url)
        $req.Timeout = 4500
        $req.ReadWriteTimeout = 4500
        $req.UserAgent = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)'
        $req.AllowAutoRedirect = $false
        $resp = $req.GetResponse()
        $code = [int]$resp.StatusCode
        $resp.Close()
        $sw.Stop()
        return @{ Ok = $true; Ms = [int]$sw.ElapsedMilliseconds; Info = "HTTP $code" }
    } catch [Net.WebException] {
        $sw.Stop()
        if ($_.Exception.Response) {
            $code = [int]$_.Exception.Response.StatusCode
            $_.Exception.Response.Close()
            return @{ Ok = $true; Ms = [int]$sw.ElapsedMilliseconds; Info = "HTTP $code" }
        }
        $st = $_.Exception.Status.ToString()
        # Сертификат получен, но не доверен = TLS-рукопожатие прошло через DPI
        if ($st -eq 'TrustFailure') {
            return @{ Ok = $true; Ms = [int]$sw.ElapsedMilliseconds; Info = 'TLS OK (cert)' }
        }
        return @{ Ok = $false; Ms = [int]$sw.ElapsedMilliseconds; Info = $st }
    } catch {
        $sw.Stop()
        return @{ Ok = $false; Ms = [int]$sw.ElapsedMilliseconds; Info = 'Error' }
    }
}

$pool = [runspacefactory]::CreateRunspacePool(1, 8)
$pool.Open()

# --- UDP/STUN-проба (проверка, что UDP-путь жив; не заменяет проверку войса в Discord) ---
$stunIp = $null
try {
    $addr = [Net.Dns]::GetHostAddresses('stun.l.google.com') | Where-Object { $_.AddressFamily -eq 'InterNetwork' } | Select-Object -First 1
    if ($addr) { $stunIp = $addr.IPAddressToString }
} catch { }

function Test-Stun {
    if (-not $script:stunIp) { return @{ Ok = $false; Ms = 0; Info = 'DNS' } }
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $udp = $null
    try {
        $udp = New-Object Net.Sockets.UdpClient
        $udp.Client.ReceiveTimeout = 2000
        $udp.Connect($script:stunIp, 19302)
        $req = New-Object byte[] 20
        $req[0] = 0x00; $req[1] = 0x01; $req[2] = 0x00; $req[3] = 0x00
        $req[4] = 0x21; $req[5] = 0x12; $req[6] = 0xA4; $req[7] = 0x42
        $rnd = New-Object Random
        for ($i = 8; $i -lt 20; $i++) { $req[$i] = [byte]$rnd.Next(0, 256) }
        [void]$udp.Send($req, 20)
        $remote = New-Object Net.IPEndPoint([Net.IPAddress]::Any, 0)
        $resp = $udp.Receive([ref]$remote)
        $udp.Close()
        $sw.Stop()
        if ($resp.Length -ge 20 -and $resp[0] -eq 0x01 -and $resp[1] -eq 0x01) {
            return @{ Ok = $true; Ms = [int]$sw.ElapsedMilliseconds; Info = 'STUN OK' }
        }
        return @{ Ok = $false; Ms = [int]$sw.ElapsedMilliseconds; Info = 'BAD REPLY' }
    } catch {
        if ($udp) { try { $udp.Close() } catch { } }
        $sw.Stop()
        return @{ Ok = $false; Ms = [int]$sw.ElapsedMilliseconds; Info = 'TIMEOUT' }
    }
}

function Test-RoundParallel {
    $jobs = @()
    foreach ($name in $script:endpoints.Keys) {
        $ps = [powershell]::Create()
        $ps.RunspacePool = $script:pool
        [void]$ps.AddScript($script:epScript).AddArgument($script:endpoints[$name])
        $jobs += [pscustomobject]@{ Name = $name; PS = $ps; Handle = $ps.BeginInvoke() }
    }
    # STUN-проба идёт параллельно с HTTPS-заданиями
    $stun = Test-Stun
    $res = [ordered]@{}
    foreach ($j in $jobs) {
        try {
            $out = $j.PS.EndInvoke($j.Handle)
            $res[$j.Name] = $out[0]
        } catch {
            $res[$j.Name] = @{ Ok = $false; Ms = 0; Info = 'JobError' }
        }
        $j.PS.Dispose()
    }
    return @{ Endpoints = $res; Stun = $stun }
}

function Stop-Zapret {
    taskkill /IM winws.exe /F >$null 2>&1
    taskkill /IM winws2.exe /F >$null 2>&1
    Start-Sleep -Milliseconds 400
}

function Remove-ZapretService {
    $svc = Get-Service -Name 'zapret' -ErrorAction SilentlyContinue
    if ($svc) {
        if ($svc.Status -eq 'Running') { Stop-Service -Name 'zapret' -Force -ErrorAction SilentlyContinue }
        & sc.exe delete zapret | Out-Null
        Start-Sleep -Milliseconds 500
    }
}

function Install-PresetService {
    param([string]$Preset)
    $bat = Join-Path $script:preconfigs $Preset
    $svcBat = Join-Path $script:root 'service.bat'
    $argLine = '/s /c ""{0}" install_preset "{1}""' -f $svcBat, $bat
    $proc = Start-Process -FilePath 'cmd.exe' -ArgumentList $argLine -Wait -NoNewWindow -PassThru
    return ($proc.ExitCode -eq 0)
}

function Wait-Engine {
    for ($i = 0; $i -lt 16; $i++) {
        if (Get-Process -Name 'winws','winws2' -ErrorAction SilentlyContinue) { return $true }
        Start-Sleep -Milliseconds 250
    }
    return $false
}

function Get-GroupStats {
    param($Res, [string[]]$Names)
    $ok = 0; $ms = 0
    foreach ($n in $Names) {
        if ($Res[$n].Ok) { $ok++; $ms += $Res[$n].Ms }
    }
    if ($ok -eq 0) { $ms = 99999 }
    return @{ Ok = $ok; Ms = $ms }
}

function Test-Preset {
    param([string]$Preset, [int]$Index, [int]$Total)
    $bat = Join-Path $script:preconfigs $Preset
    $voice = [bool]((Get-Content -LiteralPath $bat -Raw) -match '19294')
    Write-Host ("[{0}/{1}] {2} ..." -f $Index, $Total, $Preset) -ForegroundColor Cyan -NoNewline
    Stop-Zapret
    Start-Process -FilePath 'cmd.exe' -ArgumentList "/c `"`"$bat`"`"" -WindowStyle Minimized
    if (-not (Wait-Engine)) {
        Write-Host ' движок не стартовал, пропуск' -ForegroundColor Yellow
        $script:report.Add("[$Index/$Total] $Preset : ENGINE FAILED")
        return [pscustomobject]@{
            Preset = $Preset; Voice = $voice; Engine = $false
            DcOk = 0; YtOk = 0; TotalOk = 0; DcMs = 99999; YtMs = 99999; TotalMs = 999999
            Stun = $false; Full = 0; Res = $null
        }
    }
    Start-Sleep -Milliseconds 800
    $round = Test-RoundParallel
    $dc = Get-GroupStats -Res $round.Endpoints -Names $script:dcNames
    $yt = Get-GroupStats -Res $round.Endpoints -Names $script:ytNames
    $full = 0
    if ($dc.Ok -eq $script:dcNames.Count) { $full++ }
    if ($yt.Ok -eq $script:ytNames.Count) { $full++ }
    $stunMark = if ($round.Stun.Ok) { 'UDP OK' } else { 'UDP --' }
    $color = if ($full -eq 2) { 'Green' } elseif (($dc.Ok + $yt.Ok) -gt 0) { 'Yellow' } else { 'Red' }
    Write-Host ("  Discord {0}/5  YouTube {1}/2  {2}" -f $dc.Ok, $yt.Ok, $stunMark) -ForegroundColor $color
    $script:report.Add(("[$Index/$Total] $Preset : Discord $($dc.Ok)/5 ($($dc.Ms) ms), YouTube $($yt.Ok)/2 ($($yt.Ms) ms), voice-ports=$voice, $($round.Stun.Info)"))
    foreach ($n in $round.Endpoints.Keys) {
        $r = $round.Endpoints[$n]
        $mark = if ($r.Ok) { 'OK  ' } else { 'FAIL' }
        $script:report.Add(("    {0,-16} {1}  {2}  {3} ms" -f $n, $mark, $r.Info, $r.Ms))
    }
    return [pscustomobject]@{
        Preset = $Preset; Voice = $voice; Engine = $true
        DcOk = $dc.Ok; YtOk = $yt.Ok; TotalOk = ($dc.Ok + $yt.Ok)
        DcMs = $dc.Ms; YtMs = $yt.Ms; TotalMs = ($dc.Ms + $yt.Ms)
        Stun = [bool]$round.Stun.Ok; Full = $full; Res = $round.Endpoints
    }
}

function Get-BestYouTube {
    param($Scores)
    $Scores | Where-Object { $_.Engine } |
        Sort-Object -Property @{Expression='YtOk';Descending=$true}, @{Expression='YtMs';Descending=$false}, @{Expression='DcOk';Descending=$true} |
        Select-Object -First 1
}

function Get-BestDiscordVoice {
    param($Scores, [bool]$StunMeaningful)
    $eligible = @($Scores | Where-Object { $_.Engine -and $_.Voice })
    if ($eligible.Count -eq 0) { $eligible = @($Scores | Where-Object { $_.Engine }) }
    if ($StunMeaningful) {
        $eligible | Sort-Object -Property @{Expression='DcOk';Descending=$true}, @{Expression='Stun';Descending=$true}, @{Expression='DcMs';Descending=$false} | Select-Object -First 1
    } else {
        $eligible | Sort-Object -Property @{Expression='DcOk';Descending=$true}, @{Expression='DcMs';Descending=$false} | Select-Object -First 1
    }
}

function Get-BestBoth {
    param($Scores)
    $Scores | Where-Object { $_.Engine } |
        Sort-Object -Property @{Expression='Full';Descending=$true}, @{Expression='TotalOk';Descending=$true}, @{Expression='Voice';Descending=$true}, @{Expression='TotalMs';Descending=$false} |
        Select-Object -First 1
}

function Show-Table {
    param($Scores)
    Log ''
    Log '=== Полная таблица (Discord x/5, YouTube x/2, войс-порты, UDP) ===' 'Yellow'
    $ranked = $Scores | Sort-Object -Property @{Expression='Full';Descending=$true}, @{Expression='TotalOk';Descending=$true}, @{Expression='TotalMs';Descending=$false}
    foreach ($s in $ranked) {
        if (-not $s.Engine) {
            Log ("  {0,-52} ДВИЖОК НЕ СТАРТОВАЛ" -f $s.Preset) 'Red'
            continue
        }
        $v = if ($s.Voice) { 'войс:да ' } else { 'войс:нет' }
        $u = if ($s.Stun) { 'UDP:OK' } else { 'UDP:--' }
        Log ("  {0,-52} D {1}/5  Y {2}/2  {3}  {4}  {5} ms" -f $s.Preset, $s.DcOk, $s.YtOk, $v, $u, $s.TotalMs)
    }
}

$launched = $false
try {
    Log "=== DiscordFix БЫСТРАЯ НАСТРОЙКА $(Get-Date -Format 'yyyy-MM-dd HH:mm') ==="
    Log 'Цель: лучший конфиг для YouTube, для Discord с войсом и для обоих сразу.'
    Log 'Войс-категория: только пресеты с портами UDP 19294-19344 (старые v10 без войса не участвуют).'
    Log ''

    $svc = Get-Service -Name 'zapret' -ErrorAction SilentlyContinue
    if ($svc -and $svc.Status -eq 'Running') {
        Write-Host 'Служба "zapret" (автозапуск) запущена. Для прогона тестов её нужно остановить и удалить.' -ForegroundColor Yellow
        Write-Host 'Вернуть в автозапуск можно в конце: вариант "Запустить + добавить в автозапуск".' -ForegroundColor Yellow
        $ans = Read-Host 'Остановить и удалить службу сейчас? (Y/N)'
        if ($ans -notmatch '^[YyДд]') { exit 1 }
        Remove-ZapretService
        Log 'Служба zapret остановлена и удалена на время прогона.' 'Yellow'
    }

    Stop-Zapret
    Write-Host 'Замер без обхода (baseline)...' -ForegroundColor Yellow
    $base = Test-RoundParallel
    $baseOk = @($base.Endpoints.Keys | Where-Object { $base.Endpoints[$_].Ok }).Count
    $baseStun = [bool]$base.Stun.Ok
    Log ("Baseline без обхода: {0}/{1} HTTPS, UDP/STUN: {2}" -f $baseOk, $endpoints.Count, $(if ($baseStun) { 'OK' } else { $base.Stun.Info }))
    foreach ($n in $base.Endpoints.Keys) {
        $r = $base.Endpoints[$n]
        $mark = if ($r.Ok) { 'OK  ' } else { 'FAIL' }
        $report.Add(("    {0,-16} {1}  {2}  {3} ms" -f $n, $mark, $r.Info, $r.Ms))
    }
    if ($baseOk -eq $endpoints.Count) {
        Log 'Всё уже работает без обхода. Прогон продолжится - войс/UDP может блокироваться отдельно.' 'Yellow'
    }
    Log ''

    $candidates1 = @($wave1 | Where-Object { Test-Path -LiteralPath (Join-Path $preconfigs $_) })
    $scores = @()
    $i = 0
    foreach ($p in $candidates1) {
        $i++
        $scores += Test-Preset -Preset $p -Index $i -Total $candidates1.Count
    }

    $bestYt = Get-BestYouTube -Scores $scores
    $bestDc = Get-BestDiscordVoice -Scores $scores -StunMeaningful $baseStun
    $bestBoth = Get-BestBoth -Scores $scores

    $needLegacy = ($wave2.Count -gt 0) -and (
        (-not $bestBoth) -or ($bestBoth.Full -lt 2) -or
        (-not $bestYt) -or ($bestYt.YtOk -lt $ytNames.Count) -or
        (-not $bestDc) -or ($bestDc.DcOk -lt $dcNames.Count) -or (-not $bestDc.Voice))
    if ($needLegacy) {
        Log ''
        Log '=== Не все категории закрыты полностью. Волна 2: старые проверенные стратегии ===' 'Yellow'
        $candidates2 = @($wave2 | Where-Object { Test-Path -LiteralPath (Join-Path $preconfigs $_) })
        $j = 0
        foreach ($p in $candidates2) {
            $j++
            $scores += Test-Preset -Preset $p -Index $j -Total $candidates2.Count
        }
        $bestYt = Get-BestYouTube -Scores $scores
        $bestDc = Get-BestDiscordVoice -Scores $scores -StunMeaningful $baseStun
        $bestBoth = Get-BestBoth -Scores $scores
    }

    Stop-Zapret

    if (-not $bestBoth -or $bestBoth.TotalOk -eq 0) {
        Log ''
        Log 'Ни один пресет не прошёл ни одной проверки. Проверь сеть/DNS (1.1.1.1), отключи VPN/WARP,' 'Red'
        Log 'или запусти blockcheck.cmd для глубокой диагностики.' 'Red'
        $report | Set-Content -Path (Join-Path $utilsDir 'quicksetup_report.txt') -Encoding UTF8
        Write-Host ''
        Write-Host "Отчёт: $(Join-Path $utilsDir 'quicksetup_report.txt')"
        exit 1
    }

    Log ''
    Log '=== РЕКОМЕНДАЦИИ ===' 'Green'
    $ytLine = if ($bestYt -and $bestYt.YtOk -gt 0) { "{0}  (YouTube {1}/2)" -f $bestYt.Preset, $bestYt.YtOk } else { 'не найден рабочий пресет' }
    $dcLine = if ($bestDc -and $bestDc.DcOk -gt 0) { "{0}  (Discord {1}/5, войс-порты: {2})" -f $bestDc.Preset, $bestDc.DcOk, $(if ($bestDc.Voice) { 'да' } else { 'НЕТ - войс может не работать!' }) } else { 'не найден рабочий пресет' }
    $bothLine = if ($bestBoth -and $bestBoth.TotalOk -gt 0) { "{0}  (D {1}/5 + Y {2}/2, войс-порты: {3})" -f $bestBoth.Preset, $bestBoth.DcOk, $bestBoth.YtOk, $(if ($bestBoth.Voice) { 'да' } else { 'НЕТ' }) } else { 'не найден рабочий пресет' }
    Log ("  1. Только YouTube:      {0}" -f $ytLine)
    Log ("  2. Discord + войс:      {0}" -f $dcLine)
    Log ("  3. Discord+войс+YouTube: {0}" -f $bothLine)
    if ($bestBoth -and -not $bestBoth.Voice) {
        Log 'Внимание: победитель категории 3 не покрывает войс-порты - войс может не работать. Смотри таблицу (п.4).' 'Yellow'
    }
    Log ''
    Log 'ВАЖНО: скрипт проверяет HTTPS-доступность и UDP-путь (STUN). Сам войс проверь в голосовом' 'Yellow'
    Log 'канале Discord после запуска пресета. Если войс молчит - попробуй другой пресет из таблицы (п.4).' 'Yellow'

    $winners = @(
        "YouTube=$($bestYt.Preset)",
        "DiscordVoice=$($bestDc.Preset)",
        "Both=$($bestBoth.Preset)"
    )
    $winners | Set-Content -Path (Join-Path $utilsDir 'quicksetup_winners.txt') -Encoding UTF8
    $report | Set-Content -Path (Join-Path $utilsDir 'quicksetup_report.txt') -Encoding UTF8
    Write-Host ''
    Write-Host "Отчёт: $(Join-Path $utilsDir 'quicksetup_report.txt')" -ForegroundColor DarkGray

    while ($true) {
        Write-Host ''
        Write-Host 'Что запустить?' -ForegroundColor Cyan
        Write-Host ("  1 - Только YouTube:     {0}" -f $(if ($bestYt) { $bestYt.Preset } else { '-' }))
        Write-Host ("  2 - Discord + войс:     {0}" -f $(if ($bestDc) { $bestDc.Preset } else { '-' }))
        Write-Host ("  3 - Discord+войс+YouTube: {0}{1}" -f $(if ($bestBoth) { $bestBoth.Preset } else { '-' }), $(if ($bestBoth -and $bestBoth.Voice) { '  (войс:да)' } elseif ($bestBoth) { '  (войс:НЕТ)' } else { '' }))
        Write-Host '  4 - Полная таблица результатов'
        Write-Host '  0 - Выход (ничего не запускать)'
        $choice = Read-Host 'Выбор (0-4)'
        if ($choice -eq '0') { break }
        if ($choice -eq '4') { Show-Table -Scores $scores; continue }
        $pick = $null
        if ($choice -eq '1') { $pick = $bestYt }
        elseif ($choice -eq '2') { $pick = $bestDc }
        elseif ($choice -eq '3') { $pick = $bestBoth }
        else { Write-Host 'Неверный выбор.' -ForegroundColor Red; continue }
        if (-not $pick -or $pick.TotalOk -eq 0) {
            Write-Host 'Для этой категории рабочий пресет не найден - запускать нечего.' -ForegroundColor Red
            continue
        }
        Write-Host ''
        Write-Host ("Выбран пресет: {0}" -f $pick.Preset) -ForegroundColor Cyan
        Write-Host '  1 - Просто запустить (до перезагрузки или закрытия окна обхода)'
        Write-Host '  2 - Запустить + добавить в автозапуск (служба Windows, включается при старте)'
        Write-Host '  0 - Назад'
        $how = Read-Host 'Как запустить? (0-2)'
        if ($how -eq '0') { continue }
        if ($how -eq '2') {
            Stop-Zapret
            Write-Host 'Устанавливаю службу...' -ForegroundColor Yellow
            if (Install-PresetService -Preset $pick.Preset) {
                $launched = $true
                Set-Content -Path (Join-Path $utilsDir 'best_preset.txt') -Value $pick.Preset -Encoding UTF8
                Write-Host ("Готово: {0} запущен как служба и будет включаться при старте Windows." -f $pick.Preset) -ForegroundColor Green
                Write-Host 'Проверь: голосовой канал Discord и видео на YouTube.' -ForegroundColor Yellow
                Write-Host 'Убрать из автозапуска: service.bat -> Remove Services.' -ForegroundColor DarkGray
            } else {
                Write-Host '[ОШИБКА] Не удалось установить службу. Попробуй "просто запустить" или service.bat -> Install as Service.' -ForegroundColor Red
            }
            continue
        }
        if ($how -ne '1') { Write-Host 'Неверный выбор.' -ForegroundColor Red; continue }
        $svc = Get-Service -Name 'zapret' -ErrorAction SilentlyContinue
        if ($svc -and $svc.Status -eq 'Running') {
            Write-Host 'Служба zapret запущена - два обхода одновременно конфликтуют.' -ForegroundColor Yellow
            $a = Read-Host 'Остановить и удалить службу, затем просто запустить пресет? (Y/N)'
            if ($a -notmatch '^[YyДд]') { continue }
            Remove-ZapretService
        }
        Stop-Zapret
        $bat = Join-Path $preconfigs $pick.Preset
        Start-Process -FilePath 'cmd.exe' -ArgumentList "/c `"`"$bat`"`"" -WindowStyle Minimized
        $launched = $true
        Set-Content -Path (Join-Path $utilsDir 'best_preset.txt') -Value $pick.Preset -Encoding UTF8
        Write-Host ("Запущен: {0}" -f $pick.Preset) -ForegroundColor Green
        Write-Host 'Проверь: голосовой канал Discord и видео на YouTube.' -ForegroundColor Yellow
        Write-Host 'Хочешь автозапуск - выбери этот пресет ещё раз и вариант 2.' -ForegroundColor DarkGray
    }
} finally {
    $svc = Get-Service -Name 'zapret' -ErrorAction SilentlyContinue
    $svcRunning = ($svc -and $svc.Status -eq 'Running')
    if (-not $launched -and -not $svcRunning) { Stop-Zapret }
    $pool.Close()
    $pool.Dispose()
}