# Rodada 3: caça por biomas, lutas em tempo real, chefes, tutorial, acompanhantes e cosméticos

Branch `feat/mvp-zona1`. Nada foi publicado, nenhum produto real foi criado e não houve push.
Todos os números ficam em `src/shared/Config/*` e as regras puras em `src/shared/*`, com testes Lune.

## O que foi feito

### 1. Pistola de Vácuo de verdade
`LabService.buildGun` monta a pistola com peças soldadas:
- cano com aletas;
- funil duplo com aro neon e bico de sucção;
- cabo e gatilho embaixo;
- tanque com tampas em cima;
- frasco de vidro lateral com gosma brilhando (PointLight);
- mangueira.

Conferido no Play: o bico fica à frente do personagem e o cabo fica embaixo do cano.

### 2. Tutorial (perfil novo)
- **Porta trancada.** O perfil novo começa sem slimes. A porta do laboratório fica fechada por uma barreira local, e um "laço" no servidor (`TutorialService`, a cada 0,5 s) devolve ao spawn quem tentar sair.
- **Escolha do elemento.** A Incubadora / painel Ovos mostra "Seu primeiro ovo" com 6 elementos: Fogo, Água, Planta, Elétrico, Gelo e Pedra. O resultado é **100% Comum daquele elemento**, sem mutação, aura ou sorte (`Onboarding.complete`, configurado em `Config/Tutorial.luau`).
- **Porta abre e guia.** Depois de chocar, a porta abre, aparece um banner e um feixe verde (Beam) leva até a entrada da Clareira por 90 s.
- **Ovo normal bloqueado.** Chocar ovo normal é recusado até o tutorial terminar.
- **Flag `tutorialDone`.** Fica no perfil e **não** está no template, de propósito: no `sanitize`, quem já tem slime recebe `true` e pula o tutorial (perfis antigos).

### 3. Captura só lutando
- **Início da luta.** Aperte E num selvagem para começar. A luta é automática, uma rodada por segundo, com o painel "Luta" mostrando o HP do time e do inimigo.
- **Quando aspirar.** Dá para aspirar a qualquer momento da luta, com a pistola ou com os botões de carga no painel. Se o time vence, o selvagem fica **ATORDOADO** por 25 s, com chance máxima.
- **Chances visíveis.** O painel mostra a chance **atual** de cada carga, que sobe conforme o HP cai.
- **Fórmula** (`Capture.chance`):
  `chance = base da raridade × fator de HP × carga × pistola × sorte`, com limite de 95%.
- **Fator de HP.** Vai de 0,35 (HP cheio) a 1,6 (HP quase zero), interpolado linearmente. Atordoado vale 2,2.
- **Base por raridade:**

  | Raridade | Base |
  |---|---|
  | Comum | 45% |
  | Incomum | 30% |
  | Raro | 18% |
  | Épico | 10% |
  | Lendário | 5% |
  | Mítico | 2% |

- **Exemplos** (Comum, carga Básica, sorte 1, pistola nv 1):

  | Situação | Chance |
  |---|---|
  | HP cheio | 15,8% |
  | HP 50% | 43,9% |
  | HP 10% | 66,4% |
  | Atordoado | 95% |

- **Chance atordoado:** Raro 39,6%, Épico 22%, Lendário 11%.
- **Cargas premium (Super/Mestra) não mudam a chance.** Elas só gravam a aura Brilho/Prisma, e o painel mostra isso ("47,3% + aura Brilho"). A flag `Combat.capture.premiumAffectsChance = false` controla isso.
- **Mantido:** pity (captura garantida após N tentativas) e o cooldown de 1 s entre tiros.

### 4. Biomas de caça (construídos em código)
Todos saem da praça por trilhas, e cada um tem um portal com placa: nome, elementos e nível.

| Bioma | Tema | Nível | Chefe |
|---|---|---|---|
| Clareira | floresta | nv 1 | não |
| Vulcão | lava, rochas, cratera | nv 3 | Rei Magma |
| Pântano Alagado | água rasa, vitórias-régias | nv 3 | Matriarca do Lodo |
| Caverna de Cristal | pedras, cristais neon | nv 5 | Guardião da Caverna |
| Geleira | gelo e pinheiros nevados | nv 5 | não |
| Planalto Elétrico | torres com raios neon | nv 7 | não |

Chances de nascer (`Spawning.odds`, também no painel **Zonas e chances**):

| Bioma | Mais comuns | Mais raro do bioma | Super raros |
|---|---|---|---|
| Clareira | Planta 1 e Planta 3 com 19,2% cada | Inseto 3 com 1,3% | 0,40% |
| Vulcão | Fogo 1 e 3 com 35,4% cada | Fogo 4 com 0,5% | 0,40% |
| Pântano | Água 1 e 3 com 33,7% cada | Água 4 com 0,5% | 0,40% |
| Caverna | Pedra 1 com 34,5% | Terra 3 com 3% | 0,40% |
| Geleira | Gelo 1 e 3 com 39,6% cada | Gelo 4 com 0,5% | 0,40% |
| Planalto | Elétrico 1 com 36,9% | Voador 3 com 1,8% | 0,40% |

### 5. Super raros
- **Onde nascem.** Em **qualquer** bioma, 0,4% de cada nascimento (`Hunting.superRare.spawnChance = 0.004`).
- **Quem pode ser.** Um Lendário ou Mítico de qualquer elemento, com peso 9:1. Fada 4 fica de fora porque é exclusiva do chefe da caverna.
- **Visual.** Brilho dourado em volta e nível +3.
- **Captura.** A base é multiplicada por 0,5. Exemplo: Lendário super raro atordoado = 5,5%.
- **Visibilidade.** As chances aparecem no painel Zonas e no painel da luta.

### 6. Chefes (3)

| Chefe | Bioma | Nível | Escala | Volta em | HP aprox. no nv |
|---|---|---|---|---|---|
| Rei Magma | Vulcão | 5 | 5x | 3 min | 739 |
| Matriarca do Lodo | Pântano | 5 | 5,5x | 3 min | — |
| Guardião da Caverna | Caverna | 7 | 6x | 4 min | — |

- **Visual.** Acessórios feitos de peças: coroa e chifres de magma, chapéu de vitória-régia com óculos, elmo de cristal com armadura de pedra.
- **Em cima da arena.** Placa com barra de HP e contagem "volta em m:ss".
- **Drops por vitória** (antes da sorte, que multiplica os raros; o painel mostra já com a sua sorte):
  - **Rei Magma:**

    | Drop | Chance |
    |---|---|
    | Moedas | 52% |
    | Carga Boa | 20% |
    | Carga Super | 12% |
    | Núcleo de Magma | 10% |
    | Coroa de Magma | 3% |
    | Chifres de Magma | 2,5% |
    | Carga Mestra | 0,5% |

  - **Matriarca do Lodo:**

    | Drop | Chance |
    |---|---|
    | Moedas | 53,1% |
    | Carga Boa | 20,4% |
    | Carga Super | 12,2% |
    | Pérola de Lodo | 10,2% |
    | Chapéu Vitória-régia | 3,6% |
    | Carga Mestra | 0,5% |

  - **Guardião da Caverna:**

    | Drop | Chance |
    |---|---|
    | Moedas | 46,6% |
    | Carga Boa | 19,4% |
    | Carga Super | 11,7% |
    | Ovo | 5,8% |
    | Cristal Ancestral | 7,8% |
    | Elmo de Cristal | 2,4% |
    | Armadura de Pedra | 1,9% |
    | Catalisador | 2,9% (pity 25) |
    | Carga Mestra | 0,5% |
    | Fada 4 | 1% (pity 40) |
- **Cosmético repetido** vira 50 moedas.
- **Decisão: chefes NÃO são capturáveis.** São alvo de farm de drops. Caçar um chefe gigante para o time quebraria a escala de poder.

### 7. Bolsa (menu lateral) + acompanhantes
- **A Bolsa.** Fica no canto esquerdo e pode ser recolhida. Lista cada slime com retrato 3D (com cosméticos e moldura de aura), elemento, raridade e auras.
- **Botões.** "Acompanhar"/"Guardar" (máximo 3) e "Visual", que abre o Ateliê naquele slime.
- **Um conceito só.** **Acompanhante = time de luta.**
- **Seguidores.** São desenhados no cliente a partir do atributo replicado `Acompanhantes`, então todo mundo vê os de todo mundo:
  - seguem suavemente com pulinho ao andar e respiração parado;
  - teleportam se ficarem a mais de 45 studs;
  - circulam o alvo durante a luta.

### 8. Auras
- **Captura.** A aura da captura (Brilho/Prisma) aparece no acompanhante, no frasco da prateleira e no retrato da Bolsa.
- **Raridade.** Lendário e Mítico **sempre** têm uma aura exclusiva, que soma com a de captura:
  - **Raios Dourados** (Lendário);
  - **Redemoinho Cósmico** (Mítico): partículas orbitando e contorno.
- **Configuração.** Fica em `Config/RarityAuras.luau`.

### 9. Ateliê de Cosméticos (monetização)
- **Itens.** 19 itens no total, montados com peças. Nenhum muda Poder, renda ou captura.

  | Slot | Itens |
  |---|---|
  | Cabeça | Cartola, Laço Rosa, Auréola, Coroa Dourada, Chapéu de Mago, chefes |
  | Rosto | Óculos Redondos, Bigode, Óculos Estrela |
  | Costas | Capa de Herói, Asas de Morcego, Asas de Anjo |
  | Rastro | Rastro Brilhante, Rastro Arco-íris |

- **Por moedas.** Cartola 300, Laço Rosa 150, Auréola 600, Óculos Redondos 200, Bigode 120, Capa 400, Asas de Morcego 500, Rastro Brilhante 350.
- **Por Robux.** Produtos com **ids PLACEHOLDER** em `Config/DevProducts.luau`:

  | Produto | Id |
  |---|---|
  | Coroa Dourada | 2001 |
  | Chapéu de Mago | 2002 |
  | Óculos Estrela | 2003 |
  | Asas de Anjo | 2004 |
  | Rastro Arco-íris | 2005 |
  | Pacote Realeza (coroa + asas + rastro) | 2010 |

- **Crédito pelo `ReceiptService`.** É idempotente e aparece no Studio como "Simular (Studio)".
- **Só por drop.** Folhinha (drop comum) e os 5 itens de chefe.
- **Onde aparece.** O equipado aparece no acompanhante, na luta, no frasco da prateleira, no retrato da Bolsa e na prévia do Ateliê. O botão "Provar" testa um item na prévia antes de comprar.
- **Persistência.** `cosmetics` (itens possuídos) e `equipped` (uid → slot → item) ficam no perfil. Itens órfãos são limpos no `sanitize`.

### 10. Mapa / Studio
- **Baseplate e SpawnLocation removidos via MCP.** O `default.project.json` não define filhos no Workspace, então os dois vinham do arquivo do place.
  - **Comando:** `execute_luau` em modo Edit, gravado no histórico (dá para desfazer com Ctrl+Z).
  - **Salvar:** o place **não foi salvo**. Salve no Studio se quiser manter.
  - **Sem impacto:** o `WorldService` cria o próprio chão e o SpawnLocation.

## Decisões para o Raphael
1. **Chefes não capturáveis.** Só dão drops.
2. **Cargas premium só mudam a aura.** Para mudar, ligue `Combat.capture.premiumAffectsChance`, mas isso seria pay-to-win, então não recomendo.
3. **Poção de sorte paga continua afetando captura e drops.** Já era assim nas rodadas 1-2. Vale rever, porque é o ponto mais perto de pay-to-win.
4. **Carga Mestra agora também cai de chefe** (0,5%), além de ser vendida.
5. **Todos os biomas estão abertos**, sem trava por nível. O nível dos selvagens já serve como "porta" natural.
6. **Luta de chefe é um jogador por vez.** Os outros esperam: o "Desafiar" some enquanto alguém luta. Coop de verdade fica para depois (`coopPlayers = 4` já está no config).
7. **Materiais de chefe ainda não têm uso.** Núcleo de Magma, Pérola de Lodo e Cristal Ancestral aparecem no Laboratório e ficam guardados para uma futura forja/fusão.
8. **Limite de Highlight.** Super raros e Mítico usam `Highlight`, e o Roblox desenha uns 31 por vez. Com muitos jogadores, alguns contornos podem não aparecer.
9. **Pasta `marketing/` não versionada.** Ela já estava no repositório e não foi tocada.

## Testes
- **`lune run tools/run_tests`:** 59 testes ok, 0 falharam. Cobrem:
  - fórmula de captura, premium sem efeito e super raro;
  - spawn com super raros;
  - tutorial;
  - cosméticos (comprar, equipar, slot errado, prune);
  - recibos com cosméticos;
  - validação do config;
  - layout do mundo (inclui o teste novo "selvagem não nasce na arena do chefe");
  - simulação de 200.000 chocas.
- **`stylua --check` e `selene`:** 0 erros e 0 avisos.
- **Playtest via MCP:**
  - **Tutorial.** Barreira e banner aparecem. A escolha do elemento choca 1 Comum. Porta abre, guia aparece e o acompanhante surge.
  - **Luta na Clareira.** Odds visíveis. A chance subiu de 43,9% para 95% (atordoado). A captura funcionou.
  - **Pacote Realeza simulado.** O laço por moedas foi comprado. Coroa, asas e rastro aparecem no acompanhante, na Bolsa e na prévia. O slot errado foi recusado.
  - **Rei Magma.** Derrota reseta o chefe. Vitória (com um slime de teste nv 80, só na sessão Mock) deu drop, removeu o chefe e mostrou "Rei Magma volta em 2:59".
  - **Output.** Sem erros do jogo. Só o aviso conhecido `rbxassetid://203785492`, que não é nosso.
- **Bugs achados no playtest e corrigidos:**
  - selvagens e chefes ficavam meio enterrados (pivô do modelo);
  - selvagens passeavam dentro da arena do chefe e "roubavam" o E;
  - placas das estações do laboratório apareciam do outro lado do mapa;
  - a Bolsa cobria o botão Laboratório;
  - o ícone ◂ aparecia como quadrado.
- **Não verificado:**
  - **Visual final da pistola na mão.** No fim da sessão o viewport 3D do Studio parou de renderizar: a GUI aparecia, mas o mundo ficou preto mesmo num Play novo, sem erros no Output. Por isso conferi a posição das peças numericamente. Vale olhar com os próprios olhos.
  - **Matriarca do Lodo e Guardião da Caverna em luta.** Os dois usam o mesmo código do Rei Magma.

## Como testar no Studio
Num Play novo o perfil Mock começa vazio, então você passa pelo tutorial.

1. **Tutorial.**
   - Tente sair pela porta: a barreira e o laço te devolvem.
   - Aperte E na Incubadora (ou clique em **Ovos**) e escolha um elemento: nasce um Comum desse elemento.
   - A porta abre e o feixe verde aponta para a Clareira.
2. **Luta e captura.**
   - Na Clareira, aperte E num selvagem para abrir o painel **Luta**.
   - Equipe a Pistola de Vácuo (tecla 1) e clique, ou use os botões de carga.
   - Veja a chance subir conforme o HP cai. Depois da vitória, o selvagem fica ATORDOADO com chance máxima por 25 s.
   - **Fugir da luta** encerra.
3. **Zonas e chances.** O menu embaixo à esquerda mostra a fórmula, o spawn de cada bioma, os super raros e os drops dos chefes.
4. **Chefes.**
   - Siga as trilhas até Vulcão, Pântano ou Caverna e aperte E (segure) em "Desafiar".
   - Com o time inicial você perde. Para testar a vitória, crie um time forte (vários slimes no time, ou suba o nível no perfil Mock).
   - Depois de vencer, a placa mostra a contagem.
5. **Bolsa e acompanhantes.**
   - Use "Acompanhar"/"Guardar" (até 3).
   - Num teste com 2 jogadores (Test > Clients and Servers), cada um vê os acompanhantes do outro.
6. **Ateliê.**
   - Use a bancada roxa no laboratório ou o botão **Ateliê**.
   - Escolha o slime, clique "Provar", depois compre com moedas ou use "Simular (Studio)" nos itens Robux e no Pacote Realeza.
   - Equipe e confira o acompanhante, a Bolsa e o frasco da prateleira.
7. **Auras.**
   - Use a Carga Super ou Mestra na captura para gravar Brilho ou Prisma.
   - Um Lendário/Mítico (super raro, ou drop Fada 4) mostra a aura de raridade junto.

**Antes de publicar:** troque os ids 2001–2010 de `Config/DevProducts.luau` pelos produtos reais criados no Creator Dashboard.
