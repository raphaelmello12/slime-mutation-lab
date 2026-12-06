# Rodada 14: Lendário e Mítico por jogador (aparecem mais, captura mais difícil)

Branch `feat/mvp-zona1`. Nada foi enviado (sem push). `assets/concepts/` e `marketing/` ficaram de fora.

O relatório completo para o analista está em **`docs/RELATORIO-SIMULACAO.md`**.

## Commits

| Commit | O que faz |
|---|---|
| `8fa1a2a` | Raros por jogador: sorteio + anti-azar, reserva, captura 4%/2% com pity 35/60, raro não foge, luta vencível, avisos, UI |
| `f27490f` | Testes da rodada 14 e simulações (raros, lutas, jornada completa) |
| (este) | Tempo extra do raro após a luta, docs, saídas das simulações e estas notas |

**Verificações:**
- `lune run tools/run_tests`: **277 testes ok, 0 falharam** (13 novos em `tools/round14_tests.luau`);
- `stylua` e `selene`: limpos.

---

## 1. Como ficou

**Aparição** (dois sistemas somados, como você pediu):

1. **Sorteio do bioma.** Cada slime que você derrota renasce. Com 1/150 ele volta como Lendário e com 1/750 como Mítico daquele bioma, perto de você.
   - Não divide mais pelos jogadores. Mais gente derrotando = mais raros no servidor.
   - Só o renascimento depois de derrota sorteia. Se todo nascimento sorteasse, correr em círculo pelo mapa viraria farm de raro.
2. **Anti-azar individual.** Ao chegar em **75 derrotas suas sem Lendário**, nasce um garantido perto de você. Para o Mítico são **300 derrotas**.
   - O contador fica salvo no perfil.
   - AFK não conta.

**Reserva:** o raro que nasce para você fica **reservado por 75 s**. A placa mostra "🔒 seu nome 0:45" e depois "LIVRE". Ninguém mais consegue começar a luta durante a reserva.

**Avisos:**
- **Mítico:** o servidor todo recebe.
- **Lendário:** só você e quem está a até 60 studs.
- **Farol de luz:** todos veem de longe.
- **Captura de Lendário selvagem:** vai só para o chat; o banner fica com o Mítico.

**Captura** (mais difícil e 100% individual):

| | Lendário | Mítico |
|---|---|---|
| Chance por tentativa (Básica, atordoado) | 4% (era 7%) | 2% (era 3,5%) |
| Garantido | na 35ª tentativa sua | na 60ª |
| Média de tentativas, Básica / Boa | ~19 / ~16 | ~35 / ~30 |

- **O pity é seu, salvo por raridade.** Ele não perde o progresso se o raro sumir ou se você sair, e nada que outro jogador faça mexe nele (testado com 2 jogadores).
- **A tela de luta mostra "🛡 Garantido em N".** O painel Zonas tem o cartão "★ Seus raros", com as derrotas até o próximo garantido e as tentativas até a captura garantida.
- **O raro NÃO foge ao falhar.**
  - Ele fica atordoado 60 s, e o tempo renova a cada tentativa e a cada compra de cargas.
  - Se você fugir, perder ou o tempo acabar, ele acorda e volta a andar.
  - Livre, ele dura 8 min, mais pelo menos 2 min depois de cada luta. Nunca some durante a luta.
- **Sem carga no meio da luta:** "Comprar mais" na própria luta, e as Básicas grátis continuam valendo.

**Luta vencível:** o raro agora luta com força proporcional aos normais do bioma (HP efetivo ×2,5, dano ×1,5). A dificuldade fica na captura.

**Onde mexer:**
- `Config/Hunting.wildRare`: chance, anti-azar, reserva, tempo de vida, tetos e avisos;
- `Config/Hunting.superRare`: `captureBase`, `capturePity` e `fight`.

---

## 2. Simulação (raros por jogador, horas de caça ativa, Básica)

| Cenário | Lendários/h por jogador | Míticos/h por jogador | 1º Lendário visto / capturado | 1º Mítico visto / capturado | Tentativas por Lendário / Mítico | Pior intervalo Lendário / Mítico |
|---|---|---|---|---|---|---|
| 1 jogador (96 lutas/h) | 1,54 | 0,37 | 38 / 40 min | 3,2 / 3,3 h | 19 / 35 | 58 min / 3,4 h |
| 1 jogador (77 lutas/h) | 1,25 | 0,30 | 48 / 49 min | 4,0 / 4,0 h | 19 / 35 | 1,2 h / 4,2 h |
| 10 jogadores | 1,51 | 0,36 | 39 / 41 min | 3,3 / 3,4 h | 19 / 35 | 59 min / 3,5 h |
| 30 na Clareira | 1,51 | 0,36 | 48 / 48 min | 3,3 / 3,3 h | 19 / 35 | 60 min / 3,5 h |

- **No servidor:** 30 jogadores fazem ~45 Lendários e ~11 Míticos por hora. Ficam ~3 raros vivos por vez no bioma mais cheio (teto de 8).
- **Custo por raro:** ~230 moedas em Básicas por Lendário e ~420 por Mítico. 15 min de caça no começo rendem 525–658 moedas.
- **Jornada completa** (`docs/sim/jornada-r14.md`): 5 perfis do nv 1 ao fim, com linha do tempo, moedas por fonte, tédio e travas. Os detalhes estão no relatório.

---

## 3. O que achei e corrigi

1. **Raros eram invencíveis.** Achado no playtest e confirmado com `tools/simulate_rare_fights`.
   - Um Lendário da Clareira vencia o time inicial em segundos.
   - Até Épicos 2-3★ perdiam para quase todos os raros, e para os Míticos perdiam 100%.
   - Corrigido com `Battle.rareWildScale`.
2. **Avisos viravam spam:** ~53 por hora com 30 jogadores na Clareira. Agora ~21 por hora.
3. **Canto escondido virava farm** com ×2 (~2× mais Lendários). Agora ×1.
4. **Textos:**
   - "Ele acorda e foge" virou "volta a andar" para o raro;
   - "LENDáRIO" ficou "LENDÁRIO" na placa;
   - painel Zonas atualizado;
   - placa "LIVRE" corrigida.
5. **Raro que saía de uma luta longa podia sumir na hora.** Agora ganha pelo menos 2 min depois de cada luta.

## 4. Pendências de design (não mudei; detalhes no relatório)

- **A2. Inicial fraco na Clareira:** sozinho, o inicial de Água vence 31% das lutas e o de Elétrico, 15% (Fogo vence 94%).
- **A3. Economia infla com raros na prateleira:** de +37% a +111% de moedas por hora ativa no nv 20-100. Sugestão: frascos de Lendário/Mítico 55/140 → ~30/70.
- **M2. Ritmo real de lutas por hora (40 ou 77):** com 40, o Mítico demora ~8,5 h. Se o playtest mostrar ~40 derrotas/h, baixe `antiAzar` para ~40 / 160.
- **M3. Lendário sai antes do 1º Raro/Épico.**
- **M4. Fim de jogo sem novidades** por centenas de horas.

---

## O que o Raphael deve testar

1. **Lendário garantido:** no Studio, `StudioDebug:Invoke("patch", { fields = { rareHunt = { Lendario = 74, Mitico = 0 } } })` e vença 1 selvagem. Confira:
   - o Lendário nasce perto;
   - o aviso "É seu";
   - a placa com relógio e depois "LIVRE".
2. **Mítico garantido:** `Mitico = 299`. O aviso chega para o servidor todo.
3. **Falhar a captura várias vezes:** "Garantido em N" desce, o tempo atordoado volta a 60 s e o raro não foge.
4. **"Comprar mais" com o raro atordoado:** o tempo renova.
5. **Fugir, se afastar ou sair do jogo:** o "Garantido em" continua de onde parou, inclusive com DataStore ligado.
6. **Team Test com 2 contas:**
   - a segunda não consegue lutar com o raro reservado da primeira;
   - o pity e o anti-azar de uma não mudam com o que a outra faz.
7. **Luta contra o raro com um time de ~3 h:** diga se ficou fácil ou difícil demais. O ajuste fica em `superRare.fight`.
8. **Conta nova com Água ou Elétrico:** veja quanto perde na Clareira (A2).
9. **Ritmo real:** em 30 min de caça, conte quantas derrotas faz (M2).
10. **Prateleira:** depois de alguns Lendários, veja se a renda por minuto ficou alta demais (A3).
