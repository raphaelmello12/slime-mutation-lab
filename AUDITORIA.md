# Auditoria do Slime Mutation Lab (rodada 9)

Data: 05/12/2026. Branch `feat/mvp-zona1`.

Li o servidor inteiro (`src/server`), as regras puras (`src/shared`), a configuração (`Config`), o cliente (`src/client`), as ferramentas e testes (`tools`) e as NOTES 7 e 8.

**Resumo:**
- Nenhum problema **crítico**: não achei como criar moedas, duplicar slimes ou forçar resultado de luta pelo cliente.
- O servidor já faz bem várias coisas:
  - calcula sozinho luta, captura, pity e XP;
  - confere os tipos dos remotes;
  - grava o recibo antes de confirmar a compra;
  - usa trava de sessão no ProfileStore;
  - nos ovos, na venda, na mutação, na fusão e no reroll, confere e grava sem pausa no meio, então clicar duas vezes não gasta duas vezes.
- Os problemas mais sérios são **altos**: um golpe na troca, um drop que dava para prever, compras que não entregavam, brechas na regra de região do Roblox (itens aleatórios pagos) e um save que podia travar o perfil.

**Legenda:**
- **Severidade:** crítico, alto, médio ou baixo.
- **Situação:** ✅ corrigido nesta rodada · ⏳ fica para depois · 🙋 precisa de decisão ou ação do Raphael.

---

## 1. Exploits e segurança

### S1. Troca: o slime podia mudar de espécie depois do aceite. **Alto.** ✅
- **Onde:** `src/server/Services/TradeService.luau:466` (aceitar) e `src/shared/Trade.luau:281` (executar).
- **O que acontece:**
  1. A oferece um slime de Fogo e B aceita.
  2. Antes de aceitar também, A faz o reroll de elemento (ou fusão, treino de IV, apelido) no mesmo slime.
  3. O uid continua igual, então a troca segue, e B só tem os 3 s da contagem para perceber.
- **Correção:** cada lado guarda uma "foto" das duas ofertas na hora em que aceita: espécie, estrelas, aura, IV, mutações, apelido, marca de pago, moedas e materiais. Na execução a foto é comparada com o estado atual e, se algo mudou, a troca é cancelada com o aviso "um slime mudou depois do aceite" (`Trade.fingerprint`). Testado.

### S2. O drop da luta era previsível. **Alto.** ✅
- **Onde:** `src/server/Services/BattleService.luau:175` e `:364`.
- **O que acontece:**
  1. A semente do drop era `session.id × 7919`, e o cliente recebe esse id quando a luta começa.
  2. O código do sorteio fica no ReplicatedStorage, então um exploiter calcula o drop antes de vencer.
  3. Ele foge das lutas ruins (fugir do chefe não custa nada) e só termina as que dão drop raro.
- **Correção:** o drop agora é sorteado com um `Random.new()` próprio do servidor, na hora da vitória.

### S3. Região restrita conseguia comprar item aleatório pago. **Alto (conformidade).** ✅
- **Onde:** `src/server/Services/ReceiptService.luau:154`, `src/server/Services/EggService.luau:63` e `src/server/Services/PurchaseGate.luau:46`.
- **O que acontece:** a região só era conferida no remote `RequestPurchase`. Um LocalScript pode chamar `MarketplaceService:PromptProductPurchase` direto com o id do Ovo Premium ou de um pacote de cargas, e o recibo entregava. A ação `open` do EggService também abria Ovo Premium sem olhar a política.
- **Correção:**
  - No recibo: se o produto é aleatório pago e a política do jogador é restrita, ele **não recebe o item aleatório**. Em troca ganha um crédito de compra direta (Slime Épico à Escolha), já que pagou, e a compra fica registrada no log para suporte.
  - O `EggService` recusa abrir Ovo Premium em região restrita.

### S4. "Lavagem" da marca de pago. **Alto (conformidade).** ✅
- **Onde:** `src/shared/Fusion.luau:252`, `src/shared/Breeding.luau:451`, `src/server/Services/PurchaseGate.luau:123` e `src/shared/Compliance.luau:46`.
- **O que acontece:**
  - Um slime de Ovo Premium (`paidRandom`) usado como peça da fusão ou da mutação gerava um resultado sem a marca. Esse resultado podia ser trocado onde `IsPaidItemTradingAllowed = false`.
  - O Slime Épico à Escolha (comprado com Robux) não tinha marca nenhuma e também podia ser trocado nessas regiões.
- **Correção:**
  - A marca passa adiante: na fusão e na mutação, se qualquer peça for paga, o resultado também é.
  - O slime direto ganha a marca `paid`.
  - `Compliance.tradeSlimeDeny` bloqueia `paid` e `paidRandom` quando a política de qualquer um dos dois proíbe.
  - Captura com carga comprada: ver S12.

### S5. Rate limit faltando no apelido. **Médio.** ✅
- **Onde:** `src/server/Services/NicknameService.luau:46`.
- **O que acontece:** cada chamada recusada (no cooldown, texto inválido ou uid errado) montava e mandava o snapshot inteiro. Um spam de centenas por segundo gastava CPU e banda do servidor.
- **Correção:** `RateLimiter` é a primeira linha do handler, e chamada bloqueada não recebe resposta.

### S6. Códigos promocionais visíveis no cliente. **Médio.** ✅
- **Onde:** `src/shared/Config/Monetization.luau:84`.
- **O que acontece:** a lista de códigos fica no ReplicatedStorage, então qualquer exploiter lê todos, inclusive os que ainda não foram divulgados.
- **Correção:** a lista foi para `src/server/CodesList.luau`, que só o servidor carrega. A config compartilhada ficou sem códigos.

### S7. Oferta única comprada de novo. **Médio.** ✅
- **Onde:** `src/server/Services/PurchaseGate.luau:37`.
- **O que acontece:** o `RequestPurchase` não conferia `onceProducts`, então o Pacote Inicial podia ser comprado várias vezes.
- **Correção:** o PurchaseGate recusa produto de compra única que o jogador já tem.

### S8. Lista "furada" no remote da Bolsa. **Médio.** ✅
- **Onde:** `src/server/Services/BagService.luau:54` e `src/shared/BagRules.luau:121`.
- **O que acontece:** o limite e a trava de "último slime" usavam `#lista`, mas o laço percorria todas as chaves. Uma tabela com buracos podia passar das duas travas.
- **Correção:** monta uma lista limpa (só strings, sem repetidos, com teto), como a venda já fazia.

### S9. Remote antigo `ReleaseSlime` ignorava favorito, cadeado e time. **Médio.** ✅
- **Onde:** `src/server/Services/LabService.luau:370`.
- **Correção:** usa a mesma regra da Bolsa (`BagRules.releaseDeny`).

### S10. Fusão consumia slime favorito ou com cadeado. **Médio.** ✅
- **Onde:** `src/shared/Fusion.luau:150`.
- **O que acontece:** o slime B, que é consumido, podia ser favorito ou ter cadeado. A mutação e a venda já recusavam esses casos.
- **Correção:** `Fusion.deny` recusa B favorito ou com cadeado.

### S11. Burlar zonas (sem barreira física). **Médio.** ✅
- **Onde:** `src/server/Services/WorldService.luau:2137`. `isInZone` nunca era chamado.
- **O que acontece:** quem andava (ou se teleportava com hack) até um bioma travado via os slimes. A luta era recusada pelo nível, mas a viagem podia ser "descoberta".
- **Correção:**
  - barreira física translúcida com cadeado em volta de cada bioma travado, por grupo de colisão conforme o nível do jogador;
  - o servidor confere a cada segundo e devolve para a entrada quem estiver dentro de um bioma sem nível;
  - o ponto de viagem só é descoberto se o jogador tiver o nível da zona.

### S12. Captura com carga comprada não marca o slime como pago. **Médio (conformidade).** ✅
- **Onde:** `src/server/Services/BattleService.luau:158`.
- **O que acontece:** o `Config/Policy` trata pacote de cargas como item aleatório pago, mas o slime capturado com essa carga não recebe marca. Para marcar seria preciso separar no inventário as cargas pagas das ganhas.
- **Hoje:** em região restrita os pacotes de cargas já não aparecem nem são entregues (S3), então lá não há carga paga. Nas outras regiões trocar é permitido.
- **Decisão do Raphael:** separar as cargas pagas, ou tirar as cargas da lista de "aleatórios" (a carga em si é fixa, só o uso é sorteado).
- **Rodada 10:** decidido tirar da lista. Os pacotes de cargas e o Pacote Inicial saíram de `Config/Policy.paidRandomProducts`: o que se compra é fixo (ex.: 5 Cargas Super), o sorteio só acontece ao usar, como com a carga grátis. A chance de captura por carga continua no cartão da loja.

### S13. Fim do evento sazonal no meio da luta. **Baixo.** ⏳
- **Onde:** `src/server/Services/WorldService.luau:2237`.
- **O que acontece:** depois de 120 s o modelo é destruído, mas a luta continua e ainda dá drop.
- **Hoje:** o impacto é pequeno, a luta termina normalmente.

### S14. Troca: o save dos dois perfis não é atômico. **Baixo.** ⏳
- **Onde:** `src/server/Services/TradeService.luau:330`.
- **O que acontece:** se o servidor cair entre os dois saves, um item pode duplicar ou sumir. Todo jogo com ProfileStore tem esse risco.
- **Hoje:** o log global da troca permite auditar o que aconteceu.

### S15. Apelido aceita caracteres Unicode invisíveis ou de direção. **Baixo.** ✅
- **Onde:** `src/shared/Nickname.luau:14`.
- **Correção:** remove U+200B–U+200F, U+202A–U+202E e U+2066–U+2069.

### S16. Luta contra selvagem: a trava vem depois do `Progress.record`. **Baixo.** ✅
- **Onde:** `src/server/Services/BattleService.luau:550`.
- **O que acontece:** se algum listener passar a ceder a thread, dois jogadores poderiam pegar o mesmo selvagem.
- **Correção:** a trava (`engageWild`) agora vem antes.

### Conferido e correto
- **Remotes de teste:** `StudioDebug`, `SimulatePurchase` e `SimulatePass` só existem no Studio.
- **Luta:** resultado, captura, pity, XP e drop são calculados no servidor. O cliente manda só o `chargeId`, que é conferido.
- **Troca:**
  - revalida tudo e move sem ceder a thread;
  - tem checagem de uid duplicado;
  - a versão da sessão impede executar uma contagem antiga;
  - moedas e materiais são conferidos contra NaN, infinito e negativo.
- **ProcessReceipt:**
  - devolve NotProcessedYet sem perfil;
  - grava o PurchaseId e só confirma depois do save;
  - guarda um histórico de 200 compras.
- **ProfileStore:** trava de sessão, `EndSession` na saída, BindToClose dentro do pacote e Mock só no Studio.
- **Pity e sorteio:** só no servidor.
- **Moedas:** o cliente nunca manda quantidade de moedas.

---

## 2. Bugs prováveis

### B1. Recibo repetido não rodava a ação pendente. **Alto.** ✅
- **Onde:** `src/server/Services/ReceiptService.luau:178-198`.
- **O que acontece:**
  1. Na 1ª tentativa o crédito entra, mas o save demora mais de 20 s e a função devolve NotProcessedYet.
  2. Na nova tentativa do Roblox, o recibo é tratado como "duplicate": é confirmado, mas o `afterConfirmed` não roda.
  3. A **Sorte do Servidor** nunca liga (o jogador paga e não recebe), e fusão, reroll e slime direto pendentes ficam parados sem aviso.
- **Correção:** a ação pendente fica salva no perfil (`pendingActions`) e roda quando o save confirma, inclusive no caminho "duplicate". A Sorte do Servidor virou um crédito salvo que liga na hora.

### B2. Erro na migração deixava o jogador sem dados e o perfil travado. **Alto.** ✅
- **Onde:** `src/server/Services/DataService.luau:154-165`.
- **O que acontece:**
  - `Migrations.run` e `ProfileData.sanitize` rodavam sem pcall, com a sessão já aberta.
  - Um erro deixava o jogador para sempre em "dados carregando".
  - O autosave gravava o perfil migrado pela metade.
  - A sessão só fechava quando o servidor desligava.
- **Correção:**
  - a migração roda numa cópia profunda dentro de pcall e só substitui os dados se der certo;
  - se falhar, encerra a sessão sem gravar nada e expulsa o jogador com uma mensagem;
  - o `isFromFuture` vem antes do `Reconcile` (B4).

### B3. Entrega pela metade podia duplicar. **Médio.** ✅
- **Onde:** `src/shared/Receipts.luau:142`.
- **O que acontece:** se a entrega desse erro no meio, as moedas e cargas já entregues ficavam e o id da compra não era gravado. Na próxima tentativa, tudo era entregue de novo.
- **Correção:** a entrega roda numa cópia dos dados, e só uma entrega completa é aplicada.

### B4. Servidor antigo regravava save novo. **Médio.** ✅
- **Onde:** `src/server/Services/DataService.luau:144`.
- **O que acontece:** o `Reconcile` rodava antes de conferir `isFromFuture`.
- **Correção:** a ordem foi invertida.

### B5. Listeners de entrada e saída sem proteção. **Médio.** ✅
- **Onde:** `src/server/Services/DataService.luau:177` e `:193`.
- **O que acontece:** um erro num listener impedia os seguintes de rodar (arma, passes, cosméticos...).
- **Correção:** cada listener roda em pcall.

### B6. A última escrita do ranking se perdia na saída. **Médio.** ✅
- **Onde:** `src/server/Services/DataService.luau:173`.
- **O que acontece:** `sessions[player] = nil` acontecia antes de os listeners de saída rodarem.
- **Correção:** os listeners rodam primeiro e a sessão é limpa depois.

### B7. Tabelas por Player vazavam quando o perfil não carregava. **Baixo.** ✅
- **Onde:** `src/server/Services/RateLimiter.luau`.
- **O que acontece:** se o jogador saía durante o carregamento, a entrada do limitador nunca era apagada.
- **Correção:** os limitadores também esquecem o jogador no `Players.PlayerRemoving`.

### B8. Gamepass: falha na consulta não tenta de novo. **Baixo.** ⏳
- **Onde:** `src/server/Services/PassService.luau:82`.
- **O que acontece:** se `UserOwnsGamePassAsync` falhar ao entrar, quem pagou fica sem o bônus naquela sessão. O passe salvo em `data.passes` nunca é revogado (estorno).

### B9. Sorte do Servidor some se o servidor fechar. **Baixo.** ⏳
- **Onde:** `src/server/Services/Luck.luau:35`.
- **Sugestão:** avisar na descrição do produto ("vale para este servidor").

### B10. Crédito de fusão maior gasto numa fusão barata. **Baixo.** ⏳
- **Onde:** `src/shared/Fusion.luau:92`.
- **O que acontece:** quem só tem o crédito XXG gasta o XXG numa fusão de 500 moedas, sem pergunta.

### B11. Cosmético aparece na janela de troca, mas não vai junto. **Baixo.** ✅
- **Onde:** `src/server/Services/TradeService.luau:158`.
- **Correção:** a linha da troca mostra o slime sem os cosméticos do dono.

### B12. Conexões do letreiro de outros jogadores nunca desligam. **Baixo.** ⏳
- **Onde:** `src/client/Nameplates.luau:62-75`.
- **O que acontece:** vazamento pequeno, só em servidores longos.

### B13. O texto digitado some quando chega um estado novo. **Médio.** ✅
- **Onde:** `src/client/MissionsPanel.luau:144`.
- **O que acontece:** a caixa de código era recriada vazia a cada atualização (bônus, missão, drop...).
- **Correção:** o texto fica guardado no módulo.

### Jogador saindo no meio de algo (conferido)
- **Luta:** cai em `finishLost`.
- **Troca:** é cancelada, porque ninguém recebe nada antes da execução atômica.
- **Compra:** o recibo espera o perfil (NotProcessedYet).
- **Mutação:** fica salva com o horário e é coletada na volta.

---

## 3. Conformidade (Roblox e Brasil)

| Item | Situação |
|---|---|
| PolicyService (`ArePaidRandomItemsRestricted`, `IsPaidItemTradingAllowed`) | Consultado por jogador. Se falhar, trata como restrito. Corrigido o recibo e a abertura por fora (S3) e a lavagem (S4). ✅ |
| Chances visíveis | O Ovo Premium tem o botão "Chances" antes da compra. **Médio:** os pacotes de cargas e o Pacote Inicial (listados como aleatórios pagos) não mostravam a chance de captura. ✅ Agora o cartão abre a tabela de captura por raridade com aquela carga. |
| TextService nos apelidos | `FilterStringAsync` + `GetNonChatStringForBroadcastAsync`. Se o filtro falhar, o texto é recusado. Vale também para a frase da barraca de troca. ✅ |
| Outros textos digitados | Não há outro texto digitado que apareça para outros jogadores. ✅ |
| Anúncios no chat | Usam `DisplayName` e escapam o rich text. ✅ |
| Recompensa por engajamento | Só existe o bônus do grupo, que é permitido. Não há recompensa por favoritar ou curtir; se um dia houver pedido de favorito, que seja **sem recompensa**. ✅ |
| Sorte comprada (`sorte_x2`, `pocao_sorte`, `sorte_servidor`) | 🙋 **Baixo/incerto:** não está claro se o Roblox trata "mais sorte" como item aleatório pago. Hoje continuam à venda em região restrita. Sugestão conservadora: escondê-los nas regiões restritas (é uma linha em `Config/Policy.paidRandomProducts`). |
| Questionário de maturidade | 🙋 "Itens aleatórios pagos: Sim" (ver NOTES-RODADA-8). |

### 3b. Revisão de conformidade da rodada 10

| Item novo | Conferido | Situação |
|---|---|---|
| Convidar amigos | O bônus é **+10% de moedas por amigo jogando no mesmo servidor** (até 3). Nada é dado por mandar convite. | ✅ |
| Pedido de favorito | `PromptSetFavorite` depois da 1ª captura Rara, uma vez, **sem recompensa**. | ✅ |
| Bônus Premium | +10% de moedas (benefício de assinante, permitido). Cabe no teto x3. | ✅ |
| Notificações | Opt-in nas Opções, só dois tipos de aviso de jogo (mutação pronta, Ovo de Chefe), no máximo 1 por dia, nada promocional. Precisa das strings aprovadas no Creator Hub. | ✅ (🙋 strings) |
| Farm AFK | Sem `VirtualUser` nem burla do kick por inatividade: antes do kick o cliente pede **reconexão** (TeleportService). Rende ~30% de caçar. | ✅ |
| Loja nova | Confirmação antes de toda compra; preço sempre visível; "Chances" nos ovos; chance de captura em todo produto com cargas; ofertas 1x bloqueadas no servidor; aviso quando o id é 0. | ✅ |
| Selos "Melhor valor" e "-N%" | Calculados pelos preços avulsos reais (`shared/ShopLayout`), nunca inventados. Teste confere os valores. | ✅ |
| S12 (cargas) | Cargas saíram da lista de aleatórios pagos (cada carga é item fixo; a captura é jogabilidade, como a Pokébola). Só os Ovos Premium seguem bloqueados em região restrita. Justificativa no NOTES-RODADA-10. | ✅ (🙋 confirmar) |
| Pacote Inicial Direto | Só itens fixos (cosmético, Treino Turbo, crédito de fusão, espaços). Vende em região restrita. | ✅ |
| Moedas por Robux | Continua proibido (`sellsCoinsForRobux = false`); nenhum produto dá moedas. | ✅ |
| Analytics | Eventos sem dado pessoal. Erros de script: caminho, números **e nomes de jogador** são trocados antes de virar chave (`TelemetryRules.errorKey`, teste). Teto de 10 por minuto. | ✅ (corrigido nesta revisão) |
| Sons | Só áudio da Roblox (Roblox_UI_*) e APM Music (licenciado pela Roblox). | ✅ |
| 1ª captura garantida | Só jogabilidade (Comum/Incomum atordoado, 1x por conta). Nada pago. | ✅ |
| Sorte comprada | Continua 🙋: decisão do Raphael (ver linha acima). | 🙋 |

---

## 4. Loja de Robux: lacunas e ganhos rápidos

1. **🙋 Alto (ação manual): todos os ids estão em 0.** São os 22 dev products (`Config/DevProducts.luau`), os 6 passes (`Config/Monetization.luau`) e os 52 cosméticos (`Config/CosmeticProductIds.luau`). As notas da rodada 8 listavam só 6 produtos para criar. A lista completa está em NOTES-RODADA-9, "Passos manuais".
2. **✅ Médio: produtos sem preço no botão.** Pacotes de cargas, poção de sorte, fusões P–XXG e pular incubadora apareciam só como "Comprar (Robux)". Agora todos têm `robuxLabel`.
3. **✅ Baixo: ids falsos nas cargas premium** (`Config/Charges.luau:46,55`, 1001/1002). Zerados.
4. **✅ (rodada 10) Médio: o Brasil fica sem Pacote Inicial.** O pacote é aleatório pago (cargas) e some na região restrita, que deve ser o público principal. Ganho rápido: um **"Pacote Inicial Direto"** só com itens diretos (cosmético exclusivo, Treino Turbo, crédito de fusão, espaço). Não implementei: é produto novo.
5. **Ganhos rápidos que faltam** (ideias para aprovar, não implementadas):
   - presentear produtos e passes para amigos;
   - poção de sorte de 1 h e de 3 h;
   - poção de moedas por tempo;
   - expandir o inventário de ovos com Robux;
   - passe "chocar mais rápido";
   - ofertas relâmpago com contador fora dos cosméticos;
   - benefícios em servidor VIP.
6. **🙋 Baixo:** o código `LANCAMENTO` vence em 01/01/2027. Se o lançamento atrasar, ele já nasce vencido.

---

## 5. Recursos baratos de alto impacto antes do lançamento (para o Raphael aprovar)

**Nada desta seção foi implementado.**

| Recurso | Situação hoje | Proposta | Custo |
|---|---|---|---|
| Códigos | Existe (remote, UI e limite de 5/min). | Só divulgar e criar os códigos de lançamento. | — |
| Login diário com sequência | Existe (7 dias e insígnia). | — | — |
| Bônus do grupo | Pronto, mas desligado (`groupId = 0`). | Criar o grupo e colar o id. | 5 min |
| Pedir favorito | Falta. | `AvatarEditorService:PromptSetFavorite` depois da 1ª captura Rara, **sem recompensa**. | Baixo |
| Convidar amigos | Falta. | Botão "Convidar" (`SocialService:PromptGameInvite`) + **+10% de moedas por amigo no servidor** (até 3). | Baixo |
| AFK | Falta (os frascos já rendem offline por até 8 h). | Aviso de inatividade, ou "Modo Laboratório" que deixa o jogador parado no lab rendendo frascos sem levar kick de 20 min. | Médio |
| Notificações | Falta. | `ExperienceNotificationService`: "sua mutação ficou pronta" e "seu ovo diário de chefe voltou". | Médio |
| Bônus Roblox Premium | Falta. | +10% de moedas para assinantes Premium (ajuda no pagamento por engajamento). | Baixo |
| Pacote Inicial Direto (Brasil) | ✅ Rodada 10: `pacote_inicial_direto` (79 R$, 1x): Mochila de Frascos, Treino Turbo, crédito de Fusão M e +5 espaços. | Ver item 4.4. | Baixo |
| Mobile: menu em cima do joystick | **Bug, não recurso.** ✅ Corrigido nesta rodada: no toque o menu vira o botão "📋 Menu" acima do joystick (ver NOTES-RODADA-9). | — | — |
