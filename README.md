# Insomnia

**Close the lid. Keep it running.**

Insomnia keeps a Mac or Windows laptop awake with the lid closed, so long AI tasks, downloads and builds keep running. There's no install and no account: you paste one command.

## Use it

**Mac** (Terminal):

```bash
curl -fsSL https://raw.githubusercontent.com/Bharathshiva24/Insomnia/main/scripts/mac.sh | bash
```

**Windows** (PowerShell):

```powershell
irm https://raw.githubusercontent.com/Bharathshiva24/Insomnia/main/scripts/windows.ps1 | iex
```

An eye icon appears in the menu bar (Mac) or the system tray (Windows). Click it to see the status, turn it off, or quit. Quitting restores normal sleep.

**Turn off** (if the icon is gone, for example after a restart):

```bash
curl -fsSL https://raw.githubusercontent.com/Bharathshiva24/Insomnia/main/scripts/mac-off.sh | bash
```

```powershell
irm https://raw.githubusercontent.com/Bharathshiva24/Insomnia/main/scripts/windows-off.ps1 | iex
```

## What it changes

| | Mac | Windows |
|---|---|---|
| Setting | `pmset -a disablesleep 1` | Lid close action = Do nothing, idle sleep and hibernate = never (plugged in and on battery) |
| Menu icon | JavaScript for Automation script (built into macOS) using the SF Symbols `eye` and `eye.slash` | PowerShell `NotifyIcon` tray app |
| Files | `~/.insomnia/` | `%LOCALAPPDATA%\Insomnia\` (original settings saved in `original.json`) |
| Auto-off | On battery at 20% or below, or when the menu icon quits | On battery at 20% or below, or when the tray app quits |
| Needs | Admin password once | "Allow changes?" (UAC) once |

## Website

`index.html` is the landing page, a single file. It's served by GitHub Pages from the root of `main`.

Images go in `assets/`, and the page falls back to gradients until they're added:

- `assets/hero.jpg`: hero, about 2400×1200
- `assets/statues.jpg`: "how it works" image, about 1600×1400
- `assets/night.jpg`: banner, about 2400×900

## Safety

A closed laptop working hard has less airflow. Keep it on a hard surface, not in a bag, and plug it in for long runs.
