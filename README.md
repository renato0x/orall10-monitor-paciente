# orall10-monitor-paciente

Ferramenta da Orall10 para o monitor portátil touchscreen do paciente na clínica, projetada com **fluxo natural**: sempre que não estiver em uso pelo operador, o monitor portátil **entra e permanece automaticamente passando os vídeos**. Quando o operador quiser mostrar algo, aciona uma exceção rápida por um menu flutuante mínimo, que se transforma em um **botão vermelho vivo** para voltar ao normal em um clique.

## Como funciona na prática

1. **Estado Natural (Automático):**
   - Ao ligar o PC ou plugar o monitor portátil, os vídeos de `C:\MonitorPaciente\Videos` iniciam sozinhos em tela cheia minimalista no monitor do paciente, sem roubar o foco do operador.
   - No canto da tela do operador fica apenas uma pílula discreta: **`[ ⋮⋮ Paciente ▾ ]`**.
2. **Menu Flutuante Enxuto (só o essencial):**
   - Ao clicar em **`Paciente ▾`**, abre um menu limpo com a janela focada e apenas duas ações:
     - **`ESPELHAR TELA`** — mantém o app na tela do operador e projeta uma cópia ao vivo (via Windows DWM) no monitor do paciente, com **toque e foco bloqueados**.
     - **`ASSINAR (TOQUE)`** — leva a janela para o paciente rolar/assinar pelo toque e abre automaticamente uma **Visão da Tela do Paciente (PiP)** ao vivo na tela do operador.
3. **Exceção Ativa (Botão Vermelho):**
   - Enquanto uma tela está no paciente, o menu recolhe e fica um **botão vermelho vivo** no canto: **`[ ■ TELA NO PACIENTE • VOLTAR ]`** (ou **`■ ASSINANDO • VOLTAR`**).
   - **Para voltar ao normal (vídeos):** basta **1 clique no botão vermelho**, fechar a janela mostrada (volta sozinho na hora), ou deixar o PC 15 minutos totalmente parado (almoço/fim de turno — retorno silencioso, sem pop-ups nem alertas).
4. **Opções técnicas de TI (escondidas da rotina):**
   - Clique com o botão direito no ícone do programa na bandeja do Windows (perto do relógio) para liberar/prender o mouse manualmente, escolher qual monitor é o do paciente (em PCs com 3+ telas) ou sair.

## O que tem aqui

- `MonitorPaciente.ahk` — aplicação em AutoHotkey v2 com vídeos automáticos como estado natural, espelhamento DWM (`dwmapi.dll`), PiP de assinatura, pílula flutuante + botão vermelho ativo e proteção contra queda de cabo USB-C/HDMI.
- `INSTALAR.bat` — valida o AutoHotkey v2, verifica VLC/MPV, cria `C:\MonitorPaciente\Videos` e `C:\MonitorPaciente\App`, instala o script e configura abertura automática com o Windows.
- `CORRIGIR-TOUCH.bat` — abre `control.exe /name Microsoft.TabletPCSettings` para vincular o toque ao monitor portátil.
- `COMO-CONFIGURAR.md` — guia completo de configuração do Windows, endurecimento do touchscreen (`AllowEdgeSwipe=0`), fluxo no Denvia e checklist de validação.

## Requisitos

- Windows 10/11 com 2 ou mais monitores em modo **Estender** (monitor do atendente como principal).
- [AutoHotkey v2](https://www.autohotkey.com/) (`winget install AutoHotkey.AutoHotkey`).
- [VLC](https://www.videolan.org/vlc/) (o **mpv** entra apenas como reserva caso o VLC não esteja instalado).
- Vídeos em `C:\MonitorPaciente\Videos` (`.mp4`, `.mkv`, `.avi`, `.mov`, `.webm`, `.wmv`, `.m4v`).

## Atalhos de teclado (seguros para ABNT2)

- `Ctrl+Shift+Alt+E` — **Espelhar Tela** (mantém janela no operador + projeta no paciente)
- `Ctrl+Shift+Alt+A` — **Assinar / Toque** (envia janela ao paciente + abre visão PiP)
- `Ctrl+Shift+Alt+B` — **Voltar ao Normal** (encerra tela e retoma vídeos)
- `Ctrl+Shift+Alt+V` — Forçar / recuperar vídeos
- `Ctrl+Shift+Alt+P` — Abrir / fechar o menu flutuante
- `Ctrl+Shift+Alt+M` — Prender / liberar mouse na tela do atendente
- `Ctrl+Shift+Alt+X` — Fechar o Monitor do Paciente
