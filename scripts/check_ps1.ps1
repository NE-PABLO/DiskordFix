# Parse all PowerShell scripts in the build; exit 1 on any syntax error.
# Runs in CI (pwsh is preinstalled on ubuntu runners) and locally.
$root = Split-Path $PSScriptRoot
$files = Get-ChildItem -Path $root -Recurse -Filter *.ps1 | Where-Object { $_.FullName -notmatch '[\\/]\.git[\\/]' }
$failed = $false
foreach ($f in $files) {
    $t = $null; $e = $null
    [System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$t, [ref]$e) | Out-Null
    if ($e.Count) {
        $failed = $true
        Write-Host "[FAIL] $($f.Name):"
        $e | ForEach-Object { Write-Host "  line $($_.Extent.StartLineNumber): $($_.Message)" }
    } else {
        Write-Host "[OK] $($f.Name)"
    }
}
if ($failed) { exit 1 }
Write-Host "All PowerShell scripts parsed cleanly ($($files.Count) files)"