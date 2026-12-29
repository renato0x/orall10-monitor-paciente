@echo off
setlocal EnableExtensions
chcp 65001 >nul

echo ==================================================
echo  Monitor do Paciente v4.0 - Instalador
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

echo [OK] Player de video nativo embutido do Windows sera usado automaticamente ^(sem VLC nem dialogos de falha^).

set "MPV_OK="
if exist "C:\MonitorPaciente\App\mpv.exe" set "MPV_OK=C:\MonitorPaciente\App\mpv.exe"
if not defined MPV_OK if exist "%ProgramFiles%\mpv\mpv.exe" set "MPV_OK=%ProgramFiles%\mpv\mpv.exe"
if not defined MPV_OK if exist "%LocalAppData%\Microsoft\WinGet\Links\mpv.exe" set "MPV_OK=%LocalAppData%\Microsoft\WinGet\Links\mpv.exe"
if not defined MPV_OK if exist "%UserProfile%\scoop\apps\mpv\current\mpv.exe" set "MPV_OK=%UserProfile%\scoop\apps\mpv\current\mpv.exe"
if not defined MPV_OK (
    for /f "delims=" %%I in ('where mpv.exe 2^>nul') do (
        if not defined MPV_OK set "MPV_OK=%%I"
    )
)
if defined MPV_OK (
    echo [OK] MPV opcional encontrado: "%MPV_OK%" ^(suporte extra para .mkv/.webm^).
) else (
    echo [INFO] MPV opcional nao encontrado ^(nao obrigatorio; recomendado apenas se usar videos .mkv/.webm^).
)

start "" "%AHK_V2%" "C:\MonitorPaciente\App\MonitorPaciente.ahk"
if errorlevel 1 (
    echo [ERRO] Nao foi possivel iniciar C:\MonitorPaciente\App\MonitorPaciente.ahk com o AutoHotkey v2.
    pause
    exit /b 1
)

echo.
echo Monitor do Paciente v4.0 instalado e iniciado com sucesso!
echo - Coloque os videos ^(.mp4, .m4v, .mov, .wmv, .avi^) em: C:\MonitorPaciente\Videos
echo - O player nativo embutido inicia automaticamente sem precisar de VLC.
echo - O painel abre sozinho quando o Windows iniciar ^(via C:\MonitorPaciente\App\MonitorPaciente.ahk^).
echo.
echo Atalhos principais ^(seguros para teclado ABNT2^):
echo   Ctrl+Shift+Alt+E  - Modo Espelhar ^(janela adaptada ao 16:9 + cursor visivel no paciente^)
echo   Ctrl+Shift+Alt+A  - Modo Assinar / Toque ^(envia janela ao paciente + previa no painel^)
echo   Ctrl+Shift+Alt+V  - Iniciar / retomar videos
echo   Ctrl+Shift+Alt+B  - Encerrar modo ativo e voltar aos videos
echo   Ctrl+Shift+Alt+P  - Abrir / recolher o painel do operador
echo   Ctrl+Shift+Alt+M  - Prender / liberar mouse ^(ou guiar paciente no modo Assinar^)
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
