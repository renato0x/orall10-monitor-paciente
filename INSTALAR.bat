@echo off
setlocal EnableExtensions
chcp 65001 >nul

echo ==================================================
echo  Monitor do Paciente - Instalador
echo ==================================================
echo.

set "AHK_V2="

if exist "%ProgramFiles%\AutoHotkey\v2\AutoHotkey64.exe" set "AHK_V2=%ProgramFiles%\AutoHotkey\v2\AutoHotkey64.exe"
if not defined AHK_V2 if exist "%ProgramFiles%\AutoHotkey\v2\AutoHotkey32.exe" set "AHK_V2=%ProgramFiles%\AutoHotkey\v2\AutoHotkey32.exe"
if not defined AHK_V2 if exist "%LocalAppData%\Programs\AutoHotkey\v2\AutoHotkey64.exe" set "AHK_V2=%LocalAppData%\Programs\AutoHotkey\v2\AutoHotkey64.exe"
if not defined AHK_V2 if exist "%LocalAppData%\Programs\AutoHotkey\v2\AutoHotkey32.exe" set "AHK_V2=%LocalAppData%\Programs\AutoHotkey\v2\AutoHotkey32.exe"

if not defined AHK_V2 (
    for /f "delims=" %%I in ('where AutoHotkey64.exe 2^>nul') do (
        if not defined AHK_V2 set "AHK_V2=%%I"
    )
)
if not defined AHK_V2 (
    for /f "delims=" %%I in ('where AutoHotkey32.exe 2^>nul') do (
        if not defined AHK_V2 set "AHK_V2=%%I"
    )
)

if not defined AHK_V2 call :CheckAhkRegistry "HKLM\SOFTWARE\AutoHotkey"
if not defined AHK_V2 call :CheckAhkRegistry "HKCU\SOFTWARE\AutoHotkey"
if not defined AHK_V2 call :CheckAhkRegistry "HKLM\SOFTWARE\WOW6432Node\AutoHotkey"

if not defined AHK_V2 (
    echo [ERRO] AutoHotkey v2 nao encontrado neste computador.
    echo        Instalacoes apenas do AutoHotkey v1 nao sao compativeis.
    echo.
    echo Como instalar o AutoHotkey v2:
    echo   1. Pelo terminal ^(winget^):
    echo      winget install AutoHotkey.AutoHotkey
    echo   2. Ou baixe o instalador oficial v2 em:
    echo      https://www.autohotkey.com/
    echo.
    echo Depois de instalar o AutoHotkey v2, execute este INSTALAR.bat novamente.
    pause
    exit /b 1
)

echo [OK] AutoHotkey v2 encontrado: "%AHK_V2%"

if not exist "%~dp0MonitorPaciente.ahk" (
    echo [ERRO] Arquivo "%~dp0MonitorPaciente.ahk" nao encontrado na pasta do instalador.
    pause
    exit /b 1
)

if not exist "C:\MonitorPaciente\Videos" mkdir "C:\MonitorPaciente\Videos" 2>nul
if not exist "C:\MonitorPaciente\Videos" (
    echo [ERRO] Nao foi possivel criar a pasta C:\MonitorPaciente\Videos.
    pause
    exit /b 1
)

if not exist "C:\MonitorPaciente\App" mkdir "C:\MonitorPaciente\App" 2>nul
if not exist "C:\MonitorPaciente\App" (
    echo [ERRO] Nao foi possivel criar a pasta C:\MonitorPaciente\App.
    pause
    exit /b 1
)

copy /Y "%~dp0MonitorPaciente.ahk" "C:\MonitorPaciente\App\MonitorPaciente.ahk" >nul
if errorlevel 1 (
    echo [ERRO] Falha ao copiar MonitorPaciente.ahk para C:\MonitorPaciente\App\MonitorPaciente.ahk.
    echo        Verifique permissoes ou se o script ja esta em uso sem permissao de escrita.
    pause
    exit /b 1
)
echo [OK] Script copiado para C:\MonitorPaciente\App\MonitorPaciente.ahk

set "PLAYER_OK="
if exist "%ProgramFiles%\VideoLAN\VLC\vlc.exe" set "PLAYER_OK=%ProgramFiles%\VideoLAN\VLC\vlc.exe"
if not defined PLAYER_OK if exist "%ProgramFiles(x86)%\VideoLAN\VLC\vlc.exe" set "PLAYER_OK=%ProgramFiles(x86)%\VideoLAN\VLC\vlc.exe"

if defined PLAYER_OK (
    echo [OK] VLC encontrado: "%PLAYER_OK%"
    goto :PlayerDone
)

echo [AVISO] VLC nao encontrado nas pastas padrao. Verificando MPV reserva...
if exist "C:\MonitorPaciente\App\mpv.exe" set "PLAYER_OK=C:\MonitorPaciente\App\mpv.exe"
if not defined PLAYER_OK if exist "%ProgramFiles%\mpv\mpv.exe" set "PLAYER_OK=%ProgramFiles%\mpv\mpv.exe"
if not defined PLAYER_OK if exist "%LocalAppData%\Microsoft\WinGet\Links\mpv.exe" set "PLAYER_OK=%LocalAppData%\Microsoft\WinGet\Links\mpv.exe"
if not defined PLAYER_OK if exist "%UserProfile%\scoop\apps\mpv\current\mpv.exe" set "PLAYER_OK=%UserProfile%\scoop\apps\mpv\current\mpv.exe"
if not defined PLAYER_OK (
    for /f "delims=" %%I in ('where mpv.exe 2^>nul') do (
        if not defined PLAYER_OK set "PLAYER_OK=%%I"
    )
)
if defined PLAYER_OK (
    echo [AVISO] MPV reserva encontrado: "%PLAYER_OK%"
    goto :PlayerDone
)
echo [ATENCAO] Nem o VLC nem o MPV foram encontrados neste computador.
echo           Instale o VLC ^(https://www.videolan.org/vlc/^) antes de iniciar os videos.

:PlayerDone

start "" "%AHK_V2%" "C:\MonitorPaciente\App\MonitorPaciente.ahk"
if errorlevel 1 (
    echo [ERRO] Nao foi possivel iniciar C:\MonitorPaciente\App\MonitorPaciente.ahk com o AutoHotkey v2.
    pause
    exit /b 1
)

echo.
echo Monitor do Paciente instalado e iniciado com sucesso!
echo - Coloque os videos MP4 em: C:\MonitorPaciente\Videos
echo - O painel abre sozinho quando o Windows iniciar ^(via C:\MonitorPaciente\App\MonitorPaciente.ahk^).
echo.
echo Atalhos principais ^(seguros para teclado ABNT2^):
echo   Ctrl+Shift+Alt+E  - Modo Espelhar ^(projeta janela no paciente mantendo no atendente^)
echo   Ctrl+Shift+Alt+A  - Modo Assinar / Toque ^(envia janela ao paciente + Mini-Monitor PiP^)
echo   Ctrl+Shift+Alt+V  - Iniciar / retomar videos
echo   Ctrl+Shift+Alt+B  - Voltar aos videos / trazer janela de volta
echo   Ctrl+Shift+Alt+P  - Mostrar / esconder painel
echo   Ctrl+Shift+Alt+M  - Prender / liberar mouse na tela do atendente
echo   Ctrl+Shift+Alt+X  - Fechar o Monitor do Paciente
echo.
pause
exit /b 0

:CheckAhkRegistry
set "REG_KEY=%~1"
set "AHK_REG_VER="
set "AHK_REG_DIR="
for /f "tokens=2,*" %%A in ('reg query "%REG_KEY%" /v Version 2^>nul ^| findstr /i "Version"') do set "AHK_REG_VER=%%B"
if not defined AHK_REG_VER goto :eof
echo %AHK_REG_VER% | findstr /b "2." >nul
if errorlevel 1 goto :eof
for /f "tokens=2,*" %%A in ('reg query "%REG_KEY%" /v InstallDir 2^>nul ^| findstr /i "InstallDir"') do set "AHK_REG_DIR=%%B"
if not defined AHK_REG_DIR goto :eof
if exist "%AHK_REG_DIR%\v2\AutoHotkey64.exe" set "AHK_V2=%AHK_REG_DIR%\v2\AutoHotkey64.exe" & goto :eof
if exist "%AHK_REG_DIR%\v2\AutoHotkey32.exe" set "AHK_V2=%AHK_REG_DIR%\v2\AutoHotkey32.exe" & goto :eof
if exist "%AHK_REG_DIR%\AutoHotkey64.exe" set "AHK_V2=%AHK_REG_DIR%\AutoHotkey64.exe" & goto :eof
if exist "%AHK_REG_DIR%\AutoHotkey32.exe" set "AHK_V2=%AHK_REG_DIR%\AutoHotkey32.exe" & goto :eof
if exist "%AHK_REG_DIR%\AutoHotkey.exe" set "AHK_V2=%AHK_REG_DIR%\AutoHotkey.exe" & goto :eof
goto :eof
