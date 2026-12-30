# DiscordFix updater - downloads the latest release from NE-PABLO/DiskordFix
# Usage: run "ОБНОВИТЬ сборку.bat" (or this script with PowerShell 5+)
# For a PRIVATE repo: put a GitHub token (repo read access) into utils\github_token.txt

$ErrorActionPreference = 'Stop'
$repo = 'NE-PABLO/DiskordFix'
$root = Split-Path $PSScriptRoot

if ($PSVersionTable.PSVersion.Major -lt 5) {
    Write-Host "PowerShell 5+ is required for auto-update. Download the zip manually from:" -ForegroundColor Yellow
    Write-Host "https://github.com/$repo/releases"
    exit 1
}

$localVer = (Get-Content (Join-Path $root 'bin\version.txt') -Raw).Trim()
$headers = @{ 'User-Agent' = 'DiscordFix-Updater' }
$tokenFile = Join-Path $root 'utils\github_token.txt'
if (Test-Path $tokenFile) {
    $t = (Get-Content $tokenFile -Raw).Trim()
    if ($t) { $headers['Authorization'] = "Bearer $t" }
}

[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

Write-Host "Checking latest release of $repo ..."
try {
    $rel = Invoke-RestMethod -Uri "https://api.github.com/repos/$repo/releases/latest" -Headers $headers -TimeoutSec 30
} catch {
    Write-Host "Failed to check updates (private repo without token? network?)." -ForegroundColor Red
    Write-Host "Put a GitHub token into utils\github_token.txt or download manually:"
    Write-Host "https://github.com/$repo/releases"
    exit 1
}

$tag = $rel.tag_name
Write-Host "Local version:  $localVer"
Write-Host "Latest release: $tag"

if ("v$localVer" -eq $tag) {
    Write-Host "You have the latest version!" -ForegroundColor Green
    exit 0
}

$asset = $rel.assets | Where-Object { $_.name -like 'DiscordFix_*.zip' } | Select-Object -First 1
if (-not $asset) {
    Write-Host "Release $tag has no DiscordFix_*.zip asset. Download manually:" -ForegroundColor Yellow
    Write-Host "https://github.com/$repo/releases"
    exit 1
}

$tmp = Join-Path $env:TEMP $asset.name
Write-Host "Downloading $($asset.name) ($([math]::Round($asset.size/1MB,1)) MB) ..."
$dlHeaders = @{ 'User-Agent' = 'DiscordFix-Updater'; 'Accept' = 'application/octet-stream' }
if ($headers['Authorization']) { $dlHeaders['Authorization'] = $headers['Authorization'] }
Invoke-WebRequest -Uri $asset.url -Headers $dlHeaders -OutFile $tmp -UseBasicParsing -TimeoutSec 600

$dest = Join-Path (Split-Path $root) ("DiscordFix_" + $tag.TrimStart('v'))
if (Test-Path $dest) {
    Write-Host "Folder already exists: $dest" -ForegroundColor Yellow
    Write-Host "Remove it or rename it, then run the updater again. Downloaded zip: $tmp"
    exit 1
}

Write-Host "Extracting to $dest ..."
Expand-Archive -Path $tmp -DestinationPath $dest -Force
Remove-Item $tmp -Force

Write-Host ""
Write-Host "Done! New build: $dest" -ForegroundColor Green
Write-Host "1. Stop the old zapret (service.bat -> Remove Services, or close winws.exe window)"
Write-Host "2. If you customized lists, copy your lists\*.txt into the new folder"
Write-Host "3. Run a preset or install the service from the NEW folder"