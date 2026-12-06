# Rodada 15: pendências da rodada 14 e bateria de testes

Branch `feat/mvp-zona1`. Nada foi enviado (sem push). `assets/concepts/` e `marketing/` ficaram de fora.

**Relatórios:**
- bugs: **`docs/RELATORIO-BUGS.md`** (resumo, lista completa e o que testar à mão);
- números: **`docs/RELATORIO-SIMULACAO.md`** (seção "Rodada 15") e **`docs/economia.md`** (seção 9).

## Commits

| Commit | O que faz |
|---|---|
| `619b3d1` | A2: ajuda de iniciante até a 3ª captura |
| `e116562` | B1: tentativas do raro na meta para todo perfil |
| `23162a8` | A3: frascos de Lendário/Mítico 55/140 → 35/85 |
| `457c729` | Bugs, lote 1: pistola na interface, raro repetido, spam, dados, saída do jogador |
| `f021fc0` | Bugs, lote 2: cliente e desempenho |
| `efb304e` | B4: `simulate_economy` com o raro novo |
| `1a4a53e` | Bugs, lote 3: cargas grátis travadas e bateria de exploits |
| (este) | Relatórios, simulações finais e estas notas |

**Verificações:**
- `lune run tools/run_tests`: **294 ok, 0 falharam** (eram 277);
- `stylua` e `selene`: limpos;
- testes novos em `tools/round15_tests.luau` e `tools/round15_bugs_tests.luau`.

---

## Parte A: correções de design

| Item | Antes | Depois | Onde mexer |
|---|---|---|---|
| **A2** Inicial sozinho na Clareira (2ª e 3ª captura) | Água 32%, Elétrico 18%, Planta 44% | Água 72%, Elétrico 96%, Planta 80% (Fogo, Gelo e Pedra 99%) | `Config/Tutorial.firstCapture.assistLater` e `assistUntilCaptures` |
| **A3** Moedas/h do regular no nv 20-50 / 50-100 (rodada 13: 74 mil / 180 mil) | 152 mil / 254 mil | 81 mil / 153 mil | `Config/Flasks.perMinute` (Lendário 35, Mítico 85) |
| **B1** Tentativas do jogador evoluído (Lendário / Mítico) | ~13 / ~25 | ~20 / ~38 (Básica ~24 / ~44; teto ~16 / ~31) | `Config/Hunting.superRare`: 3,2% / 1,6%, pity 45 / 75, `bonusExponent` 0,5, `maxBonus` 1,8 |
| **B4** `simulate_economy` | raro trocava o selvagem, 1 arremesso | anti-azar + sorteio, tenta até capturar | `tools/simulate_economy` |

- **A2:**
  - Depois da 3ª captura a ajuda some, mas aí o jogador já tem um 2º slime e vence 78–99%.
  - No Studio, com conta nova de Elétrico, ele venceu Planta, Inseto e Normal.
- **A3:**
  - Testei 30/70, 35/85, 40/100 e 55/140. Escolhi 35/85 porque é o que fica mais perto da rodada 13 no nv 20-100, e o Lendário continua rendendo mais que o Épico.
  - **Efeito colateral:** o laboratório enche mais cedo (regular: dia 112 → 18). Nada se perde, vai para o Depósito.
- **B1:**
  - A sorte (até ×8), a Mestra e a pistola nv 10 multiplicavam a chance do raro sem limite. Agora entram amortecidas.
  - O selvagem normal continua igual.
- **M2 (não mexi):** se o seu playtest der ~40 derrotas por hora, baixe `Config/Hunting.wildRare.antiAzar` para ~`{ Lendario = 40, Mitico = 160 }`.

## Parte B: bateria de testes

**Como foi feita:**
- auditoria do código em 4 frentes;
- testes Lune;
- fuzz e playtest no Studio pelo MCP;
- simulações longas (jornada dos 5 perfis, servidores de 1/10/30, teste de carga).

**Resultado:**
- **20 bugs reais corrigidos:** 1 alto, 9 médios e 10 baixos.
- **8 pendentes**, quase todos de layout no celular.
- **Nenhuma duplicação** de slime, moeda ou carga encontrada.

**Os mais importantes:**
1. **BUG-01 (alto):** clicar no painel da luta, na Bolsa ou no HUD com a pistola equipada começava uma luta ou uma aspiração. Corrigido.
2. **BUG-02:** vencer o mesmo raro de novo pagava tudo de novo e contava no anti-azar. Agora paga só uma vez por jogador. Verificado no Studio.
3. **BUG-03:** um cliente modificado fazia o servidor montar o estado completo a cada pedido. No Studio, 4.000 pedidos viraram 2 envios.
4. **BUG-07/08:** quem saía do jogo sem capturar perdia o garantido do anti-azar, e a reserva ficava travada para os outros. Corrigido.
5. **BUG-19:** as cargas grátis podiam travar para sempre (softlock). Corrigido.
6. **BUG-04:** a Estrelúcia (Natal) sumia com tudo cheio. Agora vira moedas.

**No Studio:**
- fuzz com **7.548 chamadas inválidas** em 37 remotes: 0 erros e perfil intacto;
- 30 jogadores simulados: gerente com 3–10 ms por rodada, heartbeat máximo de 20 ms e memória estável.

## O que você deve testar à mão

A lista curta está no topo de `docs/RELATORIO-BUGS.md`. Os mais importantes:
1. **Pistola × interface:** clicar nos painéis com a pistola equipada (PC e celular). Nada pode disparar.
2. **Celular no Device Simulator:** ver se os botões "Pistola" e "Aspirar" cobrem o seletor de cargas, e se o Mercado aberto na luta cobre o painel da luta (P1 e P2, não corrigidos).
3. **Team Test com 2 contas:** A faz nascer o raro e sai. B pode lutar na hora, e A recebe o garantido de volta ao voltar.
4. **Rede ruim (Network Simulator):** a aspiração não pode ficar parada com a barra cheia.
5. **Conta nova com Água ou Elétrico:** as 3 primeiras capturas sem sequência de derrotas.
6. **Ritmo real (M2):** contar as derrotas em 30 min.
