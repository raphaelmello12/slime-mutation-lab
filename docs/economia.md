# Economia de moedas (rodada 15; base das rodadas 10 e 13)

Tudo o que entra e sai de moedas no jogo, quanto rende por hora em cada fase e o que mudou na rodada 10.
Simulação: `lune run tools/simulate_economy [rodadas] [dias] [perfil] [antes|r12|depois]`. Saídas completas da rodada 13 em `docs/sim/economia-r13.md` (depois) e `docs/sim/economia-r12.md` (mesmo modelo, números da rodada 12).

**O que mudou na rodada 15** está na seção 9 (frascos dos raros 55/140 → 35/85, captura do raro na meta para todo perfil). **O que mudou na rodada 13** está na seção 7 (moedas pelo nível do selvagem e da zona, mercado de cargas, venda por nível, AFK menor).

## 1. Fontes (de onde vêm as moedas)

| Fonte | Onde no código | Quando | Bônus de moedas? |
|---|---|---|---|
| Frascos da prateleira (online) | `IncomeService`, `shared/Income` | A cada segundo, só os slimes expostos | Sim (passes, amigos, Premium). Com a farm ligada, só 25% |
| Frascos offline (Coletar) | `DataService.applyOffline`, `LabService.collectFlasks` | Ao voltar: 10% da renda por até 8 h | Só os passes |
| Vitória contra selvagem (rodada 13) | `BattleService` (`vitoria_selvagem`), `shared/CoinRewards` | Toda vitória: 12 × (1 + 0,1 × (nível do selvagem − 1)) | Sim |
| Drop de moedas do selvagem | `BattleService` (`drop_luta`) | ~71% das vitórias: +50% da vitória (rodada 13; antes valor fixo por bioma) | Sim |
| Derrota contra selvagem (rodada 13) | `BattleService` (`derrota_selvagem`) | O time caiu: 25% da vitória. Fugir não paga | Sim |
| Loot de chefe | `BattleService` | Vitória contra chefe (zonas 2–4); rodada 13: × (1 + 0,75 × (zona − 1)) | Sim |
| Estação de Farm (AFK) | `FarmService`, `shared/AfkFarm` | Por minuto, parado perto da estação (até 8 h/dia) | Sim |
| Missões diárias e semanais | `RewardService` | Resgate | Não |
| Login em sequência | `RewardService` | 1x por dia | Não |
| Treinadores (1ª vitória e revanche diária) | `TrainerService` | Vitória | Não |
| Slimedex (marcos) | `RewardService` | Resgate | Não |
| Códigos promocionais | `RewardService` + `server/CodesList` | 1x por código | Não |
| Bônus do grupo | `RewardService` | 1x (desligado até ter `groupId`) | Não |
| Venda ao Comprador | `SellService`, `shared/SellRules` | Vender slimes; rodada 13: × nível do jogador (+1%/nv, teto ×1,5) | Não |
| Cosmético repetido do drop | `BattleService` | 50 moedas | Não |
| Troca entre jogadores | `TradeService` | Só transfere (com taxa) | — |

**Não existe venda de moedas por Robux** (`Config/Policy.sellsCoinsForRobux = false`).

## 2. Sumidouros (para onde as moedas vão)

| Sumidouro | Onde | Tipo | Observação |
|---|---|---|---|
| Cargas Básica/Boa (rodada 13) | `BattleService.buyCharge`, `shared/ChargeShop` | Repetível | Básica 15 (x10 135, x50 600 = 12 cada); Boa 40 (x10 360, x50 1.600). Antes 20 / 90, só de 1 em 1 |
| **Cargas Super/Mestra por moedas** (novo) | idem | Repetível | 2.500 (nv 12) / 15.000 (nv 25). Também caem de chefes e vêm em pacotes Robux |
| Fusão de estrelas | `FusionService` | Repetível | Custo sobe com raridade e estrela |
| Mutação | `BreedingService` | Repetível | Custo por raridade do resultado |
| Treino de IV | `TrainingService` | Repetível | |
| Reroll de elemento | `RerollService` | Repetível, crescente | 60 mil (Lendário) / 150 mil (Mítico), dobra a cada uso na semana |
| Reroll de missão | `RewardService` | Repetível | |
| Ovos por moedas | `HatchService` | Repetível | |
| Prateleira, Pistola, espaço de ovos | `LabService`, `EggService` | Finito | Prateleira até 100 mil no último slot |
| **Melhorias do laboratório** (novo) | `UpgradeService`, `Config/LabUpgrades` | Longo, crescente | Destilador (40 níveis), Incubadora Rápida (10), Farm Turbo (10), Armazém (10) |
| **Tônico de Sorte** (novo) | idem | Consumível | +0,5 de sorte por 10 min; preço sobe com o nível (600 → 95 mil no nv 100) |
| Cosméticos da loja de moedas | `CosmeticShopService`, `CosmeticService` | Finito | Catálogo inteiro custa 2,9 milhões |
| Taxa da troca | `TradeService` | Repetível | Sai das moedas trocadas |

## 3. Bônus de moedas e teto combinado

`shared/CoinBonus` e `Config/Engagement.coinBonus`:

- **multiplicador** = passes (Moedas x2, VIP +10%) × (1 + bônus sociais);
- **bônus sociais:** +10% por amigo no servidor (até 3) e +10% Premium. Teto de +40%;
- o total nunca passa de **x3** (`totalCap`). O máximo possível (x2 × 1,1 × 1,4 = 3,08) é cortado em x3;
- a coleta offline dos frascos só leva os passes.

**Sorte:** passe x2, poção, Sorte do Servidor, grupo e Tônico juntos têm teto de **x8** (`Config/LabUpgrades.luckCap`).

## 4. Mudanças da rodada 10

| O quê | Antes | Agora | Por quê |
|---|---|---|---|
| Frasco Lendário / Mítico | 90 / 360 por min | 55 / 140 | Com a prateleira cheia de Míticos 5★ a renda passava de 900 mil/h. No fim do jogo o único gasto que absorvia isso era reroll (99% do gasto) |
| Frascos com a farm ligada | 100% | 25% | Parado rendia o mesmo que caçar, porque os frascos são a maior fonte |
| Super / Mestra | Só Robux, chefe e login | Também por moedas | Gasto útil e regra de ouro mais clara |
| Melhorias do laboratório | — | 4 melhorias com custo crescente | Gasto longo e útil em todas as fases |
| Tônico de Sorte | — | Consumível de moedas | Gasto repetível que acompanha o nível |
| Bônus de moedas | Passes | Passes × amigos/Premium, teto x3 | Itens 1 e 3 da parte 0 |
| Farm AFK | — | `(2 + 0,2 × nível) × degrau` moedas/min (degraus x1 / x1,25 / x1,5 / x2 aos 0/15/30/60 min) | Item 5b |

## 5. Simulação (mediana de 6 rodadas, até 520 dias)

Premissas:
- o nível vem das horas ativas (mesma curva do `simulate_xp`): nv20 ≈ 20 h, nv50 ≈ 150 h, nv100 ≈ 1.470 h;
- o jogador caça na zona mais alta liberada e guarda 20% do que ganhou no dia anterior (mínimo de 200 × nível);
- gasta o resto no que é útil: fusão, mutação, expansões, melhorias, treino, Tônico, Super nos alvos Épicos+, reroll e cosméticos.

Como ler:
- **Moedas/h ativo** inclui as recompensas diárias (missões, login, treinadores) divididas pelas horas jogadas. Por isso o casual de 1 h tem número por hora maior;
- **Saldo em dias de renda** = saldo no fim da fase ÷ renda média por dia. Perto de 1 é saudável; 30+ é saldo parado.

### Antes (rodada 9, mesmo modelo)

| Perfil | Fase | Moedas/h ativo | % gasto | Saldo no fim | Saldo em dias de renda |
|---|---|---|---|---|---|
| casual 1 h | nv 1-20 | 6.688 | 95% | 4.740 | 0,6 |
| | nv 20-50 | 69.499 | 97% | 305.846 | 2,2 |
| | nv 50-72 | 139.593 | 100% | 676.196 | 2,6 |
| 3 h | nv 1-20 | 3.609 | 95% | 4.211 | 0,4 |
| | nv 20-50 | 38.511 | 96% | 213.287 | 1,6 |
| | nv 50-100 | 191.774 | 99% | 1.736.452 | 2,4 |
| pagante 3 h (x2, VIP) | nv 1-20 | 13.562 | 88% | 54.208 | 0,8 |
| | nv 20-50 | 108.747 | 95% | 505.730 | 1,3 |
| | nv 50-100 | 436.587 | **76%** | **162.741.255** | **98,4** |

No fim do jogo, antes, o gasto do 3 h era 334 mi em reroll e só 14 mi em todo o resto. O pagante acumulava 163 mi parados (98 dias de renda), mesmo fazendo 6 rerolls dobrados por semana.

### Depois (rodada 10)

| Perfil | Fase | Dias | Moedas/h ativo | Moedas/h AFK | % gasto | Saldo no fim | Saldo em dias de renda |
|---|---|---|---|---|---|---|---|
| casual 1 h | nv 1-20 | 21 | 6.688 | — | 97% | 4.740 | 0,5 |
| | nv 20-50 | 129 | 42.610 | — | 99% | 82.301 | 1,1 |
| | nv 50-72 | 370 | 84.053 | — | 100% | 151.643 | 1,1 |
| 3 h | nv 1-20 | 7 | 3.609 | — | 95% | 4.211 | 0,4 |
| | nv 20-50 | 43 | 24.492 | — | 98% | 115.870 | 0,8 |
| | nv 50-100 | 470 | 106.754 | — | 100% | 356.778 | 0,9 |
| AFK (1 h + 8 h farm) | nv 1-20 | 21 | 9.986 | **2.862** | 94% | 42.979 | 1,2 |
| | nv 20-50 | 129 | 39.601 | **13.669** | 99% | 183.187 | 1,0 |
| | nv 50-72 | 370 | 93.873 | **33.349** | 100% | 396.103 | 0,9 |
| pagante 3 h (x2, VIP, 1 amigo, Premium) | nv 1-20 | 7 | 14.646 | — | 95% | 16.795 | 0,3 |
| | nv 20-50 | 43 | 84.656 | — | 98% | 248.471 | 0,6 |
| | nv 50-100 | 470 | 277.717 | — | 100% | 753.460 | 0,7 |

Marcos de nível (iguais antes e depois): 3 h → nv20 no dia 7, nv50 no dia 50, nv100 no dia 490. 1 h → nv20 no dia 21, nv50 no dia 150.

**Gasto no fim do jogo (3 h, nv 50-100), depois:**
- Tônico: 169 mi
- fusão: 12 mi
- reroll: 5 mi
- mutação: 3,3 mi
- melhorias: 1,7 mi
- cargas: 1,7 mi

### Conclusões

1. **AFK rende bem menos que jogar.** A hora parada na farm vale ~30–35% da hora caçando (2,9 mil contra 10 mil no começo; 33 mil contra 94 mil no fim). Ainda assim vale mais que deslogar, que rende 10% dos frascos.
2. **Nenhum perfil acumula.** O saldo fica em ~1 dia de renda em todas as fases. Antes, o pagante chegava a 98 dias.
3. **Sempre há algo útil para comprar:**
   - começo: cargas, fusão e expansões;
   - meio: melhorias, Tônico e cosméticos;
   - fim: Tônico, fusão de Míticos, Super/Mestra e reroll.
4. **"% gasto" fica em 95–100%** porque o jogador simulado é guloso: só guarda 20% do dia anterior. O alvo de 70–90% é sobre o gasto de cada dia e só depende da reserva que a pessoa escolhe guardar. O que importa para a economia é o saldo parado, e ele ficou perto de 1 dia de renda.
5. **Ritmo de nível intacto.** O nível não depende de moedas. A renda do meio do jogo caiu ~35% para o 3 h (38 mil → 24 mil/h), porque os Lendários renderam menos; as melhorias compensam parte disso.

## 6. Onde mexer (tudo em Config)

- `Config/Flasks` — renda dos frascos por raridade;
- `Config/Engagement` — amigos, Premium, tetos de moedas, farm AFK (taxa, degraus, teto diário, fator dos frascos);
- `Config/LabUpgrades` — melhorias (efeito, níveis, custo, crescimento, nível de jogador), Tônico e teto da sorte;
- `Config/Charges.softCost` — preço de 1 carga por moedas;
- `Config/Economy` (rodada 13) — nível do selvagem, moedas de vitória/derrota/chefe, venda por nível, pacotes x10/x50 e cargas grátis.

## 7. Rodada 13: economia por nível e mercado de cargas

### O que mudou

| O quê | Antes (rodada 12) | Agora | Onde |
|---|---|---|---|
| Moedas por vitória contra selvagem | Só o drop (~71% das vitórias): Clareira 15, Vulcão/Pântano 25, Caverna/Geleira 40, Planalto 60, igual para toda raridade | **Toda vitória** paga 12 × (1 + 0,1 × (nível do selvagem − 1)); o drop de moedas vira bônus de +50% | `Config/Economy.wild` |
| Nível do selvagem | Não existia | Nível de entrada da zona + raridade (Comum +0, Incomum +1, Raro +3, Épico +5, Lendário +8, Mítico +12). Clareira Comum = nv 1 (12 moedas); Vulcão Comum nv 8 (20); Planalto Comum nv 60 (83); Mítico do Planalto nv 72 (97). Aparece na luta ("Nv 15") | `Config/Economy.wildLevel` |
| Derrota contra selvagem | 0 | 25% da vitória (fugir continua 0) | idem |
| Chefe | Valor fixo | × (1 + 0,75 × (zona − 1)) | `Config/Economy.boss` |
| Treinadores | Já escalavam por zona (1ª vitória 800 → 10.000; revanche 150 → 1.200) | Sem mudança | `Config/Trainers` |
| Venda ao Comprador | Raridade × estrelas × IV × aura × mutação | Igual × **nível do jogador** (+1% por nível, teto ×1,5 no nv 51). Bases revistas: Comum 90 → 65, Incomum 150 → 105, Raro 240 → 175, Épico 480 → 350, Lendário 2.300 → 1.700, Mítico 5.500 → 4.000 | `Config/Selling`, `Config/Economy.sellLevel` |
| Carga Básica | 20, de 1 em 1 | 15 (x1), 135 (x10, −10%), 600 (x50, −20% = 12 cada) | `Config/Charges`, `Config/Economy.chargeShop` |
| Carga Boa | 90 | 40 (x10 360, x50 1.600) | idem |
| Super / Mestra por moedas | 2.500 (nv 12) / 15.000 (nv 25) | Iguais, com pacote x10/x50 | idem |
| Sem cargas e sem moedas | Travado (0,6–0,9% das lutas sem carga no começo) | 5 Básicas grátis, a cada 3 min no máximo (automático quando o selvagem cai atordoado, ou botão no Mercado) | `Config/Economy.chargeShop.rescue` |
| Frascos com a farm AFK ligada | 25% | 12% | `Config/Engagement.afk.flaskFactor` |

**Por que a venda caiu na base:** a regra anti-arbitragem (rodada 8) diz que vender não pode virar farm de moedas. Com a Básica a 12 no pacote, capturar um Comum custa 12 / 8% = 150 moedas em cargas. Agora o preço máximo (IV 100, ×1,5 de nível) fica abaixo de 85% desse custo e o preço típico (IV 45, nível 1) acima de 25% do custo da carga avulsa (`tools/round8_tests`). No nível 30, um Comum IV 45 vende por ~82 (antes 88); a partir do nível 51, por ~95.

### Simulação (mediana de 6 rodadas, até 520 dias)

Mesmas premissas da seção 5, mais:
- as Básicas são compradas no maior pacote que cabe no bolso (x50, x10, x1);
- os frascos offline são coletados no login do dia seguinte (como no jogo);
- **"% do disponível gasto/dia"** = o que o jogador gastou no dia ÷ (saldo do começo do dia + ganho do dia). É a meta de **70–90%**. O "% gasto (fase)" de antes fica em 95–100% em qualquer economia saudável, porque em fases de centenas de dias qualquer reserva limitada vira quase nada perto da renda total;
- **"Lutas sem carga"** = lutas vencidas em que o jogador não tinha carga para aspirar.

**Moedas por hora de jogo ativo** (rodada 12 → rodada 13):

| Perfil | nv 1-10 | nv 10-20 | nv 20-50 | nv 50-100 |
|---|---|---|---|---|
| casual 1 h/dia | 3.268 → **4.028** | 7.986 → **9.677** | 35.287 → **40.603** | 92.870 → **107.733** |
| 3 h/dia | 2.354 → **2.962** | 3.688 → **6.630** | 29.795 → **41.270** | 111.068 → **122.201** |
| AFK (1 h + 8 h farm) | 3.527 → **4.311** | 10.000 → **14.858** | 51.395 → **54.898** | 106.926 → **107.944** |
| pagante 3 h (x2, VIP, amigo, Premium) | 5.067 → **7.908** | 18.216 → **22.107** | 86.558 → **97.415** | 306.458 → **305.538** |

**Hora AFK ÷ hora ativa** (perfil AFK): 21% / 28% / 34% / 35% → **15% / 18% / 22% / 22%**.

**% do disponível gasto por dia** (meta 70–90%):

| Perfil | nv 1-10 | nv 10-20 | nv 20-50 | nv 50-100 |
|---|---|---|---|---|
| casual | 75% | 79% | 77% | 74% |
| 3 h | 95% | 83% | 80% | 72% |
| AFK | 83% | 79% | 61% | 48% |
| pagante | 98% | 82% | 75% | 73% |

**Saldo no fim da faixa em dias de renda:** 0,0–0,9 em todos os perfis e faixas. Ninguém acumula.

**Começo do jogo (nv 1-10): 15 min caçando** (só lutas e frascos, sem missões nem login) rendem 525–658 moedas = **43–54 Cargas Básicas** no pacote x50 (antes: 391–472 moedas = 19–23 Básicas a 20). Lutas sem carga: 0,6–0,9% → **0%**.

**Gasto por faixa (3 h/dia, rodada 13):**
- nv 1-10: fusão 6,4 mil, cargas 3,5 mil, expansões 2,6 mil, treino 1,1 mil, mutação 800;
- nv 10-20: fusão 89 mil, mutação 14 mil, cargas 10 mil, melhorias 5,7 mil, expansões 4,2 mil;
- nv 20-50: Tônico 3,7 mi, fusão 2,1 mi, melhorias 637 mil, expansões 264 mil, mutação 237 mil, cargas 94 mil, pistola 94 mil;
- nv 50-100: Tônico 198 mi, fusão 11,6 mi, mutação 3,5 mi, melhorias 1,1 mi, cargas 1,1 mi.

Os outros perfis estão em `docs/sim/economia-r13.md`.

### Leitura

1. **Nível/zona mais alta rende mais.** A vitória vai de 12 moedas (Clareira) a 83–97 (Planalto). A hora ativa sobe em todas as faixas, e mais no começo (3 h: +26% no nv 1-10 e +80% no nv 10-20, onde antes a renda quase não crescia ao trocar de zona).
2. **Iniciante nunca fica travado.** As cargas ficaram mais baratas, vêm em pacote e há Básicas grátis quando o jogador zera cargas e moedas. Nenhuma luta sem carga na simulação.
3. **Avançado não acumula.** O saldo fica abaixo de 1 dia de renda. Os sumidouros que escalam com o nível (Tônico, fusão de raridades altas, melhorias crescentes, reroll) absorvem a renda maior.
4. **AFK rende bem menos que ativo:** a hora parada vale 15–22% da hora caçando.
5. **Fora da meta de 70–90%:**
   - 3 h e pagante no **nv 1-10** gastam 95–98% do disponível. A fase dura 2 dias e tudo vai para cargas, fusão e expansões. Como nenhuma luta fica sem carga, não é aperto;
   - **AFK no nv 20-100 gasta 48–61% do disponível por dia.** Quase toda a renda dele é passiva e chega fora da hora em que ele joga, e os gastos mais úteis (Tônico, cargas) só valem caçando. Mesmo assim, o saldo no fim da faixa é 0,9 dia de renda (ele gasta 100% do que ganha na fase, só com um dia de atraso). Se quiser apertar mais: baixe `Config/Engagement.afk.flaskFactor` (0,12) ou crie um gasto útil para quem fica parado.

## 8. Rodada 14: Lendário e Mítico selvagens (custo da captura)

> Valores da rodada 14. A rodada 15 mudou a captura (3,2%/1,6%, pity 45/75, bônus amortecidos) e os frascos (35/85): veja a seção 9.

Os raros aparecem mais e a captura ficou mais difícil. O custo da captura sai das cargas, e todas são compráveis com moedas (sem Robux obrigatório).

| | Lendário | Mítico |
|---|---|---|
| Chance por tentativa (atordoado, Básica, pistola nv 1) | 4% (era 7%) | 2% (era 3,5%) |
| Captura garantida (pity, por jogador e por raridade, salva) | 35ª tentativa (era 6ª) | 60ª tentativa (era 8ª) |
| Tentativas em média com Básica / Boa | ~19 / ~16 | ~35 / ~30 |
| Moedas em cargas por captura (Básica a 12 no x50 / Boa a 32) | ~230 / ~510 | ~420 / ~960 |
| Pior caso (pity inteira) com Básica | 420 moedas | 720 moedas |

- **Referência:** 15 min caçando no nv 1-10 rendem 525–658 moedas (seção 7). Mesmo o pior caso do Mítico custa menos de 1 h de caça no começo do jogo.
- **Se faltar carga no meio da luta:** o raro não foge e o tempo atordoado (60 s) renova a cada tentativa e a cada compra. Dá para comprar pelo botão "Comprar mais" da luta, e as Básicas grátis continuam valendo quando cargas e moedas zeram.
- **Efeito na renda (tools/simulate_journey):** com ~1,5 Lendário e ~0,35 Mítico por hora de caça, a prateleira se enche de raros com estrelas. As moedas por hora ativa sobem bastante no nv 20-100. Detalhes e recomendação em `docs/RELATORIO-SIMULACAO.md`.
- **Onde mexer:**
  - `Config/Hunting.superRare.captureBase` e `capturePity` (captura);
  - `Config/Hunting.wildRare` (aparição, anti-azar, reserva, avisos);
  - `Config/Flasks.perMinute` (quanto o raro rende na prateleira).

## 9. Rodada 15: frascos dos raros (A3) e captura na meta (B1)

### A3: frascos de Lendário e Mítico 55/140 → 35/85

Os raros por jogador da rodada 14 enchem a prateleira de Lendários e Míticos com estrelas, e a renda por hora subiu demais. Foram medidos 4 valores com `tools/simulate_journey` (3 rodadas, 400 dias). Moedas por hora ativa do perfil regular, comparadas com a rodada 13:

| Frascos L/M | nv 1-10 | nv 10-20 | nv 20-50 | nv 50-100 | Laboratório cheio (regular) |
|---|---|---|---|---|---|
| Rodada 13 (referência) | 7.319 | 18.646 | 74.201 | 179.937 | dia 184 |
| 55/140 (rodada 14) | 13.361 (+83%) | 48.683 (+161%) | 152.243 (+105%) | 253.532 (+41%) | dia 109 |
| 40/100 | 10.766 (+47%) | 32.621 (+75%) | 96.926 (+31%) | 180.210 (0%) | dia 31 |
| **35/85 (escolhido)** | **9.899 (+35%)** | **28.938 (+55%)** | **81.036 (+9%)** | **153.402 (−15%)** | **dia 18** |
| 30/70 | 9.028 (+23%) | 21.374 (+15%) | 61.129 (−18%) | 121.273 (−33%) | dia 20 |

**Por que 35/85:**
- é o valor mais perto da rodada 13 no nv 20-100, que é onde estava a inflação;
- o Lendário (35) continua rendendo mais que o Épico (30). Com 30/70 os dois renderiam igual;
- o Mítico 5★ rende ~190 moedas/min.

**Efeitos que continuam:**
- o nv 1-20 segue +35% a +55% acima da rodada 13, por causa dos raros capturados cedo (vitória contra o raro paga mais e eles vão direto para a prateleira);
- com menos moedas, o jogador compra menos expansões do laboratório, que enche mais cedo (regular: dia 109 → dia 18). As capturas vão para o Depósito, sem perda. Se incomodar, baixe o custo das primeiras vagas (`Config/Showcase`/`Storage`) — recomendação, não mudei.

Moedas por hora ativa com 35/85, todos os perfis (`docs/sim/jornada-r15.md`):

| Perfil | nv 1-10 | nv 10-20 | nv 20-50 | nv 50-100 |
|---|---|---|---|---|
| casual (30 min/dia) | 13.332 | 42.742 | 120.710 | 200.873 |
| regular (1,5 h/dia) | 9.899 | 28.938 | 81.036 | 153.402 |
| hardcore (4,5 h/dia) | 5.595 | 19.661 | 67.705 | 131.307 |
| AFK (1 h + 8 h farm) | 14.534 | 52.077 | 181.056 | 302.391 |
| pagante leve | 18.388 | 74.675 | 211.136 | 375.080 |

(Casual e AFK têm hora ativa "mais cara" porque as diárias e os frascos offline são divididos por poucas horas jogadas.)

### B1: captura do raro na meta para todo perfil

| | Lendário | Mítico |
|---|---|---|
| Chance base (atordoado, Básica, pistola nv 1) | 3,2% (era 4%) | 1,6% (era 2%) |
| Captura garantida (pity individual) | 45ª (era 35ª) | 75ª (era 60ª) |
| Bônus de carga × sorte × pistola | amortecido: raiz quadrada, teto ×1,8 (`Hunting.superRare.bonusExponent/maxBonus`) | igual |
| Tentativas em média: Básica nv 1 → bônus no teto | ~24 → ~16 | ~44 → ~31 |
| Tentativas na jornada (todos os perfis) | ~20–21 | ~37–40 |
| Moedas em Básicas por captura (12 no x50) | ~290 | ~510 |
| Pior caso (pity inteira, Básica) | 540 moedas | 900 moedas |

- Antes, a sorte (até ×8), a Mestra e a pistola nv 10 multiplicavam a chance sem limite: o jogador evoluído capturava com ~13 e ~25 tentativas.
- Agora a carga melhor ainda ajuda, mas nenhum perfil sai da meta.
- O selvagem normal continua com a fórmula de sempre.
- O pior caso do Mítico (900 moedas) ainda cabe em menos de 15 min de caça no nv 1-10.

### B4: `tools/simulate_economy` com o raro novo

O raro agora é modelado como na rodada 14:
- anti-azar e sorteio por derrota;
- o raro nasce a mais;
- o jogador tenta até capturar, com pity e bônus amortecidos.

Saída em `docs/sim/economia-r15.md`: ~22–23 tentativas por Lendário e ~41–42 por Mítico nos 4 perfis. Os modos `antes` e `r12` mantêm o modelo antigo para comparação.


## 10. Rodada 17: pity por ovo, garantido por tempo e laboratório

### 10.1 Pity de choca por ovo (P6)

**Antes:** um contador por raridade para TODOS os ovos de moedas. 249 Ovos da Clareira (que nunca sorteiam Lendário) e o 1º Ovo da Caverna saía Lendário garantido.

**Agora:** `hatchPityByEgg[ovo][raridade]`. Cada ovo só conta as raridades que ele pode sortear (`HatchRoll.floorsFor`). A tela de ovos mostra "Garantido: Lendário+ em N" em cada ovo.

| Piso | Chocas sem essa raridade (ou melhor) | Ovos que contam |
|---|---|---|
| Épico+ | 40 | só os que sorteiam Épico |
| Lendário+ | 250 | só os que sorteiam Lendário |
| Mítico | 2.500 | só os que sorteiam Mítico |

**Migração v7 (justa):**
- cada contador antigo vai **inteiro** para **um** ovo só, o **mais barato** que pode sortear aquela raridade:
  - Épico e Lendário vão para o Ovo do Abismo (500);
  - Mítico vai para o Ovo das Ruínas (600);
- teto `hatchPity − 1`: a próxima choca daquele ovo pode garantir, como antes;
- usa `max()`: se o perfil já tinha contador novo, nada diminui;
- o contador antigo é zerado. Por isso migrar 2 vezes não duplica.

**Por que assim:**
- o progresso não vira N ovos garantidos de uma vez (duplicar seria um exploit);
- ninguém perde: quem estava a 1 choca do Lendário continua a 1 choca, no ovo mais barato que dá Lendário;
- ninguém ganha acesso a um ovo melhor do que o que já podia usar.

Os ovos de chefe/premium (`EggTiers`) continuam com o `eggPity` compartilhado. Lá é de propósito: é o mesmo sorteio e as mesmas chances.

**Exploits testados** (`tools/round17_tests.luau`):
- 249 Ovos da Clareira não garantem Lendário na Caverna;
- o Abismo não enche a garantia da Caverna nem das Ruínas;
- a garantia do próprio ovo continua valendo;
- migrar não duplica o progresso e respeita o teto `pity − 1`;
- valores estragados (NaN, negativo, texto) e ovos desconhecidos são limpos pelo `sanitize`.

### 10.2 Garantido por tempo de caça ativa

Regra (`Config/Hunting.wildRare.activeTime`): o raro garantido nasce no que vier primeiro:
- o contador de derrotas (75 Lendário / 300 Mítico, como antes);
- ou **55 min** (Lendário) / **3,5 h** (Mítico) de caça ativa, com **pelo menos 25 / 100 derrotas**.

**Anti-AFK e anti-macro:**
- o tempo só anda entre uma derrota e a próxima;
- cada intervalo vale no máximo **150 s** (`creditCapSeconds`);
- uma pausa maior que **300 s** (`breakSeconds`) não vale nada;
- a 1ª derrota de uma sessão vale 0;
- o mínimo de derrotas impede ganhar o garantido só esperando;
- a farm AFK não derrota selvagens, então não conta.

Escolhi 55 min (e não 60) porque, com 60, o jogador de 40 derrotas/h via o 1º Lendário em ~62 min de caça. Com 50, a jornada dava +22% de Lendários para o ritmo médio (77/h). 55 fica dentro do alvo "~60 min" sem inflar.

Raros por hora (`docs/sim/raros-ritmos-r17.md`, 1/10/30 jogadores dão o mesmo valor por jogador):

| Derrotas/h | 1º Lendário: antes → agora | 1º Mítico: antes → agora | Lendários/h: antes → agora | Míticos/h: antes → agora | % garantido por tempo |
|---|---|---|---|---|---|
| 40 | 1,8 h → 57 min | 7,7 h → 3,6 h | 0,67 → 1,17 | 0,15 → 0,30 | 79% |
| 60 | 1,2 h → 56 min | 5,2 h → 3,6 h | 0,98 → 1,25 | 0,23 → 0,31 | 72% |
| 80 | 53 min → 53 min | 3,9 h → 3,5 h | 1,29 → 1,33 | 0,30 → 0,33 | 57% |
| 95 | 45 min → 45 min | 3,3 h → 3,3 h | 1,52 → 1,52 | 0,36 → 0,36 | 0% |

**Leitura:** quem caça devagar deixa de esperar 2 h pelo 1º Lendário. Quem caça rápido não ganha nada a mais, porque o contador chega antes. O teto continua ~1,5 Lendário/h.

### 10.3 Laboratório enchendo cedo demais

| | Antes (r16) | Agora (r17) |
|---|---|---|
| Vagas por nível (`Storage.levelSlots`) | +1 a cada 2 níveis (até +40) | +1 por nível (até +40) |
| Expansão "armazém" | 1.500 × 1,8ⁿ, 1 nível a cada 5 | 1.000 × 1,7ⁿ, 1 nível a cada 4 |
| 10ª expansão | nv 48, ~300 mil | nv 39, 120 mil |
| Lab cheio pela 1ª vez (regular, 1,5 h/dia) | dia 18–20 | **dia 95** |
| hardcore / afk / pagante | — | dia 13 / 223 / 102 |
| casual | — | não enche em 400 dias |

O hardcore ainda enche cedo (dia 13): ele captura ~4× mais que o regular. O lembrete abaixo cobre esse caso.

**Moedas/h do regular** (`docs/sim/jornada-r17.md`; a economia não inflou):

| | nv 20-50 | nv 50-100 |
|---|---|---|
| Rodada 13 | 74.201 | 179.937 |
| Rodada 15 | 81.036 | 153.402 |
| **Rodada 17** | **80.979** | **152.118** |

`tools/simulate_economy` antes/depois: todas as faixas ficaram dentro de ±3%.

**Lembrete:** com o laboratório quase cheio (`FullStorage.watch`), aparece 1 aviso por sessão "Laboratório quase cheio". Ele tem estes botões:
- **Vender ao NPC**;
- **Soltar**;
- **Guardar no Depósito**;
- **Aumentar espaço**;
- **⭐ Fundir repetidos** (novo: abre a Fusão).

A simulação também passou a vender os 5 slimes mais baratos sem estrela quando o Depósito enche. Antes o robô perdia capturas. Agora são 0 capturas perdidas em todos os perfis.
