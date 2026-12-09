# Rodada 11: bateria final de testes

Branch `feat/mvp-zona1`. Nenhum push. Nenhum sistema novo.

**Testes:** `lune run tools/run_tests` → **238 ok, 0 falharam** (232 + 6 novos em `tools/round11_tests.luau`). `stylua` e `selene` limpos (0 avisos; o aviso que sobrava no `TutorialUi` foi corrigido).

## Commits

| Commit | O quê |
|---|---|
| `13853ac` | Loja Robux: cosmético já comprado, política no recibo, crédito direto, reroll fora da loja, recibo sem trocar tabelas, gamepass |
| `cb458da` | Ateliê e auras: pacote em Robux só inteiro, preço da Loja do Dia, ligações no respawn, efeitos reduzidos na hora, limpeza de equipados |
| `09e940d` | Captura e caça: pity, atordoamento vencido, distância no servidor, luta nunca trava o selvagem |
| `428f524` | Troca e mutação: versão da oferta no aceite, limite de pedidos, mutação recusa time e slime em troca; testes da rodada 11 |
| `e5bded1` | Achados do playtest: pedido de avisos, mensagem do recibo convertido, botão "Já é seu" |

## Como foi testado

1. **Auditoria do código** em quatro frentes, lendo cada caminho até o fim: loja/recibos/PolicyService; auras, acessórios, roupas e skins da pistola; cargas, ovos e mutação; trocas e terrenos de caça.
2. **Correções**, cada uma com teste puro quando a regra é testável fora do Roblox.
3. **Playtest no Studio do zero** (repositório sincronizado com `SincronizarRepo`, 24 arquivos atualizados). O que foi feito está na seção "Playtest" abaixo.
4. **Simuladores:** `simulate_economy`, `simulate_xp`, `simulate_eggs` e `load_test_wilds` rodaram sem falha e com os mesmos números da rodada 10:
   - nv20 no dia 6,8;
   - nenhum perfil acumula moedas (saldo ≤ 1,4 dia de renda);
   - ovos: ~45 até o 1º Lendário e ~300 até o 1º Mítico, grátis ou pago;
   - 30 jogadores: 94–95 lutas/h por jogador, espera máxima de 2 s.

---

## Bugs encontrados e corrigidos

### Loja de Robux

| # | Gravidade | Bug | Correção |
|---|---|---|---|
| L1 | **Alta** | **Cobrança por nada:** quem já tinha a Coroa Dourada, o Chapéu de Mago etc. ou o Pacote Realeza podia comprar de novo. Pagava 59–299 Robux e não recebia nada, porque o recibo pula o que já é seu. O pacote antigo do Ateliê abria a compra direto do cliente, sem passar pelo servidor. | `Receipts.ownsAllCosmetics`. O `PurchaseGate` recusa ("Você já tem tudo deste item"). A loja e o Ateliê mostram **"Já é seu"**, e o pacote antigo passa pelo servidor. |
| L2 | Média | **Recibo convertido à toa:** um recibo de Ovo Premium reenviado logo na entrada (por exemplo, depois de queda do servidor) chegava antes do PolicyService responder. Era tratado como região restrita e virava "crédito de compra direta", que fora da região restrita nunca podia ser usado. | O `PolicyGate` sabe quando a política chegou e tenta de novo a cada 30 s. O recibo de aleatório pago espera até 10 s e, sem política, responde `NotProcessedYet` (o Roblox reenvia). Quando a política chega, um snapshot novo é enviado. |
| L3 | Média | **Crédito preso:** o crédito de Slime Épico à Escolha já pago ficava inacessível para quem jogava depois numa região sem restrição. | O crédito guardado aparece na loja e vale em qualquer região. |
| L4 | Baixa | O card "Reroll garantido" na aba Aceleradores sempre falhava ("Elemento inválido"), porque precisa escolher o slime. | Saiu da loja; fica só na Estação de Reroll, como o texto da aba já dizia. |
| L5 | Baixa | O recibo trocava `data.charges`, `data.cosmetics` etc. por cópias novas. Um serviço que guardasse a tabela antiga numa variável escreveria fora do save. | A entrega é copiada para dentro das tabelas existentes. Há teste de identidade. |
| L6 | Baixa | Gamepass comprado no jogo: uma resposta "não tem" vinda do cache logo depois da compra pulava a entrega até a próxima entrada. | Confere 3 vezes, com espera de 2 s e 4 s. Se só der erro, confia no evento do Roblox. |
| L7 | Baixa (playtest) | Em região restrita, aparecia "Compra recebida: Ovo Premium" e logo depois o aviso de conversão. | Só aparece o aviso do crédito. |
| L8 | Visual (playtest) | O botão "Já é seu" ocupava 1/3 da linha, com um buraco ao lado. | Ocupa a linha toda. |

### Ateliê, auras, acessórios, roupas e skins da pistola

| # | Gravidade | Bug | Correção |
|---|---|---|---|
| C1 | Média | O pacote de tema em Robux cobrava o preço cheio mesmo de quem já tinha 9 de 10 itens. | Robux só com o pacote inteiro faltando. Com parte já sua, o botão avisa para completar com moedas, que cobram só o que falta. O servidor recusa com `partly_owned`. |
| C2 | Média | Na virada da Loja do Dia (meia-noite UTC), o botão ainda mostrava o preço com 20% de desconto e o servidor cobrava o cheio, sem avisar. | O cliente manda o preço que viu. Se mudou, o servidor recusa com "O preço mudou". |
| C3 | Baixa | Cada respawn somava 2 ligações (pistola/mochila) que só eram soltas quando o jogador saía. | As ligações do personagem anterior são soltas a cada respawn. |
| C4 | Baixa | "Reduzir efeitos" só valia para auras criadas depois de mudar a opção. | Muda na hora as auras que já existem. No playtest, a taxa foi de 14 para 5 ao ligar. |
| C5 | Baixa | Um Highlight de modelo tirado do jogo sem `Destroy` continuava ocupando vaga do orçamento de 20. | A contagem só considera o que está no jogo. |
| C6 | Baixa | Equipados de slimes vendidos, fundidos ou consumidos na mutação ficavam no save para sempre. | `CosmeticRules.prune` depois da venda, da fusão e da mutação. |
| C7 | Baixa | Comprar pelo remote antigo deixava o Ateliê aberto mostrando "Comprar". | O Ateliê é atualizado depois da compra. |
| C8 | Baixa | A prateleira 3D não redesenhava depois de trocar apelido ou renda. | Apelido e renda entram na assinatura da prateleira. |

**Conferido e correto:** o servidor confere item, posse, slot, dono do slime e tipo dos argumentos. Item de evento fora da janela é recusado por moedas e pelo prompt do servidor. Os cosméticos ficam com o dono na troca. O traje não duplica no respawn (19 peças antes e depois) e a skin da pistola volta (uma pistola só).

### Captura e itens especiais

| # | Gravidade | Bug | Correção |
|---|---|---|---|
| P1 | **Média (exploit de balanço)** | **Pity barata:** a pity de captura subia com qualquer arremesso errado. Uma Carga Básica de 20 moedas atirada no HP cheio enchia a pity igual a uma Mestra no atordoado. Além disso, a pity juntada em Lendários normais **garantia o super raro Lendário**, pulando o multiplicador dele. | A pity só conta arremesso em selvagem **atordoado**, e o super raro tem **contador próprio** (`Lendario_super`). `Capture.pityKey` / `pityAfter`, com teste. |
| P2 | Baixa | No segundo entre o fim do atordoamento e a próxima rodada da luta, ainda dava para atirar com a chance máxima. | Confere o relógio. A carga e o arremesso não são gastos ("Ele acordou!"). |

**Conferido e correto:** a carga é gasta uma vez e nunca fica negativa; a aura e o piso de IV vêm da carga; a 1ª captura é garantida (playtest: Comum capturado com a Carga Básica).

### Ovos

Nada a corrigir. No playtest:
- abrir 3 com 1 ovo e abrir NaN foram recusados;
- abrir 1 Premium funcionou, e abrir de novo sem ovo foi recusado;
- o Premium é recusado em região restrita (atributo `ForcarPoliticaRestrita`).

### Mutação

| # | Gravidade | Bug | Correção |
|---|---|---|---|
| M1 | Baixa | A mutação consumia slime do time (a Bolsa não deixa soltar) e slime numa oferta de troca aberta. Nada duplicava, mas a troca do outro jogador quebrava no fim. | Recusa os dois: "Slime do time…" e "Esse slime está numa oferta de troca aberta". |
| M2 | Baixa (playtest) | A 1ª mutação pedia permissão para avisos fora do jogo **com os avisos desligados** (sem id de string). Gastava o pedido (o Roblox deixa 1 a cada 30 dias) e marcava `notifyPrompted`, então o jogador nunca seria perguntado de novo quando os avisos fossem ligados. | O pedido só sai quando houver pelo menos um id de string em `Config/Engagement.notifications`. |

**Conferido no playtest:**
- slime do time e o mesmo slime duas vezes foram recusados;
- a mistura de 2 Comuns funcionou (−600, 20 min);
- `incubatorReady` → coleta (mutante Chamusco, insígnia);
- a segunda coleta foi recusada.

### Trocas

| # | Gravidade | Bug | Correção |
|---|---|---|---|
| T1 | **Média (golpe)** | **Isca e troca:** B ia aceitar o slime raro de A, e A trocava por um slime ruim um instante antes. O aceite de B valia para a oferta nova, que B não chegou a ver. | O aceite traz a **versão da oferta** que o cliente mostrou (`Trade.acceptMatches`). Se a oferta mudou, o aceite é recusado ("A oferta mudou agora há pouco"). Tem teste. |
| T2 | Baixa | 29 jogadores podiam mandar pedido de troca para a mesma pessoa a cada 5 s, sem limite. | Pedido repetido não gera outro aviso, e cada jogador recebe no máximo 3 pedidos pendentes. |

**Conferido e correto (sem dupe):**
- o mesmo slime 2x na oferta;
- slime vendido, fundido, solto ou rerrolado depois do aceite (cancela);
- trocar consigo mesmo;
- duas trocas ao mesmo tempo;
- parceiro que sai no meio;
- slime pago onde a política proíbe;
- nenhum código cru aparece na tela.

### Terrenos de caça com muitos jogadores

| # | Gravidade | Bug | Correção |
|---|---|---|---|
| H1 | Média | O servidor não conferia a distância ao começar a luta nem ao atirar. Um exploit podia puxar um super raro de um canto escondido do outro lado do mapa e atirar antes da 1ª checagem da coleira. | `fightWild` confere a distância do personagem ao selvagem (alcance do prompt + 14 studs) e a captura confere a coleira. No playtest: de 60 studs, com o prompt forçado no cliente, a luta foi recusada; de 5 studs, começou. |
| H2 | Média | Um erro qualquer depois de travar o selvagem deixava ele "⚔ Em luta" para sempre: sem prompt, ocupando a vaga do spawn, e o jogador preso "em luta". | O início da luta roda em `pcall`. Se falhar, solta o selvagem e limpa a luta. |
| H3 | Baixa | Selvagem removido no meio da luta (fim do evento sazonal) ainda podia ser lutado e capturado. | A luta e a captura encerram se o modelo sumiu. |

**Studio, 30 jogadores simulados:**

| Cenário | Selvagens | Rodada do gerente |
|---|---|---|
| Espalhados | 270 | 5,7 ms no pico |
| Na Clareira | 158 | 0,3 ms |
| Depois de desligar | 90 (os ociosos + os do jogador real + as vagas escondidas) | 0,2 ms |

Não há vazamento: o gerente reconta os jogadores a cada rodada.

---

## Playtest no Studio (via MCP)

- **Do zero:**
  1. jogador novo, escolha do elemento (Planta);
  2. Clareira, luta de longe recusada, luta de perto;
  3. atordoado, captura garantida com a Carga Básica.

  Console sem erros. O único aviso é o conhecido `ContentId 203785492`, do avatar de teste.
- **Loja:**
  - compra simulada do Pacote Realeza;
  - a segunda compra foi recusada;
  - os cards de cosméticos mostram "Já é seu" (tela conferida);
  - o reroll pela loja e a compra direta fora da região restrita foram recusados.
- **Ateliê:**
  - preço errado recusado, preço certo comprado;
  - pacote em Robux com parte já sua recusado;
  - traje (touca + macacão) e skin da pistola equipados;
  - item no slot errado e item inexistente recusados;
  - respawn sem duplicar.
- **Aura e acessório:**
  - slime com aura no time: 1 Highlight;
  - Coroa Dourada equipada no slime;
  - item de outro slot e slime inexistente recusados;
  - "Reduzir efeitos" mudou as partículas na hora.
- **Ovos, mutação, política restrita:** ver as seções acima.
- **Não deu para fazer via MCP:**
  - **troca entre dois jogadores reais** (o MCP só dirige um cliente; as regras têm testes puros);
  - o diálogo do Roblox (CoreGui) não recebe cliques simulados;
  - o 3D (auras, acessórios) sai preto nas capturas de tela, então a conferência foi por contagem de instâncias.

## Pendências conhecidas (baixas, não corrigidas de propósito)

- **Item de evento comprado com Robux fora da janela por um prompt aberto no próprio cliente:** o recibo entrega, porque o jogador pagou (decisão da rodada 8).
- **Troca:** um apelido trocado depois de a oferta aparecer não atualiza o painel do outro jogador. O aceite e a "foto" na execução continuam valendo.
- **ZoneGuard:** quem está em luta não é devolvido do bioma travado até a luta acabar. A luta só começa se o nível libera a zona.
- **Opções:** o botão "Avisos fora do jogo: ligado" aparece mesmo com os avisos desligados por falta dos ids. Some o problema quando o Raphael colar os ids.
- Os mesmos baixos da AUDITORIA (S13, S14, B8–B10, B12).

---

## Passos manuais do Raphael (lista final)

1. **Creator Hub → Monetização → criar e colar os ids:**
   - **24 Developer Products** em `src/shared/Config/DevProducts.luau` (todos com `productId = 0`). Atenção a dois preços: **Pacote Inicial a 59** e **Pacote Inicial Direto a 79**.
   - **6 gamepasses** em `src/shared/Config/Monetization.luau`.
   - **Cosméticos de Robux** em `src/shared/Config/CosmeticProductIds.luau` (está vazio). São os 32 itens Lendário/Mítico e os 20 pacotes por tema; a lista com chave, nome e preço está em `docs/catalogo-cosmeticos.md`.

   Sem id, o botão avisa "ainda não está à venda".
2. **Testar uma compra real de cada tipo** num servidor publicado (Robux de teste, ou conta com saldo):
   - 1 ovo, 1 pacote de cargas, 1 cosmético, 1 gamepass;
   - o Slime Épico à Escolha com o Player Emulator em região restrita.

   Conferir que o recibo entrega uma vez só e que **o cosmético já comprado aparece "Já é seu"**.
3. **Player Emulator:** repetir a loja com região **Brasil** (restrita) e com uma região sem restrição. Ovo Premium e cargas, e a compra direta, devem aparecer ou sumir conforme a região.
4. **Avisos fora do jogo:**
   - criar as 2 strings (Engajamento → Notificações) e colar em `Config/Engagement.notifications.mutationReadyMessageId` e `bossEggMessageId`;
   - instalar o pacote **Open Cloud** da Creator Store em `ServerScriptService`.

   **Só depois disso o jogo pede a permissão** (corrigido nesta rodada).
5. **Troca com dois jogadores** (Studio → Test → 2 jogadores, ou dois celulares):
   - um oferece um slime; o outro confirma; o primeiro troca o slime → o aceite deve ser recusado ("A oferta mudou");
   - repetir uma troca normal até o fim.
6. **Grupo e insígnias:** colar o `groupId` e os ids das insígnias, se ainda faltarem.
7. **Localização:** importar `localization/slime_lab.csv` na Localization Table (ou deixar a criada em runtime).
8. **Studio:** Game Settings → Security → **Enable Studio Access to API Services**, para testar o save de verdade.
9. **Publicar:** File → Publish to Roblox; conferir ícone, thumbnails, descrição e gênero.
10. **Questionário de maturidade:** "Itens aleatórios pagos: **Sim**" (Ovos Premium). Responder o resto com o conteúdo atual: sem violência realista, sem chat de voz.
11. **Decidir:**
    - confirmar o S12 (cargas como item fixo);
    - sorte comprada em região restrita;
    - ganhos rápidos da AUDITORIA 4.5;
    - **Rodada 11:** se a troca deve pedir uma confirmação extra para slime favorito ou com cadeado (hoje são trocáveis).
12. **Ouvir os sons** no Studio e trocar o que não agradar (`Config/Audio.luau`).
13. **Num celular de verdade:**
    - tela deitada, dica do tutorial com 2 linhas, menu "📋";
    - Ateliê: botão "Já é seu" e pacote parcial.
14. **Códigos:** `LANCAMENTO` vence em 01/01/2027 e `MUTACAO` em 01/02/2027 (`src/server/CodesList.luau`). Ajustar se o lançamento atrasar.
15. **Depois do `git pull`:** reiniciar o `rojo serve`, ou usar o `SincronizarRepo`. Arquivo novo: `tools/round11_tests.luau`.

## Ferramentas

- `lune run tools/run_tests`: 238 testes.
- `lune run tools/simulate_economy`, `simulate_xp`, `simulate_eggs`, `simulate_stars`, `load_test_wilds`.
- Sincronizar com o Studio sem o plugin do Rojo: ver NOTES-RODADA-10, seção Ferramentas.
