@echo off
chcp 65001 >nul
rem Monitor do Paciente - abre a janela CERTA para amarrar o toque na tela do paciente
rem (Nao use tabletpc.cpl, pois ela abre "Caneta e Toque" e nao corrige o mapeamento de monitor.)
rem
rem Passos na janela "Configuracoes do Tablet PC":
rem   1. Clique em "Configurar..." -> "Entrada por toque"
rem   2. Se a tela branca aparecer no monitor do atendente: aperte ENTER (NAO toque!)
rem   3. Quando a tela branca aparecer no monitor do paciente: toque nela com o dedo
rem   4. Ao finalizar, clique em OK para salvar o mapeamento
rem
rem Dica de seguranca LGPD / Toque:
rem   - Oculte a barra de tarefas nas telas secundarias (Configuracoes -> Personalizacao -> Barra de tarefas)
rem   - Para evitar que o paciente deslize da borda e abra menus do Windows,
rem     configure AllowEdgeSwipe=0 no Registro (ver instrucoes em COMO-CONFIGURAR.md).

echo Abrindo Configuracoes do Tablet PC para calibrar o toque na tela do paciente...
echo.
echo Instrucoes rapidas:
echo   1. Clique em "Configurar" ^> "Entrada por toque"
echo   2. Tela branca no monitor do ATENDENTE: aperte ENTER ^(nao toque^)
echo   3. Tela branca no monitor do PACIENTE: toque com o dedo
echo   4. Consulte COMO-CONFIGURAR.md para desativar gestos de borda ^(AllowEdgeSwipe=0^)
echo.

start "" control.exe /name Microsoft.TabletPCSettings
