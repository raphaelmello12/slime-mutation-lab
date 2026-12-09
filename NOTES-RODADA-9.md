# Rodada 9: auditoria, terrenos de caça enormes e testes

Branch `feat/mvp-zona1`, sem push. Testes: `lune run tools/run_tests` → **191 ok**. `stylua` e `selene` (src + tools) limpos.

## Commits

| Commit | O quê |
|---|---|
| `54ffea9` | `AUDITORIA.md`: exploits, bugs, conformidade, loja Robux e sugestões de recursos (não implementadas) |
| `e1df604` | S1/S2: troca cancela se um slime mudar depois do aceite; drop com `Random` do servidor |
| `0be4878` | S3/S4/S7/S10/B1/B3: recibo atômico com ações pendentes, região restrita vira crédito direto, marca de pago não "lava", oferta única, fusão protege favorito/cadeado |
| `757d871` | B2/B4–B7/S5/S6/S8/S9/S15: migração numa cópia com pcall, `isFromFuture` antes do Reconcile, listeners em pcall, limitadores esquecem quem sai, rate limit no apelido, códigos só no servidor, Bolsa com lista limpa, `ReleaseSlime` protegido, apelido sem Unicode invisível |
| `5c365fe` | S16/B11/B13 + loja: selvagem travado antes de tudo, troca sem os cosméticos do dono, texto do código sobrevive ao redesenho, preço em Robux em todo produto, chances de captura nos pacotes de cargas |
| `cd596ad` | Parte A: biomas 2x+ maiores, gerente de selvagens por jogador (`WildDensity`), "⚔ Em luta com X", teste de carga |
| `a438eaa` | Sub-regiões com cenário próprio, cantos escondidos, barreira física por nível (`ZoneGuard`), ponto de viagem só destrava com o nível |
| `f48a3c3` | Teste de carga no Studio (`StudioDebug simulatePlayers / wildStats`) |
| `7c52127` | Mobile: botão "📋 Menu" acima do joystick; chocagem e anúncios escalam com a tela |
| `ddb56ae` | Testes puros da parte B (`round9b_tests`) |
| `798e17a` | XP de fim de jogo batendo as âncoras (pendência 7/8) |
| `f425f91`, `e40a6e7` | selene; status da AUDITORIA |

## 1. Auditoria (parte 0)

Tudo em `AUDITORIA.md`, com gravidade, arquivo:linha, o que acontece e como corrigir. Situação:

- **Corrigido (✅):** S1–S11, S15, S16, B1–B7, B11, B13. Também a conformidade (chances visíveis nos pacotes de cargas), a loja (preço em todo produto, ids falsos zerados) e o menu do mobile em cima do joystick.
- **Fica para depois (⏳), todos baixos:** S13 (evento acaba no meio da luta), S14 (troca: os dois saves não são atômicos; a impressão digital e a sessão travada cobrem o caso prático), B8, B9, B10, B12.
- **Precisa do Raphael (🙋):** S12 (captura com carga paga marca o slime como pago?), sorte comprada em região restrita, Pacote Inicial Direto para o Brasil, ids de produtos, validade do código `LANCAMENTO`.
- **Sugestões de recursos (seção 5):** só listadas, **nada implementado**.

## 2. Terrenos de caça enormes (parte A)

### Mapa (`shared/WorldLayout.luau`)
- Cada bioma tem **≥ 2x a área da rodada 7** (testado: 9–14x a rodada 6), crescendo para fora do hub.
- **Sub-regiões** com cenário próprio: bosque, rio, lago, ruínas, lava, caverna, cristais, fendas, clareira. Cada uma tem placa com o nome, por exemplo "Campo de Lava", "Galeria de Cristais", "Penhasco dos Ventos".
- **Segundo ponto de viagem** em cada bioma (`extraWaypoints`), mostrado como "Vulcão · Campo de Lava".
- Maior caminhada entre pontos importantes: ~20 s a partir do ponto de viagem mais perto (teste ≤ 60 s). O sprint da rodada 7 continua.
- **Chefes e treinadores** foram para as partes novas, então o jogador atravessa o bioma.
- **3 cantos escondidos por bioma:** nicho de pedra com brilho e 1 vaga cada, onde o super raro tem chance ×12 (`Hunting.hiddenSpot`).

### Densidade (`shared/WildDensity.luau`, `Config/Hunting.luau`)
- Bioma vazio: só os ociosos, espalhados pelas sub-regiões.
- Com jogadores: ociosos + 9 por jogador, até o teto do bioma (70–90).
- Soma do servidor ≤ **240** (30 jogadores). No aperto, cada jogador garante 5.
- Nasce perto do jogador com **menos** selvagens livres a até 60 studs.
- Respawn em **3 s**; o gerente roda a cada 1,5 s, com no máximo 12 nascimentos por bioma por rodada.
- Selvagem livre a mais de 120 studs de todo mundo some e renasce perto de alguém.

### Anti-disputa
- O selvagem é travado **antes** de qualquer coisa que ceda a thread.
- Quem chega depois recebe "Esse slime já está em luta com outro jogador".
- A placa de todo mundo mostra **"⚔ Em luta com {nome}"** e volta ao normal quando a luta termina.

### Barreira física (`server/Services/ZoneGuard.luau`, pendência da rodada 7)
- Parede translúcida em volta dos biomas da zona 2+, com placa "🔒 Bioma: nível N".
- Grupos de colisão: a parede só segura quem ainda não tem o nível.
- A cada 1 s o servidor confere a posição: quem está num bioma travado e fora de luta volta para fora da entrada com aviso.
- O ponto de viagem só destrava com o nível da zona.

### Teste de carga

`lune run tools/load_test_wilds` (900 s simulados, 30 jogadores, mesma lógica do servidor):

| Cenário | Lutas/h por jogador | Maior espera sem selvagem a 40 studs | Selvagens máx | Plano | Depois que todos saem |
|---|---|---|---|---|---|
| 30 na Clareira | 94,9 | 2,0 s (p95 1,5 s) | 128 | 0,23 ms | 48 (= ociosos) |
| 30 espalhados | 94,7 | 1,0 s | 240 | 0,15 ms | 48 |
| 15 na Caverna + 15 espalhados | 94,0 | 1,5 s | 228 | 0,11 ms | 48 |

**No Studio** (servidor real, `StudioDebug:Invoke("simulatePlayers", {count=30})` e `Invoke("wildStats")`):
- **30 espalhados:** 240 selvagens normais + 30 nas vagas secretas/escondidas = 270 modelos.
  - Cerca de 16.100 instâncias de selvagens, ~60 por selvagem.
  - Workspace com ~20.300 instâncias.
  - Rodada do gerente: 8,5 ms no pico de nascimento e 0,4 ms estável.
- **30 na Clareira:** 158 selvagens.
- **Depois de desligar:** volta a 78 selvagens e 8.833 instâncias (8.778 no início). Não há vazamento.
- **StreamingEnabled:**
  - Ligado, com raio mínimo 64 e alvo 320.
  - Biomas e barreiras são Nonatomic; os selvagens são Atomic.
  - A viagem pede `RequestStreamAroundAsync` antes de mover o personagem.

## 3. Testes adicionados

- **`tools/round9_tests.luau`** (21): impressão digital da troca e dupes, recibos (idempotente, entrega que falha, conversão restrita, Sorte do Servidor, oferta única), política e marca de pago, fusão protegida, códigos fora do shared, Bolsa, apelido Unicode, preço/odds na loja, densidade, `planBiome`, teste de carga de 30 jogadores, sub-regiões, cantos e caminhada ≤ 60 s, geometria do `sendBack`.
- **`tools/round9b_tests.luau`** (8):
  - captura (monotonia por HP/atordoado/pistola, teto, super raro, pity);
  - IV (0..100 inteiro, 100 perfeito raro, piso da carga);
  - dano físico/elemental (imune 0, mínimo 1, ataque/defesa/nível, super eficaz ~2x, STAB ~1,5x);
  - nível/XP (todas as faixas exatas até o nv100, teto, XP NaN);
  - pity dos ovos com o pior dado possível;
  - mutação: `0,2 + 0,16×★` de 0 a 5★, só 2–3 slimes, teto Mítico 10% e Lendário 30% em todas as combinações, 2 slimes = 60%;
  - migração idempotente e save do futuro intocado.
- Reroll, venda ao NPC, tabelas da mutação (2/3/5/8/10% e 6/9/15/24%), pity compartilhado, PolicyService e migração v5 já estavam no `round8_tests` e continuam passando.
- Simuladores rodados: `simulate_economy`, `simulate_eggs`, `simulate_xp` e `load_test_wilds` sem falha. Os números dos ovos e da economia ficaram iguais à rodada 8.

## 4. Playtest no Studio (via MCP)

O plugin do Rojo não conectou. Todo o código foi aplicado no Studio por patches com conferência de tamanho em bytes (todos os arquivos alterados bateram com o repositório).

- **Jogador novo:**
  - tutorial (chocou o primeiro slime, Água);
  - a trava do laboratório devolve quem sai antes de chocar;
  - a porta abre depois.
- **Clareira:** 11 selvagens a até 60 studs logo ao chegar. O Bosque Antigo aparece com árvores e troncos.
- **Barreira, sem nível:**
  - teleportar para dentro do Vulcão devolve para fora da entrada;
  - andar contra a parede para em x = −157 (parede em −158).
- **Barreira, nível 8:** atravessa a parede, descobre "Vulcão · Campo de Lava" ao chegar perto e vê o Campo de Lava e as Ruínas Calcinadas.
- **Luta:** a placa do selvagem virou "⚔ Em luta com Platypus_dev". A luta automática e o painel de captura funcionaram.
- **Mobile (Galaxy A06, 705×338):**
  - o menu ficava embaixo à esquerda, em cima do joystick; virou o botão "📋 Menu", com a grade abaixo do status;
  - o "☰" saía como quadrado na fonte e foi trocado por 📋;
  - a grade era desenhada por baixo do aviso do tutorial e agora fica por cima.
- **Console:** sem erros. O aviso `ContentId 203785492` vem do acessório do avatar de teste, não do jogo.
- **Não deu para fazer via MCP:**
  - os cliques simulados não chegam aos botões dentro do Device Simulator;
  - o evento de Natal só liga em 15/12 (não forcei as datas).

  Ovos, mochila, mutação e loja foram jogados pela UI na rodada 8 e agora têm testes puros. Repetir à mão (ver seção 6).

## 5. Pendências das rodadas 7 e 8

| Pendência | Situação |
|---|---|
| Zonas sem parede física (7) | ✅ `ZoneGuard` |
| Fim de jogo mais rápido que as âncoras (7) | ✅ A revanche dos treinadores das zonas 5/6 era a causa (1.160 e 3.760 por dia). Agora: revanche 600/900 e multiplicador de zona em tabela `{1; 1,35; 1,7; 2,05; 2,2; 2,3}` (zonas 1–4 iguais). 3 h/dia: nv20 dia 6,8 (alvo 7) · nv60 89 (96) · nv80 223 (240) · nv100 490 (520) |
| Menu do mobile no joystick | ✅ |
| Enfeites do laboratório só para o dono (7) | ⏳ O laboratório é compartilhado; mostrar para todos pede um laboratório por jogador ou vitrine pública. Precisa de decisão de design |
| Emojis dos ícones de elemento (7) | 🙋 Trocar por imagens enviadas em `Config/Elements.icon` se aparecerem como quadrado em celular antigo |
| Showcase sem o cartão novo (8) | ⏳ Cosmético, baixo |
| Item sazonal comprado fora do evento (8) | Mantido de propósito: quem pagou recebe (recusar seria pior). A UI e o servidor só oferecem dentro da janela |
| Economia de fim de jogo (frascos) (8) | 🙋 Proposta da rodada 8 (0.9) ainda espera decisão |
| Só 3 chefes (8) | 🙋 Os pontos novos dos biomas comportam mais chefes (Geleira e Planalto não têm). Precisa de encontros novos (design) |

## 6. O que o Raphael precisa fazer

1. **Ids:** 22 dev products (`Config/DevProducts.luau`), 6 passes (`Config/Monetization.luau`), 52 cosméticos (`Config/CosmeticProductIds.luau`) e o `groupId`.
2. **Códigos promocionais:** ficam em `src/server/CodesList.luau`, só no servidor. `LANCAMENTO` vence em 01/01/2027 e `MUTACAO` em 01/02/2027.
3. **Decidir:**
   - S12 (carga paga marca o slime?);
   - sorte comprada em região restrita;
   - Pacote Inicial Direto;
   - frascos de fim de jogo;
   - chefes novos;
   - as sugestões da seção 5 da AUDITORIA.
4. **Num celular de verdade:** tocar no "📋 Menu", abrir Loja/Ovos/Mochila e conferir se nada cobre o joystick e o botão Correr.
5. **Em 15/12:** abrir o painel de Natal no Studio.
6. **Rodar à mão uma vez:** abrir ovos, mutação com 2 e 3 slimes e uma compra simulada.
7. **Depois do `git pull`:** reiniciar o `rojo serve` e reconectar o plugin. Arquivos novos: `shared/WildDensity`, `server/Services/ZoneGuard`, `server/CodesList`, `tools/load_test_wilds`, `tools/round9_tests`, `tools/round9b_tests`.

## Ferramentas

- `lune run tools/run_tests`: 191 testes.
- `lune run tools/load_test_wilds [segundos] [semente]`: densidade com 30 jogadores.
- No Studio (Play, barra de comando do servidor):
  - `game.ServerStorage.StudioDebug:Invoke("simulatePlayers", {count = 30, mode = "espalhados" | "clareira"})`; `count = 0` desliga;
  - `...:Invoke("wildStats")`.
