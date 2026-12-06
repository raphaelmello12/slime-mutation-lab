# Rodada 12: correções do playtest do Raphael

Branch `feat/mvp-zona1`. Nenhum push.

**Testes:** `lune run tools/run_tests` → **250 ok, 0 falharam** (238 + 12 novos em `tools/round12_tests.luau`). `stylua` e `selene` limpos (0 erros, 0 avisos).

## Commits

| Commit | O quê |
|---|---|
| `2361068` | Limite de slimes: venda com laboratório cheio, Depósito, vagas por nível, venda em massa |
| `58aceef` | Lendário/Mítico "shiny": sem vaga fixa, troca rara no nascimento normal |
| `1f2de74` | Nível das áreas: placas de cadeado, barreira vermelha, próxima área, celebração |
| `db071b4` | Pistola: mirar e clicar para lutar, segurar para aspirar, seletor de cargas, melhorias |
| `b04d742` | Testes da rodada 12 |

Obs.: alguns arquivos mexem em mais de uma área (por exemplo, o `WorldService` tem o Lendário shiny, a placa dos portais e a busca de selvagem da pistola). Eles foram para o commit da área principal.

---

## 1. Pistola no centro da caça

**Como fica para o jogador**
- Com a pistola na mão, **mire e clique no slime** para começar a luta. O alcance começa em 30 studs. O **servidor confere** a distância (com folga de 8 studs) e se outro jogador já está lutando com aquele slime. Apertar E no slime continua funcionando.
- Quando o slime cai **atordoado**, a pistola é **equipada sozinha**. **Segure o clique (ou o toque)** no slime: aparece o feixe na cor da carga (com o brilho da pele da pistola) e uma barra de progresso. Leva 2 s.
  - **Soltar antes cancela e a carga NÃO é gasta.**
  - O servidor mede o tempo com o relógio dele. Se o cliente tentar "concluir" antes do tempo, é recusado.
  - A chance continua calculada no servidor, como antes, e a animação de captura da rodada 10 continua.
- **Seletor de cargas** compacto na HUD da pistola (canto inferior direito): teclas **1–4** no PC, botões pequenos no celular. Mostra a chance de cada carga contra o slime atual. Os botões grandes de carga da tela de luta saíram.
- **Celular:** botão grande **"🌀 Aspirar"** (segurar), sem precisar mirar.
- **Q** guarda/equipa a pistola. A HUD da pistola some quando um painel está aberto, para não cobrir o painel.
- **Melhorias da pistola** (painel Melhorias, com moedas):
  - **Alcance:** +4 studs por nível, 8 níveis, de 600 moedas (×1,75 a cada nível), a partir do nv 3.
  - **Aspiração rápida:** −0,2 s por nível (mínimo 1 s), 5 níveis, de 900 moedas (×2), a partir do nv 5.
  - A Precisão antiga (+chance, com teto) continua na Loja.
- Textos e tutorial: "Mire e clique no slime para lutar… segure o clique nele para aspirar".

**Arquivos:** `shared/GunRules` (regras puras: alcance, tempo, validações), `client/PistolClient` (novo), `server/BattleService` (remote `Pistola`: lutar/aspirar/soltar/concluir), `Config/Gun`.

## 2. Nível das áreas claro

- Placa grande **"🔒 Nível X necessário"** na entrada de cada área, no meio de cada parede da barreira, nos portais e nos pontos de viagem. A placa **some para quem já tem o nível**.
- **Barreira vermelha translúcida** (antes era quase invisível). Fica invisível para quem já liberou.
- Ao encostar: **"🔒 Você precisa ser nível 8 para entrar em Vulcão (você é nível 2). Faltam 2.690 XP: lute, capture e faça missões."**
- Mapa (Zonas) e Viagem mostram as áreas travadas com cadeado e nível, em vermelho.
- HUD: linha **"Próxima área: Vulcão no nível 8 · faltam 2.690 XP"** com barra, embaixo da barra de nível.
- Dica (aparece uma vez) depois da 1ª captura, explicando que subir de nível libera áreas.
- Ao liberar: faixa **"🔓 Nova área liberada: <Zona>!"**, som e **seta verde** do personagem até a entrada por 1 minuto.

## 3. Lendário e Mítico sem lugar fixo ("shiny")

**O que mudou**
- Acabou o super raro fixo ou garantido: a vaga secreta não tem mais bônus, e o canto escondido que ficava com o mesmo slime parado agora **sorteia de novo depois de 10 min sem ninguém lutar**. Os chefes não mudaram.
- Cada slime normal que nasce tem uma chance baixa de ser **trocado por um Lendário ou Mítico daquele bioma** (elemento principal ou secundário), no mesmo ponto.
- **Chance por nascimento** (`Config/Hunting.wildRare`): Lendário **1/600**, Mítico **1/3.500**, divididas por **(jogadores no bioma)^0,7**. O aviso vai para todo mundo no bioma; sem essa divisão, 30 jogadores na Clareira veriam um Lendário a cada ~40 min.
  - Canto escondido ×12. A sorte (poções, passes, tônico, Sorte do Servidor) usa o **teto combinado da rodada 10** (×8). Teto final por nascimento: 5% e 1%.
  - Comecei de 1/1.500 e 1/8.000, como foi pedido, mas sozinho isso dava **13 h** até o 1º Lendário e **70 h** até o 1º Mítico, longe da meta. Por isso baixei para 1/600 e 1/3.500 e coloquei a divisão por lotação.
- Ao nascer: luz, coluna de luz e "★" **visíveis de longe** (450 studs). **Som e aviso só para quem está no bioma**. A trava de luta é a mesma de antes.

**Simulação** (`lune run tools/simulate_legendary`, 70% do tempo caçando):

| Cenário | Sorte | 1º Lendário visto | 1º Mítico visto |
|---|---|---|---|
| 1 jogador (Clareira) | x1 | **5,3 h** | **30,9 h** |
| 1 jogador | x2 | 2,6 h | 15,4 h |
| 10 espalhados | x1 | 5,6 h | 32,8 h |
| 10 na Clareira | x1 | 4,0 h | 23,4 h |
| 30 espalhados | x1 | 4,9 h | 28,4 h |
| 30 na Clareira | x1 | 3,2 h | 18,4 h |
| 30 na Clareira | x2 | 1,6 h | 9,2 h |

Meta: Lendário em 3–6 h e Mítico em 20–40 h. Com sorte x1, só "30 na Clareira" fica um pouco abaixo (18 h para o Mítico).

**Coerência**
- A captura do Lendário selvagem era 0,3% com pity 350, impossível com tão poucos aparecendo. Agora o selvagem raro tem captura **própria**: Lendário **7%** (pity em 6 tentativas) e Mítico **3,5%** (pity em 8). Continua abaixo do Comum (8%), e os testes antigos de "raro não é mais fácil que Comum" foram ajustados para essa regra.
- Ovos e mutação não mudaram: ~45 ovos até o 1º Lendário e ~300 até o 1º Mítico, como na rodada 11. Ver um Lendário selvagem é mais rápido, mas capturá-lo custa várias lutas.
- `simulate_stars`: Lendário (Ancestrálio) até 5★ fica em ~367 dias grátis e ~203 dias com carga premium em todo arremesso (1,8× mais rápido).

## 4. Limite de ~20 slimes

**Por que vender falhava com o laboratório cheio:** a **trava de troca de 24 h** era aplicada também à venda, e toda captura ou chocagem nova recebia essa trava. Com o laboratório cheio de slimes recentes, nada podia ser vendido, e o jogador ficava preso. **Correção:** a trava de 24 h na venda agora vale **só para slime comprado com Robux**. Vender e soltar sempre funcionam com o laboratório cheio, respeitando favorito, cadeado e time. O último slime do laboratório continua protegido.

**Novidades**
- Contador **"Slimes 24/25"** sempre visível na HUD e no Armazém: **amarelo** quando faltam 3 vagas ou menos, **vermelho "CHEIO"** quando lotado.
- **Depósito** (60 vagas). No pedido aparece como "armazém", mas "Armazém" já é o nome do painel do inventário, então usei Depósito.
  - **Captura com o laboratório cheio vai para o Depósito**, em vez de se perder. Aviso na 1ª vez da sessão.
  - No Armazém, as abas **Laboratório / Depósito** e os modos **Guardar, Trazer, Vender e Soltar** com seleção múltipla.
  - Slime do Depósito não luta nem fica na prateleira. Dá para vender e soltar direto de lá.
- Janela **"Laboratório cheio"** (na captura e no ovo) com os botões **Vender ao NPC**, **Soltar**, **Guardar no Depósito** e **Aumentar espaço**.
- **Mais espaço:**
  - **+1 vaga a cada 2 níveis** de jogador (até +40). Funciona em saves antigos.
  - **Armazém Ampliado** (moedas, +5 vagas por nível): agora a partir do **nv 3** (antes nv 8), custando **1.500** (×1,8 a cada nível); antes eram 5.000 (×1,7).
  - Nenhuma opção nova em Robux. O passe de espaço que já existia continua tendo equivalente grátis (níveis e moedas).
- **Venda em massa:** no Comprador, atalhos **"Todos os Comuns"**, **"Abaixo de 1★"** e **"Abaixo de 2★"**, com confirmação. No Armazém, o modo Vender/Soltar tem os mesmos atalhos. **Nunca entram favoritos, cadeados nem o time.** Slimes do Depósito também aparecem no Comprador.
- Dica (uma vez) quando o laboratório fica quase cheio, explicando o que fazer.

## Economia (`simulate_economy`, antes → depois)

Com as melhorias da pistola compradas e as vagas por nível:

| Perfil | nv20 / nv50 (dia) | Moedas/h nv 1-20 | Saldo final |
|---|---|---|---|
| casual 1 h/dia | 21 / 150 → 21 / 150 | 6.688 → 6.930 | 213 mil → 180 mil |
| 3 h/dia | 7 / 50 → 7 / 50 | 3.609 → 3.794 | 348 mil → 319 mil |
| AFK | 21 / 150 → 21 / 150 | 9.986 → 10.196 | 520 mil → 499 mil |
| pagante | 7 / 50 → 7 / 50 | 14.646 → 9.750 | 736 mil → 624 mil |

- O ritmo de nível não mudou. Ninguém acumula moedas (gasto de 94–100% em todas as fases).
- A pistola é um dreno pequeno: ~100 mil moedas para comprar tudo, que um jogador de 3 h/dia completa por volta do nv 50. Se quiser um dreno maior, é só subir `baseCost` em `Config/Gun`.
- O pagante gasta mais cedo no Armazém Ampliado (que ficou mais barato e libera antes), por isso as moedas/h dele caíram no nv 1-20.

---

## Playtest no Studio (via MCP)

O Studio estava em Edit (sem ninguém jogando). Sincronizei com `SincronizarRepo` (9 criados, 43 atualizados), dei Play e no fim parei o Play, voltando para Edit. Perfil de teste: tutorial feito, 24 slimes (laboratório 25).

1. HUD: **"Slimes 24/25" em amarelo**, linha **"Próxima área: Vulcão no nível 8 · faltam 2690 XP"** e texto novo do tutorial. ✔
2. Pedi a luta de longe: **"Longe demais…"** ✔. A 12–15 studs: a luta começou ✔.
3. Vitória → slime **atordoado**, pistola **equipada sozinha**, HUD com cargas [1]–[4] e chance ✔.
4. Segurei 0,5 s e soltei: **"Você soltou: a carga não foi gasta."** (continuou ×5) ✔. Segurei de novo: **"Capturado! Gelatino foi aspirado para um frasco."** em 2,2 s ✔.
5. Laboratório 25/25 com a captura recém-feita (que antes ficava travada 24 h): **vendi 3, incluindo ela** ✔ → "Slimes 22/25".
6. Enchi de novo: **"Slimes 25/25 CHEIO" em vermelho** ✔. Guardar 2 no Depósito ✔, trazer 1 ✔.
7. A janela de laboratório cheio apareceu com os 4 atalhos. "Guardar no Depósito" abriu o Armazém no modo Guardar, com as abas Laboratório 24/25 e Depósito 1/60 ✔.

**Achados e corrigidos durante o playtest**
- Guardar um slime do time automático mostrava "não podem ser **excluídos**". Agora mostra a mensagem certa: tirar do time antes de guardar.
- A HUD da pistola cobria o canto do painel aberto. Agora ela some com o painel aberto.
- `Config.Storage` não chegava ao jogo (o `Index.build` só copia chaves conhecidas). Os testes da rodada 12 pegaram isso, e foi corrigido.

## O que o Raphael precisa testar

1. **Pistola no PC:** mirar e clicar em um selvagem para lutar; de longe deve aparecer "Longe demais". Com ele atordoado, segurar o clique até capturar; soltar no meio não pode gastar a carga. Testar as teclas 1–4 e o Q.
2. **Pistola no celular** (Device Simulator ou celular real): tocar no slime para lutar; botão "🌀 Aspirar" segurando; cargas nos botões pequenos no canto superior direito. Conferir se nada cobre os controles.
3. **Pele da pistola:** com uma skin equipada, o brilho do feixe deve ter a cor dela.
4. **Melhorias → Alcance / Aspiração rápida:** comprar e ver o alcance (studs) e o tempo de aspirar mudarem.
5. **Áreas:** com nível baixo, ir até a barreira do Vulcão: placa grande, parede vermelha e mensagem ao encostar. Subir de nível (StudioDebug `patch` com `xp`) e ver "Nova área liberada!", a seta verde e a placa sumir.
6. **Laboratório cheio:** capturar com 25/25 → o slime vai para o Depósito, com aviso. Tentar chocar ovo cheio → janela com os 4 botões.
7. **Venda em massa:** Comprador → "Todos os Comuns" e "Abaixo de 1★"; Armazém → Vender/Soltar com os atalhos. Favoritos, cadeados e o time não podem entrar.
8. **Lendário shiny:** difícil de ver por acaso. Para forçar, subir temporariamente `wildRare.chance.Lendario` (por exemplo, para 0,2) no Studio e conferir o farol de longe, o som e o aviso **só para quem está no bioma**.
9. **Save antigo:** entrar com um save real e conferir as vagas por nível (+1 a cada 2 níveis) somadas ao `maxSlots`.

## Ferramentas

- `tools/round12_tests.luau`: regras puras da rodada (Depósito, venda e soltura com laboratório cheio, validações da pistola, melhorias, áreas, dicas, Lendário shiny, pity).
- `tools/simulate_legendary.luau`: Lendários/Míticos vistos por hora com 1, 10 e 30 jogadores.
- `tools/simulate_economy.luau`: agora compra as melhorias da pistola e soma as vagas por nível.
