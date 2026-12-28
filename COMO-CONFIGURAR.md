# Monitor do Paciente — Configuração e Uso na Clínica

Objetivo: manter o monitor portátil do paciente passando vídeos **automaticamente como estado natural**, e permitir que o operador exiba qualquer tela como uma **exceção rápida** — sem ficar às cegas, sem pop-ups/alertas atrapalhando o atendimento e com retorno em **1 clique num botão vermelho**.

---

## 1. Fluxo Natural de Uso (Dia a Dia)

1. **Estado Natural = Vídeos Automáticos**
   - Assim que o Windows inicia (ou assim que o cabo do monitor portátil é conectado), os vídeos da pasta `C:\MonitorPaciente\Videos` entram automaticamente em tela cheia no monitor do paciente, sem tirar o foco do que o atendente estiver fazendo.
   - No canto inferior direito da tela do atendente fica apenas uma pílula discreta e arrastável: **`[ ⋮⋮ Paciente ▾ ]`**.

2. **Abrir o Menu Flutuante (`Paciente ▾` ou `Ctrl+Shift+Alt+P`)**
   - Clique na janela que deseja mostrar (o topo do menu exibe o nome dela) e escolha uma das duas opções:
     - **`ESPELHAR TELA` (`Ctrl+Shift+Alt+E`)**: para mostrar orçamentos, exames, fotos, PDFs ou Denvia. **A janela não sai da tela do operador** — ela é espelhada em tempo real (via Windows DWM) no monitor do paciente com **toque e foco bloqueados** (não precisa duplicar aba).
     - **`ASSINAR (TOQUE)` (`Ctrl+Shift+Alt+A`)**: apenas para momentos em que o paciente precisa tocar/assinar na tela (ex.: contrato no Denvia). A janela vai para o monitor portátil e abre automaticamente uma janelinha **Visão da Tela do Paciente (PiP)** na tela do operador, com botões para **Guiar Mouse** e **Voltar ao Normal**.

3. **Botão Vermelho de Exceção Ativa**
   - Enquanto uma tela estiver sendo exibida ao paciente, o menu recolhe sozinho e fica aceso um **botão vermelho vivo** no canto da tela do operador:
     - **`[ ■ TELA NO PACIENTE • VOLTAR ]`** (no modo Espelhar)
     - **`[ ■ ASSINANDO • VOLTAR ]`** (no modo Assinar)
   - **Como voltar ao estado natural (vídeos):**
     - Clicando **1 vez no botão vermelho** (ou `Ctrl+Shift+Alt+B`);
     - Simplesmente **fechando a janela** que estava sendo mostrada/assinada (os vídeos voltam sozinhos imediatamente);
     - Ou automaticamente de forma **100% silenciosa** (sem nenhum aviso ou pop-up) caso o computador inteiro fique **15 minutos totalmente sem uso** (ex.: saída para almoço ou fim de turno; configurável em `C:\MonitorPaciente\App\estado.ini` em `[geral] retorno_ocioso_minutos=15`).

4. **Opções Técnicas / Manutenção (Ícone perto do relógio)**
   - Para manter o menu do operador limpo, funções técnicas ficam no **clique direito do ícone na bandeja do Windows**:
     - Prender/liberar o mouse na tela do atendente (`Ctrl+Shift+Alt+M`);
     - Escolher qual monitor é o do paciente quando o PC tiver **3 ou mais telas** (a escolha fica salva em `estado.ini`);
     - Fechar o ajudante (`Ctrl+Shift+Alt+X`).

---

## 2. Configuração do Windows (1ª vez no PC da clínica)

1. Aperte **Win + P** e escolha **Estender**.
2. Em **Configurações → Sistema → Vídeo**, marque o monitor do atendente como **principal** e alinhe a posição física das telas.
3. Em **Configurações → Personalização → Barra de tarefas**, desative mostrar a barra de tarefas em todas as telas.
4. Ative **Não perturbe** nas notificações do Windows e evite desligamento automático de tela durante o expediente.
5. **Amarrar o toque na tela do paciente**: se o toque na tela portátil mexer no monitor principal, execute **`CORRIGIR-TOUCH.bat`** (`control.exe /name Microsoft.TabletPCSettings` — não use `tabletpc.cpl`). Clique em **Configurar → Entrada por toque**: aperte **Enter** na tela do atendente e **toque com o dedo** quando a tela branca aparecer no monitor do paciente.
6. **Desativar gestos de borda do Windows (`AllowEdgeSwipe=0`)**: evita que puxar o dedo das bordas do touchscreen abra menus/janelas do sistema. No Prompt de Comando como **Administrador**:
   ```bat
   reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\EdgeUI" /v AllowEdgeSwipe /t REG_DWORD /d 0 /f
   ```

---

## 3. Instalação

1. Instale o **VLC** (<https://www.videolan.org/vlc/>) e o **AutoHotkey v2** (`winget install AutoHotkey.AutoHotkey` ou <https://www.autohotkey.com/>).
2. Execute **`INSTALAR.bat`**.
3. Coloque os vídeos MP4 em `C:\MonitorPaciente\Videos`. Assim que houver vídeos na pasta e o 2º monitor estiver conectado, a reprodução começa sozinha.

---

## 4. Fluxo Recomendado no Denvia

- **Mostrar orçamento, imagem ou plano (sem assinatura):** deixe o Denvia normalmente na sua tela principal, abra **`Paciente ▾`** e clique em **`ESPELHAR TELA`**. Ao terminar, clique no **botão vermelho** para voltar aos vídeos.
- **Coletar assinatura do paciente pelo toque:** duplique a aba do contrato no Denvia e destaque-a em uma **janela separada** (para o paciente não acessar outras abas), abra **`Paciente ▾`** e clique em **`ASSINAR (TOQUE)`**. Acompanhe pela janelinha **PiP** na sua tela; quando o paciente assinar, feche a janela separada (ou clique no **botão vermelho**) e os vídeos retomam do mesmo ponto.

---

## 5. Atalhos de Teclado (Seguros para ABNT2)

| Atalho | Ação |
| :--- | :--- |
| **`Ctrl+Shift+Alt+E`** | **Espelhar Tela** (mantém janela no operador e projeta no paciente) |
| **`Ctrl+Shift+Alt+A`** | **Assinar / Toque** (leva janela ao paciente + abre visão PiP) |
| **`Ctrl+Shift+Alt+B`** | **Voltar ao Normal** (encerra exceção e retoma vídeos) |
| **`Ctrl+Shift+Alt+V`** | Forçar / recuperar vídeos |
| **`Ctrl+Shift+Alt+P`** | Abrir ou fechar o menu flutuante |
| **`Ctrl+Shift+Alt+M`** | Prender ou liberar o mouse na tela do atendente |
| **`Ctrl+Shift+Alt+X`** | Fechar o Monitor do Paciente |

---

## 6. Checklist Rápido Pré-Paciente

- [ ] Com o 2º monitor conectado e vídeos em `C:\MonitorPaciente\Videos`, os vídeos iniciam sozinhos sem precisar clicar em nada.
- [ ] No canto da tela do operador aparece apenas a pílula discreta **`Paciente ▾`**; ao clicar nela, aparecem apenas **`ESPELHAR TELA`** e **`ASSINAR (TOQUE)`**.
- [ ] Ao clicar em **`ESPELHAR TELA`**, a janela continua no operador, aparece no paciente com toque bloqueado e a pílula vira o **botão vermelho** **`■ TELA NO PACIENTE • VOLTAR`**.
- [ ] Ao clicar em **`ASSINAR (TOQUE)`**, a janela vai ao paciente, a visão **PiP** abre no operador e o **botão vermelho** mostra **`■ ASSINANDO • VOLTAR`**.
- [ ] Clicar no **botão vermelho** (ou fechar a janela mostrada) devolve imediatamente os vídeos na tela do paciente e restaura a pílula **`Paciente ▾`**.
- [ ] Desconectar o cabo do monitor portátil não joga o VLC nem a janela em tela cheia na tela do operador.
