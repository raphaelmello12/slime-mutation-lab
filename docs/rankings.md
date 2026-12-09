# Rankings e prêmio semanal (rodada 16)

Arquivos:
- `src/shared/Config/Leaderboards.luau`: lista de rankings, stores, tetos, prêmio e tempos.
- `src/shared/Rankings.luau`: regras puras (valor, semana, empates, prêmio). Testadas em `tools/round16_tests.luau`.
- `src/server/Services/LeaderboardService.luau`: DataStore, placar físico, leaderstats e entrega do prêmio.
- `src/client/RankingPanel.luau` (aba Rankings) e `src/client/Nameplates.luau` (placa acima do nome).

## Lista de rankings

| id | Nome | Tipo | Valor | Store |
|---|---|---|---|---|
| `capturas_semana` | Capturas da Semana | semanal | capturas desde segunda 00:00 UTC | `SlimeLab_LB_CapturasSemana_W<ano><semana>` |
| `xp_semana` | XP da Semana | semanal | XP ganho na semana (com VIP; 0 depois do nível máximo) | `SlimeLab_LB_XPSemana_W…` |
| `raros_semana` | Raros da Semana | semanal | Lendários + Míticos capturados na semana | `SlimeLab_LB_RarosSemana_W…` |
| `colecao` | Maior Coleção | vida inteira | espécies na Slimedex | `SlimeLab_LB_Colecao_v1` |
| `estrelas` | Total de Estrelas | vida inteira | soma das estrelas da bolsa | `SlimeLab_LB_Estrelas_v1` |
| `auras` | Capturas com Aura | vida inteira | `lifetime.auraCaptures` | `SlimeLab_LB_Auras_v1` |
| `nivel` | Maior Nível | vida inteira | nível do jogador | `SlimeLab_LB_Nivel_v1` |
| `capturas` | Total de Capturas | vida inteira | `lifetime.captures` | `SlimeLab_LB_Capturas_v1` |
| `raros` | Lendários e Míticos | vida inteira | `lifetime.rareCaptures` | `SlimeLab_LB_Raros_v1` |
| `poder` | Slime Mais Poderoso | vida inteira | Poder do melhor slime | `SlimeLab_LB_Poder_v1` (+ `SlimeLab_LB_PoderInfo_v1`) |

Não existe ranking de moedas nem de gasto em Robux. O `ValidateConfig.round16` recusa ids com "moeda", "coin" ou "robux".

## Semana

- A semana começa na **segunda 00:00 UTC** (domingo 21:00 em Brasília).
- A chave é o ano e a semana ISO 8601 (ex.: `202650` = 07/12/2026 a 13/12/2026). Semana nova = store nova. Nada é apagado.
- O perfil guarda `weekly = { week, captures, xp, rares }`. Quando a semana muda, os contadores zeram. Isso acontece na próxima ação, a cada 2 s com o jogador online, ou ao entrar.
- Se a semana fecha com o jogador online, o valor final dela é gravado no store da semana que fechou, durante a espera (`graceSeconds`, 15 min).

## Poder (ranking "Slime Mais Poderoso")

É o mesmo **Poder** que aparece na Bolsa:

```
Poder = piso( 0,5·HP + 1·ATK + 0,75·DEF + 1·Poder Elem. + 0,75·Resist. Elem. + 1·VEL )
```

- Os pesos estão em `Config/Combat.weights`.
- Cada atributo é o **atributo efetivo usado na luta** (`Battle.makeUnit` → `Power.effectiveStats`): base da espécie × raridade × melhor mutação × estrelas (só HP, ATK e Poder Elemental) × IV.
- A aura não entra, porque é visual.
- Vale o melhor slime do Laboratório **ou** do Depósito.
- O placar mostra jogador, valor, espécie e apelido.
  - O apelido é a versão já filtrada (`TextService` → `GetNonChatStringForBroadcastAsync`, no `NicknameService`). Só essa versão fica no perfil.
  - O ranking só lê o perfil, então nunca há texto sem filtro.
  - A espécie e o apelido de quem está offline vêm de `SlimeLab_LB_PoderInfo_v1` (DataStore comum, chave = userId, `{ v, s, k }`), que o próprio dono grava.

## Prêmio semanal (só cosmético)

- O top 3 de cada ranking semanal ganha, **na semana seguinte**:
  - um título acima do nome (🎯 Caçador da Semana, 📈 Estrela da Semana, 💎 Lenda da Semana);
  - uma borda/aura dourada, prateada ou bronze na placa e no placar (✨ e cor da posição).
- Nada muda no jogo: sem moedas, sorte, XP ou slime.
- Nunca é vendido. Não tem preço nem produto, e o `ValidateConfig.round16` e um teste checam isso.

**Entrega (idempotente):**
1. Depois da virada + 15 min de espera, cada servidor lê **uma vez** o top 25 dos 3 stores da semana que fechou (só se houver alguém com perfil carregado). Se a leitura falhar, tenta de novo em 20 s.
2. `Rankings.winners` calcula as posições.
3. Para cada jogador com perfil carregado, `Rankings.grantPrize` só concede se `weeklyPrize.checkedWeek` for menor que a semana fechada. Depois grava `checkedWeek`, `validWeek = semana fechada + 1`, `awards` e soma `podiums`.
4. Quem estava offline no reset recebe ao entrar em qualquer momento da semana seguinte, porque o valor já estava no store da semana (gravado ao sair).
5. Quem não entra na semana seguinte perde aquele prêmio, porque ele só vale na semana seguinte.

**Empates:**
- A posição é "de competição": 1 + quantos têm valor maior. Dois empatados em 1º ganham o 1º, e o próximo é 3º. Empatados em 3º ganham todos.
- Valor 0 nunca ganha.
- Limite: só os 25 primeiros do store são lidos (`readCount`). Um empate no 3º lugar com mais de 25 pessoas deixaria alguém de fora.

## Limites de DataStore

| O quê | Como |
|---|---|
| Escrita | por jogador, no máximo a cada `writeSeconds` (180 s) e ao sair (antes do save final). Só grava o ranking cujo valor mudou desde a última escrita. Semanal com 0 não é gravado. |
| Orçamento | antes de cada chamada, `GetRequestBudgetForRequestType`. Sem orçamento, tenta no próximo ciclo (ao sair, tenta mesmo assim). |
| Leitura | um ranking por vez, em rodízio. Cada um é relido a cada `refreshSeconds` (120 s). São 10 rankings, então ~5 `GetSortedAsync`/min por servidor. |
| Info do poder | até 10 `GetAsync` por leitura, com cache de 30 min ou até o valor mudar. |
| Prêmio | 3 `GetSortedAsync` por servidor por semana. |
| Erros | tudo em `pcall`. Um passo com erro não para o laço. |

Conta com 30 jogadores, no pior caso: 10 escritas a cada 3 min por jogador ≈ 100 escritas/min. O orçamento de escrita ordenada é 60 + 10 × jogadores = 360/min.

## Anti-exploit

- Todo valor sai do perfil, no servidor. O cliente não manda número nenhum para os rankings.
- Sanidade (`Rankings.sane`): NaN, infinito, texto e negativo viram 0. Cada ranking tem teto (`maxValue`). Um evento soma no máximo 1.000.000 no semanal.
- Semana "do futuro" no perfil (relógio adiantado) volta para a atual zerada.
- O atributo `PremioSemanal` é escrito só pelo servidor. O cliente só desenha.

## Studio (Mock)

Sem API de DataStore, os stores são `MemoryOrderedStore`: um ranking local, só com quem jogou nesta sessão. No Mock:
- escrita a cada 10 s;
- rodízio completo em 15 s;
- espera da virada de 30 s.

Comandos (`ServerStorage.StudioDebug`, só no Studio):
- `Invoke("rankingState")`: semana, contadores, prêmio, atributo e o que foi gravado;
- `Invoke("rankingNextWeek", { extra = 1 })`: leva o relógio dos rankings para a próxima segunda 00:00 UTC + `extra` segundos;
- `Invoke("rankingClock", { seconds = 0 })`: volta o relógio. Voltar para trás pode gravar 0 na semana atual. Isso é só um efeito do teste.

## Migração (save v6)

- `weekly` começa em 0 na semana atual.
- `weeklyPrize` começa sem nada conferido.
- `lifetime.rareCaptures` começa com uma **estimativa**: Lendários e Míticos que o jogador tem hoje (Laboratório + Depósito), menos os comprados com Robux. Quem já vendeu ou fundiu raros começa um pouco abaixo do real. Raros chocados entram na conta.
