# Insomnia for Windows: turn off and restore your original sleep settings.
#   irm https://raw.githubusercontent.com/Bharathshiva24/Insomnia/main/scripts/windows-off.ps1 | iex

$raw  = 'https://raw.githubusercontent.com/Bharathshiva24/Insomnia/main/scripts'
$dir  = Join-Path $env:LOCALAPPDATA 'Insomnia'
$tray = Join-Path $dir 'tray.ps1'
New-Item -ItemType Directory -Force -Path $dir | Out-Null
if (-not (Test-Path $tray)) { Invoke-WebRequest -UseBasicParsing -Uri "$raw/tray.ps1" -OutFile $tray }

try {
    Start-Process powershell.exe -Verb RunAs -WindowStyle Hidden -Wait -ArgumentList @(
        '-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', "`"$tray`"", '-Off'
    )
    Write-Host '  [OK] Insomnia is off. Your laptop sleeps normally again.' -ForegroundColor Green
} catch {
    Write-Host '  Cancelled. Nothing was changed.' -ForegroundColor Yellow
}
