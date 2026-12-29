# orall10-monitor-paciente (v4.0)

Ferramenta da Orall10 para o monitor portátil touchscreen `16:9` do paciente na clínica, projetada com **fluxo natural**: sempre que não estiver em uso pelo operador, o monitor portátil reproduz automaticamente os vídeos da clínica pelo **player nativo embutido do Windows** (zero diálogos de erro/crash). Para mostrar telas ou colher assinatura, o operador conta com um painel profissional redesenhado com prévia ao vivo da tela do paciente e retorno em 1 clique.

## Novidades e funcionamento na prática (v4.0)

1. **Reprodução Natural de Vídeos (Player Nativo Embutido — Zero Crash)**
   - Ao ligar o PC ou conectar o monitor portátil, os vídeos de `C:\MonitorPaciente\Videos` iniciam automaticamente em tela cheia no monitor do paciente, sem roubar o foco do operador e com toque bloqueado.
   - Utiliza o **player nativo embutido do Windows** (`WMPlayer.OCX`) dentro do próprio processo — **não depende mais do VLC** e elimina definitivamente diálogos de falha (`VLC crash reporting`) ao entrar e sair dos modos.
   - Suporta opcionalmente o **`mpv`** (`mpv.exe`, recomendado caso utilize vídeos `.mkv` ou `.webm`).

2. **Modo Espelhar (`16:9` + Cursor ao Vivo + Área)**
   - Mantém o monitor principal do operador livre para outras tarefas/janelas enquanto projeta a janela selecionada no monitor `16:9` do paciente (via Windows DWM) com **toque e foco bloqueados**.
   - **Proporção `16:9` aproveitada**: adapta automaticamente a janela para a proporção `16:9` do paciente (com opções de enquadramento **`adaptar`**, **`preencher`** e **`original`**) ou permite selecionar um recorte específico da tela com **`Espelhar Área`**.
   - **Cursor visível ao vivo**: exibe o ponteiro do mouse claramente sobre a visualização no monitor do paciente, acompanhando a posição real do mouse para o operador apontar exames, orçamentos e imagens.

3. **Modo Assinar (Toque)**
   - Move a janela escolhida (ex.: aba separada de contrato do Denvia) para a tela touchscreen do paciente.
   - Mantém o painel do operador aberto com **prévia ao vivo (DWM)** do que o paciente está vendo, além dos botões **`Guiar o paciente com o mouse`** e **`Encerrar e voltar aos vídeos`**.

4. **Painel do Operador Redesenhado**
   - **Barra recolhida (`MiniPanel`)** no canto inferior direito com alça de arraste (`drag grip`), indicador de status (`Paciente · Vídeos` / `Paciente · Pronto`) e botão **`Painel`**. Quando Espelhar ou Assinar está ativo, a barra muda para **vermelho de alto contraste** (**`Espelhando · Encerrar`** ou **`Assinatura · Encerrar`**).
   - **Painel expandido (`Tela do Paciente`)** em paleta clara clínica de alto contraste, com chip de status colorido, **prévia ao vivo (DWM)** da tela do paciente, indicador da janela selecionada, ações principais/secundárias contextuais e rodapé com trava do mouse e **`Próximo vídeo`**.
   - Retorno silencioso automático (sem pop-ups nem TrayTips intrusivos) ao fechar a janela mostrada ou após 15 minutos de inatividade total, além de proteção em monitor único caso o cabo seja desconectado.

5. **Opções técnicas na bandeja do Windows**
   - Clique com o botão direito no ícone perto do relógio para prender/liberar o mouse, alternar enquadramento, escolher qual monitor é o do paciente (em PCs com 3+ telas), abrir a pasta de vídeos ou sair.

## O que tem aqui

- `MonitorPaciente.ahk` — aplicação v4.0 em AutoHotkey v2 com player nativo embutido (`WMPlayer.OCX`) + suporte opcional a `mpv`, espelhamento `16:9` (DWM + `Espelhar Área`) com cursor ao vivo, modo Assinar com prévia no painel, painel profissional redesenhado e proteção contra queda de cabo USB-C/HDMI.
- `INSTALAR.bat` — valida o AutoHotkey v2, verifica suporte opcional a `mpv`, cria `C:\MonitorPaciente\Videos` e `C:\MonitorPaciente\App`, instala o script e configura abertura automática com o Windows.
- `CORRIGIR-TOUCH.bat` — abre `control.exe /name Microsoft.TabletPCSettings` para vincular o toque ao monitor portátil.
- `COMO-CONFIGURAR.md` — guia completo de configuração do Windows (`Win+P > Estender`, `AllowEdgeSwipe=0`), fluxo no Denvia e checklist pré-paciente.

## Requisitos

- Windows 10/11 com 2 ou mais monitores em modo **Estender** (`Win+P > Estender`, monitor do atendente como principal).
- [AutoHotkey v2](https://www.autohotkey.com/) (`winget install AutoHotkey.AutoHotkey`).
- **Sem requisito de VLC**: o player nativo embutido do Windows já funciona automaticamente; instale o **`mpv`** apenas opcionalmente se quiser suporte extra a `.mkv`/`.webm`.
- Vídeos em `C:\MonitorPaciente\Videos` (`.mp4`, `.m4v`, `.mov`, `.wmv`, `.avi`, `.mkv`, `.webm`).

## Atalhos de teclado (seguros para ABNT2)

- `Ctrl+Shift+Alt+E` — **Espelhar** (janela adaptada ao `16:9` no paciente + cursor visível, mantendo operador livre)
- `Ctrl+Shift+Alt+A` — **Assinar / Toque** (envia janela ao paciente + mantém painel aberto com prévia ao vivo)
- `Ctrl+Shift+Alt+V` — Iniciar / retomar vídeos
- `Ctrl+Shift+Alt+B` — **Encerrar e voltar aos vídeos**
- `Ctrl+Shift+Alt+P` — Abrir / recolher o painel do operador (`Tela do Paciente`)
- `Ctrl+Shift+Alt+M` — Prender / liberar mouse na tela do atendente (ou guiar paciente no modo Assinar)
- `Ctrl+Shift+Alt+X` — Fechar o Monitor do Paciente
