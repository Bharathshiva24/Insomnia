# Insomnia for Windows: keeps your laptop awake with the lid closed.
# Run in PowerShell:
#   irm https://raw.githubusercontent.com/Bharathshiva24/Insomnia/main/scripts/windows.ps1 | iex
# Off:
#   irm https://raw.githubusercontent.com/Bharathshiva24/Insomnia/main/scripts/windows-off.ps1 | iex
#
# What it does (nothing is installed):
#   1. Downloads tray.ps1 to %LOCALAPPDATA%\Insomnia
#   2. Starts it with admin rights (Windows asks "Allow changes?" once)
#   3. tray.ps1 saves your current lid/sleep settings, sets "lid close = do nothing",
#      and shows an eye icon in the system tray. Quitting it restores your settings.

$ErrorActionPreference = 'Stop'
$raw  = 'https://raw.githubusercontent.com/Bharathshiva24/Insomnia/main/scripts'
$dir  = Join-Path $env:LOCALAPPDATA 'Insomnia'
$tray = Join-Path $dir 'tray.ps1'

Write-Host ''
Write-Host '  (o)  Insomnia' -ForegroundColor Blue
Write-Host '       Your laptop will stay awake with the lid closed.'
Write-Host ''

New-Item -ItemType Directory -Force -Path $dir | Out-Null
Invoke-WebRequest -UseBasicParsing -Uri "$raw/tray.ps1" -OutFile $tray

try {
    Start-Process powershell.exe -Verb RunAs -WindowStyle Hidden -ArgumentList @(
        '-NoProfile', '-ExecutionPolicy', 'Bypass', '-STA', '-WindowStyle', 'Hidden', '-File', "`"$tray`""
    )
} catch {
    Write-Host '  Cancelled. Nothing was changed.' -ForegroundColor Yellow
    return
}

Write-Host '  [OK] Insomnia is on. Look for the eye icon in your system tray' -ForegroundColor Green
Write-Host '    (click ^ near the clock if you do not see it).'
Write-Host '    Close the lid whenever you like. Turns itself off at 20% battery.'
Write-Host ''
