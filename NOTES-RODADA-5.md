# Rodada 5: nomes próprios, apelidos, trocas, Laboratório de Mutação, frascos que rendem e eventos globais

Branch `feat/mvp-zona1`. Segue a arquitetura das rodadas anteriores: números em `src/shared/Config/*`, regras puras em `src/shared/*` (testadas no Lune), servidor autoritativo e ProfileStore.

## 0. Nomes próprios das espécies

- As 72 espécies base ganharam nomes originais em pt-BR, ligados ao elemento e ao visual (ex.: Brasinha, Gotícula, Faiscote, Magmolho). Os ids (`slime_fogo_01`…) **não mudaram**, então nenhum save quebra.
- Mais **16 mutantes** novos em `Config/Mutants.luau` (`mut_*`). Cada um é híbrido de dois elementos: `elementId` vale para a luta, e `secondaryElementId` só muda o visual (cor misturada e 3 peças do kit do 2º elemento).
- Os mutantes ficam em `config.AllSlimes` e `slimesById`, mas **fora de `config.Slimes`**. Por isso ovos, biomas e super raros continuam usando só as 72 espécies base.
- `ValidateConfig.round5` recusa nome repetido, nome com número e par de elementos com dois mutantes.
- **Slimedex** (painel novo): mostra as 88 espécies por elemento, mais o grupo "Mutantes". As espécies que você ainda não teve aparecem como ???. A lista de vistas fica em `data.dex`, marcada a cada `Remotes.push`.

Nenhum nome é marca registrada nem vem de Pokémon ou Digimon (todos foram criados para o jogo).

| id | Elemento | Raridade | Nome |
|---|---|---|---|
| `slime_normal_01` | Normal | Comum | Gelatino |
| `slime_normal_02` | Normal | Incomum | Bolotinha |
| `slime_normal_03` | Normal | Comum | Pudinzinho |
| `slime_normal_04` | Normal | Épico | Manjarão |
| `slime_fogo_01` | Fogo | Comum | Brasinha |
| `slime_fogo_02` | Fogo | Incomum | Fagulho |
| `slime_fogo_03` | Fogo | Comum | Chamusco |
| `slime_fogo_04` | Fogo | Épico | Magmolho |
| `slime_agua_01` | Água | Comum | Gotícula |
| `slime_agua_02` | Água | Incomum | Marolinha |
| `slime_agua_03` | Água | Comum | Poçinha |
| `slime_agua_04` | Água | Épico | Marejão |
| `slime_planta_01` | Planta | Comum | Brotinho |
| `slime_planta_02` | Planta | Incomum | Folhudo |
| `slime_planta_03` | Planta | Comum | Ramelo |
| `slime_planta_04` | Planta | Épico | Florestão |
| `slime_eletrico_01` | Elétrico | Comum | Faiscote |
| `slime_eletrico_02` | Elétrico | Incomum | Choquito |
| `slime_eletrico_03` | Elétrico | Comum | Pilhinha |
| `slime_eletrico_04` | Elétrico | Épico | Trovejão |
| `slime_gelo_01` | Gelo | Comum | Friozinho |
| `slime_gelo_02` | Gelo | Incomum | Geadinha |
| `slime_gelo_03` | Gelo | Comum | Picolim |
| `slime_gelo_04` | Gelo | Épico | Nevascão |
| `slime_lutador_01` | Lutador | Comum | Soquinho |
| `slime_lutador_02` | Lutador | Incomum | Gingado |
| `slime_lutador_03` | Lutador | Raro | Capoeiro |
| `slime_lutador_04` | Lutador | Épico | Punhão |
| `slime_veneno_01` | Veneno | Comum | Lodinho |
| `slime_veneno_02` | Veneno | Incomum | Peçonhento |
| `slime_veneno_03` | Veneno | Raro | Acidelo |
| `slime_veneno_04` | Veneno | Épico | Toxicão |
| `slime_terra_01` | Terra | Comum | Torrãozinho |
| `slime_terra_02` | Terra | Incomum | Barrolho |
| `slime_terra_03` | Terra | Raro | Cascalhudo |
| `slime_terra_04` | Terra | Épico | Terremotão |
| `slime_voador_01` | Voador | Comum | Brisinha |
| `slime_voador_02` | Voador | Incomum | Planadinho |
| `slime_voador_03` | Voador | Raro | Ventarola |
| `slime_voador_04` | Voador | Lendário | Ciclonão |
| `slime_psiquico_01` | Psíquico | Comum | Cismadinho |
| `slime_psiquico_02` | Psíquico | Incomum | Hipnolho |
| `slime_psiquico_03` | Psíquico | Raro | Mirageiro |
| `slime_psiquico_04` | Psíquico | Lendário | Oraculão |
| `slime_inseto_01` | Inseto | Comum | Besourinho |
| `slime_inseto_02` | Inseto | Incomum | Zunzum |
| `slime_inseto_03` | Inseto | Raro | Casulento |
| `slime_inseto_04` | Inseto | Lendário | Escaravelhão |
| `slime_pedra_01` | Pedra | Comum | Pedrisco |
| `slime_pedra_02` | Pedra | Incomum | Seixinho |
| `slime_pedra_03` | Pedra | Raro | Rochedo |
| `slime_pedra_04` | Pedra | Lendário | Monolitão |
| `slime_fantasma_01` | Fantasma | Comum | Vultinho |
| `slime_fantasma_02` | Fantasma | Incomum | Sussurrim |
| `slime_fantasma_03` | Fantasma | Raro | Arrepiado |
| `slime_fantasma_04` | Fantasma | Lendário | Espectrão |
| `slime_dragao_01` | Dragão | Comum | Escaminha |
| `slime_dragao_02` | Dragão | Incomum | Garrinha |
| `slime_dragao_03` | Dragão | Raro | Chifrudo |
| `slime_dragao_04` | Dragão | Lendário | Ancestrálio |
| `slime_sombrio_01` | Sombrio | Comum | Breuzinho |
| `slime_sombrio_02` | Sombrio | Incomum | Sombrelo |
| `slime_sombrio_03` | Sombrio | Raro | Noturnelo |
| `slime_sombrio_04` | Sombrio | Mítico | Eclipsão |
| `slime_metal_01` | Metal | Comum | Parafusinho |
| `slime_metal_02` | Metal | Incomum | Latinha |
| `slime_metal_03` | Metal | Raro | Engrenado |
| `slime_metal_04` | Metal | Mítico | Titanão |
| `slime_fada_01` | Fada | Comum | Purpurinha |
| `slime_fada_02` | Fada | Incomum | Encantim |
| `slime_fada_03` | Fada | Raro | Orvalhinha |
| `slime_fada_04` | Fada | Mítico | Celestina |
| `mut_vaporelo` | Fogo + Água | Raro | Vaporelo |
| `mut_pimentinho` | Fogo + Planta | Raro | Pimentinho |
| `mut_aguape` | Água + Planta | Raro | Aguapé |
| `mut_geladinho` | Gelo + Água | Raro | Geladinho |
| `mut_lamacudo` | Terra + Água | Raro | Lamaçudo |
| `mut_grilofolha` | Inseto + Planta | Raro | Grilofolha |
| `mut_cogumelento` | Veneno + Planta | Raro | Cogumelento |
| `mut_granizo` | Pedra + Gelo | Raro | Granizo |
| `mut_enguicho` | Elétrico + Água | Épico | Enguicho |
| `mut_vulcanito` | Fogo + Terra | Épico | Vulcanito |
| `mut_parafusca` | Elétrico + Metal | Épico | Parafusca |
| `mut_sonhim` | Psíquico + Fada | Épico | Sonhim |
| `mut_trovoante` | Voador + Elétrico | Épico | Trovoante |
| `mut_punhaco` | Lutador + Metal | Épico | Punhaço |
| `mut_assombreu` | Fantasma + Sombrio | Lendário | Assombreu |
| `mut_fornalhudo` | Dragão + Fogo | Lendário | Fornalhudo |

## 0b. Apelido do slime

- Botão **Nome** na Bolsa e no Laboratório. O servidor (`NicknameService`) passa o texto por `TextService:FilterStringAsync` (contexto PublicChat) e `GetNonChatStringForBroadcastAsync`. **Só a versão filtrada é salva** (`slime.nickname`) e mostrada a qualquer pessoa.
- Limite de 20 letras (UTF-8), recarga de 10 s e texto vazio = volta ao nome da espécie (`Config/Nicknames`).
- Se o filtro falhar, o texto é recusado. Se o texto vier todo em "###", também é recusado.
- Onde aparece: placa do acompanhante ("Bolinha (Magmolho) ★★"), bolsa, laboratório, prateleira, janela de troca e barraca. O formato é sempre **apelido + espécie**, para ninguém ser enganado numa troca.

## 1. Trocas entre jogadores

Regras em `shared/Trade.luau`, serviço em `server/Services/TradeService.luau` e números em `Config/Trading.luau`.

- **O que pode ser trocado:** moedas, slimes e materiais de chefe. Nunca Robux, cargas, poções, créditos de fusão, pulos da incubadora ou cosméticos, porque itens comprados com Robux não entram em troca. Uma troca não tem nada aleatório (não é aposta).
- **Fluxo:**
  1. Pedido (painel Trocas ou barraca) → o outro aceita.
  2. Os dois montam a oferta.
  3. Os dois aceitam → contagem de **3 s**. Qualquer mudança na oferta zera os dois aceites e a contagem.
  4. `Trade.execute` revalida tudo (moedas, posse, trava, incubadora, último slime, espaço e uid repetido entre os perfis) e só depois move tudo, **sem ceder a thread**: ou a troca acontece inteira, ou nada muda.
  5. Os dois perfis são salvos (`profile:Save()`).
- **Log:** fica nos dois perfis (`data.tradeLog`, as 30 mais recentes; o painel mostra as 10 últimas) e no DataStore `SlimeLab_TradeLog_v1`, com uma chave por troca (desligado no Mock do Studio).
- **Idade mínima da conta Roblox:** 3 dias (`minAccountAgeDays`). No Studio a regra é ignorada, porque os jogadores de teste têm conta "nova". Também é preciso ter terminado o tutorial.
- **Trava de 24 h** (`lockSeconds`) para slime recém-capturado, chocado, nascido na incubadora, fundido ou **recebido em troca** (`relockOnTrade`, contra repasse rápido). Saves antigos não têm trava.
- **Taxa de 5%** das moedas oferecidas, arredondada para cima. Ela some da economia: quem recebe ganha o resto.
- **Praça de Trocas** a oeste da praça central (`WorldLayout.tradePlaza`), com 6 barracas:
  - aperte E numa barraca livre para ocupar;
  - no painel, escreva uma frase (até 40 letras, filtrada) e escolha até 3 slimes em destaque;
  - outro jogador que aperta E na sua barraca manda um pedido de troca;
  - quem se afasta por mais de 20 s perde a barraca.

## 2. Laboratório de Mutação

Regras em `shared/Breeding.luau`, serviço em `BreedingService`, números em `Config/Breeding.luau`. A máquina fica no laboratório, em (16, 0, -13).

- **Como funciona:** você coloca 2 slimes e paga o custo; quando o timer acaba, coleta o ovo.
- **Resultado do ovo:**
  - **15% mutante**, se o par de elementos tiver um. Senão, essa fatia volta para os pais.
  - O resto é a espécie de um dos pais, 50% para cada.
  - Depois, um teste de aura à parte: 4% (Brilho 85 / Prisma 15).
- **O filhote** nasce 0★, nível 1 e com trava de troca.
- **Os pais não são consumidos:** ficam presos até a coleta (não dá para trocar, fundir ou liberar) e depois entram em recarga, contada a partir do fim do timer.
- Celestina (`slime_fada_04`, drop exclusivo de chefe) **não entra na incubadora** (`excludedSlimeIds`).
- **Pular com Robux:** produto `pular_incubadora` (**id placeholder 4001**). Deixa o ovo pronto na hora, sem mudar o sorteio. Sem ovo em andamento, guarda 1 pulo (botão "Usar pulo guardado"). O recibo é idempotente, como os demais.

O timer, a recarga e o custo seguem a maior raridade dos dois pais. Um par que pode gerar mutante soma +30 min ao timer.

| Raridade | Timer | Recarga dos pais | Custo |
|---|---|---|---|
| Comum | 30 min | 1 h | 400 |
| Incomum | 2 h | 6 h | 800 |
| Raro | 12 h | 24 h | 2.500 |
| Épico | 36 h | 72 h | 6.000 |
| Lendário | 48 h | 120 h | 12.000 |
| Mítico | 72 h | 168 h | 30.000 |

## 3. Frascos que rendem

- **Só os slimes expostos na prateleira rendem** (`Income.shelfPerSecond`, `Config/Flasks`). O resto da bolsa parou de render. **É uma mudança de economia em relação à rodada 4.**
- **Moedas por minuto** = valor da raridade × (1 + 0,25 × estrelas) × mutação (Dourado ×2 etc.).

| Comum | Incomum | Raro | Épico | Lendário | Mítico |
|---|---|---|---|---|---|
| 2 | 5 | 12 | 30 | 90 | 360 |

- **Offline:** 10% da renda, até **8 h**. O valor fica em `flaskPending` e, ao entrar, aparece o aviso "Seus frascos renderam X moedas… [Coletar]". Também dá para coletar no painel Laboratório.
- **Prateleira:** 3 slots de início, até **10**. Cada slot novo custa 1.500 / 4.000 / 9.000 / 18.000 / 35.000 / 60.000 / 100.000 moedas (`Showcase.upgradeCosts`). O botão fica no painel Laboratório. Cada frasco mostra "+X moedas/min".

## 4. Eventos globais rotativos

Regras em `shared/WorldEvents.luau`, serviço em `EventService` (publica atributos no ReplicatedStorage) e efeitos no cliente em `client/EventFx`.

- **Ritmo:** o primeiro evento sai 5–10 min depois do servidor subir; depois, um a cada **30–45 min**. Cada um dura **5–10 min** e não repete o anterior. Há uma faixa de aviso 30 s antes e uma faixa com contagem durante o evento.

| Evento | Efeito | Céu |
|---|---|---|
| Chuva de Meteoros | super raros ×3 | noite e estrelas cadentes |
| Tempestade Elétrica | Elétricos nascem ×3, captura de Elétricos ×1,5 | relâmpagos |
| Lua Prisma | +5% de aura Prisma na captura e na incubadora | lua grande rosa |
| Neblina Assombrada | Fantasma e Sombrio ×3 | neblina |
| Maré Dourada | frascos rendem ×2 | entardecer dourado |
| Eclipse Mutante | chance de mutante ×2 | eclipse |
| Natal Nevado (`enabled = false`) | Gelo ×3 | neve |

- **Sistema genérico:** os modificadores (`superRareSpawnMult`, `elementSpawnMult`, `elementCaptureMult`, `bonusAura`, `flaskIncomeMult`, `mutantChanceMult`) e o visual (`sky`) vêm todos da config.
- **Sazonais:** usam `season = { from = {mês, dia}, to = {mês, dia} }` (aceita virar o ano) e `forceInSeason`. **Para a rodada 7:** troque `enabled = false` para `true` no `natal_nevado` (e, se quiser só eventos de Natal na janela, use `forceInSeason = true`).
- **Bônus de captura:** entra no mesmo fator de sorte da fórmula, então a chance mostrada na luta é a sorteada.

## Balanceamento (`lune run tools/simulate_stars`, 1 h/dia, mediana)

A simulação agora inclui a renda da prateleira de referência (Épico + 2 Raros + Incomum = 0,98 moeda/s) e a incubadora: 1 ovo deixado ao sair, mais os que cabem na hora de jogo, limitados pelo timer e pela recarga, e pagando o custo.

| Raridade (alvo) | 5★ rodada 4 | 5★ rodada 5 (normal) | Pagante |
|---|---|---|---|
| Comum (Brasinha) | 7 d | **7,3 d** (meta 1–2 semanas) | 6,9 d |
| Incomum (Fagulho) | 11 d | 11,6 d | 10,9 d |
| Raro (Cascalhudo) | 65 d | 29 d | 23,7 d |
| Épico (Magmolho) | 752 d | 129 d | 110 d |
| Lendário (Ancestrálio) | >1.500 h | ~1.077 d | 636 d |
| Mítico (Celestina) | 197 d | 199 d (não entra na incubadora) | 199 d |

Decisões:
- A primeira rodada de números deixava o Comum em 5,7 d e o Épico em 42 d, porque uma incubadora rende ~1 ovo por dia.
- Por isso os timers do Épico para cima passam de 24 h e as recargas ficaram longas.
- O fator offline voltou a 10% (igual à rodada 4).

## Ferramentas e testes

- `lune run tools/run_tests`: **94 testes**. São 14 novos em `tools/round5_tests.luau`: nomes, mutantes, apelido, troca atômica e taxa, reset dos aceites, travas e duplicação, sanitização da oferta, incubadora, pulo Robux idempotente, frascos com teto offline, eventos e sazonais, migração de perfil e chaves de localização.
- Textos novos com chave pt/en em `shared/Locale.luau` (`Locale.t`). Os textos antigos continuam em pt-BR direto.
- `StudioDebug` ganhou os comandos `event` ({id, seconds}), `offline` ({seconds}) e `incubatorReady`. O `seed` aceita apelido (6º campo).
- stylua e selene limpos.

### Playtest no Studio (MCP)

- **Output:** só os avisos conhecidos (ProfileStore Mock e `rbxassetid://203785492`).
- **Validado:**
  - renda da prateleira de 47/min (Brasinha 2 + Magmolho 2★ 30 × 1,5);
  - incubação Brasinha + Gotícula: −400 moedas, aviso de mutante possível e chances 42,5/42,5/15 (Vaporelo);
  - apelido "  Fofinho   da Silva " salvo filtrado e limpo;
  - liberar um pai preso foi recusado;
  - coleta do ovo;
  - offline: aviso com "Coletar 2.256" e coleta de 282 (1 h × 47/min × 10%);
  - Chuva de Meteoros forçada: faixa "EVENTO: Chuva de Meteoros · 1:22", céu à noite e meteoros;
  - barraca: ocupada, frase filtrada na placa e o prompt virou "Propor troca";
  - placa do acompanhante "Bolinha (Magmolho) ★★";
  - painéis Mutação, Trocas (inativo e ativo com contagem), Slimedex e Laboratório montados sem erro.
- **Não testado ao vivo:** a troca entre **dois jogadores**. O MCP só tem um jogador; a lógica está coberta pelos testes do Lune. Teste com Studio → Test → Clients and Servers → 2 Players.

## Pendências

- Testar a troca com 2 jogadores reais (ver acima).
- As chances de spawn do painel Zonas são cacheadas e não mostram o bônus do evento ativo. Hoje só a faixa do evento explica o bônus.
- Só existe 1 incubadora (`Breeding.slots = 1`). Expandir com moedas/gamepass fica para depois.
- Os textos antigos (rodadas 1–4) ainda não usam `Locale`.
- A barraca mostra só texto (sem modelo 3D dos slimes em destaque).

## O que o Raphael precisa fazer manualmente

1. **Creator Hub → Monetização → Developer Products:** criar "Pular incubadora" (sugestão: 29–49 R$) e trocar o `productId = 4001` em `Config/DevProducts.luau` pelo id real. Os ids 1001–1003, 2001–2010 e 3001–3004 das rodadas anteriores continuam placeholders.
2. **Publicar o place e ligar "Enable Studio Access to API Services"** para testar o log global de trocas (DataStore `SlimeLab_TradeLog_v1`) e o save real.
3. Fazer o **teste de troca com 2 jogadores** no Studio.
4. **Decisões de design:**
   - **A bolsa não rende mais, só a prateleira.** Rever se os preços de slot (1.500 → 100.000) estão bons.
   - **O pulo da incubadora tem preço único**, seja um timer de 30 min ou de 72 h. Avaliar faixas de preço (como na fusão) ou limitar o pulo às raridades baixas.
   - **Recebido em troca volta a travar por 24 h.** Isso evita repasse rápido, mas pode irritar. Desligue com `relockOnTrade = false`.
   - **Taxa de 5% só sobre moedas.** Trocar apenas slimes não tem custo.
5. **Rodada 7:** ligar `natal_nevado` em `Config/WorldEvents.luau`.
