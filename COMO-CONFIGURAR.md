# Monitor do Paciente v4.0 — Configuração e Uso na Clínica

Objetivo: manter o monitor portátil `16:9` do paciente reproduzindo vídeos **automaticamente como estado natural** (sem falhas nem janelas de crash), permitindo que o operador espelhe telas/áreas com cursor visível ou envie contratos para assinatura por toque — tudo por um painel clínico claro, com prévia ao vivo da tela do paciente e retorno em 1 clique.

---

## 1. Fluxo Natural de Uso (Dia a Dia)

1. **Estado Natural = Vídeos Automáticos (Player Nativo Embutido — Zero Crash)**
   - Assim que o Windows inicia (ou quando o cabo do monitor portátil é conectado), os vídeos da pasta `C:\MonitorPaciente\Videos` entram automaticamente em tela cheia no monitor do paciente, sem tirar o foco do operador e com toque bloqueado.
   - O programa usa o **player nativo embutido do Windows** (`WMPlayer.OCX`) dentro do próprio processo: **não precisa instalar o VLC** e não abre janelas de `VLC crash reporting` ao alternar modos.
   - Para arquivos `.mkv` ou `.webm`, o **`mpv`** pode ser usado opcionalmente como player recomendado.
   - No canto inferior direito da tela do atendente fica apenas a barra recolhida (**`MiniPanel`**) arrastável pela alça lateral, exibindo o status (`Paciente · Vídeos` / `Paciente · Pronto`) e o botão **`Painel`**.

2. **Painel do Operador (`Tela do Paciente` — `Ctrl+Shift+Alt+P`)**
   - Ao clicar em **`Painel`** (ou na barra recolhida), abre o painel expandido com:
     - **Chip de status colorido** (`Pronto`, `Vídeos`, `Espelhando`, `Assinatura`, `Sem vídeos`, `Sem 2ª tela`);
     - **Prévia ao vivo (DWM)** mostrando exatamente o que está na tela do paciente;
     - **Indicador da janela selecionada** (basta clicar na janela desejada antes de acionar);
     - **Ações principais e secundárias** adaptadas ao modo atual;
     - **Rodapé** com controle da trava do mouse (`Mouse preso na minha tela` / `Mouse livre nas duas telas`) e **`Próximo vídeo`**.

3. **Modo Espelhar (`Ctrl+Shift+Alt+E`) — `16:9` + Cursor Visível + Área**
   - Ideal para mostrar orçamentos, exames, fotos, PDFs ou Denvia sem sair da sua tela principal (o monitor do operador continua livre para outras janelas).
   - **Proporção `16:9` sem grandes faixas pretas**: a janela é adaptada à proporção `16:9` do monitor do paciente (com opções de enquadramento **`adaptar`**, **`preencher`** e **`original`**, restaurando a posição original ao encerrar), ou você pode usar **`Espelhar Área`** para projetar apenas um recorte selecionado na tela.
   - **Cursor visível ao vivo**: o ponteiro do mouse aparece claramente destacado no monitor do paciente, acompanhando sua movimentação real para apontar detalhes durante a explicação, com toque e foco bloqueados no paciente.

4. **Modo Assinar / Toque (`Ctrl+Shift+Alt+A`)**
   - Usado quando o paciente precisa tocar ou assinar na tela (ex.: contrato no Denvia).
   - Move a janela alvo para o monitor touchscreen do paciente e mantém o **painel do operador aberto** com:
     - **Prévia ao vivo (DWM)** da tela do paciente;
     - Botão **`Guiar o paciente com o mouse`** (libera o mouse para ajudar o paciente e prende de volta em 1 clique);
     - Botão **`Encerrar e voltar aos vídeos`**.

5. **Barra Vermelha Ativa & Retorno Silencioso**
   - Quando o painel estiver recolhido durante um modo ativo, a barra no canto muda para **vermelho de alto contraste**:
     - **`Espelhando · Encerrar`** (no modo Espelhar)
     - **`Assinatura · Encerrar`** (no modo Assinar)
   - **Como voltar aos vídeos:**
     - Clicando **1 vez na barra vermelha** (ou em **`Encerrar e voltar aos vídeos`**, ou `Ctrl+Shift+Alt+B`);
     - **Fechando a janela** que estava sendo mostrada ou assinada (os vídeos retomam imediatamente);
     - Ou automaticamente de forma **100% silenciosa** (sem pop-ups ou TrayTips intrusivos) após **15 minutos** sem atividade no computador (configurável em `C:\MonitorPaciente\App\estado.ini`).

6. **Opções Técnicas / Manutenção (Bandeja e `estado.ini`)**
   - Clique direito no ícone do Monitor do Paciente perto do relógio para:
     - Prender/liberar o mouse na tela do atendente (`Ctrl+Shift+Alt+M`);
     - Alternar o enquadramento do espelhamento;
     - Escolher qual monitor é o do paciente em PCs com **3 ou mais telas**;
     - Abrir `C:\MonitorPaciente\Videos` ou fechar o programa (`Ctrl+Shift+Alt+X`).
   - Em `C:\MonitorPaciente\App\estado.ini`:
     - `[geral] retorno_ocioso_minutos=15` e `travar_mouse=1`
     - `[espelho] enquadramento=adaptar` (`adaptar`, `preencher` ou `original`)
     - `[videos] player=auto` (`auto` usa o player nativo embutido e aciona `mpv` automaticamente se houver `.mkv`/`.webm` e o `mpv` estiver instalado)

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

1. Instale o **AutoHotkey v2** (`winget install AutoHotkey.AutoHotkey` ou <https://www.autohotkey.com/>).
2. *(Opcional)* Se quiser usar vídeos em `.mkv` ou `.webm`, instale o **`mpv`** (`mpv.exe`). Para `.mp4`, `.m4v`, `.mov`, `.wmv` e `.avi`, o player nativo embutido do Windows já funciona sem instalar nada adicional (**não é necessário instalar o VLC**).
3. Execute **`INSTALAR.bat`**.
4. Coloque os vídeos em `C:\MonitorPaciente\Videos`. Assim que houver vídeos na pasta e o 2º monitor estiver conectado, a reprodução começa sozinha.

---

## 4. Fluxo Recomendado no Denvia

- **Mostrar orçamento, imagem ou plano (sem assinatura):** deixe o Denvia no seu monitor principal, clique na janela desejada e acione **`Mostrar ao paciente (espelhar)`** (ou `Ctrl+Shift+Alt+E`, ou **`Espelhar Área`** para um recorte específico). Aponte os itens com o cursor visível na tela do paciente; ao terminar, clique em **`Encerrar e voltar aos vídeos`** (ou na barra vermelha **`Espelhando · Encerrar`**).
- **Coletar assinatura do paciente pelo toque:** duplique a aba do contrato no Denvia e destaque-a em uma **janela separada** (para o paciente não acessar outras abas), acione **`Coletar assinatura (toque do paciente)`** (ou `Ctrl+Shift+Alt+A`). Acompanhe pela **prévia ao vivo no painel** (usando **`Guiar o paciente com o mouse`** se precisar ajudar); ao concluir a assinatura, feche a janela separada ou clique em **`Encerrar e voltar aos vídeos`** (ou na barra vermelha **`Assinatura · Encerrar`**).

---

## 5. Atalhos de Teclado (Seguros para ABNT2)

Todos os atalhos usam `Ctrl+Shift+Alt+<tecla>` para evitar qualquer conflito com `AltGr` em teclados ABNT2:

| Atalho | Ação |
| :--- | :--- |
| **`Ctrl+Shift+Alt+E`** | **Espelhar** (projeta janela adaptada ao `16:9` no paciente com cursor visível, mantendo operador livre) |
| **`Ctrl+Shift+Alt+A`** | **Assinar / Toque** (leva janela ao paciente + mantém painel aberto com prévia ao vivo) |
| **`Ctrl+Shift+Alt+V`** | Iniciar / retomar vídeos |
| **`Ctrl+Shift+Alt+B`** | **Encerrar e voltar aos vídeos** |
| **`Ctrl+Shift+Alt+P`** | Abrir ou recolher o painel (`Tela do Paciente`) |
| **`Ctrl+Shift+Alt+M`** | Prender/liberar mouse na tela do atendente (ou guiar paciente no modo Assinar) |
| **`Ctrl+Shift+Alt+X`** | Fechar o Monitor do Paciente |

---

## 6. Checklist Rápido Pré-Paciente

- [ ] **Reprodução automática sem VLC**: com o 2º monitor conectado (`Win+P > Estender`) e vídeos em `C:\MonitorPaciente\Videos`, a reprodução inicia sozinha pelo player nativo embutido sem exigir VLC nem abrir janelas extras.
- [ ] **Painel do operador**: no canto inferior direito aparece a barra recolhida (`MiniPanel`) arrastável pela alça lateral; ao expandir (`Tela do Paciente`), exibe prévia ao vivo (DWM), chip de status legível, janela selecionada, ações principais/secundárias e rodapé.
- [ ] **Espelhamento `16:9` + cursor visível**: ao ativar o modo Espelhar, o conteúdo aproveita a proporção `16:9` da tela do paciente sem grandes faixas pretas laterais (testando `adaptar` / `preencher` / `original` e `Espelhar Área`), o monitor principal permanece livre e o **cursor do mouse aparece visível e alinhado** no monitor do paciente.
- [ ] **Modo Assinar (toque)**: a janela vai para o monitor portátil, o painel permanece aberto com prévia ao vivo + **`Guiar o paciente com o mouse`** + **`Encerrar e voltar aos vídeos`**, e o toque na tela do paciente funciona sem mover o mouse do monitor principal.
- [ ] **5 ciclos consecutivos sem falhas**: alternar entrada e saída entre **Espelhar** e **Assinar** por **5 ciclos seguidos**; em todos os retornos, os vídeos retomam normalmente e **nenhum diálogo de erro ou crash** aparece no monitor do paciente.
- [ ] **Segurança em monitor único / desconexão de cabo**: desconectar o cabo do monitor portátil interrompe imediatamente a exibição no paciente sem jogar o player de vídeo nem a janela de assinatura em tela cheia sobre o monitor principal do operador.
