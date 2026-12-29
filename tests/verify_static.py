#!/usr/bin/env python3
"""Static, WCAG 2.1 contrast & cross-file consistency checks for Monitor do Paciente v4.0."""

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


def relative_luminance(hex_rgb: str) -> float:
    rgb = hex_rgb.strip().lstrip("#")
    if len(rgb) != 6:
        raise ValueError(f"Invalid hex RGB: {hex_rgb!r}")
    channels = []
    for i in (0, 2, 4):
        srgb = int(rgb[i : i + 2], 16) / 255.0
        lin = srgb / 12.92 if srgb <= 0.04045 else ((srgb + 0.055) / 1.055) ** 2.4
        channels.append(lin)
    return 0.2126 * channels[0] + 0.7152 * channels[1] + 0.0722 * channels[2]


def wcag_contrast_ratio(fg_hex: str, bg_hex: str) -> float:
    l1 = relative_luminance(fg_hex)
    l2 = relative_luminance(bg_hex)
    lighter, darker = max(l1, l2), min(l1, l2)
    return (lighter + 0.05) / (darker + 0.05)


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
    # R4: No AltGr-colliding ^! hotkeys anywhere; dynamic ^+! only
    # ------------------------------------------------------------------
    legacy_ahk_hotkeys = re.findall(r"(?i)\^![a-z]", ahk)
    check(not legacy_ahk_hotkeys, "R4: No ^!<key> hotkeys in MonitorPaciente.ahk", f"found={legacy_ahk_hotkeys}")

    legacy_ctrl_alt_mentions = []
    for name, content in texts.items():
        hits = re.findall(r"(?i)Ctrl\s*\+\s*Alt\s*\+\s*[A-Z]", content)
        if hits:
            legacy_ctrl_alt_mentions.append((name, hits))
    check(
        not legacy_ctrl_alt_mentions,
        "R4: No Ctrl+Alt+<key> mentions in any deliverable",
        f"found={legacy_ctrl_alt_mentions}",
    )

    static_hotkey_labels = re.findall(r"(?m)^\s*\^\+![a-zA-Z0-9]+\s*::", ahk)
    check(
        not static_hotkey_labels,
        "R4: No static ^+!<key>:: labels in MonitorPaciente.ahk",
        f"found={static_hotkey_labels}",
    )

    expected_keys = ["e", "a", "v", "b", "p", "m", "x"]
    for k in expected_keys:
        check(
            re.search(rf'(?i)Hotkey\s*\(\s*["\']\^\+!{k}["\']', ahk) is not None,
            f'R4: Dynamic Hotkey("^+!{k}", ...) registered in MonitorPaciente.ahk',
        )

    for doc_name, doc_text in [("INSTALAR.bat", install), ("COMO-CONFIGURAR.md", config), ("README.md", readme)]:
        for k in expected_keys:
            check(
                re.search(rf"(?i)Ctrl\s*\+\s*Shift\s*\+\s*Alt\s*\+\s*{k}\b", doc_text) is not None,
                f"R4 consistency: Ctrl+Shift+Alt+{k.upper()} documented in {doc_name}",
            )

    # ------------------------------------------------------------------
    # R1: 16:9 Patient Mirroring, Cursor Overlay, Region Mirror, No-Activate Shield
    # ------------------------------------------------------------------
    for fn in [
        "dwmapi\\DwmRegisterThumbnail",
        "dwmapi\\DwmUpdateThumbnailProperties",
        "dwmapi\\DwmQueryThumbnailSourceSize",
        "dwmapi\\DwmUnregisterThumbnail",
    ]:
        check(fn in ahk, f"R1: DWM API call present: {fn}")

    for helper in [
        "ComputeAdaptedWindowRect",
        "ComputeAspectCropRect",
        "ComputeRegionSelectionRect",
        "MapPointToRect",
        "CursorOverlay",
        "RegionSelectGui",
        "StretchBlt",
    ]:
        check(helper in ahk, f"R1: 16:9 / cursor / region symbol present: {helper}")

    check("0x08000000" in ahk, "R1: WS_EX_NOACTIVATE (0x08000000) present")
    mouse_act_body = extract_function_body(ahk, "HandleShieldNoActivate")
    ptr_act_body = extract_function_body(ahk, "HandleShieldPointerActivate")
    check("0x0021" in ahk and re.search(r"return\s+4\b", mouse_act_body) is not None, "R1: WM_MOUSEACTIVATE (0x0021) -> return 4")
    check("0x024B" in ahk and re.search(r"return\s+3\b", ptr_act_body) is not None, "R1: WM_POINTERACTIVATE (0x024B) -> return 3")

    for fn_name in ["BeginMirror", "BeginRegionMirror"]:
        body = extract_function_body(ahk, fn_name)
        has_ws_ex_transparent = re.search(r"(?i)(WS_EX_TRANSPARENT|\+E0x0*20\b)", body) is not None
        check(body != "" and not has_ws_ex_transparent, f"R1: No WS_EX_TRANSPARENT (+E0x20) on MirrorHost in {fn_name}()")

    check("MirrorHost" in ahk, "R1: MirrorHost GUI present")
    for mode in ['"pronto"', '"video"', '"espelhar"', '"assinar"', '"Espelhar Janela"', '"Espelhar Área"', '"Assinar (Toque)"']:
        check(mode in ahk, f"R1: Mode / action {mode} present")

    # ------------------------------------------------------------------
    # R2: Native WMPlayer.OCX Player & Definitive Elimination of VLC Crash
    # ------------------------------------------------------------------
    check("WMPlayer.OCX" in ahk, "R2: Built-in WMPlayer.OCX native player present")
    check(
        re.search(r"enableErrorDialogs\s*:=\s*false", ahk) is not None,
        "R2: Wmp.settings.enableErrorDialogs := false set",
    )
    check("IsValidPlayerWindow" in ahk, "R2: IsValidPlayerWindow() guard present")

    close_crash_body = extract_function_body(ahk, "CloseCrashDialogs")
    check(
        "ahk_exe vlc.exe" in close_crash_body and "#32770" not in close_crash_body,
        "R2: CloseCrashDialogs() scans all ahk_exe vlc.exe windows (not restricted to #32770)",
    )

    select_engine_body = extract_function_body(ahk, "SelectPlayerEngine")
    auto_tail = select_engine_body.split('if (cfg = "nativo")', 1)[-1] if 'if (cfg = "nativo")' in select_engine_body else ""
    check(
        select_engine_body != "" and '"vlc"' not in auto_tail,
        'R2: SelectPlayerEngine() never defaults to "vlc" in "auto" mode',
    )

    for forbidden in ["--extraintf=http", "--qt-minimal-view", "pl_forcepause", "18421", "--fullscreen"]:
        check(forbidden not in ahk, f"R2: Legacy VLC bug trigger absent: {forbidden}")

    check(
        re.search(r'(?i)\bSend\s*\(?\s*["\']\{Space\}["\']', ahk) is None,
        'R2: No blind Send "{Space}" in MonitorPaciente.ahk',
    )

    # ------------------------------------------------------------------
    # R3: Redesigned Clinical Operator Panel + WCAG 2.1 Contrast (>= 4.5:1)
    # ------------------------------------------------------------------
    init_body = extract_function_body(ahk, "InitApp")
    watchdog_body = extract_function_body(ahk, "WatchdogTick")
    create_panel_body = extract_function_body(ahk, "CreatePanel")
    check("EnsureNaturalVideos()" in init_body, "R3/R4: EnsureNaturalVideos() starts videos automatically on startup")
    check("EnsureNaturalVideos()" in watchdog_body, "R3/R4: EnsureNaturalVideos() starts videos automatically when monitor connects")
    check("MiniPanel" in ahk and "MiniGripBg" in create_panel_body, "R3: Redesigned MiniPanel with drag grip created")
    check("PreviewFrame" in create_panel_body and "ChipText" in create_panel_body, "R3: Expanded Panel has live PreviewFrame & ChipText")
    check(
        "AddCheckBox" not in create_panel_body and "AddDropDownList" not in create_panel_body,
        "R3: Floating panel has zero unnecessary checkboxes or dropdowns",
    )

    palette = dict(re.findall(r'(?m)^\s*global\s+(C_[A-Z0-9_]+)\s*:=\s*"([0-9A-Fa-f]{6})"', ahk))
    required_palette_keys = [
        "C_SURFACE",
        "C_LAYER",
        "C_BORDER",
        "C_TEXT",
        "C_TEXT2",
        "C_MUTED",
        "C_PRIMARY",
        "C_PRIMARY_HOVER",
        "C_SECONDARY",
        "C_SECONDARY_HOVER",
        "C_DANGER",
        "C_DANGER_HOVER",
        "C_DANGER_DEEP",
        "C_ON_DARK",
        "C_PREVIEW_BG",
        "C_PREVIEW_TEXT",
        "C_DISABLED_BG",
        "C_DISABLED_TEXT",
    ]
    missing_palette = [k for k in required_palette_keys if k not in palette]
    check(not missing_palette, "R3: All Clinical Slate Light C_* palette constants parsed", f"missing={missing_palette}")

    if not missing_palette:
        contrast_pairs = [
            ("C_TEXT", "C_SURFACE"),
            ("C_TEXT2", "C_SURFACE"),
            ("C_TEXT2", "C_LAYER"),
            ("C_MUTED", "C_SURFACE"),
            ("C_MUTED", "C_LAYER"),
            ("C_ON_DARK", "C_PRIMARY"),
            ("C_ON_DARK", "C_PRIMARY_HOVER"),
            ("C_ON_DARK", "C_DANGER"),
            ("C_ON_DARK", "C_DANGER_HOVER"),
            ("C_ON_DARK", "C_DANGER_DEEP"),
            ("C_TEXT", "C_SECONDARY"),
            ("C_TEXT", "C_SECONDARY_HOVER"),
            ("C_TEXT2", "C_SECONDARY"),
            ("C_DISABLED_TEXT", "C_DISABLED_BG"),
            ("C_PREVIEW_TEXT", "C_PREVIEW_BG"),
        ]
        for fg_k, bg_k in contrast_pairs:
            ratio = wcag_contrast_ratio(palette[fg_k], palette[bg_k])
            check(
                ratio >= 4.5,
                f"R3 WCAG 2.1 contrast >= 4.5:1 for {fg_k}/{bg_k} (#{palette[fg_k]} on #{palette[bg_k]})",
                f"ratio={ratio:.2f}",
            )

    status_body = extract_function_body(ahk, "StatusInfoForMode")
    status_chips = re.findall(
        r'\{label:\s*"([^"]+)",\s*bg:\s*"([0-9A-Fa-f]{6})",\s*fg:\s*"([0-9A-Fa-f]{6})"',
        status_body,
    )
    check(len(status_chips) >= 6, "R3: StatusInfoForMode defines all status chips", f"count={len(status_chips)}")
    for label, bg_hex, fg_hex in status_chips:
        ratio = wcag_contrast_ratio(fg_hex, bg_hex)
        check(
            ratio >= 4.5,
            f"R3 WCAG 2.1 chip contrast >= 4.5:1 for '{label}' (#{fg_hex} on #{bg_hex})",
            f"ratio={ratio:.2f}",
        )

    # ------------------------------------------------------------------
    # R4: Preserved Core Fixes (DPI, Browser F11, DragPanel, Monitors, Seam, Zero TrayTip)
    # ------------------------------------------------------------------
    check(
        re.search(r"(?i)\bTrayTip\b", ahk) is None,
        "R4: Zero intrusive TrayTip alerts/popups in MonitorPaciente.ahk",
    )
    check("EvaluateIdleReturn" in ahk, "R4: Silent idle return helper EvaluateIdleReturn present")
    check("SetProcessDpiAwarenessContext" in ahk and "-4" in ahk, "R4: SetProcessDpiAwarenessContext(-4) present")
    check("SetThreadDpiAwarenessContext" in ahk and "-4" in ahk, "R4: SetThreadDpiAwarenessContext(-4) present")
    check("-DPIScale" in ahk, "R4: -DPIScale used on DWM host GUIs")
    check("IsBrowserProcess" in ahk and "{F11}" in ahk, "R4: IsBrowserProcess gates {F11}")

    drag_body = extract_function_body(ahk, "DragPanel")
    check("GuiCtrlFromHwnd" in drag_body, "R4: GuiCtrlFromHwnd used in DragPanel")
    check(
        re.search(r"(?i)ctrl\.Gui\s*=\s*\w+", drag_body) is not None
        and "ctrl.Gui ==" not in drag_body,
        "R4: ctrl.Gui = (object identity, not ==) in DragPanel",
    )
    check("!IsUiButtonCtrl(ctrl)" in drag_body, "R3/R4: Clickable UI buttons are not swallowed by DragPanel")

    check(
        re.search(r"MainButton\s*:=\s*AddUiButton\(", ahk) is not None,
        "R3/R4: MainButton wired via AddUiButton()",
    )
    update_ui_body = extract_function_body(ahk, "UpdateUi")
    check("StyleUiButton(MainButton," in update_ui_body, "R3/R4: UpdateUi() updates MainButton text and style")
    check("A_LineFile = A_ScriptFullPath" in ahk, "R4: A_LineFile = A_ScriptFullPath testability seam present")

    check("ResolvePatientMonitor" in ahk, "R4: ResolvePatientMonitor helper present")
    check("TrayMonitorSubmenu" in ahk and "monitores" in ahk, "R4: 3+ monitor Tray submenu and [monitores] ini persistence present")

    # ------------------------------------------------------------------
    # R4 & v4.0 Installer, Touch Script & Docs Checks
    # ------------------------------------------------------------------
    check(
        "AutoHotkey64.exe" in install and re.search(r"(?i)v2", install) is not None,
        "R4: INSTALAR.bat validates AutoHotkey v2 specifically",
    )
    check(
        re.search(r"(?i)exit\s+/b\s+1", install) is not None,
        "R4: INSTALAR.bat exits with code 1 when AutoHotkey v2 is missing",
    )
    check(
        "nativo embutido" in install.lower() and "sem vlc" in install.lower() and "sem precisar de vlc" in install.lower(),
        "R2/Docs: INSTALAR.bat documents built-in native player without requiring VLC",
    )
    check(
        "Microsoft.TabletPCSettings" in touch,
        "R4: CORRIGIR-TOUCH.bat invokes Microsoft.TabletPCSettings",
    )

    for doc_name, doc_text in [("COMO-CONFIGURAR.md", config), ("README.md", readme)]:
        low = doc_text.lower()
        check("espelhar" in low, f"R4/Docs: {doc_name} documents Modo Espelhar")
        check("assinar" in low, f"R4/Docs: {doc_name} documents Modo Assinar")
        check("cursor" in low and ("visível" in low or "visivel" in low), f"R1/Docs: {doc_name} documents visible cursor")
        check("espelhar área" in low or "espelhar area" in low, f"R1/Docs: {doc_name} documents Espelhar Área")
        check("prévia" in low or "previa" in low, f"R3/Docs: {doc_name} documents redesigned panel live preview")
        check("vermelh" in low, f"R3/Docs: {doc_name} documents high-contrast red active bar")
        check("nativo" in low and "vlc" in low, f"R2/Docs: {doc_name} documents native player replacing VLC requirement")

    check(
        "5 ciclos" in config.lower(),
        "R2/Docs: COMO-CONFIGURAR.md includes 5-cycle pre-patient checklist",
    )

    print(f"SUMMARY: pass={PASS_COUNT} fail={FAIL_COUNT}")
    return 0 if FAIL_COUNT == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
