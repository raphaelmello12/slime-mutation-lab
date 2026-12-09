# Relatório de simulação (rodadas 14, 15 e 17)

## Rodada 17: garantido por tempo, laboratório e pity por ovo

Saídas:
- `docs/sim/raros-ritmos-r17.md`: `lune run tools/simulate_legendary 200 9 ritmos`, antes e depois;
- `docs/sim/jornada-r17.md`: `lune run tools/simulate_journey 6 400`;
- `docs/sim/economia-r17.md`: `lune run tools/simulate_economy`.

Regras e motivos: `docs/economia.md` seção 10.

### Raros por ritmo de derrotas (1, 10 e 30 jogadores; Carga Básica)

| Derrotas/h | 1º Lendário: antes → agora | 1º Mítico: antes → agora | Lendários/h por jogador | Míticos/h por jogador | % pelo tempo (Lendário) |
|---|---|---|---|---|---|
| 40 | 1,8 h → **57 min** | 7,7 h → **3,6 h** | 0,67 → 1,17 | 0,15 → 0,30 | 79% |
| 60 | 1,2 h → **56 min** | 5,2 h → **3,6 h** | 0,98 → 1,25 | 0,23 → 0,31 | 72% |
| 80 | 53 min → 53 min | 3,9 h → 3,5 h | 1,29 → 1,33 | 0,30 → 0,33 | 57% |
| 95 | 45 min → 45 min | 3,3 h → 3,3 h | 1,52 → 1,52 | 0,36 → 0,36 | 0% |

- Com 1, 10 ou 30 jogadores o valor por jogador é o mesmo: o garantido é individual. Com 30 jogadores a 95/h, o bioma mais cheio tem ~3 raros vivos (igual à rodada 15).
- Tentativas por raro não mudaram: ~24 por Lendário e ~43–46 por Mítico (Carga Básica).
- **Alvo atingido:** ~60 min para o Lendário e ~4 h para o Mítico, mesmo no ritmo lento. O ritmo rápido não ganha nada a mais.

### Jornada (6 rodadas, 400 dias, mediana)

| Marco | casual | regular | hardcore | afk | pagante |
|---|---|---|---|---|---|
| Laboratório cheio (1ª vez): antes | — | dia 18–20 | — | — | — |
| Laboratório cheio (1ª vez): agora | não enche | **dia 95** | dia 13 | dia 223 | dia 102 |
| Capturas perdidas (lab + Depósito cheios) | 0 | 0 | 0 | 0 | 0 |

Regular, moedas por hora ativa (sem inflar):

| | nv 20-50 | nv 50-100 |
|---|---|---|
| Rodada 13 | 74.201 | 179.937 |
| Rodada 15 | 81.036 | 153.402 |
| **Rodada 17** | **80.979** | **152.118** |

- O hardcore teve 4 lutas sem carga (18 min no total), por causa do gasto do robô. A carga grátis cobriu.
- O "lab cheio pela 1ª vez" varia muito entre rodadas: com 3 rodadas, o mesmo config deu do dia 31 ao 93. Por isso medi com 12 rodadas: dia 20 antes, dia 90 agora. A rodada final, com 6, deu dia 95.

### Pity de choca por ovo

A simulação de 200.000 chocas do Ovo das Ruínas (roda dentro de `run_tests`) continua dentro da tolerância em raridade, mutação e espécie. O que muda é só o atalho dos ovos baratos, que deixou de existir. Os testes de exploit estão em `tools/round17_tests.luau`.

---


## Rodada 15: números novos (A2, A3, B1)

Saídas: `docs/sim/jornada-r15.md`, `docs/sim/raros-r15.md` e `docs/sim/economia-r15.md`. Inicial na Clareira: `lune run tools/simulate_starters`. Bugs: `docs/RELATORIO-BUGS.md`.

### A2: inicial sozinho na Clareira (`tools/simulate_starters`, IVs sorteados, tabela de spawn real)

| Inicial | Sem ajuda | 1ª captura (ajuda forte, igual antes) | 2ª e 3ª captura: antes (sem ajuda) | 2ª e 3ª captura: agora (ajuda leve) |
|---|---|---|---|---|
| Fogo | 93% | 99% | 93% | 99% |
| Água | 32% | 98% | 32% | **72%** |
| Planta | 44% | 99% | 44% | **80%** |
| Elétrico | 18% | 99% | 18% | **96%** |
| Gelo | 59% | 99% | 59% | 99% |
| Pedra | 54% | 99% | 54% | 99% |

- **Ajuda leve** (`Config/Tutorial.firstCapture.assistLater`, até `assistUntilCaptures = 3`):
  - Comum: HP ×0,55 e dano ×0,4;
  - Incomum: HP ×0,45 e dano ×0,3.
- **Depois da 3ª captura**, o jogador já tem 2 slimes no time. Inicial + 1 Comum da Clareira vence 78–99% (Água + Normal 92%, Elétrico + Planta 88%).
- **Studio, conta nova com Elétrico:** venceu Planta, Inseto e Normal Comuns, que antes perdia ~100% para Planta. Perdeu para uma Planta Incomum.
- **Por que não mudei a tabela da Clareira:** Água e Elétrico só vencem o Normal. Chegar a 60% sem ajuda exigiria trocar a identidade do bioma (≥60% de Normal).

### A3: frascos 55/140 → 35/85 (regular, moedas/h ativa)

| | nv 1-10 | nv 10-20 | nv 20-50 | nv 50-100 |
|---|---|---|---|---|
| Rodada 13 | 7.319 | 18.646 | 74.201 | 179.937 |
| Rodada 14 (55/140) | 12.770 | 42.705 | 156.883 | 246.519 |
| **Rodada 15 (35/85)** | **9.899** | **28.938** | **81.036** | **153.402** |

- **Testados:** 30/70, 35/85, 40/100 e 55/140. A tabela completa e os outros perfis estão em `docs/economia.md` seção 9.
- **Efeito colateral:** com menos moedas, o laboratório enche mais cedo (regular: dia 112 → dia 18; hardcore: dia 11 → dia 5). As capturas vão para o Depósito sem perda (regular: 109 em 400 dias).

### B1: tentativas por raro (meta: Lendário 15–25, Mítico 30–45)

| Perfil / carga | Lendário | Mítico |
|---|---|---|
| Básica, pistola nv 1 (fórmula) | 24 | 44 |
| Boa, pistola nv 10 (fórmula) | ~20 | ~38 |
| Mestra + sorte ×8 + pistola nv 10 (teto) | 16 | 31 |
| Jornada, 5 perfis (Boa e pistola evoluindo) | 20,0–20,9 (antes ~13) | 36,8–39,5 (antes ~25) |
| `simulate_legendary`, Básica / Boa | 23,8 / 21,9 | 42,7 / 39,1 |

- **Aparição sem mudança:** 1º Lendário em 38–48 min e 1º Mítico em 3,2–4,0 h de caça ativa.
- **Custo:** ~290 moedas em Básicas por Lendário e ~510 por Mítico.

### Jornada final (rodada 15), 5 perfis, servidores 1/10/30

- **Sem travas:**
  - nenhuma luta sem carga;
  - 0 minutos esperando carga grátis;
  - 1 captura recusada por lab + Depósito cheios em 1.037 h do hardcore (o jogo recusa antes de gastar a carga);
  - nenhuma parede de XP.
- **Marcos parecidos com a rodada 14:** nv 50 no dia 51 (regular) e todos os chefes no dia 12. A 1ª fusão 5★ chega mais cedo para o casual (dia 53, contra 148), por causa dos raros.
- **Servidores de 1/10/30:** iguais à rodada 14. Até ~3 raros vivos no bioma mais cheio, roubo de reservado bloqueado e AFK não conta.
- **Teste de carga (`load_test_wilds`) e Studio com 30 jogadores simulados:** espera máxima de 2 s por selvagem; gerente com 3–10 ms por rodada.

---

# Rodada 14 (histórico)

Branch `feat/mvp-zona1`. Para o analista do Raphael.

Este relatório junta:
- três simulações em Lune, que usam os módulos reais de `src/shared` e `Config`;
- um playtest real no Studio pelo MCP.

**Saídas completas:**

| Arquivo | Conteúdo |
|---|---|
| `docs/sim/jornada-r14.md` | jornada do nv 1 ao fim, 5 perfis, servidores com 1, 10 e 30 jogadores, testes de exploração |
| `docs/sim/jornada-r13-comparacao.md` | o mesmo modelo com as regras de raro da rodada 13, para comparar |
| `docs/sim/raros-r14.md` | Lendário e Mítico por jogador, com 1, 10 e 30 jogadores, Básica e Boa |
| `docs/sim/lutas-raros-r14.md` | chance de vencer a luta contra cada raro, por zona |

**Como rodar:**
- `lune run tools/simulate_journey [rodadas] [dias] [lutas/h] [r13]`
- `lune run tools/simulate_legendary`
- `lune run tools/simulate_rare_fights`

---

## 1. Resumo executivo

1. **Raros aparecem cedo e com frequência, e a dificuldade ficou na captura.**
   - Com ~77–94 derrotas por hora de caça ativa:
     - **1 Lendário a cada 38–48 min**, garantido em até 75 derrotas;
     - **1 Mítico a cada 3,2–4,0 h**, garantido em até 300 derrotas.
   - Capturar custa em média:
     - **~19 tentativas no Lendário e ~35 no Mítico** com a Básica;
     - com a Boa, ~16 e ~30.
   - Isso dá algumas centenas de moedas em cargas, todas compráveis com moedas.
2. **Bug grave encontrado no playtest e corrigido: os raros selvagens eram invencíveis.**
   - Um Lendário da Clareira vencia o time inicial em segundos.
   - Até um time de Épicos 2-3★ perdia para quase todos os raros, e para os Míticos perdia 100% das vezes.
   - Na prática, ninguém conseguia atordoar um raro para capturar.
   - **Correção:** a luta contra o raro agora é proporcional aos selvagens normais do bioma (`Battle.rareWildScale`).
3. **Justiça entre jogadores:**
   - O pity e o anti-azar são 100% individuais e ficam salvos no perfil. Foi testado com 2 jogadores: 9.000 tentativas de um não mexem no contador do outro.
   - O raro nasce reservado ao dono por 75 s e ninguém pode roubar a luta.
   - AFK não conta para o anti-azar nem sorteia raro.
4. **Avisos:**
   - Com raio de 200 studs, 30 jogadores na Clareira recebiam ~53 avisos por hora cada.
   - Agora o Lendário avisa só o dono e quem está a até 60 studs, e o Mítico avisa o servidor.
   - Com 30 na Clareira ficam ~21 avisos por hora (1 a cada ~3 min), a maior parte de Mítico.
5. **Riscos que dependem de decisão de design (não mexi):**
   - **Economia infla com raros na prateleira:** moedas por hora ativa de +37% a +111% no nv 20-100 para o jogador regular.
   - **Inicial de Água ou Elétrico quase não vence na Clareira:** 31% e 15% das lutas.
   - **Ritmo de lutas por hora indefinido:** 40 ou 77.
   - **Ordem das raridades invertida:** Lendário sai antes de Raro e Épico.
   - **Fim de jogo longo sem novidade.**

---

## 2. Valores finais dos raros

Ficam em `Config/Hunting.wildRare` e `superRare`.

| Regra | Lendário | Mítico | Antes (rodada 13) |
|---|---|---|---|
| Sorteio no renascimento de cada slime derrotado, sem dividir pelos jogadores | 1/150 | 1/750 | 1/600 e 1/3500 por qualquer nascimento ÷ (jogadores no bioma)^0,7 |
| Anti-azar: derrotas do próprio jogador sem raro daquela raridade | 75 | 300 | não existia |
| Captura por tentativa (atordoado, Básica, pistola nv 1) | 4% | 2% | 7% e 3,5% |
| Captura garantida (pity individual, salvo) | 35ª | 60ª | 6ª e 8ª |
| Reserva para quem fez nascer | 75 s | 75 s | não existia |
| Atordoado (renova a cada tentativa e compra) | 60 s | 60 s | 25 s e fugia ao falhar |
| Tempo de vida livre (nunca em luta; +2 min após cada luta) | 8 min | 8 min | — |
| Teto de vivos por bioma (sorteio / garantido) | 8 / 16 | 8 / 16 | — |
| Aviso | dono + 60 studs | servidor todo | todos do bioma |
| Canto escondido | ×1 | ×1 | ×12 |
| Força da luta (vs. média dos normais do bioma) | HP efetivo ×2,5, dano ×1,5 | igual | sem ajuste (invencível) |

**Por que só o renascimento depois de DERROTA sorteia:** andar em círculo faz os selvagens longe sumirem e nascerem perto de você. Se todo nascimento sorteasse, correr pelo mapa viraria farm de raro. Por hora, 1/150 por derrota equivale a ~1/300 por nascimento, que era a sugestão inicial. Um jogador vê ~160 nascimentos por hora e derrota ~77–94 slimes.

---

## 3. Lendário e Mítico: 1, 10 e 30 jogadores

Fonte: `docs/sim/raros-r14.md`. São 400 h de caça por jogador e pelo menos 12 jogadores simulados por cenário. Os tempos são horas de CAÇA ATIVA; para converter em horas de jogo com 70% do tempo caçando, divida por 0,7.

Com a Básica nos raros:

| Cenário | Lutas/h | Lendários/h por jogador | Míticos/h por jogador | Lendários/h no servidor | Míticos/h no servidor | 1º Lendário visto / capturado | 1º Mítico visto / capturado | Tentativas por Lendário / Mítico | Intervalo máximo Lendário / Mítico |
|---|---|---|---|---|---|---|---|---|---|
| 1 jogador | 96 | 1,54 | 0,37 | 1,5 | 0,4 | 38 / 40 min | 3,2 / 3,3 h | 19,1 / 34,7 | 58 min / 3,4 h |
| 1 jogador (ritmo do Pacing) | 77 | 1,25 | 0,30 | 1,2 | 0,3 | 48 / 49 min | 4,0 / 4,0 h | 19,2 / 34,8 | 1,2 h / 4,2 h |
| 10 espalhados | 93 | 1,51 | 0,36 | 15,1 | 3,6 | 39 / 41 min | 3,3 / 3,4 h | 19,1 / 34,8 | 59 min / 3,5 h |
| 30 na Clareira | 94 | 1,51 | 0,36 | 45,4 | 10,8 | 48 / 48 min | 3,3 / 3,3 h | 18,9 / 34,8 | 60 min / 3,5 h |

- **Comparação com as metas** (1º Lendário visto em 30–60 min, Mítico em 2–4 h, captura com 15–25 e 30–45 tentativas):
  - todos os cenários ficam dentro;
  - a exceção é o ritmo lento (77 lutas/h), em que o Mítico chega em 4,0–4,2 h.
- **Quanto vem de cada sistema:** ~38% dos raros saem do sorteio e ~62% do anti-azar.
- **Raros vivos ao mesmo tempo:**
  - no bioma mais cheio (30 na Clareira), ~3 em média;
  - na jornada, o máximo foi 9, com 1 bloqueio do teto do sorteio em 40 h.
- **"Visto" e "capturado" quase juntos:** o raro não foge e o jogador tenta até capturar, o que leva ~1–2 min de tentativas.
- **Captura em servidor cheio:** com 30 jogadores, cada um captura mais ou menos o mesmo que sozinho, porque o raro é de quem o fez nascer.

**Custo em moedas por raro capturado:**

| Carga | Lendário | Mítico |
|---|---|---|
| Básica (12 moedas no x50) | ~230 | ~420 |
| Boa (32 moedas no x50) | ~510 | ~960 |

15 min de caça no nv 1-10 rendem 525–658 moedas. **O raro nunca fica caro demais** e não precisa de Robux.

---

## 4. Jornada completa por perfil

Fonte: `docs/sim/jornada-r14.md`. Mediana de 3 rodadas, até 400 dias. Os tempos estão em dia e horas ATIVAS acumuladas.

| Marco | casual (30 min/dia) | regular (1,5 h/dia) | hardcore (4,5 h/dia) | AFK-pesado (1 h + 8 h farm) | pagante leve |
|---|---|---|---|---|---|
| Tutorial e 1ª captura | dia 1 · 0 h | dia 1 · 0 h | dia 1 · 0 h | dia 1 · 0 h | dia 1 · 0 h |
| 1º Raro / 1º Épico | dia 6 / dia 8 | dia 2 / dia 7 | dia 2 / dia 1 | dia 6 / dia 8 | dia 2 / dia 3 |
| 1º Lendário selvagem visto e capturado | dia 2 · 0,7 h | dia 1 · 0,3 h | dia 1 · 1,1 h | dia 1 · 0,7 h | dia 1 · 0,3 h |
| 1º Mítico selvagem visto e capturado | dia 9 · 4,5 h | dia 3 · 4,5 h | dia 1 · 4,4 h | dia 5 · 4,4 h | dia 3 · 4,5 h |
| Zona 2 (Vulcão) | dia 3 | dia 2 | dia 1 | dia 2 | dia 1 |
| Zona 3 (Pântano) | dia 9 | dia 5 | dia 2 | dia 6 | dia 4 |
| Zona 4 (Caverna) | dia 24 | dia 12 | dia 5 | dia 16 | dia 11 |
| Zona 5 (Geleira) | dia 60 | dia 29 | dia 12 | dia 40 | dia 27 |
| Zona 6 (Planalto) | dia 172 · 87 h | dia 91 · 135 h | dia 38 · 170 h | dia 119 | dia 82 |
| nv 20 | dia 15 · 7 h | dia 7 · 10 h | dia 3 · 13 h | dia 10 | dia 7 |
| nv 50 | dia 100 · 50 h | dia 51 · 76 h | dia 22 · 94 h | dia 68 | dia 47 |
| nv 100 | — (nv 80 no dia 400) | — (nv 94) | dia 217 · 973 h | — (nv 87) | — (nv 96) |
| 1º chefe / todos os chefes | dia 4 / dia 26 | dia 2 / dia 12 | dia 1 / dia 5 | dia 2 / dia 16 | dia 2 / dia 11 |
| 1ª mutação | dia 4 | dia 2 | dia 1 | dia 2 | dia 2 |
| 1ª fusão 5★ | dia 148 | dia 19 | dia 5 | dia 29 | dia 10 |
| Pistola no máximo | dia 36 | dia 18 | dia 8 | dia 24 | dia 16 |
| Laboratório cheio (1ª vez) | não aconteceu | dia 112 | dia 11 | dia 236 | dia 94 |

**Raros na jornada inteira:**
- o regular captura ~680 Lendários e ~160 Míticos em 600 h ativas;
- com a Boa e a pistola melhorando, a média fica em ~13 tentativas por Lendário e ~25 por Mítico.

**Travas:**
- nenhuma luta sem carga em nenhum perfil;
- nenhuma captura perdida.

**Laboratório cheio:**
- com o laboratório cheio, as capturas vão para o Depósito: 105 no regular e 253 no hardcore;
- o laboratório enche bem mais cedo do que na rodada 13 (regular: dia 112 contra dia 184), por causa dos raros.

**Paredes de progressão:**
- nenhuma: as horas por bloco de 10 níveis crescem no ritmo da curva de XP;
- o XP por hora sobe com a zona.

**Moedas por hora ativa, regular** (mesmo modelo, raros da rodada 13 → rodada 14):

| Faixa | Rodada 13 | Rodada 14 | Diferença |
|---|---|---|---|
| nv 1-10 | 7.319 | 12.770 | +74% |
| nv 10-20 | 18.646 | 42.705 | +129% |
| nv 20-50 | 74.201 | 156.883 | +111% |
| nv 50-100 | 179.937 | 246.519 | +37% |

- **De onde vem a diferença:** quase toda dos frascos (prateleira cheia de Lendários e Míticos com estrelas, de `Config/Flasks.perMinute`).
- **Gastos:** o Tônico de Sorte e as melhorias absorvem o aumento, e o saldo não acumula.
- **Ritmo:** o nível sobe ~15% mais rápido (nv 50 no dia 51 contra 62), porque derrotar e capturar raros dá mais XP.
- **Limite da comparação:** o modo "rodada 13" desta simulação é otimista. Ele não tem a divisão por lotação, a fuga após 1 falha nem a luta invencível. A diferença real contra o jogo da rodada 13 é ainda maior.

---

## 5. Servidores com 1, 10 e 30 jogadores

Fonte: `docs/sim/jornada-r14.md`, seção 5. Cada cenário tem 40 h de servidor, com disputa por selvagem do teste de carga.

| Cenário | Lutas/h por jogador | Avisos/h por jogador | Máximo de raros vivos num bioma | Bloqueios do teto | Raros que sumiram sem captura | Roubo de reservado |
|---|---|---|---|---|---|---|
| 1 jogador | 96 | 1,8 | 1 | 0 | 0 | bloqueado |
| 10 espalhados | 95 | 5,3 | 2 | 0 | 0 | bloqueado |
| 10 na Clareira | 96 | 8,0 | 4 | 0 | 0 | bloqueado |
| 30 espalhados | 93 | 12,8 | 3 | 0 | 0 | bloqueado |
| 30 na Clareira | 94 | 20,6 | 9 | 1 (sorteio) | 0 | bloqueado |

- **Lotação:** a densidade de selvagens e o teto do servidor (240) aguentam 30 jogadores.
  - A maior espera sem selvagem perto ficou em até 2 s (`tools/load_test_wilds`).
  - Ninguém fica sem raro: o P90 do intervalo entre Lendários próprios é ~0,94 h, e o pior caso, 1,24 h.
- **Testes de exploração:**
  - **Pity com 2 jogadores:** B fez 9.000 tentativas e capturou 476 Lendários; o contador de A continuou igual.
  - **Anti-azar com 2 jogadores:** B derrotou 5.000 slimes; o contador de A não mudou.
  - **AFK na estação:** 10.000 "derrotas" deram 0 garantidos, porque a farm não derrota selvagens.
  - **Canto escondido (×1):**
    - acampar rende ~57% mais Lendários do que caçar normal;
    - o motivo é o ritmo: ali dá para derrotar ~120 slimes por hora, não um bônus de chance;
    - com ×2 (o primeiro valor que testei) era ~98% a mais, por isso baixei para ×1.
  - **Raro reservado:**
    - outro jogador aos 10 s é bloqueado ("faltam 65 s");
    - o dono pode lutar;
    - outro jogador aos 80 s pode lutar, porque a reserva acabou.

---

## 6. Playtest real no Studio (MCP)

O teste rodou sobre o repositório sincronizado (`SincronizarRepo`) e usou os remotes reais do cliente: pistola, compra de cargas e fuga. No fim, o Studio ficou em Edit.

**Começo do jogo:**
1. **Tutorial:** escolher o elemento e chocar o 1º ovo funcionou. A 1ª captura é garantida.
2. **Anti-azar:** o contador subiu 1 por vitória e não subiu nas derrotas. O valor foi conferido no perfil (`rareHunt`).
3. **Inicial de Água:** perdeu repetidamente para o Besourinho da Clareira. A simulação confirma o padrão (seção 7, item A2).
4. **Garantidos:** com Lendário em 74 e Mítico em 299, a derrota seguinte fez nascer o Mítico primeiro (ele tem prioridade) e a próxima, o Lendário.
   - A placa mostrou "★ MÍTICO SELVAGEM ★ 🔒 Platypus_dev 0:59".
   - O aviso chegou com o dono, a origem ("garantia") e a reserva.
5. **Luta contra o raro no nível 1:** perdeu em segundos, antes da correção. Depois da correção, perdeu com 2 Comuns (o nível 1 só deixa 2 lutarem, e Inseto vence Planta).
   - O raro voltou a "livre" e não sumiu.
6. **Captura (nv 10, time de ~3 h):** venceu a luta. Cinco falhas seguidas mostraram:
   - "chance era 2%. Ele não foge: tente de novo. Garantido em 59 → 55";
   - o tempo atordoado renovando para 60 s a cada tentativa.
7. **Fugir da luta:** o raro acordou, voltou a andar e não sumiu. O pity ficou salvo no perfil (`Mitico_super = 5`).
8. **Pity no limite:** com `Mitico_super = 59`, a 60ª tentativa capturou com certeza ("SUPER RARO capturado! +180 XP").

**Fim do jogo** (nv 60, Planalto, time de Épicos 3-4★):
1. O jogador lutou com selvagens normais e capturou.
2. O Lendário garantido nasceu, foi vencido e foi capturado na 6ª tentativa.

**Painel Zonas:** o cartão "★ Seus raros" mostrou:
- "Lendário: próximo garantido em até 72 derrotas · captura garantida em 35 tentativa(s)";
- "Mítico: … 293 … 60".

**Bugs reais achados no Studio e corrigidos:**

| Bug | Correção |
|---|---|
| Raro invencível | luta proporcional aos normais do bioma |
| Cabeçalho da luta dizia "Ele acorda e **foge** em 57 s" para raro | agora diz "volta a andar" |
| Placa "★ LENDáRIO SELVAGEM ★" (`string.upper` não converte letra acentuada) | troca as letras acentuadas por maiúsculas |
| Painel Zonas falava "por nascimento" e "se falhar, foge" sem citar o raro | textos corrigidos |
| Placa do raro não mostrava "LIVRE" ao voltar de uma luta depois do fim da reserva | placa corrigida |

**Não deu para testar no Studio:** a reserva com 2 jogadores de verdade, porque o Play solo só tem 1 jogador. Ela está coberta pelo teste puro e pela simulação.

---

## 7. Problemas encontrados

### Gravidade alta

| # | Problema | Situação |
|---|---|---|
| A1 | **Raros selvagens invencíveis na luta.** Até Épicos 2-3★ perdiam para quase todos, e para os Míticos perdiam 100%. O raro "aparecia", mas não dava para capturar. | **Corrigido.** `Battle.rareWildScale` deixa a luta proporcional aos normais do bioma (`superRare.fight`). Com o time mais fraco que já vence os normais da zona, a vitória contra o raro fica entre 42% e 100%. Teste `r14 luta contra o raro selvagem é vencível`. |
| A2 | **Inicial de Água ou Elétrico quase não vence na Clareira.** Sozinho, o inicial vence: Fogo 94%, Planta e Gelo 67%, Pedra 54%, **Água 31%, Elétrico 15%**. Com Água ou Elétrico, o começo é uma sequência de derrotas até capturar o 2º e o 3º slime. | **Recomendação (design):** estender a "ajuda de iniciante" (`Config/Tutorial.firstCapture.assist`) até a 3ª captura, ou mudar a tabela da Clareira (menos Planta, que vence Água e Elétrico). |
| A3 | **Inflação de moedas pelos raros na prateleira.** As moedas por hora ativa do regular sobem de +37% a +111% no nv 20-100. | **Recomendação (design):** baixar `Config/Flasks.perMinute` de Lendário e Mítico (hoje 55 e 140; algo como 30 e 70), ou fazer o raro selvagem render menos na prateleira. Os gastos absorvem o aumento e ninguém acumula, mas o valor da moeda muda. |
| A4 | **Aviso de raro virava spam:** ~53 avisos por hora com 30 na Clareira. | **Corrigido:** Lendário só para o dono e quem está a até 60 studs, e captura de Lendário selvagem só no chat (o banner fica com o Mítico). Agora ~21 avisos por hora. Se ainda incomodar, limite o aviso de Mítico ao bioma ou a 1 por minuto (`wildRare.announce`). |

### Gravidade média

| # | Problema | Situação |
|---|---|---|
| M1 | **Canto escondido com ×2** dava ~2× mais Lendários para quem acampa. | **Corrigido:** `hiddenMult = 1`. Ainda rende ~57% a mais pelo ritmo de derrotas. Se quiser cortar, pode dar uma espera por jogador no canto (recomendação). |
| M2 | **Ritmo de lutas por hora indefinido.** A curva de XP (`simulate_xp`) foi feita para 40 lutas/h; o Pacing e o teste de carga dão 77–94. Com 40 lutas/h, o 1º Mítico sai em ~8,5 h, fora da meta de 2–4 h. | **Recomendação:** medir no playtest quantas derrotas por hora um jogador real faz. Se for perto de 40, baixar `antiAzar` para ~40 / 160. |
| M3 | **Ordem das raridades invertida:** o 1º Lendário sai antes do 1º Raro e do 1º Épico. | **Recomendação (design).** É consequência direta do pedido ("raros aparecem cedo"). Se incomodar, suba a captura de Raro e Épico ou os ovos no começo. |
| M4 | **Fim de jogo sem novidade:** depois da zona 6, o regular passa até ~265 h sem marco novo, e o hardcore ~260 h. | **Recomendação:** é falta de conteúdo de fim de jogo (zona 7, chefes mais fortes, coleção). |
| M5 | **Tempo de vida do raro contava desde o nascimento.** Um raro que saía de uma luta longa podia sumir na hora. | **Corrigido:** ganha pelo menos 2 min depois de cada luta (`graceAfterFightSeconds`). |

### Gravidade baixa

| # | Problema | Situação |
|---|---|---|
| B1 | Para quem já evoluiu (Boa e pistola nv 5+), as tentativas ficam abaixo da meta: ~13 no Lendário e ~25 no Mítico. | **Recomendação:** se a meta vale para todo jogador, use captura de 3,5% e 1,6%. |
| B2 | O laboratório enche ~70 dias mais cedo para o regular, por causa dos raros. As capturas vão para o Depósito, sem perda. | Sem ação. Vale lembrar o jogador de vender ou fundir. |
| B3 | "Laboratório no máximo" nunca acontece. O último nível do destilador pede nível 83 e ~38 mi de moedas, e o robô de gastos prioriza o Tônico. | Decisão de design. |
| B4 | `tools/simulate_economy` ainda modela o raro do jeito antigo (1 arremesso). | Use `simulate_journey` para os raros. |

---

## 8. O que foi corrigido nesta rodada (com testes)

- Raros por jogador:
  - sorteio no renascimento depois de derrota;
  - anti-azar individual salvo;
  - reserva de 75 s com placa;
  - teto por bioma;
  - tempo de vida e +2 min após luta.
- Captura mais difícil (4%/2%, pity 35/60). O raro não foge, o atordoado renova, e o pity fica individual e salvo.
- Luta contra o raro vencível (A1).
- Avisos sem spam (A4).
- Canto escondido ×1 (M1).
- Textos: "Garantido em N", "não foge", "volta a andar", cartão "Seus raros", acentos na placa, painel Zonas.
- **Testes:** `tools/round14_tests.luau` com 13 testes. O total é **277 ok, 0 falharam**. `stylua` e `selene` estão limpos.

---

## 9. O que o Raphael deve testar à mão

1. **Lendário garantido:** no Studio, `StudioDebug:Invoke("patch", { fields = { rareHunt = { Lendario = 74, Mitico = 0 } } })` e vença 1 selvagem. Confira:
   - o Lendário nasce perto;
   - a placa mostra "🔒 seu nome 1:15" e depois "· LIVRE";
   - o aviso diz "É seu: reservado por 75 s".
2. **Mítico:** coloque `Mitico = 299`. O aviso tem que chegar para todos do servidor; o de Lendário, só para você e quem está colado em você.
3. **Captura difícil:** falhe várias vezes. Confira:
   - "Garantido em N" descendo;
   - o tempo atordoado voltando para 60 s a cada tentativa;
   - o raro sem fugir.
4. **Comprar no meio da luta:** com o raro atordoado e poucas cargas, use "Comprar mais". O tempo tem que renovar.
5. **Fugir ou se afastar:** o raro volta a andar e o "Garantido em" continua de onde parou na próxima luta, inclusive saindo e voltando ao jogo (com DataStore ligado).
6. **2 contas (Team Test):** a segunda conta não consegue lutar com o raro reservado da primeira e vê o tempo que falta. O pity de uma conta não muda com o que a outra faz.
7. **Luta contra o raro:**
   - com um time de ~3 h, o raro deve ser vencível na maioria das vezes;
   - com 2 Comuns no nível 1, perder é esperado;
   - diga se a luta ficou fácil ou difícil demais. O ajuste fica em `superRare.fight` (`hpVsNormal` e `damageVsNormal`).
8. **Começo com Água ou Elétrico:** com conta nova, escolha Água ou Elétrico e veja quanto perde na Clareira (A2).
9. **Ritmo real:** em 30 min de caça normal, conte quantas derrotas faz. Isso define M2.
10. **Prateleira:** depois de alguns Lendários, veja se a renda por minuto ficou alta demais (A3).
