#Requires AutoHotkey v2.0
#SingleInstance Force

; Monitor do Paciente v3.1 - Fluxo Natural (Videos automaticos + Widget Flutuante + Botao Vermelho Ativo)
; Atalhos (sem colisao AltGr em teclados ABNT2):
;   Ctrl+Shift+Alt+E = Espelhar tela no paciente (bloqueia toque)
;   Ctrl+Shift+Alt+A = Assinar / Toque (com Mini-Monitor PiP)
;   Ctrl+Shift+Alt+V = Forcar/recuperar videos
;   Ctrl+Shift+Alt+B = Voltar ao normal (videos)
;   Ctrl+Shift+Alt+P = Abrir/fechar menu flutuante
;   Ctrl+Shift+Alt+M = Prender/liberar mouse na tela do operador
;   Ctrl+Shift+Alt+X = Sair

global VideoFolder := "C:\MonitorPaciente\Videos"
global InstalledScript := "C:\MonitorPaciente\App\MonitorPaciente.ahk"
global StateFile := "C:\MonitorPaciente\App\estado.ini"

global CurrentMode := "pronto"
global MenuExpanded := false
global MouseLocked := true
global LastSelectedHwnd := 0
global MirroredHwnd := 0
global SignedHwnd := 0
global SignedOrigPos := ""

global IdleReturnMinutes := 15
global VideosPausedByPanel := false
global VlcRestartCount := 0
global VlcStarting := false
global LastAutoVideoAttemptTick := 0

global PreferredPatientMonitorIdx := 0
global PreferredPatientMonitorName := ""
global LastMonitorSignature := ""
global TrayMonitorSubmenu := ""
global TrayMouseItemName := "Mouse preso na tela do atendente (Ctrl+Shift+Alt+M)"

global Panel := ""
global MiniPanel := ""
global ActiveBadge := ""
global MirrorHost := ""
global PipGui := ""

global WidgetAnchorRightOffset := 14
global WidgetAnchorBottomOffset := 14
global WidgetCustomPos := false
global MiniPosX := 0
global MiniPosY := 0
global LastShownGuiPos := Map()

global hMirrorThumb := 0
global hPipThumb := 0
global LastMirrorSrcW := 0
global LastMirrorSrcH := 0
global LastMirrorVisible := true
global LastPipSrcW := 0
global LastPipSrcH := 0

global SelectedText := ""
global CloseMenuBtn := ""
global MainButton := ""
global SignButton := ""
global MiniDragGrip := ""
global MiniOpenBtn := ""
global ActiveDragGrip := ""
global ActiveReturnBtn := ""
global PipHeaderText := ""
global PipMouseBtn := ""

global VlcHttpHost := "127.0.0.1"
global VlcHttpPort := 18421
global VlcHttpPassword := "monitorpaciente"

global PipWidth := 320
global PipHeaderH := 24
global PipFooterH := 32
global PipTotalH := 232

EnableDpiAwareness() {
    try DllCall("user32\SetProcessDpiAwarenessContext", "Ptr", -4, "Ptr")
    try DllCall("user32\SetThreadDpiAwarenessContext", "Ptr", -4, "Ptr")
}

EnsureStateDir(stateFilePath) {
    SplitPath(stateFilePath, , &dir)
    if (dir != "" && !DirExist(dir))
        DirCreate(dir)
    return dir
}

ResolveAutoStartTarget(scriptFullPath, installScriptPath, startupDir) {
    shortcutPath := RTrim(startupDir, "\") "\MonitorPaciente.lnk"
    SplitPath(installScriptPath, , &installDir)

    if (FileExist(installScriptPath) || StrLower(scriptFullPath) = StrLower(installScriptPath))
        return {targetScript: installScriptPath, workingDir: installDir, shortcutPath: shortcutPath}

    isTransient := (InStr(scriptFullPath, "\Downloads\") || InStr(scriptFullPath, "\Temp\"))
    if (!isTransient && scriptFullPath != "" && FileExist(scriptFullPath)) {
        SplitPath(scriptFullPath, , &scriptDir)
        return {targetScript: scriptFullPath, workingDir: scriptDir, shortcutPath: shortcutPath}
    }

    return {targetScript: "", workingDir: "", shortcutPath: shortcutPath}
}

EnsureAutoStart() {
    global InstalledScript
    info := ResolveAutoStartTarget(A_ScriptFullPath, InstalledScript, A_Startup)
    if (info.targetScript = "")
        return false
    try {
        FileCreateShortcut(A_AhkPath, info.shortcutPath, info.workingDir, '"' info.targetScript '"', "Monitor do Paciente")
        return true
    }
    return false
}

SavePausedState() {
    global StateFile, VideosPausedByPanel
    EnsureStateDir(StateFile)
    try IniWrite(VideosPausedByPanel ? "1" : "0", StateFile, "videos", "pausado")
}

LoadAppState() {
    global StateFile, VideosPausedByPanel, IdleReturnMinutes, MouseLocked
    EnsureStateDir(StateFile)
    try {
        rawIdle := IniRead(StateFile, "geral", "retorno_ocioso_minutos", String(IdleReturnMinutes))
        if (IsInteger(rawIdle) && Integer(rawIdle) >= 0)
            IdleReturnMinutes := Integer(rawIdle)
        else
            IniWrite(String(IdleReturnMinutes), StateFile, "geral", "retorno_ocioso_minutos")
    }
    try {
        rawLock := IniRead(StateFile, "geral", "travar_mouse", "1")
        MouseLocked := (rawLock != "0")
    }
    if !PlayerHwnd() {
        VideosPausedByPanel := false
        SavePausedState()
        return
    }
    try VideosPausedByPanel := (IniRead(StateFile, "videos", "pausado", "0") = "1")
}

SaveMouseLockState() {
    global StateFile, MouseLocked
    EnsureStateDir(StateFile)
    try IniWrite(MouseLocked ? "1" : "0", StateFile, "geral", "travar_mouse")
}

LoadMonitorPreference() {
    global StateFile, PreferredPatientMonitorIdx, PreferredPatientMonitorName
    EnsureStateDir(StateFile)
    try {
        rawIdx := IniRead(StateFile, "monitores", "paciente_indice", "0")
        PreferredPatientMonitorIdx := IsInteger(rawIdx) ? Integer(rawIdx) : 0
        PreferredPatientMonitorName := IniRead(StateFile, "monitores", "paciente_nome", "")
    }
}

SaveMonitorPreference(idx, name := "") {
    global StateFile, PreferredPatientMonitorIdx, PreferredPatientMonitorName
    PreferredPatientMonitorIdx := idx
    PreferredPatientMonitorName := name
    EnsureStateDir(StateFile)
    try {
        IniWrite(String(idx), StateFile, "monitores", "paciente_indice")
        IniWrite(name, StateFile, "monitores", "paciente_nome")
    }
}

GetOperatorMonitor() {
    return MonitorGetPrimary()
}

ResolvePatientMonitor(count, primary, preferredIdx := 0, preferredName := "", monitorNames := "") {
    if (count < 2)
        return 0

    if (count >= 3) {
        if (preferredName != "" && IsObject(monitorNames)) {
            Loop count {
                idx := A_Index
                if (idx = primary)
                    continue
                name := ""
                if (monitorNames is Array && idx <= monitorNames.Length)
                    name := monitorNames[idx]
                else if (monitorNames is Map && monitorNames.Has(idx))
                    name := monitorNames[idx]
                if (name != "" && name = preferredName)
                    return idx
            }
        }
        if (preferredIdx >= 1 && preferredIdx <= count && preferredIdx != primary)
            return preferredIdx
    }

    Loop count {
        if (A_Index != primary)
            return A_Index
    }
    return 0
}

GetMonitorNames() {
    names := []
    Loop MonitorGetCount() {
        name := ""
        try name := MonitorGetName(A_Index)
        names.Push(name)
    }
    return names
}

GetPatientMonitor() {
    global PreferredPatientMonitorIdx, PreferredPatientMonitorName
    return ResolvePatientMonitor(MonitorGetCount(), GetOperatorMonitor(), PreferredPatientMonitorIdx, PreferredPatientMonitorName, GetMonitorNames())
}

BuildMonitorSignature() {
    count := MonitorGetCount()
    primary := GetOperatorMonitor()
    sig := count "|" primary
    for name in GetMonitorNames()
        sig .= "|" name
    return sig
}

RefreshMonitorControls(force := false) {
    global LastMonitorSignature, TrayMonitorSubmenu, VlcRestartCount
    sig := BuildMonitorSignature()
    if (!force && sig = LastMonitorSignature)
        return
    LastMonitorSignature := sig
    VlcRestartCount := 0

    if !IsObject(TrayMonitorSubmenu)
        return

    try TrayMonitorSubmenu.Delete()
    count := MonitorGetCount()
    primary := GetOperatorMonitor()
    names := GetMonitorNames()
    patient := ResolvePatientMonitor(count, primary, PreferredPatientMonitorIdx, PreferredPatientMonitorName, names)

    if (count < 2) {
        TrayMonitorSubmenu.Add("Sem 2o monitor conectado", (*) => 0)
        TrayMonitorSubmenu.Disable("Sem 2o monitor conectado")
        return
    }

    Loop count {
        idx := A_Index
        if (idx = primary)
            continue
        mName := (idx <= names.Length && names[idx] != "") ? names[idx] : "Tela " idx
        label := "Monitor " idx " (" mName ")"
        TrayMonitorSubmenu.Add(label, MakeMonitorMenuHandler(idx, mName))
        if (idx = patient)
            try TrayMonitorSubmenu.Check(label)
        if (count = 2)
            try TrayMonitorSubmenu.Disable(label)
    }
}

MakeMonitorMenuHandler(idx, mName) {
    return (*) => SelectPatientMonitor(idx, mName)
}

SelectPatientMonitor(idx, mName) {
    global CurrentMode, MirroredHwnd, SignedHwnd
    SaveMonitorPreference(idx, mName)
    RefreshMonitorControls(true)

    if (CurrentMode = "video" && PlayerHwnd())
        StartVideos("auto")
    else if (CurrentMode = "espelhar" && MirroredHwnd && WinExist(MirroredHwnd))
        StartMirrorMode("auto")
    else if (CurrentMode = "assinar" && SignedHwnd && WinExist(SignedHwnd))
        StartSignMode("auto")
}

BuildDwmThumbnailProperties(destRect, visible := true, opacity := 255, clientAreaOnly := true, srcRect := "") {
    static DWM_TNP_RECTDESTINATION := 0x00000001
    static DWM_TNP_RECTSOURCE := 0x00000002
    static DWM_TNP_OPACITY := 0x00000004
    static DWM_TNP_VISIBLE := 0x00000008
    static DWM_TNP_SOURCECLIENTAREAONLY := 0x00000010

    flags := DWM_TNP_RECTDESTINATION | DWM_TNP_OPACITY | DWM_TNP_VISIBLE | DWM_TNP_SOURCECLIENTAREAONLY
    buf := Buffer(45, 0)

    NumPut("Int", Integer(destRect.left), buf, 4)
    NumPut("Int", Integer(destRect.top), buf, 8)
    NumPut("Int", Integer(destRect.right), buf, 12)
    NumPut("Int", Integer(destRect.bottom), buf, 16)

    if IsObject(srcRect) {
        flags |= DWM_TNP_RECTSOURCE
        NumPut("Int", Integer(srcRect.left), buf, 20)
        NumPut("Int", Integer(srcRect.top), buf, 24)
        NumPut("Int", Integer(srcRect.right), buf, 28)
        NumPut("Int", Integer(srcRect.bottom), buf, 32)
    }

    op := Max(0, Min(255, Integer(opacity)))
    NumPut("UInt", flags, buf, 0)
    NumPut("UChar", op, buf, 36)
    NumPut("Int", visible ? 1 : 0, buf, 37)
    NumPut("Int", clientAreaOnly ? 1 : 0, buf, 41)
    return buf
}

ComputeAspectFitRect(destW, destH, srcW, srcH) {
    destW := Max(0, Integer(destW))
    destH := Max(0, Integer(destH))
    if (srcW <= 0 || srcH <= 0 || destW <= 0 || destH <= 0)
        return {left: 0, top: 0, right: destW, bottom: destH}

    scale := Min(destW / srcW, destH / srcH)
    fitW := Min(destW, Max(1, Round(srcW * scale)))
    fitH := Min(destH, Max(1, Round(srcH * scale)))
    left := Floor((destW - fitW) / 2)
    top := Floor((destH - fitH) / 2)
    return {left: left, top: top, right: left + fitW, bottom: top + fitH}
}

GetClientRectPixels(hwnd) {
    rect := Buffer(16, 0)
    if !DllCall("user32\GetClientRect", "Ptr", hwnd, "Ptr", rect, "Int")
        return {w: 0, h: 0}
    return {
        w: NumGet(rect, 8, "Int") - NumGet(rect, 0, "Int"),
        h: NumGet(rect, 12, "Int") - NumGet(rect, 4, "Int")
    }
}

DwmRegisterThumb(hwndDest, hwndSrc, &hThumb) {
    hThumb := 0
    hr := DllCall("dwmapi\DwmRegisterThumbnail", "Ptr", hwndDest, "Ptr", hwndSrc, "Ptr*", &hThumb, "Int")
    return (hr = 0 && hThumb != 0)
}

DwmUnregisterThumb(&hThumb) {
    if hThumb {
        try DllCall("dwmapi\DwmUnregisterThumbnail", "Ptr", hThumb, "Int")
        hThumb := 0
    }
}

DwmQuerySourceSize(hThumb, &srcW, &srcH) {
    srcW := 0, srcH := 0
    if !hThumb
        return false
    sz := Buffer(8, 0)
    hr := DllCall("dwmapi\DwmQueryThumbnailSourceSize", "Ptr", hThumb, "Ptr", sz, "Int")
    if (hr != 0)
        return false
    srcW := NumGet(sz, 0, "Int")
    srcH := NumGet(sz, 4, "Int")
    return true
}

DwmUpdateThumb(hThumb, propsBuf) {
    if !hThumb
        return false
    hr := DllCall("dwmapi\DwmUpdateThumbnailProperties", "Ptr", hThumb, "Ptr", propsBuf, "Int")
    return (hr = 0)
}

IsBrowserProcess(proc) {
    static browsers := Map(
        "chrome.exe", true,
        "msedge.exe", true,
        "firefox.exe", true,
        "brave.exe", true,
        "opera.exe", true,
        "vivaldi.exe", true
    )
    return browsers.Has(StrLower(Trim(proc)))
}

IsSelectableWindow(hwnd, ownHwnds, title, proc, className, style, exStyle, ownerHwnd) {
    static blockedClasses := Map(
        "Shell_TrayWnd", true,
        "Shell_SecondaryTrayWnd", true,
        "Progman", true,
        "WorkerW", true,
        "NotifyIconOverflowWindow", true,
        "Windows.UI.Core.CoreWindow", true,
        "XamlExplorerHostIslandWindow", true,
        "MultitaskingViewFrame", true,
        "TaskListThumbnailWnd", true,
        "#32770", true,
        "#32768", true
    )

    if (!hwnd)
        return false
    for own in ownHwnds {
        if (own && hwnd = own)
            return false
    }
    procLower := StrLower(proc)
    if (procLower = "vlc.exe" || procLower = "mpv.exe" || InStr(procLower, "autohotkey"))
        return false
    if blockedClasses.Has(className)
        return false
    if (ownerHwnd != 0)
        return false
    if (style & 0x40000000)
        return false
    if (exStyle & 0x00000080)
        return false
    if !(style & 0x10000000)
        return false
    if (Trim(title) = "")
        return false
    return true
}

EvaluateIdleReturn(mode, idleMs, timeoutMinutes) {
    if ((mode != "espelhar" && mode != "assinar") || timeoutMinutes <= 0)
        return false
    return (idleMs >= timeoutMinutes * 60000)
}

GetOwnGuiHwnds() {
    global Panel, MiniPanel, ActiveBadge, MirrorHost, PipGui
    hwnds := []
    for g in [Panel, MiniPanel, ActiveBadge, MirrorHost, PipGui] {
        if IsObject(g)
            hwnds.Push(g.Hwnd)
    }
    return hwnds
}

IsWindowSelectableHwnd(hwnd) {
    if (!hwnd || !WinExist(hwnd))
        return false
    try {
        proc := WinGetProcessName(hwnd)
        className := WinGetClass(hwnd)
        title := WinGetTitle(hwnd)
        style := WinGetStyle(hwnd)
        exStyle := WinGetExStyle(hwnd)
        ownerHwnd := DllCall("user32\GetWindow", "Ptr", hwnd, "UInt", 4, "Ptr")
    } catch {
        return false
    }
    return IsSelectableWindow(hwnd, GetOwnGuiHwnds(), title, proc, className, style, exStyle, ownerHwnd)
}

GetActiveHwnd() {
    try return WinGetID("A")
    catch
        return 0
}

ResolveTargetWindow() {
    global LastSelectedHwnd, MirroredHwnd, SignedHwnd
    hwnd := GetActiveHwnd()
    if IsWindowSelectableHwnd(hwnd)
        return hwnd
    if (LastSelectedHwnd && IsWindowSelectableHwnd(LastSelectedHwnd))
        return LastSelectedHwnd
    if (MirroredHwnd && IsWindowSelectableHwnd(MirroredHwnd))
        return MirroredHwnd
    if (SignedHwnd && IsWindowSelectableHwnd(SignedHwnd))
        return SignedHwnd
    return 0
}

IsWindowCoveringMonitor(hwnd, monitorIndex) {
    if (!hwnd || !WinExist(hwnd) || monitorIndex < 1 || monitorIndex > MonitorGetCount())
        return false
    MonitorGet(monitorIndex, &left, &top, &right, &bottom)
    try WinGetPos(&x, &y, &w, &h, hwnd)
    catch
        return false
    return (x <= left + 2 && y <= top + 2 && x + w >= right - 2 && y + h >= bottom - 2)
}

IsWindowCenterOnMonitor(hwnd, monitorIndex) {
    if (!hwnd || !WinExist(hwnd) || monitorIndex < 1 || monitorIndex > MonitorGetCount())
        return false
    MonitorGet(monitorIndex, &left, &top, &right, &bottom)
    try WinGetPos(&x, &y, &w, &h, hwnd)
    catch
        return false
    cx := x + w / 2
    cy := y + h / 2
    return (cx >= left && cx < right && cy >= top && cy < bottom)
}

MoveWindowToMonitor(hwnd, monitorIndex, maximize := true) {
    if (!hwnd || !WinExist(hwnd) || monitorIndex < 1 || monitorIndex > MonitorGetCount())
        return false
    MonitorGet(monitorIndex, &left, &top, &right, &bottom)
    try WinRestore(hwnd)
    try WinMove(left, top, right - left, bottom - top, hwnd)
    if (maximize)
        try WinMaximize(hwnd)
    try WinActivate(hwnd)
    return true
}

PositionFullscreenOnMonitor(hwnd, monitorIndex) {
    if (!hwnd || !WinExist(hwnd) || monitorIndex < 1 || monitorIndex > MonitorGetCount())
        return false
    MonitorGet(monitorIndex, &left, &top, &right, &bottom)
    w := right - left
    h := bottom - top
    try WinMove(left, top, w, h, hwnd)
    DllCall("user32\SetWindowPos", "Ptr", hwnd, "Ptr", 0, "Int", left, "Int", top, "Int", w, "Int", h, "UInt", 0x0004 | 0x0010 | 0x0040)
    return true
}

ActiveBadgeLabelForMode(mode) {
    if (mode = "assinar")
        return "■ ASSINANDO • VOLTAR"
    return "■ TELA NO PACIENTE • VOLTAR"
}

GetGuiOuterSize(guiObj, &gw, &gh) {
    gw := 0, gh := 0
    if !IsObject(guiObj)
        return false
    WinGetPos(, , &gw, &gh, guiObj.Hwnd)
    if (gw <= 0 || gh <= 0) {
        guiObj.Show("Hide")
        WinGetPos(, , &gw, &gh, guiObj.Hwnd)
    }
    return (gw > 0 && gh > 0)
}

GetRestingMiniPos(&mx, &my, &mw, &mh) {
    global MiniPanel, WidgetCustomPos, MiniPosX, MiniPosY, WidgetAnchorRightOffset, WidgetAnchorBottomOffset
    GetGuiOuterSize(MiniPanel, &mw, &mh)
    MonitorGetWorkArea(GetOperatorMonitor(), &left, &top, &right, &bottom)
    if WidgetCustomPos {
        mx := Max(left + 6, Min(right - mw - 6, MiniPosX))
        my := Max(top + 6, Min(bottom - mh - 6, MiniPosY))
    } else {
        mx := Max(left + 8, right - mw - WidgetAnchorRightOffset)
        my := Max(top + 8, bottom - mh - WidgetAnchorBottomOffset)
    }
}

ComputeFloatingGuiTargetPos(guiObj, &tx, &ty) {
    global MiniPanel
    GetRestingMiniPos(&mx, &my, &mw, &mh)
    if (guiObj = MiniPanel) {
        tx := mx
        ty := my
        return
    }

    GetGuiOuterSize(guiObj, &gw, &gh)
    MonitorGetWorkArea(GetOperatorMonitor(), &left, &top, &right, &bottom)

    alignRight := ((mx + mw / 2) >= ((left + right) / 2))
    alignBottom := ((my + mh / 2) >= ((top + bottom) / 2))

    rawX := alignRight ? (mx + mw - gw) : mx
    rawY := alignBottom ? (my + mh - gh) : my

    tx := Max(left + 6, Min(right - gw - 6, rawX))
    ty := Max(top + 6, Min(bottom - gh - 6, rawY))
}

ShowFloatingGuiAtAnchor(guiObj) {
    global LastShownGuiPos
    if !IsObject(guiObj)
        return
    ComputeFloatingGuiTargetPos(guiObj, &tx, &ty)
    WinMove(tx, ty, , , guiObj.Hwnd)
    guiObj.Show("x" tx " y" ty " NoActivate")
    WinGetPos(&ax, &ay, , , guiObj.Hwnd)
    LastShownGuiPos[guiObj.Hwnd] := {x: ax, y: ay}
}

CaptureCurrentWidgetPos() {
    global Panel, MiniPanel, ActiveBadge, WidgetCustomPos, MiniPosX, MiniPosY, LastShownGuiPos
    for g in [MiniPanel, ActiveBadge, Panel] {
        if !(IsObject(g) && WinExist(g.Hwnd) && (WinGetStyle(g.Hwnd) & 0x10000000))
            continue

        WinGetPos(&gx, &gy, , , g.Hwnd)
        if !LastShownGuiPos.Has(g.Hwnd)
            return

        prev := LastShownGuiPos[g.Hwnd]
        dx := gx - prev.x
        dy := gy - prev.y
        if (Abs(dx) <= 2 && Abs(dy) <= 2)
            return

        if (g = MiniPanel) {
            MiniPosX := gx
            MiniPosY := gy
        } else {
            GetRestingMiniPos(&mx, &my, &mw, &mh)
            MonitorGetWorkArea(GetOperatorMonitor(), &left, &top, &right, &bottom)
            MiniPosX := Max(left + 6, Min(right - mw - 6, mx + dx))
            MiniPosY := Max(top + 6, Min(bottom - mh - 6, my + dy))
        }
        WidgetCustomPos := true
        LastShownGuiPos[g.Hwnd] := {x: gx, y: gy}
        return
    }
}

UpdateMainButton() {
    global MainButton, ActiveReturnBtn, CurrentMode
    if IsObject(MainButton) {
        if (CurrentMode = "espelhar" || CurrentMode = "assinar")
            MainButton.Text := "VOLTAR AO NORMAL"
        else
            MainButton.Text := "ESPELHAR TELA"
    }
    if IsObject(ActiveReturnBtn)
        ActiveReturnBtn.Value := ActiveBadgeLabelForMode(CurrentMode)
    SyncWidgetState()
}

SyncWidgetState() {
    global Panel, MiniPanel, ActiveBadge, CurrentMode, MenuExpanded
    if (!IsObject(Panel) || !IsObject(MiniPanel) || !IsObject(ActiveBadge))
        return

    CaptureCurrentWidgetPos()
    isActiveException := (CurrentMode = "espelhar" || CurrentMode = "assinar")

    if MenuExpanded {
        MiniPanel.Hide()
        ActiveBadge.Hide()
        if !(WinGetStyle(Panel.Hwnd) & 0x10000000)
            ShowFloatingGuiAtAnchor(Panel)
        return
    }

    Panel.Hide()
    if isActiveException {
        MiniPanel.Hide()
        if !(WinGetStyle(ActiveBadge.Hwnd) & 0x10000000)
            ShowFloatingGuiAtAnchor(ActiveBadge)
    } else {
        ActiveBadge.Hide()
        if !(WinGetStyle(MiniPanel.Hwnd) & 0x10000000)
            ShowFloatingGuiAtAnchor(MiniPanel)
    }
}

OpenFloatingMenu(*) {
    global MenuExpanded
    MenuExpanded := true
    SyncWidgetState()
}

CloseFloatingMenu(*) {
    global MenuExpanded
    MenuExpanded := false
    SyncWidgetState()
}

TogglePanel(*) {
    global MenuExpanded
    MenuExpanded := !MenuExpanded
    SyncWidgetState()
}

FindVlc() {
    candidates := [
        A_ProgramFiles "\VideoLAN\VLC\vlc.exe",
        A_ProgramFiles " (x86)\VideoLAN\VLC\vlc.exe",
        EnvGet("ProgramFiles") "\VideoLAN\VLC\vlc.exe",
        EnvGet("ProgramFiles(x86)") "\VideoLAN\VLC\vlc.exe"
    ]
    for path in candidates {
        if (path != "" && FileExist(path))
            return path
    }
    return ""
}

FindMpv() {
    candidates := [
        "C:\MonitorPaciente\App\mpv.exe",
        A_ProgramFiles "\mpv\mpv.exe",
        EnvGet("LOCALAPPDATA") "\Microsoft\WinGet\Links\mpv.exe",
        EnvGet("USERPROFILE") "\scoop\apps\mpv\current\mpv.exe"
    ]
    for path in candidates {
        if (path != "" && FileExist(path))
            return path
    }
    for dir in StrSplit(EnvGet("PATH"), ";") {
        if (dir != "" && FileExist(dir "\mpv.exe"))
            return dir "\mpv.exe"
    }
    return ""
}

PlayerHwnd() {
    if WinExist("ahk_exe vlc.exe")
        return WinGetID("ahk_exe vlc.exe")
    if WinExist("ahk_exe mpv.exe")
        return WinGetID("ahk_exe mpv.exe")
    return 0
}

MpvCommand(json) {
    try {
        pipe := FileOpen("\\.\pipe\mpv-monitor", "w")
        if IsObject(pipe) {
            pipe.WriteLine(json)
            pipe.Close()
            return true
        }
    }
    return false
}

VlcHttpRequest(pathSuffix := "") {
    global VlcHttpHost, VlcHttpPort, VlcHttpPassword
    url := "http://" VlcHttpHost ":" VlcHttpPort "/requests/status.json" pathSuffix
    try {
        http := ComObject("WinHttp.WinHttpRequest.5.1")
        http.SetTimeouts(500, 500, 500, 500)
        http.Open("GET", url, false)
        http.SetCredentials("", VlcHttpPassword, 0)
        http.SetRequestHeader("Authorization", "Basic Om1vbml0b3JwYWNpZW50ZQ==")
        http.Send()
        if (http.Status = 200)
            return {ok: true, body: http.ResponseText}
    }
    return {ok: false, body: ""}
}

SendMediaCommand(command) {
    if WinExist("ahk_exe vlc.exe") {
        hwnd := WinGetID("ahk_exe vlc.exe")
        res := VlcHttpRequest()
        if (res.ok) {
            state := ""
            if RegExMatch(res.body, '"state"\s*:\s*"([^"]+)"', &m)
                state := StrLower(m[1])
            if (command = 47) {
                if (state != "paused")
                    VlcHttpRequest("?command=pl_forcepause")
                return true
            }
            if (command = 46) {
                if (state != "playing")
                    VlcHttpRequest("?command=pl_play")
                return true
            }
        }
        try PostMessage(0x0319, hwnd, command << 16, , hwnd)
        return true
    }

    if WinExist("ahk_exe mpv.exe") {
        if MpvCommand(command = 47 ? '{"command":["set_property","pause",true]}' : '{"command":["set_property","pause",false]}')
            return true
        hwnd := WinGetID("ahk_exe mpv.exe")
        try PostMessage(0x0319, hwnd, command << 16, , hwnd)
        return true
    }
    return false
}

HasVideos() {
    global VideoFolder
    if !DirExist(VideoFolder)
        return false
    for ext in ["mp4", "mkv", "avi", "mov", "webm", "wmv", "m4v"] {
        Loop Files, VideoFolder "\*." ext {
            return true
        }
    }
    return false
}

IsAutoArg(args) {
    if (args.Length < 1)
        return false
    v := args[1]
    if (v is Integer)
        return (v = 1)
    if (v is String)
        return (v = "auto")
    return false
}

EnsureNaturalVideos() {
    global CurrentMode, VlcStarting, VlcRestartCount, LastAutoVideoAttemptTick
    if (CurrentMode != "pronto" || VlcStarting || VlcRestartCount >= 3)
        return
    if (GetPatientMonitor() = 0 || !HasVideos())
        return
    if (FindVlc() = "" && FindMpv() = "")
        return

    now := DllCall("kernel32\GetTickCount64", "UInt64")
    if (LastAutoVideoAttemptTick > 0 && (now - LastAutoVideoAttemptTick) < 5000)
        return
    LastAutoVideoAttemptTick := now
    StartVideos("auto")
}

StartVideos(args*) {
    global CurrentMode, MenuExpanded, VideosPausedByPanel, VlcStarting, VlcRestartCount
    global VideoFolder, VlcHttpHost, VlcHttpPort, VlcHttpPassword

    isAuto := IsAutoArg(args)
    if !isAuto {
        VlcRestartCount := 0
        MenuExpanded := false
    }
    CleanupMirror()
    CleanupPip()

    patient := GetPatientMonitor()
    if (patient = 0) {
        CurrentMode := "pronto"
        UpdateMainButton()
        if !isAuto
            MsgBox("Conecte e estenda o monitor do paciente antes de iniciar os videos.", "Monitor do Paciente")
        return
    }

    if !DirExist(VideoFolder) || !HasVideos() {
        CurrentMode := "pronto"
        UpdateMainButton()
        if !isAuto
            MsgBox("Coloque pelo menos um video MP4 em " VideoFolder ".", "Monitor do Paciente")
        return
    }

    if PlayerHwnd() {
        hwnd := PlayerHwnd()
        if !IsWindowCoveringMonitor(hwnd, patient) {
            PositionFullscreenOnMonitor(hwnd, patient)
            if (!WinExist("ahk_exe vlc.exe") && WinExist("ahk_exe mpv.exe"))
                MpvCommand('{"command":["set_property","fullscreen",true]}')
        }
        if VideosPausedByPanel {
            Sleep 150
            SendMediaCommand(46)
            VideosPausedByPanel := false
            SavePausedState()
        }
        CurrentMode := "video"
        UpdateMainButton()
        return
    }

    vlc := FindVlc()
    mpv := FindMpv()
    if (vlc = "" && mpv = "") {
        CurrentMode := "pronto"
        UpdateMainButton()
        if !isAuto
            MsgBox("VLC nao encontrado. Instale o VLC e execute INSTALAR.bat.", "Monitor do Paciente")
        return
    }

    prevActive := GetActiveHwnd()
    VlcStarting := true
    VideosPausedByPanel := false
    SavePausedState()
    screenIdx := patient - 1

    if (vlc != "") {
        vlcArgs := '--fullscreen --qt-fullscreen-screennumber=' screenIdx
            . ' --qt-minimal-view --no-osd --ignore-config --no-qt-privacy-ask'
            . ' --avcodec-hw=none --vout=direct3d9 --random --loop --no-video-title-show'
            . ' --extraintf=http --http-host=' VlcHttpHost
            . ' --http-port=' VlcHttpPort
            . ' --http-password=' VlcHttpPassword
            . ' "' VideoFolder '"'
        Run('"' vlc '" ' vlcArgs)
    } else {
        mpvArgs := '--fs --fs-screen=' screenIdx
            . ' --no-config --hwdec=no --osc=no --osd-level=0'
            . ' --input-ipc-server=\\.\pipe\mpv-monitor --shuffle --loop-playlist=inf'
            . ' "' VideoFolder '"'
        Run('"' mpv '" ' mpvArgs)
    }

    Loop 40 {
        if PlayerHwnd()
            break
        Sleep 250
    }

    if PlayerHwnd() {
        hwnd := PlayerHwnd()
        if !IsWindowCoveringMonitor(hwnd, patient) {
            PositionFullscreenOnMonitor(hwnd, patient)
            if (!WinExist("ahk_exe vlc.exe") && WinExist("ahk_exe mpv.exe"))
                MpvCommand('{"command":["set_property","fullscreen",true]}')
        }
        if (prevActive && WinExist(prevActive) && prevActive != hwnd)
            try WinActivate(prevActive)
        CurrentMode := "video"
        UpdateMainButton()
    } else {
        CurrentMode := "pronto"
        UpdateMainButton()
    }
    VlcStarting := false
}

CleanupMirror() {
    global MirrorHost, hMirrorThumb, MirroredHwnd, LastMirrorSrcW, LastMirrorSrcH, LastMirrorVisible
    DwmUnregisterThumb(&hMirrorThumb)
    if IsObject(MirrorHost) {
        try MirrorHost.Destroy()
        MirrorHost := ""
    }
    MirroredHwnd := 0
    LastMirrorSrcW := 0
    LastMirrorSrcH := 0
    LastMirrorVisible := true
}

CleanupPip() {
    global PipGui, hPipThumb, PipHeaderText, PipMouseBtn, LastPipSrcW, LastPipSrcH
    DwmUnregisterThumb(&hPipThumb)
    if IsObject(PipGui) {
        try PipGui.Destroy()
        PipGui := ""
    }
    PipHeaderText := ""
    PipMouseBtn := ""
    LastPipSrcW := 0
    LastPipSrcH := 0
}

UpdateMirrorThumbnail(force := false) {
    global MirrorHost, hMirrorThumb, MirroredHwnd, LastMirrorSrcW, LastMirrorSrcH, LastMirrorVisible
    if (!IsObject(MirrorHost) || !hMirrorThumb || !MirroredHwnd)
        return
    if !WinExist(MirroredHwnd)
        return

    isMin := (WinGetMinMax(MirroredHwnd) = -1)
    if isMin {
        if (force || LastMirrorVisible) {
            props := BuildDwmThumbnailProperties({left: 0, top: 0, right: 1, bottom: 1}, false, 0, true)
            DwmUpdateThumb(hMirrorThumb, props)
            LastMirrorVisible := false
        }
        return
    }

    DwmQuerySourceSize(hMirrorThumb, &srcW, &srcH)
    cRect := GetClientRectPixels(MirrorHost.Hwnd)
    if (cRect.w <= 0 || cRect.h <= 0)
        return

    if (force || !LastMirrorVisible || srcW != LastMirrorSrcW || srcH != LastMirrorSrcH) {
        fit := ComputeAspectFitRect(cRect.w, cRect.h, srcW, srcH)
        props := BuildDwmThumbnailProperties(fit, true, 255, true)
        DwmUpdateThumb(hMirrorThumb, props)
        LastMirrorSrcW := srcW
        LastMirrorSrcH := srcH
        LastMirrorVisible := true
    }
}

RestoreSignedWindow() {
    global SignedHwnd, SignedOrigPos
    hwnd := SignedHwnd
    orig := SignedOrigPos
    SignedHwnd := 0
    SignedOrigPos := ""

    if (!hwnd || !WinExist(hwnd))
        return

    proc := ""
    try proc := WinGetProcessName(hwnd)
    patient := GetPatientMonitor()
    checkMon := (patient > 0) ? patient : GetOperatorMonitor()
    if (IsBrowserProcess(proc) && IsWindowCoveringMonitor(hwnd, checkMon)) {
        try WinActivate(hwnd)
        Sleep 150
        if WinActive(hwnd) {
            Send "{F11}"
            Sleep 250
        }
    }

    try WinRestore(hwnd)
    if IsObject(orig) {
        try WinMove(orig.x, orig.y, orig.w, orig.h, hwnd)
        if (orig.minmax = 1)
            try WinMaximize(hwnd)
    } else {
        MoveWindowToMonitor(hwnd, GetOperatorMonitor(), false)
    }
}

CreatePipGui(targetHwnd) {
    global PipGui, hPipThumb, PipHeaderText, PipMouseBtn, MouseLocked, PipWidth, PipHeaderH, PipFooterH, PipTotalH

    PipGui := Gui("+AlwaysOnTop +ToolWindow -Caption +Border -DPIScale", "Mini-Monitor (Tela do Cliente)")
    PipGui.MarginX := 0
    PipGui.MarginY := 0
    PipGui.BackColor := "000000"
    PipGui.SetFont("s9 Bold cFFFFFF", "Segoe UI")
    PipHeaderText := PipGui.AddText("x0 y0 w" PipWidth " h" PipHeaderH " Center +0x200 Background1F2937", "Visao da Tela do Paciente")

    PipGui.SetFont("s9 Norm c000000", "Segoe UI")
    btnY := PipTotalH - PipFooterH + 3
    btnText := MouseLocked ? "Guiar Mouse" : "Prender Mouse"
    PipMouseBtn := PipGui.AddButton("x6 y" btnY " w151 h26", btnText)
    pipBackBtn := PipGui.AddButton("x163 y" btnY " w151 h26", "Voltar ao Normal")

    PipMouseBtn.OnEvent("Click", ToggleMouseLock)
    pipBackBtn.OnEvent("Click", ReturnToVideos)

    MonitorGetWorkArea(GetOperatorMonitor(), &wl, &wt, &wr, &wb)
    px := Max(wl + 12, wr - PipWidth - 16)
    py := wt + 16
    PipGui.Show("x" px " y" py " w" PipWidth " h" PipTotalH " NoActivate")

    if !DwmRegisterThumb(PipGui.Hwnd, targetHwnd, &hPipThumb) {
        CleanupPip()
        return false
    }
    UpdatePipThumbnail(true)
    return true
}

UpdatePipThumbnail(force := false) {
    global PipGui, hPipThumb, SignedHwnd, LastPipSrcW, LastPipSrcH, PipHeaderH, PipFooterH
    if (!IsObject(PipGui) || !hPipThumb || !SignedHwnd || !WinExist(SignedHwnd))
        return

    DwmQuerySourceSize(hPipThumb, &srcW, &srcH)
    cRect := GetClientRectPixels(PipGui.Hwnd)
    availH := Max(1, cRect.h - PipHeaderH - PipFooterH)
    if (cRect.w <= 0)
        return

    if (force || srcW != LastPipSrcW || srcH != LastPipSrcH) {
        fit := ComputeAspectFitRect(cRect.w, availH, srcW, srcH)
        destRect := {
            left: fit.left,
            top: PipHeaderH + fit.top,
            right: fit.right,
            bottom: PipHeaderH + fit.bottom
        }
        props := BuildDwmThumbnailProperties(destRect, true, 255, false)
        DwmUpdateThumb(hPipThumb, props)
        LastPipSrcW := srcW
        LastPipSrcH := srcH
    }
}

StartMirrorMode(args*) {
    global CurrentMode, MenuExpanded, MirroredHwnd, MirrorHost, hMirrorThumb, VideosPausedByPanel
    global LastMirrorSrcW, LastMirrorSrcH, LastMirrorVisible

    isAuto := IsAutoArg(args)
    patient := GetPatientMonitor()
    if (patient = 0) {
        UpdateMainButton()
        if !isAuto
            MsgBox("Conecte e estenda o monitor do paciente antes de espelhar.", "Monitor do Paciente")
        return
    }

    targetHwnd := ResolveTargetWindow()
    if !targetHwnd {
        if !isAuto
            MsgBox("Clique primeiro na janela que deseja mostrar ao paciente.", "Monitor do Paciente")
        return
    }

    if (CurrentMode = "assinar") {
        CleanupPip()
        RestoreSignedWindow()
    } else {
        CleanupPip()
    }
    CleanupMirror()

    if (WinGetMinMax(targetHwnd) = -1)
        try WinRestore(targetHwnd)
    if IsWindowCenterOnMonitor(targetHwnd, patient)
        MoveWindowToMonitor(targetHwnd, GetOperatorMonitor(), false)

    if (PlayerHwnd() && !VideosPausedByPanel) {
        SendMediaCommand(47)
        VideosPausedByPanel := true
        SavePausedState()
    }

    MonitorGet(patient, &ml, &mt, &mr, &mb)
    mw := mr - ml
    mh := mb - mt

    MirrorHost := Gui("+AlwaysOnTop +ToolWindow -Caption -DPIScale +E0x08000000", "Espelho Paciente")
    MirrorHost.BackColor := "000000"
    MirrorHost.Show("x" ml " y" mt " w" mw " h" mh " NoActivate")
    DllCall("user32\SetWindowPos", "Ptr", MirrorHost.Hwnd, "Ptr", -1, "Int", ml, "Int", mt, "Int", mw, "Int", mh, "UInt", 0x0010 | 0x0040)

    if !DwmRegisterThumb(MirrorHost.Hwnd, targetHwnd, &hMirrorThumb) {
        CleanupMirror()
        CurrentMode := "pronto"
        UpdateMainButton()
        return
    }

    MirroredHwnd := targetHwnd
    LastMirrorSrcW := 0
    LastMirrorSrcH := 0
    LastMirrorVisible := true
    UpdateMirrorThumbnail(true)

    MenuExpanded := false
    CurrentMode := "espelhar"
    UpdateMainButton()
    try WinActivate(MirroredHwnd)
}

StartSignMode(args*) {
    global CurrentMode, MenuExpanded, SignedHwnd, SignedOrigPos, VideosPausedByPanel

    isAuto := IsAutoArg(args)
    patient := GetPatientMonitor()
    if (patient = 0) {
        UpdateMainButton()
        if !isAuto
            MsgBox("Conecte e estenda o monitor do paciente antes de enviar para assinatura.", "Monitor do Paciente")
        return
    }

    targetHwnd := ResolveTargetWindow()
    if !targetHwnd {
        if !isAuto
            MsgBox("Clique primeiro na janela que deseja enviar para assinatura.", "Monitor do Paciente")
        return
    }

    CleanupMirror()
    CleanupPip()
    if (SignedHwnd && SignedHwnd != targetHwnd && WinExist(SignedHwnd))
        RestoreSignedWindow()

    if (PlayerHwnd() && !VideosPausedByPanel) {
        SendMediaCommand(47)
        VideosPausedByPanel := true
        SavePausedState()
    }

    if (!IsObject(SignedOrigPos) || SignedOrigPos.hwnd != targetHwnd) {
        minmax := WinGetMinMax(targetHwnd)
        if (minmax = -1)
            try WinRestore(targetHwnd)
        WinGetPos(&ox, &oy, &ow, &oh, targetHwnd)
        SignedOrigPos := {hwnd: targetHwnd, x: ox, y: oy, w: ow, h: oh, minmax: (minmax = 1 ? 1 : 0)}
    }

    wasCovering := IsWindowCoveringMonitor(targetHwnd, patient)
    MoveWindowToMonitor(targetHwnd, patient, true)
    Sleep 250

    proc := ""
    try proc := WinGetProcessName(targetHwnd)
    if (IsBrowserProcess(proc) && !wasCovering && WinActive(targetHwnd))
        Send "{F11}"

    SignedHwnd := targetHwnd
    CreatePipGui(targetHwnd)

    MenuExpanded := false
    CurrentMode := "assinar"
    UpdateMainButton()
}

ReturnToVideos(args*) {
    global CurrentMode, MenuExpanded, SignedHwnd
    isAuto := IsAutoArg(args)
    MenuExpanded := false
    CleanupMirror()
    CleanupPip()
    if (CurrentMode = "assinar" || SignedHwnd)
        RestoreSignedWindow()
    StartVideos(isAuto ? "auto" : "")
}

MainAction(*) {
    global CurrentMode
    if (CurrentMode = "espelhar" || CurrentMode = "assinar")
        ReturnToVideos()
    else
        StartMirrorMode()
}

IsMirrorWindowOrChild(hwnd) {
    global MirrorHost
    if !IsObject(MirrorHost)
        return false
    if (hwnd = MirrorHost.Hwnd)
        return true
    ctrl := GuiCtrlFromHwnd(hwnd)
    return (IsObject(ctrl) && ctrl.Gui = MirrorHost)
}

HandleMirrorNoActivate(wParam, lParam, msg, hwnd) {
    if IsMirrorWindowOrChild(hwnd)
        return 4 ; MA_NOACTIVATEANDEAT
}

HandleMirrorPointerActivate(wParam, lParam, msg, hwnd) {
    if IsMirrorWindowOrChild(hwnd)
        return 3 ; PA_NOACTIVATE
}

BlockMirrorContext(wParam, lParam, msg, hwnd) {
    if IsMirrorWindowOrChild(hwnd)
        return 0
}

HandleHandCursor(wParam, lParam, msg, hwnd) {
    global MiniOpenBtn, CloseMenuBtn, ActiveReturnBtn
    static hHand := DllCall("user32\LoadCursor", "Ptr", 0, "Ptr", 32649, "Ptr")
    ctrl := GuiCtrlFromHwnd(wParam)
    if (IsObject(ctrl) && (ctrl = MiniOpenBtn || ctrl = CloseMenuBtn || ctrl = ActiveReturnBtn)) {
        DllCall("user32\SetCursor", "Ptr", hHand)
        return true
    }
}

TrackSelectedWindow() {
    global LastSelectedHwnd, SelectedText
    hwnd := GetActiveHwnd()
    if !IsWindowSelectableHwnd(hwnd)
        return
    try title := WinGetTitle(hwnd)
    catch
        return
    if (hwnd != LastSelectedHwnd) {
        LastSelectedHwnd := hwnd
        if IsObject(SelectedText)
            SelectedText.Value := "  " (title != "" ? SubStr(title, 1, 24) : "(sem titulo)")
    }
}

WatchdogTick() {
    global CurrentMode, MirroredHwnd, SignedHwnd, VideosPausedByPanel

    RefreshMonitorControls()
    TrackSelectedWindow()

    patient := GetPatientMonitor()
    if (patient = 0) {
        if (CurrentMode = "video") {
            hwnd := PlayerHwnd()
            if hwnd {
                try SendMediaCommand(47)
                try WinClose(hwnd)
            }
            VideosPausedByPanel := false
            SavePausedState()
            CurrentMode := "pronto"
            UpdateMainButton()
        } else if (CurrentMode = "espelhar") {
            CleanupMirror()
            CurrentMode := "pronto"
            UpdateMainButton()
        } else if (CurrentMode = "assinar") {
            CleanupPip()
            RestoreSignedWindow()
            CurrentMode := "pronto"
            UpdateMainButton()
        }
        return
    }

    if (CurrentMode = "pronto") {
        EnsureNaturalVideos()
        return
    }

    if (CurrentMode = "espelhar") {
        if (!MirroredHwnd || !WinExist(MirroredHwnd)) {
            ReturnToVideos("auto")
            return
        }
        UpdateMirrorThumbnail()
    } else if (CurrentMode = "assinar") {
        if (!SignedHwnd || !WinExist(SignedHwnd)) {
            ReturnToVideos("auto")
            return
        }
        UpdatePipThumbnail()
    }
}

CheckIdleReturn() {
    global CurrentMode, IdleReturnMinutes, VlcRestartCount, VlcStarting

    if (CurrentMode = "video" && !VlcStarting && !PlayerHwnd()) {
        if (GetPatientMonitor() = 0) {
            CurrentMode := "pronto"
            UpdateMainButton()
            return
        }
        if (VlcRestartCount < 3) {
            VlcRestartCount += 1
            StartVideos("auto")
        } else {
            CurrentMode := "pronto"
            UpdateMainButton()
        }
        return
    }

    if EvaluateIdleReturn(CurrentMode, A_TimeIdlePhysical, IdleReturnMinutes)
        ReturnToVideos("auto")
}

SyncTrayMouseCheck() {
    global MouseLocked, TrayMouseItemName
    try {
        if MouseLocked
            A_TrayMenu.Check(TrayMouseItemName)
        else
            A_TrayMenu.Uncheck(TrayMouseItemName)
    }
}

UpdatePipMouseButton() {
    global PipMouseBtn, MouseLocked
    if IsObject(PipMouseBtn)
        PipMouseBtn.Text := MouseLocked ? "Guiar Mouse" : "Prender Mouse"
}

ApplyMouseLock(*) {
    global MouseLocked
    UpdatePipMouseButton()
    SyncTrayMouseCheck()
    if (MouseLocked && MonitorGetCount() > 1) {
        MonitorGet(GetOperatorMonitor(), &left, &top, &right, &bottom)
        rect := Buffer(16, 0)
        NumPut("Int", left, rect, 0)
        NumPut("Int", top, rect, 4)
        NumPut("Int", right, rect, 8)
        NumPut("Int", bottom, rect, 12)
        DllCall("user32\ClipCursor", "Ptr", rect)
    } else {
        DllCall("user32\ClipCursor", "Ptr", 0)
    }
}

ToggleMouseLock(*) {
    global MouseLocked
    MouseLocked := !MouseLocked
    SaveMouseLockState()
    ApplyMouseLock()
}

IsClickableLabelCtrl(ctrl) {
    global MiniOpenBtn, CloseMenuBtn, ActiveReturnBtn
    return (IsObject(ctrl) && (ctrl = MiniOpenBtn || ctrl = CloseMenuBtn || ctrl = ActiveReturnBtn))
}

DragPanel(wParam, lParam, msg, hwnd) {
    global Panel, MiniPanel, ActiveBadge, PipGui
    for guiObj in [Panel, MiniPanel, ActiveBadge, PipGui] {
        if !IsObject(guiObj)
            continue
        if (hwnd = guiObj.Hwnd) {
            PostMessage(0x00A1, 2, 0, , guiObj.Hwnd)
            return
        }
        ctrl := GuiCtrlFromHwnd(hwnd)
        if (IsObject(ctrl) && (ctrl is Gui.Text) && ctrl.Gui = guiObj && !IsClickableLabelCtrl(ctrl)) {
            PostMessage(0x00A1, 2, 0, , guiObj.Hwnd)
            return
        }
    }
}

SetupTrayMenu() {
    global TrayMonitorSubmenu, TrayMouseItemName
    A_IconTip := "Monitor do Paciente"
    TrayMonitorSubmenu := Menu()

    A_TrayMenu.Delete()
    A_TrayMenu.Add("Abrir Menu Flutuante (Ctrl+Shift+Alt+P)", TogglePanel)
    A_TrayMenu.Add("Espelhar Tela (Ctrl+Shift+Alt+E)", StartMirrorMode)
    A_TrayMenu.Add("Assinar / Toque (Ctrl+Shift+Alt+A)", StartSignMode)
    A_TrayMenu.Add("Voltar ao Normal / Videos (Ctrl+Shift+Alt+B)", ReturnToVideos)
    A_TrayMenu.Add()
    A_TrayMenu.Add(TrayMouseItemName, ToggleMouseLock)
    A_TrayMenu.Add("Monitor do Paciente", TrayMonitorSubmenu)
    A_TrayMenu.Add()
    A_TrayMenu.Add("Sair (Ctrl+Shift+Alt+X)", (*) => ExitApp())
    A_TrayMenu.Default := "Abrir Menu Flutuante (Ctrl+Shift+Alt+P)"
    A_TrayMenu.ClickCount := 1
    SyncTrayMouseCheck()
}

CreatePanel() {
    global Panel, MiniPanel, ActiveBadge, SelectedText, CloseMenuBtn, MainButton, SignButton
    global MiniDragGrip, MiniOpenBtn, ActiveDragGrip, ActiveReturnBtn

    ; 1) Menu Flutuante Abrivel (enxuto: apenas janela selecionada + Espelhar + Assinar)
    Panel := Gui("+AlwaysOnTop +ToolWindow -Caption +Border", "Monitor do Paciente")
    Panel.BackColor := "FFFFFF"
    Panel.MarginX := 0
    Panel.MarginY := 0

    Panel.SetFont("s9 Bold cFFFFFF", "Segoe UI")
    SelectedText := Panel.AddText("x0 y0 w196 h28 +0x200 Background1F2937", "  Clique na janela...")
    CloseMenuBtn := Panel.AddText("x196 y0 w28 h28 Center +0x200 Background1F2937 cD1D5DB", "✕")

    Panel.SetFont("s9 Bold c000000", "Segoe UI")
    MainButton := Panel.AddButton("x10 y38 w204 h36", "ESPELHAR TELA")
    Panel.SetFont("s9 Norm c000000", "Segoe UI")
    SignButton := Panel.AddButton("x10 y80 w204 h36", "ASSINAR (TOQUE)")

    MainButton.OnEvent("Click", MainAction)
    SignButton.OnEvent("Click", StartSignMode)
    CloseMenuBtn.OnEvent("Click", CloseFloatingMenu)
    Panel.OnEvent("Close", CloseFloatingMenu)
    Panel.Show("w224 h126 Hide")

    ; 2) Pilula Discreta Fechada (Estado Natural = Videos passando sozinhos)
    MiniPanel := Gui("+AlwaysOnTop +ToolWindow -Caption +Border", "Monitor")
    MiniPanel.BackColor := "1F2937"
    MiniPanel.MarginX := 0
    MiniPanel.MarginY := 0
    MiniPanel.SetFont("s9 Bold", "Segoe UI")
    MiniDragGrip := MiniPanel.AddText("x0 y0 w20 h32 Center +0x200 Background111827 c9CA3AF", "⋮⋮")
    MiniOpenBtn := MiniPanel.AddText("x20 y0 w102 h32 Center +0x200 Background1F2937 cFFFFFF", "Paciente ▾")
    MiniOpenBtn.OnEvent("Click", OpenFloatingMenu)
    MiniPanel.Show("w122 h32 Hide")

    ; 3) Botao Vermelho Vivo de Excecao Ativa (1 clique volta ao normal / videos)
    ActiveBadge := Gui("+AlwaysOnTop +ToolWindow -Caption +Border", "Tela no Paciente")
    ActiveBadge.BackColor := "D93025"
    ActiveBadge.MarginX := 0
    ActiveBadge.MarginY := 0
    ActiveBadge.SetFont("s9 Bold", "Segoe UI")
    ActiveDragGrip := ActiveBadge.AddText("x0 y0 w20 h36 Center +0x200 BackgroundB3261E cFCA5A5", "⋮⋮")
    ActiveReturnBtn := ActiveBadge.AddText("x20 y0 w196 h36 Center +0x200 BackgroundD93025 cFFFFFF", "■ TELA NO PACIENTE • VOLTAR")
    ActiveReturnBtn.OnEvent("Click", ReturnToVideos)
    ActiveBadge.Show("w216 h36 Hide")

    ShowFloatingGuiAtAnchor(MiniPanel)
}

RegisterHotkeys() {
    Hotkey("^+!e", StartMirrorMode)
    Hotkey("^+!a", StartSignMode)
    Hotkey("^+!v", StartVideos)
    Hotkey("^+!b", ReturnToVideos)
    Hotkey("^+!p", TogglePanel)
    Hotkey("^+!m", ToggleMouseLock)
    Hotkey("^+!x", (*) => ExitApp())
}

OnAppExit(*) {
    global CurrentMode, SignedHwnd
    CleanupMirror()
    CleanupPip()
    if (CurrentMode = "assinar" || SignedHwnd)
        RestoreSignedWindow()
    DllCall("user32\ClipCursor", "Ptr", 0)
}

InitApp() {
    EnableDpiAwareness()
    EnsureAutoStart()
    LoadAppState()
    LoadMonitorPreference()
    SetupTrayMenu()
    CreatePanel()
    RefreshMonitorControls(true)
    UpdateMainButton()
    RegisterHotkeys()

    OnMessage(0x0020, HandleHandCursor)
    OnMessage(0x0021, HandleMirrorNoActivate)
    OnMessage(0x024B, HandleMirrorPointerActivate)
    OnMessage(0x007B, BlockMirrorContext)
    OnMessage(0x0204, BlockMirrorContext)
    OnMessage(0x0201, DragPanel)

    SetTimer(CheckIdleReturn, 1000)
    SetTimer(WatchdogTick, 300)
    SetTimer(ApplyMouseLock, 500)
    OnExit(OnAppExit)

    EnsureNaturalVideos()
}

if (A_LineFile = A_ScriptFullPath)
    InitApp()
