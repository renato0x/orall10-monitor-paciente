#Requires AutoHotkey v2.0
#SingleInstance Off

; Black-box acceptance, regression & UI tests for MonitorPaciente.ahk v4.0
; Run via: AutoHotkey64.exe /ErrorStdOut tests\test_monitor_paciente.ahk

#Include ..\MonitorPaciente.ahk

global PassCount := 0
global FailCount := 0

Out(line) {
    static hOut := DllCall("kernel32\GetStdHandle", "Int", -11, "Ptr")
    if (hOut && hOut != -1) {
        bytes := StrPut(line "`n", "UTF-8") - 1
        buf := Buffer(bytes)
        StrPut(line "`n", buf, bytes, "UTF-8")
        DllCall("kernel32\WriteFile", "Ptr", hOut, "Ptr", buf, "UInt", bytes, "UInt*", 0, "Ptr", 0)
    } else {
        FileAppend(line "`n", "*", "UTF-8")
    }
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

AssertNear(actual, expected, tol, label) {
    if (Abs(actual - expected) <= tol) {
        AssertTrue(true, label)
    } else {
        AssertTrue(false, label, "expected=" expected "±" tol " actual=" actual)
    }
}

IsGuiVisible(guiObj) {
    return (IsObject(guiObj) && DllCall("user32\IsWindowVisible", "Ptr", guiObj.Hwnd) != 0)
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
; 3. R1 Geometry & Cursor Mapping (16:9 Adaptation, Crop, Region, Cursor)
; ---------------------------------------------------------------------------
TestR1GeometryAndCursor() {
    ; ComputeAdaptedWindowRect: 1280x1024 work area with chrome (16, 39) -> 16:9 client
    r1 := ComputeAdaptedWindowRect(0, 0, 1280, 1024, 1920, 1080, 16, 39)
    AssertEq(r1.clientW, 1264, "Adapted 1280x1024 clientW = 1264")
    AssertEq(r1.clientH, 711, "Adapted 1280x1024 clientH = 711")
    AssertNear(r1.clientW / r1.clientH, 16 / 9, 0.01, "Adapted 1280x1024 client aspect = 16:9")
    AssertTrue(r1.x >= 0 && r1.y >= 0 && r1.x + r1.w <= 1280 && r1.y + r1.h <= 1024, "Adapted 1280x1024 bounded in work area")

    ; ComputeAdaptedWindowRect: 1366x728 work area (taskbar subtracted) with chrome (16, 39)
    r2 := ComputeAdaptedWindowRect(0, 0, 1366, 728, 1920, 1080, 16, 39)
    AssertEq(r2.clientH, 689, "Adapted 1366x728 height-limited clientH = 689")
    AssertNear(r2.clientW / r2.clientH, 16 / 9, 0.01, "Adapted 1366x728 client aspect = 16:9")
    AssertTrue(r2.x >= 0 && r2.y >= 0 && r2.x + r2.w <= 1366 && r2.y + r2.h <= 728, "Adapted 1366x728 bounded in work area")

    ; ComputeAdaptedWindowRect: offset work area + zero dest fallback
    r3 := ComputeAdaptedWindowRect(100, 40, 1380, 1020, 0, 0, 16, 39)
    AssertNear(r3.clientW / r3.clientH, 16 / 9, 0.01, "Adapted zero dest falls back to 16:9")
    AssertTrue(r3.x >= 100 && r3.y >= 40 && r3.x + r3.w <= 1380 && r3.y + r3.h <= 1020, "Adapted offset work area stays bounded")

    ; ComputeAspectCropRect: 4:3 (1024x768) -> 16:9 (1024x576 centered)
    c43 := ComputeAspectCropRect(1024, 768, 1920, 1080)
    AssertEq(c43.left, 0, "Crop 4:3->16:9 left = 0")
    AssertEq(c43.right, 1024, "Crop 4:3->16:9 right = 1024")
    AssertEq(c43.top, 96, "Crop 4:3->16:9 top = 96")
    AssertEq(c43.bottom, 672, "Crop 4:3->16:9 bottom = 672")

    ; ComputeAspectCropRect: portrait (1080x1920) -> 16:9 (1080x608 centered)
    cPort := ComputeAspectCropRect(1080, 1920, 1920, 1080)
    AssertEq(cPort.left, 0, "Crop portrait->16:9 left = 0")
    AssertEq(cPort.right, 1080, "Crop portrait->16:9 right = 1080")
    AssertNear(cPort.bottom - cPort.top, 608, 1, "Crop portrait->16:9 height ~608")
    AssertNear((cPort.top + cPort.bottom), 1920, 1, "Crop portrait->16:9 vertically centered")

    ; ComputeAspectCropRect: ultrawide & degenerate 0 fallback
    cWide := ComputeAspectCropRect(2560, 1080, 1920, 1080)
    AssertEq(cWide.left, 320, "Crop 2560x1080->16:9 left = 320")
    AssertEq(cWide.right, 2240, "Crop 2560x1080->16:9 right = 2240")
    cDeg := ComputeAspectCropRect(1024, 768, 0, 0)
    AssertEq(cDeg.left, 0, "Crop degenerate dest=0 left = 0")
    AssertEq(cDeg.right, 1024, "Crop degenerate dest=0 right = 1024")
    AssertEq(cDeg.bottom, 768, "Crop degenerate dest=0 bottom = 768")

    ; ComputeRegionSelectionRect: drag normalization, Shift 16:9 snap, monitor clamp
    regFwd := ComputeRegionSelectionRect(100, 120, 500, 420, 0, 0, 1920, 1080, false)
    AssertTrue(regFwd.x = 100 && regFwd.y = 120 && regFwd.w = 400 && regFwd.h = 300, "Region forward drag")

    regRev := ComputeRegionSelectionRect(500, 420, 100, 120, 0, 0, 1920, 1080, false)
    AssertTrue(regRev.x = 100 && regRev.y = 120 && regRev.w = 400 && regRev.h = 300, "Region reverse drag normalized")

    regClamp := ComputeRegionSelectionRect(-50, -20, 2500, 1400, 0, 0, 1920, 1080, false)
    AssertTrue(regClamp.x = 0 && regClamp.y = 0 && regClamp.w = 1920 && regClamp.h = 1080, "Region clamped to monitor bounds")

    regSnap := ComputeRegionSelectionRect(100, 100, 500, 200, 0, 0, 1920, 1080, true, 16 / 9)
    AssertEq(regSnap.w, 400, "Region Shift snap width = 400")
    AssertEq(regSnap.h, 225, "Region Shift snap height = 225")
    AssertNear(regSnap.w / regSnap.h, 16 / 9, 0.01, "Region Shift snap aspect = 16:9")

    regSnapClamp := ComputeRegionSelectionRect(500, 400, 10, 50, 0, 0, 1920, 1080, true, 16 / 9)
    AssertTrue(regSnapClamp.x >= 0 && regSnapClamp.y >= 0 && regSnapClamp.w <= 500, "Region reverse Shift snap clamped inside monitor left")
    AssertNear(regSnapClamp.w / regSnapClamp.h, 16 / 9, 0.02, "Region reverse Shift snap preserves 16:9 after clamp")

    ; MapPointToRect: exact normalized mapping, exclusive right/bottom, out-of-bounds, degenerate
    src := {left: 100, top: 200, right: 1100, bottom: 700}
    dst := {left: 1920, top: 0, right: 3840, bottom: 1080}
    m0 := MapPointToRect(100, 200, src, dst)
    AssertTrue(m0.visible && m0.x = 1920 && m0.y = 0, "MapPointToRect top-left inclusive")
    mMid := MapPointToRect(600, 450, src, dst)
    AssertTrue(mMid.visible && mMid.x = 2880 && mMid.y = 540, "MapPointToRect exact center")
    AssertTrue(!MapPointToRect(1100, 450, src, dst).visible, "MapPointToRect right edge exclusive -> visible=false")
    AssertTrue(!MapPointToRect(600, 700, src, dst).visible, "MapPointToRect bottom edge exclusive -> visible=false")
    AssertTrue(!MapPointToRect(99, 200, src, dst).visible, "MapPointToRect outside left -> visible=false")
    AssertTrue(!MapPointToRect(600, 199, src, dst).visible, "MapPointToRect outside top -> visible=false")
    AssertTrue(!MapPointToRect(100, 200, {left: 10, top: 10, right: 10, bottom: 100}, dst).visible, "MapPointToRect degenerate src -> visible=false")
    AssertTrue(!MapPointToRect(600, 450, src, {left: 0, top: 0, right: 0, bottom: 100}).visible, "MapPointToRect degenerate dest -> visible=false")
}

; ---------------------------------------------------------------------------
; 4. ResolvePatientMonitor (BUG-02: no primary hijack + 3+ monitors)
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
; 5. IsBrowserProcess & IsSelectableWindow (R3/R4)
; ---------------------------------------------------------------------------
TestWindowFilters() {
    for proc in ["chrome.exe", "msedge.exe", "firefox.exe", "brave.exe", "opera.exe", "vivaldi.exe", "CHROME.EXE", "MsEdge.exe"] {
        AssertTrue(IsBrowserProcess(proc), "IsBrowserProcess true for " proc)
    }
    for proc in ["AcroRd32.exe", "notepad.exe", "vlc.exe", "mpv.exe", "denvia_desktop.exe", ""] {
        AssertTrue(!IsBrowserProcess(proc), "IsBrowserProcess false for " (proc = "" ? "<empty>" : proc))
    }

    WS_VISIBLE := 0x10000000
    WS_CHILD := 0x40000000
    WS_EX_TOOLWINDOW := 0x00000080
    normalStyle := WS_VISIBLE | 0x04CF0000
    normalEx := 0x00000100
    own := [500, 501, 502, 503, 504]

    AssertTrue(IsSelectableWindow(1001, own, "Denvia - Contrato", "chrome.exe", "Chrome_WidgetWin_1", normalStyle, normalEx, 0), "Accepts normal Chrome window")
    AssertTrue(IsSelectableWindow(1002, own, "Contrato.pdf - Adobe Acrobat", "AcroRd32.exe", "AcrobatSDIWindow", normalStyle, normalEx, 0), "Accepts normal PDF reader window")
    AssertTrue(!IsSelectableWindow(0, own, "Title", "chrome.exe", "Chrome_WidgetWin_1", normalStyle, normalEx, 0), "Rejects hwnd=0")
    AssertTrue(!IsSelectableWindow(502, own, "Tela do Paciente", "notepad.exe", "AutoHotkeyGUI", normalStyle, normalEx, 0), "Rejects own GUI HWND")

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
; 6. R2 Player Selection, Crash-Dialog Exclusion & >=5 Cycle Stability
; ---------------------------------------------------------------------------
TestR2PlayerAndCrashExclusion() {
    global CurrentMode, PlayerEngine, PlayerGui, Wmp, WmpAvailable, VideosPausedByPanel
    global Panel, MiniPanel, MainButton, MiniLabel, StateFile, WidgetCustomPos, LastShownGuiPos
    global LastChipKey, LastPreviewKey, PreviewSrcHwnd, HoveredBtnHwnd, UiButtons

    WS_VISIBLE := 0x10000000
    WS_CHILD := 0x40000000
    WS_POPUP := 0x80000000
    WS_MAXIMIZEBOX := 0x00010000
    validStyle := WS_VISIBLE | 0x00CF0000
    popupNoMax := WS_VISIBLE | WS_POPUP
    popupWithMax := WS_VISIBLE | WS_POPUP | WS_MAXIMIZEBOX

    ; IsValidPlayerWindow rejections
    AssertTrue(!IsValidPlayerWindow(0, "vlc.exe", "Qt672QWindowIcon", "VLC media player", validStyle), "IsValidPlayerWindow rejects hwnd=0")
    AssertTrue(!IsValidPlayerWindow(101, "vlc.exe", "Qt672QWindowIcon", "VLC crash reporting", validStyle), "IsValidPlayerWindow rejects 'VLC crash reporting'")
    AssertTrue(!IsValidPlayerWindow(102, "vlc.exe", "Qt672QWindowIcon", "Ooops: VLC media player just crashed", validStyle), "IsValidPlayerWindow rejects 'Ooops: VLC media player just crashed'")
    AssertTrue(!IsValidPlayerWindow(103, "vlc.exe", "#32770", "Erro", validStyle), "IsValidPlayerWindow rejects #32770 dialog")
    AssertTrue(!IsValidPlayerWindow(104, "vlc.exe", "Qt672QWindowIcon", "VLC", validStyle & ~WS_VISIBLE), "IsValidPlayerWindow rejects invisible window")
    AssertTrue(!IsValidPlayerWindow(105, "vlc.exe", "Qt672QWindowIcon", "VLC", validStyle | WS_CHILD), "IsValidPlayerWindow rejects WS_CHILD")
    AssertTrue(!IsValidPlayerWindow(106, "vlc.exe", "Qt672QWindowIcon", "Dialogo VLC", popupNoMax), "IsValidPlayerWindow rejects non-maximizable vlc.exe popup")
    AssertTrue(!IsValidPlayerWindow(107, "mpv.exe", "mpv", "Popup mpv", popupNoMax), "IsValidPlayerWindow rejects non-maximizable mpv.exe popup")

    ; IsValidPlayerWindow acceptances (including filenames with 'error' or 'crash')
    AssertTrue(IsValidPlayerWindow(201, "vlc.exe", "Qt672QWindowIcon", "video_institucional.mp4 - VLC media player", validStyle), "IsValidPlayerWindow accepts normal VLC window")
    AssertTrue(IsValidPlayerWindow(202, "mpv.exe", "mpv", "error_check.mp4 - mpv", validStyle), "IsValidPlayerWindow accepts mpv playing error_check.mp4")
    AssertTrue(IsValidPlayerWindow(203, "vlc.exe", "Qt672QWindowIcon", "crash_course.mp4 - VLC media player", validStyle), "IsValidPlayerWindow accepts VLC playing crash_course.mp4")
    AssertTrue(IsValidPlayerWindow(204, "mpv.exe", "mpv", "mpv", popupWithMax), "IsValidPlayerWindow accepts maximizable mpv borderless window")

    ; SelectPlayerEngine: 4-arg legacy signature & 5-arg truth table
    AssertEq(SelectPlayerEngine(true, false, true, "auto"), "nativo", "SelectPlayerEngine 4-arg auto picks nativo")
    AssertEq(SelectPlayerEngine(true, true, true, "vlc"), "vlc", "SelectPlayerEngine 4-arg explicit vlc")
    AssertEq(SelectPlayerEngine(true, true, true, false, "auto"), "nativo", "SelectPlayerEngine auto prefers nativo over mpv/vlc")
    AssertEq(SelectPlayerEngine(true, true, true, true, "auto"), "mpv", "SelectPlayerEngine auto picks mpv for incompatible ext (.mkv/.webm)")
    AssertEq(SelectPlayerEngine(true, false, true, true, "auto"), "nativo", "SelectPlayerEngine auto falls back to nativo when incompatible ext without mpv")
    AssertEq(SelectPlayerEngine(false, true, true, false, "auto"), "mpv", "SelectPlayerEngine auto falls back to mpv when !hasWmp")
    AssertEq(SelectPlayerEngine(false, false, true, false, "auto"), "", "SelectPlayerEngine auto returns '' when only vlc exists (never auto-launches vlc)")
    AssertEq(SelectPlayerEngine(false, false, false, false, "auto"), "", "SelectPlayerEngine auto returns '' when no player exists")
    AssertEq(SelectPlayerEngine(true, true, true, false, "nativo"), "nativo", "SelectPlayerEngine explicit nativo")
    AssertEq(SelectPlayerEngine(false, true, true, false, "nativo"), "mpv", "SelectPlayerEngine explicit nativo falls back to mpv")
    AssertEq(SelectPlayerEngine(true, true, true, false, "mpv"), "mpv", "SelectPlayerEngine explicit mpv")
    AssertEq(SelectPlayerEngine(true, false, true, false, "mpv"), "nativo", "SelectPlayerEngine explicit mpv falls back to nativo")
    AssertEq(SelectPlayerEngine(true, true, true, false, "vlc"), "vlc", "SelectPlayerEngine explicit vlc")
    AssertEq(SelectPlayerEngine(true, true, false, false, "vlc"), "nativo", "SelectPlayerEngine explicit vlc falls back to nativo when !hasVlc")

    ; WMPlayer.OCX native player & >= 5 consecutive play/pause/hide/show mode cycles
    origStateFile := StateFile
    tmpDir := A_Temp "\mp_r2_test_" A_TickCount
    DirCreate(tmpDir)
    StateFile := tmpDir "\estado.ini"
    try {
        CreatePanel()
        hasWmp := EnsureNativePlayer()
        AssertTrue(hasWmp, "EnsureNativePlayer succeeds with WMPlayer.OCX")
        if (hasWmp) {
            AssertTrue(IsObject(PlayerGui) && IsObject(Wmp), "EnsureNativePlayer initializes PlayerGui and Wmp COM")
            AssertEq(WmpAvailable, 1, "WmpAvailable = 1 after EnsureNativePlayer")
            AssertTrue(!Wmp.settings.enableErrorDialogs, "Wmp.settings.enableErrorDialogs is false")
            AssertEq(Wmp.uiMode, "none", "Wmp.uiMode is 'none'")
            AssertTrue(!WmpCtrl.Enabled, "WmpCtrl.Enabled is false (touch/click shielded)")

            PlayerEngine := "nativo"
            comErrors := 0
            Loop 6 {
                cycle := A_Index
                try {
                    ; video
                    PlayerGui.Show("x-32000 y-32000 w320 h180 NoActivate")
                    Wmp.controls.play()
                    CurrentMode := "video"
                    UpdateUi()
                    AssertTrue(IsGuiVisible(PlayerGui), "Cycle " cycle " video: PlayerGui visible")

                    ; video -> espelhar
                    PausePlayerForMode()
                    CurrentMode := "espelhar"
                    UpdateUi()
                    AssertTrue(!IsGuiVisible(PlayerGui), "Cycle " cycle " espelhar: PlayerGui hidden")
                    AssertTrue(VideosPausedByPanel, "Cycle " cycle " espelhar: VideosPausedByPanel true")
                    AssertEq(MainButton.Value, "Encerrar e voltar aos vídeos", "Cycle " cycle " espelhar: MainButton shows return")

                    ; espelhar -> video
                    PlayerGui.Show("x-32000 y-32000 w320 h180 NoActivate")
                    Wmp.controls.play()
                    VideosPausedByPanel := false
                    CurrentMode := "video"
                    UpdateUi()
                    AssertTrue(IsGuiVisible(PlayerGui), "Cycle " cycle " return to video: PlayerGui restored")

                    ; video -> assinar
                    PausePlayerForMode()
                    CurrentMode := "assinar"
                    UpdateUi()
                    AssertTrue(!IsGuiVisible(PlayerGui), "Cycle " cycle " assinar: PlayerGui hidden")
                    AssertEq(MiniLabel.Value, "Assinatura · Sair", "Cycle " cycle " assinar: MiniLabel shows Assinatura · Sair")

                    ; assinar -> video
                    PlayerGui.Show("x-32000 y-32000 w320 h180 NoActivate")
                    Wmp.controls.play()
                    VideosPausedByPanel := false
                    CurrentMode := "video"
                    UpdateUi()
                    AssertTrue(IsGuiVisible(PlayerGui), "Cycle " cycle " return from assinar: PlayerGui restored")
                } catch as err {
                    comErrors += 1
                    Out("COM ERROR in cycle " cycle ": " err.Message)
                }
            }
            AssertEq(comErrors, 0, "Zero COM errors across 6 consecutive video<->espelhar<->assinar cycles")
        }
    } finally {
        DestroyNativePlayer()
        PlayerEngine := ""
        CurrentMode := "pronto"
        VideosPausedByPanel := false
        WidgetCustomPos := false
        LastShownGuiPos := Map()
        LastChipKey := ""
        LastPreviewKey := ""
        PreviewSrcHwnd := 0
        HoveredBtnHwnd := 0
        UiButtons := Map()
        for g in [Panel, MiniPanel] {
            if IsObject(g)
                try g.Destroy()
        }
        Panel := "", MiniPanel := ""
        StateFile := origStateFile
        try DirDelete(tmpDir, true)
    }
}

; ---------------------------------------------------------------------------
; 7. R3 Operator Panel Redesign, Clamping & MiniPanel Drag Preservation
; ---------------------------------------------------------------------------
TestIdleReturnAndRedesignedPanel() {
    global CurrentMode, MenuExpanded, MirrorSourceType, MirrorFraming, GuidingMouse, MouseLocked
    global Panel, MiniPanel, ChipText, MainButton, AreaButton, SecondaryButton, MiniLabel, MiniOpen, UiButtons
    global MouseToggleTrack, MouseToggleKnob
    global WidgetCustomPos, LastShownGuiPos, StateFile, LastChipKey, LastPreviewKey, PreviewSrcHwnd, HoveredBtnHwnd

    AssertTrue(!EvaluateIdleReturn("pronto", 9999999, 15), "IdleReturn false in pronto")
    AssertTrue(!EvaluateIdleReturn("video", 9999999, 15), "IdleReturn false in video")
    AssertTrue(!EvaluateIdleReturn("espelhar", 9999999, 0), "IdleReturn false when timeoutMinutes=0")
    AssertTrue(!EvaluateIdleReturn("espelhar", 899999, 15), "IdleReturn false before 15 min idle")
    AssertTrue(EvaluateIdleReturn("espelhar", 900000, 15), "IdleReturn true at 15 min full idle in espelhar")
    AssertTrue(EvaluateIdleReturn("assinar", 950000, 15), "IdleReturn true past 15 min full idle in assinar")

    ; StatusInfoForMode truth table
    AssertEq(StatusInfoForMode("video", false, true).label, "Sem 2ª tela", "StatusInfoForMode disconnected -> Sem 2ª tela")
    AssertEq(StatusInfoForMode("video", true, true).label, "Vídeos", "StatusInfoForMode video -> Vídeos")
    AssertEq(StatusInfoForMode("espelhar", true, true).label, "Espelhando", "StatusInfoForMode espelhar -> Espelhando")
    AssertEq(StatusInfoForMode("assinar", true, true).label, "Assinatura", "StatusInfoForMode assinar -> Assinatura")
    AssertEq(StatusInfoForMode("pronto", true, false).label, "Sem vídeos", "StatusInfoForMode no videos -> Sem vídeos")
    AssertEq(StatusInfoForMode("pronto", true, true).label, "Pronto", "StatusInfoForMode pronto -> Pronto")

    origStateFile := StateFile
    tmpDir := A_Temp "\mp_ui_test_" A_TickCount
    DirCreate(tmpDir)
    StateFile := tmpDir "\estado.ini"
    try {
        CurrentMode := "pronto"
        MenuExpanded := false
        WidgetCustomPos := false
        LastShownGuiPos := Map()

        CreatePanel()
        UpdateUi()

        ; Default startup state: MiniPanel visible, Panel hidden
        AssertTrue(IsGuiVisible(MiniPanel), "Default state shows MiniPanel")
        AssertTrue(!IsGuiVisible(Panel), "Default state keeps expanded Panel hidden")

        MonitorGetWorkArea(GetOperatorMonitor(), &wl, &wt, &wr, &wb)
        MiniPanel.GetPos(&mx0, &my0, &mw0, &mh0)
        AssertTrue(mx0 >= wl && my0 >= wt && mx0 + mw0 <= wr && my0 + mh0 <= wb, "MiniPanel clamped inside operator work area")

        ; OpenFloatingMenu shows Panel and hides MiniPanel, clamped inside operator work area
        OpenFloatingMenu()
        AssertTrue(IsGuiVisible(Panel), "OpenFloatingMenu shows Panel")
        AssertTrue(!IsGuiVisible(MiniPanel), "OpenFloatingMenu hides MiniPanel")
        Panel.GetPos(&px0, &py0, &pw0, &ph0)
        AssertTrue(px0 >= wl && py0 >= wt && px0 + pw0 <= wr && py0 + ph0 <= wb, "Expanded Panel clamped inside operator work area")
        AssertEq(MainButton.Value, "Espelhar Janela", "Idle MainButton reads 'Espelhar Janela'")
        AssertEq(AreaButton.Value, "Espelhar Área", "Idle AreaButton reads 'Espelhar Área'")
        AssertTrue(AreaButton.Visible, "Idle AreaButton is visible")
        AssertEq(SecondaryButton.Value, "Assinar (Toque)", "Idle SecondaryButton reads 'Assinar (Toque)'")
        AssertEq(MiniOpen.Value, "▾", "MiniOpen reads '▾'")

        ; Active espelhar mode updates MainButton to C_DANGER, ChipText (when 2+ monitors), MiniLabel
        expectedMirrorChip := StatusInfoForMode("espelhar", GetPatientMonitor() != 0, HasVideos()).label
        CurrentMode := "espelhar"
        MirrorSourceType := "window"
        MirrorFraming := "adaptar"
        MenuExpanded := false
        UpdateUi()
        AssertEq(MainButton.Value, "Encerrar e voltar aos vídeos", "Espelhar MainButton switches to 'Encerrar e voltar aos vídeos'")
        AssertEq(UiButtons[MainButton.Hwnd].bg, C_DANGER, "Espelhar MainButton uses C_DANGER background")
        AssertTrue(!AreaButton.Visible, "Espelhar hides AreaButton")
        AssertEq(SecondaryButton.Value, "Enquadramento: Adaptado (16:9)", "Espelhar SecondaryButton shows framing")
        AssertEq(ChipText.Value, expectedMirrorChip, "Espelhar ChipText matches StatusInfoForMode")
        AssertEq(MiniLabel.Value, "Espelhando · Sair", "Espelhar MiniLabel reads 'Espelhando · Sair'")
        AssertEq(UiButtons[MiniLabel.Hwnd].bg, C_DANGER, "Espelhar MiniLabel uses C_DANGER background")

        ; Active assinar mode updates labels & C_DANGER
        expectedSignChip := StatusInfoForMode("assinar", GetPatientMonitor() != 0, HasVideos()).label
        CurrentMode := "assinar"
        GuidingMouse := false
        UpdateUi()
        AssertEq(MainButton.Value, "Encerrar e voltar aos vídeos", "Assinar MainButton switches to 'Encerrar e voltar aos vídeos'")
        AssertEq(UiButtons[MainButton.Hwnd].bg, C_DANGER, "Assinar MainButton uses C_DANGER background")
        AssertEq(SecondaryButton.Value, "Guiar o paciente com o mouse", "Assinar SecondaryButton offers mouse guide")
        AssertEq(ChipText.Value, expectedSignChip, "Assinar ChipText matches StatusInfoForMode")
        AssertEq(MiniLabel.Value, "Assinatura · Sair", "Assinar MiniLabel reads 'Assinatura · Sair'")

        ; Returning to video restores idle/video buttons
        CurrentMode := "video"
        MenuExpanded := false
        UpdateUi()
        AssertEq(MainButton.Value, "Espelhar Janela", "Video MainButton resets to 'Espelhar Janela'")
        AssertTrue(AreaButton.Visible, "Video AreaButton restored")
        expectedVideoChip := StatusInfoForMode("video", GetPatientMonitor() != 0, HasVideos()).label
        expectedMiniVideo := (expectedVideoChip = "Sem 2ª tela" || expectedVideoChip = "Sem vídeos") ? expectedVideoChip : ("Paciente · " expectedVideoChip)
        AssertEq(MiniLabel.Value, expectedMiniVideo, "Video MiniLabel matches compact status label")

        ; Drag position preservation: default expand/collapse
        WinGetPos(&dmx0, &dmy0, , , MiniPanel.Hwnd)
        OpenFloatingMenu()
        CloseFloatingMenu()
        WinGetPos(&dmx1, &dmy1, , , MiniPanel.Hwnd)
        AssertEq(dmx1, dmx0, "Default MiniPanel X preserved after expand/collapse")
        AssertEq(dmy1, dmy0, "Default MiniPanel Y preserved after expand/collapse")

        ; Dragged near bottom-right edge (15px left)
        dragX := Max(wl + 10, dmx0 - 15)
        dragY := dmy0
        WinMove(dragX, dragY, , , MiniPanel.Hwnd)
        OpenFloatingMenu()
        Panel.GetPos(&pxEdge, &pyEdge, &pwEdge, &phEdge)
        AssertTrue(pxEdge >= wl && pyEdge >= wt && pxEdge + pwEdge <= wr && pyEdge + phEdge <= wb, "Panel clamped near edge after drag")
        CloseFloatingMenu()
        WinGetPos(&dmx2, &dmy2, , , MiniPanel.Hwnd)
        AssertEq(dmx2, dragX, "Edge-dragged MiniPanel X preserved after expand/collapse")
        AssertEq(dmy2, dragY, "Edge-dragged MiniPanel Y preserved after expand/collapse")

        ; Dragged top-left (wl + 24, wt + 24) preserved across expand/collapse & mode transitions
        tlX := wl + 24
        tlY := wt + 24
        WinMove(tlX, tlY, , , MiniPanel.Hwnd)
        OpenFloatingMenu()
        CloseFloatingMenu()
        WinGetPos(&dmx3, &dmy3, , , MiniPanel.Hwnd)
        AssertEq(dmx3, tlX, "Top-left MiniPanel X preserved after expand/collapse")
        AssertEq(dmy3, tlY, "Top-left MiniPanel Y preserved after expand/collapse")

        CurrentMode := "espelhar"
        UpdateUi()
        CurrentMode := "assinar"
        UpdateUi()
        CurrentMode := "video"
        UpdateUi()
        WinGetPos(&dmx4, &dmy4, , , MiniPanel.Hwnd)
        AssertEq(dmx4, tlX, "Top-left MiniPanel X preserved across espelhar->assinar->video transitions")
        AssertEq(dmy4, tlY, "Top-left MiniPanel Y preserved across espelhar->assinar->video transitions")

        ; Regression test: Mouse nas 2 telas toggle knob moves right when free and left when locked
        MouseLocked := true
        GuidingMouse := false
        UpdateMouseToggleUi()
        MouseToggleKnob.GetPos(&kxLocked)
        ToggleMouseLock()
        AssertTrue(!MouseLocked, "ToggleMouseLock unlocks mouse")
        MouseToggleKnob.GetPos(&kxFree)
        AssertTrue(kxFree > kxLocked, "Mouse toggle knob moves right when mouse is free on 2 screens", "locked=" kxLocked " free=" kxFree)
        ToggleMouseLock()
        AssertTrue(MouseLocked, "ToggleMouseLock re-locks mouse")
        MouseToggleKnob.GetPos(&kxRelocked)
        AssertEq(kxRelocked, kxLocked, "Mouse toggle knob returns left when mouse is locked")
    } finally {
        DestroyNativePlayer()
        CurrentMode := "pronto"
        MenuExpanded := false
        MirrorSourceType := "window"
        MirrorFraming := "adaptar"
        GuidingMouse := false
        MouseLocked := true
        WidgetCustomPos := false
        LastShownGuiPos := Map()
        LastChipKey := ""
        LastPreviewKey := ""
        PreviewSrcHwnd := 0
        HoveredBtnHwnd := 0
        UiButtons := Map()
        for g in [Panel, MiniPanel] {
            if IsObject(g)
                try g.Destroy()
        }
        Panel := "", MiniPanel := ""
        StateFile := origStateFile
        try DirDelete(tmpDir, true)
    }
}

; ---------------------------------------------------------------------------
; 8. ResolveAutoStartTarget & EnsureStateDir (BUG-09)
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

EnableDpiAwareness()
TestBuildDwmThumbnailProperties()
TestComputeAspectFitRect()
TestR1GeometryAndCursor()
TestResolvePatientMonitor()
TestWindowFilters()
TestIdleReturnAndRedesignedPanel()
TestR2PlayerAndCrashExclusion()
TestAutoStartAndStateDir()

Out("SUMMARY: pass=" PassCount " fail=" FailCount)
ExitApp(FailCount > 0 ? 1 : 0)
