# Contribuindo

O jogo é de um dev só, em Luau. Identificadores em inglês, texto do jogador e deste arquivo em português.

Antes de abrir um commit:

1. `stylua src tools`
2. `selene src tools`
3. `lune run tools/run_tests`
4. `lune run tools/simulate_hatches`

Não suba place (`.rbxl` / `.rbxlx`) nem a pasta `ServerPackages`. Ela volta com `wally install`.

Economia, pesos e multiplicadores ficam em `src/shared/Config`. Mude o número lá; não espalhe constante mágica pelo servidor. Se rebalancear as raridades de propósito, atualize o teste que trava os pesos iniciais.

O raro de chefe (`slime_fada_04`) não entra em ovo e não entra em Developer Product. Pagar só acelera carga ou sorte.

## Próximos marcos

1. Zonas jogáveis: mapa, portal e desbloqueio por progresso.
2. Fusão, gastando o catalisador que já cai, para subir o `level`.
3. Gamepasses (2× sorte, auto-aspirar, slots extras) no único ponto `Luck.multiplier` e na prateleira.
4. Trocar os `productId` placeholder pelos reais (o `ProcessReceipt` já está ligado). Anúncios recompensados.
5. Sincronizar o chefe cooperativo de verdade (a interface `CoopBoss` hoje devolve `not_implemented` para mais de um time).
6. Troca entre jogadores.
7. UI e arte finais no lugar dos frascos e da pistola de placeholder.
