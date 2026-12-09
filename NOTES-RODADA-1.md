# Rodada 1: fatia jogável da zona 1

Objetivo: dar para rodar `rojo serve`, conectar no Studio e jogar o loop inteiro: chocar, ver slimes em frascos na prateleira, ganhar renda, lutar com selvagens na Clareira, pegar drops, aspirar com a Pistola de Vácuo gastando cargas e ver a aura nos capturados com carga premium.

## ⚠️ Estado da verificação (leia primeiro)

Nesta sessão eu **não consegui rodar nenhuma ferramenta**: Lune, Selene, StyLua, Rokit, Rojo, Python e até `git commit` precisavam de uma aprovação que ninguém podia dar (sessão sem interação, sem identidade git configurada). Então:

- **Testes Lune: não rodados.** Escrevi `tools/mvp_tests.luau` (15 testes novos) e liguei no `run_tests`, mas não vi passar.
- **Selene e StyLua: não rodados.** Segui o estilo do repo à mão (tabs, 100 colunas, aspas duplas), mas o StyLua pode querer reformatar algumas quebras de linha.
- **Studio: não testado.** Nada aqui foi executado no Roblox.
- **Commits: não feitos.** O primeiro grupo de arquivos ficou em stage (`git add`); o resto está só no working tree. Veja "Commits sugeridos" no fim.
- `src/client/LabActions.luau` virou um stub marcado como OBSOLETO, porque eu também não podia apagar arquivos. Pode remover.

Antes de qualquer coisa:

```powershell
rokit install
wally install
stylua src tools
selene src tools
lune run tools/run_tests
lune run tools/simulate_hatches
```

Se algo falhar, provavelmente é coisa pequena (tipo estrito, nome de campo, formatação). Os pontos de maior risco estão em "Riscos conhecidos".

## O que bloqueava a jogabilidade (e o que mudou)

| Problema encontrado | Correção |
| --- | --- |
| A HUD cobria a tela inteira e era recriada a cada segundo (cada tick de renda mandava o snapshot inteiro), então botões sumiam no meio do clique. | HUD nova: status no topo, menu à esquerda, painel à direita fechado por padrão. A renda manda só `coinsOnly` (moeda/renda/sorte) e atualiza só o topo. |
| `rojo build` gerava um Workspace vazio: o jogador caía no vazio. Não havia mapa nem zona. | `WorldService` monta chão, laboratório (paredes, prateleira, incubadora, loja, terminal, spawn), trilha, a Clareira com árvores, portal decorativo da Caverna e 6 slimes selvagens andando. |
| Slime chocado nascia com `inFlask = false` e nunca podia ir para a prateleira. | Chocado já nasce num frasco. |
| Um slime com id removido da config derrubava o loop de renda do servidor inteiro. | `ProfileData.sanitize` no carregamento (quarentena, números, prateleira, time) e `pcall` por jogador na renda. |
| Pistola dada em `CharacterAdded` + StarterGear podia duplicar; o cliente só ouvia a primeira mochila (depois do respawn o clique da pistola parava de funcionar). | Servidor põe na StarterGear e só põe na mochila se o personagem já existe. Cliente observa cada mochila e personagem novos. |
| `ProcessReceipt` não existia. | `ReceiptService`, idempotente por `PurchaseId`, confirma só depois do save. |
| Sem time, sem liberar, sem chances de ovo na UI. | Painel Laboratório (time, Expor/Guardar, Liberar com confirmação), chances de ovo/mutação/pity no painel Ovos. |
| Lutar era um botão em qualquer lugar do mapa. | Luta pelo ProximityPrompt do slime no mapa (servidor). O remote só aceita dentro da zona. |
| Prateleira recriava todos os frascos a cada snapshot (partículas reiniciavam). | Reconstrói só quando a prateleira muda. Frascos ficam presos à âncora da prateleira do mapa. |

## Arquivos

Novos, puros (com testes em `tools/mvp_tests.luau`):

- `src/shared/Receipts.luau`: crédito de produto, histórico com teto e texto da loja.
- `src/shared/Boosts.luau`: poção de sorte com prazo (acumula até um teto).
- `src/shared/Team.luau`: time escolhido, fallback e toggle.
- `src/shared/Inventory.luau`: liberar (sai do time e da prateleira; o último não sai).
- `src/shared/ProfileData.luau`: conserto do perfil carregado.
- `src/shared/WorldLayout.luau`: posições do mapa e checagem de zona.
- `HatchRoll.odds`: chances exibidas por raridade e por slime.

Servidor:

- `Services/ReceiptService.luau` (novo): `ProcessReceipt` e `SimulatePurchase` (só no Studio).
- `Services/WorldService.luau` (novo): mapa e selvagens.
- `DataService`: campos novos no template (`team`, `purchaseHistory`, `luckBoostUntil`, `luckBoostBonus`, `quarantine`), `sanitize` no load.
- `Luck`: poção de sorte ativa.
- `LabService`: remotes `SetTeam` e `ReleaseSlime`, limite de frequência nas ações de laboratório, correção da pistola.
- `BattleService`: time escolhido, luta pelo prompt, checagem de zona, mensagens melhores (aura no aviso de captura).
- `Snapshot`: time, chances do ovo e de mutação, pity restante, produtos, itens, cor do elemento, posição do slime fraco.
- `Remotes`: `pushCoins`, eventos novos.

Cliente: `Ui`, `Hud`, `LabPanel`, `EggPanel`, `ShopPanel`, `WildFx` (slime fraco e feixe da pistola), `Showcase` reescrito.

Config: `DevProducts.durationSeconds` (poção = 15 min), `Elements.color` (só visual), constantes novas em `Constants.luau`. `ValidateConfig` agora recusa `productId` repetido e sorte sem duração.

## Como testar

Siga o "Roteiro de teste" do README (seção "Rodar a fatia jogável"). Resumo: Play → incubadora (E) → chocar → painel Laboratório (time, Expor, Liberar) → trilha até a Clareira → E num selvagem → aspirar com a pistola → Loja → "Simular (Studio)" no Pacote de Cargas Super → capturar com Carga Super → expor e ver a aura Brilho.

Para o recibo de verdade: publique o place, crie um Developer Product, ponha o id em `DevProducts.luau` e compre em um servidor de teste. Comprar duas vezes deve creditar duas vezes; o mesmo recibo reenviado não.

## Decisões para você revisar

1. **Chocado nasce em frasco.** Antes só capturado ia para a prateleira. Se a ideia era "frasco = capturado", volte `inFlask = true` para `false` em `HatchService` e o objetivo de ver chocados na prateleira deixa de valer. Saves antigos com `inFlask = false` continuam assim (o painel mostra "Sem frasco").
2. **Poção de sorte** agora dura 15 min e acumula até 2 h. Ela aumenta Épico+, mutações, drops e captura, o que mexe em Poder indiretamente. Está dentro do "pagar acelera" do design, mas vale decidir se a sorte paga deve valer para drops e captura, ou só para ovos.
3. **Carga Mestra só existe paga** (a Super cai do chefe da Caverna, a Mestra não cai em lugar nenhum). Isso torna a aura Prisma e o multiplicador x2,6 exclusivos de quem paga. Sugestão: pôr a Mestra como drop raro de chefe, como a Super.
4. **Os 18 elementos** seguem de perto a lista de tipos de uma franquia famosa (Fada, Dragão, Psíquico, Voador…). São palavras comuns e não há nome, criatura ou arte de terceiros, mas trocar 2 ou 3 por algo próprio (ex.: Cristal, Néon, Lodo) deixaria o jogo com mais cara própria.
5. **Lab compartilhado**: todos os jogadores veem os próprios frascos na mesma prateleira, e o slime selvagem some para todos quando alguém luta com ele (volta em 6 s).

## Riscos conhecidos (onde olhar se algo quebrar)

- **API do ProfileStore**: `ReceiptService` usa `profile:Save()`, `profile.OnAfterSave` e `profile.LastSavedData`. Escrevi de memória para a 1.0.3; confira no código do pacote (`ServerPackages/...`). Se faltar algo, o recibo cai em `NotProcessedYet` (o crédito acontece uma vez só, mas o Roblox fica reenviando).
- **Modo estrito do Luau** nos arquivos novos: muita coisa é `any` de propósito, mas um campo opcional pode reclamar.
- **Formatação**: rode `stylua src tools` antes de commitar.
- **Posições do mapa** (`WorldLayout`): calculei sem ver no Studio. Se algo atravessar a parede ou o portal ficar torto, mexa nos números de lá.

## Próximas melhorias, por prioridade

1. Rodar testes, Selene e StyLua; jogar o roteiro no Studio e corrigir o que aparecer.
2. Testar persistência e session lock de verdade (place publicado, dois servidores, entrar em dois ao mesmo tempo).
3. Onboarding: setas ou tutorial curto (incubadora → clareira → pistola) e som de captura/choca.
4. Animação de luta simples (os slimes pulando um no outro), em vez do resultado instantâneo.
5. Lotes de laboratório por jogador (prateleira e frascos visíveis para os outros).
6. Zona 2 de verdade: portal com desbloqueio por progresso (ex.: N vitórias ou Poder do time).
7. Fusão gastando o catalisador que já cai, para subir `level`.
8. Arte: trocar bolas por modelos de slime e usar os sprites de `assets/sprites` nos painéis.
9. Rever as decisões 2 e 3 acima (sorte paga e Carga Mestra só paga) antes de criar produtos reais.
10. Gamepasses do CONTRIBUTING (2× sorte, auto-aspirar, slots extras), sempre no `Luck.multiplier` e na prateleira.

## Commits sugeridos

Não consegui commitar. Ordem sugerida, na branch `feat/mvp-zona1`:

```powershell
git commit -m "Add pure rules for receipts, luck boost, team, release and egg odds"   # já está em stage
git add src/server/Services/DataService.luau src/server/Services/Luck.luau src/server/Services/IncomeService.luau src/server/Services/ReceiptService.luau src/server/Remotes.luau src/server/Snapshot.luau
git commit -m "Wire ProcessReceipt, profile sanitize, luck potion and lighter income pushes"
git add src/server/Services/LabService.luau src/server/Services/HatchService.luau
git commit -m "Add team and release remotes, hatch into flasks, fix duplicate gun"
git add src/shared/WorldLayout.luau src/shared/Config/Elements.luau src/server/Services/WorldService.luau src/server/Services/BattleService.luau src/server/init.server.luau tools/mvp_tests.luau
git commit -m "Build lab and zone 1 from code with wild slimes and prompt battles"
git rm src/client/LabActions.luau
git add src/client
git commit -m "Rewrite client HUD in pt-BR with Lab, Eggs and Shop panels"
git add README.md CONTRIBUTING.md NOTES-RODADA-1.md
git commit -m "Document how to run and test the zone 1 slice"
```
