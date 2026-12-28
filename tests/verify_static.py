#!/usr/bin/env python3
"""Static & cross-file consistency checks for Monitor do Paciente v3.1."""

from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

FILES = {
    "ahk": ROOT / "MonitorPaciente.ahk",
    "install": ROOT / "INSTALAR.bat",
    "touch": ROOT / "CORRIGIR-TOUCH.bat",
    "config": ROOT / "COMO-CONFIGURAR.md",
    "readme": ROOT / "README.md",
}

PASS_COUNT = 0
FAIL_COUNT = 0


def check(cond: bool, label: str, detail: str = "") -> None:
    global PASS_COUNT, FAIL_COUNT
    if cond:
        PASS_COUNT += 1
        print(f"PASS: {label}")
    else:
        FAIL_COUNT += 1
        suffix = f" [{detail}]" if detail else ""
        print(f"FAIL: {label}{suffix}")


def read_text(path: Path) -> str:
    return path.read_text(encoding="utf-8", errors="replace")


def extract_function_body(ahk: str, func_name: str) -> str:
    m = re.search(rf"(?m)^\s*{re.escape(func_name)}\s*\([^)]*\)\s*\{{", ahk)
    if not m:
        return ""
    start = m.end()
    depth = 1
    i = start
    n = len(ahk)
    in_str: str | None = None
    while i < n and depth > 0:
        ch = ahk[i]
        if in_str:
            if ch == "`" and i + 1 < n:
                i += 2
                continue
            if ch == in_str:
                in_str = None
        else:
            if ch == ";" and (i == 0 or ahk[i - 1] in " \t\r\n"):
                nl = ahk.find("\n", i)
                if nl == -1:
                    break
                i = nl + 1
                continue
            if ch in ('"', "'"):
                in_str = ch
            elif ch == "{":
                depth += 1
            elif ch == "}":
                depth -= 1
        i += 1
    return ahk[start : i - 1] if depth == 0 else ahk[start:]


def main() -> int:
    texts: dict[str, str] = {}
    for key, path in FILES.items():
        exists = path.is_file()
        check(exists, f"File exists: {path.name}")
        if not exists:
            print(f"SUMMARY: pass={PASS_COUNT} fail={FAIL_COUNT}")
            return 1
        texts[key] = read_text(path)

    ahk = texts["ahk"]
    install = texts["install"]
    touch = texts["touch"]
    config = texts["config"]
    readme = texts["readme"]

    # ------------------------------------------------------------------
    # BUG-01: No AltGr-colliding ^! hotkeys anywhere; dynamic ^+! only
    # ------------------------------------------------------------------
    legacy_ahk_hotkeys = re.findall(r"(?i)\^![a-z]", ahk)
    check(not legacy_ahk_hotkeys, "BUG-01: No ^!<key> hotkeys in MonitorPaciente.ahk", f"found={legacy_ahk_hotkeys}")

    legacy_ctrl_alt_mentions = []
    for name, content in texts.items():
        hits = re.findall(r"(?i)Ctrl\s*\+\s*Alt\s*\+\s*[A-Z]", content)
        if hits:
            legacy_ctrl_alt_mentions.append((name, hits))
    check(
        not legacy_ctrl_alt_mentions,
        "BUG-01: No Ctrl+Alt+<key> mentions in any deliverable",
        f"found={legacy_ctrl_alt_mentions}",
    )

    static_hotkey_labels = re.findall(r"(?m)^\s*\^\+![a-zA-Z0-9]+\s*::", ahk)
    check(
        not static_hotkey_labels,
        "SPEC 6.1: No static ^+!<key>:: labels in MonitorPaciente.ahk",
        f"found={static_hotkey_labels}",
    )

    expected_keys = ["e", "a", "v", "b", "p", "m", "x"]
    for k in expected_keys:
        check(
            re.search(rf'(?i)Hotkey\s*\(\s*["\']\^\+!{k}["\']', ahk) is not None,
            f'BUG-01: Dynamic Hotkey("^+!{k}", ...) registered in MonitorPaciente.ahk',
        )

    for doc_name, doc_text in [("INSTALAR.bat", install), ("COMO-CONFIGURAR.md", config), ("README.md", readme)]:
        for k in expected_keys:
            check(
                re.search(rf"(?i)Ctrl\s*\+\s*Shift\s*\+\s*Alt\s*\+\s*{k}\b", doc_text) is not None,
                f"BUG-01 consistency: Ctrl+Shift+Alt+{k.upper()} documented in {doc_name}",
            )

    # ------------------------------------------------------------------
    # R1 & v3.1 Natural UX: Auto-Videos + Minimal Collapsible Pill + Red Badge
    # ------------------------------------------------------------------
    for fn in [
        "dwmapi\\DwmRegisterThumbnail",
        "dwmapi\\DwmUpdateThumbnailProperties",
        "dwmapi\\DwmQueryThumbnailSourceSize",
        "dwmapi\\DwmUnregisterThumbnail",
    ]:
        check(fn in ahk, f"R1: DWM API call present: {fn}")

    check("0x0021" in ahk and re.search(r"return\s+4\b", ahk) is not None, "R1: WM_MOUSEACTIVATE (0x0021) -> return 4")
    check("0x024B" in ahk and re.search(r"return\s+3\b", ahk) is not None, "R1: WM_POINTERACTIVATE (0x024B) -> return 3")
    check("0x08000000" in ahk, "R1: WS_EX_NOACTIVATE (0x08000000) present")

    mirror_section = extract_function_body(ahk, "StartMirrorMode") or ahk
    has_ws_ex_transparent = re.search(r"(?i)(WS_EX_TRANSPARENT|\+E0x0*20\b)", mirror_section) is not None
    check(not has_ws_ex_transparent, "R1: No WS_EX_TRANSPARENT (+E0x20) on MirrorHost")
    check("MirrorHost" in ahk and "PipGui" in ahk, "R1: MirrorHost and PipGui present")
    for mode in ['"pronto"', '"video"', '"espelhar"', '"assinar"']:
        check(mode in ahk, f"R1: State machine mode {mode} present")

    # v3.1 Natural Video State & Clean Red-Button Widget Checks
    init_body = extract_function_body(ahk, "InitApp")
    watchdog_body = extract_function_body(ahk, "WatchdogTick")
    create_panel_body = extract_function_body(ahk, "CreatePanel")
    check("EnsureNaturalVideos()" in init_body, "UX-v3.1: EnsureNaturalVideos() starts videos automatically on startup")
    check("EnsureNaturalVideos()" in watchdog_body, "UX-v3.1: EnsureNaturalVideos() starts videos automatically when monitor connects")
    check("ActiveBadge" in ahk and "BackgroundD93025" in create_panel_body, "UX-v3.1: Vivid red ActiveBadge (#D93025) created")
    check("ActiveReturnBtn.OnEvent(\"Click\", ReturnToVideos)" in create_panel_body, "UX-v3.1: Clicking red ActiveBadge returns to videos")
    check(
        "AddCheckBox" not in create_panel_body and "AddDropDownList" not in create_panel_body,
        "UX-v3.1: Floating menu has zero unnecessary checkboxes or dropdowns",
    )
    check(
        re.search(r"(?i)\bTrayTip\b", ahk) is None,
        "UX-v3.1: Zero intrusive TrayTip alerts/popups in MonitorPaciente.ahk",
    )
    check("EvaluateIdleReturn" in ahk, "UX-v3.1: Silent idle return helper EvaluateIdleReturn present")

    # ------------------------------------------------------------------
    # BUG-05: Per-Monitor DPI v2
    # ------------------------------------------------------------------
    check("SetProcessDpiAwarenessContext" in ahk and "-4" in ahk, "BUG-05: SetProcessDpiAwarenessContext(-4) present")
    check("SetThreadDpiAwarenessContext" in ahk and "-4" in ahk, "BUG-05: SetThreadDpiAwarenessContext(-4) present")
    check("-DPIScale" in ahk, "BUG-05: -DPIScale used on DWM host GUIs")

    # ------------------------------------------------------------------
    # BUG-03: VLC flags, no blind Send "f" / {Space}
    # ------------------------------------------------------------------
    for flag in ["--fullscreen", "--qt-minimal-view", "--no-osd"]:
        check(flag in ahk, f"BUG-03: VLC launch flag present: {flag}")
    check(
        re.search(r'(?i)\bSend\s*\(?\s*["\']f["\']', ahk) is None,
        'BUG-03: No blind Send "f" in MonitorPaciente.ahk',
    )
    check(
        re.search(r'(?i)\bSend\s*\(?\s*["\']\{Space\}["\']', ahk) is None,
        'BUG-03: No blind Send "{Space}" in MonitorPaciente.ahk',
    )

    # ------------------------------------------------------------------
    # BUG-04: Safe {F11} gated by IsBrowserProcess
    # ------------------------------------------------------------------
    check("IsBrowserProcess" in ahk and "{F11}" in ahk, "BUG-04: IsBrowserProcess gates {F11}")

    # ------------------------------------------------------------------
    # BUG-07: VLC before MPV priority & HTTP sync
    # ------------------------------------------------------------------
    for fn_name in ["PlayerHwnd", "SendMediaCommand", "StartVideos"]:
        body = extract_function_body(ahk, fn_name)
        vlc_pos = body.lower().find("vlc")
        mpv_pos = body.lower().find("mpv")
        check(
            body != "" and vlc_pos != -1 and (mpv_pos == -1 or vlc_pos < mpv_pos),
            f"BUG-07: VLC prioritized before MPV in {fn_name}()",
        )
    check("18421" in ahk and "pl_forcepause" in ahk and "pl_play" in ahk, "BUG-07: VLC HTTP deterministic pause/play sync")

    # ------------------------------------------------------------------
    # BUG-08: DragPanel over non-clickable Static controls using = (not ==)
    # ------------------------------------------------------------------
    drag_body = extract_function_body(ahk, "DragPanel")
    check("GuiCtrlFromHwnd" in drag_body, "BUG-08: GuiCtrlFromHwnd used in DragPanel")
    check(
        re.search(r"ctrl\.Gui\s*=\s*\w+", drag_body) is not None
        and "ctrl.Gui ==" not in drag_body,
        "BUG-08: ctrl.Gui = (object identity, not ==) in DragPanel",
    )
    check("!IsClickableLabelCtrl(ctrl)" in drag_body, "UX-v3.1: Clickable pill/red-badge labels are not swallowed by DragPanel")

    # ------------------------------------------------------------------
    # BUG-06: MainButton wired & updated + testability seam
    # ------------------------------------------------------------------
    check(
        re.search(r"MainButton\s*:=\s*Panel\.Add(Button|\(\s*['\"]Button['\"])", ahk) is not None,
        "BUG-06: MainButton assigned to real GUI button",
    )
    update_btn_body = extract_function_body(ahk, "UpdateMainButton")
    check("MainButton.Text" in update_btn_body, "BUG-06: UpdateMainButton() updates MainButton.Text")
    check("A_LineFile = A_ScriptFullPath" in ahk, "SPEC 6.1: A_LineFile = A_ScriptFullPath testability seam present")

    # ------------------------------------------------------------------
    # BUG-02: Monitor selector in TrayMenu & persistence
    # ------------------------------------------------------------------
    check("ResolvePatientMonitor" in ahk, "BUG-02: ResolvePatientMonitor helper present")
    check("TrayMonitorSubmenu" in ahk and "monitores" in ahk, "BUG-02: 3+ monitor Tray submenu and [monitores] ini persistence present")

    # ------------------------------------------------------------------
    # BUG-09 & R4: INSTALAR.bat, CORRIGIR-TOUCH.bat, docs
    # ------------------------------------------------------------------
    check(
        "AutoHotkey64.exe" in install and re.search(r"(?i)v2", install) is not None,
        "BUG-09: INSTALAR.bat validates AutoHotkey v2 specifically",
    )
    check(
        re.search(r"(?i)exit\s+/b\s+1", install) is not None,
        "BUG-09: INSTALAR.bat exits with code 1 when AutoHotkey v2 is missing",
    )
    check(
        "Microsoft.TabletPCSettings" in touch,
        "R4: CORRIGIR-TOUCH.bat invokes Microsoft.TabletPCSettings",
    )
    for doc_name, doc_text in [("COMO-CONFIGURAR.md", config), ("README.md", readme)]:
        check("Espelhar" in doc_text, f"R4: {doc_name} documents Modo Espelhar")
        check("Assinar" in doc_text, f"R4: {doc_name} documents Modo Assinar")
        check("vermelho" in doc_text.lower(), f"UX-v3.1: {doc_name} documents red active return button")

    print(f"SUMMARY: pass={PASS_COUNT} fail={FAIL_COUNT}")
    return 0 if FAIL_COUNT == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
