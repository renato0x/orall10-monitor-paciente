@echo off
chcp 65001 >nul
mkdir "C:\MonitorPaciente\Videos" 2>nul
mkdir "C:\MonitorPaciente\App" 2>nul
copy /Y "%~dp0MonitorPaciente.ahk" "C:\MonitorPaciente\App\MonitorPaciente.ahk" >nul
if not exist "%ProgramFiles%\VideoLAN\VLC\vlc.exe" if not exist "%ProgramFiles(x86)%\VideoLAN\VLC\vlc.exe" echo ATENCAO: VLC nao encontrado. Instale o VLC antes de clicar em VIDEOS.
start "" "C:\MonitorPaciente\App\MonitorPaciente.ahk"
echo Monitor do Paciente instalado.
echo Coloque os videos em C:\MonitorPaciente\Videos
echo O painel vai abrir sozinho quando o Windows iniciar.
echo Mouse preso na tela do atendente: Ctrl+Alt+M libera ou prende de novo.
pause
