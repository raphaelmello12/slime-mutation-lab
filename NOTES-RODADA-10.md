# Rodada 10: bônus sociais, Modo Laboratório, economia, captura, loja e polimento

Branch `feat/mvp-zona1`. Nenhum push. Testes: `lune run tools/run_tests` → **232 ok, 0 falharam**. `stylua` e `selene` limpos.

## Commits (do mais antigo ao mais novo)

| Commit | O quê |
|---|---|
| `789cd4a` | Parte 0, itens 1–5b: convite, Premium, favorito, avisos fora do jogo, Modo Laboratório (farm AFK) |
| `86088d8` | Ferramenta de sincronizar o repositório com o Studio sem o plugin do Rojo |
| `b3c839a` | 5c: economia rebalanceada + simulador antes/depois + `docs/economia.md` |
| `1b61cf0` | 5d: animação de captura por raridade |
| `292db2f` | Itens 6/7: S12 e Pacote Inicial Direto |
| `0c45af7` | Parte 1: loja de Robux nova |
| `c37c603` | Parte 1: revisão das auras |
| `08f2836` | Hud: gancho da pistola por atributo |
| `55baf62` | Parte 1: regras das cargas especiais na loja |
| `83af55f` | Parte 2: analytics (funil da Loja, 1ª compra, erros) |
| `a347145` | Parte 2: sons |
| `78395f1` | Parte 2: 1ª captura garantida |
| `31f2dbe` | Parte 2: inglês na LocalizationTable |
| `7196464` | Parte 2: balanço final (chefes, arbitragem) |
| `fb6b572` | Parte 2: erros amigáveis na troca |
| `c93a07b` | Parte 2: conformidade (nome fora do Analytics) + AUDITORIA 3b |
| `389b75e` | Parte 2: UI mobile/PC (achados do playtest) |
| `c7eb0e3` | Parte 2: ajuda de iniciante até a 1ª captura (achado do playtest) |

---

## Parte 0

### 1–3. Convite, favorito e Premium
- **Convidar:** botão "👥 Convidar" (`SocialService:PromptGameInvite`). O bônus é **+10% de moedas por amigo jogando no mesmo servidor, até 3**. Nada é dado por mandar convite.
- **Favorito:** `PromptSetFavorite` uma vez, 4 s depois da 1ª captura Rara ou melhor. **Sem recompensa.**
- **Premium:** +10% de moedas.
- **Teto:** tudo junto passa por `shared/CoinBonus`. Passes × (1 + sociais), sociais até +40%, total até **x3**. A coleta offline só leva os passes.

### 4. Avisos fora do jogo (opt-in)
- `ExperienceNotificationService`. A permissão é pedida ao começar a 1ª mutação (o Roblox limita a 1x a cada 30 dias). Também dá para ligar nas Opções.
- Dois avisos: **mutação pronta** e **Ovo de Chefe de volta** (21h05 BRT). No máximo 1 por dia, nunca promocional.
- Fila global no MemoryStore; qualquer servidor envia quando o horário vence.
- **Desligado até ter os ids das strings** (`Config/Engagement.notifications`) e o pacote Open Cloud (ver passos manuais).

### 5 / 5b. Modo Laboratório (farm AFK)
- A **Estação de Farm** no laboratório rende `(2 + 0,2 × nível) × degrau` moedas por minuto. Degraus x1 / x1,25 / x1,5 / x2 aos 0/15/30/60 min parados lá, com teto diário.
- Com a farm ligada, os frascos rendem 25%. Assim, parado rende **~30–35% de caçar**.
- **Sem burlar o kick de inatividade:** antes do kick, o cliente pede reconexão (TeleportService) e a farm retoma, além do aviso de inatividade.

### 5c. Economia
Tudo em **`docs/economia.md`**: fontes, sumidouros, bônus, tabelas antes/depois e onde mexer. Simulador: `lune run tools/simulate_economy [rodadas] [dias] [perfil] [antes|depois]`.

Resumo:
- frascos Lendário/Mítico 90/360 → 55/140 por minuto;
- 4 melhorias do laboratório (Destilador, Incubadora Rápida, Farm Turbo, Armazém);
- Tônico de Sorte (preço sobe com o nível);
- Super/Mestra também por moedas (nv 12 / nv 25);
- teto de sorte x8.

Resultado: nenhum perfil acumula (saldo ≈ 1 dia de renda; o pagante chegava a 98 dias). O ritmo de nível não mudou: 3 h/dia → **nv20 no dia 6,8** (`tools/simulate_xp`).

### 5d. Animação de captura
- Regras em `shared/CaptureFxRules`, tela em `client/CaptureFx`, valores em `Config/RarityStyle.capture`.

| Raridade | Nível | Balanços | Cartão |
|---|---|---|---|
| Comum / Incomum | rápido (< 1,5 s, pula com um toque) | 1 | 1,0 / 1,1 s |
| Raro / Épico | brilho, clarão | 2 | 1,8 / 2,2 s |
| Lendário / Mítico | épico: zoom, raios, tela escura, confete, banner para todos | 3 | 3,2 / 3,8 s |
| Super raro e canto escondido | sempre épico, cartão de pelo menos 3,2 s | 3 | |

- Escape ("Escapou!") e fuga ("Fugiu!") são curtos.
- Efeitos reduzidos cortam partículas, zoom e raios.
- Pool de 80 partículas; fila de até 2 animações.
- Telas: `docs/screens/captura/` (raro, mítico, super raro escondido, escape). O 3D (fantasma puxado, partículas no mundo) sai preto nas capturas do MCP.

### 6. S12: cargas fora dos "aleatórios pagos"
`Config/Policy.paidRandomProducts` agora tem **só os Ovos Premium (1/3/10)**.

**Por quê:** o que se compra num pacote de cargas é fixo e conhecido antes da compra (ex.: 5 Cargas Super); nada é sorteado no recibo. O sorteio só acontece ao **usar** a carga numa captura, igual à carga ganha jogando, como uma Pokébola. A chance de captura de cada carga continua no cartão da loja.

Consequências:
- os pacotes voltam a aparecer no Brasil e nas outras regiões restritas;
- o slime capturado com carga paga não precisa de marca de "pago".

AUDITORIA S12 ✅. **Confirmar com o Raphael** (está como 🙋 na seção 3b).

### 7. Pacote Inicial Direto
`pacote_inicial_direto`, **79 R$, 1x por conta**, só itens fixos:
- Mochila de Frascos (cosmético exclusivo);
- 1 Treino Turbo;
- crédito de Fusão M;
- +5 espaços no laboratório.

Vale 170 R$ pelos preços avulsos (−54%). O Pacote Inicial normal caiu de 99 para **59 R$** (vale 109, −46%).

---

## Parte 1

### Loja de Robux (`Config/Shop`, `shared/ShopLayout`, `client/ShopPanel`)
- **Abas:** Destaques, Ovos, Passes, Cosméticos, Aceleradores, Cargas (moedas).
- **Selos, sempre calculados e nunca inventados:**
  - "Melhor valor": menor R$ por ovo;
  - "Entrada": o mais barato dos Destaques entre 25 e 49 R$;
  - "-N%": valor avulso real do conteúdo, só a partir de 20%;
  - "1x por conta" e "Permanente".
- **Antes de comprar:** confirmação com o conteúdo em toda compra; "Chances" nos ovos; chance de captura em todo produto com cargas; "Prévia" nos cosméticos.
- **Id 0 (produto ainda não criado):** no jogo aparece "Esse item ainda não está à venda". No Studio, o aviso manda usar "Simular".
- **Servidor:** recibo idempotente; oferta 1x bloqueada no `PurchaseGate`; passes restaurados na entrada (`UserOwnsGamePassAsync`); PolicyService por jogador.
- **Regra de ouro:** tudo da loja também sai jogando, e nenhum produto dá moedas.
- Testado no Studio: abas, selos, confirmação, compra simulada do Direto (espaços 30, Turbo, Fusão M, mochila), segunda compra bloqueada, cosmético comprado e equipado.
- Telas: `docs/screens/loja/`.

### Auras (`shared/AuraRules`, `client/AuraVisual`)
**Revisão:** com muitos slimes, cada aura punha um Highlight, e o Roblox desenha no máximo 31.

**Agora:**
- **orçamento de 20 Highlights**; acima disso vira uma PointLight ("AuraLuz") na cor da aura;
- partículas misturam a cor da aura com a do elemento (45%);
- efeitos reduzidos e gráficos leves cortam partículas e estrelas (sem zerar).

Conferido no Studio: 30 slimes deram 20 Highlights e 15 luzes, e a contagem volta a 0 ao destruir.

Também corrigido: tabelas fracas guardando Instances perdiam entradas vivas (contador e estrelas do Mítico paravam). Viraram tabelas fortes com limpeza.

As auras são 3D e saem pretas nas capturas do MCP. Descrição:
- Brilho: faíscas douradas;
- Prisma: arco-íris girando;
- Mítico: 2 estrelas orbitando e luz.

### Skins e acessórios
O sistema modular de cosméticos (rodada 8) ganhou a Mochila de Frascos (costas, exclusiva do Pacote Direto, 20.000 moedas fora dele). Tela: `docs/screens/cosmeticos/atelie.jpg`.

### Itens de captura especial
O cartão de cada carga mostra:
- multiplicador de chance;
- aura gravada (só visual);
- **piso de IV** (`Potential.chargeFloor`);
- todas as fontes grátis (moedas a partir do nível, chefes, missões, Slimedex, treinadores).

Testes: carga com aura sai de graça, efeito limitado, e a Lua Prisma só soma quando não veio aura.

---

## Parte 2

### Tutorial: 1ª captura em menos de 60 s
- **1ª captura garantida** num Comum/Incomum atordoado (`Config/Tutorial.firstCapture`), 1x por conta; a UI mostra 100%. Antes era em média ~12 lutas (8% por carga, pity 30).
- **Ajuda de iniciante (achada no playtest):** o inicial perdia muitas lutas na Clareira por tipo, por exemplo Água contra Planta. O teste antigo só olhava as vitórias e escondia isso.

  | Inicial | Fogo | Planta | Gelo | Pedra | Água | Elétrico |
  |---|---|---|---|---|---|---|
  | Derrota antes | 7% | 33% | 33% | 46% | 63% | 86% |
  | Derrota agora | 0% | 0% | 0% | 0% | 0% | 0% |

  Até a 1ª captura, o selvagem Comum luta com 45% do HP e 35% do dano; o Incomum com 30%/20%. A mensagem da luta avisa. O ajuste de dano é direto porque o atributo de ataque quase não mexe no dano (termo de nível + tipo).
- **Estimativa do teste:** 24 s (spawn → incubadora → chocar → Clareira → luta de até 12 s → aspirar).
- **Playtest real no Studio** com o Elétrico: chocou, lutou com ajuda, atordoou com 100% em todas as cargas e capturou. Telas em `docs/screens/tutorial/`.

### Feedback visual e sonoro
- Som de clique em todo botão; "vitória" quando o selvagem é atordoado; subida de nível; sons da captura.
- **Fontes dos sons:** só áudio da Roblox (`Roblox_UI_*`) e do APM Music (licenciado pela Roblox). Ids em `Config/Audio.luau`.
- **Ouvir no Studio e trocar o que não agradar** (é só o id). A música segue 0, opcional.

### Idioma
- Chaves novas da loja (abas, selos, confirmar, chances, prévia, vazio, "não está à venda", regra de ouro) e da captura (Capturado, Super raro, Escapou, Fugiu, Pular, IV) com pt-BR e inglês.
- O jogo escolhe pelo `LocaleId` e dá para trocar nas Opções. Conferido no Studio em English.
- `lune run tools/export_localization` → `localization/slime_lab.csv` (571 chaves) para a Localization Table do Creator Hub. O servidor também cria a `SlimeLabTextos` em runtime.
- **Limite:** nomes e descrições de produtos, slimes e textos montados no servidor ainda são só pt-BR.

### UI mobile/PC (achados do playtest)
- **Escala única** (`shared/UiScale`): pela altura e **também pela largura**, então o painel de 700 px nunca passa da tela. Teste com PC, notebook, celular deitado e pequeno, tablet e TV.
- **Tela deitada:** com `Sensor`, o celular em pé virava retrato e a barra de 640 px estourava. Agora `LandscapeSensor`.
- **Dica do tutorial cortada:** com UIScale < 1, o AutomaticSize ficava ~2 px curto e o Roblox não desenha a última linha quebrada que não cabe inteira. A faixa do tutorial, o aviso e o evento agora medem a altura com `TextService` (`Ui.textPadding`). A dica desce quando o aviso tem 2 linhas.

### Erros amigáveis
- Falha ao abrir compra ou convite: "Não foi possível abrir… Tente de novo em instantes." O detalhe vai só para o Output. Um teste trava qualquer aviso que mostre `tostring(err)`.
- A troca nunca mostra código cru. Teste: todo código de recusa do `Trade`/`Compliance` tem texto.

### Balanço final
- **3 h/dia → nv20 no dia 6,8** (`tools/simulate_xp`, alvo 6–8).
- **Sem arbitragem** (teste novo):
  - nenhuma carga vendida por moedas, com a pistola no máximo e o pity, dá lucro vendendo o slime capturado;
  - a mutação (consome as entradas), no teto de tudo (IV 100, mutante, cor), vale menos que o custo + a venda das entradas;
  - o teste da rodada 8 continua: venda < 50% do custo, e ovo por moedas sem lucro.
- **Chefes vencíveis** (teste novo): com o melhor time que o nível deixa usar, 4 níveis depois de entrar na zona, pelo menos 3 espécies vencem ≥ 70%, e o time avançado vence ≥ 90% sem luta infinita.
  - **Matriarca do Lodo −10%** nos atributos. No nv 15–19 só o Raro de Veneno vencia, porque Água não tem Raro de Planta nem de Elétrico. Agora são 3 espécies.
  - Os chefes são solo (o co-op ainda não sincroniza).

### Conformidade
Revisão completa na **AUDITORIA, seção 3b**. Corrigido nesta revisão: **nome de jogador ia para o Analytics** dentro da mensagem de erro de script (ex.: `Workspace.<nome>.Humanoid`). `TelemetryRules.errorKey` troca `Players.<nome>` e os nomes do servidor por `<jogador>`, com teste.

### Analytics
- **Funil de onboarding** (rodadas anteriores) e **1ª captura**.
- **Funil recorrente "Loja":** 1 Abriu a loja → 2 Pediu uma compra → 3 Compra concluída.
- **Evento `PrimeiraCompra`** 1x por conta (`data.firstPurchaseAt`).
- **Erros de script** do servidor e do cliente (remote `Telemetria`): agrupados por mensagem sem caminho, números e nomes; até 10 por minuto, sem repetir a mesma em 5 min, até 10 do cliente por jogador. Desligado no Studio.

### Playtest no Studio (via MCP)
- **Do zero até a 1ª captura:** spawn → incubadora → escolha do elemento → choca → porta abre → Clareira → luta → atordoado → captura → cartão. Achados corrigidos: derrotas do inicial, dica cortada, aviso sobre a dica.
- **Loja:** em pt e en; compras simuladas.
- **Console:** sem erros. O único aviso é `ContentId 203785492 Asset type does not match`, que não vem de nenhuma instância do jogo (provavelmente um asset interno do Roblox); dá para ignorar.
- **Avisos fora do jogo** não funcionam no Studio.

---

## Ferramentas

- `lune run tools/run_tests`: 232 testes.
- `lune run tools/simulate_economy`, `simulate_xp`, `simulate_stars`, `load_test_wilds`.
- `lune run tools/export_localization`: CSV da Localization Table.
- **Sincronizar com o Studio sem o plugin do Rojo:**
  1. `python tools/studio_manifest.py` (gera `.studio_manifest.json`);
  2. `python -m http.server 8765 --bind 127.0.0.1` na raiz do repo;
  3. no Studio, em **Edit** (Play parado), barra de comando: `local c = game.ServerStorage.SincronizarRepo:Clone() return require(c)`.

  O módulo `SincronizarRepo` (de `tools/studio_sync.luau`) já está no ServerStorage do place.
- **StudioDebug**, servidor:
  - `game.ServerStorage.StudioDebug:Invoke("seed", {coins = …, slimes = {{id, stars, aura}}})`;
  - `...:Invoke("json", {keys = {"coins", "lifetime"}})`.

---

## O que o Raphael precisa fazer

1. **Creator Hub → Monetização, criar e colar os ids:**
   - **24 dev products** em `Config/DevProducts.luau`, **incluindo o novo `pacote_inicial_direto` (79 R$)**, e com o Pacote Inicial agora a **59 R$**;
   - **6 passes** em `Config/Monetization.luau`;
   - os cosméticos de Robux em `Config/CosmeticProductIds.luau` (lista em `docs/catalogo-cosmeticos.md`).

   Sem id, o botão avisa "ainda não está à venda".
2. **Avisos fora do jogo:**
   - criar as 2 strings em Engajamento → Notificações e colar em `Config/Engagement.notifications.mutationReadyMessageId` e `bossEggMessageId`;
   - instalar o pacote **"Open Cloud"** da Creator Store em `ServerScriptService` (pasta `OpenCloud/V2/UserNotification`).
3. **Grupo e insígnias:** colar o `groupId` (bônus do grupo) e os ids das insígnias, se ainda faltarem.
4. **Localização:** importar `localization/slime_lab.csv` na Localization Table (ou deixar a criada em runtime).
5. **Studio:** Game Settings → Security → **Enable Studio Access to API Services**, para testar o save de verdade.
6. **Publicar:** File → Publish to Roblox; conferir ícone, thumbnails, descrição e gênero.
7. **Questionário de maturidade:** "Itens aleatórios pagos: **Sim**" (Ovos Premium). Responder o resto com o conteúdo atual (sem violência realista, sem chat de voz).
8. **Decidir:**
   - confirmar o S12 (cargas como item fixo);
   - sorte comprada em região restrita (🙋 na AUDITORIA);
   - os ganhos rápidos da AUDITORIA 4.5.
9. **Ouvir os sons** no Studio e trocar o que não agradar (`Config/Audio.luau`).
10. **Num celular de verdade:** conferir a tela deitada, a dica do tutorial com 2 linhas e o menu "📋".
11. **Códigos:** `LANCAMENTO` vence em 01/01/2027. Se o lançamento atrasar, ajustar em `src/server/CodesList.luau`.
