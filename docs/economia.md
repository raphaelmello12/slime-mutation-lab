# Economia de moedas (rodada 10)

Tudo o que entra e sai de moedas no jogo, quanto rende por hora em cada fase e o que mudou na rodada 10.
Simulação: `lune run tools/simulate_economy [rodadas] [dias] [perfil] [antes|depois]`.

## 1. Fontes (de onde vêm as moedas)

| Fonte | Onde no código | Quando | Bônus de moedas? |
|---|---|---|---|
| Frascos da prateleira (online) | `IncomeService`, `shared/Income` | A cada segundo, só os slimes expostos | Sim (passes, amigos, Premium). Com a farm ligada, só 25% |
| Frascos offline (Coletar) | `DataService.applyOffline`, `LabService.collectFlasks` | Ao voltar: 10% da renda por até 8 h | Só os passes |
| Derrota de selvagem | `BattleService` (`drop_luta`) | Drop sorteado na vitória | Sim |
| Loot de chefe | `BattleService` | Vitória contra chefe (zonas 2–4) | Sim |
| Estação de Farm (AFK) | `FarmService`, `shared/AfkFarm` | Por minuto, parado perto da estação (até 8 h/dia) | Sim |
| Missões diárias e semanais | `RewardService` | Resgate | Não |
| Login em sequência | `RewardService` | 1x por dia | Não |
| Treinadores (1ª vitória e revanche diária) | `TrainerService` | Vitória | Não |
| Slimedex (marcos) | `RewardService` | Resgate | Não |
| Códigos promocionais | `RewardService` + `server/CodesList` | 1x por código | Não |
| Bônus do grupo | `RewardService` | 1x (desligado até ter `groupId`) | Não |
| Venda ao Comprador | `SellService` | Vender slimes | Não |
| Cosmético repetido do drop | `BattleService` | 50 moedas | Não |
| Troca entre jogadores | `TradeService` | Só transfere (com taxa) | — |

**Não existe venda de moedas por Robux** (`Config/Policy.sellsCoinsForRobux = false`).

## 2. Sumidouros (para onde as moedas vão)

| Sumidouro | Onde | Tipo | Observação |
|---|---|---|---|
| Cargas Básica/Boa | `BattleService.buyCharge` | Repetível | 20 / 90 |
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
- `Config/Charges.softCost` — preço das cargas por moedas.
