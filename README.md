# Slime Mutation Lab

Jogo incremental de laboratório: você choca ovos, slimes geram moeda (também offline, com teto), lutam sozinhos e, depois da vitória, podem ser aspirados para um frasco com a **Pistola de Vácuo**. Cada disparo gasta uma **Carga de Contenção**. Raridade e mutação multiplicam o **Poder**. A aura da carga é só visual.

Nada aqui foi publicado no Roblox.

## Pastas

| Caminho | O que é |
| --- | --- |
| `src/shared` | Config e regras puras (sorteio, luta, drop, captura, prateleira, time, liberar, recibos, mapa). Sem `DataStore`. |
| `src/shared/Config` | Tabelas para afinar: raridades, elementos, tipos, slimes, ovos, cargas, encontros, auras, produtos. |
| `src/server` | Autoridade: perfil com session lock, renda, choca, luta, drops, pistola, prateleira, time, recibos e o mapa. |
| `src/client` | HUD em pt-BR (painéis Laboratório, Ovos e Loja), frascos na prateleira, barra de captura e o feixe da pistola. |
| `tools` | Testes e a simulação de chances, no Lune (não precisa do Studio). |
| `ServerPackages` | ProfileStore, gerado por `wally install`. Não versionar. |

`default.project.json` aponta o ProfileStore direto para o `.luau` da versão fixada no `wally.lock`, para o script de teste do pacote não entrar no place. Se subir a versão do ProfileStore, atualize esse caminho.

## Instalar no Windows

1. Instale [Git](https://git-scm.com/download/win), [VS Code](https://code.visualstudio.com/) e [Roblox Studio](https://create.roblox.com/docs/studio/setup).
2. No PowerShell, instale o [Rokit](https://github.com/rojo-rbx/rokit) (ele baixa Rojo, Wally, Selene, StyLua e Lune nas versões do `rokit.toml`):

```powershell
irm https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.ps1 | iex
```

3. Feche e abra o terminal. Na primeira vez o Rokit pede para confiar em cada ferramenta.

Extensões úteis no VS Code: Rojo, Selene e StyLua. Depois de clonar, `lune setup` baixa os tipos do Lune para o editor.

## Rodar a fatia jogável (zona 1) no Studio

```powershell
git clone https://origin.cursor.com/git/raphael-mello/slime-mutation-lab.git
cd slime-mutation-lab
rokit install
wally install
rojo plugin install
rojo serve
```

1. No Studio, crie um place **Baseplate** (ou qualquer place vazio).
2. Abra o plugin do Rojo e conecte em `localhost:34872`.
3. Aperte **Play** (F5). Não use Run: o Run não sobe o client.

O mapa inteiro é criado pelo servidor (`WorldService`), então funciona só com o Rojo, sem salvar nada no place. Também dá para gerar um place sem o servidor do Rojo:

```powershell
rojo build -o SlimeMutationLab.rbxlx
```

Abra o arquivo no Studio e aperte Play. Não commite o `.rbxlx`.

### Roteiro de teste (uns 5 minutos)

1. **Laboratório.** Você nasce no laboratório. No topo aparecem Moedas, renda por segundo, slimes, sorte e nível da pistola. A moeda sobe 1 por segundo por causa do slime inicial (Normal 1).
2. **Prateleira.** Na parede do fundo há uma prateleira com frascos de vidro. O Normal 1 já está exposto no primeiro frasco.
3. **Chocar.** Vá até a **Incubadora** (à esquerda) e aperte **E**, ou clique em **Ovos** no menu. Cada ovo mostra as chances por raridade e por slime, as chances de mutação e a garantia (pity). Choque o Ovo da Clareira por 50 moedas. O slime nasce num frasco.
4. **Laboratório (painel).** Clique em **Laboratório** no menu (ou no Terminal ao lado da prateleira). Cada slime tem:
   - **Pôr no time / Sair do time**: até 3 lutam. Sem escolha, lutam os 3 primeiros (aparece "TIME (auto)").
   - **Expor / Guardar**: põe ou tira o frasco da prateleira. Olhe a prateleira mudar.
   - **Liberar**: abre uma confirmação. O slime some do laboratório, do time e da prateleira. O último slime não pode ser liberado.
5. **Lutar.** Saia pela frente do laboratório e siga a trilha até a **Clareira · Zona 1**. Slimes selvagens andam pelo gramado. Chegue perto de um e aperte **E** (Lutar). A luta é automática; o resultado e o drop aparecem no aviso do topo.
6. **Capturar.** Se ganhar, o slime fica "fraco" no lugar e a barra de captura aparece embaixo, com a chance de cada carga (calculada pelo servidor). Equipe a **Pistola de Vácuo** (tecla 1) e clique, ou toque numa carga na barra. Cada disparo gasta uma carga. Se escapar, tente de novo: a pity garante depois de algumas falhas.
7. **Aura.** Abra a **Loja**. No Studio, cada pacote tem o botão **Simular (Studio)**, que credita pelo mesmo caminho do recibo real. Simule o Pacote de Cargas Super, vença outro selvagem e aspire com a Carga Super. O slime ganha a aura **Brilho** (Mestra dá **Prisma**). Exponha-o na prateleira para ver o brilho e as partículas no frasco.
8. **Loja.** Compre Cargas Básicas e Boas com moedas, melhore a pistola (+3% de captura por nível) e amplie a prateleira (até 8 frascos).

### Persistência no Studio

No Studio, sem place publicado ou sem **Enable Studio Access to API Services**, o ProfileStore não grava. O servidor avisa no Output e usa `ProfileStore.Mock`: o progresso morre quando o Play acaba. Para testar o save de verdade, publique o place (não precisa deixar público), ative o acesso às APIs em Game Settings → Security e rode Play duas vezes seguidas: moedas, slimes, time e prateleira devem voltar. Renda offline entra ao reconectar (até 8 h).

### Para testar outras zonas

Acrescente o id em `unlockedZones` no template de `src/server/Services/DataService.luau`. Os ovos da zona destravam, mas o mapa só tem a Clareira (o portal da Caverna é decoração).

## Testes, formato e lint

```powershell
lune run tools/run_tests
lune run tools/simulate_hatches
lune run tools/simulate_hatches -- 500000 2
stylua src tools
selene src tools
```

`tools/run_tests.luau` roda os testes antigos, `tools/extra_tests.luau` (tipo, poder, luta, drop, captura, prateleira) e `tools/mvp_tests.luau` (recibos, poção de sorte, time, liberar, chances do ovo, conserto do perfil e área da zona).

A simulação imprime raridade, mutação, slime, drops do chefe (sem pity) e captura, contra o peso da config. A tolerância é 6 desvios-padrão. A seed padrão é `2`. Pity de drop e de captura fica nos testes unitários, porque ela muda a taxa bruta de propósito.

## Regras que o servidor não negocia

- O cliente só manda id de ovo, encontro, carga, produto, slot ou uid. Moeda, sorte, Poder, chance e inventário são calculados no servidor. Todo remote valida tipo e tamanho e tem limite de frequência.
- A luta com um selvagem começa pelo ProximityPrompt do próprio slime, no servidor. O remote `StartEncounter` só aceita se o personagem estiver dentro da zona.
- Zonas 4–6: Comum 55%, Incomum 27%, Raro 12%, Épico 5%, Lendário 0,9%, Mítico 0,1%. Nas zonas 1–3 o Lendário é 1% e não há Mítico. A sorte multiplica só Épico, Lendário e Mítico. Pity de choca: Épico+ em 40, Lendário+ em 250, Mítico em 2500. Se várias mutações saem, só a mais alta fica.
- Toda chance mostrada na UI (ovo, mutação, captura) sai do servidor, com a mesma fórmula do sorteio e a sorte ativa.
- Carga, poção e pistola aceleram. `slime_fada_04` só cai do Guardião da Caverna (com pity) e não está em ovo nem em produto.
- Aura (`Brilho`, `Prisma`) grava no slime capturado e não altera renda nem Poder.
- Pistola nível 1 não dá bônus. Cada nível acima soma `bonusPerLevel` (hoje 0,03) no fator de captura.
- Prateleira só aceita slime com `inFlask`. O mesmo uid não ocupa dois slots. Slime chocado já nasce num frasco.
- Time: até `Combat.teamSize` (3) uids. Liberar tira o slime do time e da prateleira; o último slime não sai.
- Chefe com vários jogadores passa por `CoopBoss`. Mais de um time responde `not_implemented`. Solo usa a mesma luta.
- Rankings (rodada 16, ver [docs/rankings.md](docs/rankings.md)): 7 globais e 3 semanais que zeram toda segunda 00:00 UTC. Todo valor sai do perfil no servidor, com teto de sanidade. O top 3 semanal ganha um prêmio só cosmético (título e borda), que nunca é vendido. Não existe ranking de moedas nem de Robux.
- Perfil carregado passa por `ProfileData.sanitize`: slime com id que saiu da config vai para `quarantine` (não some), números inválidos viram 0, prateleira e time são consertados.

## Compras (Developer Products)

`ReceiptService` liga `MarketplaceService.ProcessReceipt` aos produtos de `src/shared/Config/DevProducts.luau`:

| Produto | productId (placeholder) | Entrega |
| --- | --- | --- |
| Pacote de Cargas Super | 1001 | 5 Cargas Super (aura Brilho) |
| Pacote de Cargas Mestras | 1002 | 3 Cargas Mestras (aura Prisma) |
| Poção de sorte | 1003 | Sorte x2 por 15 min (acumula até 2 h) |

O crédito é idempotente: o `PurchaseId` fica em `purchaseHistory` (últimos 50) e o servidor só responde `PurchaseGranted` depois que um save com esse id terminou. Se o servidor cair no meio, o Roblox reenvia e o histórico impede crédito duplo. Recibo de produto desconhecido não credita e volta `NotProcessedYet`.

Com os ids placeholder, o botão **Comprar (Robux)** não abre compra real. No Studio use **Simular (Studio)**; o remote `SimulatePurchase` só existe quando `RunService:IsStudio()`.

## O que ainda é placeholder

- **Arte**: mapa, laboratório, frascos, slimes (bolas com rosto) e pistola são peças simples. Os sprites em `assets/sprites` ainda não estão no jogo.
- **Nomes**: os 72 slimes se chamam `Normal 1`, `Fogo 2`… (troque o `displayName` sem mudar o `id`).
- **productId** 1001–1003: troque pelos ids do Creator Dashboard antes de publicar.
- **Zonas 2–6**: só existem como tabela. Não há portal funcional nem desbloqueio por progresso.
- **Lab compartilhado**: cada jogador vê os próprios frascos na mesma prateleira (efeito só no cliente). Lotes de laboratório por jogador ficam para depois.
- **Catalisador e cosméticos** caem da luta, aparecem em Itens, mas ainda não têm uso.
- **Luta**: é resolvida na hora; não há animação de combate, só o resultado.
- Sons, tutorial e balanceamento fino.

## Publicar depois (não fazer agora)

1. Crie a experiência em [create.roblox.com](https://create.roblox.com/).
2. No Studio: File → Publish to Roblox.
3. Game Settings → Security → Enable Studio Access to API Services, se quiser que o Play no Studio grave de verdade.
4. O ProfileStore usa MessagingService para o session lock entre servidores. O place precisa estar publicado.
5. Crie os Developer Products e troque os `productId` placeholder (`1001`, `1002`, `1003`) em `DevProducts.luau`. O `ProcessReceipt` já está ligado.
6. Não dê ao client autoridade sobre moeda, carga ou slime.

## Afinar números

`src/shared/Config/Rarities.luau` e `Zones.luau` (55/27/12/5/0,9/0,1 nas zonas 4–6; Lendário 1% e sem Mítico nas 1–3), `Mutations.luau`, `TypeChart.luau`, `Slimes.luau`, `Eggs.luau`, `Charges.luau`, `Gun.luau`, `Encounters.luau`, `Combat.luau`, `DevProducts.luau`, `Leaderboards.luau` (rankings, tempos de escrita/leitura e prêmio semanal). Posições do mapa ficam em `src/shared/WorldLayout.luau`; limites de frequência e tempos em `src/shared/Constants.luau`.

Próximos marcos: [CONTRIBUTING.md](CONTRIBUTING.md) e [NOTES-RODADA-1.md](NOTES-RODADA-1.md).
