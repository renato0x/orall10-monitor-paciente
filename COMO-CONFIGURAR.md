# Monitor do Paciente — configuração rápida

Objetivo: vídeos em repetição na tela do paciente; quando o atendente quiser, mostrar contrato/preço do Denvia nessa tela para o paciente rolar e assinar pelo toque, sem mostrar o restante do computador. O atendente continua com o Denvia no monitor principal.

## 1. Windows

1. Aperte **Win + P** e escolha **Estender**.
2. Em **Configurações → Sistema → Vídeo**, deixe o monitor do atendente como **principal**.
3. Arraste os quadrados 1/2 para a posição real dos monitores na mesa.
4. Em **Configurações → Personalização → Barra de tarefas**, desligue mostrar a barra de tarefas em todas as telas, se essa opção existir.
5. Ative **Não perturbe** nas notificações do Windows.
6. Em energia/tela, evite que a tela desligue durante o atendimento.
7. Confira o toque: tocar na tela do paciente deve mexer só nela. Se parar ou mexer no principal depois de deixar o atendente como principal, abra **`CORRIGIR-TOUCH.bat`** (ou Win + R → `control /name Microsoft.TabletPCSettings`). Na janela **Configurações do Tablet PC**, clique em **Configurar → Entrada por toque**. Se a tela branca aparecer no monitor do atendente, aperte **Enter** sem tocar; quando aparecer no monitor do paciente, toque nela com o dedo. Atenção: `tabletpc.cpl` abre **Caneta e Toque**, que é a janela errada e não arruma o mapeamento.

## 2. Vídeos

1. Instale o **VLC** no PC.
2. Crie a pasta `C:\MonitorPaciente\Videos`.
3. Coloque nela os vídeos MP4 de tratamento/comerciais.
4. Instale o **AutoHotkey v2** e abra `MonitorPaciente.ahk`.
5. Aperte **Ctrl + Alt + V**. O VLC abre a pasta em repetição e vai para a tela do paciente em tela cheia.

Enquanto os vídeos oficiais não chegam, teste com qualquer MP4 curto.

## 3. Contrato/preço no Denvia

Como o contrato abre na mesma aba, não arraste a janela principal do atendente.

1. No monitor principal, deixe o Denvia aberto normalmente.
2. Clique com o botão direito na aba do Denvia e escolha **Duplicar**.
3. Arraste a aba duplicada para fora, criando uma **janela separada**.
4. Com essa janela separada ativa, aperte **Ctrl + Alt + C**. Ela vai para a tela do paciente em tela cheia.
5. Abra o contrato/preço nessa janela do paciente.
6. O paciente rola e assina pelo toque.
7. O atendente continua usando a janela original no monitor principal.
8. Ao terminar, confirme no Denvia que a assinatura salvou. Depois feche a janela duplicada do paciente e aperte **Ctrl + Alt + V** para voltar aos vídeos.

Atalho de retorno, se precisar trazer a janela de volta sem fechar: **Ctrl + Alt + B**.

## 4. Teste obrigatório antes de usar com paciente real

Use paciente/documento de teste e confira:

- A aba duplicada do Denvia não derruba o login da janela principal.
- O contrato abre na janela duplicada sem trocar a tela do atendente.
- O paciente consegue rolar e assinar pelo toque.
- A assinatura aparece salva ao atualizar a janela principal.
- Na tela do paciente não aparecem barra de tarefas, notificações, área de trabalho nem outras abas.
- O paciente não consegue voltar facilmente para menus/listas do Denvia pelo toque.
- Ao fechar a janela duplicada, os vídeos voltam para a tela do paciente.

Se o paciente conseguir voltar para dentro do Denvia, não use assim com paciente real: será preciso uma tela de assinatura separada do sistema, um usuário/perfil restrito, ou um mini-PC/tablet dedicado para a tela do paciente.

## Limite do mesmo PC

Com os dois monitores no mesmo PC, existe um cursor/foco só. Se o paciente tocar enquanto o atendente digita, o foco pode trocar de janela. Para uso leve funciona; para digitação intensa ao mesmo tempo, o ideal é um mini-PC dedicado só para a tela do paciente.

## Painel do atendente e retorno automático

Ao abrir `MonitorPaciente.ahk`, aparece um painel pequeno no monitor principal com os botões **PASSAR PRO CLIENTE**, **VIDEOS** e **VOLTAR**. Uso: clique primeiro na janela que vai mostrar (o painel mostra **Selecionado: ...** com o nome dela), confira se é essa mesmo e só então clique em **PASSAR PRO CLIENTE**. Terminou, clique em **VOLTAR**: a janela volta pro atendente e os vídeos retomam do mesmo ponto num clique só. O botão **VIDEOS** serve para iniciar ou recuperar os vídeos. A linhazinha no rodapé do painel mostra o modo atual: **● Videos passando** (verde), **● Tela no cliente** (azul), **● Janela de volta** (laranja), **○ Pronto** (cinza) ou **○ Sem videos na pasta** (vermelho, quando ainda não há MP4 em `C:\MonitorPaciente\Videos` — nesse caso ele avisa em vez de abrir o VLC preto). Os atalhos continuam funcionando: Ctrl+Alt+V, Ctrl+Alt+C, Ctrl+Alt+B e Ctrl+Alt+P para mostrar/esconder o painel.

O botão **–** no topo minimiza o painel e deixa só um botãozinho **TV** no canto inferior direito da tela do atendente; clicar nele traz o painel de volta.

A opção **Mouse so na tela do atendente** já vem marcada: o mouse para na borda do monitor principal e não atravessa pra tela do cliente. Para liberar temporariamente (manutenção), desmarque a opção ou aperte **Ctrl+Alt+M**; aperte de novo para prender. Depois de instalar, teste também o toque na tela do cliente com a trava ligada: o paciente precisa conseguir rolar e assinar normalmente. Se o toque parar de responder com a trava ligada, aperte **Ctrl+Alt+M** para liberar e avise o suporte de TI.

Se a opção de retorno automático estiver marcada e ninguém usar mouse, teclado ou toque por 5 minutos enquanto o contrato estiver na tela do paciente, os vídeos voltam para a frente. A janela do contrato não é fechada; ela fica atrás do vídeo. Se o atendente estiver trabalhando no PC, o retorno automático não acontece.

## Instalação rápida e abertura automática

Depois de instalar VLC e AutoHotkey v2, execute `INSTALAR.bat`. Ele copia o ajudante para `C:\MonitorPaciente\App`, cria `C:\MonitorPaciente\Videos` e abre o painel. Ao abrir, o ajudante cria um atalho na pasta Inicializar do Windows, então o painel passa a abrir automaticamente quando o atendente entra no Windows.

## Fila de vídeos sem repetir

Os vídeos da pasta são abertos no VLC em ordem aleatória e em repetição da fila inteira: ele passa por todos antes de começar outra volta. Ao clicar em **PASSAR PRO CLIENTE**, o vídeo pausa no ponto em que estava. Ao clicar em **VIDEOS** ou no retorno automático, ele continua do mesmo vídeo e do mesmo ponto, sem reiniciar a lista.

## Os três botões

O painel tem três botões, cada um com uma função clara: **PASSAR PRO CLIENTE** (grande, em cima) manda a janela selecionada pra tela do cliente e pausa o vídeo no ponto; **VIDEOS** inicia ou recupera os vídeos; **VOLTAR** traz a janela pro atendente e retoma os vídeos do mesmo ponto. Se o VLC fechar ou crashar durante os vídeos, o painel tenta reabrir sozinho até 3 vezes e avisa no status se não conseguir. O player é o VLC; o mpv só entra como reserva se o VLC não estiver instalado.
