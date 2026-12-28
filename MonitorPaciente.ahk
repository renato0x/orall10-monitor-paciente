#Requires AutoHotkey v2.0
#SingleInstance Force

; Monitor do Paciente v2 - painel do atendente + atalhos
; Ctrl+Alt+V = videos | Ctrl+Alt+C = contrato | Ctrl+Alt+B = voltar janela
; Ctrl+Alt+P = mostrar/esconder painel | Ctrl+Alt+Q = fechar ajudante

global VideoFolder := "C:\MonitorPaciente\Videos"
global CurrentMode := "pronto"
global LastContractHwnd := 0
global LastSelectedHwnd := 0
global SelectedText := ""
global AutoReturnMinutes := 5
global VideosPausedByPanel := false
global Panel := ""
global StatusText := ""
global AutoCheck := ""
global MouseCheck := ""
global MiniPanel := ""
global MainButton := ""
global VlcRestartCount := 0
global VlcStarting := false
global StateFile := "C:\MonitorPaciente\App\estado.ini"

SavePausedState() {
    global StateFile, VideosPausedByPanel
    try IniWrite(VideosPausedByPanel ? "1" : "0", StateFile, "videos", "pausado")
}

LoadPausedState() {
    global StateFile, VideosPausedByPanel
    try VideosPausedByPanel := (IniRead(StateFile, "videos", "pausado", "0") = "1")
}

GetActiveHwnd() {
    try return WinGetID("A")
    catch
        return 0
}

GetPatientMonitor() {
    primary := MonitorGetPrimary()
    Loop MonitorGetCount() {
        if (A_Index != primary)
            return A_Index
    }
    return primary
}

IsWindowCoveringMonitor(hwnd, monitorIndex) {
    MonitorGet(monitorIndex, &left, &top, &right, &bottom)
    WinGetPos(&x, &y, &w, &h, hwnd)
    return (x <= left + 2 && y <= top + 2 && x + w >= right - 2 && y + h >= bottom - 2)
}

MoveWindowToMonitor(hwnd, monitorIndex) {
    if !hwnd || !WinExist(hwnd)
        return false
    MonitorGet(monitorIndex, &left, &top, &right, &bottom)
    try WinRestore(hwnd)
    WinMove(left, top, right - left, bottom - top, hwnd)
    try WinMaximize(hwnd)
    WinActivate(hwnd)
    return true
}

SetStatus(text, color := "666666") {
    global StatusText
    if IsObject(StatusText) {
        StatusText.Opt("c" color)
        StatusText.Value := text
    }
}

UpdateMainButton() {
    global MainButton, CurrentMode
    if !IsObject(MainButton)
        return
    if (CurrentMode = "contrato")
        MainButton.Text := "VOLTAR AOS VIDEOS"
    else if (CurrentMode = "video" && PlayerHwnd())
        MainButton.Text := "PASSAR PRO CLIENTE"
    else
        MainButton.Text := "INICIAR VIDEOS"
}

FindMpv() {
    candidates := [
        "C:\MonitorPaciente\App\mpv.exe",
        A_ProgramFiles "\mpv\mpv.exe",
        EnvGet("LOCALAPPDATA") "\Microsoft\WinGet\Links\mpv.exe",
        EnvGet("USERPROFILE") "\scoop\apps\mpv\current\mpv.exe"
    ]
    for path in candidates {
        if FileExist(path)
            return path
    }
    for dir in StrSplit(EnvGet("PATH"), ";") {
        if (dir != "" && FileExist(dir "\mpv.exe"))
            return dir "\mpv.exe"
    }
    return ""
}

PlayerHwnd() {
    if WinExist("ahk_exe mpv.exe")
        return WinGetID("ahk_exe mpv.exe")
    if WinExist("ahk_exe vlc.exe")
        return WinGetID("ahk_exe vlc.exe")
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

FindVlc() {
    candidates := [
        A_ProgramFiles "\VideoLAN\VLC\vlc.exe",
        A_ProgramFiles " (x86)\VideoLAN\VLC\vlc.exe",
        EnvGet("ProgramFiles") "\VideoLAN\VLC\vlc.exe",
        EnvGet("ProgramFiles(x86)") "\VideoLAN\VLC\vlc.exe"
    ]
    for path in candidates {
        if FileExist(path)
            return path
    }
    return ""
}

SendMediaCommand(command) {
    if WinExist("ahk_exe mpv.exe") {
        ; 46 = play, 47 = pause, via IPC do mpv
        MpvCommand(command = 47 ? '{"command":["set_property","pause",true]}' : '{"command":["set_property","pause",false]}')
        return
    }
    if WinExist("ahk_exe vlc.exe") {
        hwnd := WinGetID("ahk_exe vlc.exe")
        ; Espaco alterna play/pause no VLC. Usado so quando o
        ; painel sabe o estado atual, pra nao inverter errado.
        try ControlSend("{Space}", , hwnd)
    }
}

HasVideos() {
    for ext in ["mp4", "mkv", "avi", "mov", "webm", "wmv", "m4v"] {
        Loop Files, VideoFolder "\*." ext {
            return true
        }
    }
    return false
}

StartVideos(args*) {
    global CurrentMode, VideosPausedByPanel, VlcStarting
    patient := GetPatientMonitor()

    ; Pasta vazia: avisa no painel em vez de abrir o VLC preto
    ; em tela cheia fingindo que os videos estao passando.
    if !DirExist(VideoFolder) || !HasVideos() {
        SetStatus("○ Sem videos na pasta", "D93025")
        if !(args.Length && !IsObject(args[1]) && args[1] = "auto")
            MsgBox "Coloque pelo menos um video MP4 em " VideoFolder " e clique em VIDEOS de novo.", "Monitor do Paciente"
        return
    }

    if PlayerHwnd() {
        hwnd := PlayerHwnd()
        wasCovering := IsWindowCoveringMonitor(hwnd, patient)
        if wasCovering {
            WinActivate(hwnd)
        } else {
            MoveWindowToMonitor(hwnd, patient)
            Sleep 300
            if WinExist("ahk_exe mpv.exe")
                MpvCommand('{"command":["set_property","fullscreen",true]}')
            else
                Send "f"
        }
        if VideosPausedByPanel {
            Sleep 800
            SendMediaCommand(46)
            VideosPausedByPanel := false
            SavePausedState()
        }
        CurrentMode := "video"
        SetStatus("● Videos passando", "1E8E3E")
        UpdateMainButton()
        return
    }

    mpv := FindMpv()
    vlc := FindVlc()
    if (mpv = "" && vlc = "") {
        MsgBox "Nenhum player encontrado. Rode o INSTALAR.bat de novo.", "Monitor do Paciente"
        return
    }

    VlcStarting := true
    VideosPausedByPanel := false
    SavePausedState()
    ; VLC primeiro: e o player que ja esta funcionando neste PC.
    ; O mpv fica so como reserva se o VLC nao estiver instalado.
    if (vlc != "")
        Run '"' vlc '" --ignore-config --no-qt-privacy-ask --avcodec-hw=none --vout=direct3d9 --random --loop --no-video-title-show "' VideoFolder '"'
    else
        Run '"' mpv '" --no-config --hwdec=no --osc=no --osd-level=0 --input-ipc-server=\\.\pipe\mpv-monitor --shuffle --loop-playlist=inf "' VideoFolder '"'
    Loop 40 {
        if PlayerHwnd()
            break
        Sleep 250
    }
    if PlayerHwnd() {
        hwnd := PlayerHwnd()
        MoveWindowToMonitor(hwnd, patient)
        Sleep 1000
        if WinExist("ahk_exe mpv.exe")
            MpvCommand('{"command":["set_property","fullscreen",true]}')
        else
            Send "f"
        CurrentMode := "video"
        SetStatus("● Videos passando", "1E8E3E")
        UpdateMainButton()
    } else {
        CurrentMode := "pronto"
        SetStatus("○ Video nao abriu", "D93025")
        UpdateMainButton()
    }
    VlcStarting := false
}

SendActiveToPatient(*) {
    global CurrentMode, LastContractHwnd, VideosPausedByPanel, Panel, MiniPanel, LastSelectedHwnd
    hwnd := GetActiveHwnd()

    ; Clicar no botao ativa o painel, entao usa a ultima janela
    ; que o atendente tinha selecionado antes do clique. O mesmo
    ; vale se a janela ativa for o botao TV ou o proprio player:
    ; nenhum deles pode ser "passado pro cliente".
    if ((IsObject(Panel) && hwnd = Panel.Hwnd) || (IsObject(MiniPanel) && hwnd = MiniPanel.Hwnd) || (hwnd && hwnd = PlayerHwnd())) {
        if LastSelectedHwnd && WinExist(LastSelectedHwnd)
            hwnd := LastSelectedHwnd
        else if LastContractHwnd && WinExist(LastContractHwnd)
            hwnd := LastContractHwnd
        else {
            MsgBox "Clique primeiro na janela que vai passar pro cliente. Depois clique em PASSAR PRO CLIENTE.", "Monitor do Paciente"
            return
        }
    }

    if !hwnd
        return

    if PlayerHwnd() && !VideosPausedByPanel {
        SendMediaCommand(47)
        VideosPausedByPanel := true
        SavePausedState()
    }
    patient := GetPatientMonitor()
    wasCovering := IsWindowCoveringMonitor(hwnd, patient)
    MoveWindowToMonitor(hwnd, patient)
    Sleep 300
    if !wasCovering
        Send "{F11}"
    LastContractHwnd := hwnd
    CurrentMode := "contrato"
    SetStatus("● Tela no cliente", "1A73E8")
    UpdateMainButton()
}

BringActiveBack(*) {
    global CurrentMode, Panel, MiniPanel, LastContractHwnd
    hwnd := GetActiveHwnd()
    if ((IsObject(Panel) && hwnd = Panel.Hwnd) || (IsObject(MiniPanel) && hwnd = MiniPanel.Hwnd) || (hwnd && hwnd = PlayerHwnd()))
        hwnd := LastContractHwnd
    if !hwnd || !WinExist(hwnd) {
        StartVideos()
        return
    }
    wasCovering := IsWindowCoveringMonitor(hwnd, GetPatientMonitor())
    WinActivate(hwnd)
    Sleep 200
    if wasCovering
        Send "{F11}"
    Sleep 300
    MoveWindowToMonitor(hwnd, MonitorGetPrimary())
    CurrentMode := "video"
    SetStatus("● Janela de volta", "E8710A")
    Sleep 300
    StartVideos()
}


MainAction(*) {
    global CurrentMode, VlcRestartCount
    if (CurrentMode = "contrato")
        BringActiveBack()
    else if (CurrentMode = "video" && PlayerHwnd())
        SendActiveToPatient()
    else {
        VlcRestartCount := 0
        StartVideos()
    }
}

TrackSelectedWindow() {
    global LastSelectedHwnd, SelectedText, Panel, MiniPanel
    hwnd := GetActiveHwnd()
    if !hwnd
        return
    if ((IsObject(Panel) && hwnd = Panel.Hwnd) || (IsObject(MiniPanel) && hwnd = MiniPanel.Hwnd))
        return
    try {
        proc := WinGetProcessName(hwnd)
        if (proc = "vlc.exe" || proc = "mpv.exe" || InStr(proc, "AutoHotkey"))
            return
        className := WinGetClass(hwnd)
        if (className = "Shell_TrayWnd" || className = "Progman" || className = "WorkerW")
            return
        title := WinGetTitle(hwnd)
    } catch {
        return
    }
    if (hwnd != LastSelectedHwnd) {
        LastSelectedHwnd := hwnd
        if IsObject(SelectedText)
            SelectedText.Value := "Selecionado: " (title != "" ? SubStr(title, 1, 28) : "(sem titulo)")
    }
}

CheckIdleReturn() {
    global CurrentMode, AutoReturnMinutes, AutoCheck, VlcRestartCount, VlcStarting
    ; Se o VLC fechar/crashar durante os videos, tenta reabrir
    ; sozinho ate 3 vezes. Depois avisa no painel.
    if (CurrentMode = "video" && !VlcStarting && !PlayerHwnd()) {
        if (VlcRestartCount < 3) {
            VlcRestartCount += 1
            SetStatus("○ Reabrindo videos...", "E8710A")
            StartVideos("auto")
        } else {
            CurrentMode := "pronto"
            SetStatus("○ Video parou", "D93025")
            UpdateMainButton()
        }
        return
    }
    if (CurrentMode != "contrato")
        return
    if IsObject(AutoCheck) && !AutoCheck.Value
        return
    ; A_TimeIdlePhysical zera com mouse, teclado ou toque.
    ; Se o atendente estiver trabalhando, nao troca sozinho.
    if (A_TimeIdlePhysical >= AutoReturnMinutes * 60 * 1000) {
        BringActiveBack()
        TrayTip "Sem uso por " AutoReturnMinutes " min: videos retomados. A tela do cliente ficou aberta atras do video.", "Monitor do Paciente"
    }
}

ApplyMouseLock() {
    global MouseCheck
    if IsObject(MouseCheck) && MouseCheck.Value && MonitorGetCount() > 1 {
        MonitorGet(MonitorGetPrimary(), &left, &top, &right, &bottom)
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
    global MouseCheck
    if IsObject(MouseCheck) {
        MouseCheck.Value := !MouseCheck.Value
        ApplyMouseLock()
        TrayTip(MouseCheck.Value ? "Mouse preso na tela do atendente" : "Mouse liberado para as duas telas", "Monitor do Paciente")
    }
}

MinimizePanel(*) {
    global Panel, MiniPanel
    Panel.Hide()
    if IsObject(MiniPanel) {
        MonitorGetWorkArea(MonitorGetPrimary(), &left, &top, &right, &bottom)
        MiniPanel.Show("x" (right - 62) " y" (bottom - 52) " w54 h44 NoActivate")
    }
}

RestorePanel(*) {
    global Panel, MiniPanel
    if IsObject(MiniPanel)
        MiniPanel.Hide()
    Panel.Show("NoActivate")
}

TogglePanel(*) {
    global Panel
    if !IsObject(Panel)
        return
    if WinExist(Panel.Hwnd) && (WinGetStyle(Panel.Hwnd) & 0x10000000)
        MinimizePanel()
    else
        RestorePanel()
}

DragPanel(wParam, lParam, msg, hwnd) {
    global Panel
    if IsObject(Panel) && hwnd = Panel.Hwnd
        PostMessage(0x00A1, 2, 0, , Panel.Hwnd)
}

CreatePanel() {
    global Panel, StatusText, AutoCheck, SelectedText, MainButton, MouseCheck, MiniPanel
    Panel := Gui("+AlwaysOnTop +ToolWindow -Caption +Border", "Monitor do Paciente")
    Panel.MarginX := 8
    Panel.MarginY := 8
    Panel.SetFont("s10", "Segoe UI")
    SelectedText := Panel.AddText("w190 h28", "Selecionado: clique na janela")
    btnMin := Panel.AddButton("x+6 w28 h24", "-")
    btnContract := Panel.AddButton("xm w224 h40", "PASSAR PRO CLIENTE")
    btnVideo := Panel.AddButton("xm w109 h34", "VIDEOS")
    btnBack := Panel.AddButton("x+6 w109 h34", "VOLTAR")
    AutoCheck := Panel.AddCheckBox("xm w224 Checked", "Videos apos 5 min sem uso")
    MouseCheck := Panel.AddCheckBox("xm w224 Checked", "Mouse so na tela do atendente")
    StatusText := Panel.AddText("xm w224 h24", "○ Pronto")

    btnContract.OnEvent("Click", SendActiveToPatient)
    btnVideo.OnEvent("Click", StartVideos)
    btnBack.OnEvent("Click", BringActiveBack)
    btnMin.OnEvent("Click", MinimizePanel)
    Panel.OnEvent("Close", (*) => MinimizePanel())
    MiniPanel := Gui("+AlwaysOnTop +ToolWindow -Caption +Border", "Monitor")
    MiniPanel.MarginX := 2
    MiniPanel.MarginY := 2
    MiniPanel.SetFont("s11 bold", "Segoe UI")
    btnRestore := MiniPanel.AddButton("w46 h36", "TV")
    btnRestore.OnEvent("Click", RestorePanel)
    OnMessage(0x0201, DragPanel)

    MonitorGetWorkArea(MonitorGetPrimary(), &left, &top, &right, &bottom)
    Panel.Show("x" (right - 256) " y" (bottom - 245) " w240 NoActivate")
}

EnsureAutoStart() {
    try {
        shortcut := A_Startup "\MonitorPaciente.lnk"
        FileCreateShortcut(A_AhkPath, shortcut, A_ScriptDir, '"' A_ScriptFullPath '"', "Monitor do Paciente")
    }
}

EnsureAutoStart()
LoadPausedState()
CreatePanel()
SetTimer(CheckIdleReturn, 5000)
SetTimer(TrackSelectedWindow, 300)
SetTimer(ApplyMouseLock, 500)
OnExit((*) => DllCall("user32\ClipCursor", "Ptr", 0))

^!v::StartVideos()
^!c::SendActiveToPatient()
^!b::BringActiveBack()
^!p::TogglePanel()
^!m::ToggleMouseLock()
^!q::ExitApp()
