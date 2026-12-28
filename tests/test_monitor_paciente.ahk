#Requires AutoHotkey v2.0
#SingleInstance Off

; Black-box unit, state-machine & widget UI tests for MonitorPaciente.ahk v3.1
; Run via: AutoHotkey64.exe /ErrorStdOut tests\test_monitor_paciente.ahk

#Include ..\MonitorPaciente.ahk

global PassCount := 0
global FailCount := 0

Out(line) {
    FileAppend(line "`n", "*", "UTF-8")
}

AssertTrue(cond, label, details := "") {
    global PassCount, FailCount
    if (cond) {
        PassCount += 1
        Out("PASS: " label)
    } else {
        FailCount += 1
        Out("FAIL: " label (details != "" ? " [" details "]" : ""))
    }
}

AssertEq(actual, expected, label) {
    if (actual = expected) {
        AssertTrue(true, label)
    } else {
        AssertTrue(false, label, "expected='" expected "' actual='" actual "'")
    }
}

; ---------------------------------------------------------------------------
; 1. BuildDwmThumbnailProperties (45-byte packed struct)
; ---------------------------------------------------------------------------
TestBuildDwmThumbnailProperties() {
    dest := { left: 10, top: 20, right: 1930, bottom: 1100 }
    buf := BuildDwmThumbnailProperties(dest, true, 255, true)
    AssertEq(buf.Size, 45, "DWM struct size is 45 bytes")
    flags := NumGet(buf, 0, "UInt")
    AssertEq(flags & 0x1D, 0x1D, "DWM flags include RECTDESTINATION|OPACITY|VISIBLE|SOURCECLIENTAREAONLY")
    AssertEq(flags & 0x02, 0, "DWM flags omit RECTSOURCE when srcRect omitted")
    AssertEq(NumGet(buf, 4, "Int"), 10, "DWM rcDestination.left = 10")
    AssertEq(NumGet(buf, 8, "Int"), 20, "DWM rcDestination.top = 20")
    AssertEq(NumGet(buf, 12, "Int"), 1930, "DWM rcDestination.right = 1930")
    AssertEq(NumGet(buf, 16, "Int"), 1100, "DWM rcDestination.bottom = 1100")
    AssertEq(NumGet(buf, 36, "UChar"), 255, "DWM opacity UChar at offset 36 = 255")
    AssertEq(NumGet(buf, 37, "Int"), 1, "DWM fVisible Int at offset 37 = 1")
    AssertEq(NumGet(buf, 41, "Int"), 1, "DWM fSourceClientAreaOnly Int at offset 41 = 1")

    dest2 := { left: 0, top: 24, right: 320, bottom: 200 }
    src2 := { left: 5, top: 6, right: 805, bottom: 606 }
    buf2 := BuildDwmThumbnailProperties(dest2, false, 128, false, src2)
    AssertEq(buf2.Size, 45, "DWM struct with srcRect size is 45 bytes")
    AssertEq(NumGet(buf2, 0, "UInt") & 0x1F, 0x1F, "DWM flags include RECTSOURCE when srcRect provided")
    AssertEq(NumGet(buf2, 20, "Int"), 5, "DWM rcSource.left = 5")
    AssertEq(NumGet(buf2, 24, "Int"), 6, "DWM rcSource.top = 6")
    AssertEq(NumGet(buf2, 28, "Int"), 805, "DWM rcSource.right = 805")
    AssertEq(NumGet(buf2, 32, "Int"), 606, "DWM rcSource.bottom = 606")
    AssertEq(NumGet(buf2, 36, "UChar"), 128, "DWM opacity = 128")
    AssertEq(NumGet(buf2, 37, "Int"), 0, "DWM fVisible = 0")
    AssertEq(NumGet(buf2, 41, "Int"), 0, "DWM fSourceClientAreaOnly = 0")
}

; ---------------------------------------------------------------------------
; 2. ComputeAspectFitRect
; ---------------------------------------------------------------------------
TestComputeAspectFitRect() {
    r16_9 := ComputeAspectFitRect(1920, 1080, 1280, 720)
    AssertEq(r16_9.left, 0, "16:9 in 1920x1080 left")
    AssertEq(r16_9.top, 0, "16:9 in 1920x1080 top")
    AssertEq(r16_9.right, 1920, "16:9 in 1920x1080 right")
    AssertEq(r16_9.bottom, 1080, "16:9 in 1920x1080 bottom")

    r4_3 := ComputeAspectFitRect(1920, 1080, 1024, 768)
    AssertEq(r4_3.top, 0, "4:3 in 1920x1080 pillarbox top = 0")
    AssertEq(r4_3.bottom, 1080, "4:3 in 1920x1080 pillarbox bottom = 1080")
    AssertTrue(Abs(r4_3.left - 240) <= 1 && Abs(r4_3.right - 1680) <= 1, "4:3 in 1920x1080 pillarbox centered 240..1680", "got " r4_3.left ".." r4_3.right)

    rPort := ComputeAspectFitRect(1080, 1920, 1920, 1080)
    AssertEq(rPort.left, 0, "16:9 in 1080x1920 letterbox left = 0")
    AssertEq(rPort.right, 1080, "16:9 in 1080x1920 letterbox right = 1080")
    fitH := rPort.bottom - rPort.top
    AssertTrue(Abs(fitH - 608) <= 1, "16:9 in 1080x1920 letterbox height ~608", "got " fitH)
    AssertTrue(Abs((rPort.top + rPort.bottom) - 1920) <= 1, "16:9 in 1080x1920 letterbox vertically centered")

    rZeroW := ComputeAspectFitRect(1920, 1080, 0, 720)
    AssertEq(rZeroW.left, 0, "srcW=0 fallback left=0")
    AssertEq(rZeroW.top, 0, "srcW=0 fallback top=0")
    AssertEq(rZeroW.right, 1920, "srcW=0 fallback right=1920")
    AssertEq(rZeroW.bottom, 1080, "srcW=0 fallback bottom=1080")

    rZeroH := ComputeAspectFitRect(1920, 1080, 1280, 0)
    AssertEq(rZeroH.right, 1920, "srcH=0 fallback right=1920")
    AssertEq(rZeroH.bottom, 1080, "srcH=0 fallback bottom=1080")
}

; ---------------------------------------------------------------------------
; 3. ResolvePatientMonitor (BUG-02: no primary hijack + 3+ monitors)
; ---------------------------------------------------------------------------
TestResolvePatientMonitor() {
    AssertEq(ResolvePatientMonitor(1, 1), 0, "count=1 returns 0 (never primary)")
    AssertEq(ResolvePatientMonitor(1, 1, 1, "\\.\DISPLAY1", ["\\.\DISPLAY1"]), 0, "count=1 with preferred primary still returns 0")
    AssertEq(ResolvePatientMonitor(0, 1), 0, "count=0 returns 0")

    AssertEq(ResolvePatientMonitor(2, 1), 2, "count=2 primary=1 returns 2")
    AssertEq(ResolvePatientMonitor(2, 2), 1, "count=2 primary=2 returns 1")
    AssertEq(ResolvePatientMonitor(2, 1, 1), 2, "count=2 ignores preferredIdx==primary")

    names := ["\\.\DISPLAY1", "\\.\DISPLAY2", "\\.\DISPLAY3"]
    AssertEq(ResolvePatientMonitor(3, 1, 2, "\\.\DISPLAY3", names), 3, "count=3+ matches preferredName non-primary first")
    AssertEq(ResolvePatientMonitor(3, 1, 3, "\\.\DISPLAY1", names), 3, "count=3+ never selects primary even if preferredName matches primary")
    AssertEq(ResolvePatientMonitor(3, 1, 3, "\\.\DISPLAY9", names), 3, "count=3+ falls back to valid preferredIdx != primary when name missing")
    AssertEq(ResolvePatientMonitor(3, 1, 1, "\\.\DISPLAY9", names), 2, "count=3+ falls back to first non-primary when both prefs invalid/primary")
    AssertEq(ResolvePatientMonitor(3, 2, 0, "", names), 1, "count=3+ primary=2 falls back to first non-primary (1)")
}

; ---------------------------------------------------------------------------
; 4. IsBrowserProcess (BUG-04: safe F11)
; ---------------------------------------------------------------------------
TestIsBrowserProcess() {
    for proc in ["chrome.exe", "msedge.exe", "firefox.exe", "brave.exe", "opera.exe", "vivaldi.exe", "CHROME.EXE", "MsEdge.exe"] {
        AssertTrue(IsBrowserProcess(proc), "IsBrowserProcess true for " proc)
    }
    for proc in ["AcroRd32.exe", "notepad.exe", "vlc.exe", "mpv.exe", "denvia_desktop.exe", ""] {
        AssertTrue(!IsBrowserProcess(proc), "IsBrowserProcess false for " (proc = "" ? "<empty>" : proc))
    }
}

; ---------------------------------------------------------------------------
; 5. IsSelectableWindow (R3: popup/dialog/shell filtering)
; ---------------------------------------------------------------------------
TestIsSelectableWindow() {
    WS_VISIBLE := 0x10000000
    WS_CHILD := 0x40000000
    WS_EX_TOOLWINDOW := 0x00000080
    normalStyle := WS_VISIBLE | 0x04CF0000
    normalEx := 0x00000100
    own := [500, 501, 502, 503, 504]

    AssertTrue(IsSelectableWindow(1001, own, "Denvia - Contrato", "chrome.exe", "Chrome_WidgetWin_1", normalStyle, normalEx, 0), "Accepts normal Chrome window")
    AssertTrue(IsSelectableWindow(1002, own, "Contrato.pdf - Adobe Acrobat", "AcroRd32.exe", "AcrobatSDIWindow", normalStyle, normalEx, 0), "Accepts normal PDF reader window")

    AssertTrue(!IsSelectableWindow(0, own, "Title", "chrome.exe", "Chrome_WidgetWin_1", normalStyle, normalEx, 0), "Rejects hwnd=0")
    AssertTrue(!IsSelectableWindow(502, own, "Tela no Paciente", "notepad.exe", "AutoHotkeyGUI", normalStyle, normalEx, 0), "Rejects own ActiveBadge HWND")

    for badProc in ["vlc.exe", "VLC.EXE", "mpv.exe", "AutoHotkey64.exe", "AutoHotkey32.exe"] {
        AssertTrue(!IsSelectableWindow(2001, own, "Player", badProc, "Qt672QWindowIcon", normalStyle, normalEx, 0), "Rejects process " badProc)
    }

    for badClass in ["Shell_TrayWnd", "Shell_SecondaryTrayWnd", "Progman", "WorkerW", "NotifyIconOverflowWindow", "Windows.UI.Core.CoreWindow", "XamlExplorerHostIslandWindow", "MultitaskingViewFrame", "TaskListThumbnailWnd", "#32770", "#32768"] {
        AssertTrue(!IsSelectableWindow(2002, own, "System", "explorer.exe", badClass, normalStyle, normalEx, 0), "Rejects class " badClass)
    }

    AssertTrue(!IsSelectableWindow(2003, own, "Popup", "chrome.exe", "Chrome_WidgetWin_1", normalStyle, normalEx, 1001), "Rejects owned popup (ownerHwnd != 0)")
    AssertTrue(!IsSelectableWindow(2004, own, "Child", "chrome.exe", "Chrome_WidgetWin_1", normalStyle | WS_CHILD, normalEx, 0), "Rejects WS_CHILD")
    AssertTrue(!IsSelectableWindow(2005, own, "Tool", "chrome.exe", "Chrome_WidgetWin_1", normalStyle, normalEx | WS_EX_TOOLWINDOW, 0), "Rejects WS_EX_TOOLWINDOW")
    AssertTrue(!IsSelectableWindow(2006, own, "Hidden", "chrome.exe", "Chrome_WidgetWin_1", normalStyle & ~WS_VISIBLE, normalEx, 0), "Rejects invisible (!WS_VISIBLE)")
    AssertTrue(!IsSelectableWindow(2007, own, "", "chrome.exe", "Chrome_WidgetWin_1", normalStyle, normalEx, 0), "Rejects empty title")
    AssertTrue(!IsSelectableWindow(2008, own, "   ", "chrome.exe", "Chrome_WidgetWin_1", normalStyle, normalEx, 0), "Rejects whitespace title")
}

; ---------------------------------------------------------------------------
; 6. Silent Idle Return & Active Red Badge States
; ---------------------------------------------------------------------------
IsGuiVisible(guiObj) {
    return (IsObject(guiObj) && WinExist(guiObj.Hwnd) && ((WinGetStyle(guiObj.Hwnd) & 0x10000000) != 0))
}

TestIdleReturnAndFloatingWidget() {
    global CurrentMode, MenuExpanded, Panel, MiniPanel, ActiveBadge, ActiveReturnBtn, MainButton

    AssertTrue(!EvaluateIdleReturn("pronto", 9999999, 15), "IdleReturn false in pronto")
    AssertTrue(!EvaluateIdleReturn("video", 9999999, 15), "IdleReturn false in video")
    AssertTrue(!EvaluateIdleReturn("espelhar", 9999999, 0), "IdleReturn false when timeoutMinutes=0")
    AssertTrue(!EvaluateIdleReturn("espelhar", 899999, 15), "IdleReturn false before 15 min idle")
    AssertTrue(EvaluateIdleReturn("espelhar", 900000, 15), "IdleReturn true at 15 min full idle in espelhar")
    AssertTrue(EvaluateIdleReturn("assinar", 950000, 15), "IdleReturn true past 15 min full idle in assinar")

    AssertEq(ActiveBadgeLabelForMode("espelhar"), "■ TELA NO PACIENTE • VOLTAR", "Red badge label for espelhar")
    AssertEq(ActiveBadgeLabelForMode("assinar"), "■ ASSINANDO • VOLTAR", "Red badge label for assinar")

    CreatePanel()
    try {
        ; Default startup state: discreet MiniPanel visible, Panel & ActiveBadge hidden
        AssertTrue(IsGuiVisible(MiniPanel), "Default state shows discreet MiniPanel pill")
        AssertTrue(!IsGuiVisible(Panel), "Default state keeps floating Panel menu hidden")
        AssertTrue(!IsGuiVisible(ActiveBadge), "Default state keeps red ActiveBadge hidden")

        ; Clicking pill opens concise floating menu
        OpenFloatingMenu()
        AssertTrue(IsGuiVisible(Panel), "OpenFloatingMenu shows floating Panel")
        AssertTrue(!IsGuiVisible(MiniPanel), "OpenFloatingMenu hides MiniPanel")

        ; Activating mirror exception collapses menu and displays vivid red ActiveBadge
        CurrentMode := "espelhar"
        MenuExpanded := false
        UpdateMainButton()
        AssertTrue(IsGuiVisible(ActiveBadge), "Active espelhar mode shows red ActiveBadge")
        AssertTrue(!IsGuiVisible(Panel), "Active espelhar mode collapses Panel")
        AssertTrue(!IsGuiVisible(MiniPanel), "Active espelhar mode hides MiniPanel")
        AssertEq(ActiveReturnBtn.Value, "■ TELA NO PACIENTE • VOLTAR", "ActiveReturnBtn shows mirror label")
        AssertEq(MainButton.Text, "VOLTAR AO NORMAL", "MainButton switches to VOLTAR AO NORMAL while active")

        ; Sign mode updates red badge label
        CurrentMode := "assinar"
        UpdateMainButton()
        AssertEq(ActiveReturnBtn.Value, "■ ASSINANDO • VOLTAR", "ActiveReturnBtn shows sign label")

        ; Returning to natural video state restores discreet MiniPanel pill
        CurrentMode := "video"
        MenuExpanded := false
        UpdateMainButton()
        AssertTrue(IsGuiVisible(MiniPanel), "Returning to video restores discreet MiniPanel pill")
        AssertTrue(!IsGuiVisible(ActiveBadge), "Returning to video hides red ActiveBadge")
        AssertEq(MainButton.Text, "ESPELHAR TELA", "MainButton resets to ESPELHAR TELA in video state")

        ; Regression test: expand & collapse preserves exact MiniPanel position (default, dragged near edge, dragged center, dragged top-left)
        WinGetPos(&mx0, &my0, , , MiniPanel.Hwnd)
        OpenFloatingMenu()
        CloseFloatingMenu()
        WinGetPos(&mx1, &my1, , , MiniPanel.Hwnd)
        AssertEq(mx1, mx0, "Default MiniPanel X preserved after expand/collapse")
        AssertEq(my1, my0, "Default MiniPanel Y preserved after expand/collapse")

        ; Drag MiniPanel 15px left near bottom-right corner (where Panel clamps on expand)
        dragX := Max(20, mx0 - 15)
        dragY := my0
        WinMove(dragX, dragY, , , MiniPanel.Hwnd)
        OpenFloatingMenu()
        CloseFloatingMenu()
        WinGetPos(&mx2, &my2, , , MiniPanel.Hwnd)
        AssertEq(mx2, dragX, "Dragged MiniPanel X preserved after clamped Panel expand/collapse")
        AssertEq(my2, dragY, "Dragged MiniPanel Y preserved after clamped Panel expand/collapse")

        ; Drag MiniPanel to top-left corner (24, 24) and expand/collapse
        WinMove(24, 24, , , MiniPanel.Hwnd)
        OpenFloatingMenu()
        CloseFloatingMenu()
        WinGetPos(&mx3, &my3, , , MiniPanel.Hwnd)
        AssertEq(mx3, 24, "Top-left MiniPanel X=24 preserved after expand/collapse")
        AssertEq(my3, 24, "Top-left MiniPanel Y=24 preserved after expand/collapse")

        ; Transition MiniPanel -> espelhar (ActiveBadge) -> video (MiniPanel) also preserves exact MiniPanel coordinates
        CurrentMode := "espelhar"
        UpdateMainButton()
        CurrentMode := "video"
        UpdateMainButton()
        WinGetPos(&mx4, &my4, , , MiniPanel.Hwnd)
        AssertEq(mx4, 24, "MiniPanel X preserved across ActiveBadge transition")
        AssertEq(my4, 24, "MiniPanel Y preserved across ActiveBadge transition")
    } finally {
        global WidgetCustomPos, LastShownGuiPos
        WidgetCustomPos := false
        LastShownGuiPos := Map()
        for g in [Panel, MiniPanel, ActiveBadge] {
            if IsObject(g)
                try g.Destroy()
        }
        Panel := "", MiniPanel := "", ActiveBadge := ""
    }
}

; ---------------------------------------------------------------------------
; 7. ResolveAutoStartTarget & EnsureStateDir (BUG-09)
; ---------------------------------------------------------------------------
TestAutoStartAndStateDir() {
    tmpRoot := A_Temp "\mp_unit_test_" A_TickCount
    installDir := tmpRoot "\App"
    installScript := installDir "\MonitorPaciente.ahk"
    downloadsScript := "C:\Users\TI\Downloads\MonitorPaciente.ahk"
    startupDir := tmpRoot "\Startup"

    try {
        missingRes := ResolveAutoStartTarget(downloadsScript, installScript, startupDir)
        AssertEq(missingRes.targetScript, "", "ResolveAutoStartTarget refuses transient Downloads path when install missing")

        DirCreate(installDir)
        FileAppend("; dummy`n", installScript, "UTF-8")
        okRes := ResolveAutoStartTarget(downloadsScript, installScript, startupDir)
        AssertEq(okRes.targetScript, installScript, "ResolveAutoStartTarget targets installed script even when launched from Downloads")
        AssertEq(okRes.workingDir, installDir, "ResolveAutoStartTarget sets workingDir to installDir")
        AssertEq(okRes.shortcutPath, startupDir "\MonitorPaciente.lnk", "ResolveAutoStartTarget sets shortcutPath inside startupDir")

        directRes := ResolveAutoStartTarget(installScript, installScript, startupDir)
        AssertEq(directRes.targetScript, installScript, "ResolveAutoStartTarget targets installScript when run from install path")

        statePath := tmpRoot "\StateSub\nested\estado.ini"
        createdDir := EnsureStateDir(statePath)
        AssertTrue(DirExist(createdDir) != "", "EnsureStateDir creates missing directory")
        AssertEq(createdDir, tmpRoot "\StateSub\nested", "EnsureStateDir returns parent dir")
    } finally {
        try DirDelete(tmpRoot, true)
    }
}

TestBuildDwmThumbnailProperties()
TestComputeAspectFitRect()
TestResolvePatientMonitor()
TestIsBrowserProcess()
TestIsSelectableWindow()
TestIdleReturnAndFloatingWidget()
TestAutoStartAndStateDir()

Out("SUMMARY: pass=" PassCount " fail=" FailCount)
ExitApp(FailCount > 0 ? 1 : 0)
