# Rodada 8: ovos por tier, chocagem, armazém, venda, mutação nova, reroll, conformidade e catálogo de cosméticos

Branch `feat/mvp-zona1`. Commits pequenos, nenhum push. A rodada foi interrompida pelo limite de uso em `9cd2480`. Esta continuação revisou e commitou os serviços que estavam parciais, fez a UI, o catálogo de cosméticos, as simulações e o teste no Studio.

| Commit | O quê |
|---|---|
| `92d28c4` | Módulo de raridade genérico; Lendário e Mítico para todo elemento |
| `9cd2480` | Regras puras: ovos por tier, pity compartilhado, ovo diário de chefe, mutação 2–3 consumidos, reroll, venda, bolsa, conformidade, regra de ouro, migração v5 |
| `90d073f` | Servidor da mutação nova |
| `a57d1ad` | Conformidade no servidor: PolicyGate, PurchaseGate, recibos de reroll/slime direto, troca bloqueada pela política |
| `b0fe480` | EggService (abrir 1/3/8, drops), anúncios, "sempre pular" salvo |
| `7587b40` | Bolsa, Comprador (venda), Estação de Reroll e as peças no laboratório |
| `cd8b76b` | Ligação: remotes, init, snapshot (o snapshot ainda chamava a API velha da incubadora e quebraria no Play) |
| `dd90221` | Cliente: animação de chocagem, painel de ovos, Armazém, Comprador, Reroll, mutação, anúncios, loja com política |
| `d38548a` … `10d143e` | Catálogo de cosméticos completo (8 commits, ver seção 3) |
| `eb88b63` | Simulações de economia e de ovos; ritmo de estrelas com ovos por tier; 5★ vira marco caro |
| `8173d66` | Preço em Robux escrito "N Robux" (no Brasil, "R$" é lido como reais) |

---

## 1. Parte 0: ovos e chocagem

### 0.1 Tiers de ovo (`Config/EggTiers.luau`, regras em `shared/EggRules.luau`)
| Tier | Fonte | Pool | Chances |
|---|---|---|---|
| Ovo Básico | 3% por selvagem derrotado | bioma onde caiu | Comum 70% · Incomum 23% · Raro 5,5% · Épico 1,4% · Lendário 0,1% |
| Ovo de Bioma | 0,6%–1,2% nos biomas 3–6 | bioma | melhores conforme a zona |
| Ovo de Chefe | **garantido 1x/dia por chefe** (dia UTC, servidor confere) | global | Comum 40 · Incomum 32 · Raro 17 · Épico 9,9 · **Lendário 1% · Mítico 0,1%** |
| Ovo Premium | Robux (`ovo_premium_1/3/10`) | **o mesmo do Chefe** | **as mesmas do Chefe**, piso de IV +8 |

- Pity no contador **compartilhado** Chefe + Premium: Épico+ em 10, Lendário+ em 60, Mítico em 400 (salvo em `eggPity`).
- Inventário de ovos grátis: 20 espaços, +10 por expansão com moedas até 100. Premium não ocupa espaço.
- IV aleatório igual à captura; o Premium tem piso um pouco maior.

**Dias até o 1º Lendário e o 1º Mítico** (`lune run tools/simulate_eggs`, 1.000 rodadas, mediana / p90):

| Perfil | 1º Lendário+ | 1º Mítico | Ovos até L / M |
|---|---|---|---|
| Grátis, 1 chefe/dia | 45 / 60 d | 300 / 400 d | 45 / 300 |
| Grátis, 6 chefes/dia | 8 / 10 d | 52 / 67 d | 43 / 312 |
| Pagante, 1 chefe/dia + 3 premium/semana | 33 / 42 d | 213 / 280 d | 46 / 304 |
| Pagante, 1 chefe/dia + 10 premium/semana | 20 / 25 d | 124 / 165 d | 47 / 301 |
| Pagante, 6 chefes/dia + 10 premium/semana | 6 / 9 d | 40 / 54 d | 44 / 295 |

O grátis e o pago precisam do mesmo número de ovos (~45 para Lendário, ~300 para Mítico). Pagar só encurta os dias. Hoje o mapa tem **3 chefes fixos** (mais o do Natal enquanto o evento estiver ligado). A linha "6 chefes/dia" mostra o ritmo quando houver 6.

**Regra de ouro:** o pool do Premium é igual ao do Ovo de Chefe. O teste `rodada 8: regra de ouro` compara todos os pools pagos com os grátis, e o `FreePaths` cobre também os cosméticos e os trajes. Mudanças feitas nas rodadas 6 e 7 para respeitar a regra:
- Todo item Robux antigo ganhou preço em moedas.
- A faixa VIP pode ser comprada com moedas.
- O Manto do Passe de Natal está na loja de Flocos por 600.
- Continuam só pagas as conveniências de gamepass (x2, slot extra, tag VIP).

### 0.2 / 0.7 Animação de chocagem (`client/HatchFx.luau`)
- Sequência: a tela escurece, o ovo balança e racha aos poucos com tremor crescente, vem um clarão e o slime aparece girando (ViewportFrame) com nome, ícone(s) de elemento, raridade, IV, aura e "NOVO!".
- Cada raridade tem duração, partículas, raios e cor próprios (`Config/RarityStyle.hatch`). Mítico ganha tela arco-íris, estrelas, 18 raios, explosão e música própria.
- Abrir x1, x3 ou x8. Com mais de um ovo, os resultados aparecem numa grade, um por um, e o fundo segue a melhor raridade.
- "Pular" a qualquer momento, "Auto" (abre até acabar) e "Sempre pular" (salvo em `settings.skipHatch`).
- Todo o sorteio acontece no servidor antes da animação, então pular não muda nada.
- Os sons estão em `Config/Audio.effects` (`racha`, `choca*`, `musica_mitico`, `anuncio`) com id **0** = silêncio.

### 0.3 Anúncio
- Raro ou melhor (captura, chocagem ou mutação): mensagem de sistema no chat de todos.
- Lendário e Mítico: também um banner grande no topo e som.
- Limiares em `RarityStyle.announce`. O anúncio de chocagem sai 3 s depois, para não estragar a surpresa da própria animação.

### 0.4 Armazém (`client/StoragePanel.luau`, botão "Armazém" no menu)
- Grade de cartões com gradiente diagonal por raridade (`client/RarityCard.luau`, que usa o módulo genérico), modelo 3D, estrelas e marcas ★/🔒/⚔.
- Busca; filtros de raridade e elemento; ordenação por raridade, estrelas, IV ou elemento; páginas de 24.
- "Equipar Melhores" (verde) respeita a trava de nível do jogador.
- "Modo Excluir" (vermelho): seleção múltipla com confirmação. Nunca exclui favoritos, cadeados nem acompanhantes.
- Contadores de acompanhantes x/N e armazém x/N.
- O painel de ovos usa o mesmo cartão.

### 0.5 Raridade genérica
`shared/RarityStyle` + `Config/RarityStyle` atendem slimes, ovos, cosméticos (o Ateliê usa) e itens futuros.

### 0.6 Conformidade Roblox/Brasil
- `PolicyGate` chama `GetPolicyInfoForPlayerAsync` por jogador e, se a consulta falhar, trata como restrito.
- Com `ArePaidRandomItemsRestricted`, somem o Ovo Premium e os pacotes de cargas, e aparece "Slime Épico à Escolha" (compra **direta**, 249 Robux, IV fixo 50, só espécies que também saem de graça no Ovo de Chefe).
- O servidor recusa a compra mesmo que o cliente insista (`RequestPurchase` → `PurchaseGate`).
- Com `IsPaidItemTradingAllowed = false`, um slime de Ovo Premium (`paidRandom`) não entra em troca se a política de qualquer um dos dois proibir.
- Nenhum produto dá moedas (`Policy.sellsCoinsForRobux = false`, testado).
- A tela "Chances" mostra todas as chances por slime (somam 100%, conferido no Play), por raridade, aura, pity e a sorte atual.
- **Teste:** o Player Emulator não dá para dirigir pelo MCP. Usei o atributo `ForcarPoliticaRestrita = true` no Workspace (só Studio): Premium e cargas somem, a compra direta aparece com 9 opções e a compra do Premium é recusada ("não disponível na sua região"). **Falta o Raphael repetir com o Player Emulator em região Brasil.**
- **Questionário de maturidade (Creator Hub → Experiência → Questionário):** marcar **"Itens aleatórios pagos: Sim"** (Ovo Premium; pacotes de cargas). Não há apostas nem moeda comprável. Na descrição/FAQ, dizer que as chances aparecem no botão "Chances" antes da compra.

### 0.8 Comprador (`SellService`, `client/SellPanel.luau`, NPC no laboratório)
- Preço = base da raridade × 2^estrelas × IV (0,8–1,2) × aura × mutante.
- Venda por filtro (até raridade X, até N★, IV < %, sem aura) ou escolhendo cartões.
- Confirmação sempre. Segunda confirmação para Épico+, aura, IV alto ou o **último exemplar** de uma espécie.
- Nunca vende favoritos, cadeados, acompanhantes nem slimes na trava de 24 h (recém-chocados, capturados, trocados ou rerrolados).
- **Anti-arbitragem:** base Comum 90 contra ~250 de custo para capturar (36%), Épico 480 contra ~1.333. O teste compara com o custo esperado.

### 0.9 Economia (`lune run tools/simulate_economy [rodadas] [dias] [1h|3h]`)
30 dias, mediana de 8 rodadas. Estratégia gananciosa: funde tudo que dá, expõe os melhores, faz mutação com as sobras, treina IV e gasta o excedente em cosméticos.

| | 1 h/dia | 3 h/dia |
|---|---|---|
| Derrotas | 58.807 | 178.315 |
| Frascos (online + offline) | 382.665 | 1.684.453 |
| Missões | 41.785 | 41.785 |
| Chefes | 1.890 | 5.820 |
| Venda | 3.469 | 20.140 |
| **Entrou** | **488.617** | **1.930.515** |
| Cargas | 35.315 | 106.235 |
| Fusão | 336.625 | 789.250 |
| Mutação | 46.450 | 65.362 |
| Expansões | 20.485 | 162.845 |
| Treino de IV | 8.437 | 39.337 |
| Cosméticos | 33.125 | 666.250 |
| **Gasto** | **98%** | **95%** |

O saldo diário fica entre ~150 e ~1.200: a moeda nunca sobra e nunca falta para cargas.

**Atenção (proposta, não aplicada):** no fim do mês os frascos dominam a renda do jogador de 3 h, porque com Lendários e Míticos de Ovo de Chefe na prateleira Mítico rende 360/min. Em 150 dias a simulação só fecha porque compra "cosméticos" sem limite, e o catálogo tem ~240 itens. Sugestão para a próxima rodada: baixar `Flasks.perMinute` de Lendário/Mítico (ex.: 60 e 180) ou criar gastos de fim de jogo (reroll já é caro, 60k → 120k → ...). Não mexi sem a decisão do Raphael porque muda o ritmo da rodada 5.

**Fusão (mudou):** custo = base × estrela de destino × **marco do 5★ (×3)**.

| Raridade | 0→1 | 4→5 | Total 0★→5★ (32 cópias) |
|---|---|---|---|
| Comum | 1.000 | 15.000 | 67.000 |
| Épico | 4.000 | 60.000 | 268.000 |
| Mítico | 12.000 | 180.000 | 804.000 |

Nova faixa Robux "Fusão XXG" (até 200.000).

Ritmo das estrelas (`simulate_stars`, agora com os ovos por tier como fonte extra; a mutação nova consome cópias e não conta como fonte): **5★ Comum em 7 dias a 1 h/dia**, dentro da meta de 1–2 semanas. 5★ Incomum em 11 d.

### 0.10 Laboratório de Mutação
- Entrada de 2 ou 3 slimes, **todos consumidos**. A UI avisa em vermelho e pede uma segunda confirmação para Épico+, aura ou IV ≥ 70. Favoritos e cadeados não entram.
- Resultado sorteado na hora de começar. Nunca sai pior que a menor raridade usada.
- Chances da tabela do Raphael (`Config/Breeding.apexChances`, testado): 3× Comum 5★ → Mítico 2% / Lendário 6% · Incomum 3/9 · Raro 5/15 · Épico 8/24 · Lendário 10% de Mítico (teto).
- Estrelas: ×(0,2 + 0,16·★). IV/aura até +15% relativo. 2 slimes = 60%. Tetos: Mítico 10%, Lendário 30%.
- Custo e timer pela maior raridade: Comum 600 / 20 min … Lendário 25.000 / 24 h · Mítico 50.000 / 48 h. O resultado não volta ao laboratório por 2–72 h.
- As chances completas (raridade e espécie, somando 100%) aparecem antes de confirmar. Pular o timer (Robux) não muda o resultado.
- **1º Mítico pela mutação, jogador de 3 h/dia:** dia **~66** (mediana, `simulate_economy 4 150 3h`, 355 mutações em 150 dias). Pelo Ovo de Chefe sai antes, ~dia 27, com 3 chefes/dia.

### 0.11 Reroll de elemento (Estação de Reroll no laboratório)
- Lendário e Mítico (Épico desligado em `Config/Reroll.rarities`).
- Vira a espécie equivalente do novo elemento e mantém estrelas, IV, aura e apelido.
- Aleatório com moedas: uniforme entre os outros elementos (nunca o atual). 60.000 (Lendário) / 150.000 (Mítico), dobra a cada uso no mesmo slime e zera na segunda-feira (UTC).
- Garantido com Robux (`reroll_escolher`, 199): escolhe o elemento, compra direta, liberada em todas as regiões.
- Depois do reroll: trava de troca de 24 h e registro em `rerollLog`.

---

## 2. Teste no Studio (MCP)

- O Rojo foi religado (`rojo serve`; o plugin reconectou sozinho) e o Play foi feito com o place sincronizado.
- **Output:** "Servidor pronto", migração v5 aplicada, nenhum erro do jogo. Só os avisos conhecidos: ProfileStore Mock e `rbxassetid://203785492`.
- Testado pelos remotes do cliente:
  - Abrir 8 Premium: grade com retratos girando, raridade, IV e NOVO; 32 aberturas extras conferidas.
  - Compra simulada de 10 ovos.
  - Abrir 3 Ovos de Chefe.
  - Favoritar, Equipar Melhores, venda recusada de favorito, venda de 1 slime (2.784 moedas).
  - Reroll aleatório: Ancestrálio virou Escaravelhão, mantendo estrelas.
  - Mutação: a 1ª tentativa sem confirmação foi recusada ("valiosos serão CONSUMIDOS"); depois começou (−25.000, 3 consumidos, 24 h), pronta pelo StudioDebug, coletada (mutante Vaporelo) e anunciada no chat.
  - Política restrita.
  - Telas vistas: Armazém, Ovos e Ateliê (Loja do Dia, provador no slime).
- Achado e corrigido: o snapshot usava `Breeding.odds` (que não existe mais) e quebraria no primeiro push. Também os preços "R$".
- `stylua`, `selene` (0/0) e **162 testes** limpos.

---

## 3. Catálogo de cosméticos (Ateliê 2.0)

- **155 acessórios de slime** em 6 slots (cabeça, rosto, costas, corpo/padrão, rastro, efeito de partícula). São 20 temas + "clássico", com 6 a 10 itens por tema. Cada item tem âncoras por silhueta nas **18 silhuetas** (escala automática, testado).
- **88 itens de personagem:** jalecos, macacões, mochilas de captura, chapéus, óculos, luvas e **skins da Pistola de Vácuo** por tema. Ficam por cima do avatar, com botão para esconder, e aparecem para todos (atributo `Traje` / `SkinPistola`).
- **Eventos com janela anual (UTC):** Natal e Ano Novo ligados. Carnaval, Páscoa, Namorados, Festa Junina e Halloween preparados e desligados (`CosmeticCatalog.Events`). No Studio: `ForcarEventoCosmetico`.
- **Loja:**
  - Loja do Dia com 8 itens, reset UTC, contador e 20% de desconto.
  - Destaques.
  - 20 pacotes por tema com 25% de desconto.
  - Provador no slime, no personagem e na pistola.
  - Guarda-roupa com filtros por tema e slot.
  - Conjuntos favoritos salvos.
- Robux via dev products com `ProcessReceipt` idempotente (fluxo `Receipts` já existente). Todo item também tem preço em moedas. Nenhum item dá status.
- Lista completa (id, nome, tema, slot, raridade, preço) em **`docs/catalogo-cosmeticos.md`**, gerada por `lune run tools/gen_cosmetic_catalog`. Chaves EN em `LocaleCosmetics.luau` e `localization/slime_lab.csv`.

---

## 4. Pendências

- Player Emulator em região Brasil (feito só com o atributo forçado).
- Sons e música: ids 0 em `Config/Audio` (escolher na Creator Store, com licença para Roblox).
- A prateleira 3D (Showcase) ainda não usa o cartão novo; o painel de ovos e o Armazém usam.
- Item sazonal comprado fora do evento: se alguém abrir o prompt do produto por fora da UI, o recibo ainda entrega (o jogador pagou). A UI e o servidor só oferecem dentro da janela.
- Provador de personagem precisa do personagem carregado; o da pistola precisa da ferramenta na mochila.
- Economia de fim de jogo (frascos de Lendário/Mítico): ver a proposta em 0.9.
- Só 3 chefes fixos: com 1 chefe/dia, o 1º Mítico grátis leva ~300 dias. Mais chefes, ou mais ovos de chefe por dia, aceleram sem pagar.

---

## 5. O que o Raphael precisa fazer

1. **Creator Hub → Monetização → Developer Products:** criar os produtos e colar o id:
   - Em `Config/DevProducts.luau`: `ovo_premium_1` (49), `ovo_premium_3` (129), `ovo_premium_10` (399), `reroll_escolher` (199), `slime_escolhido_epico` (249), `fusao_robux_xxg` (399).
   - Em `Config/CosmeticProductIds.luau`: os 52 de cosméticos (32 itens Lendário/Mítico a 149/299 e 20 pacotes por tema). Lista com nomes e preços em `docs/catalogo-cosmeticos.md`, seção "Produtos de desenvolvedor para criar".
   - Com id 0 o botão avisa e não abre a compra; no Studio, "Simular".
2. **Questionário de maturidade:** "Itens aleatórios pagos: Sim" (ver 0.6).
3. Testar com o **Player Emulator** (região Brasil e uma região sem restrição).
4. Escolher os sons (`Config/Audio.effects`: `racha`, `choca`, `choca_raro`, `choca_epico`, `choca_lendario`, `choca_mitico`, `musica_mitico`, `anuncio`).
5. Decidir a proposta da economia de fim de jogo (0.9).
6. Depois do `git pull`, reiniciar o `rojo serve`. Arquivos novos: `HatchFx`, `RarityCard`, `StoragePanel`, `SellPanel`, `RerollPanel`, `AnnounceUi`, `OutfitVisual`, os serviços `Egg/Bag/Sell/Reroll/Purchase/Policy/Announce/CosmeticShop`, `LabProps`, `Fighters`, `CosmeticShop`, `GunSkin`, `CosmeticAnchors`, `Catalog*`.

## Ferramentas e testes

- `lune run tools/run_tests`: 162 testes. Da rodada 8: `round8_tests` (12) e `round8_cosmetics_tests` (15).
- `lune run tools/simulate_eggs [rodadas]`: dias até Lendário/Mítico, grátis contra pago.
- `lune run tools/simulate_economy [rodadas] [dias] [1h|3h]`: fontes, gastos, saldo diário e mutação.
- `lune run tools/simulate_stars [rodadas]`: ritmo das estrelas (com ovos por tier).
- `lune run tools/gen_cosmetic_catalog`: regenera `docs/catalogo-cosmeticos.md`.
