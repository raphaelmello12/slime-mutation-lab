# Rodada 16: rankings novos e prêmio cosmético semanal

Branch `feat/mvp-zona1`. Nada foi enviado (sem push). `assets/concepts/` e `marketing/` ficaram de fora.

Detalhes técnicos (fórmulas, stores, limites, empates): **`docs/rankings.md`**.

## Commits

| Commit | O que faz |
|---|---|
| `15b8fe8` | Regras: config dos rankings novos, módulo `Rankings` (puro), migração v6 e 13 testes |
| `a8fbed3` | Servidor: stores semanais, leaderstats, placar físico com rodízio e entrega do prêmio |
| `553a221` | Cliente: abas Semanal/Global, contagem regressiva e placa do prêmio acima do nome |
| `c0102f1` | Correções achadas no playtest do Studio |
| (este) | Docs, tabela de tradução e estas notas |

**Verificações:**
- `lune run tools/run_tests`: **307 ok, 0 falharam** (eram 294);
- `stylua` e `selene`: limpos;
- playtest no Studio pelo MCP: o fluxo inteiro funcionou (detalhes abaixo).

---

## O que mudou

### 1. Rankings semanais (o mais importante)
- São três: **Capturas da Semana**, **XP da Semana** e **Raros da Semana** (Lendário + Mítico).
- Zeram toda **segunda 00:00 UTC** (domingo 21:00 em Brasília). Todo mundo começa do zero, então o jogador novo tem chance.
- Cada semana usa um store novo (`SlimeLab_LB_CapturasSemana_W202650` etc.). Nada precisa ser apagado.
- A aba Rankings abre na aba **Semanal**, com contagem regressiva ao vivo ("⏳ Reinicia em 6d 22h").
- O placar físico da praça também mostra a contagem.

### 2. Leaderstats
- A lista de jogadores (canto da tela) agora mostra **Nível** e **Capturas**.

### 3. Rankings globais novos
- **Maior Nível**, **Total de Capturas**, **Lendários e Míticos** e **Slime Mais Poderoso**.
- Os 3 antigos (Coleção, Estrelas, Auras) continuam iguais, com os mesmos stores.

### 4. Slime mais poderoso
- **Poder** = o mesmo número da Bolsa: `0,5·HP + ATK + 0,75·DEF + Poder Elem. + 0,75·Resist. Elem. + VEL`.
- Usa os atributos que a luta usa de verdade: raridade, mutação, estrelas e IV. A aura não entra.
- Vale o melhor slime do Laboratório ou do Depósito.
- O placar mostra jogador + espécie + apelido. O apelido é sempre a versão filtrada pelo TextService (a única que fica salva).

### 5. Prêmio cosmético semanal
- O top 3 de cada semanal ganha, durante a semana seguinte:
  - um **título acima do nome** (🎯 Caçador da Semana, 📈 Estrela da Semana, 💎 Lenda da Semana);
  - uma **borda** dourada, prateada ou bronze na placa e no placar (com ✨).
- É só visual e não é vendido em lugar nenhum (regra de ouro). Um teste e a validação da config garantem isso.
- **Entrega segura:**
  1. 15 min depois da virada, o servidor lê o resultado fechado da semana passada.
  2. Ele concede uma vez só e anota no perfil a semana já conferida.
  3. Funciona mesmo para quem estava offline no reset: recebe ao entrar.
- **Empate:** os empatados dividem a posição. Dois em 1º ganham os dois, e o próximo é 3º. Zero nunca ganha.

### Sem ranking de moedas nem de Robux
- Como pedido. A validação da config recusa se alguém criar um.

### Migração do perfil (save v6)
- Os contadores semanais começam em 0.
- O "Lendários e Míticos" da vida inteira começa estimado pelos raros que o jogador tem hoje (sem contar os comprados com Robux).

### Correções achadas no playtest
1. **A gravação e o prêmio esperavam até 30 s pelo mapa.** Agora começam na hora.
2. **No Studio, um store podia ficar preso no modo errado** e falhar para sempre. Corrigido.
3. **Quem tinha 0 aparecia no top.** Agora não aparece.

---

## Onde configurar

Tudo em **`src/shared/Config/Leaderboards.luau`**:

| Quero mudar | Campo |
|---|---|
| Rankings globais (nome, unidade, store, teto) | `boards` |
| Rankings semanais | `weekly` |
| O que conta como "raro" | `rareRarities` (hoje Lendário e Mítico) |
| Quantos ganham o prêmio | `weeklyPrize.places` (3) |
| Título do prêmio | `weeklyPrize.titles` (em inglês: `Locale`, chaves `ranking.prize.*`) |
| Cor da borda (ouro/prata/bronze) | `weeklyPrize.colors` |
| Espera depois da virada | `weeklyPrize.graceSeconds` (900 s) |
| Frequência de gravação / leitura | `writeSeconds` (180) / `refreshSeconds` (120) |
| Troca de página do placar físico | `rotateSeconds` (8) |

Os textos pt/EN ficam em `src/shared/Locale.luau` (chaves `ranking.*`). A tabela `localization/slime_lab.csv` foi regenerada.

---

## O que testei no Studio (MCP, modo Mock)

- A migração v6 rodou no perfil. Os leaderstats apareceram (Nível 1, Capturas 0).
- Com 42 capturas, 3.100 XP e 2 raros na semana, mais um Lendário com apelido:
  - os rankings, o placar físico (3 painéis em rodízio) e a aba Rankings mostraram os valores;
  - o poder mostrou espécie e apelido.
- **Virada de semana** (`StudioDebug rankingNextWeek`), tudo como esperado:
  - os contadores zeraram;
  - o valor final foi gravado no store da semana fechada, mesmo virando antes da gravação normal;
  - depois da espera, o prêmio saiu (1º lugar nos 3) e a placa ganhou a borda dourada;
  - o painel mostrou "Seu prêmio desta semana";
  - avançar o relógio de novo **não deu o prêmio outra vez** (pódios continuou 3).

---

## O que o Raphael deve testar à mão

1. **Placa acima do nome:** com um prêmio ativo, veja a placa com borda dourada. A imagem 3D saiu preta nas capturas pelo MCP; só conferi o texto e a cor por código. Também veja se a placa do prêmio não fica em cima da placa do título/VIP.
   - Para forçar no Studio: `StudioDebug:Invoke("patch", { fields = { weekly = {...} } })`, depois `Invoke("rankingNextWeek")` e espere ~35 s.
2. **Lista de jogadores × painel:**
   - No PC, a lista de jogadores do Roblox (agora mais larga, com Nível e Capturas) cobre o topo do painel aberto, onde fica o botão "Fechar".
   - Feche a lista (Tab) ou veja se precisamos descer o painel. Não mexi.
3. **Celular (Device Simulator):** abra Rankings, troque Semanal/Global e veja se as linhas do "Slime Mais Poderoso" (2 linhas) cabem bem.
4. **Com o place publicado e API ligada (DataStore de verdade):**
   - entre com 2 contas, capture e espere ~3 min;
   - as duas devem aparecer nos semanais;
   - saia e entre: os valores continuam.
5. **Virada real:** numa segunda depois das 00:15 UTC (domingo 21:15 em Brasília), entre com a conta que ficou no top 3. A mensagem "Parabéns! … lugar …" e a placa devem aparecer.
6. **Idioma:** com o jogo em inglês, a aba Rankings deve sair toda em inglês.
   - O placar físico e os nomes dos leaderstats ("Nível", "Capturas") ficaram só em português, porque são escritos pelo servidor para todo mundo. Se quiser, troco por nomes neutros.

## Limites conhecidos
- **Empate no 3º lugar com mais de 25 pessoas:** só os 25 primeiros do store são lidos.
- **XP da Semana:** quem está no nível máximo (100) não ganha mais XP. Na prática, o ranking favorece quem está subindo, o que ajuda o jogador novo.
- **"Lendários e Míticos" de saves antigos:** é uma estimativa. Quem vendeu ou fundiu raros começa um pouco abaixo do real.
