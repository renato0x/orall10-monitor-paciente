#Requires AutoHotkey v2.0
#SingleInstance Force

; Monitor do Paciente v4.0
; - Videos em player nativo embutido (Windows Media Player OCX): sem processo externo, sem dialogo de crash.
; - Espelhar: janela adaptada a proporcao da tela do paciente (16:9) + cursor visivel no paciente.
; - Assinar: janela vai para a tela touch; previa ao vivo no painel do operador.
; - Painel do operador: previa do que o paciente ve, status claro e acoes diretas.
; Atalhos (sem colisao AltGr em teclados ABNT2):
;   Ctrl+Shift+Alt+E = Espelhar janela ativa
;   Ctrl+Shift+Alt+A = Assinatura por toque
;   Ctrl+Shift+Alt+V = Voltar aos videos (forcar/recuperar)
;   Ctrl+Shift+Alt+B = Voltar aos videos
;   Ctrl+Shift+Alt+P = Abrir/recolher painel
;   Ctrl+Shift+Alt+M = Prender/liberar mouse (no modo assinatura: guiar com o mouse)
;   Ctrl+Shift+Alt+X = Sair

global AppVersion := "4.0"
global VideoFolder := "C:\MonitorPaciente\Videos"
global InstalledScript := "C:\MonitorPaciente\App\MonitorPaciente.ahk"
global StateFile := "C:\MonitorPaciente\App\estado.ini"
global VideoExtensions := ["mp4", "m4v", "mov", "wmv", "avi", "mkv", "webm"]

; ---------------------------------------------------------------- estado geral
global CurrentMode := "pronto"          ; pronto | video | espelhar | assinar
global MenuExpanded := false
global MouseLocked := true
global GuidingMouse := false
global LastSelectedHwnd := 0
global IdleReturnMinutes := 15
global ConfiguredPlayer := "auto"
global MirrorFraming := "adaptar"       ; adaptar | preencher | original

; ---------------------------------------------------------------- espelhar
global MirrorSourceType := "window"     ; window | region
global MirroredHwnd := 0
global MirroredOrigPos := ""
global MirrorHost := ""
global hMirrorThumb := 0
global MirrorFit := ""
global MirrorCropRect := ""
global MirrorOriginX := 0
global MirrorOriginY := 0
global LastMirrorSrcW := 0
global LastMirrorSrcH := 0
global LastMirrorVisible := true
global LastMirrorFraming := ""
global MirrorRegion := ""
global RegionSelectGui := ""
global RegionBoxGui := ""
global RegionBoxBorders := []
global RegionBoxBadge := ""
global RegionSelectArmed := false
global RegionDragging := false
global RegionDragStartX := 0
global RegionDragStartY := 0
global RegionSelectBounds := ""
global RegionTargetAspect := 1.7777778
global RegionRestorePanel := false
global RegionScreenDC := 0
global RegionSrcDC := 0
global RegionSrcBmp := 0
global RegionSrcOldBmp := 0
global RegionHostDC := 0
global RegionBackDC := 0
global RegionBackBmp := 0
global RegionBackOldBmp := 0
global CursorOverlay := ""
global CursorBitmap := 0
global CursorTipX := 0
global CursorTipY := 0
global CursorShown := false
global CursorLastX := -99999
global CursorLastY := -99999

; ---------------------------------------------------------------- assinar
global SignedHwnd := 0
global SignedOrigPos := ""

; ---------------------------------------------------------------- player
global PlayerEngine := ""               ; nativo | mpv | vlc | ""
global PlayerGui := ""
global WmpCtrl := ""
global Wmp := ""
global WmpAvailable := -1
global PlaylistSignature := ""
global VideosPausedByPanel := false
global PlayerRestartCount := 0
global PlayerStarting := false
global PlayerLaunchSeq := 0
global LastAutoVideoAttemptTick := 0
global WmpStallSinceTick := 0
global WmpStallCount := 0
global NativeDisabled := false
global NativeDisabledSig := ""
global LastFolderCheckTick := 0

; ---------------------------------------------------------------- monitores
global PreferredPatientMonitorIdx := 0
global PreferredPatientMonitorName := ""
global LastMonitorSignature := ""
global MonitorLayoutChanged := false
global TrayMonitorSubmenu := ""
global TrayMouseItemName := "Prender mouse na tela do atendente"
global TrayFramingItemName := "Adaptar janela a tela do paciente ao espelhar"

; ---------------------------------------------------------------- interface
global UiScale := 1.0
global Panel := ""
global MiniPanel := ""
global UiButtons := Map()
global HoveredBtnHwnd := 0
global WidgetAnchorRightOffset := 16
global WidgetAnchorBottomOffset := 16
global WidgetCustomPos := false
global MiniPosX := 0
global MiniPosY := 0
global LastShownGuiPos := Map()
global hPreviewThumb := 0
global PreviewSrcHwnd := 0
global LastPreviewKey := ""
global LastChipKey := ""

global ChipText := ""
global PreviewFrame := ""
global PreviewCaption := ""
global TargetText := ""
global MainButton := ""
global AreaButton := ""
global SecondaryButton := ""
global MouseButton := ""
global MouseToggleTrack := ""
global MouseToggleKnob := ""
global MouseToggleY := 0
global NextButton := ""
global CollapseButton := ""
global MiniGripBg := ""
global MiniGripDots := []
global MiniDot := ""
global MiniLabel := ""
global MiniOpen := ""

; Layout em unidades logicas (96 DPI); multiplicado por UiScale
global PANEL_W := 340
global PREVIEW_X := 16
global PREVIEW_Y := 84
global PREVIEW_W := 308
global PREVIEW_H := 174
global MINI_W := 200
global MINI_H := 34

; Paleta clinica clara (todos os pares texto/fundo >= 4.5:1)
global C_SURFACE := "F8FAFC"
global C_LAYER := "EEF2F6"
global C_BORDER := "CBD5E1"
global C_TEXT := "0F172A"
global C_TEXT2 := "334155"
global C_MUTED := "475569"
global C_PRIMARY := "0D6B63"
global C_PRIMARY_HOVER := "0A5650"
global C_SECONDARY := "E2E8F0"
global C_SECONDARY_HOVER := "CBD5E1"
global C_DANGER := "B91C1C"
global C_DANGER_HOVER := "991B1B"
global C_DANGER_DEEP := "7F1D1D"
global C_ON_DARK := "FFFFFF"
global C_PREVIEW_BG := "0B1220"
global C_PREVIEW_TEXT := "CBD5E1"
global C_DISABLED_BG := "F1F5F9"
global C_DISABLED_TEXT := "475569"

; ============================================================================
; Configuracao e persistencia
; ============================================================================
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

ReadSetting(section, key, default) {
    global StateFile
    try return IniRead(StateFile, section, key, default)
    return default
}

SaveSetting(section, key, value) {
    global StateFile
    EnsureStateDir(StateFile)
    try IniWrite(value, StateFile, section, key)
}

LoadAppState() {
    global IdleReturnMinutes, MouseLocked, ConfiguredPlayer, MirrorFraming, StateFile
    EnsureStateDir(StateFile)
    rawIdle := ReadSetting("geral", "retorno_ocioso_minutos", String(IdleReturnMinutes))
    if (IsInteger(rawIdle) && Integer(rawIdle) >= 0)
        IdleReturnMinutes := Integer(rawIdle)
    else
        SaveSetting("geral", "retorno_ocioso_minutos", String(IdleReturnMinutes))
    MouseLocked := (ReadSetting("geral", "travar_mouse", "1") != "0")
    cfg := StrLower(Trim(ReadSetting("videos", "player", "auto")))
    ConfiguredPlayer := (cfg = "mpv" || cfg = "vlc" || cfg = "nativo") ? cfg : "auto"
    fr := StrLower(Trim(ReadSetting("espelho", "enquadramento", "adaptar")))
    MirrorFraming := (fr = "original" || fr = "preencher") ? fr : "adaptar"
}

LoadMonitorPreference() {
    global PreferredPatientMonitorIdx, PreferredPatientMonitorName
    rawIdx := ReadSetting("monitores", "paciente_indice", "0")
    PreferredPatientMonitorIdx := IsInteger(rawIdx) ? Integer(rawIdx) : 0
    PreferredPatientMonitorName := ReadSetting("monitores", "paciente_nome", "")
}

SaveMonitorPreference(idx, name := "") {
    global PreferredPatientMonitorIdx, PreferredPatientMonitorName
    PreferredPatientMonitorIdx := idx
    PreferredPatientMonitorName := name
    SaveSetting("monitores", "paciente_indice", String(idx))
    SaveSetting("monitores", "paciente_nome", name)
}

LoadWidgetPos() {
    global WidgetCustomPos, MiniPosX, MiniPosY
    if (ReadSetting("painel", "personalizado", "0") != "1")
        return
    rx := ReadSetting("painel", "x", "")
    ry := ReadSetting("painel", "y", "")
    if (IsInteger(rx) && IsInteger(ry)) {
        WidgetCustomPos := true
        MiniPosX := Integer(rx)
        MiniPosY := Integer(ry)
    }
}

SaveWidgetPos() {
    global WidgetCustomPos, MiniPosX, MiniPosY
    if !WidgetCustomPos
        return
    SaveSetting("painel", "personalizado", "1")
    SaveSetting("painel", "x", String(MiniPosX))
    SaveSetting("painel", "y", String(MiniPosY))
}

; ============================================================================
; Monitores
; ============================================================================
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
    sig := MonitorGetCount() "|" GetOperatorMonitor()
    Loop MonitorGetCount() {
        MonitorGet(A_Index, &l, &t, &r, &b)
        sig .= "|" l "," t "," r "," b
    }
    for name in GetMonitorNames()
        sig .= "|" name
    return sig
}

RefreshMonitorControls(force := false) {
    global LastMonitorSignature, TrayMonitorSubmenu, PlayerRestartCount, MonitorLayoutChanged
    global PreferredPatientMonitorIdx, PreferredPatientMonitorName
    sig := BuildMonitorSignature()
    if (!force && sig = LastMonitorSignature)
        return
    if (!force && LastMonitorSignature != "")
        MonitorLayoutChanged := true
    LastMonitorSignature := sig
    PlayerRestartCount := 0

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
    global MonitorLayoutChanged
    SaveMonitorPreference(idx, mName)
    RefreshMonitorControls(true)
    MonitorLayoutChanged := true
}

; ============================================================================
; DWM thumbnails
; ============================================================================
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

ComputeAspectCropRect(srcW, srcH, destW, destH) {
    srcW := Max(1, Integer(srcW))
    srcH := Max(1, Integer(srcH))
    if (destW <= 0 || destH <= 0)
        return {left: 0, top: 0, right: srcW, bottom: srcH}
    srcAspect := srcW / srcH
    destAspect := destW / destH
    if (Abs(srcAspect - destAspect) < 0.001)
        return {left: 0, top: 0, right: srcW, bottom: srcH}
    if (srcAspect > destAspect) {
        cropH := srcH
        cropW := Max(1, Min(srcW, Round(srcH * destAspect)))
        left := Floor((srcW - cropW) / 2)
        return {left: left, top: 0, right: left + cropW, bottom: srcH}
    }
    cropW := srcW
    cropH := Max(1, Min(srcH, Round(srcW / destAspect)))
    top := Floor((srcH - cropH) / 2)
    return {left: 0, top: top, right: srcW, bottom: top + cropH}
}

ComputeRegionSelectionRect(startX, startY, curX, curY, monL, monT, monR, monB, snapAspect := false, targetAspect := 1.7777778) {
    sx := Max(monL, Min(monR, Integer(startX)))
    sy := Max(monT, Min(monB, Integer(startY)))
    cx := Max(monL, Min(monR, Integer(curX)))
    cy := Max(monT, Min(monB, Integer(curY)))
    dx := cx - sx
    dy := cy - sy
    if (!snapAspect || targetAspect <= 0) {
        return {x: Min(sx, cx), y: Min(sy, cy), w: Abs(dx), h: Abs(dy)}
    }
    dirX := (dx >= 0) ? 1 : -1
    dirY := (dy >= 0) ? 1 : -1
    maxW := (dirX > 0) ? (monR - sx) : (sx - monL)
    maxH := (dirY > 0) ? (monB - sy) : (sy - monT)
    rawW := Abs(dx)
    rawH := Abs(dy)
    if (rawW = 0 && rawH = 0)
        return {x: sx, y: sy, w: 0, h: 0}
    if (rawW >= rawH * targetAspect) {
        w := rawW
        h := Round(w / targetAspect)
    } else {
        h := rawH
        w := Round(h * targetAspect)
    }
    if (w > maxW) {
        w := maxW
        h := Round(w / targetAspect)
    }
    if (h > maxH) {
        h := maxH
        w := Round(h * targetAspect)
    }
    x := (dirX > 0) ? sx : (sx - w)
    y := (dirY > 0) ? sy : (sy - h)
    return {x: x, y: y, w: w, h: h}
}

; Maior retangulo de janela cuja AREA CLIENTE tem a proporcao da tela do paciente,
; dentro da area de trabalho do operador. Elimina as faixas pretas no espelho.
ComputeAdaptedWindowRect(workL, workT, workR, workB, destW, destH, chromeW := 0, chromeH := 0) {
    aspect := (destW > 0 && destH > 0) ? destW / destH : 16 / 9
    workW := workR - workL
    workH := workB - workT
    availW := Max(1, workW - chromeW)
    availH := Max(1, workH - chromeH)
    if (availW / availH > aspect) {
        ch := availH
        cw := Round(ch * aspect)
    } else {
        cw := availW
        ch := Round(cw / aspect)
    }
    w := cw + chromeW
    h := ch + chromeH
    x := workL + Floor((workW - w) / 2)
    y := workT + Floor((workH - h) / 2)
    return {x: x, y: y, w: w, h: h, clientW: cw, clientH: ch}
}

; Mapeia um ponto da janela de origem (tela do operador) para a imagem no paciente.
MapPointToRect(px, py, srcRect, destRect) {
    srcW := srcRect.right - srcRect.left
    srcH := srcRect.bottom - srcRect.top
    destW := destRect.right - destRect.left
    destH := destRect.bottom - destRect.top
    if (srcW <= 0 || srcH <= 0 || destW <= 0 || destH <= 0)
        return {visible: false, x: 0, y: 0}
    if (px < srcRect.left || px >= srcRect.right || py < srcRect.top || py >= srcRect.bottom)
        return {visible: false, x: 0, y: 0}
    nx := (px - srcRect.left) / srcW
    ny := (py - srcRect.top) / srcH
    return {visible: true, x: Round(destRect.left + nx * destW), y: Round(destRect.top + ny * destH)}
}

GetClientRectPixels(hwnd) {
    rect := Buffer(16, 0)
    if !DllCall("user32\GetClientRect", "Ptr", hwnd, "Ptr", rect, "Int")
        return {w: 0, h: 0}
    return {w: NumGet(rect, 8, "Int") - NumGet(rect, 0, "Int"), h: NumGet(rect, 12, "Int") - NumGet(rect, 4, "Int")}
}

GetClientScreenRect(hwnd) {
    c := GetClientRectPixels(hwnd)
    pt := Buffer(8, 0)
    DllCall("user32\ClientToScreen", "Ptr", hwnd, "Ptr", pt)
    x := NumGet(pt, 0, "Int")
    y := NumGet(pt, 4, "Int")
    return {left: x, top: y, right: x + c.w, bottom: y + c.h}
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
    if (DllCall("dwmapi\DwmQueryThumbnailSourceSize", "Ptr", hThumb, "Ptr", sz, "Int") != 0)
        return false
    srcW := NumGet(sz, 0, "Int")
    srcH := NumGet(sz, 4, "Int")
    return true
}

DwmUpdateThumb(hThumb, propsBuf) {
    if !hThumb
        return false
    return (DllCall("dwmapi\DwmUpdateThumbnailProperties", "Ptr", hThumb, "Ptr", propsBuf, "Int") = 0)
}

; ============================================================================
; Janelas
; ============================================================================
IsBrowserProcess(proc) {
    static browsers := Map("chrome.exe", true, "msedge.exe", true, "firefox.exe", true, "brave.exe", true, "opera.exe", true, "vivaldi.exe", true)
    return browsers.Has(StrLower(Trim(proc)))
}

IsSelectableWindow(hwnd, ownHwnds, title, proc, className, style, exStyle, ownerHwnd) {
    static blockedClasses := Map(
        "Shell_TrayWnd", true, "Shell_SecondaryTrayWnd", true, "Progman", true, "WorkerW", true,
        "NotifyIconOverflowWindow", true, "Windows.UI.Core.CoreWindow", true, "XamlExplorerHostIslandWindow", true,
        "MultitaskingViewFrame", true, "TaskListThumbnailWnd", true, "#32770", true, "#32768", true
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

; Janela principal valida de um player externo (nunca o dialogo "VLC crash reporting").
IsValidPlayerWindow(hwnd, proc, className, title, style) {
    if (!hwnd)
        return false
    if !(style & 0x10000000)
        return false
    if (style & 0x40000000)
        return false
    if (className = "#32770")
        return false
    procLower := StrLower(proc)
    if ((procLower = "vlc.exe" || procLower = "mpv.exe") && (style & 0x80000000) && !(style & 0x00010000))
        return false
    t := StrLower(title)
    if (InStr(t, "crash report") || InStr(t, "ooops"))
        return false
    return true
}

EvaluateIdleReturn(mode, idleMs, timeoutMinutes) {
    if ((mode != "espelhar" && mode != "assinar") || timeoutMinutes <= 0)
        return false
    return (idleMs >= timeoutMinutes * 60000)
}

GetOwnGuiHwnds() {
    global Panel, MiniPanel, MirrorHost, PlayerGui, CursorOverlay, RegionSelectGui, RegionBoxGui
    hwnds := []
    for g in [Panel, MiniPanel, MirrorHost, PlayerGui, CursorOverlay, RegionSelectGui, RegionBoxGui] {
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
    for h in [LastSelectedHwnd, MirroredHwnd, SignedHwnd] {
        if (h && IsWindowSelectableHwnd(h))
            return h
    }
    return 0
}

IsWindowShown(guiObj) {
    return (IsObject(guiObj) && WinExist("ahk_id " guiObj.Hwnd) && (WinGetStyle("ahk_id " guiObj.Hwnd) & 0x10000000))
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

IsPointOverWindow(px, py, hwnd) {
    hit := DllCall("user32\WindowFromPoint", "Int64", (py << 32) | (px & 0xFFFFFFFF), "Ptr")
    if !hit
        return false
    if (DllCall("user32\GetAncestor", "Ptr", hit, "UInt", 2, "Ptr") = hwnd)
        return true
    return (DllCall("user32\GetAncestor", "Ptr", hit, "UInt", 3, "Ptr") = hwnd)
}

ShowHint(text) {
    ToolTip(text)
    SetTimer(() => ToolTip(), -2800)
}

; ============================================================================
; Player de video
; ============================================================================
SelectPlayerEngine(hasWmp, hasMpv, hasVlc, hasIncompatibleExt := false, configured := "auto") {
    if (hasIncompatibleExt is String) {
        configured := hasIncompatibleExt
        hasIncompatibleExt := false
    }
    cfg := StrLower(Trim(configured))
    if (cfg = "vlc")
        return hasVlc ? "vlc" : (hasWmp ? "nativo" : (hasMpv ? "mpv" : ""))
    if (cfg = "mpv")
        return hasMpv ? "mpv" : (hasWmp ? "nativo" : "")
    if (cfg = "nativo")
        return hasWmp ? "nativo" : (hasMpv ? "mpv" : "")
    if (hasIncompatibleExt && hasMpv)
        return "mpv"
    if hasWmp
        return "nativo"
    if hasMpv
        return "mpv"
    return ""
}

HasIncompatibleVideoExt() {
    global VideoFolder
    if !DirExist(VideoFolder)
        return false
    for ext in ["mkv", "webm"] {
        Loop Files, VideoFolder "\*." ext
            return true
    }
    return false
}

FindVlc() {
    for path in [A_ProgramFiles "\VideoLAN\VLC\vlc.exe", EnvGet("ProgramFiles(x86)") "\VideoLAN\VLC\vlc.exe"] {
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

GetVideoFolderSignature() {
    global VideoFolder, VideoExtensions
    sig := ""
    if !DirExist(VideoFolder)
        return sig
    for ext in VideoExtensions {
        Loop Files, VideoFolder "\*." ext
            sig .= A_LoopFileName ":" A_LoopFileSize ":" A_LoopFileTimeModified ";"
    }
    return sig
}

HasVideos() {
    return (GetVideoFolderSignature() != "")
}

BuildVideoList() {
    global VideoFolder, VideoExtensions
    files := []
    if !DirExist(VideoFolder)
        return files
    for ext in VideoExtensions {
        Loop Files, VideoFolder "\*." ext
            files.Push(A_LoopFileFullPath)
    }
    i := files.Length
    while (i > 1) {
        j := Random(1, i)
        tmp := files[i]
        files[i] := files[j]
        files[j] := tmp
        i -= 1
    }
    return files
}

EnsureNativePlayer() {
    global PlayerGui, WmpCtrl, Wmp, WmpAvailable
    if IsObject(Wmp)
        return true
    if (WmpAvailable = 0)
        return false
    try {
        PlayerGui := Gui("+AlwaysOnTop +ToolWindow -Caption -DPIScale +E0x08000000", "Monitor do Paciente - Videos")
        PlayerGui.BackColor := "000000"
        PlayerGui.MarginX := 0
        PlayerGui.MarginY := 0
        WmpCtrl := PlayerGui.AddActiveX("x0 y0 w640 h360", "WMPlayer.OCX")
        Wmp := WmpCtrl.Value
        Wmp.uiMode := "none"
        Wmp.stretchToFit := true
        Wmp.enableContextMenu := false
        Wmp.settings.enableErrorDialogs := false
        Wmp.settings.invokeURLs := false
        Wmp.settings.autoStart := false
        Wmp.settings.setMode("loop", true)
        WmpCtrl.Enabled := false   ; toque/clique no video nao faz nada
        WmpAvailable := 1
        return true
    } catch {
        try PlayerGui.Destroy()
        PlayerGui := "", WmpCtrl := "", Wmp := ""
        WmpAvailable := 0
        return false
    }
}

DestroyNativePlayer() {
    global PlayerGui, WmpCtrl, Wmp, WmpAvailable, PlaylistSignature
    if IsObject(Wmp) {
        try Wmp.controls.stop()
        try Wmp.close()
    }
    if IsObject(PlayerGui)
        try PlayerGui.Destroy()
    PlayerGui := "", WmpCtrl := "", Wmp := ""
    PlaylistSignature := ""
    if (WmpAvailable = 1)
        WmpAvailable := -1
}

LoadNativePlaylist() {
    global Wmp
    files := BuildVideoList()
    if !files.Length
        return false
    try {
        pl := Wmp.newPlaylist("MonitorPaciente", "")
        for f in files
            pl.appendItem(Wmp.newMedia(f))
        Wmp.currentPlaylist := pl
        return true
    }
    return false
}

ShowNativePlayer(patient) {
    global PlayerGui, WmpCtrl
    if (!IsObject(PlayerGui) || patient < 1 || patient > MonitorGetCount())
        return false
    MonitorGet(patient, &l, &t, &r, &b)
    w := r - l, h := b - t
    try WmpCtrl.Move(0, 0, w, h)
    PlayerGui.Show("x" l " y" t " w" w " h" h " NoActivate")
    return true
}

StartNativeVideos(patient) {
    global Wmp, PlayerEngine, VideosPausedByPanel, PlaylistSignature, WmpStallSinceTick
    if !EnsureNativePlayer()
        return false
    sig := GetVideoFolderSignature()
    count := 0
    try count := Wmp.currentPlaylist.count
    if (count = 0 || sig != PlaylistSignature) {
        if !LoadNativePlaylist()
            return false
        PlaylistSignature := sig
    }
    ShowNativePlayer(patient)
    try Wmp.controls.play()
    VideosPausedByPanel := false
    WmpStallSinceTick := 0
    PlayerEngine := "nativo"
    return true
}

ClearVlcCrashDump() {
    try FileDelete(A_AppData "\vlc\crashdump")
}

GetExternalPlayerHwnd(targetExe := "") {
    exes := (targetExe != "") ? [targetExe] : ["mpv.exe", "vlc.exe"]
    for exe in exes {
        for hwnd in WinGetList("ahk_exe " exe) {
            try {
                cls := WinGetClass(hwnd)
                title := WinGetTitle(hwnd)
                style := WinGetStyle(hwnd)
            } catch {
                continue
            }
            if IsValidPlayerWindow(hwnd, exe, cls, title, style)
                return hwnd
        }
    }
    return 0
}

CloseCrashDialogs() {
    for hwnd in WinGetList("ahk_exe vlc.exe") {
        try {
            cls := WinGetClass(hwnd)
            title := WinGetTitle(hwnd)
            style := WinGetStyle(hwnd)
        } catch {
            continue
        }
        if !IsValidPlayerWindow(hwnd, "vlc.exe", cls, title, style)
            try WinClose(hwnd)
    }
}

CloseExternalPlayers() {
    for exe in ["mpv.exe", "vlc.exe"] {
        for hwnd in WinGetList("ahk_exe " exe)
            try WinClose(hwnd)
        Loop 10 {
            if !ProcessExist(exe)
                break
            Sleep 100
        }
        while ProcessExist(exe) {
            ProcessClose(exe)
            Sleep 50
            if (A_Index > 10)
                break
        }
    }
}

StartExternalVideos(engine, patient) {
    global PlayerStarting, PlayerLaunchSeq, PlayerEngine, VideoFolder
    exeName := (engine = "mpv") ? "mpv.exe" : "vlc.exe"
    exe := (engine = "mpv") ? FindMpv() : FindVlc()
    if (exe = "")
        return false
    if GetExternalPlayerHwnd(exeName) {
        PlayerEngine := engine
        return true
    }
    prevActive := GetActiveHwnd()
    PlayerStarting := true
    PlayerLaunchSeq += 1
    mySeq := PlayerLaunchSeq
    screenIdx := patient - 1
    if (engine = "mpv") {
        args := '--fs --fs-screen=' screenIdx ' --no-config --hwdec=no --osc=no --osd-level=0'
            . ' --no-input-default-bindings --input-ipc-server=\\.\pipe\mpv-monitor --shuffle --loop-playlist=inf'
            . ' "' VideoFolder '"'
    } else {
        ClearVlcCrashDump()
        args := '--ignore-config --no-qt-privacy-ask --no-qt-error-dialogs --avcodec-hw=none --vout=direct3d9'
            . ' --random --loop --no-video-title-show "' VideoFolder '"'
    }
    try Run('"' exe '" ' args)
    catch {
        PlayerStarting := false
        return false
    }
    foundHwnd := 0
    aborted := false
    Loop 40 {
        if (mySeq != PlayerLaunchSeq || GetPatientMonitor() = 0) {
            aborted := true
            break
        }
        foundHwnd := GetExternalPlayerHwnd(exeName)
        if foundHwnd
            break
        Sleep 250
    }
    if (!aborted && foundHwnd && engine = "vlc") {
        MoveWindowToMonitor(foundHwnd, patient, false)
        Sleep 150
        if (mySeq != PlayerLaunchSeq || GetPatientMonitor() = 0) {
            aborted := true
        } else {
            try WinActivate(foundHwnd)
            if WinActive(foundHwnd)
                Send "f"
        }
    }
    if (aborted) {
        CloseExternalPlayers()
        PlayerStarting := false
        return false
    }
    if (prevActive && WinExist(prevActive))
        try WinActivate(prevActive)
    PlayerStarting := false
    if foundHwnd {
        PlayerEngine := engine
        return true
    }
    return false
}

ResolvePlayerEngine() {
    global NativeDisabled, WmpAvailable, ConfiguredPlayer
    hasWmp := false
    if !NativeDisabled
        hasWmp := (WmpAvailable = 1) || EnsureNativePlayer()
    return SelectPlayerEngine(hasWmp, FindMpv() != "", FindVlc() != "", HasIncompatibleVideoExt(), ConfiguredPlayer)
}

PausePlayerForMode() {
    global PlayerEngine, Wmp, PlayerGui, VideosPausedByPanel, PlayerLaunchSeq
    PlayerLaunchSeq += 1
    if (PlayerEngine = "nativo") {
        if IsObject(Wmp)
            try Wmp.controls.pause()
        if IsObject(PlayerGui)
            try PlayerGui.Hide()
        VideosPausedByPanel := true
    } else if (PlayerEngine = "mpv" || PlayerEngine = "vlc") {
        CloseExternalPlayers()
    }
}

StopVideosForDisconnect() {
    global PlayerEngine, Wmp, PlayerGui, VideosPausedByPanel, PlayerLaunchSeq
    PlayerLaunchSeq += 1
    if (PlayerEngine = "nativo") {
        if IsObject(Wmp)
            try Wmp.controls.pause()
        if IsObject(PlayerGui)
            try PlayerGui.Hide()
        VideosPausedByPanel := false
    } else if (PlayerEngine = "mpv" || PlayerEngine = "vlc") {
        CloseExternalPlayers()
    }
}

PlayerNext(*) {
    global PlayerEngine, Wmp
    if (PlayerEngine = "nativo" && IsObject(Wmp)) {
        try Wmp.controls.next()
        try Wmp.controls.play()
    } else if (PlayerEngine = "mpv") {
        MpvCommand('{"command":["playlist-next"]}')
    }
    SetTimer(() => RefreshDynamicUi(), -400)
}

GetCurrentVideoName() {
    global PlayerEngine, Wmp
    name := ""
    if (PlayerEngine = "nativo" && IsObject(Wmp)) {
        try name := Wmp.currentMedia.name
    } else if (h := GetExternalPlayerHwnd()) {
        try name := WinGetTitle(h)
    }
    return (name = "") ? "carregando..." : SubStr(name, 1, 46)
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
    global CurrentMode, PlayerStarting, PlayerRestartCount, LastAutoVideoAttemptTick, NativeDisabled, NativeDisabledSig
    if (CurrentMode != "pronto" || PlayerStarting || PlayerRestartCount >= 3)
        return
    if (GetPatientMonitor() = 0)
        return
    sig := GetVideoFolderSignature()
    if (sig = "")
        return
    if (NativeDisabled && sig != NativeDisabledSig)
        NativeDisabled := false
    now := A_TickCount
    if (LastAutoVideoAttemptTick > 0 && (now - LastAutoVideoAttemptTick) < 5000)
        return
    LastAutoVideoAttemptTick := now
    StartVideos("auto")
}

StartVideos(args*) {
    global CurrentMode, MenuExpanded, PlayerRestartCount, PlayerEngine, VideoFolder
    isAuto := IsAutoArg(args)
    if !isAuto {
        PlayerRestartCount := 0
        MenuExpanded := false
    }
    EndPatientModes()

    patient := GetPatientMonitor()
    if (patient = 0) {
        CurrentMode := "pronto"
        UpdateUi()
        if !isAuto
            ShowHint("Conecte o monitor do paciente (Win+P > Estender).")
        return false
    }
    if !HasVideos() {
        CurrentMode := "pronto"
        UpdateUi()
        if !isAuto
            ShowHint("Coloque os videos em " VideoFolder)
        return false
    }

    engine := ResolvePlayerEngine()
    if (engine != PlayerEngine && (PlayerEngine = "mpv" || PlayerEngine = "vlc"))
        CloseExternalPlayers()
    ok := false
    if (engine = "nativo")
        ok := StartNativeVideos(patient)
    else if (engine != "")
        ok := StartExternalVideos(engine, patient)
    else if !isAuto
        ShowHint("Nenhum reprodutor de video disponivel neste computador.")

    CurrentMode := ok ? "video" : "pronto"
    UpdateUi()
    return ok
}

ReturnToVideos(args*) {
    global MenuExpanded
    MenuExpanded := false
    return StartVideos(args*)
}

CheckVideoHealth() {
    global PlayerEngine, Wmp, PlayerGui, CurrentMode, WmpStallSinceTick, WmpStallCount, NativeDisabled, NativeDisabledSig
    global PlaylistSignature, LastFolderCheckTick, PlayerStarting, PlayerRestartCount, MonitorLayoutChanged
    now := A_TickCount
    if (PlayerEngine = "nativo") {
        if !IsObject(Wmp) {
            CurrentMode := "pronto"
            UpdateUi()
            return
        }
        if (!IsWindowShown(PlayerGui) || MonitorLayoutChanged)
            ShowNativePlayer(GetPatientMonitor())
        if (now - LastFolderCheckTick > 10000) {
            LastFolderCheckTick := now
            if (GetVideoFolderSignature() != PlaylistSignature) {
                StartVideos("auto")
                return
            }
        }
        st := 0
        try st := Wmp.playState
        if (st = 3) {
            WmpStallSinceTick := 0
            WmpStallCount := 0
            return
        }
        if !WmpStallSinceTick {
            WmpStallSinceTick := now
            return
        }
        busy := (st = 6 || st = 7 || st = 9 || st = 11)
        if (now - WmpStallSinceTick < (busy ? 8000 : 2500))
            return
        WmpStallSinceTick := 0
        WmpStallCount += 1
        if (WmpStallCount > 8) {
            ; nenhum arquivo reproduz no player nativo: tenta outro reprodutor
            NativeDisabled := true
            NativeDisabledSig := GetVideoFolderSignature()
            WmpStallCount := 0
            try Wmp.controls.stop()
            try PlayerGui.Hide()
            PlayerEngine := ""
            CurrentMode := "pronto"
            StartVideos("auto")
            return
        }
        if (st = 2) {
            try Wmp.controls.play()
        } else {
            try Wmp.controls.next()
            try Wmp.controls.play()
        }
        return
    }
    CloseCrashDialogs()
    if (!PlayerStarting && !GetExternalPlayerHwnd()) {
        if (PlayerRestartCount < 3) {
            PlayerRestartCount += 1
            StartVideos("auto")
        } else {
            CurrentMode := "pronto"
            UpdateUi()
        }
    }
}

; ============================================================================
; Espelhar (janela fica com o operador; copia ao vivo no paciente + cursor)
; ============================================================================
StartMirrorMode(args*) {
    isAuto := IsAutoArg(args)
    if !GetPatientMonitor() {
        if !isAuto
            ShowHint("Conecte o monitor do paciente (Win+P > Estender).")
        return false
    }
    target := ResolveTargetWindow()
    if !target {
        if !isAuto
            ShowHint("Clique primeiro na janela que deseja mostrar ao paciente.")
        return false
    }
    return BeginMirror(target)
}

BeginMirror(target) {
    global MirrorSourceType, MirroredHwnd, MirrorHost, hMirrorThumb, MirrorOriginX, MirrorOriginY, MirrorFraming, MirrorCropRect
    global LastMirrorSrcW, LastMirrorSrcH, LastMirrorVisible, LastMirrorFraming, MenuExpanded, CurrentMode
    patient := GetPatientMonitor()
    if (!patient || !target || !WinExist(target))
        return false
    EndPatientModes()
    PausePlayerForMode()

    if (WinGetMinMax(target) = -1)
        try WinRestore(target)
    if IsWindowCenterOnMonitor(target, patient)
        MoveWindowToMonitor(target, GetOperatorMonitor(), false)

    MirrorSourceType := "window"
    MirrorCropRect := ""
    MirroredHwnd := target
    if (MirrorFraming = "adaptar")
        AdaptMirroredWindow(patient)

    MonitorGet(patient, &ml, &mt, &mr, &mb)
    MirrorOriginX := ml
    MirrorOriginY := mt
    MirrorHost := Gui("+AlwaysOnTop +ToolWindow -Caption -DPIScale +E0x08000000", "Espelho Paciente")
    MirrorHost.BackColor := "000000"
    MirrorHost.Show("x" ml " y" mt " w" (mr - ml) " h" (mb - mt) " NoActivate")

    if !DwmRegisterThumb(MirrorHost.Hwnd, target, &hMirrorThumb) {
        CleanupMirror()
        StartVideos("auto")
        return false
    }
    LastMirrorSrcW := 0
    LastMirrorSrcH := 0
    LastMirrorVisible := true
    LastMirrorFraming := ""
    UpdateMirrorThumbnail(true)
    CreateCursorOverlay(mb - mt)
    SetTimer(UpdateMirrorCursor, 15)

    MenuExpanded := false
    CurrentMode := "espelhar"
    UpdateUi()
    try WinActivate(target)
    return true
}

GetRegionCursorScreenPos(&cx, &cy) {
    pt := Buffer(8, 0)
    DllCall("user32\GetCursorPos", "Ptr", pt)
    cx := NumGet(pt, 0, "Int")
    cy := NumGet(pt, 4, "Int")
}

StartRegionMirrorMode(args*) {
    global RegionSelectGui, RegionBoxGui, RegionBoxBorders, RegionBoxBadge
    global RegionSelectArmed, RegionDragging, RegionSelectBounds, RegionTargetAspect, RegionRestorePanel
    global Panel, MiniPanel, C_PRIMARY, C_ON_DARK, C_TEXT
    isAuto := IsAutoArg(args)
    patient := GetPatientMonitor()
    if !patient {
        if !isAuto
            ShowHint("Conecte o monitor do paciente (Win+P > Estender).")
        return false
    }
    DestroyRegionSelectionUi(false)

    opMon := GetOperatorMonitor()
    MonitorGet(opMon, &ol, &ot, &oright, &ob)
    MonitorGet(patient, &pl, &pt, &pr, &pb)
    RegionSelectBounds := {l: ol, t: ot, r: oright, b: ob}
    RegionTargetAspect := ((pr - pl) > 0 && (pb - pt) > 0) ? ((pr - pl) / (pb - pt)) : (16 / 9)

    RegionRestorePanel := IsWindowShown(Panel)
    if IsObject(Panel)
        Panel.Hide()
    if IsObject(MiniPanel)
        MiniPanel.Hide()

    RegionSelectGui := Gui("+AlwaysOnTop +ToolWindow -Caption -DPIScale", "Selecionar Área para Espelhar")
    RegionSelectGui.BackColor := "0F172A"
    RegionSelectGui.MarginX := 0
    RegionSelectGui.MarginY := 0
    bannerW := Min(oright - ol - 32, Px(520))
    bannerX := Max(16, Floor(((oright - ol) - bannerW) / 2))
    RegionSelectGui.SetFont("s9 Bold c" C_ON_DARK, "Segoe UI")
    RegionSelectGui.AddText("x" bannerX " y" Px(18) " w" bannerW " h" Px(34) " Center +0x200 Background0F172A", "Arraste para selecionar a área  ·  Shift: 16:9  ·  Esc ou botão direito: cancelar")
    RegionSelectGui.OnEvent("Close", (*) => CancelRegionSelection())
    RegionSelectGui.OnEvent("Escape", (*) => CancelRegionSelection())
    RegionSelectGui.Show("x" ol " y" ot " w" (oright - ol) " h" (ob - ot))
    WinSetTransparent(95, "ahk_id " RegionSelectGui.Hwnd)

    RegionBoxGui := Gui("+AlwaysOnTop +ToolWindow -Caption -DPIScale +E0x08000000 +E0x20", "Seleção de Área")
    RegionBoxGui.BackColor := "FF00FF"
    RegionBoxGui.MarginX := 0
    RegionBoxGui.MarginY := 0
    bTop := RegionBoxGui.AddText("x0 y0 w1 h3 Background14B8A6")
    bBot := RegionBoxGui.AddText("x0 y0 w1 h3 Background14B8A6")
    bLeft := RegionBoxGui.AddText("x0 y0 w3 h1 Background14B8A6")
    bRight := RegionBoxGui.AddText("x0 y0 w3 h1 Background14B8A6")
    RegionBoxGui.SetFont("s8 Bold c" C_ON_DARK, "Segoe UI")
    RegionBoxBadge := RegionBoxGui.AddText("x6 y6 w140 h22 Center +0x200 Background0F172A", "")
    RegionBoxBorders := [bTop, bBot, bLeft, bRight]
    RegionBoxGui.Show("x-32000 y-32000 w10 h10 NoActivate Hide")
    prevDHW := DetectHiddenWindows(true)
    WinSetTransColor("FF00FF", "ahk_id " RegionBoxGui.Hwnd)
    DetectHiddenWindows(prevDHW)

    RegionDragging := false
    RegionSelectArmed := false
    try WinActivate("ahk_id " RegionSelectGui.Hwnd)
    RegionSelectArmed := true
    return true
}

UpdateRegionSelectionVisual(rect, snapAspect) {
    global RegionBoxGui, RegionBoxBorders, RegionBoxBadge
    if (!IsObject(RegionBoxGui) || RegionBoxBorders.Length < 4)
        return
    if (rect.w < 4 || rect.h < 4) {
        RegionBoxGui.Hide()
        return
    }
    bw := 3
    w := rect.w, h := rect.h
    RegionBoxBorders[1].Move(0, 0, w, bw)
    RegionBoxBorders[2].Move(0, Max(0, h - bw), w, bw)
    RegionBoxBorders[3].Move(0, 0, bw, h)
    RegionBoxBorders[4].Move(Max(0, w - bw), 0, bw, h)
    badgeText := w " × " h (snapAspect ? "  ·  16:9" : "")
    SetCtrlText(RegionBoxBadge, badgeText)
    badgeW := Min(Max(84, w - 12), Px(150))
    badgeH := Px(22)
    if (w >= 96 && h >= 36) {
        RegionBoxBadge.Move(6, 6, badgeW, badgeH)
        RegionBoxBadge.Visible := true
    } else {
        RegionBoxBadge.Visible := false
    }
    RegionBoxGui.Show("x" rect.x " y" rect.y " w" w " h" h " NoActivate")
    DllCall("user32\SetWindowPos", "Ptr", RegionBoxGui.Hwnd, "Ptr", -1, "Int", rect.x, "Int", rect.y, "Int", w, "Int", h, "UInt", 0x0010 | 0x0040)
}

RefreshRegionSelectionDrag() {
    global RegionDragging, RegionSelectGui, RegionDragStartX, RegionDragStartY, RegionSelectBounds, RegionTargetAspect
    if (!RegionDragging || !IsObject(RegionSelectGui) || !IsObject(RegionSelectBounds))
        return
    GetRegionCursorScreenPos(&cx, &cy)
    snap := GetKeyState("Shift", "P")
    rect := ComputeRegionSelectionRect(RegionDragStartX, RegionDragStartY, cx, cy, RegionSelectBounds.l, RegionSelectBounds.t, RegionSelectBounds.r, RegionSelectBounds.b, snap, RegionTargetAspect)
    UpdateRegionSelectionVisual(rect, snap)
}

DestroyRegionSelectionUi(restoreUi := true) {
    global RegionSelectGui, RegionBoxGui, RegionBoxBorders, RegionBoxBadge
    global RegionSelectArmed, RegionDragging, RegionRestorePanel, MenuExpanded
    RegionSelectArmed := false
    if RegionDragging {
        RegionDragging := false
        try DllCall("user32\ReleaseCapture")
    }
    SetTimer(RefreshRegionSelectionDrag, 0)
    if IsObject(RegionBoxGui)
        try RegionBoxGui.Destroy()
    RegionBoxGui := ""
    RegionBoxBorders := []
    RegionBoxBadge := ""
    if IsObject(RegionSelectGui)
        try RegionSelectGui.Destroy()
    RegionSelectGui := ""
    if (restoreUi) {
        MenuExpanded := RegionRestorePanel
        RegionRestorePanel := false
        SyncWidgetState()
    }
}

CancelRegionSelection(hint := "") {
    if !IsObject(RegionSelectGui)
        return
    DestroyRegionSelectionUi(true)
    if (hint != "")
        ShowHint(hint)
}

CheckRegionFocusLoss() {
    global RegionSelectGui, RegionSelectArmed
    if (!RegionSelectArmed || !IsObject(RegionSelectGui))
        return
    active := GetActiveHwnd()
    if (active != RegionSelectGui.Hwnd)
        CancelRegionSelection()
}

IsRegionSelectHwnd(hwnd) {
    global RegionSelectGui
    if !IsObject(RegionSelectGui)
        return false
    return (hwnd = RegionSelectGui.Hwnd || DllCall("user32\IsChild", "Ptr", RegionSelectGui.Hwnd, "Ptr", hwnd))
}

HandleRegionLButtonDown(wParam, lParam, msg, hwnd) {
    global RegionSelectGui, RegionDragging, RegionDragStartX, RegionDragStartY, RegionSelectBounds
    if !IsRegionSelectHwnd(hwnd)
        return
    GetRegionCursorScreenPos(&cx, &cy)
    RegionDragStartX := Max(RegionSelectBounds.l, Min(RegionSelectBounds.r, cx))
    RegionDragStartY := Max(RegionSelectBounds.t, Min(RegionSelectBounds.b, cy))
    RegionDragging := true
    DllCall("user32\SetCapture", "Ptr", RegionSelectGui.Hwnd)
    SetTimer(RefreshRegionSelectionDrag, 16)
    RefreshRegionSelectionDrag()
    return 0
}

HandleRegionMouseMove(wParam, lParam, msg, hwnd) {
    if (!IsObject(RegionSelectGui) || !RegionDragging)
        return
    RefreshRegionSelectionDrag()
    return 0
}

HandleRegionLButtonUp(wParam, lParam, msg, hwnd) {
    global RegionSelectGui, RegionDragging, RegionDragStartX, RegionDragStartY, RegionSelectBounds, RegionTargetAspect
    if (!IsObject(RegionSelectGui) || !RegionDragging)
        return
    RegionDragging := false
    SetTimer(RefreshRegionSelectionDrag, 0)
    try DllCall("user32\ReleaseCapture")
    GetRegionCursorScreenPos(&cx, &cy)
    snap := GetKeyState("Shift", "P")
    rect := ComputeRegionSelectionRect(RegionDragStartX, RegionDragStartY, cx, cy, RegionSelectBounds.l, RegionSelectBounds.t, RegionSelectBounds.r, RegionSelectBounds.b, snap, RegionTargetAspect)
    DestroyRegionSelectionUi(false)
    if (rect.w < 64 || rect.h < 64) {
        global RegionRestorePanel, MenuExpanded
        MenuExpanded := RegionRestorePanel
        RegionRestorePanel := false
        SyncWidgetState()
        ShowHint("Seleção cancelada (arraste uma área de pelo menos 64×64 px).")
        return 0
    }
    BeginRegionMirror(rect)
    return 0
}

HandleRegionRButtonDown(wParam, lParam, msg, hwnd) {
    if !IsRegionSelectHwnd(hwnd)
        return
    CancelRegionSelection()
    return 0
}

HandleRegionKeyDown(wParam, lParam, msg, hwnd) {
    if !IsRegionSelectHwnd(hwnd)
        return
    if (wParam = 27) {
        CancelRegionSelection()
        return 0
    }
    if (wParam = 16 && RegionDragging)
        RefreshRegionSelectionDrag()
}

HandleRegionKeyUp(wParam, lParam, msg, hwnd) {
    if (IsRegionSelectHwnd(hwnd) && wParam = 16 && RegionDragging)
        RefreshRegionSelectionDrag()
}

HandleRegionActivate(wParam, lParam, msg, hwnd) {
    global RegionSelectGui, RegionSelectArmed
    if (RegionSelectArmed && IsObject(RegionSelectGui) && hwnd = RegionSelectGui.Hwnd && (wParam & 0xFFFF) = 0)
        SetTimer(CheckRegionFocusLoss, -30)
}

BeginRegionMirror(regionRect) {
    global MirrorSourceType, MirrorRegion, MirrorCropRect, MirroredHwnd, MirrorHost, MirrorFit, MirrorOriginX, MirrorOriginY
    global RegionScreenDC, RegionSrcDC, RegionSrcBmp, RegionSrcOldBmp, RegionHostDC, RegionBackDC, RegionBackBmp, RegionBackOldBmp
    global LastMirrorVisible, MenuExpanded, CurrentMode, RegionRestorePanel
    patient := GetPatientMonitor()
    if (!patient || !IsObject(regionRect) || regionRect.w < 64 || regionRect.h < 64)
        return false
    RegionRestorePanel := false
    EndPatientModes()
    PausePlayerForMode()

    MirrorSourceType := "region"
    MirrorRegion := {x: Integer(regionRect.x), y: Integer(regionRect.y), w: Integer(regionRect.w), h: Integer(regionRect.h)}
    MirrorCropRect := ""
    MirroredHwnd := 0

    MonitorGet(patient, &ml, &mt, &mr, &mb)
    MirrorOriginX := ml
    MirrorOriginY := mt
    MirrorHost := Gui("+AlwaysOnTop +ToolWindow -Caption -DPIScale +E0x08000000", "Espelho Paciente")
    MirrorHost.BackColor := "000000"
    MirrorHost.Show("x" ml " y" mt " w" (mr - ml) " h" (mb - mt) " NoActivate")

    host := GetClientRectPixels(MirrorHost.Hwnd)
    MirrorFit := ComputeAspectFitRect(host.w, host.h, MirrorRegion.w, MirrorRegion.h)
    fitW := Max(1, MirrorFit.right - MirrorFit.left)
    fitH := Max(1, MirrorFit.bottom - MirrorFit.top)

    RegionScreenDC := DllCall("user32\GetDC", "Ptr", 0, "Ptr")
    RegionSrcDC := DllCall("gdi32\CreateCompatibleDC", "Ptr", RegionScreenDC, "Ptr")
    RegionSrcBmp := DllCall("gdi32\CreateCompatibleBitmap", "Ptr", RegionScreenDC, "Int", MirrorRegion.w, "Int", MirrorRegion.h, "Ptr")
    RegionSrcOldBmp := DllCall("gdi32\SelectObject", "Ptr", RegionSrcDC, "Ptr", RegionSrcBmp, "Ptr")

    RegionHostDC := DllCall("user32\GetDC", "Ptr", MirrorHost.Hwnd, "Ptr")
    RegionBackDC := DllCall("gdi32\CreateCompatibleDC", "Ptr", RegionHostDC, "Ptr")
    RegionBackBmp := DllCall("gdi32\CreateCompatibleBitmap", "Ptr", RegionHostDC, "Int", fitW, "Int", fitH, "Ptr")
    RegionBackOldBmp := DllCall("gdi32\SelectObject", "Ptr", RegionBackDC, "Ptr", RegionBackBmp, "Ptr")
    DllCall("gdi32\SetStretchBltMode", "Ptr", RegionBackDC, "Int", 4) ; HALFTONE
    DllCall("gdi32\SetBrushOrgEx", "Ptr", RegionBackDC, "Int", 0, "Int", 0, "Ptr", 0)

    LastMirrorVisible := true
    UpdateRegionMirrorFrame()
    SetTimer(UpdateRegionMirrorFrame, 33)
    CreateCursorOverlay(mb - mt)
    SetTimer(UpdateMirrorCursor, 15)

    MenuExpanded := false
    CurrentMode := "espelhar"
    UpdateUi()
    return true
}

UpdateRegionMirrorFrame() {
    global CurrentMode, MirrorSourceType, MirrorHost, MirrorRegion, MirrorFit
    global RegionScreenDC, RegionSrcDC, RegionHostDC, RegionBackDC
    if (CurrentMode != "espelhar" || MirrorSourceType != "region" || !IsObject(MirrorHost) || !IsObject(MirrorRegion) || !IsObject(MirrorFit))
        return
    if (!RegionScreenDC || !RegionSrcDC || !RegionHostDC || !RegionBackDC)
        return
    fitW := Max(1, MirrorFit.right - MirrorFit.left)
    fitH := Max(1, MirrorFit.bottom - MirrorFit.top)
    DllCall("gdi32\BitBlt", "Ptr", RegionSrcDC, "Int", 0, "Int", 0, "Int", MirrorRegion.w, "Int", MirrorRegion.h, "Ptr", RegionScreenDC, "Int", MirrorRegion.x, "Int", MirrorRegion.y, "UInt", 0x00CC0020)
    DllCall("gdi32\StretchBlt", "Ptr", RegionBackDC, "Int", 0, "Int", 0, "Int", fitW, "Int", fitH, "Ptr", RegionSrcDC, "Int", 0, "Int", 0, "Int", MirrorRegion.w, "Int", MirrorRegion.h, "UInt", 0x00CC0020)
    DllCall("gdi32\BitBlt", "Ptr", RegionHostDC, "Int", MirrorFit.left, "Int", MirrorFit.top, "Int", fitW, "Int", fitH, "Ptr", RegionBackDC, "Int", 0, "Int", 0, "UInt", 0x00CC0020)
}

CleanupRegionMirrorResources() {
    global RegionScreenDC, RegionSrcDC, RegionSrcBmp, RegionSrcOldBmp
    global RegionHostDC, RegionBackDC, RegionBackBmp, RegionBackOldBmp, MirrorHost, MirrorRegion
    SetTimer(UpdateRegionMirrorFrame, 0)
    if RegionBackDC {
        if RegionBackOldBmp
            DllCall("gdi32\SelectObject", "Ptr", RegionBackDC, "Ptr", RegionBackOldBmp)
        if RegionBackBmp
            DllCall("gdi32\DeleteObject", "Ptr", RegionBackBmp)
        DllCall("gdi32\DeleteDC", "Ptr", RegionBackDC)
    }
    if RegionSrcDC {
        if RegionSrcOldBmp
            DllCall("gdi32\SelectObject", "Ptr", RegionSrcDC, "Ptr", RegionSrcOldBmp)
        if RegionSrcBmp
            DllCall("gdi32\DeleteObject", "Ptr", RegionSrcBmp)
        DllCall("gdi32\DeleteDC", "Ptr", RegionSrcDC)
    }
    if (RegionHostDC && IsObject(MirrorHost))
        DllCall("user32\ReleaseDC", "Ptr", MirrorHost.Hwnd, "Ptr", RegionHostDC)
    if RegionScreenDC
        DllCall("user32\ReleaseDC", "Ptr", 0, "Ptr", RegionScreenDC)
    RegionScreenDC := 0
    RegionSrcDC := 0
    RegionSrcBmp := 0
    RegionSrcOldBmp := 0
    RegionHostDC := 0
    RegionBackDC := 0
    RegionBackBmp := 0
    RegionBackOldBmp := 0
    MirrorRegion := ""
}

AdaptMirroredWindow(patient) {
    global MirroredHwnd, MirroredOrigPos
    hwnd := MirroredHwnd
    if (!hwnd || !WinExist(hwnd) || !patient)
        return false
    if !(WinGetStyle(hwnd) & 0x00040000)   ; janela sem borda redimensionavel: so ajusta a imagem
        return false
    mm := WinGetMinMax(hwnd)
    if (!IsObject(MirroredOrigPos) || MirroredOrigPos.hwnd != hwnd) {
        if (mm = 1)
            try WinRestore(hwnd)
        WinGetPos(&ox, &oy, &ow, &oh, hwnd)
        MirroredOrigPos := {hwnd: hwnd, x: ox, y: oy, w: ow, h: oh, minmax: (mm = 1 ? 1 : 0)}
    } else if (mm = 1) {
        try WinRestore(hwnd)
    }
    WinGetPos(&x, &y, &w, &h, hwnd)
    c := GetClientRectPixels(hwnd)
    MonitorGetWorkArea(GetOperatorMonitor(), &l, &t, &r, &b)
    MonitorGet(patient, &pl, &pt, &pr, &pb)
    rect := ComputeAdaptedWindowRect(l, t, r, b, pr - pl, pb - pt, w - c.w, h - c.h)
    try WinMove(rect.x, rect.y, rect.w, rect.h, hwnd)
    return true
}

RestoreMirroredWindow() {
    global MirroredOrigPos
    orig := MirroredOrigPos
    MirroredOrigPos := ""
    if (!IsObject(orig) || !WinExist(orig.hwnd))
        return
    try WinRestore(orig.hwnd)
    try WinMove(orig.x, orig.y, orig.w, orig.h, orig.hwnd)
    if (orig.minmax = 1)
        try WinMaximize(orig.hwnd)
}

ToggleMirrorFraming(*) {
    global MirrorFraming, CurrentMode, MirroredHwnd, MirrorSourceType
    if (MirrorFraming = "adaptar")
        MirrorFraming := "preencher"
    else if (MirrorFraming = "preencher")
        MirrorFraming := "original"
    else
        MirrorFraming := "adaptar"
    SaveSetting("espelho", "enquadramento", MirrorFraming)
    if (CurrentMode = "espelhar" && MirrorSourceType = "window" && MirroredHwnd) {
        if (MirrorFraming = "adaptar")
            AdaptMirroredWindow(GetPatientMonitor())
        else
            RestoreMirroredWindow()
        Sleep 80
        UpdateMirrorThumbnail(true)
    }
    SyncTrayChecks()
    UpdateUi()
}

UpdateMirrorThumbnail(force := false) {
    global MirrorHost, hMirrorThumb, MirroredHwnd, MirrorFit, MirrorCropRect, MirrorFraming
    global LastMirrorSrcW, LastMirrorSrcH, LastMirrorVisible, LastMirrorFraming
    if (!IsObject(MirrorHost) || !hMirrorThumb || !MirroredHwnd || !WinExist(MirroredHwnd))
        return
    if (WinGetMinMax(MirroredHwnd) = -1) {
        if (force || LastMirrorVisible) {
            DwmUpdateThumb(hMirrorThumb, BuildDwmThumbnailProperties({left: 0, top: 0, right: 1, bottom: 1}, false, 0, true))
            LastMirrorVisible := false
        }
        return
    }
    c := GetClientRectPixels(MirroredHwnd)
    if (c.w <= 0 || c.h <= 0)
        return
    if (!force && LastMirrorVisible && c.w = LastMirrorSrcW && c.h = LastMirrorSrcH && MirrorFraming = LastMirrorFraming)
        return
    host := GetClientRectPixels(MirrorHost.Hwnd)
    if (MirrorFraming = "preencher") {
        MirrorCropRect := ComputeAspectCropRect(c.w, c.h, host.w, host.h)
        MirrorFit := {left: 0, top: 0, right: host.w, bottom: host.h}
        DwmUpdateThumb(hMirrorThumb, BuildDwmThumbnailProperties(MirrorFit, true, 255, true, MirrorCropRect))
    } else {
        MirrorCropRect := ""
        MirrorFit := ComputeAspectFitRect(host.w, host.h, c.w, c.h)
        DwmUpdateThumb(hMirrorThumb, BuildDwmThumbnailProperties(MirrorFit, true, 255, true))
    }
    LastMirrorSrcW := c.w
    LastMirrorSrcH := c.h
    LastMirrorVisible := true
    LastMirrorFraming := MirrorFraming
}

; Desenha o ponteiro (seta + anel de destaque) num bitmap com cor-chave magenta.
BuildPointerBitmap(s) {
    ringR := Round(15 * s)
    ringW := Max(2, Round(2.5 * s))
    tip := ringR + ringW
    arrowW := Round(12 * s)
    arrowH := Round(20 * s)
    w := tip + Max(ringR + ringW, arrowW + 2) + 1
    h := tip + Max(ringR + ringW, arrowH + 2) + 1

    hdcScreen := DllCall("user32\GetDC", "Ptr", 0, "Ptr")
    hdc := DllCall("gdi32\CreateCompatibleDC", "Ptr", hdcScreen, "Ptr")
    hbm := DllCall("gdi32\CreateCompatibleBitmap", "Ptr", hdcScreen, "Int", w, "Int", h, "Ptr")
    DllCall("user32\ReleaseDC", "Ptr", 0, "Ptr", hdcScreen)
    oldBmp := DllCall("gdi32\SelectObject", "Ptr", hdc, "Ptr", hbm, "Ptr")

    rc := Buffer(16, 0)
    NumPut("Int", w, rc, 8)
    NumPut("Int", h, rc, 12)
    keyBrush := DllCall("gdi32\CreateSolidBrush", "UInt", 0xFF00FF, "Ptr")
    DllCall("user32\FillRect", "Ptr", hdc, "Ptr", rc, "Ptr", keyBrush)

    ringPen := DllCall("gdi32\CreatePen", "Int", 0, "Int", ringW, "UInt", 0x88940D, "Ptr")   ; teal 0D9488 (BGR)
    oldPen := DllCall("gdi32\SelectObject", "Ptr", hdc, "Ptr", ringPen, "Ptr")
    oldBrush := DllCall("gdi32\SelectObject", "Ptr", hdc, "Ptr", DllCall("gdi32\GetStockObject", "Int", 5, "Ptr"), "Ptr")
    DllCall("gdi32\Ellipse", "Ptr", hdc, "Int", tip - ringR, "Int", tip - ringR, "Int", tip + ringR, "Int", tip + ringR)

    pts := [[0, 0], [0, 16], [4, 12.5], [7, 19], [9.5, 18], [6.5, 11.5], [11.5, 11.5]]
    poly := Buffer(8 * pts.Length, 0)
    for i, p in pts {
        NumPut("Int", tip + Round(p[1] * s), poly, (i - 1) * 8)
        NumPut("Int", tip + Round(p[2] * s), poly, (i - 1) * 8 + 4)
    }
    arrowPen := DllCall("gdi32\CreatePen", "Int", 0, "Int", Max(1, Round(1.2 * s)), "UInt", 0x000000, "Ptr")
    whiteBrush := DllCall("gdi32\CreateSolidBrush", "UInt", 0xFFFFFF, "Ptr")
    DllCall("gdi32\SelectObject", "Ptr", hdc, "Ptr", arrowPen, "Ptr")
    DllCall("gdi32\SelectObject", "Ptr", hdc, "Ptr", whiteBrush, "Ptr")
    DllCall("gdi32\Polygon", "Ptr", hdc, "Ptr", poly, "Int", pts.Length)

    DllCall("gdi32\SelectObject", "Ptr", hdc, "Ptr", oldPen, "Ptr")
    DllCall("gdi32\SelectObject", "Ptr", hdc, "Ptr", oldBrush, "Ptr")
    DllCall("gdi32\SelectObject", "Ptr", hdc, "Ptr", oldBmp, "Ptr")
    for obj in [ringPen, arrowPen, keyBrush, whiteBrush]
        DllCall("gdi32\DeleteObject", "Ptr", obj)
    DllCall("gdi32\DeleteDC", "Ptr", hdc)
    return {hbm: hbm, w: w, h: h, tipX: tip, tipY: tip}
}

CreateCursorOverlay(monitorH) {
    global CursorOverlay, CursorBitmap, CursorTipX, CursorTipY, CursorShown, CursorLastX, CursorLastY
    DestroyCursorOverlay()
    s := Max(1.0, monitorH / 1080 * 1.6)
    img := BuildPointerBitmap(s)
    CursorOverlay := Gui("+AlwaysOnTop +ToolWindow -Caption -DPIScale +E0x08000000 +E0x20", "Cursor Paciente")
    CursorOverlay.BackColor := "FF00FF"
    CursorOverlay.MarginX := 0
    CursorOverlay.MarginY := 0
    CursorOverlay.AddPicture("x0 y0 w" img.w " h" img.h, "HBITMAP:*" img.hbm)
    CursorOverlay.Show("x-32000 y-32000 w" img.w " h" img.h " NoActivate Hide")
    prevDHW := DetectHiddenWindows(true)
    WinSetTransColor("FF00FF 240", "ahk_id " CursorOverlay.Hwnd)
    DetectHiddenWindows(prevDHW)
    CursorBitmap := img.hbm
    CursorTipX := img.tipX
    CursorTipY := img.tipY
    CursorShown := false
    CursorLastX := -99999
    CursorLastY := -99999
}

HideCursorOverlay() {
    global CursorOverlay, CursorShown
    if (CursorShown && IsObject(CursorOverlay))
        try CursorOverlay.Hide()
    CursorShown := false
}

DestroyCursorOverlay() {
    global CursorOverlay, CursorBitmap, CursorShown
    if IsObject(CursorOverlay)
        try CursorOverlay.Destroy()
    CursorOverlay := ""
    if CursorBitmap
        DllCall("gdi32\DeleteObject", "Ptr", CursorBitmap)
    CursorBitmap := 0
    CursorShown := false
}

UpdateMirrorCursor() {
    global CurrentMode, MirrorSourceType, MirrorRegion, CursorOverlay, MirroredHwnd, MirrorFit, MirrorCropRect, MirrorFraming
    global MirrorOriginX, MirrorOriginY, CursorTipX, CursorTipY, CursorShown, CursorLastX, CursorLastY, LastMirrorVisible
    if (CurrentMode != "espelhar" || !IsObject(CursorOverlay) || !IsObject(MirrorFit) || !LastMirrorVisible) {
        HideCursorOverlay()
        return
    }
    ci := Buffer(A_PtrSize = 8 ? 24 : 20, 0)
    NumPut("UInt", ci.Size, ci, 0)
    if (!DllCall("user32\GetCursorInfo", "Ptr", ci) || !(NumGet(ci, 4, "UInt") & 1)) {
        HideCursorOverlay()
        return
    }
    off := (A_PtrSize = 8) ? 16 : 12
    cx := NumGet(ci, off, "Int")
    cy := NumGet(ci, off + 4, "Int")
    if (MirrorSourceType = "region") {
        if !IsObject(MirrorRegion) {
            HideCursorOverlay()
            return
        }
        src := {left: MirrorRegion.x, top: MirrorRegion.y, right: MirrorRegion.x + MirrorRegion.w, bottom: MirrorRegion.y + MirrorRegion.h}
    } else {
        if (!MirroredHwnd || !WinExist(MirroredHwnd) || !IsPointOverWindow(cx, cy, MirroredHwnd)) {
            HideCursorOverlay()
            return
        }
        src := GetClientScreenRect(MirroredHwnd)
        if (MirrorFraming = "preencher" && IsObject(MirrorCropRect)) {
            src := {
                left: src.left + MirrorCropRect.left,
                top: src.top + MirrorCropRect.top,
                right: src.left + MirrorCropRect.right,
                bottom: src.top + MirrorCropRect.bottom
            }
        }
    }
    dest := {left: MirrorOriginX + MirrorFit.left, top: MirrorOriginY + MirrorFit.top, right: MirrorOriginX + MirrorFit.right, bottom: MirrorOriginY + MirrorFit.bottom}
    m := MapPointToRect(cx, cy, src, dest)
    if !m.visible {
        HideCursorOverlay()
        return
    }
    x := m.x - CursorTipX
    y := m.y - CursorTipY
    if (!CursorShown || x != CursorLastX || y != CursorLastY) {
        DllCall("user32\SetWindowPos", "Ptr", CursorOverlay.Hwnd, "Ptr", -1, "Int", x, "Int", y, "Int", 0, "Int", 0, "UInt", 0x0001 | 0x0010 | 0x0040)
        CursorShown := true
        CursorLastX := x
        CursorLastY := y
    }
}

CleanupMirror() {
    global MirrorHost, hMirrorThumb, MirroredHwnd, MirrorFit, MirrorCropRect, MirrorSourceType
    global LastMirrorSrcW, LastMirrorSrcH, LastMirrorVisible, LastMirrorFraming
    SetTimer(UpdateMirrorCursor, 0)
    CleanupRegionMirrorResources()
    DestroyCursorOverlay()
    DwmUnregisterThumb(&hMirrorThumb)
    if IsObject(MirrorHost) {
        try MirrorHost.Destroy()
        MirrorHost := ""
    }
    RestoreMirroredWindow()
    MirroredHwnd := 0
    MirrorFit := ""
    MirrorCropRect := ""
    MirrorSourceType := "window"
    LastMirrorSrcW := 0
    LastMirrorSrcH := 0
    LastMirrorVisible := true
    LastMirrorFraming := ""
}

; ============================================================================
; Assinar (janela vai para a tela touch; previa ao vivo no painel)
; ============================================================================
StartSignMode(args*) {
    isAuto := IsAutoArg(args)
    if !GetPatientMonitor() {
        if !isAuto
            ShowHint("Conecte o monitor do paciente (Win+P > Estender).")
        return false
    }
    target := ResolveTargetWindow()
    if !target {
        if !isAuto
            ShowHint("Clique primeiro na janela que o paciente vai assinar.")
        return false
    }
    return BeginSign(target)
}

BeginSign(target) {
    global SignedHwnd, SignedOrigPos, MenuExpanded, CurrentMode
    patient := GetPatientMonitor()
    if (!patient || !target || !WinExist(target))
        return false
    EndPatientModes()
    PausePlayerForMode()

    minmax := WinGetMinMax(target)
    if (minmax = -1)
        try WinRestore(target)
    WinGetPos(&ox, &oy, &ow, &oh, target)
    SignedOrigPos := {hwnd: target, x: ox, y: oy, w: ow, h: oh, minmax: (minmax = 1 ? 1 : 0)}

    wasCovering := IsWindowCoveringMonitor(target, patient)
    MoveWindowToMonitor(target, patient, true)
    Sleep 250
    proc := ""
    try proc := WinGetProcessName(target)
    if (IsBrowserProcess(proc) && !wasCovering && WinActive(target))
        Send "{F11}"

    SignedHwnd := target
    MenuExpanded := true
    CurrentMode := "assinar"
    UpdateUi()
    return true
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

ToggleGuideMouse(*) {
    global GuidingMouse
    GuidingMouse := !GuidingMouse
    ApplyMouseLock()
    UpdateUi()
}

EndPatientModes() {
    global SignedHwnd, GuidingMouse
    CleanupMirror()
    if SignedHwnd
        RestoreSignedWindow()
    GuidingMouse := false
}

MainAction(*) {
    global CurrentMode
    if (CurrentMode = "espelhar" || CurrentMode = "assinar")
        ReturnToVideos()
    else
        StartMirrorMode()
}

OnSecondaryAction(*) {
    global CurrentMode, MirrorSourceType
    if (CurrentMode = "espelhar") {
        if (MirrorSourceType = "region")
            StartRegionMirrorMode()
        else
            ToggleMirrorFraming()
    } else if (CurrentMode = "assinar") {
        ToggleGuideMouse()
    } else {
        StartSignMode()
    }
}

; ============================================================================
; Protecao de toque/foco nas janelas do paciente
; ============================================================================
IsShieldedWindow(hwnd) {
    global MirrorHost, PlayerGui
    for g in [MirrorHost, PlayerGui] {
        if !IsObject(g)
            continue
        if (hwnd = g.Hwnd || DllCall("user32\IsChild", "Ptr", g.Hwnd, "Ptr", hwnd))
            return true
    }
    return false
}

HandleShieldNoActivate(wParam, lParam, msg, hwnd) {
    if IsShieldedWindow(hwnd)
        return 4 ; MA_NOACTIVATEANDEAT
}

HandleShieldPointerActivate(wParam, lParam, msg, hwnd) {
    if IsShieldedWindow(hwnd)
        return 3 ; PA_NOACTIVATE
}

BlockShieldContext(wParam, lParam, msg, hwnd) {
    if IsShieldedWindow(hwnd)
        return 0
}

; ============================================================================
; Mouse
; ============================================================================
ApplyMouseLock(*) {
    global MouseLocked, GuidingMouse
    if (MouseLocked && !GuidingMouse && MonitorGetCount() > 1) {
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
    global MouseLocked, GuidingMouse
    MouseLocked := !MouseLocked
    GuidingMouse := false
    SaveSetting("geral", "travar_mouse", MouseLocked ? "1" : "0")
    ApplyMouseLock()
    SyncTrayChecks()
    UpdateUi()
}

HotkeyMouse(*) {
    global CurrentMode
    if (CurrentMode = "assinar")
        ToggleGuideMouse()
    else
        ToggleMouseLock()
}

; ============================================================================
; Interface do operador
; ============================================================================
Px(v) {
    global UiScale
    return Round(v * UiScale)
}

PosOpt(x, y, w, h) {
    return "x" Px(x) " y" Px(y) " w" Px(w) " h" Px(h)
}

SetCtrlText(ctrl, text) {
    if (IsObject(ctrl) && ctrl.Value != text)
        ctrl.Value := text
}

AddUiButton(guiObj, opts, text, bg, hover, fg, handler, align := "Center") {
    global UiButtons
    alignOpt := (align = "Left") ? "" : " Center"
    ctrl := guiObj.AddText(opts alignOpt " +0x200 Background" bg " c" fg, text)
    UiButtons[ctrl.Hwnd] := {ctrl: ctrl, bg: bg, hover: hover, fg: fg, enabled: true, painted: bg "|" fg}
    ctrl.OnEvent("Click", UiButtonClicked.Bind(handler))
    return ctrl
}

UiButtonClicked(handler, ctrl, *) {
    global UiButtons
    if (UiButtons.Has(ctrl.Hwnd) && UiButtons[ctrl.Hwnd].enabled)
        handler()
}

PaintUiButton(hwnd, hovered) {
    global UiButtons
    if !UiButtons.Has(hwnd)
        return
    info := UiButtons[hwnd]
    bg := !info.enabled ? C_DISABLED_BG : (hovered ? info.hover : info.bg)
    fg := !info.enabled ? C_DISABLED_TEXT : info.fg
    key := bg "|" fg
    if (info.painted = key)
        return
    info.painted := key
    info.ctrl.Opt("Background" bg)
    info.ctrl.SetFont("c" fg)
    info.ctrl.Redraw()
}

StyleUiButton(ctrl, text, bg, hover, fg, enabled := true) {
    global UiButtons, HoveredBtnHwnd
    if (!IsObject(ctrl) || !UiButtons.Has(ctrl.Hwnd))
        return
    info := UiButtons[ctrl.Hwnd]
    info.bg := bg
    info.hover := hover
    info.fg := fg
    info.enabled := enabled
    SetCtrlText(ctrl, text)
    PaintUiButton(ctrl.Hwnd, enabled && HoveredBtnHwnd = ctrl.Hwnd)
}

HandleSetCursor(wParam, lParam, msg, hwnd) {
    global UiButtons, HoveredBtnHwnd, MiniGripBg, MiniGripDots
    static hHand := DllCall("user32\LoadCursor", "Ptr", 0, "Ptr", 32649, "Ptr")
    static hCross := DllCall("user32\LoadCursor", "Ptr", 0, "Ptr", 32515, "Ptr")
    static hMove := DllCall("user32\LoadCursor", "Ptr", 0, "Ptr", 32646, "Ptr")
    if IsRegionSelectHwnd(wParam) {
        DllCall("user32\SetCursor", "Ptr", hCross)
        return true
    }
    if (IsObject(MiniGripBg) && wParam = MiniGripBg.Hwnd) {
        DllCall("user32\SetCursor", "Ptr", hMove)
        return true
    }
    if IsToggleSwitchCtrl(GuiCtrlFromHwnd(wParam)) {
        DllCall("user32\SetCursor", "Ptr", hHand)
        return true
    }
    for d in MiniGripDots {
        if (IsObject(d) && wParam = d.Hwnd) {
            DllCall("user32\SetCursor", "Ptr", hMove)
            return true
        }
    }
    if !UiButtons.Has(wParam)
        return
    if (HoveredBtnHwnd != wParam) {
        prev := HoveredBtnHwnd
        HoveredBtnHwnd := wParam
        if prev
            PaintUiButton(prev, false)
        PaintUiButton(wParam, UiButtons[wParam].enabled)
        SetTimer(CheckHoverLeave, 60)
    }
    if UiButtons[wParam].enabled {
        DllCall("user32\SetCursor", "Ptr", hHand)
        return true
    }
}

CheckHoverLeave() {
    global HoveredBtnHwnd
    MouseGetPos(, , , &ctrlHwnd, 2)
    if (ctrlHwnd != HoveredBtnHwnd) {
        prev := HoveredBtnHwnd
        HoveredBtnHwnd := 0
        if prev
            PaintUiButton(prev, false)
        SetTimer(CheckHoverLeave, 0)
    }
}

StatusInfoForMode(mode, connected, hasVideos) {
    if !connected
        return {label: "Sem 2ª tela", bg: "E2E8F0", fg: "334155", dot: "94A3B8"}
    if (mode = "video")
        return {label: "Vídeos", bg: "DCFCE7", fg: "166534", dot: "16A34A"}
    if (mode = "espelhar")
        return {label: "Espelhando", bg: "E0F2FE", fg: "075985", dot: "0284C7"}
    if (mode = "assinar")
        return {label: "Assinatura", bg: "FEF3C7", fg: "92400E", dot: "D97706"}
    if !hasVideos
        return {label: "Sem vídeos", bg: "FEF3C7", fg: "92400E", dot: "D97706"}
    return {label: "Pronto", bg: "E2E8F0", fg: "334155", dot: "94A3B8"}
}

CreatePanel() {
    global Panel, MiniPanel, UiScale, ChipText, PreviewFrame, PreviewCaption, TargetText
    global MainButton, AreaButton, SecondaryButton, MouseButton, NextButton, CollapseButton
    global MiniGripBg, MiniGripDots, MiniGripSep, MiniDot, MiniLabel, MiniOpen
    UiScale := Max(1.0, A_ScreenDPI / 96)
    W := PANEL_W

    Panel := Gui("+AlwaysOnTop +ToolWindow -Caption +Border -DPIScale +E0x08000000", "Monitor do Paciente")
    Panel.BackColor := C_SURFACE
    Panel.MarginX := 0
    Panel.MarginY := 0

    ; Cabecalho (arrastavel)
    Panel.SetFont("s10 Bold c" C_TEXT, "Segoe UI")
    Panel.AddText(PosOpt(0, 0, 16, 44) " Background" C_LAYER)
    Panel.AddText(PosOpt(16, 0, W - 16 - 96, 44) " +0x200 Background" C_LAYER, "Tela do Paciente")
    Panel.SetFont("s9 Norm", "Segoe UI")
    CollapseButton := AddUiButton(Panel, PosOpt(W - 96, 0, 96, 44), "Recolher", C_LAYER, C_SECONDARY, C_TEXT2, CloseFloatingMenu)
    Panel.AddText(PosOpt(0, 44, W, 1) " Background" C_BORDER)

    ; Status
    Panel.SetFont("s9 Norm c" C_MUTED, "Segoe UI")
    Panel.AddText(PosOpt(16, 54, 196, 22) " +0x200", "O que o paciente está vendo")
    Panel.SetFont("s8 Bold", "Segoe UI")
    ChipText := Panel.AddText(PosOpt(W - 16 - 104, 53, 104, 24) " Center +0x200 Background" C_SECONDARY " c" C_TEXT2, "Pronto")

    ; Moldura 1px externa + Previa ao vivo (DWM)
    Panel.AddText(PosOpt(PREVIEW_X - 1, PREVIEW_Y - 1, PREVIEW_W + 2, 1) " Background" C_BORDER)
    Panel.AddText(PosOpt(PREVIEW_X - 1, PREVIEW_Y + PREVIEW_H, PREVIEW_W + 2, 1) " Background" C_BORDER)
    Panel.AddText(PosOpt(PREVIEW_X - 1, PREVIEW_Y, 1, PREVIEW_H) " Background" C_BORDER)
    Panel.AddText(PosOpt(PREVIEW_X + PREVIEW_W, PREVIEW_Y, 1, PREVIEW_H) " Background" C_BORDER)
    Panel.SetFont("s9 Norm c" C_PREVIEW_TEXT, "Segoe UI")
    PreviewFrame := Panel.AddText(PosOpt(PREVIEW_X, PREVIEW_Y, PREVIEW_W, PREVIEW_H) " Center +0x200 Background" C_PREVIEW_BG, "Sem prévia")
    Panel.SetFont("s8 Norm c" C_MUTED, "Segoe UI")
    PreviewCaption := Panel.AddText(PosOpt(16, PREVIEW_Y + PREVIEW_H + 6, W - 32, 18) " +0x200", "")

    ; Janela selecionada
    y := PREVIEW_Y + PREVIEW_H + 34
    Panel.SetFont("s8 Norm c" C_MUTED, "Segoe UI")
    Panel.AddText(PosOpt(16, y, W - 32, 16) " +0x200", "Janela selecionada")
    Panel.SetFont("s9 Norm c" C_TEXT2, "Segoe UI")
    Panel.AddText(PosOpt(16, y + 20, 10, 32) " Background" C_LAYER)
    TargetText := Panel.AddText(PosOpt(26, y + 20, W - 42, 32) " +0x200 Background" C_LAYER, "Clique na janela que deseja mostrar")

    ; Acoes
    y += 64
    Panel.SetFont("s9 Bold", "Segoe UI")
    MainButton := AddUiButton(Panel, PosOpt(16, y, 150, 44), "Espelhar Janela", C_PRIMARY, C_PRIMARY_HOVER, C_ON_DARK, MainAction)
    AreaButton := AddUiButton(Panel, PosOpt(174, y, 150, 44), "Espelhar Área", C_SECONDARY, C_SECONDARY_HOVER, C_TEXT, StartRegionMirrorMode)
    Panel.SetFont("s9 Norm", "Segoe UI")
    SecondaryButton := AddUiButton(Panel, PosOpt(16, y + 52, W - 32, 40), "Assinar (Toque)", C_SECONDARY, C_SECONDARY_HOVER, C_TEXT, OnSecondaryAction)

    ; Rodape
    y += 52 + 40 + 16
    MouseToggleY := y
    Panel.AddText(PosOpt(0, y - 1, W, 1) " Background" C_BORDER)
    MouseButton := AddUiButton(Panel, PosOpt(0, y, 204, 40), "   Mouse nas 2 telas", C_LAYER, C_SECONDARY, C_TEXT2, ToggleMouseLock, "Left")
    MouseToggleTrack := Panel.AddText(PosOpt(154, y + 10, 38, 20) " Background94A3B8")
    MouseToggleKnob := Panel.AddText(PosOpt(157, y + 13, 14, 14) " Background" C_ON_DARK)
    MouseToggleTrack.OnEvent("Click", ToggleMouseLock)
    MouseToggleKnob.OnEvent("Click", ToggleMouseLock)
    Panel.AddText(PosOpt(204, y, 1, 40) " Background" C_BORDER)
    NextButton := AddUiButton(Panel, PosOpt(205, y, W - 205, 40), "Próximo vídeo", C_LAYER, C_SECONDARY, C_TEXT2, PlayerNext)
    Panel.Show("w" Px(W) " h" Px(y + 40) " Hide")

    ; Barra recolhida compacta com alca dedicada (20px) a esquerda
    MiniPanel := Gui("+AlwaysOnTop +ToolWindow -Caption +Border -DPIScale +E0x08000000", "Tela do Paciente")
    MiniPanel.BackColor := C_SURFACE
    MiniPanel.MarginX := 0
    MiniPanel.MarginY := 0
    MiniGripBg := MiniPanel.AddText(PosOpt(0, 0, 20, MINI_H) " Background" C_LAYER)
    MiniGripDots := []
    for gx in [7, 11] {
        for gy in [11, 16, 21]
            MiniGripDots.Push(MiniPanel.AddText(PosOpt(gx, gy, 2, 2) " Background" C_MUTED))
    }
    MiniGripSep := MiniPanel.AddText(PosOpt(20, 7, 1, MINI_H - 14) " Background" C_BORDER)
    MiniDot := MiniPanel.AddText(PosOpt(28, 13, 8, 8) " Background94A3B8")
    MiniPanel.SetFont("s9 Bold", "Segoe UI")
    MiniLabel := AddUiButton(MiniPanel, PosOpt(42, 0, MINI_W - 42 - 30, MINI_H), "Paciente · Pronto", C_SURFACE, C_LAYER, C_TEXT, OnMiniLabelClick, "Left")
    MiniPanel.SetFont("s9 Norm", "Segoe UI")
    MiniOpen := AddUiButton(MiniPanel, PosOpt(MINI_W - 30, 0, 30, MINI_H), "▾", C_LAYER, C_SECONDARY, C_TEXT2, TogglePanel)
    MiniPanel.Show("w" Px(MINI_W) " h" Px(MINI_H) " Hide")

    ShowFloatingGuiAtAnchor(MiniPanel)
}

OnMiniLabelClick(*) {
    global CurrentMode
    if (CurrentMode = "espelhar" || CurrentMode = "assinar")
        ReturnToVideos()
    else
        OpenFloatingMenu()
}

FramingButtonLabel(framing) {
    if (framing = "preencher")
        return "Enquadramento: Preencher tela"
    if (framing = "original")
        return "Enquadramento: Original"
    return "Enquadramento: Adaptado (16:9)"
}

UpdateUi() {
    global Panel, MiniPanel, CurrentMode, MouseLocked, GuidingMouse, MirrorFraming, MirrorSourceType, PlayerEngine, LastChipKey
    global ChipText, MainButton, AreaButton, SecondaryButton, MouseButton, NextButton
    global MiniGripBg, MiniGripDots, MiniGripSep, MiniDot, MiniLabel, MiniOpen
    if (!IsObject(Panel) || !IsObject(MiniPanel))
        return
    patient := GetPatientMonitor()
    info := StatusInfoForMode(CurrentMode, patient != 0, HasVideos())
    isActive := (CurrentMode = "espelhar" || CurrentMode = "assinar")

    chipKey := info.label "|" info.bg
    if (chipKey != LastChipKey) {
        LastChipKey := chipKey
        ChipText.Value := info.label
        ChipText.Opt("Background" info.bg)
        ChipText.SetFont("c" info.fg)
        ChipText.Redraw()
    }

    actionsY := PREVIEW_Y + PREVIEW_H + 34 + 64
    if isActive {
        AreaButton.Visible := false
        MainButton.Move(Px(16), Px(actionsY), Px(PANEL_W - 32), Px(44))
        StyleUiButton(MainButton, "Encerrar e voltar aos vídeos", C_DANGER, C_DANGER_HOVER, C_ON_DARK, true)
    } else {
        MainButton.Move(Px(16), Px(actionsY), Px(150), Px(44))
        AreaButton.Visible := true
        StyleUiButton(MainButton, "Espelhar Janela", C_PRIMARY, C_PRIMARY_HOVER, C_ON_DARK, patient != 0)
        StyleUiButton(AreaButton, "Espelhar Área", C_SECONDARY, C_SECONDARY_HOVER, C_TEXT, patient != 0)
    }

    if (CurrentMode = "espelhar") {
        secText := (MirrorSourceType = "region") ? "Selecionar outra área" : FramingButtonLabel(MirrorFraming)
        StyleUiButton(SecondaryButton, secText, C_SECONDARY, C_SECONDARY_HOVER, C_TEXT, true)
    } else if (CurrentMode = "assinar") {
        StyleUiButton(SecondaryButton, GuidingMouse ? "Prender mouse na minha tela" : "Guiar o paciente com o mouse", C_SECONDARY, C_SECONDARY_HOVER, C_TEXT, true)
    } else {
        StyleUiButton(SecondaryButton, "Assinar (Toque)", C_SECONDARY, C_SECONDARY_HOVER, C_TEXT, patient != 0)
    }

    UpdateMouseToggleUi()
    StyleUiButton(NextButton, "Próximo vídeo", C_LAYER, C_SECONDARY, C_TEXT2, CurrentMode = "video" && (PlayerEngine = "nativo" || PlayerEngine = "mpv"))

    if isActive {
        MiniPanel.BackColor := C_DANGER
        MiniGripBg.Opt("Background" C_DANGER_HOVER)
        MiniGripBg.Redraw()
        for d in MiniGripDots {
            d.Opt("Background" C_ON_DARK)
            d.Redraw()
        }
        MiniGripSep.Opt("Background" C_DANGER_DEEP)
        MiniGripSep.Redraw()
        MiniDot.Opt("Background" C_ON_DARK)
        MiniDot.Redraw()
        StyleUiButton(MiniLabel, ((CurrentMode = "assinar") ? "Assinatura" : "Espelhando") " · Sair", C_DANGER, C_DANGER_HOVER, C_ON_DARK, true)
        StyleUiButton(MiniOpen, "▾", C_DANGER_HOVER, C_DANGER_DEEP, C_ON_DARK, true)
    } else {
        MiniPanel.BackColor := C_SURFACE
        MiniGripBg.Opt("Background" C_LAYER)
        MiniGripBg.Redraw()
        for d in MiniGripDots {
            d.Opt("Background" C_MUTED)
            d.Redraw()
        }
        MiniGripSep.Opt("Background" C_BORDER)
        MiniGripSep.Redraw()
        MiniDot.Opt("Background" info.dot)
        MiniDot.Redraw()
        miniText := (info.label = "Sem 2ª tela" || info.label = "Sem vídeos") ? info.label : ("Paciente · " info.label)
        StyleUiButton(MiniLabel, miniText, C_SURFACE, C_LAYER, C_TEXT, true)
        StyleUiButton(MiniOpen, "▾", C_LAYER, C_SECONDARY, C_TEXT2, true)
    }
    RefreshDynamicUi(true)
    SyncWidgetState()
}

RefreshDynamicUi(force := false) {
    global Panel, CurrentMode, MirrorFraming, MirrorSourceType, MirrorRegion, GuidingMouse, PreviewCaption, PreviewFrame, VideoFolder
    if !IsObject(Panel)
        return
    patient := GetPatientMonitor()
    if (CurrentMode = "video")
        cap := "Vídeo: " GetCurrentVideoName()
    else if (CurrentMode = "espelhar") {
        if (MirrorSourceType = "region" && IsObject(MirrorRegion))
            cap := "Área " MirrorRegion.w "×" MirrorRegion.h " px  ·  cursor visível"
        else if (MirrorFraming = "preencher")
            cap := "Janela preenchendo a tela  ·  cursor visível"
        else if (MirrorFraming = "original")
            cap := "Janela no tamanho original  ·  cursor visível"
        else
            cap := "Janela adaptada à tela do paciente  ·  cursor visível"
    } else if (CurrentMode = "assinar") {
        cap := GuidingMouse ? "Mouse liberado para guiar na tela do paciente" : "Toque liberado na tela do paciente"
    } else if !patient {
        cap := "Conecte o monitor do paciente (Win+P > Estender)"
    } else if !HasVideos() {
        cap := "Adicione vídeos em " VideoFolder
    } else {
        cap := "Preparando vídeos..."
    }
    SetCtrlText(PreviewCaption, cap)
    SetCtrlText(PreviewFrame, patient ? "Sem prévia" : "Monitor do paciente desconectado")
    UpdatePreview(force)
}

GetPreviewSourceHwnd() {
    global CurrentMode, MirrorSourceType, MirrorHost, MirroredHwnd, SignedHwnd, PlayerEngine, PlayerGui
    if (CurrentMode = "espelhar") {
        if (MirrorSourceType = "region")
            return IsObject(MirrorHost) ? MirrorHost.Hwnd : 0
        return MirroredHwnd
    }
    if (CurrentMode = "assinar")
        return SignedHwnd
    if (CurrentMode = "video") {
        if (PlayerEngine = "nativo")
            return IsWindowShown(PlayerGui) ? PlayerGui.Hwnd : 0
        return GetExternalPlayerHwnd()
    }
    return 0
}

UpdatePreview(force := false) {
    global Panel, hPreviewThumb, PreviewSrcHwnd, LastPreviewKey, PreviewFrame
    if !IsObject(Panel)
        return
    src := GetPreviewSourceHwnd()
    if (src && !WinExist(src))
        src := 0
    if (src != PreviewSrcHwnd) {
        DwmUnregisterThumb(&hPreviewThumb)
        PreviewSrcHwnd := src
        LastPreviewKey := ""
        if src
            DwmRegisterThumb(Panel.Hwnd, src, &hPreviewThumb)
    }
    if !hPreviewThumb {
        if (IsObject(PreviewFrame) && !PreviewFrame.Visible)
            PreviewFrame.Visible := true
        return
    }
    visible := (WinGetMinMax(src) != -1)
    c := GetClientRectPixels(src)
    key := c.w "x" c.h "|" visible
    if (!force && key = LastPreviewKey)
        return
    LastPreviewKey := key
    if (!visible || c.w <= 0 || c.h <= 0) {
        DwmUpdateThumb(hPreviewThumb, BuildDwmThumbnailProperties({left: 0, top: 0, right: 1, bottom: 1}, false, 0, true))
        if (IsObject(PreviewFrame) && !PreviewFrame.Visible)
            PreviewFrame.Visible := true
        return
    }
    if (IsObject(PreviewFrame) && PreviewFrame.Visible)
        PreviewFrame.Visible := false
    fit := ComputeAspectFitRect(Px(PREVIEW_W), Px(PREVIEW_H), c.w, c.h)
    ox := Px(PREVIEW_X), oy := Px(PREVIEW_Y)
    dest := {left: ox + fit.left, top: oy + fit.top, right: ox + fit.right, bottom: oy + fit.bottom}
    DwmUpdateThumb(hPreviewThumb, BuildDwmThumbnailProperties(dest, true, 255, true))
}

TrackSelectedWindow() {
    global LastSelectedHwnd, TargetText
    hwnd := GetActiveHwnd()
    if !IsWindowSelectableHwnd(hwnd)
        return
    if (hwnd = LastSelectedHwnd)
        return
    LastSelectedHwnd := hwnd
    title := ""
    try title := WinGetTitle(hwnd)
    SetCtrlText(TargetText, (title != "") ? SubStr(title, 1, 42) : "(sem título)")
}

; --- posicionamento do widget (ancora = barra recolhida) ---
GetGuiOuterSize(guiObj, &gw, &gh) {
    gw := 0, gh := 0
    if !IsObject(guiObj)
        return false
    try guiObj.GetPos(, , &gw, &gh)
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
    guiObj.Show("x" tx " y" ty " NoActivate")
    guiObj.GetPos(&ax, &ay)
    LastShownGuiPos[guiObj.Hwnd] := {x: ax, y: ay}
}

CaptureCurrentWidgetPos() {
    global Panel, MiniPanel, WidgetCustomPos, MiniPosX, MiniPosY, LastShownGuiPos
    for g in [MiniPanel, Panel] {
        if !IsWindowShown(g)
            continue
        g.GetPos(&gx, &gy)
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
        SaveWidgetPos()
        return
    }
}

SyncWidgetState() {
    global Panel, MiniPanel, MenuExpanded
    if (!IsObject(Panel) || !IsObject(MiniPanel))
        return
    CaptureCurrentWidgetPos()
    if MenuExpanded {
        MiniPanel.Hide()
        if !IsWindowShown(Panel) {
            ShowFloatingGuiAtAnchor(Panel)
            UpdatePreview(true)
        }
    } else {
        Panel.Hide()
        if !IsWindowShown(MiniPanel)
            ShowFloatingGuiAtAnchor(MiniPanel)
    }
}

OpenFloatingMenu(*) {
    global MenuExpanded
    MenuExpanded := true
    SyncWidgetState()
    RefreshDynamicUi(true)
}

CloseFloatingMenu(*) {
    global MenuExpanded
    MenuExpanded := false
    SyncWidgetState()
}

TogglePanel(*) {
    global MenuExpanded
    if MenuExpanded
        CloseFloatingMenu()
    else
        OpenFloatingMenu()
}

IsToggleSwitchCtrl(ctrl) {
    global MouseToggleTrack, MouseToggleKnob
    return (IsObject(ctrl) && (ctrl = MouseToggleTrack || ctrl = MouseToggleKnob))
}

UpdateMouseToggleUi() {
    global MouseButton, MouseToggleTrack, MouseToggleKnob, MouseToggleY, MouseLocked, GuidingMouse
    if (!IsObject(MouseButton) || !IsObject(MouseToggleTrack) || !IsObject(MouseToggleKnob))
        return
    isFree := (!MouseLocked || GuidingMouse)
    trackBg := isFree ? C_PRIMARY : "94A3B8"
    knobX := isFree ? 175 : 157
    StyleUiButton(MouseButton, "   Mouse nas 2 telas", C_LAYER, C_SECONDARY, isFree ? C_PRIMARY : C_TEXT2, true)
    MouseToggleTrack.Opt("Background" trackBg)
    MouseToggleTrack.Redraw()
    MouseToggleKnob.Move(Px(knobX), Px(MouseToggleY + 13), Px(14), Px(14))
    MouseToggleKnob.Redraw()
}

IsUiButtonCtrl(ctrl) {
    global UiButtons
    return (IsObject(ctrl) && UiButtons.Has(ctrl.Hwnd))
}

DragPanel(wParam, lParam, msg, hwnd) {
    global Panel, MiniPanel
    for guiObj in [Panel, MiniPanel] {
        if !IsObject(guiObj)
            continue
        if (hwnd = guiObj.Hwnd) {
            PostMessage(0x00A1, 2, 0, , "ahk_id " guiObj.Hwnd)
            return
        }
        ctrl := GuiCtrlFromHwnd(hwnd)
        if (IsObject(ctrl) && (ctrl is Gui.Text) && ctrl.Gui = guiObj && !IsUiButtonCtrl(ctrl) && !IsToggleSwitchCtrl(ctrl)) {
            PostMessage(0x00A1, 2, 0, , "ahk_id " guiObj.Hwnd)
            return
        }
    }
}

HandleExitSizeMove(wParam, lParam, msg, hwnd) {
    global Panel, MiniPanel
    if ((IsObject(Panel) && hwnd = Panel.Hwnd) || (IsObject(MiniPanel) && hwnd = MiniPanel.Hwnd))
        CaptureCurrentWidgetPos()
}

; ============================================================================
; Bandeja, atalhos, ciclo de vida
; ============================================================================
OpenVideoFolder(*) {
    global VideoFolder
    if !DirExist(VideoFolder)
        try DirCreate(VideoFolder)
    try Run(VideoFolder)
}

SyncTrayChecks() {
    global MouseLocked, MirrorFraming, TrayMouseItemName, TrayFramingItemName
    try {
        if MouseLocked
            A_TrayMenu.Check(TrayMouseItemName)
        else
            A_TrayMenu.Uncheck(TrayMouseItemName)
        if (MirrorFraming = "adaptar")
            A_TrayMenu.Check(TrayFramingItemName)
        else
            A_TrayMenu.Uncheck(TrayFramingItemName)
    }
}

SetupTrayMenu() {
    global TrayMonitorSubmenu, TrayMouseItemName, TrayFramingItemName, AppVersion
    A_IconTip := "Monitor do Paciente " AppVersion
    TrayMonitorSubmenu := Menu()
    A_TrayMenu.Delete()
    A_TrayMenu.Add("Abrir painel (Ctrl+Shift+Alt+P)", (*) => OpenFloatingMenu())
    A_TrayMenu.Add("Espelhar janela ativa (Ctrl+Shift+Alt+E)", (*) => StartMirrorMode())
    A_TrayMenu.Add("Assinatura por toque (Ctrl+Shift+Alt+A)", (*) => StartSignMode())
    A_TrayMenu.Add("Voltar aos vídeos (Ctrl+Shift+Alt+B)", (*) => ReturnToVideos())
    A_TrayMenu.Add()
    A_TrayMenu.Add(TrayMouseItemName, (*) => ToggleMouseLock())
    A_TrayMenu.Add(TrayFramingItemName, (*) => ToggleMirrorFraming())
    A_TrayMenu.Add("Monitor do paciente", TrayMonitorSubmenu)
    A_TrayMenu.Add("Abrir pasta de vídeos", (*) => OpenVideoFolder())
    A_TrayMenu.Add()
    A_TrayMenu.Add("Sair (Ctrl+Shift+Alt+X)", (*) => ExitApp())
    A_TrayMenu.Default := "Abrir painel (Ctrl+Shift+Alt+P)"
    A_TrayMenu.ClickCount := 1
    SyncTrayChecks()
}

RegisterHotkeys() {
    Hotkey("^+!e", StartMirrorMode)
    Hotkey("^+!a", StartSignMode)
    Hotkey("^+!v", ReturnToVideos)
    Hotkey("^+!b", ReturnToVideos)
    Hotkey("^+!p", TogglePanel)
    Hotkey("^+!m", HotkeyMouse)
    Hotkey("^+!x", (*) => ExitApp())
}

WatchdogTick() {
    global CurrentMode, MirrorSourceType, MirrorRegion, MirrorHost, MirroredHwnd, SignedHwnd, MonitorLayoutChanged, Panel, MiniPanel, MenuExpanded
    RefreshMonitorControls()
    TrackSelectedWindow()
    CloseCrashDialogs()

    if MonitorLayoutChanged {
        if (MenuExpanded && IsWindowShown(Panel))
            ShowFloatingGuiAtAnchor(Panel)
        else if (!MenuExpanded && IsWindowShown(MiniPanel))
            ShowFloatingGuiAtAnchor(MiniPanel)
    }

    patient := GetPatientMonitor()
    if (patient = 0) {
        DestroyRegionSelectionUi(false)
        if (CurrentMode != "pronto") {
            EndPatientModes()
            StopVideosForDisconnect()
            CurrentMode := "pronto"
            UpdateUi()
        }
        MonitorLayoutChanged := false
        return
    }

    if (CurrentMode = "pronto") {
        EnsureNaturalVideos()
    } else if (CurrentMode = "video") {
        CheckVideoHealth()
    } else if (CurrentMode = "espelhar") {
        if (MirrorSourceType = "region") {
            if (!IsObject(MirrorRegion) || !IsObject(MirrorHost))
                ReturnToVideos("auto")
            else if MonitorLayoutChanged
                BeginRegionMirror(MirrorRegion)
        } else {
            if (!MirroredHwnd || !WinExist(MirroredHwnd)) {
                ReturnToVideos("auto")
            } else if MonitorLayoutChanged {
                BeginMirror(MirroredHwnd)
            } else {
                UpdateMirrorThumbnail()
            }
        }
    } else if (CurrentMode = "assinar") {
        if (!SignedHwnd || !WinExist(SignedHwnd))
            ReturnToVideos("auto")
    }
    MonitorLayoutChanged := false
    if IsWindowShown(Panel)
        RefreshDynamicUi()
}

CheckIdleReturn() {
    global CurrentMode, IdleReturnMinutes
    if EvaluateIdleReturn(CurrentMode, A_TimeIdlePhysical, IdleReturnMinutes)
        ReturnToVideos("auto")
}

OnAppExit(*) {
    global hPreviewThumb, PlayerEngine, PlayerLaunchSeq
    PlayerLaunchSeq += 1
    SetTimer(WatchdogTick, 0)
    SetTimer(CheckIdleReturn, 0)
    DestroyRegionSelectionUi(false)
    EndPatientModes()
    DwmUnregisterThumb(&hPreviewThumb)
    DestroyNativePlayer()
    if (PlayerEngine = "mpv" || PlayerEngine = "vlc")
        CloseExternalPlayers()
    DllCall("user32\ClipCursor", "Ptr", 0)
}

InitApp() {
    EnableDpiAwareness()
    EnsureAutoStart()
    LoadAppState()
    LoadMonitorPreference()
    LoadWidgetPos()
    SetupTrayMenu()
    CreatePanel()
    RefreshMonitorControls(true)
    RegisterHotkeys()

    OnMessage(0x0020, HandleSetCursor)
    OnMessage(0x0021, HandleShieldNoActivate)
    OnMessage(0x024B, HandleShieldPointerActivate)
    OnMessage(0x007B, BlockShieldContext)
    OnMessage(0x0204, BlockShieldContext)
    OnMessage(0x0204, HandleRegionRButtonDown)
    OnMessage(0x0201, HandleRegionLButtonDown)
    OnMessage(0x0201, DragPanel)
    OnMessage(0x0200, HandleRegionMouseMove)
    OnMessage(0x0202, HandleRegionLButtonUp)
    OnMessage(0x0100, HandleRegionKeyDown)
    OnMessage(0x0101, HandleRegionKeyUp)
    OnMessage(0x0006, HandleRegionActivate)
    OnMessage(0x0232, HandleExitSizeMove)

    UpdateUi()
    SetTimer(CheckIdleReturn, 1000)
    SetTimer(WatchdogTick, 300)
    SetTimer(ApplyMouseLock, 500)
    OnExit(OnAppExit)
    EnsureNaturalVideos()
}

if (A_LineFile = A_ScriptFullPath)
    InitApp()
