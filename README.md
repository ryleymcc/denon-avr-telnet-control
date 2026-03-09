# TV/AVR Control Automation (AutoHotkey + Python)

This workspace automates display switching and Denon AVR control from keyboard shortcuts.

## What this does

- Switches Windows display mode (`internal`, `external`, `extend`).
- Powers Denon AVR on/off and switches inputs.
- Mirrors Windows volume/mute changes to the AVR in near real time.
- Provides hotkeys for subwoofer trim up/down.
- Shows an on-screen legend (`Ctrl+F12`) and small status overlays.

## Files

- `TVSwitch.ahk`: Main AutoHotkey script (hotkeys, volume/mute watcher, overlays).
- `denon_ctrl.py`: Python CLI for Denon IP commands (power, input, volume, mute, subwoofer).
- `cmdref.txt`: Denon command reference notes.

## Requirements

- Windows
- AutoHotkey v1 (script uses v1 syntax)
- Python 3.x
- Denon AVR on network with IP control enabled (TCP port `23`)

## Setup

1. Open this folder:
   - `c:\Users\faste\OneDrive\Documents\AutoHotkey`
2. Create and activate virtual environment (optional but recommended):

```powershell
python -m venv .venv
.\.venv\Scripts\Activate.ps1
```

3. Verify Python script can reach AVR:

```powershell
python .\denon_ctrl.py 192.168.2.12 --status
```

4. Open `TVSwitch.ahk` and confirm these values match your machine:
   - `PythonExe`
   - `DenonScript`
   - `DenonHost`

5. Run `TVSwitch.ahk` (double-click it, or run from AutoHotkey).

## Hotkeys

- `Ctrl+F1`: Kill AutoHotkey process (`AutoHotkeyU64.exe`) for anti-cheat situations.
- `Ctrl+F2`: PC monitor only + AVR standby.
- `Ctrl+F3`: TV only + AVR on + AVR input `TV` (with loud-volume clamp check).
- `Ctrl+F4`: Extend displays.
- `Ctrl+F5`: AVR input `Bluetooth` (with loud-volume clamp check).
- `Ctrl+F6`: AVR input `TV` (with loud-volume clamp check).
- `Ctrl+F9`: Toggle AVR power (with loud-volume clamp check).
- `Ctrl+F10`: Launch Jellyfin Media Player.
- `Ctrl+Shift+Up`: Subwoofer +1 dB (`PSSWL UP`).
- `Ctrl+Shift+Down`: Subwoofer -1 dB (`PSSWL DOWN`).
- `Ctrl+F12`: Show/hide hotkey legend overlay.

## Automatic volume and mute sync

`TVSwitch.ahk` continuously monitors Windows master volume and mute state:

- Timer poll every `250 ms`
- Media-key event capture via `OnMessage(0x319, "OnAppCommand")`
- Debounced volume sends (`50 ms`) to avoid command spam

Volume safety settings in `TVSwitch.ahk`:

- `SafeVolPercent := 30`
- `MaxAllowedVol := 45`

When certain hotkeys run (`F3`, `F5`, `F6`, `F9`), Windows volume is clamped to `SafeVolPercent` only if current volume is above `MaxAllowedVol`.

## `denon_ctrl.py` usage

General form:

```powershell
python .\denon_ctrl.py <AVR_IP> <command>
```

Examples:

```powershell
python .\denon_ctrl.py 192.168.2.12 --on
python .\denon_ctrl.py 192.168.2.12 --off
python .\denon_ctrl.py 192.168.2.12 --toggle-power
python .\denon_ctrl.py 192.168.2.12 --status
python .\denon_ctrl.py 192.168.2.12 --input tv
python .\denon_ctrl.py 192.168.2.12 --input bluetooth
python .\denon_ctrl.py 192.168.2.12 --volume 35
python .\denon_ctrl.py 192.168.2.12 --mute on
python .\denon_ctrl.py 192.168.2.12 --subwoofer-up
python .\denon_ctrl.py 192.168.2.12 --subwoofer-down
python .\denon_ctrl.py 192.168.2.12 --subwoofer-get
python .\denon_ctrl.py 192.168.2.12 --subwoofer-level 2
```

Input aliases supported include:

- `cbl`, `sat`, `sat/cbl` -> `SAT/CBL`
- `game`, `pc` -> `GAME`
- `tv`, `tv audio` -> `TV`
- `media`, `mplay` -> `MPLAY`
- `bluetooth`, `bt` -> `BT`
- `aux1`, `aux2`

## Troubleshooting

- No AVR response:
  - Confirm AVR IP address is correct.
  - Confirm AVR and PC are on same network.
  - Confirm Denon IP control is enabled.
  - Test port access: `Test-NetConnection 192.168.2.12 -Port 23`
- Hotkeys not triggering:
  - Ensure `TVSwitch.ahk` is running.
  - Run script as Administrator if another app is elevated.
- Python path errors from AHK:
  - Update `PythonExe` and `DenonScript` in `TVSwitch.ahk`.

## Notes

- `cmdref.txt` is a protocol reference dump and may include commands not implemented in `denon_ctrl.py`.
- The script currently uses absolute paths; if you move this folder, update constants in `TVSwitch.ahk`.
