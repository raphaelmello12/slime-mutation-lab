# Slime Mutation Lab

Jogo incremental de laboratório: você choca ovos, slimes geram moeda (também offline, com teto), lutam sozinhos e, depois da vitória, podem ser aspirados para um frasco com a **Pistola de Vácuo**. Cada disparo gasta uma **Carga de Contenção**. Raridade e mutação multiplicam o **Poder**. A aura da carga é só visual.

Nada aqui foi publicado no Roblox.

## Pastas

| Caminho | O que é |
| --- | --- |
| `src/shared` | Config e regras puras (sorteio, luta, drop, captura, prateleira). Sem `DataStore`. |
| `src/shared/Config` | Tabelas para afinar: raridades, elementos, tipos, slimes, ovos, cargas, encontros, auras. |
| `src/server` | Autoridade: perfil com session lock, renda, choca, luta, drops, pistola e prateleira. |
| `src/client` | UI de placeholder, frascos na bancada e o clique da pistola. |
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

## Clonar e sincronizar com o Studio

```powershell
git clone https://origin.cursor.com/git/raphael-mello/slime-mutation-lab.git
cd slime-mutation-lab
rokit install
wally install
rojo plugin install
rojo serve
```

No Studio: crie um place Baseplate, abra o plugin do Rojo e conecte em `localhost:34872`. Aperte **Play** (não Run): o Run não sobe o client.

O que você deve ver:

- Moedas subindo por causa do slime inicial (Normal 1) num frasco, na bancada à frente do spawn.
- Ovo da Clareira por 50 moedas. Caverna e Abismo aparecem bloqueados.
- Botão do selvagem da clareira. Se ganhar, a pistola (na mochila) ou o botão **Aspirar** gasta uma carga e mostra a chance que o servidor calculou.
- **Expor** põe o frasco no primeiro slot da prateleira. Ampliar a prateleira e a pistola gasta moeda.

Para testar as outras zonas, acrescente o id em `unlockedZones` no template de `src/server/Services/DataService.luau`.

Também dá para gerar um place sem o servidor do Rojo:

```powershell
rojo build -o SlimeMutationLab.rbxlx
```

Abra o arquivo no Studio. Não commite o `.rbxlx`.

## Testes, formato e lint

```powershell
lune run tools/run_tests
lune run tools/simulate_hatches
lune run tools/simulate_hatches -- 500000 2
stylua src tools
selene src tools
```

A simulação imprime raridade, mutação, slime, drops do chefe (sem pity) e captura, contra o peso da config. A tolerância é 6 desvios-padrão. A seed padrão é `2`. Pity de drop e de captura fica nos testes unitários, porque ela muda a taxa bruta de propósito.

## Regras que o servidor não negocia

- O cliente só manda id de ovo, encontro, carga ou slot. Moeda, sorte, Poder, chance e inventário são calculados no servidor.
- Zonas 4–6: Comum 55%, Incomum 27%, Raro 12%, Épico 5%, Lendário 0,9%, Mítico 0,1%. Nas zonas 1–3 o Lendário é 1% e não há Mítico. A sorte multiplica só Épico, Lendário e Mítico. Pity de choca: Épico+ em 40, Lendário+ em 250, Mítico em 2500. Se várias mutações saem, só a mais alta fica.
- Carga, poção e pistola aceleram. `slime_fada_04` só cai do Guardião da Caverna (com pity) e não está em ovo nem em produto.
- Aura (`Brilho`, `Prisma`) grava no slime capturado e não altera renda nem Poder.
- Pistola nível 1 não dá bônus. Cada nível acima soma `bonusPerLevel` (hoje 0,03) no fator de captura.
- Prateleira só aceita slime com `inFlask`. O mesmo uid não ocupa dois slots.
- Chefe com vários jogadores passa por `CoopBoss`. Mais de um time responde `not_implemented`. Solo usa a mesma luta.

No Studio, sem place publicado ou sem **Enable Studio Access to API Services**, o ProfileStore não grava. O jogo avisa e usa `ProfileStore.Mock`: o progresso morre quando o Play acaba. Persistência de verdade só depois de publicar.

## Publicar depois (não fazer agora)

1. Crie a experiência em [create.roblox.com](https://create.roblox.com/).
2. No Studio: File → Publish to Roblox.
3. Game Settings → Security → Enable Studio Access to API Services, se quiser que o Play no Studio grave de verdade.
4. O ProfileStore usa MessagingService para o session lock entre servidores. O place precisa estar publicado.
5. Troque os `productId` placeholder (`1001`, `1002`, `1003`) pelos ids do Creator Dashboard e implemente `ProcessReceipt`. Até lá, nenhum recibo é processado.
6. Não dê ao client autoridade sobre moeda, carga ou slime.

## Afinar números

`src/shared/Config/Rarities.luau` e `Zones.luau` (55/27/12/5/0,9/0,1 nas zonas 4–6; Lendário 1% e sem Mítico nas 1–3), `Mutations.luau`, `TypeChart.luau`, `Slimes.luau`, `Eggs.luau`, `Charges.luau`, `Gun.luau`, `Encounters.luau`, `Combat.luau`. Nomes dos 72 slimes são placeholder (`Normal 1`, `Fogo 2`…). Pode renomear o `displayName` sem mudar o `id`.

Próximos marcos: [CONTRIBUTING.md](CONTRIBUTING.md).
