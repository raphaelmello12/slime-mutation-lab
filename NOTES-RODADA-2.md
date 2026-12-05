# Rodada 2: rodar sem erros no Studio

Objetivo: executar pela primeira vez a fatia da rodada 1 (lint, testes, build e Studio) e corrigir o que falhasse.

## Resultado em uma linha

Nenhum erro dos nossos scripts no Output do Studio. O loop inteiro rodou num playtest de verdade: chocar, time, prateleira, luta pelo prompt, aspirar com a pistola, Carga Super com aura Brilho, compra simulada, poção de sorte, liberar e respawn com a pistola.

## Erros encontrados e correções

| # | Onde | Mensagem exata | Correção |
| --- | --- | --- | --- |
| 1 | `selene src tools` (7 avisos, saída 1) | `warning[roblox_manual_fromscale_or_fromoffset]: this UDim2.new call only sets scale, and can be simplified using UDim2.fromScale` em `Ui.luau:67`, `Ui.luau:126`, `ShopPanel.luau:100`, `:104`, `:113`, `:121` e `EggPanel.luau:72` | Troquei `UDim2.new(1, 0, 0, 0)` / `(1, 0, 1, 0)` / `(0.5, 0, 1, 0)` por `UDim2.fromScale(...)`. Mesmo comportamento. |
| 2 | Output do Studio, também em modo Edit | `ContentId: rbxassetid://203785492 failed due to: Asset type does not match requested type` | **Não vem do nosso código.** Procurei esse id em `src/` e em todas as propriedades de textura, imagem, som e malha do jogo rodando: zero ocorrências. Aparece já ao abrir o place, antes do Play, então é de um plugin do Studio ou do próprio Studio. Nada a corrigir no repo. |

Fora isso, o Output ficou só com as mensagens esperadas:

```
[ProfileStore]: Roblox API services unavailable - data will not be saved
[Slime Mutation Lab] DataStore sem acesso no Studio. Usando ProfileStore.Mock: ...
[Slime Mutation Lab] Servidor pronto.
```

Os erros que você viu antes provavelmente eram do Studio rodando antes do Rojo terminar de sincronizar a fatia nova (ou desse aviso do asset acima). Com o repo atual sincronizado, não reaparecem. Se voltar a ver algum, copie a linha do Output, que eu sigo dela.

## Outras mudanças

- `src/client/LabActions.luau` apagado (`git rm`). Ninguém fazia `require` dele. Confirmei no Studio que o Rojo removeu o módulo.
- Conferi a API do ProfileStore usada no `ReceiptService` (`profile:Save()`, `profile.OnAfterSave`, `profile.LastSavedData`) contra o código do pacote 1.0.3: os três existem. Esse era o maior risco listado na rodada 1.

## O que foi testado no Studio (via MCP, playtest iniciado e parado por mim)

Em dois playtests (o segundo depois de apagar o `LabActions` e esperar o Rojo sincronizar):

- Boot: servidor e cliente sobem, HUD criada, mapa `Mundo` com Laboratório, Clareira e 6 selvagens, pistola na mochila.
- `HatchEgg` (ovo da Clareira): nasce e vai pro frasco.
- `SetTeam`, `SetShelf`, `ReleaseSlime`: mensagens certas ("entrou no time", "Frasco exposto", "foi liberado na natureza").
- `BuyCharge`, `UpgradeGun` e `UpgradeShelf` sem moedas: "Moedas insuficientes ...".
- `SimulatePurchase` do pacote Super e da poção: crédito e "Sorte x2 (14:00)" na barra de status.
- Luta pelo ProximityPrompt do selvagem: vitória e derrota, drop, slime fraco aparece no cliente.
- Pistola (`Tool:Activate`) e `AttemptCapture` com Carga Super: "foi aspirado para um frasco. Ele brilha com a aura Brilho!".
- Respawn: a pistola volta uma vez só (mochila 1, StarterGear 1).
- Entradas inválidas (`HatchEgg(123)`, `SetShelf("x", {})`, captura sem slime fraco): rejeitadas sem erro no servidor.

Você estava jogando no mesmo playtest em paralelo (vi seus cliques e chocas), e o Output também ficou limpo com isso.

## Lint e testes (estado final)

| Comando | Resultado |
| --- | --- |
| `stylua src tools` | ok (`stylua --check` sem diferenças) |
| `selene src tools` | 0 erros, 0 avisos |
| `lune run tools/run_tests` | 42 testes ok, 0 falharam |
| `lune run tools/simulate_hatches` | dentro da tolerância |
| `rojo build -o build-check.rbxl` | ok (arquivo apagado depois) |

## O que ainda falta ou não foi coberto

- **Persistência e recibo real** não dá para testar no Studio sem acesso a API: o servidor usa `ProfileStore.Mock`. Precisa do place publicado com "Enable Studio Access to API Services" ou de um servidor de teste.
- **Spawn duplo**: o seu place ainda tem o `Baseplate` e o `SpawnLocation` do template do Studio. O jogador pode nascer nesse spawn (0, 0, 0) em vez do `SpawnLaboratorio` (0, 0, 8). Os dois ficam dentro do laboratório, então não quebra nada. Se quiser, apague os dois no Explorer (o Rojo não gerencia esses objetos).
- **Visual** (posições do mapa, UI em celular) não foi avaliado aqui; só funcionamento e erros.
- O aviso `rbxassetid://203785492` continua aparecendo (não é nosso).

## Como testar

1. Com `rojo serve` rodando e o plugin conectado, aperte **Play**.
2. Abra **View → Output**. Deve aparecer "Servidor pronto." e nenhuma linha vermelha.
3. Siga o roteiro do README: incubadora (E) → chocar → painel Laboratório (time, Expor, Liberar) → trilha até a Clareira → E num selvagem → clique com a Pistola de Vácuo → Loja → "Simular" no Pacote de Cargas Super → capture outro com a Carga Super → veja a aura Brilho.
4. Morra (Reset Character) e confira que a pistola continua funcionando e não duplicou.
5. Offline: `stylua src tools; selene src tools; lune run tools/run_tests; lune run tools/simulate_hatches`.
