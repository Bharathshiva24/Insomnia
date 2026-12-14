# Insomnia tray app for Windows. Started by windows.ps1 with admin rights.
#   tray.ps1        -> turn on and show the eye icon in the system tray
#   tray.ps1 -Off   -> close any running icon and restore the original settings
param([switch]$Off)

$dir   = Join-Path $env:LOCALAPPDATA 'Insomnia'
$saved = Join-Path $dir 'original.json'
New-Item -ItemType Directory -Force -Path $dir | Out-Null

# Settings we change: lid close action, sleep after idle, hibernate after idle
$settings = @(
    @{ Sub = 'SUB_BUTTONS'; Set = 'LIDACTION' },
    @{ Sub = 'SUB_SLEEP';   Set = 'STANDBYIDLE' },
    @{ Sub = 'SUB_SLEEP';   Set = 'HIBERNATEIDLE' }
)
# Windows defaults, used only if the saved copy is missing
$defaults = @{ LIDACTION = @(1, 1); STANDBYIDLE = @(1800, 900); HIBERNATEIDLE = @(10800, 10800) }

function Get-PowerValue($sub, $set) {
    # The last two "0x" lines of `powercfg /q` are always the current AC and DC values,
    # whatever the Windows display language is.
    $lines = @(powercfg /q SCHEME_CURRENT $sub $set | Where-Object { $_ -match ':\s*0x[0-9a-fA-F]+\s*$' })
    if ($lines.Count -lt 2) { return $null }
    $hex = { param($l) [Convert]::ToInt32((($l -split ':')[-1].Trim() -replace '^0x', ''), 16) }
    return @((& $hex $lines[-2]), (& $hex $lines[-1]))
}

function Set-PowerValue($sub, $set, $ac, $dc) {
    powercfg /setacvalueindex SCHEME_CURRENT $sub $set $ac | Out-Null
    powercfg /setdcvalueindex SCHEME_CURRENT $sub $set $dc | Out-Null
}

function Test-On { Test-Path $saved }

function Enable-Insomnia {
    if (-not (Test-On)) {
        $orig = @{}
        foreach ($s in $settings) {
            $v = Get-PowerValue $s.Sub $s.Set
            if ($v) { $orig[$s.Set] = $v }
        }
        $orig | ConvertTo-Json | Set-Content -Path $saved -Encoding UTF8
    }
    foreach ($s in $settings) { Set-PowerValue $s.Sub $s.Set 0 0 }
    powercfg /setactive SCHEME_CURRENT | Out-Null
}

function Disable-Insomnia {
    $orig = $null
    if (Test-On) { try { $orig = Get-Content $saved -Raw | ConvertFrom-Json } catch {} }
    foreach ($s in $settings) {
        $v = $null
        if ($orig -and $orig.($s.Set)) { $v = @($orig.($s.Set)) } else { $v = $defaults[$s.Set] }
        Set-PowerValue $s.Sub $s.Set $v[0] $v[1]
    }
    powercfg /setactive SCHEME_CURRENT | Out-Null
    Remove-Item $saved -ErrorAction SilentlyContinue
}

function Stop-OtherTrays {
    Get-CimInstance Win32_Process -Filter "Name = 'powershell.exe'" |
        Where-Object { $_.ProcessId -ne $PID -and $_.CommandLine -like '*Insomnia\tray.ps1*' -and $_.CommandLine -notlike '*-Off*' } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
}

if ($Off) {
    Stop-OtherTrays
    Disable-Insomnia
    exit
}

# ---------- tray app ----------
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Stop-OtherTrays
Enable-Insomnia

$cobalt = [Drawing.Color]::FromArgb(255, 17, 22, 170)
$slate  = [Drawing.Color]::FromArgb(255, 110, 112, 130)

function New-EyeIcon([bool]$on) {
    $bmp = New-Object Drawing.Bitmap 32, 32
    $g = [Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'AntiAlias'
    $bg = if ($on) { $cobalt } else { $slate }
    $r = New-Object Drawing.Drawing2D.GraphicsPath
    $r.AddArc(0, 0, 12, 12, 180, 90); $r.AddArc(19, 0, 12, 12, 270, 90)
    $r.AddArc(19, 19, 12, 12, 0, 90); $r.AddArc(0, 19, 12, 12, 90, 90); $r.CloseFigure()
    $g.FillPath((New-Object Drawing.SolidBrush $bg), $r)
    $pen = New-Object Drawing.Pen ([Drawing.Color]::White), 2.4
    $pen.StartCap = 'Round'; $pen.EndCap = 'Round'
    if ($on) {
        $g.DrawBezier($pen, 5, 16, 10, 8, 22, 8, 27, 16)
        $g.DrawBezier($pen, 5, 16, 10, 24, 22, 24, 27, 16)
        $g.FillEllipse([Drawing.Brushes]::White, 12.5, 12.5, 7, 7)
    } else {
        $g.DrawBezier($pen, 5, 14, 10, 21, 22, 21, 27, 14)
        $g.DrawLine($pen, 9, 19, 7, 22); $g.DrawLine($pen, 16, 20.5, 16, 24); $g.DrawLine($pen, 23, 19, 25, 22)
    }
    $g.Dispose()
    return [Drawing.Icon]::FromHandle($bmp.GetHicon())
}
$iconOn = New-EyeIcon $true
$iconOff = New-EyeIcon $false

$since = Get-Date
$notify = New-Object Windows.Forms.NotifyIcon
$menu = New-Object Windows.Forms.ContextMenuStrip
$menu.ShowImageMargin = $false
$menu.BackColor = [Drawing.Color]::White
$menu.Font = New-Object Drawing.Font 'Segoe UI', 9.5

$header = $menu.Items.Add('Insomnia');  $header.Enabled = $false
$header.Font = New-Object Drawing.Font 'Georgia', 12
$status = $menu.Items.Add('');          $status.Enabled = $false
$detail = $menu.Items.Add('');          $detail.Enabled = $false
$menu.Items.Add((New-Object Windows.Forms.ToolStripSeparator)) | Out-Null
$toggle = $menu.Items.Add('')
$toggle.ForeColor = $cobalt
$menu.Items.Add((New-Object Windows.Forms.ToolStripSeparator)) | Out-Null
$quit = $menu.Items.Add('Quit and let it sleep')

$script:lowBattery = $false
function Update-Ui {
    if (Test-On) {
        $notify.Icon = $iconOn
        $notify.Text = 'Insomnia: awake, lid can close'
        $status.Text = [char]0x25CF + '  Awake: lid can close'
        $detail.Text = 'Since ' + $since.ToString('h:mm tt') + ' - turns off at 20% battery'
        $toggle.Text = 'Let it sleep'
    } else {
        $notify.Icon = $iconOff
        $notify.Text = 'Insomnia: sleeping normally'
        $status.Text = [char]0x25CB + '  Sleeping normally'
        $detail.Text = if ($script:lowBattery) { 'Turned off: battery reached 20%' } else { 'Closing the lid will sleep your laptop' }
        $toggle.Text = 'Keep awake'
    }
}

$toggle.Add_Click({
    if (Test-On) { Disable-Insomnia } else { $script:lowBattery = $false; Enable-Insomnia; $script:since = Get-Date }
    Update-Ui
})
$quit.Add_Click({
    Disable-Insomnia
    $notify.Visible = $false
    [Windows.Forms.Application]::Exit()
})
# Left click opens the same menu
$notify.Add_MouseUp({
    param($s, $e)
    if ($e.Button -eq [Windows.Forms.MouseButtons]::Left) {
        $m = [Windows.Forms.NotifyIcon].GetMethod('ShowContextMenu', [Reflection.BindingFlags]'Instance,NonPublic')
        $m.Invoke($notify, $null)
    }
})
$notify.ContextMenuStrip = $menu

# Battery guard: every 30s, turn off on battery at 20% or below
$timer = New-Object Windows.Forms.Timer
$timer.Interval = 30000
$timer.Add_Tick({
    $p = [Windows.Forms.SystemInformation]::PowerStatus
    if ((Test-On) -and $p.PowerLineStatus -eq 'Offline' -and $p.BatteryLifePercent -le 0.20) {
        Disable-Insomnia
        $script:lowBattery = $true
        Update-Ui
        $notify.ShowBalloonTip(5000, 'Insomnia turned off', 'Battery reached 20%, so your laptop can sleep again.', 'Info')
    }
})
$timer.Start()

Update-Ui
$notify.Visible = $true
$notify.ShowBalloonTip(4000, 'Insomnia is on', 'Close the lid whenever you like. Click the eye to turn it off.', 'None')
[Windows.Forms.Application]::Run()
$notify.Dispose()
