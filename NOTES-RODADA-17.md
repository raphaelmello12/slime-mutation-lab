# Rodada 17: pity por ovo, celular, garantido por tempo e laboratório

Branch `feat/mvp-zona1`. Nada foi enviado (sem push). `assets/concepts/` e `marketing/` ficaram de fora de todos os commits.

## Commits

| Commit | Item | O que faz |
|---|---|---|
| `c4ec662` | 1 | Pity de choca por ovo, migração v7 justa e testes de exploit |
| `079ed86` | 5 | Raro garantido também por tempo de caça ativa (anti-AFK e anti-macro) |
| `aa3fe19` | 6 | Laboratório volta a encher em ~3 meses (regular) e lembrete de vender/fundir |
| `621a9e6` | 2 + 3 | Layout responsivo no celular e painel fora da lista de jogadores |
| `a86c54f` | P5 / P8 | Troca atualiza com apelido/treino; total do Mercado anda |
| `bd3ad66` | 4 | Verificações no Studio; placas do prêmio e faixas do topo |
| `fbdcbe5` | extra | Leaderstats e placar físico traduzíveis |
| (este) | docs | Relatórios, economia e estas notas |

**Verificações:**
- `lune run tools/run_tests`: **325 ok, 0 falharam** (eram 307);
- `stylua` e `selene`: limpos.

---

## O que mudou (simples)

### 1. Pity de choca por ovo
- Antes, um contador servia para todos os ovos. 249 Ovos da Clareira (que nunca dão Lendário) deixavam o 1º Ovo da Caverna sair Lendário garantido.
- Agora cada ovo tem o seu contador, e só conta o que aquele ovo pode sortear.
- Cada ovo mostra: "Garantido: Lendário+ em N".
- **Saves antigos:** o contador velho vai inteiro para o ovo **mais barato** que sorteia aquela raridade (Épico/Lendário → Abismo, Mítico → Ruínas).
  - Nada é duplicado.
  - Ninguém perde o progresso.
  - Ninguém ganha acesso a um ovo melhor.
  - Motivo completo: `docs/economia.md` 10.1.

### 2. Celular e PC: nada em cima de nada
- O jogo calcula a posição de cada peça pelo tamanho real da tela, já sem a barra do Roblox e sem o notch (`shared/HudLayout`).
- **Celular deitado em luta:**
  - Bolsa, Menu e Convidar somem;
  - a luta fica à esquerda;
  - a pistola fica à direita, com os botões Pistola e Aspirar embaixo dela (antes caíam em cima das cargas: P1).
- **Celular em pé:** tudo empilhado acima do joystick, com escala maior (antes os botões ficavam com ~17 px).
- **Painel lateral × luta:**
  - nunca se cobrem (P2);
  - se não cabem lado a lado, a luta vai para baixo e o painel termina acima dela.
- **Aviso, tutorial e evento** ficam empilhados e fora dos botões (P3).
- **Lista de jogadores do Roblox:** some enquanto um painel está aberto e volta quando ele fecha (item 3).

### 3. Garantido por tempo de caça
- O Lendário garantido vem com **75 derrotas** ou com **55 min de caça ativa**, o que vier primeiro (mínimo 25 derrotas).
- O Mítico vem com **300 derrotas** ou **3,5 h** (mínimo 100 derrotas).
- **AFK e macro não contam:**
  - o tempo só anda entre derrotas;
  - cada intervalo vale no máximo 150 s;
  - uma pausa maior que 5 min vale zero.

### 4. Laboratório
- +1 vaga por nível (antes, a cada 2 níveis).
- A expansão do armazém ficou mais barata e libera mais cedo.
- Perto de encher, aparece 1 aviso por sessão com o botão novo "⭐ Fundir repetidos".

### 5. Outros
- **P5:** a janela de troca atualiza quando um slime oferecido muda de apelido ou ganha IV no treino.
- **P8:** o "Você tem X moedas" do Mercado de Cargas acompanha cada moeda.
- **Tradução:** "Nível" e "Capturas" da lista de jogadores, e os títulos e rodapés do placar físico, entram na tabela de tradução (en: "Level", "Catches"...). A contagem da semana virou "⏳ 6d 22h", que vale em qualquer idioma.

---

## Números antes → depois

**Primeiro raro** (horas de caça ativa; 1, 10 e 30 jogadores dão o mesmo por jogador):

| Derrotas/h | 1º Lendário | 1º Mítico | Lendários/h |
|---|---|---|---|
| 40 | 1,8 h → **57 min** | 7,7 h → **3,6 h** | 0,67 → 1,17 |
| 60 | 1,2 h → **56 min** | 5,2 h → **3,6 h** | 0,98 → 1,25 |
| 80 | 53 min → 53 min | 3,9 h → 3,5 h | 1,29 → 1,33 |
| 95 | 45 min → 45 min | 3,3 h → 3,3 h | 1,52 → 1,52 (sem mudança) |

**Laboratório cheio pela 1ª vez** (regular, 1,5 h/dia): **dia 18–20 → dia 95**.
- Os outros perfis agora: hardcore dia 13, AFK dia 223, pagante dia 102; o casual não enche.
- 0 capturas perdidas.

**Moedas por hora do regular:**

| Faixa | Rodada 13 | Rodada 17 |
|---|---|---|
| nv 20-50 | 74.201 | 80.979 |
| nv 50-100 | 179.937 | 152.118 |

Ficou igual à rodada 15 (81.036 / 153.402). A economia não inflou. Em `simulate_economy`, todas as faixas ficaram em ±3%.

Detalhes: `docs/RELATORIO-SIMULACAO.md` (topo) e `docs/economia.md` seção 10.

---

## O que foi testado DE VERDADE no Studio (MCP)

### Layout (Device Simulator, em Play, com luta de verdade)

| Aparelho | Área da interface | Escala | Resultado |
|---|---|---|---|
| Galaxy A06 deitado | 705×280 | 0,85 | Luta compacta à esquerda; pistola e botões à direita; luta acima do joystick; aviso embaixo entre joystick e pulo. 0 sobreposições. |
| iPhone 13 deitado (notch) | 749×330 | 0,85 | Luta 463 px à esquerda; botões embaixo do HUD. 0 sobreposições. |
| iPhone 16 Pro Max em pé | 439×800 | 1,05 | Tudo empilhado. Com luta + Armazém aberto: painel em cima, luta embaixo e lista de jogadores escondida. 0 sobreposições. |
| iPad 10ª geração deitado | 1179×761 | 1,00 | Luta embaixo, entre o joystick e o pulo. 0 sobreposições. |
| PC 1280×720 | 1279×662 | 0,87 | Luta entre o menu e o painel lateral; "Fechar" visível; lista de jogadores escondida com o painel aberto. |

Conta de sobreposição feita com `AbsolutePosition` das peças, incluindo o pulo e o joystick do Roblox.

Problemas achados nas medições e corrigidos na hora:
- laço de recálculo da luta;
- grade do Menu passando da borda em pé;
- Bolsa aberta 12 px em cima do menu no PC;
- tutorial cobrindo o botão da pistola no A06;
- luta embaixo do joystick.

Os testes em Lune cobrem **28 celulares/tablets × em pé/deitado × com/sem notch e 6 tamanhos de PC**.

### Verificações que estavam "CR"
- **Pistola × interface (PC):**
  - segurar no texto da luta e clicar na Bolsa com um selvagem atrás **não dispara**;
  - no mundo, aspirar e lutar funcionam.
- **Anti-azar:**
  - a 75ª derrota fez nascer o Lendário garantido, reservado para mim;
  - saí do jogo (Kick) e a reserva sumiu em **1,1 s**.
- **Rede ruim:** com 350 ms de jitter, 0,5% de perda e ping de ~550 ms:
  - segurar Aspirar até o fim **capturou**;
  - soltar no meio não gastou carga.
  - A rede do Studio voltou para 0 no fim.
- **"Placa preta" do prêmio:**
  - era a captura do MCP: a camada 3D inteira sai preta, mesmo sem a placa;
  - a placa em si está certa (vi em 2D);
  - achei e corrigi outro bug: a placa do prêmio encavalava na do título de longe.
- **Tradução:** o tradutor en-us do jogo devolve "Level", "Catches", "Strongest Slime", "All-time" etc.

### O que NÃO deu para testar pelo MCP
- 2 contas ao mesmo tempo (o MCP abre só 1 cliente);
- a placa do prêmio em 3D (a imagem 3D sai preta);
- a lista de jogadores em inglês (não consigo forçar o idioma do Studio pelo MCP).

---

## O que o Raphael deve testar à mão (curto)

1. **Placa do prêmio em 3D:** com um prêmio ativo, olhe o personagem de perto e de ~30 studs. A placa dourada fica logo acima do título, sem encavalar.
2. **2 contas (Team Test):**
   - A força o Lendário (`rareHunt.Lendario = 74`) e sai sem capturar;
   - B consegue lutar com ele na hora;
   - A volta: a próxima derrota faz nascer o garantido de novo.
3. **Celular de verdade** (se tiver um à mão), deitado e em pé: entre numa luta, abra o Armazém no meio e gire o celular. Nada pode ficar em cima de nada.
4. **Inglês:** no Studio, em *Test → Language*, escolha English. A lista de jogadores deve mostrar "Level / Catches", e o placar físico os títulos em inglês.
5. **Garantido por tempo:** cace devagar (~40 derrotas/h) por 1 h. O Lendário garantido deve aparecer perto de 55–60 min. A aba Zonas mostra "ou ~N min caçando".
6. **Ovos:** em um save antigo com pity alta, veja se o "Garantido em N" apareceu no Ovo do Abismo/Ruínas, e não em todos os ovos.
