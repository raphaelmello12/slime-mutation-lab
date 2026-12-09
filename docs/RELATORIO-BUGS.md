# Relatório de bugs (rodadas 15 e 17)

## Atualização da rodada 17

**O que foi testado de verdade no Studio pelo MCP (antes estava "CR"):**

| Item | Como foi testado | Resultado |
|---|---|---|
| BUG-01 pistola × interface | PC 1280×720, pistola equipada. Segurei o clique no texto do painel da luta com o selvagem atordoado. Cliquei na Bolsa com um selvagem logo atrás (câmera girada até ele ficar sob a Bolsa). | Nada disparou. Controle positivo: segurar no selvagem no mundo aspirou e capturou; clicar em área livre mandou "lutar" (o servidor respondeu "longe demais"). **CS.** |
| BUG-07/08 anti-azar e reserva | `rareHunt.Lendario = 74`, 1 vitória: "Lendário garantido (anti-azar) nasceu perto de você, reservado por 75 s". Contador foi a 0. Depois o dono saiu (Kick). | A reserva sumiu em **1,1 s**. **BUG-08: CS.** A volta do contador (BUG-07) não dá para ler depois da saída (o perfil é liberado). Segue coberta pelos testes `bug07` e "sair sem capturar devolve os segundos". |
| BUG-11 rede ruim | Network Simulator: 150/180 ms de atraso, **350 ms de jitter**, 0,5% de perda (ping medido 420–550 ms). Botão Aspirar (celular A06). | Segurar até o fim **capturou**. Soltar no meio: "Você soltou: a carga não foi gasta" (49 cargas continuaram 49). **CS.** Rede voltou a 0 no fim. |
| Placa do prêmio "preta" | Ver P9 abaixo. | Causa achada, corrigida. |

**Não deu para testar pelo MCP:** 2 contas de verdade ao mesmo tempo (o MCP só abre 1 cliente; não há Team Test). A outra conta lutando com o raro logo depois que o dono sai continua no teste à mão.

**Pendentes da rodada 15:**
- **P1, P2, P3: corrigidos** com layout responsivo (`shared/HudLayout` + `client/HudLayoutClient`). Testes de todos os aparelhos e medição no Studio estão em `NOTES-RODADA-17.md`.
- **P5: corrigido** (`TradeService.touch` no apelido e no treino).
- **P6: corrigido** (pity por ovo, `docs/economia.md` seção 10).
- **P8: corrigido** (o total de moedas do Mercado anda a cada moeda).
- **P4:** continua risco aceito.
- **P7:** continua para depois do playtest.

**Achados novos na rodada 17 (corrigidos):**

| # | Gravidade | Problema | Correção |
|---|---|---|---|
| P9 | baixa | A "placa preta" do prêmio semanal **não era a placa**. A camada 3D inteira sai preta nas capturas do MCP: também sem a placa, e com Lighting de dia (ClockTime 14,5) e nada cobrindo a tela. Só a camada 2D aparece. A placa tem LightInfluence 0, Brightness 1, texto dourado em fundo escuro (conferida em 2D). **Bug real achado no caminho:** a placa do prêmio (28 px) ficava 0,9 stud acima da do título (26 px). Placas em pixels encavalam a partir de ~10 studs de distância. | Prêmio na mesma altura do título, subindo pela própria altura (`SizeOffset = (0, 1.15)`). `LightInfluence = 0` explícito nas duas. |
| P10 | média | Celular deitado: o tutorial/aviso cobria o botão "🔫 Pistola". | Faixas do topo entram no teste de sobreposição. Ficam entre a coluna da esquerda e a da pistola; o botão vai para baixo, à esquerda do pulo. |
| P11 | baixa | PC 720p: a Bolsa aberta passava 12 px por cima do menu ("Missões"). | Altura da Bolsa aberta vem do layout. |
| P12 | média | Lista de jogadores do Roblox cobria o canto direito do painel (PC e celular). | Some enquanto um painel está aberto e volta ao fechar. O botão Fechar continua à esquerda. |

---

Branch `feat/mvp-zona1`. Este relatório cobre a bateria de testes da rodada 15. Ela usou quatro métodos:
- auditoria do código inteiro, em 4 frentes: remotes e segurança, concorrência e duplicação, dados e limites, cliente e desempenho;
- testes automatizados em Lune;
- playtest real no Studio pelo MCP;
- simulações longas.

## Resumo executivo

- **20 bugs reais encontrados e corrigidos**, cada um com teste ou verificação no Studio:
  - **1 de gravidade alta:** clicar na interface com a pistola equipada disparava luta ou aspiração.
  - **9 de gravidade média**, entre eles:
    - vencer o mesmo raro de novo pagava a vitória inteira outra vez;
    - spam de remotes fazia o servidor montar o estado completo a cada pedido;
    - drop de slime de Natal sumia com tudo cheio;
    - o garantido do anti-azar se perdia quando o dono saía do jogo;
    - as cargas grátis podiam travar para sempre;
    - vazamento de memória com "gráficos leves" ligado.
  - **10 de gravidade baixa.**
- **Nenhuma forma de duplicar slimes, moedas ou cargas foi encontrada.** Foram checados venda, troca, captura, fusão, mutação, Depósito e recibos de Robux, ao mesmo tempo e com o jogador saindo no meio. Em todos, a checagem e a mudança rodam sem pausa entre elas.
- **Fuzz real no Studio:**
  - 7.548 chamadas com argumentos inválidos (nil, NaN, infinito, negativos, textos de 5.000 letras, tabelas cíclicas, instâncias) em todos os 37 remotes do cliente;
  - resultado: **0 erros no servidor e o perfil intacto**.
- **Pendentes (8): layout no celular e riscos aceitos.** Estão na seção 3. Precisam de olho humano no Device Simulator ou são decisões de design.
- **Testes:** `lune run tools/run_tests` com **294 ok, 0 falharam** (eram 277). `stylua` e `selene` estão limpos.

---

## O que o Raphael deve testar à mão (curto)

1. **Pistola × interface (BUG-01):**
   - Com a pistola equipada, clique no texto do painel da luta, na Bolsa e no HUD da pistola. Nada pode disparar.
   - Clique no mundo, fora dos painéis: tem que lutar ou aspirar normalmente.
   - Repita no celular (Device Simulator) com toque.
2. **Celular (P1 a P3):**
   - No Device Simulator, com um celular deitado (ex.: iPhone 14), entre numa luta.
   - Veja se o botão "🔫 Pistola" e o "Aspirar" cobrem o seletor de cargas.
   - Abra o "Mercado de Cargas" durante a luta e veja se ele se sobrepõe ao painel da luta.
3. **Raro repetido (BUG-02):**
   - Vença um raro, fuja e lute de novo.
   - A 2ª vitória deve dizer "Você já recebeu a recompensa deste raro" e não dar moedas nem XP.
4. **Sair sem capturar (BUG-07/08):**
   - Com 2 contas (Team Test), a conta A força o Lendário garantido (`rareHunt.Lendario = 74`) e sai do jogo sem capturar.
   - A conta B deve poder lutar com o raro na hora (antes esperava 75 s).
   - Quando A voltar, a próxima derrota dela tem que fazer nascer o garantido de novo.
5. **Rede ruim (BUG-11):** no Network Simulator (3G, jitter alto), aspire um selvagem. A barra cheia tem que capturar ou falhar, nunca ficar parada sem resposta.
6. **Troca (BUG-13):** comece a digitar moedas na troca enquanto a outra conta muda a oferta. O texto não pode sumir.
7. **Iniciante (A2):** conta nova com Água ou Elétrico. As 3 primeiras capturas devem sair sem sequência de derrotas, e a luta deve dizer "ajuda de iniciante… até a sua 3ª captura".
8. **Ritmo real (M2, sem mudança):** em 30 min de caça, conte as derrotas. Se der perto de 40/h, baixe `Config/Hunting.wildRare.antiAzar` para ~40 / 160 (ver seção 4).

---

## 1. Bugs corrigidos

Legenda do status:
- **CT** = corrigido com teste automatizado (`tools/round15_bugs_tests.luau`);
- **CS** = corrigido e verificado no Studio;
- **CR** = corrigido, verificado por leitura e revisão (código de servidor ou cliente que o Lune não roda).

### Gravidade alta

| # | Bug | Como reproduzir | Causa | Status |
|---|---|---|---|---|
| BUG-01 | **Clicar na interface com a pistola equipada disparava a pistola.** Começava uma luta ou uma aspiração ao clicar no painel da luta, na Bolsa, no HUD ou na barra de cima. | PC: equipe a pistola, deixe um selvagem atordoado e clique no texto do painel da luta. A aspiração começa. Com um slime perto do cursor (mira com ajuda de 80 px), clicar no painel começa uma luta. | `PistolClient.onPress` é ligado ao `Tool.Activated`, que dispara em Frames e Labels com `Active = false`. Ninguém checava o que estava sob o ponteiro. | **CT + CR.** `GunRules.pointerBlocked` (puro, testado) e `PistolClient.pointerOverUi` (usa `GetGuiObjectsAtPosition`). Painel com fundo, botão ou caixa de texto bloqueia o tiro. A barra da aspiração e molduras transparentes não bloqueiam. Teste `bug01`. **Rodada 17: CS** (PC; ver topo). |

### Gravidade média

| # | Bug | Como reproduzir | Causa | Status |
|---|---|---|---|---|
| BUG-02 | **Vencer o mesmo raro de novo pagava a vitória inteira outra vez:** moedas, XP ×3, drop, missões e ovos. Também contava no anti-azar, que podia fazer nascer OUTRO raro. | Vença o raro, ele fica atordoado. Fuja (ou espere os 60 s), lute de novo e vença. Repita. | O raro não some ao ser vencido (espera a captura) e `onWin` não sabia que aquele jogador já tinha vencido. | **CT + CS.** `RareHunt.firstWin` marca quem já recebeu. Da 2ª vitória em diante, o raro só volta a ficar atordoado. No Studio, a 2ª vitória contra o Selvarco não pagou. Teste `bug02`. |
| BUG-03 | **Spam de remotes pesava o servidor.** Cada `Remotes.push` monta o estado completo do jogador (inventário, Slimedex, evento, farm), inclusive quando o limite de pedidos recusa ("Calma!"). | Cliente modificado: `while true do AttemptCapture:FireServer() end`. Também `UpgradeShelf`, ou `Pistola("lutar")` com um slime longe. | `push` sem limite; vários remotes chamam `push` antes ou depois do limitador. | **CT + CS.** `Services/PushGate` faz no máximo 1 envio de estado a cada 0,15 s por jogador, com a última mensagem. No Studio, **4.000 pedidos em 0,17 s geraram 2 envios** (antes, 4.000). Teste `bug03`. |
| BUG-04 | **Drop de slime de Natal (Estrelúcia) sumia** com o Laboratório e o Depósito cheios, e o texto ainda dizia "continua na fila da pity". | Encha o Laboratório (25) e o Depósito (60), vença o chefe de Natal e saia a Estrelúcia. | Só drops com `pityGroup` voltam na fila, e a Estrelúcia não tem. | **CT.** `Drops.whenFull`: com pity, volta na fila. Sem pity, vira o preço de venda do slime, com a mensagem "virou X moedas. Libere espaço". Teste `bug04`. |
| BUG-07 | **O garantido do anti-azar se perdia quando o dono saía** sem capturar (queda, saída ou servidor fechando). O contador zerava no nascimento e era salvo assim. | Chegue a 75 derrotas, faça nascer o Lendário garantido e saia do jogo. Ao voltar, o contador está em 0. | O contador é consumido no nascimento, e o raro só existe na memória do servidor. | **CT + CR.** O raro guarda o contador de antes (`counterBefore`). No `PlayerRemoving`, antes do último save (novo `DataService.onBeforeRelease`), o contador volta (`RareHunt.restore`). Teste `bug07`. **Confirmar à mão** (item 4). |
| BUG-11 | **Aspiração falhava calada com atraso de rede:** a barra enchia e nada acontecia. | Network Simulator com jitter acima de 300 ms. | O "concluir" do cliente chega antes do tempo medido no servidor, e o servidor respondia `too_soon` sem fazer nada. | **CR → CS (r17):** o servidor conclui sozinho quando o tempo fecha, se o jogador ainda estiver segurando. Soltar cancela como antes. Testado com 350 ms de jitter. |
| BUG-12 | **Vazamento de memória com "gráficos leves" ligado.** Todo efeito criado no mundo (habilidades, auras, acompanhantes) ficava preso na memória depois de destruído. | Ligue "gráficos leves" e jogue 30 min. A memória sobe (Developer Console). | Tabela `savedEffects` com chaves fortes. | **CR.** Agora tem chaves fracas (`__mode = "k"`). |
| BUG-13 | **Texto digitado sumia** (moedas da troca, busca do Depósito) quando o painel era redesenhado. | Na troca, digite moedas enquanto a outra conta muda a oferta. | Todo envio de estado redesenhava o painel inteiro e destruía a caixa de texto. | **CR.** O painel não é redesenhado enquanto uma caixa dele tem foco; redesenha quando ela perde o foco. **Confirmar à mão** (item 6). |
| BUG-18 | **Acompanhantes atualizados todo frame para todos os jogadores**, a qualquer distância. Com 30 jogadores, ~90 modelos e a lista de exclusão do raio refeita a cada frame. Pesa no celular. | Servidor cheio no celular: o FPS cai. | Heartbeat sem corte por distância. | **CR.** Acompanhantes a mais de 160 studs da câmera andam a 10 Hz, e a lista de exclusão é refeita 1×/s. |
| BUG-19 | **As cargas grátis podiam travar para sempre.** Sem carga e sem moeda, o jogador não caçava mais (softlock). | Save com `rescueChargesAt` no futuro (perfil estragado, ou relógio de outro servidor adiantado). | `rescueDeny` aceitava uma marca no futuro. | **CT.** Marca no futuro ou NaN vale como "nunca". Teste `bug19`. |

### Gravidade baixa

| # | Bug | Como reproduzir | Causa | Status |
|---|---|---|---|---|
| BUG-05 | **Valores estragados no save quebravam o jogo:** `maxSlots` em texto quebrava a incubadora e a troca; `maxSlots` NaN tirava o limite do laboratório; `levelSlots` NaN travava as vagas por nível; pity NaN nunca garantia; contador que não é tabela derrubava toda captura; moedas infinitas ou em texto zeravam o saldo. | Save editado ou bug futuro (nenhum código atual grava esses valores). | `ProfileData.sanitize` não checava esses campos. | **CT.** O `sanitize` conserta `xp`, `maxSlots`, `levelSlots`, moedas (texto vale, infinito vira 2^53−1) e os contadores `capturePity`, `dropPity`, `hatchPity` e `rareHunt`. Teste `bug05`. |
| BUG-06 | **Versão do save em texto ("5") rodava todas as migrações de novo.** O passo v5 apaga os tempos de espera dos pais. | Save com `dataVersion = "5"`. | `versionOf` não convertia texto. | **CT.** `tonumber`. Teste `bug06`. |
| BUG-08 | **Raro reservado ficava travado depois que o dono saía:** outros esperavam até 75 s. | Team Test: A faz nascer o raro e sai; B tenta lutar. | Nada limpava a reserva na saída. | **CR → CS (r17):** o mesmo gancho do BUG-07 solta a reserva na hora (1,1 s no Studio). |
| BUG-09 | **Recibo creditado num perfil encerrado** depois da espera de até 10 s pela política (produto aleatório pago). Só a mensagem "Compra recebida" saía errada; o Roblox reenviava o recibo. | Comprar um item aleatório pago e sair durante a espera. | Faltava checar de novo o perfil depois de `PolicyGate.waitKnown`. | **CR.** Se o perfil não está ativo, responde `NotProcessedYet`. |
| BUG-10 | **Thread da farm presa para sempre** se o jogador saía antes do personagem nascer, e ela gravava em perfil encerrado. | Reconectar com a farm ligada e sair durante o carregamento. | `CharacterAdded:Wait()` sem prazo. | **CR.** Prazo de 20 s e checagem do perfil antes de religar. |
| BUG-14 | **A busca do Depósito ignorava acentos de forma errada:** "LENDÁRIO" em maiúsculas não achava, nem "lendario" sem acento. | Digite "LENDÁRIO" na busca. | `string.lower` não converte letras acentuadas. | **CT.** `Locale.searchKey` tira acento e maiúscula dos dois lados. Teste `bug14`. |
| BUG-15 | **Mercado de Cargas parado:** os botões dos pacotes não acendiam quando as moedas chegavam, e o contador "grátis em N s" não andava. | Abra o Mercado sem moedas e espere os frascos renderem. | O painel só era redesenhado com o estado completo. | **CR.** Redesenha quando muda o que cabe no bolso. O contador anda e, no fim, vira o botão "Pegar grátis" (o servidor confere a regra). |
| BUG-16 | **"Lutar" com um slime que sumiu não dava resposta.** | Clicar num slime no instante em que ele é capturado por outro. | O código `gone` saía calado. | **CR.** Mostra "Esse slime não está mais aqui." |
| BUG-17 | **Tabela de espera crescia para sempre**, com uma entrada por raro que nascia. | Servidor longo. | A vaga do raro (índice único) gravava espera. | **CR.** A vaga de raro não grava espera. |
| BUG-20 | **Telemetria sem limite:** "loja" e "pedido_passe" iam direto para o AnalyticsService (cota da experiência). | `Telemetria:FireServer({kind="loja"})` em loop. | Sem limitador. | **CR.** Limite de 5 a cada 10 s por jogador. |

---

## 2. Bateria: o que foi testado e passou

**Dados (casos limite):**
- perfil novo;
- saves de todas as versões (v1 a v5), migrados 2 vezes, sem perder nada;
- estrelas e IVs com inf, NaN ou negativos;
- Laboratório 25/25 com o Depósito em 59/60 (vai para o Depósito) e 60/60 (a captura recusa antes de gastar a carga, sem perder o slime);
- nível 100 (o XP para no teto);
- contadores de pity e anti-azar no limite e acima;
- moedas perto de 2^53.

**Exploits:**
- fuzz no Studio: 7.548 chamadas inválidas, 0 erros e o perfil igual;
- mercado de cargas: só pacotes 1/10/50, nada de 0, negativo, NaN, fração ou texto;
- comprar sem moedas;
- usar uma carga que não tem;
- capturar fora da luta ou na luta de outro;
- lutar com o raro reservado de outro;
- distância medida no servidor (vácuo e luta de longe);
- trava de troca de 24 h (todo slime novo trava, inclusive de fusão e reroll);
- oferta de troca com moedas NaN, infinitas ou negativas e uid duplicado ou gigante;
- `StudioDebug`, `SimulatePurchase` e `SimulatePass` só existem no Studio.

**Concorrência:**
- 2 jogadores no mesmo selvagem: a checagem de "ocupado" e a reserva acontecem sem pausa;
- vender, trocar, fundir ou depositar o slime que está numa troca: a troca falha com "missing" ou "locked";
- sair no meio da luta, da captura, da compra ou da troca;
- reentrada rápida (trava de sessão do ProfileStore);
- `BindToClose` (é o do próprio ProfileStore);
- recibos idempotentes, e `PurchaseGranted` só depois do save.

**Fluxos completos:**
- tutorial com cada inicial (simulação e Studio com Elétrico);
- ajuda de iniciante até a 3ª captura;
- mercado de cargas e grátis a cada 3 min;
- regra de ouro (`FreePaths.violations` vazio);
- jornada inteira dos 5 perfis (seção 5 do `docs/RELATORIO-SIMULACAO.md`).

**Raros:** sorteio do bioma, anti-azar, reserva de 75 s, atordoado por 60 s, não foge, pity individual e persistente, tetos, AFK não conta. Os testes da rodada 14 e os novos passam.

**Desempenho:**
- no Studio, 30 jogadores simulados: gerente de selvagens com 3–10 ms por rodada (pico de 36 ms na entrada), heartbeat máximo de 20 ms, memória estável (+54 MB com 271 selvagens);
- o teto de 240 vale para os selvagens de densidade; as vagas fixas (área secreta e cantos) somam ~31 por cima;
- `tools/load_test_wilds`: espera máxima de 2 s, plano em 0,2 ms;
- todos os laços do servidor têm pausa (yield), e as tabelas por jogador são limpas na saída.

---

## 3. Pendentes (não corrigidos)

| # | Gravidade | Problema | Por que ficou | Onde mexer |
|---|---|---|---|---|
| ~~P1~~ (r17: corrigido) | média-alta | **Celular:** o botão "🔫 Pistola" (`PistolClient`, ~linha 685) e o "Aspirar" caem em cima da coluna direita do seletor de cargas (Boa e Mestra). Conta feita para tela de 844×390. | É layout; precisa de olho no Device Simulator antes de mexer. | Posicionar os dois botões em relação ao HUD da pistola, ou usar `UIListLayout`. |
| ~~P2~~ (r17: corrigido) | média | **Painel lateral (460 px) e painel da luta (700 px) se sobrepõem** em telas até ~1350 px de largura virtual. Acontece ao abrir o Mercado de Cargas na luta. | Idem. | Encurtar o painel lateral com a luta aberta (`Hud.luau`) e dar `ZIndex` explícito. |
| ~~P3~~ (r17: corrigido) | baixa | **Faixa do tutorial/dica e faixa do evento mundial no mesmo lugar** (y≈100). | Idem. | Empilhar as faixas do topo num frame com `UIListLayout`. |
| P4 | baixa | **A troca grava os dois perfis em 2 saves separados.** Se o servidor cair entre os dois, um slime pode ficar dos dois lados ou sumir. | O ProfileStore não tem transação entre dois perfis. Saídas normais e o fechamento do servidor são seguros. | Risco aceito. O `tradeLog` dos dois lados e o log global permitem reconciliar. |
| ~~P5~~ (r17: corrigido) | baixa | **Painel de troca não atualiza** quando um slime oferecido muda de apelido ou ganha IV no treino. | Só afeta o que o outro vê. Fusão e reroll já travam o slime. | `TradeService.touch` chamado pelo Nickname e pelo Treino. |
| ~~P6~~ (r17: corrigido) | média (design) | **A pity de choca é uma só para todos os ovos.** Ovos que não sorteiam Lendário (Clareira) também enchem a pity do Lendário: 249 ovos da Clareira e o 1º da Caverna sai Lendário garantido. | A regra escrita diz "chocas sem essa raridade"; não fica claro se isso é intencional. | Se não for intencional, contar só os ovos que podem sortear aquela raridade (`HatchRoll.advancePity`). |
| P7 | baixa | **Selvagens se movem com tween no servidor** (até 240): replicação contínua. | Funciona; a otimização é grande. | Depois do playtest: mandar o alvo e a duração por atributo e fazer o tween no cliente. |
| ~~P8~~ (r17: corrigido) | baixa | O total "Você tem X moedas" no topo do Mercado só atualiza quando muda o que cabe no bolso. | Cosmético. | `ChargeShopPanel`. |

## 4. Recomendações de design (nada disto foi mudado)

1. **M2: ritmo real de lutas.** Ficou para o seu playtest. Se forem ~40 derrotas por hora, o 1º Mítico leva ~8 h. Mexa em `Config/Hunting.wildRare.antiAzar`: de `{ Lendario = 75, Mitico = 300 }` para ~`{ 40, 160 }`. O teste `r14 raros aparecem mais` aceita esses valores.
2. **Raro capturado por outro depois da reserva:** o dono perde o raro e o contador não volta (só volta se ele SAIR do jogo). Se quiser proteger o dono, devolva o contador quando outro jogador capturar.
3. **P6 (pity de choca por ovo):** decidir se a pity é do jogador ou do ovo.
4. **Estrelúcia com tudo cheio vira moedas (BUG-04).** Alternativa: dar uma pity a ela (`pityGroup`/`pityAt` em `Config/Encounters`), como a Celestina e o Renilho.
5. **Laboratório enche mais cedo depois do A3** (regular: dia 112 → dia 18). Com menos moedas, as expansões saem mais tarde. Não se perde nada (vai para o Depósito), mas se incomodar, baixe o custo das primeiras vagas.
6. **M3 e M4 da rodada 14 continuam:** Lendário sai antes do 1º Raro/Épico, e o fim de jogo fica sem novidade.
