# orall10-monitor-paciente

Ferramenta interna da Orall10 para o monitor portátil touchscreen da tela do paciente.

Normalmente a tela do paciente exibe vídeos em repetição em tela cheia, sem mostrar área de trabalho, notificações ou dados do computador. Quando o atendente quiser, ele passa uma janela escolhida (contrato, preço etc.) para essa tela, o paciente rola e assina pelo toque, e depois os vídeos voltam do mesmo ponto.

## O que tem aqui

- `MonitorPaciente.ahk` — painel do atendente em AutoHotkey v2, com os botões **PASSAR PRO CLIENTE**, **VIDEOS** e **VOLTAR**, trava do mouse na tela do atendente, botão de minimizar (TV) e retorno automático aos vídeos.
- `INSTALAR.bat` — copia o painel para `C:\MonitorPaciente\App`, cria `C:\MonitorPaciente\Videos` e abre o painel, que passa a abrir sozinho com o Windows.
- `CORRIGIR-TOUCH.bat` — abre a janela certa das Configurações do Tablet PC para amarrar o toque na tela do paciente.
- `COMO-CONFIGURAR.md` — configuração completa: Windows em modo Estender, vídeos, fluxo do contrato no Denvia e teste obrigatório antes de usar com paciente real.

## Requisitos

- Windows com dois monitores em modo **Estender**, monitor do atendente como principal.
- [AutoHotkey v2](https://www.autohotkey.com/) instalado.
- [VLC](https://www.videolan.org/vlc/) instalado (o mpv só entra como reserva, se o VLC não estiver instalado).
- Vídeos MP4 em `C:\MonitorPaciente\Videos`.

## Uso rápido

1. Instale AutoHotkey v2 e VLC.
2. Rode `INSTALAR.bat` e coloque os MP4 em `C:\MonitorPaciente\Videos`.
3. Clique em **VIDEOS** para iniciar os vídeos na tela do paciente.
4. Para mostrar algo ao cliente: clique primeiro na janela que vai passar, confira o **Selecionado: ...** no painel e clique em **PASSAR PRO CLIENTE**. O vídeo pausa no ponto.
5. Terminou, clique em **VOLTAR**: a janela volta para o atendente e os vídeos retomam do mesmo ponto.

Atalhos: `Ctrl+Alt+V` vídeos, `Ctrl+Alt+C` passar janela ativa, `Ctrl+Alt+B` voltar janela, `Ctrl+Alt+P` mostrar/esconder painel, `Ctrl+Alt+M` prender/liberar o mouse, `Ctrl+Alt+Q` fechar o ajudante.

Antes de usar com paciente real, siga o teste obrigatório em `COMO-CONFIGURAR.md`.
