# Rodada 4: golpes, tabela de tipos, estrelas/fusão, visual modular, ritmo

Branch `feat/mvp-zona1`. Tudo é config (`src/shared/Config/*`), as regras puras ficam em `src/shared/*` com testes Lune e o servidor é a autoridade.

## 1. Golpes por elemento (54)

`Config/Skills.luau`: são 3 golpes por elemento, cada um com elemento, poder, recarga (em rodadas), efeito opcional e `fx` (efeito visual próprio, ver `client/SkillFx`).

| Tipo | Poder | Recarga | Desbloqueio (pontos) |
|---|---|---|---|
| Básico | 40 | 0 | 0 (todo slime) |
| Utilidade | — | 3–4 | 1 |
| Forte | 80–95 | 3 | 2 |

- **Pontos** = (ordem da raridade − 1) + estrelas. Assim:
  - um Comum aprende a utilidade com 1★ e o golpe forte com 2★;
  - um Incomum já nasce com a utilidade;
  - Raro e acima já nascem com os 3 golpes.
- **Efeitos:** buff/debuff de ATK/DEF (teto ±60%), escudo (até 50% do HP), cura e status.
- **Status:**

  | Status | Efeito |
  |---|---|
  | Queimadura | 6% do HP por rodada |
  | Veneno | 8% do HP por rodada |
  | Paralisia | 30% de chance de perder a vez |
  | Congelado | perde a vez |
  | Sono | perde a vez; acorda ao levar golpe |

- **Escolha automática** (`SkillRules.choose`), nesta ordem:
  1. utilidade útil (por exemplo, cura só abaixo de 55% de HP, sem repetir status/escudo);
  2. golpe forte pronto que não seja "sem efeito";
  3. golpe básico.
- **Na interface da luta:** nome do golpe, valor do dano e pop-up "Super eficaz!", "Pouco eficaz" ou "Sem efeito".

Nomes (básico / forte / utilidade):

| Elemento | Básico | Forte | Utilidade |
|---|---|---|---|
| Normal | Trombada Gelatinosa | Pancada Elástica | Grito Fofo |
| Fogo | Fagulha Saltitante | Jato Escaldante | Brasas Hipnóticas |
| Água | Esguicho Borbulhante | Canhão de Maré | Bolha Protetora |
| Planta | Laço de Trepadeira | Ciclone de Pétalas | Esporos Sonolentos |
| Elétrico | Faísca Zigue-Zague | Trovoada Estática | Campo Formigante |
| Gelo | Estilhaço Gelado | Feixe Polar | Sopro Congelante |
| Lutador | Soco Molenga | Chute Pião | Concentração Zen |
| Veneno | Gota Ácida | Onda de Lodo Tóxico | Névoa Venenosa |
| Terra | Punhado de Lama | Tremor Rachador | Cortina de Poeira |
| Voador | Rajada de Penas | Mergulho Ciclone | Vento a Favor |
| Psíquico | Pulso Mental | Onda Caleidoscópio | Barreira Cintilante |
| Inseto | Picada Ligeira | Enxame Zumbidor | Teia Grudenta |
| Pedra | Pedrada Certeira | Desabamento Rochoso | Casca de Granito |
| Fantasma | Toque Arrepiante | Orbe da Penumbra | Ectoplasma Restaurador |
| Dragão | Arranhão Escamoso | Sopro Ancestral | Dança Escamosa |
| Sombrio | Dentada Noturna | Rasgo Crepuscular | Provocação Maliciosa |
| Metal | Martelada Metálica | Disparo Cromado | Blindagem Polida |
| Fada | Brisa de Purpurina | Cometa Encantado | Orvalho Encantado |

## 2. Tabela de tipos

`Config/TypeChart.luau` é uma matriz 18×18 legível, com X = 2x, H = 0,5x, Z = 0x e o resto 1x. A estrutura é a clássica de 18 tipos: 51 vantagens, 61 resistências e 8 imunidades. Os testes conferem a contagem, a simetria das linhas e casos conhecidos.

### Sugestões (NÃO aplicadas, decisão do Raphael)

Renomear elementos para identidade própria:

| Atual | Sugestão | Motivo |
|---|---|---|
| Fada | **Encanto** | mais "slime de laboratório" e menos genérico |
| Psíquico | **Mente** (ou Arcano) | mais curto, cabe nos cartões |
| Dragão | **Ancestral** | já combina com "Sopro Ancestral" |
| Sombrio | **Breu** | curto e brasileiro |
| Voador | **Vento** | slime não voa; vento combina com os golpes |
| Lutador | **Força** | curto, sem cara de "classe" |

Ajustes de confronto:

1. **Elétrico → Terra: 0x passa a 0,5x.** Para criança, "Sem efeito" frustra; meio dano ainda ensina a lição.
2. **Veneno → Metal: 0x passa a 0,5x.** Pelo mesmo motivo, e o Metal continua muito forte na defesa.
3. **Gelo passa a resistir a Água (0,5x).** É temático (água congela) e dá uma resistência a mais ao Gelo, que hoje é o tipo mais frágil da tabela.

Para aplicar, basta trocar o nome em `Config/Elements` e as letras na matriz. Os testes de contagem (51/61/8) vão acusar a mudança e precisam ser atualizados junto.

## 3. Estrelas e fusão

`Config/Fusion.luau` + `shared/Fusion.luau` (regras puras) + `server/Services/FusionService.luau`.

- Funda 2 slimes da **mesma espécie com as mesmas estrelas** e sai um com +1★. O máximo é 5★, ou seja, 32 cópias. O sucesso é sempre 100%.
- Fica o slime escolhido primeiro, com a melhor aura (por `rank`), a melhor mutação, o maior nível e a data de captura mais antiga. O parceiro sai do time e da prateleira, e os cosméticos dele voltam para o inventário.
- O bônus por estrela vale para ATK e HP e é multiplicativo pelo número de estrelas. O custo é `base × estrela de destino`.

| Raridade | Bônus/★ | Base | 1★ | 5★ | Total 0→5★ (31 fusões) |
|---|---|---|---|---|---|
| Comum | 2% | 1.000 | 1.000 | 5.000 | 57.000 |
| Incomum | 4% | 1.500 | 1.500 | 7.500 | 85.500 |
| Raro | 6% | 3.000 | 3.000 | 15.000 | 171.000 |
| Épico | 8% | 4.000 | 4.000 | 20.000 | 228.000 |
| Lendário | 10% | 6.000 | 6.000 | 30.000 | 342.000 |
| Mítico | 15% | 12.000 | 12.000 | 60.000 | 684.000 |

A proporção das bases é 1 : 1,5 : 3 : 4 : 6 : 12. Usei o dobro do exemplo (500) porque, com 500, o Comum chegava a 5★ em ~3 dias.

### Pagar com Robux

O Robux troca **só o custo em moedas**: os dois slimes continuam obrigatórios e a estrela não se compra. O produto é escolhido pela faixa de custo:

| Produto | Custo coberto | Preço (placeholder) | Id placeholder |
|---|---|---|---|
| `fusao_robux_p` | até 2.500 | 25 R$ | 3001 |
| `fusao_robux_m` | até 6.000 | 49 R$ | 3002 |
| `fusao_robux_g` | até 15.000 | 99 R$ | 3003 |
| `fusao_robux_xg` | até 60.000 | 199 R$ | 3004 |

**Trocar os ids 3001–3004 pelos reais antes de publicar.**

Fluxo do pagamento:

1. O jogador escolhe Robux e o servidor guarda `pendingFusion`, que vale por 10 min.
2. Abre o `PromptProductPurchase`.
3. O ReceiptService concede 1 crédito de fusão (de forma idempotente, via `purchaseHistory`).
4. Depois que o save é confirmado, o FusionService roda a fusão pendente.
5. Se ela já não for válida, o crédito fica guardado para a próxima fusão daquela faixa.

O painel tem "Cancelar" e, no Studio, o botão "Simular Robux (Studio)".

### Onde as estrelas aparecem

Ícones ★/☆ na bolsa, no laboratório, na prateleira, na placa do acompanhante, nos cartões da luta e no painel de fusão (retrato antes/depois). No Laboratório, cada slime tem o botão "★ Fundir", e a máquina "Fusão de Estrelas ★" fica no lab em (-14, 0, 12).

## 4. Visual modular

`Config/SlimeLooks.luau` + `shared/SlimeModel.luau`.

- **Kit por elemento** (chamas, gota, folhas, antenas-raio, cristais etc.), com variação por espécie (1–4) definida em config.
- **3★:** modelo 12% maior, mais um detalhe do kit.
- **5★:** coroa e asas.
- **Mutações** viram material/padrão no corpo (Dourado, Arco-íris, Cósmico) e acumulam com a aura.
- O mesmo construtor serve para selvagens, chefes (escala), acompanhantes, prateleira, retratos e luta. O modelo carrega os atributos `Elemento`, `Mutacao` e `Estrelas`.
- Contagem de peças no playtest: 0★ = 29, 3★ = 50, 5★ = 62.

## 5. Captura e ritmo

### Chance de captura

| Raridade | Base (derrotado) | HP cheio (×0,25) | Pity (tentativas) |
|---|---|---|---|
| Comum | 8% | 2% | 30 |
| Incomum | 5% | 1,25% | 50 |
| Raro | 3% | 0,75% | 80 |
| Épico | 1,5% | 0,4% | 160 |
| Lendário | 0,7% | 0,2% | 350 |
| Mítico / super raro | 0,3% (super raro ×0,45) | — | 800 |

### Cargas e arremesso

- Cargas: Básica 1x, Boa ~1,35x, **Super 1,9x + aura Brilho garantida**, **Mestra 2,5x + aura Prisma garantida**. Isso substitui a regra antiga, em que a premium não mudava a chance.
- **Um arremesso por luta:** se falhar, o slime "rompe o feixe e foge", e a carga é gasta.
- As chances aparecem sempre na luta, por carga, com o pity e o aviso do arremesso único.

### Economia (retune)

- Renda da prateleira ÷200 (Comum 0,005/s … Mítico 4/s); a referência é ~1 moeda/s, ou 3.636/h.
- Renda offline a 10%.
- O Ovo da Clareira passou de 50 para 300.
- O pity do Fada 4 (chefe) passou de 40 para 150.

### Simulação (`lune run tools/simulate_stars`)

Monte Carlo com 100 rodadas e mediana, para 1 h/dia de jogo. Cada linha dá as horas de jogo até cada estrela.

| Raridade (alvo) | Normal: 5★ | Pagante (carga premium sempre) | Pagante + fusão Robux |
|---|---|---|---|
| Comum (Fogo 1) | **7 dias** | 6,6 d | 1,2 d (31 fusões Robux) |
| Incomum (Fogo 2) | **11 dias** | 10,4 d | 3,3 d |
| Raro (Terra 3) | **65 dias** | 36 d | 36 d |
| Épico (Fogo 4) | 752 d (1★ em 40 h) | 411 d | 411 d |
| Lendário (Dragão 4) | >1.500 h | 1★ em ~1.080 h | — |
| Mítico (Fada 4, chefe) | 197 d | 197 d | 197 d |

O gargalo do Comum/Incomum é a moeda, e por isso a fusão Robux acelera ~5x. Do Raro para cima, o gargalo são as cópias, e o pagante fica ~1,8x mais rápido só pela chance de captura. Não dá para comprar estrela: as 32 cópias sempre precisam ser capturadas ou chocadas.

### Decisões para o Raphael

1. **Fusão Robux no Comum (5x mais rápido).** Está dentro do "sem pay-to-win", porque só pula a espera de moedas, mas vale revisar os preços.
2. **Lendário e Mítico na zona 1 são praticamente inalcançáveis em 5★.** Isso é intencional até existirem os ovos e chefes das zonas 3–4.
3. **As fichas do ovo da Caverna caem antes de a zona ser liberada** e ficam paradas. É melhor trocar o drop ou liberar o ovo junto.
4. **A poção de sorte ainda multiplica a chance de captura** (`chance = base × HP × carga × sorte × pistola`). Decidir se ela deve valer só para ovos e mutações.
5. Reavaliar renda ÷200, offline 10%, ovo 300 e fusão base 1.000 depois de dados reais.

## 6. Ferramentas e testes

- `lune run tools/run_tests`: 80 testes. Os de golpes, matriz e fusão ficam em `tools/round4_tests.luau`; os de visual, em `tools/looks_tests.luau`.
- `ValidateConfig.round4`: confere golpes (3 por elemento, poder/recarga), matriz 18×18 e faixas/produtos de fusão.
- **`server/Services/StudioDebug.luau`** (só no Studio): é a BindableFunction `ServerStorage.StudioDebug`, criada porque a barra de comando/MCP tem cópias próprias dos módulos.
  ```lua
  local d = game.ServerStorage.StudioDebug
  d:Invoke("seed", { coins = 20000, slimes = { {"slime_fogo_01",0}, {"slime_fogo_01",0}, {"slime_planta_04",5,"aura_prisma","mut_arcoiris"} }, team = {3} })
  print(d:Invoke("summary"))
  ```

## 7. Como testar no Studio

1. `rojo serve` + Play. O Output só deve mostrar o aviso conhecido do `rbxassetid://203785492` e o do ProfileStore Mock.
2. **Fusão com moedas:**
   1. Faça o `seed` acima com 2× `slime_fogo_01` 0★.
   2. Vá até a máquina "Fusão de Estrelas ★" ou use o botão do menu.
   3. Escolha o slime e depois o parceiro.
   4. Confira o antes/depois e clique em "Pagar com moedas".
   5. Esperado: −1.000 moedas, Fogo 1 ★, parceiro consumido.
3. **Fusão com Robux:** use "Simular Robux (Studio)". Esperado: "Compra recebida: Fusão P…" seguido de "Fusão concluída (com crédito Robux)!".
4. **Luta:**
   1. Chegue perto de um selvagem e aperte E.
   2. Esperado: nomes dos golpes, dano, pop-ups de eficácia, efeitos visuais do acompanhante até o selvagem, estrelas e status nos cartões, e as chances por carga.
5. **Captura:** derrote o selvagem e arremesse uma Básica. Se falhar, a mensagem é "rompeu o feixe e fugiu! (chance era 8%; a carga foi gasta)".
6. **Visual:** a prateleira com slimes 1★, 3★ (maior, com detalhe extra) e 5★ (coroa e asas), e a mutação Arco-íris com aura Prisma.

### Resultado do playtest (MCP)

- **Inicialização:** sem erros.
- **Acompanhante:** o Fogo do tutorial tem o kit de Fogo.
- **Fusão com moedas:** validada, com aura e mutação preservadas.
- **Fusão Robux (simulada):** validada.
- **Luta contra Fogo 3:** golpes e pop-ups validados.
  - Água 2 ★★★ usou Canhão de Maré: −112, "Super eficaz!".
  - Planta 4 usou Esporos Sonolentos: "Pouco eficaz", alvo Dormindo.
- **Captura de arremesso único:** fuga validada.
- **Corrigido:** o símbolo ✦ não renderiza na fonte da bolsa e foi trocado por "aura".
- **Limitação:** a captura de tela do MCP não renderiza o viewport 3D. O visual 3D foi conferido pelos atributos e pela contagem de peças; os retratos (ViewportFrame) aparecem certos.
