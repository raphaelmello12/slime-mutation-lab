# Rodada 13: cargas com aura, mercado de cargas e economia por nível

Branch `feat/mvp-zona1`. Nada foi enviado (sem push).

## Commits

| Commit | O que faz |
|---|---|
| `b1be87a` | Cargas com aura: uma carga que você tem funciona em qualquer nível |
| `70193da` | Economia por nível: moedas pelo nível do selvagem e da zona, venda por nível, cargas mais baratas, AFK menor |
| `5839cb6` | Mercado de cargas: vendedor, painel, botão "Comprar mais" na luta, cargas grátis, dica no tutorial |
| `402e2e1` | Simulação, testes e `docs/economia.md` |
| (este) | Estas notas |

Verificações:
- `lune run tools/run_tests`: **264 testes ok, 0 falharam**;
- `stylua` e `selene`: limpos (0 erros, 0 avisos).

---

## 1. Cargas e frascos com aura não funcionavam

### Causa

O servidor exigia o nível da carga na hora de **usar**, e não só na hora de comprar:
- Carga Super: nível 12;
- Carga Mestra: nível 25.

Quem ganhava essas cargas antes desse nível, num pacote Robux, chefe, missão, treinador ou pity, tinha a carga no contador (xN). Só que, ao aspirar, o servidor recusava com "Essa carga ainda não libera no seu nível.". A carga não era gasta, a aura nunca saía, e parecia que a carga "não funcionava".

Esse bloqueio vinha da rodada 7/10 e continuou quando a rodada 12 passou a captura para a pistola. Ele está em `shared/GunRules.aspireStartDeny`.

### Correção

- O nível agora só limita a **compra com moedas**. Uma carga que você tem funciona sempre. O servidor só recusa uma carga que não existe (`bad_charge`).
- A chance e a aura agora saem de uma única função, usada tanto pela tela quanto pelo servidor: `Capture.chargeChance` e `Capture.auraFor`. Assim, a chance mostrada é a chance aplicada.

### Teste no Studio (playtest real até "Capturado!", com o jogador no nível 1)

| Carga | Chance mostrada = chance do servidor | Contador | Resultado |
|---|---|---|---|
| Básica | 8% | baixou 1 | capturou, sem aura |
| Boa | 10,8% | baixou 1 | capturou, sem aura |
| Super (nv 12, usada no nv 1) | 15,2% | baixou 1 | capturou com aura **Brilho** |
| Mestra (nv 25, usada no nv 1) | 20% | baixou 1 | pity 29 → "captura garantida", capturou com aura **Prisma** |
| Pacote Robux simulado (`pacote_cargas_super`) | — | +5 | funcionou no nível 1 |

- A aura aparece no inventário (snapshot), no frasco da prateleira e no slime seguidor (brilho no mundo).
- A troca usa o mesmo campo `aura` do slime, que não mudou.
- O "captura garantida em N tentativas" contou e garantiu a captura.

---

## 2. Mercado de cargas com moedas

- **Vendedor de Cargas (NPC):**
  - um fica do lado de fora da porta do laboratório, à esquerda de quem sai do spawn;
  - mais um ao lado de cada ponto de viagem ✈ (14 no total);
  - placa "💰 Cargas (moedas)" e prompt "Comprar cargas".
- **Painel "💰 Cargas"**, que também fica no menu:
  - seções separadas "💰 Cargas com moedas (base do jogo)" e "💎 Cargas premium";
  - botões x1 / x10 / x50, com o preço e o desconto;
  - "Usar na pistola";
  - nas premium, um atalho para os pacotes Robux.
- **Na luta:** com 3 cargas ou menos, aparece "💰 Comprar mais (moedas): 10 Básicas por 135" e o botão "💰 Mercado de Cargas".
- **Nunca travado:** com 0 cargas e 0 moedas, o jogador ganha **5 Básicas grátis**, no máximo a cada 3 min. A entrega é automática quando o selvagem cai atordoado; também há um botão no Mercado.
- **Tutorial:** depois de chocar o primeiro ovo, a mensagem aponta o vendedor. A primeira dica depois do tutorial explica onde comprar.
- **Loja do laboratório:** a placa virou "💎 Loja (Robux e pistola)", para não confundir com o Mercado.

**Preços:**

| Carga | x1 | x10 | x50 |
|---|---|---|---|
| Básica | 15 (antes 20) | 135 (−10%) | 600 (12 cada, −20%) |
| Boa | 40 (antes 90) | 360 | 1.600 |
| Super / Mestra | 2.500 / 15.000 (iguais) | com desconto | com desconto |

**15 min caçando no nível 1-10** rendem 525–658 moedas, ou seja **43–54 Básicas**. Antes eram 19–23.

Testado no Studio:
- cliques reais no x10 do painel compraram (11 → 21 cargas, 585 → 450 moedas);
- "Comprar mais" na luta comprou (2 → 12);
- o servidor recusou:
  - x50 sem moedas;
  - x7 (quantidade que não existe);
  - Super abaixo do nível 12;
  - "grátis" com cargas no bolso.

---

## 3. Economia por nível

- **Vitória contra selvagem:** toda vitória paga 12 × (1 + 0,1 × (nível − 1)). O drop de moedas agora é um bônus de +50%.
- **Nível do selvagem:** nível da zona + raridade. Fica entre 12 moedas (Clareira) e 83–97 (Planalto) e aparece na luta como "Nv X".
- **Derrota contra selvagem:** paga 25% da vitória. Fugir não paga.
- **Chefes:** pagam mais por zona (×1,75 na zona 2 … ×3,25 na zona 4).
- **Treinadores:** já escalavam por zona, então não mudaram.
- **Venda ao Comprador:**
  - agora sobe com o nível do jogador: +1% por nível, teto ×1,5;
  - as bases caíram para não virar farm (Comum 90 → 65 … Mítico 5.500 → 4.000);
  - um Comum no nível 51 ou mais vende por ~95.
- **Frascos com a farm AFK ligada:** 25% → 12%.
- **Onde mexer:** `src/shared/Config/Economy.luau`, que concentra tudo isso. Detalhes em `docs/economia.md`, seção 7.

### Simulação (mediana de 6 rodadas, 4 perfis)

**Moedas por hora ativa** (rodada 12 → rodada 13):

| Perfil | nv 1-10 | nv 10-20 | nv 20-50 | nv 50-100 |
|---|---|---|---|---|
| casual 1 h/dia | 3.268 → 4.028 | 7.986 → 9.677 | 35.287 → 40.603 | 92.870 → 107.733 |
| 3 h/dia | 2.354 → 2.962 | 3.688 → 6.630 | 29.795 → 41.270 | 111.068 → 122.201 |
| AFK 8 h | 3.527 → 4.311 | 10.000 → 14.858 | 51.395 → 54.898 | 106.926 → 107.944 |
| pagante | 5.067 → 7.908 | 18.216 → 22.107 | 86.558 → 97.415 | 306.458 → 305.538 |

**% do disponível gasto por dia** (meta 70–90%):

| Perfil | nv 1-10 | nv 10-20 | nv 20-50 | nv 50-100 |
|---|---|---|---|---|
| casual | 75% | 79% | 77% | 74% |
| 3 h | 95% | 83% | 80% | 72% |
| AFK | 83% | 79% | 61% | 48% |
| pagante | 98% | 82% | 75% | 73% |

- **A hora AFK vale 15–22% da hora ativa.** Antes eram 21–35%.
- **Lutas sem carga:** 0,6–0,9% → **0%**.
- **Ninguém acumula:** o saldo fica abaixo de 1 dia de renda em todas as faixas.
- **Fora da meta:**
  - 3 h e pagante no nível 1-10 gastam 95–98%. A fase dura 2 dias, e ninguém fica sem carga.
  - AFK no nível 20-100 gasta 48–61% por dia. A renda dele é quase toda passiva, e o que vale gastar (Tônico, cargas) só serve caçando. Mesmo assim ele gasta 100% do que ganha na fase, com um dia de atraso.
  - Se quiser apertar: baixe `Config/Engagement.afk.flaskFactor`.
- **Saídas completas:** `docs/sim/economia-r13.md` e `docs/sim/economia-r12.md`.

---

## O que o Raphael deve testar

1. **Cargas premium em nível baixo:** com uma conta nova, ganhe ou compre Super/Mestra (pacote Robux de teste ou chefe) e capture no nível 1–5. A carga tem que ser gasta e o slime tem que sair com Brilho/Prisma, visível:
   - no inventário;
   - na prateleira;
   - seguindo você;
   - numa troca com outra conta.
2. **Chance e contador:** a chance da tela de luta muda ao trocar de carga, e o xN baixa 1 por aspiração. Soltar antes de completar não gasta.
3. **Vendedor:**
   - ache o da porta do laboratório e o de 2–3 pontos de viagem;
   - veja se a placa está legível e se ele não atrapalha a passagem.
4. **Painel de cargas:**
   - compre x1, x10 e x50 e confira moedas e contador;
   - os botões sem moedas suficientes ficam cinza;
   - Super aparece com 🔒 abaixo do nível 12.
5. **"Comprar mais" na luta:** com 3 cargas ou menos, clique no botão de verdade (com o mouse). Confira que ele **não dispara a pistola** nem solta o slime. No teste automático, o clique da ferramenta às vezes passava pelo painel e acertava o mundo, então vale confirmar à mão.
6. **Cargas grátis:**
   - zere cargas e moedas e atordoe um selvagem; devem chegar 5 Básicas;
   - tente de novo antes de 3 min: o painel mostra a espera.
7. **Moedas por nível:**
   - lute na Clareira e no Vulcão/Planalto e compare a mensagem "+X moedas (Nv L)";
   - perca uma luta e veja a consolação.
8. **Venda:** o mesmo slime vende por mais conforme você sobe de nível.
9. **Ritmo:**
   - em 15 min no começo, você compra dezenas de Básicas sem sentir aperto?
   - a farm AFK continua valendo a pena, mas bem abaixo de caçar?
10. **Tutorial:** com uma conta nova, a mensagem pós-choca e a primeira dica apontam o vendedor.
