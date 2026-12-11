<p align="center">
  <img src="TalonLauncher.png" alt="TalonLauncher" width="160">
</p>

<h1 align="center">TalonLauncher</h1>

<p align="center">A themed Windows launcher for <a href="https://github.com/larpcity/larp">LarpCity</a>: install, update, configure and play from one window.</p>

<p align="center">
  <img src="docs/screenshot.png" alt="TalonLauncher main window" width="720">
</p>

## Features

- **One-click install and update.** Checks GitHub for the latest LarpCity release and installs it into `.\Larp`. Updates keep your saves, shader cache, logs and settings.
- **Connect your game files.** Point the launcher at the folder holding your own copy of the game (`game_scarlett_master.exe`).
- **Series X or Series S mode.** Pick the console the game runs as. Series S is lighter and suits 6–12 GB VRAM cards.
- **Save profiles.** Keep separate sets of saves and switch between them. Deleted profiles go to the Recycle Bin.
- **Settings page.** Every LarpCity option in one place, with search, categories and quality presets (Default, Low, Mid, High, Max).
- **Launcher tools.** Import saves from an older Larp folder, open the Larp folder or the play log, and create shortcuts. These work before LarpCity is installed.
- **Desktop and Start menu shortcuts.** Offered on first launch, and available again any time from Settings → Create shortcut.

<p align="center">
  <img src="docs/settings.png" alt="TalonLauncher settings page" width="720">
</p>

## Requirements

- Windows 10 or 11
- Windows PowerShell 5.1 (included with Windows)
- Your own copy of the game files
- An internet connection to install or update LarpCity (playing works offline once installed)

## Getting started

1. Download or clone this repository into a folder of its own, for example `C:\Games\TalonLauncher`.
2. Start the launcher:
   - **TalonLauncher.exe**, if you downloaded it from a release or built it (see below), or
   - **TalonLauncher.cmd**, which runs the script directly.
3. Choose whether you want a desktop and Start menu shortcut.
4. Press **BROWSE** and pick the folder that contains `game_scarlett_master.exe`.
5. Press **INSTALL & PLAY**. LarpCity is downloaded into `.\Larp` and the game starts.

> **First start:** the game builds its shader cache once, which can take 30–60 minutes on the landing screen. Later starts are quick.

## Folder layout

| Path | What it is |
| --- | --- |
| `TalonLauncher.ps1` | The launcher itself (WPF UI in PowerShell) |
| `TalonLauncher.cmd` | Starts the script in a hidden PowerShell |
| `TalonLauncher.ico` / `.png` | App icon (window, taskbar, shortcuts, exe) |
| `TalonLogo.png` | Logo on the main launcher screen |
| `settings.template.ini` | Template for LarpCity's settings, used by the settings page |
| `build\` | Source and script for `TalonLauncher.exe` |
| `docs\` | Screenshots for this README |
| `Larp\` | LarpCity, installed by the launcher (saves, profiles and caches live here) |
| `TalonLauncher.ini` | Your launcher settings, created on first run |
| `TalonLauncher.log` | Startup errors, if any |

`Larp\`, `downloads\`, `TalonLauncher.ini`, `TalonLauncher.log` and `TalonLauncher.exe` are not tracked by git.

## Building TalonLauncher.exe

The exe is a small wrapper that starts `TalonLauncher.ps1` with no console window and shows the launcher's icon. It is built with the C# compiler that ships with Windows (.NET Framework 4), so nothing else needs to be installed:

```powershell
powershell -ExecutionPolicy Bypass -File build\build-exe.ps1
```

This writes `TalonLauncher.exe` next to `TalonLauncher.ps1`. Rebuild it after changing `build\TalonLauncher.cs` or the icon. Keep the exe in the same folder as `TalonLauncher.ps1`.

## Troubleshooting

- **The launcher doesn't open:** check `TalonLauncher.log` in the launcher folder.
- **The game exits with an error:** open **Settings → LOG** to see the play log.
- **GitHub unreachable:** you can still play if LarpCity is already installed.
- **Shortcuts stopped working after moving the folder:** start the launcher once from its new location, and it updates them.

## Links

- LarpCity: <https://github.com/larpcity/larp>
- TalonLauncher: <https://github.com/TalonEye/TalonLauncher>
