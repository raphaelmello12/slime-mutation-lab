# Rodada 7: nível do jogador, ícones de elemento, mapa 5x e evento de Natal

Branch `feat/mvp-zona1`. Commits pequenos, nenhum push.

| Commit | O quê |
|---|---|
| `09ba8a1` | Remove o nível de slime (estrelas fazem esse papel; NPC usa "dificuldade") |
| `c64f8a2` | Nível do jogador: curva, fontes de XP, travas, revanche diária, migração v4, simulação |
| `2a62c9c` | Reajuste da dificuldade dos treinadores para o time liberado na entrada de cada zona |
| `b6ea92b` | Cliente: barra de nível no HUD, efeito de level up, cadeados; ícones de elemento em toda parte |
| `e025065` | Mapa 5x: biomas maiores, caminhos, clareiras, áreas secretas, viagem rápida, corrida, streaming |
| `2266c35` | Evento de Natal completo (sistema sazonal genérico) |
| `d5876cb` | Ajustes depois do teste no Studio (balanço do evento, botão Correr) |

---

## 0. Pendências da rodada 6 (feitas primeiro)

### Sem nível de slime
- O `slime.level` saiu de tudo: fórmula de dano, Poder, renda, snapshot, trocas, fusão, incubadora, UI ("nv" sumiu dos slimes).
- **Estrelas** são a progressão do slime. Inimigos de NPC (selvagens, chefes, treinadores) usam `difficulty` (0 = neutro), que **não é** nível de slime: cada ponto soma `Combat.difficultyGrowth = 0,08` (8%) nos atributos.
- `Encounters` trocou `level = N` por `difficulty = N-1`; super raro nasce com `+3` de dificuldade (`Hunting.superRare.difficultyBonus`).
- Migração v4 apaga `slime.level` dos saves antigos.

### Nível do jogador (`Config/PlayerLevel.luau`, regras em `shared/PlayerLevel.luau`)
- Teto **nv100**. Curva do Raphael: `XP nv→nv+1 = arred10(44 · nv^1,5)`, e a partir do nv40 × `(1 + 0,04·(nv−39))`. Bate exatamente com as âncoras (testado): nv5 740 · nv10 4.880 · nv15 14.070 · nv20 29.530 · nv30 83.150 · nv40 172.530 · nv50 333.580 · nv60 622.280 · nv80 1.771.750 · nv100 4.042.080.
- **Fontes de XP** (todas na config):
  - Selvagem derrotado: Comum 10 · Incomum 15 · Raro 25 · Épico 40 · Lendário 70 · Mítico 120; super raro ×3; zona × `1 + 0,35·(zona−1)`.
  - Captura com sucesso: +50% do XP da derrota (captura antes de vencer também conta a derrota).
  - Chefe: 150 × número da zona.
  - Treinador (só NPC): 1ª vitória / revanche: z1 150/50 · z2 300/100 · z3 770/260 · z4 1.650/550 · z5 3.470/1.160 · z6 11.290/3.760. A 1ª vitória paga 1x por conta; a revanche paga **1x por dia por treinador** (dia UTC, conferido no servidor).
  - Missão diária 150 cada, semanal 600 cada.
- **Anti-farm:** PvP/duelo amigável não dá XP nem moedas na v1 (`pvpXp = 0`, `pvpDailyCap = 0`). Se um dia ligar: só a 1ª vitória contra o mesmo oponente por dia, teto diário baixo e nada para contas com menos de `pvpMinAccountAgeDays = 30`. Sem XP direto por Robux; no máximo o VIP (+10%, `vipXpBonus`).
- **O que o nível libera:**
  - Zonas: nv 1 / 8 / 15 / 25 / 40 / 60 (zonas 1–6).
  - **Slimes no time de luta** por raridade e estrelas (0★…5★): Comum 1/4/7/9/12/15 · Incomum 4/7/10/13/16/20 · Raro 10/13/16/20/24/28 · Épico 20/24/28/33/38/44 · Lendário 35/40/46/52/58/65 · Mítico 50/56/62/68/74/80. Abaixo do nível o slime pode ser capturado, guardado, trocado, fundido e seguir o jogador; só não entra no time (cadeado "🔒 Nv X" na Bolsa). Vale também para slime recebido em troca (a troca mostra "Nv X para lutar").
  - Espaços da prateleira: 3/8/14/20/28/38/50. Cargas: Básica 1 · Boa 6 · Super 12 · Mestra 25.
- HUD: barra de XP e nível embaixo do status; level up mostra faixa e brilho (sem brilho em "gráficos leves").
- Migração v4: XP inicial = XP de entrada da zona seguinte aos treinadores já vencidos (ninguém perde acesso ao que já tinha).

### Simulação de XP (`lune run tools/simulate_xp`)
Premissas: 3 h/dia, 40 lutas/h, 6 capturas/h, 1 chefe/h, zona 1 até nv7, zona 2 nv8–14, zona 3 nv15–24, zona 4 nv25–39, zona 5 nv40–59, zona 6 nv60+.

| Nível | XP total | horas (alvo) | dias a 3 h (alvo) |
|---|---|---|---|
| nv10 | 4.880 | 4,5 (4,5) | 1,5 (1,5) |
| nv15 | 14.070 | 11,8 (12) | 3,9 (4) |
| **nv20** | 29.530 | 20,3 (21) | **6,8 (7)** ✅ |
| nv30 | 83.150 | 46 (51) | 15,3 (17) |
| nv40 | 172.530 | 85 (96) | 28,3 (32) |
| nv60 | 622.280 | 248 (288) | 82,7 (96) |
| nv80 | 1.771.750 | 518 (720) | 172,7 (240) |
| nv100 | 4.042.080 | 1.056 (1.560) | 352 (520) |

nv20 no dia 6,8 (alvo 6–8). **Depois do nv40 fica mais rápido que as âncoras** (nv100 em ~352 dias contra ~520): os valores fixos de revanche de treinador e de missão da tabela do Raphael pesam muito no fim de jogo. Não mexi na curva (regra: ajustar fontes, não a curva). Se quiser bater as âncoras do fim: reduzir a revanche das zonas 5–6 (ex.: 1.160→600 e 3.760→1.500) ou a XP das missões semanais.

O mapa 5x **não mudou** o ritmo de lutas: a densidade perto do jogador foi mantida (ver seção 2), então os 40 lutas/h continuam valendo.

### Treinadores reajustados
Com as travas de nível, cada zona só pode usar os slimes liberados na sua entrada. Dificuldades novas: pântano 0, caverna 5, geleira 9, planalto 7. `tools/simulate_battles` (seção "Rodada 7") mostra o time típico de entrada vencendo: nv1 99% · nv8 99% · nv15 100% · nv25 100% · nv40 84% · nv60 100%.

---

## 1. Ícones de elemento

- `shared/ElementIcon.luau`: círculo na cor do elemento com o símbolo (`Config/Elements.icon`, 18 ícones: ⭐🔥💧🍃⚡❄️👊☠️🏜️🌪️🔮🐞⛰️👻🐉🌑⚙️✨). Feito por código, sem imagem enviada.
- Letreiro do selvagem: ícone(s) **à esquerda do nome**. Mutante e slimes de 2 elementos mostram 2 ícones.
- Mesmo ícone na Bolsa, Slimedex, luta (inimigo e time), fusão, mutação e trocas.

## 2. Mapa 5x maior

- Cada bioma ~2,2x de largura e profundidade (~4,8x de área). Chão 1100 × 1300 studs.
- Por bioma: caminhos internos, 2 clareiras, **área secreta murada com fresta** (2 vagas próprias, chance de super raro ×8 = 3,2% por nascimento), chefe e treinador no fundo, marco do tema, decoração variada.
- **Selvagens:** teto 5x (30/30/30/30/25/25). Sem ninguém no bioma ficam só 5–6; cada jogador soma 14, nascendo a 18–70 studs dele. Quem fica a mais de 120 studs de todos some e renasce perto de alguém. Mesma densidade da rodada 6 perto do jogador, sem encher o servidor.
- **Viagem rápida:** pedra de viagem no hub e em cada bioma. Destrava ao chegar a 16 studs (o servidor confere a posição). Painel "Viagem" de qualquer lugar, fora de luta, recarga de 8 s, respeita o nível da zona.
- **Corrida:** Shift (teclado), L3 (controle) ou botão "Correr" (toque). 16 → 26 studs/s. Maior caminhada entre pontos importantes: ~35 s andando, ~22 s correndo.
- **Desempenho:** `StreamingEnabled` (raio mínimo 64, alvo 320), biomas `Nonatomic`, selvagens `Atomic`, luz só em 1 de cada 3 enfeites que tinham luz, peças repetidas simples. Testado na emulação de celular fraco (Galaxy A06, 705×338): HUD, menu 4×4 e botão Correr cabem.

## 3. Evento de Natal (sistema sazonal genérico)

### Como liga e desliga
- `Config/Seasonal.luau`: `natal` de **15/12/2026 00:00 a 06/01/2027 23:59:59 UTC**. O `SeasonalService` confere a data a cada 30 s: **liga e desliga sozinho, sem republicar**. Ao desligar, some a vila, o chefe, os selvagens, os portais, os enfeites, a neve e o botão; quem está na vila volta para o hub (quem estiver em luta termina a luta antes).
- **Testar no Studio:** atributo `ForcarEventoSazonal = "natal"` no Workspace (no Edit, antes do Play; ou no servidor durante o Play) **ou** `forceInStudio = true` na config. Só vale no Studio. Forçado antes da data, o calendário e as missões agem como se fosse 15/12.
- O sistema é genérico: outro evento = outra entrada em `Seasonal.events` (datas, bioma, moeda, loja, calendário, missões, passe).

### 1. Zona do evento: Vila Nevada
- Atrás do laboratório (`WorldLayout.zones.vila_nevada`). **Portal decorado** perto da praça (`seasonal.hubPortal`) e portal de volta dentro da vila.
- Casinhas com telhado de neve, postes de luz, árvore de Natal grande com enfeites e presentes.
- Aberta desde o **nível 1** (XP como zona 1). Selvagens com dificuldade 0.
- **6 espécies de Natal** (originais, `Config/EventSlimes.luau`), já com acessório próprio (somem se o jogador equipar outro item no mesmo slot):

| Espécie | Elemento | Raridade | Acessório | Onde |
|---|---|---|---|---|
| Floquinho | Gelo | Comum | Gorro | Vila, Ovo de Natal |
| Biscoitinho | Normal | Comum | Cachecol | Vila, Ovo de Natal |
| Pinheirinho | Planta + Gelo | Incomum | Pisca-pisca | Vila, Ovo de Natal |
| Sinetinho | Metal | Raro | Laço | Vila, Ovo de Natal |
| Estrelúcia | Fada + Gelo | Épico | Estrela | Vila (1%), Ovo de Natal (0,5%), chefe |
| Renilho | Voador + Gelo | Épico | Chifres de rena | Chefe (com aura) e presente do dia 25 |

- Spawn da vila: Floquinho 36 · Biscoitinho 32 · Pinheirinho 16 · Gelo comum 8 · Sinetinho 6 · Estrelúcia 1 (+ super raros normais).
- Depois do evento ficam como raridade de coleção (perfil, trocas, fusão). **Não entram** em ovo comum, bioma normal nem incubadora. A Slimedex mostra a categoria **"Eventos"**, e elas **não contam** para a "Slimedex completa" (quem chegar depois não fica travado).

### 2. Chefe: Monarca Natalino
- Slime gigante de gelo com **Coroa Natalina + cachecol**, volta em 3 min.
- HP 280, ATK 10 (`tools/simulate_battles`): trio de Comuns vence ~35%, time médio vence 100%. Desafio real para quem está começando, sem bloquear o evento.
- Drops: moedas, cargas Boa/Super, **Coroa Natalina** (cosmético exclusivo), Estrelúcia e **Renilho com a aura Aurora Natalina** (peso 8, pity a cada 60 vitórias). Aura nova `aurora_natalina` (só cosmética).

### 3. Moeda Flocos e Loja de Natal
- Flocos por ação: luta vencida 1 (2 na vila) · captura 2 (5 se for de Natal) · chefe de Natal 25 · treinador 3. **Teto diário de 400** vindos de luta/captura (~3 h de jogo); missões e calendário não contam no teto.
- Multiplicadores: Nevasca ×2, Passe de Natal ×1,5.
- Loja (Flocos): Gorro 60 · Cachecol 60 · Chifres de Rena 120 · Suéter 150 · **Ovo de Natal 80** (choca na hora, repete) · enfeites do laboratório: Árvore 100 · Guirlanda 40 · Boneco de Neve 70 · Presentes 50 · Luzinhas 60. Os enfeites aparecem só no laboratório de quem comprou (cada um vê os seus).
- Ovo de Natal: Floquinho 40 · Biscoitinho 40 · Pinheirinho 15 · Sinetinho 4,5 · Estrelúcia 0,5.

### 4. Calendário do Advento
- Um presente por dia de 15/12 a 25/12 (11 dias). O de hoje é grátis; dia perdido pode ser recuperado depois (enquanto o evento durar) por **30 Flocos**.
- Presentes: moedas+Flocos, cargas, Flocos, Laço, moedas+Flocos, cargas Super, Ovo de Natal, Pisca-pisca, Flocos, Estrela+cargas Super e, no **dia 25: Renilho com Aurora Natalina + Rastro de Neve + 100 Flocos**.

### 5. Nevasca e decoração automática
- `Config/WorldEvents`: `nevasca` com `seasonalId = "natal"`: só entra no sorteio dos eventos globais com o Natal ativo (peso 6). Neve forte no mapa todo, **Flocos ×2**, Gelo nasce 2x mais. O antigo `natal_nevado` foi substituído.
- Enquanto o Natal está ativo: neve leve em volta da câmera (desliga em "gráficos leves"), árvore de Natal no hub e luzinhas e neve na fachada do laboratório.

### 6. Missões do evento e Passe de Natal
- 3 missões por dia sorteadas (mesmo sorteio para todos, pela data) de um pool de 6: capturar slimes de Natal, lutas na vila, derrotar o chefe, capturas, lutas e chocar Ovo de Natal. Dão 25–60 Flocos.
- **Passe de Natal** (gamepass `passe_natal`, 149 R$ de rótulo): +50% de Flocos e o cosmético **Manto Natalino**. Não trava nenhum slime: todos saem jogando. Só aparece na loja durante o evento (quem comprou continua vendo).

### 7. Insígnia e Slimedex
- Insígnia `natal_2026` "Natal na Vila Nevada" na primeira captura de um slime de Natal.
- Slimedex: categoria "Eventos" (`eventId`).

### Painel Natal (cliente)
Botão "🎄 Natal" no menu (só com evento ativo, com ❗ quando há presente do dia ou missão para resgatar) e contador ❄ no topo. Painel: resumo (Flocos, teto do dia, quanto falta para acabar, aviso de Nevasca), calendário, loja, missões e passe. Remote único `EventAction` (`advent` / `buy` / `mission`), com limite de taxa; o servidor confere tudo.

---

## 4. Playtest no Studio (MCP)

- Rojo sincronizado; `stylua`, `selene` e os **136 testes** limpos.
- **Play com o Natal forçado:** "evento sazonal ligado", vila montada (258 peças), chefe e decoração presentes. Portal do hub levou à vila; selvagens subiram de 5 para 19 com o jogador lá (5 ociosos + 14). Luta contra Biscoitinho vencida (+2 Flocos, contador ❄ atualizado). Calendário: dia 15 deu "500 moedas + 20 Flocos"; dia 16 recusado ("ainda não chegou"); loja recusou por falta de Flocos. Painel conferido no PC e no Galaxy A06.
- **Encontrado e corrigido no teste:** (1) o inicial perdia para Floquinho/Biscoitinho (eram mais fortes que os Comuns da zona 1): atributos e dificuldade igualados à Clareira; (2) o chefe estava forte demais para quem começa: HP 420→280; (3) no celular o botão "Correr" cobria a borda de qualquer painel aberto: agora some com o painel aberto.
- **Desligar ao vivo:** sem o atributo forçado, em ~5 s sumiram vila, chefe, selvagens, decoração, neve, botão e painel; o jogador voltou ao hub com o aviso "terminou".
- **Play normal (05/12, fora da data):** evento desligado, nenhum erro.
- Output: só os avisos conhecidos (ProfileStore Mock e `rbxassetid://203785492`, que não é nosso).

## Ferramentas e testes

- `tools/round7_tests.luau`: curva e âncoras, XP/teto, fontes, anti-farm PvP, travas de time/zona/prateleira/carga, sem nível de slime na fórmula, migração v4, mapa/viagem e, do Natal: datas UTC e liga/desliga, forçar só no Studio, espécies (fora dos ovos comuns, com visual e acessório), Slimedex completa sem as de evento, Flocos/multiplicadores/teto diário, calendário (grátis/recuperar/futuro/bolsa cheia/dia 25), loja (uma vez/ovo repete), missões diárias e Nevasca só com o Natal.
- `ValidateConfig.round7`: espécies de evento, datas, bioma/chefe, ovo, loja, presentes, passe, insígnia e eventos globais ligados a sazonal.
- `tools/simulate_xp.luau` (ritmo de nível) e seção "evento de Natal" em `tools/simulate_battles.luau`.

## Pendências

1. **Zonas sem parede física:** a trava por nível é feita no servidor (luta, viagem e treinador recusam) e na UI (cadeados), não com paredes. Quem anda até um bioma travado vê os slimes, mas não consegue lutar.
2. **Fim de jogo mais rápido que as âncoras** (nv100 em ~352 dias contra ~520). Ver sugestão na seção 0.
3. Os enfeites comprados aparecem só para o dono (o laboratório é compartilhado no servidor).
4. Os emojis dos ícones de elemento dependem da fonte do aparelho; em algum celular antigo podem aparecer como quadrado. Se acontecer, trocar por imagens enviadas no `Config/Elements.icon`.
5. Depois do `git pull`, reinicie o `rojo serve` (arquivos novos: `Seasonal`, `EventSlimes`, `SeasonalService`, `NatalPanel`, `SeasonalFx`, `TravelService`, `TravelPanel`, `Sprint`, `LevelHud`, `ElementIcon`, `PlayerLevel`, `TravelRules`).

## O que o Raphael precisa fazer manualmente

1. **Creator Hub → Passes:** criar o gamepass **"Passe de Natal"** (sugestão 149 Robux, descrição: "+50% de Flocos no evento de Natal e o Manto Natalino") e colocar o id em `Config/Monetization.luau` → `passe_natal.gamePassId`. Com id 0 ele só funciona no Studio pelo botão de simulação.
2. **Creator Hub → Badges:** criar a insígnia **"Natal na Vila Nevada"** e colocar o id em `Config/Badges.luau` → `natal_2026.badgeId`.
3. **Conferir as datas** em `Config/Seasonal.luau` (`startUtc`/`endUtc` em UTC; 15/12 00:00 UTC = 14/12 21:00 em Brasília). Para mudar o período, basta editar e publicar; o jogo liga e desliga sozinho.
4. Antes de publicar, confirme que `forceInStudio = false` (o teste `natal: datas UTC` falha se ficar `true`).
5. (Opcional) Ajustar os números do evento direto na config: teto diário de Flocos (400), preços da loja, custo de recuperar dia (30), presentes e missões.
6. (Opcional) Testar no celular de verdade: Vila Nevada à noite com várias luzes e a Nevasca ao mesmo tempo é o pior caso de desempenho.
