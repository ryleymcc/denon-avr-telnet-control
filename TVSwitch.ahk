#NoEnv
#SingleInstance Force
#Persistent

; ============================
;  Auto-execute section
; ============================

; Safe volume behavior
global SafeVolPercent := 30   ; volume to clamp TO when too loud
global MaxAllowedVol  := 45   ; only clamp if current > this

; ---- Debounce / state ----
global PendingVol := ""
global DebounceActive := false
global LastSentVol := -1
global LastMuteState := ""   ; "On" / "Off"
global LegendVisible := false
global PythonExe := "C:\Users\faste\OneDrive\Documents\AutoHotkey\.venv\Scripts\python.exe"
global DenonScript := "C:\Users\faste\OneDrive\Documents\AutoHotkey\denon_ctrl.py"
global DenonHost := "192.168.2.12"

; Timer fallback for GUI/app volume + mute changes
SetTimer, VolumePoll, 250

; Event-based capture for media keys (volume up/down/mute)
OnMessage(0x319, "OnAppCommand")

return  ; END auto-execute section


; ============================
;  Volume + mute capture (timer)
; ============================

VolumePoll:
    ; Volume (0–100)
    SoundGet, vol, MASTER
    if (!ErrorLevel)
        ScheduleVolumeSend(vol)

    ; Mute state ("On" / "Off")
    SoundGet, mstate, , mute
    if (!ErrorLevel)
        HandleMute(mstate)
return


; ============================
;  Volume + mute capture (event-based)
; ============================

OnAppCommand(wParam, lParam, msg, hwnd) {
    cmd := (lParam >> 16) & 0xFFF
    ; 8 = Volume Up, 9 = Volume Down, 10 = Mute
    if (cmd = 8 || cmd = 9) {
        SoundGet, vol, MASTER
        if (!ErrorLevel)
            ScheduleVolumeSend(vol)
    } else if (cmd = 10) {
        SoundGet, mstate, , mute
        if (!ErrorLevel)
            HandleMute(mstate)
    }
    return 0
}


; ============================
;  Debounce scheduler (50ms)
; ============================

ScheduleVolumeSend(vol) {
    global PendingVol, DebounceActive

    vol := Round(vol)
    PendingVol := vol

    if (!DebounceActive) {
        DebounceActive := true
        SetTimer, SendDebouncedVolume, -50
    }
}


; ============================
;  Final AVR volume sender
; ============================

SendDebouncedVolume:
    global PendingVol, DebounceActive, LastSentVol

    DebounceActive := false

    if (PendingVol = LastSentVol)
        return

    LastSentVol := PendingVol

    ; Send volume to Denon
    Run, C:\Users\faste\OneDrive\Documents\AutoHotkey\.venv\Scripts\python.exe denon_ctrl.py 192.168.2.12 --volume %PendingVol%,, Hide
return


; ============================
;  Mute handling
; ============================

HandleMute(state) {
    global LastMuteState

    ; state is "On" or "Off"
    if (state = "")
        return

    if (state = LastMuteState)
        return

    LastMuteState := state

    if (state = "On")
        muteArg := "on"
    else
        muteArg := "off"

    ; Send mute state to Denon
    Run, C:\Users\faste\OneDrive\Documents\AutoHotkey\.venv\Scripts\python.exe denon_ctrl.py 192.168.2.12 --mute %muteArg%,, Hide
}


; ============================
;  Volume clamp helper
; ============================

ClampWindowsVolumeIfNeeded() {
    global SafeVolPercent, MaxAllowedVol

    SoundGet, curVol, MASTER
    if (ErrorLevel)
        return

    curVol := Round(curVol)

    ; Only clamp if it's too loud
    if (curVol > MaxAllowedVol) {
        SoundSet, %SafeVolPercent%, MASTER
    }
}


; ============================
;  Display / AVR hotkeys
; ============================

; Ctrl+F1 = Kill AutoHotKey (for anticheat)
^F1::
    Run, cmd.exe /c taskkill /f /im AutoHotkeyU64.exe,, Hide
return

; Ctrl+F2 = PC monitor only + AVR off
^F2::
    Run, C:\Windows\System32\DisplaySwitch.exe /internal
    Run, C:\Users\faste\OneDrive\Documents\AutoHotkey\.venv\Scripts\python.exe denon_ctrl.py 192.168.2.12 --off
return

; Ctrl+F3 = TV only + AVR on + TV input
; Clamp Windows volume only if currently > MaxAllowedVol
^F3::
    ClampWindowsVolumeIfNeeded()

    Run, C:\Windows\System32\DisplaySwitch.exe /external
    Run, C:\Users\faste\OneDrive\Documents\AutoHotkey\.venv\Scripts\python.exe denon_ctrl.py 192.168.2.12 --on
    Run, C:\Users\faste\OneDrive\Documents\AutoHotkey\.venv\Scripts\python.exe denon_ctrl.py 192.168.2.12 --input tv
return

; Ctrl+F4 = Extend displays
^F4::
    Run, C:\Windows\System32\DisplaySwitch.exe /extend
return

; Ctrl+F5 = AVR Bluetooth input (with clamp-if-too-loud)
^F5::
    ClampWindowsVolumeIfNeeded()
    Run, C:\Users\faste\OneDrive\Documents\AutoHotkey\.venv\Scripts\python.exe denon_ctrl.py 192.168.2.12 --input bluetooth
return

; Ctrl+F6 = AVR TV Audio (with clamp-if-too-loud)
^F6::
    ClampWindowsVolumeIfNeeded()
    Run, C:\Users\faste\OneDrive\Documents\AutoHotkey\.venv\Scripts\python.exe denon_ctrl.py 192.168.2.12 --input tv
return

; Ctrl+F9 = Toggle AVR power (with clamp-if-too-loud)
^F9::
    ClampWindowsVolumeIfNeeded()
    Run, C:\Users\faste\OneDrive\Documents\AutoHotkey\.venv\Scripts\python.exe denon_ctrl.py 192.168.2.12 --toggle-power,, Hide
return

; Open Jellyfin app
^F10::
    Run, "C:\Program Files\Jellyfin\Jellyfin Media Player\JellyfinMediaPlayer.exe"
return

; Ctrl+Shift+Up/Down = adjust subwoofer level +/-1 dB
^+Up::
    Run, %PythonExe% "%DenonScript%" %DenonHost% --subwoofer-up,, Hide
    ShowLevelOverlay("Subwoofer +1 dB")
return

^+Down::
    Run, %PythonExe% "%DenonScript%" %DenonHost% --subwoofer-down,, Hide
    ShowLevelOverlay("Subwoofer -1 dB")
return


; Ctrl+F12 = show control legend
^F12::
    if (LegendVisible) {
        Gui, Legend:Destroy
        LegendVisible := false
    }

    LegendText =
    (LTrim
    Ctrl+F1   : Kill AutoHotKey
    Ctrl+F2   : PC monitor only, AVR off
    Ctrl+F3   : TV only, AVR on, input GAME (clamp loud vols)
    Ctrl+F4   : Extend displays
    Ctrl+F5   : AVR input Bluetooth (clamp if loud)
    Ctrl+F6   : AVR input TV Audio (clamp if loud)
    Ctrl+F9   : Toggle AVR power (clamp if loud)
    Ctrl+F10  : Open Jellyfin
    Ctrl+Shift+Up   : Subwoofer +1 dB
    Ctrl+Shift+Down : Subwoofer -1 dB
    )

    width := 800
    x := A_ScreenWidth - width - 20
    y := 20

    Gui, Legend:New, -Caption +ToolWindow +AlwaysOnTop +Border +LastFound
    Gui, Legend:Color, 202020
    Gui, Legend:Font, cFFFFFF s10, Segoe UI
    Gui, Legend:Add, Text, xm ym, %LegendText%
    Gui, Legend:Show, NoActivate x%x% y%y% w%width%
    Gui, Legend:+LastFound
    WinSet, Transparent, 128

    LegendVisible := true
    SetTimer, HideLegend, -5000
return


HideLegend:
    Gui, Legend:Destroy
    LegendVisible := false
return


; Quick toast for subwoofer adjustments
ShowLevelOverlay(msg) {
    Gui, Level:Destroy

    width := 240
    x := A_ScreenWidth - width - 20
    y := 20

    Gui, Level:New, -Caption +ToolWindow +AlwaysOnTop +Border +LastFound
    Gui, Level:Color, 202020
    Gui, Level:Font, cFFFFFF s10, Segoe UI
    Gui, Level:Add, Text, xm ym, %msg%
    Gui, Level:Show, NoActivate x%x% y%y% w%width%
    Gui, Level:+LastFound
    WinSet, Transparent, 128

    SetTimer, HideLevelOverlay, -2000
}

HideLevelOverlay:
    Gui, Level:Destroy
return


; End of File
