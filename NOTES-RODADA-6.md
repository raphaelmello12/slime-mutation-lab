# Rodada 6: Potencial (IV), seis atributos, recompensas, treinadores, rankings, monetização e lançamento

Branch `feat/mvp-zona1` (sem push). A arquitetura continua a mesma: números em `src/shared/Config/*`, regras puras em `src/shared/*` (testadas no Lune), servidor autoritativo e ProfileStore. Tudo é original: nomes, treinadores, insígnias e visuais foram criados para o jogo e não usam nada de Nintendo, Game Freak ou The Pokémon Company.

## 0. Seis atributos, golpes Físicos e Elementais, e o Potencial (IV)

### Atributos e fórmula de dano

- Agora são seis atributos: **Vida**, **Ataque**, **Defesa**, **Poder Elemental**, **Resistência Elemental** e **Velocidade** (`Config/Potential.luau`, abreviados VID/ATQ/DEF/PEL/REL/VEL).
- Cada um dos 54 golpes é **Físico** (Ataque contra Defesa) ou **Elemental** (Poder Elemental contra Resistência Elemental). A lista fica em `Config/Skills.luau`, `categoryById`.
- Todo golpe tem elemento, então **sempre** aplica a tabela de tipos e o bônus de mesmo elemento (STAB ×1,25). Depois disso, Defesa ou Resistência reduzem o dano, cada uma contra a sua categoria.
- A Velocidade decide quem age primeiro.
- Fórmula no estilo clássico (`Battle.damage`): `((2L/5 + 2) × poder × A/D / 25 + 2) × STAB × tipo × aleatório(0,85–1,00)`. Aqui `L` é o nível mais o bônus de raridade (Comum 0, Incomum 3, Raro 6, Épico 10, Lendário 15, Mítico 20), definido em `Config/Combat.damage`.
- As 88 espécies (72 base e 16 mutantes) ganharam atributos-base próprios, coerentes com o elemento e com a escala de raridade. Exemplos: Pedra e Metal têm Defesa alta, Psíquico e Fantasma têm Poder Elemental alto, Elétrico e Voador são rápidos, e as espécies `_03` são mais robustas e lentas.
- O resultado foi rebalanceado para ficar perto da rodada 5. Com `lune run tools/simulate_battles`:
  - Brasinha contra Gelatino: 5,4 → 5,9 rodadas.
  - O time médio (Épico 2★ e 2 Incomuns) vence o Rei Magma e perde para a Matriarca do Lodo e para o Guardião da Caverna, igual a antes.

### Potencial (IV)

- Cada slime tem um IV de 0 a 100% por atributo, guardado em `slime.ivs`. O atributo vale `base × (1 + 0,2 × IV/100)`, ou seja, IV 100 dá +20% (`bonusAtMax`, configurável).
- **Nota geral** pela média dos seis IVs: F (0), D (36), C (43), B (50), A (57), S (75) e S+ (100, os seis perfeitos).
- A nota e os seis valores aparecem na **Bolsa** (selo da nota no retrato e botão IV), na **Estação de Treino**, na **Fusão** (com "→" no que sobe), nas **Trocas** (IVs reais lidos do servidor) e na **Slimedex** (melhor nota que você tem de cada espécie).
- **Captura, choca e drop** (`Potential.roll`): cada atributo sorteia uma soma de 3 uniformes entre o piso e 90, que fica puxada para o meio. À parte, há 0,3% de chance de sair 100 e 1,7% de sair entre 91 e 99.
- As **Cargas Robux** sobem só o piso do meio (Super 8, Mestra 15). Não mexem na cauda acima de 90 e nunca garantem 100.
- `tools/simulate_ivs` (200 mil slimes):

| Sorteio | 20–70% | >90% | =100% | F / D / C / B / A |
|---|---|---|---|---|
| Normal | ~89% | 1,99% | 0,30% | 6 / 27 / 40 / 22 / 6 % |
| Carga Super | 90,9% | 1,95% | 0,30% | 1 / 11 / 39 / 36 / 13 % |
| Carga Mestra | 90,2% | 1,98% | 0,30% | 0 / 3 / 25 / 47 / 26 % |

  Os seis atributos em 100 na mesma captura têm chance de 0,003⁶, praticamente impossível.
- **Saves antigos** (migração v2): recebem IVs determinísticos pelo `uid` (`Potential.rollFromUid`), então o slime não muda a cada login.
- **Chefes e treinadores** usam IV fixo. O selvagem na luta usa IV neutro (50), e o IV do slime é sorteado na hora da captura.

### Estação de Treino (Laboratório, ao fundo, à esquerda do centro)

- Sobe o IV de **um atributo por vez** e só até **90%**.
  - **Moedas:** +3 por sessão, custo `150 × raridade × (1 + IV/30)²` arredondado para 10, recarga de 10 min e 6 sessões por dia (00:00 UTC).
  - **Treino Turbo** (dev product): +10 na hora, sem recarga e sem limite diário, mas também só até 90.
- Acima de 90, o IV só sobe por captura ou pela Incubadora de Mutação.
- Custos de treinar 1 atributo de 45 para 90% (15 sessões, 2,5 dias):

| Raridade | Custo em IV 45 | Custo em IV 87 | Total |
|---|---|---|---|
| Comum | 940 | 2.280 | 23.450 moedas |
| Raro | 2.340 | 5.700 | 58.630 moedas |
| Lendário | 5.620 | 13.690 | 140.750 moedas |

  Fazer os seis atributos de um slime leva cerca de 15 dias. É lento de propósito.
- O painel de treino abre de qualquer lugar (botão IV da Bolsa), mas **o servidor só treina perto da estação** (18 studs).
- O Turbo sem crédito guarda o pedido (`pendingTraining`) e o cliente abre a compra. Depois que o recibo é **salvo**, o treino pendente roda sozinho (mesmo fluxo do crédito de fusão).

### Herança e fusão

- **Incubadora de Mutação** (`Potential.inherit`): para cada atributo, o filhote pega o IV de um dos pais, com 15% de chance de pegar o maior. Depois soma uma variação de −3 a +5, então pode passar de 90 e chegar a 100.
  - Ovos até ter 1 atributo em 100: com pais em IV 50, cerca de 39 ovos; com pais em 80, cerca de 16; com pais em 90, cerca de 8.
- **Fusão**: o resultado fica com o **maior IV de cada atributo** entre os dois slimes.

## 1. Recompensas da Slimedex

- Completar um elemento (todas as espécies base dele) dá:
  - um título (ex.: "Mestre do Fogo");
  - um rastro cosmético exclusivo (`rastro_dex_<elemento>`);
  - +1 espaço na bolsa;
  - 1.000 moedas.
- Completar a **Slimedex inteira** dá o título "Lenda da Slimedex", a Coroa da Slimedex, +5 espaços, 25.000 moedas e 3 Cargas Mestras.
- O resgate é feito no painel Slimedex (o botão do menu ganha "❗" quando há algo para resgatar).
- O título ativo é escolhido no Perfil e aparece sobre a cabeça do personagem.

## 2. Missões e login

- **Missões:** 3 diárias e 3 semanais, sorteadas de listas de 7 (`Config/Missions.luau`).
  - Elas contam eventos do servidor (`Progress`): capturar, vencer lutas, chocar, ganhar moedas, treinar, capturar Raro ou melhor, chefe, fusão, mutação, treinador e aura.
  - **Reroll:** 1 grátis por período; depois custa 250 moedas (diária) ou 1.000 (semanal).
  - Reset às 00:00 UTC; as semanais viram na segunda-feira.
- **Login de 7 dias:**

| Dia | Prêmio |
|---|---|
| 1 | 300 moedas |
| 2 | 2 Cargas Boas |
| 3 | Ovo da Clareira |
| 4 | 800 moedas |
| 5 | 1 Carga Super |
| 6 | 1.200 moedas e Ovo da Caverna |
| 7 | Capa da Constância e Carga Mestra |

  Quem perde um dia volta ao dia 1. O bônus só começa depois do tutorial.

## 3. Treinadores de Elemento

- São seis NPCs feitos de peças (chapéu, roupa e slime parceiro em estilos próprios), um na borda de cada bioma voltada para o laboratório. Os dados ficam em `Config/Trainers.luau`.

| Ordem | Treinador | Bioma | Insígnia | Time |
|---|---|---|---|---|
| 1 | Baltazar Musgo | Clareira | Insígnia Broto | nv 1, Comuns e Incomum |
| 2 | Cinza Moraes | Vulcão | Insígnia Brasa | nv 3, 1★ |
| 3 | Capitã Lodovica | Pântano | Insígnia Maré | nv 4, 2★ e mutante |
| 4 | Quartzo Andrade | Caverna | Insígnia Geodo | nv 4, Épico e mutante |
| 5 | Dona Nevasca | Geleira | Insígnia Floco | nv 6, 2–3★ |
| 6 | Professor Raio Sá | Planalto | Insígnia Trovão | nv 5, Épicos 2★ |

- O desafio usa o ProximityPrompt **"Desafiar"**, checado no servidor. A luta é a mesma luta por turnos dos selvagens, contra um time de 3 slimes e sem captura.
- É preciso vencer os treinadores **em ordem**.
  - A 1ª vitória dá a insígnia (Roblox Badge e item no Perfil) e o prêmio grande.
  - A revanche dá um prêmio menor, com recarga de 5 min.
- **Balanceamento** (`tools/simulate_battles`, 300 lutas por confronto):
  - O jogador não sobe de nível (o crescimento vem de estrelas, raridade e IV), então os times dos treinadores foram calibrados para nível baixo.
  - O trio Comum inicial vence Baltazar em 93% das lutas.
  - O time médio vence os dois primeiros.
  - Do 3º em diante é preciso um time de Épicos 2–3★ **com vantagem de tipo**. Quartzo derrota o time Fogo/Pedra/Elétrico (0%), mas perde para o time Água/Planta/Terra (100%).
  - Raio Sá é o mais difícil: 38% com o time forte.

## 4. Rankings globais

- Três rankings em OrderedDataStore (`Config/Leaderboards.luau`): **Maior Coleção** (espécies na Slimedex), **Total de Estrelas** e **Capturas com Aura**.
- O servidor escreve o valor de cada jogador a cada 3 min e ao sair, e lê o top 25 a cada 2 min.
- Os rankings aparecem em **placares físicos** na frente da porta do laboratório e na **aba Rankings**.
- Sem DataStore (Studio com Mock), o ranking mostra só quem está no servidor.

## 5. Monetização

- Todos os IDs ficam em `Config/Monetization.luau` (gamepasses, grupo e códigos) e em `Config/DevProducts.luau`. **Todos estão em 0 (placeholder)**. Com id 0 o botão de compra fica desativado e nenhum recibo casa por engano. No Studio, "Simular" credita pelo mesmo caminho do servidor.
- **Gamepasses** (permanentes, conferidos com `UserOwnsGamePassAsync` ao entrar e com `PromptGamePassPurchaseFinished`; os bônus permanentes são aplicados uma vez só):
  - **Sorte x2:** multiplica a sorte.
  - **Moedas x2:** frascos, lutas e coletas.
  - **VIP:** tag sobre a cabeça, Sala VIP ao lado do laboratório (a porta só teleporta quem o servidor confirma como VIP), +10% de moedas e a Faixa VIP.
  - **4º Acompanhante:** time de 4.
  - **Espaço Extra:** +30 espaços na bolsa e +2 frascos.
- **Dev products novos:**
  - **Pacote Inicial:** oferta única de 3.000 moedas, 3 Cargas Super e 1 Mestra. Se um recibo atrasado chegar depois, vira 3.000 moedas.
  - **Sorte do Servidor:** x2 para todos por 15 min, acumula até 60 min e anuncia o nome de quem comprou para o servidor inteiro.
  - **Treino Turbo.**
  - **Moedas P/M/G:** 5k, 20k e 75k.
  - Os antigos continuam: cargas, poção de sorte, cosméticos, fusão com Robux e pular incubadora.
- **ProcessReceipt** continua idempotente: o PurchaseId vai para o histórico, e a compra só é confirmada depois do save. Os efeitos que acontecem depois da compra (fusão ou treino pendente, Sorte do Servidor) só rodam com o recibo salvo.
- **Grupo:** com `groupId` > 0, o painel Missões mostra o bônus de entrar no grupo (1.500 moedas e 5 Cargas Boas, uma vez) e dá +10% de sorte enquanto a pessoa for membro.
- **Códigos promocionais** (uso único por conta, com validade em UTC):
  - `LANCAMENTO`: até 01/01/2027.
  - `SLIMEFOFO`: sem validade.
  - `MUTACAO`: até 01/02/2027.

  Maiúsculas e espaços não importam. Há limite de 5 tentativas por minuto.

## 6. Pronto para lançar

- **Dados:**
  - O ProfileStore real é usado fora do Studio, com session locking. O Mock só entra no Studio sem acesso à API.
  - `Migrations` versiona o save (v2 adiciona IVs; v3 adiciona missões, login, insígnias, títulos e configurações).
  - Um save de versão **mais nova** que o servidor não é carregado: o jogador é desconectado com aviso, para não perder dados quando servidores antigos e novos convivem.
- **Anti-exploit:** todos os RemoteEvents validam tipos e posse do slime e têm rate limit. Os remotes de simulação só existem no Studio. O treino exige estar perto da estação, a Sala VIP é checada no servidor e o desafio de treinador usa prompt do servidor. Detalhes na seção "Revisão de segurança".
- **UI responsiva:**
  - `UIScale` pela altura da tela: celular 0,85, PC cerca de 1 e TV/console até 1,3.
  - No toque, o menu fica em 4 colunas com botões mais altos e a Bolsa começa recolhida.
  - Testado no Device Simulator (Samsung Galaxy A06, 705×338): tudo cabe e nada sobrepõe.
- **Idiomas:**
  - O idioma vem do Roblox (pt-BR vira pt; o resto vira en) e pode ser trocado em Opções.
  - O servidor cria a LocalizationTable `SlimeLabTextos` (pt-br → en) com todas as chaves de `Locale`.
  - `lune run tools/export_localization` gera `localization/slime_lab.csv` (110 chaves) para subir no Creator Hub.
  - Os textos novos da rodada 6 estão todos em pt e en; parte dos textos das rodadas 1–4 ainda é só pt-BR (ver Pendências).
- **Badges** (`Config/Badges.luau`, com `AwardBadgeAsync` e novas tentativas): primeira captura, ovo, fusão, 5★, mutação, mutante, troca, aura e treino; IV perfeito; elemento completo; Slimedex completa; 7 dias seguidos; e as 6 insígnias dos treinadores.
- **AnalyticsService** (`Services/Analytics.luau`):
  - Funil de onboarding em 9 passos: entrou, escolheu elemento, saiu do lab, 1ª luta, 1ª vitória, 1ª captura, 1º ovo, 1ª fusão e 1ª missão resgatada.
  - Economia de "Moedas": fontes e gastos por tipo (Gameplay, TimedReward, IAP, Shop) e SKU, com a renda dos frascos agrupada por minuto.
  - Eventos próprios: compras, gamepasses e códigos.
- **Tela de carregamento** em ReplicatedFirst: substitui a do Roblox e some quando o primeiro estado do servidor chega.
- **Configurações:**
  - Efeitos sonoros e música usam SoundGroups. Os IDs de áudio são placeholder em `Config/Audio.luau`.
  - **Gráficos leves** desliga sombras, partículas, rastros e pós-efeitos, inclusive os criados depois.
  - As escolhas ficam salvas no perfil.
- **Performance:** StreamingEnabled está ligado. O mapa tem cerca de 1.290 peças (650 delas são os selvagens) e 38 emissores. As novas construções não têm loop por frame (placas e títulos só atualizam quando algo muda).

## 7. Playtest no Studio (MCP)

- **Output:** só os avisos conhecidos (ProfileStore Mock e `rbxassetid://203785492`). Nenhum erro novo.
- **Validado ao vivo, com um jogador:**
  - **Tutorial:** o 1º slime nasceu com IVs. A migração v2/v3 rodou no save do Studio.
  - **Login e treino:** login do dia 1 (300 moedas). Treino com moedas: +3 em ATQ (30 → 33), badge "Primeiro Treino" e recarga de 10 min respeitada.
  - **Treino Turbo:** pedido guardado → compra simulada → treino aplicado sozinho (+10 em DEF). O teto de 90 foi respeitado (80 → 90; a próxima tentativa foi recusada e o crédito ficou guardado). Treinar longe da estação foi recusado.
  - **Fusão:** ficou com o maior IV de cada atributo; badge "Primeira Fusão".
  - **Incubadora:** filhote com IVs herdados dos pais; badge "Primeira Mutação".
  - **Treinador:** luta contra Baltazar vencida, insígnia e prêmio de 800 moedas e 3 Cargas Boas. A Cinza Moraes foi desbloqueada.
  - **Gamepasses (simulados):** VIP (tag e +10%), 4º acompanhante (time 4), Sorte x2 e Espaço Extra (bolsa 55). Com a Sorte do Servidor, a sorte foi de 1 para 4, e o anúncio saiu com o nome de quem comprou.
  - **Códigos:** `" slimefofo "` deu 500 moedas, o reuso e um código inexistente foram recusados.
  - **Sala VIP:** a porta teleportou o jogador para dentro.
  - **Rankings:** placares e atributos publicados.
  - **Painéis:** Treino, Missões, Perfil e Loja montados sem erro. Também foram testados no celular (Galaxy A06).
- **Bugs achados e corrigidos:**
  - "Insígnia Insígnia Broto" repetido.
  - O botão Fechar do painel ficava sob a lista de jogadores do Roblox.
  - O cabeçalho da Bolsa não atualizava com o 4º acompanhante.
  - No celular, o menu cobria o botão da Bolsa e a última linha saía da tela.
  - A ferramenta de simulação criava o time do treinador do lado errado.
  - Selene apontava 3 avisos antigos.
- **Não testado ao vivo:**
  - Compras reais, Badges reais e OrderedDataStore: precisam de IDs reais e do place publicado.
  - Troca entre dois jogadores: coberta por testes; para testar ao vivo, use Studio → Test → 2 Players.

## Ferramentas e testes

- `lune run tools/run_tests`: **117 testes** passando. `tools/round6_tests.luau` tem 23 testes novos: config, atributos, sorteio de IV, piso das cargas, nota, `uid` estável, herança, fusão por máximo, treino, Físico × Elemental, imunidade, velocidade/IV, missões UTC, reroll, login, Slimedex, códigos, gamepasses, produtos novos, Rewards, migração, treinadores e linhas do painel de missões.
- Simulações:
  - `lune run tools/simulate_ivs`: distribuição de IV, notas e herança.
  - `lune run tools/simulate_battles [n]`: confrontos de referência, chefes e treinadores.
  - `lune run tools/simulate_stars`: ritmo de estrelas e renda, como na rodada 5.
  - `lune run tools/export_localization`: gera o CSV de tradução.
- `StudioDebug` ganhou os comandos `json` (lê campos do perfil) e `patch` (troca campos de topo), só no Studio.
- stylua e selene: 0 avisos.

## Revisão de segurança dos RemoteEvents

Revisei todos os handlers `OnServerEvent` e `Triggered`. Nenhum caminho permite duplicar moedas ou itens, deixar saldo negativo ou passar dos tetos (IV 90 no treino, compras únicas, códigos, missões, Slimedex e treinadores). Os remotes de simulação são destruídos fora do Studio e conferem `IsStudio()` de novo. Nas trocas, tudo é revalidado na hora de executar.

**Corrigido nesta rodada:**
- **Bônus de grupo:** `IsInGroup` pode ceder a thread, então dois pedidos simultâneos podiam resgatar o bônus duas vezes. Agora o servidor confere o resgate de novo depois da consulta.
- **Gamepass comprado:** o evento `PromptGamePassPurchaseFinished` agora é confirmado com `UserOwnsGamePassAsync`. Se essa consulta falhar, o servidor aceita o evento.
- **Histórico de recibos:** guarda os últimos 200 PurchaseIds (antes eram 50).
- **Vitrine da barraca:** o laço para no teto de vitrines e não percorre mais a lista inteira enviada pelo cliente.

**Aceitos (risco baixo):**
- Loja de cargas, chocadeira, Incubadora, Ateliê, Fusão e melhorias do lab não checam a distância no servidor. O jogador consegue usar esses painéis de qualquer lugar, mas não ganha nada além de não precisar andar até a estação. Só o treino exige estar na estação.
- Lutas não checam a zona liberada. A zona continua bloqueada pela barreira física e pelo sistema de chocar.

## Pendências

- Traduzir para en os textos antigos (rodadas 1–4) que ainda estão fixos em pt-BR dentro dos painéis (Laboratório, Ovos, Loja, Zonas, Ateliê, Luta). As chaves novas já seguem o padrão `Locale.t`.
- Escolher músicas e efeitos licenciados e preencher `Config/Audio.luau` (hoje é silêncio).
- Testar a troca e a Sorte do Servidor com 2 ou mais jogadores (Studio → Test → Clients and Servers).
- Depois de publicar: conferir os rankings (OrderedDataStore), os Badges e as compras reais em um servidor de teste.
- O Rojo em execução não recarregou o `default.project.json` novo (a pasta `ReplicatedFirst/Carregando`). No playtest, o script foi criado direto no Studio. Reinicie o `rojo serve` para ele passar a sincronizar daqui.

## O que o Raphael precisa fazer manualmente

1. **Creator Hub → Monetização → Passes** (crie e cole o id em `Config/Monetization.luau`, campo `gamePassId`):
   - Sorte x2: 199 R$
   - Moedas x2: 249 R$
   - VIP: 299 R$
   - 4º Acompanhante: 149 R$
   - Espaço Extra: 99 R$

   Os preços são sugestões, conferidos no `robuxLabel`.
2. **Creator Hub → Developer Products** (crie e cole o id em `Config/DevProducts.luau`, campo `productId`):
   - Pacotes: `pacote_cargas_super`, `pacote_cargas_mestras`, `pocao_sorte`
   - Cosméticos: `cosm_coroa_dourada`, `cosm_chapeu_mago`, `cosm_oculos_estrela`, `cosm_asas_anjo`, `cosm_rastro_arcoiris`, `pacote_realeza`
   - Fusão: `fusao_robux_p`, `fusao_robux_m`, `fusao_robux_g`, `fusao_robux_xg`
   - Outros: `pular_incubadora`, `pacote_inicial`, `sorte_servidor`, `treino_turbo`, `moedas_p`, `moedas_m`, `moedas_g`

   Use o preço de `robuxLabel` de cada um. O `ValidateConfig` recusa id repetido.
3. **Badges** (Creator Hub → Associated Items → Badges): crie as 13 conquistas de `Config/Badges.luau` e as 6 insígnias dos treinadores (`Config/Trainers.luau`, campo `badgeId`). Cada badge criado tem um custo de upload no Roblox; dá para começar só pelas principais. Com id 0, a conquista fica só no perfil, sem erro.
4. **Grupo:** crie o grupo do jogo e cole o id em `Config/Monetization.luau` → `group.groupId`. Com 0, o bônus fica desligado.
5. **Códigos:** revise a lista e as datas em `Config/Monetization.luau` → `codes` antes de divulgar.
6. **Game Settings → Security:** ative "Enable Studio Access to API Services" para testar DataStore e rankings no Studio. Publique antes de testar compras.
7. **Localização:** em Creator Hub → Localization, ligue a tradução automática e suba `localization/slime_lab.csv`. A tabela também é criada em tempo de execução.
8. **Áudio:** cole os ids de música e efeitos licenciados em `Config/Audio.luau`.
9. **Analytics:** depois de publicar, os dados aparecem em Creator Hub → Analytics (funil de onboarding, economia e eventos próprios). Os eventos feitos no Studio não são gravados.
10. **Rojo:** reinicie o `rojo serve` para sincronizar o `ReplicatedFirst`.
