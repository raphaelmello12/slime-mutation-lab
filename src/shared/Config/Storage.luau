--!strict

-- Rodada 12: espaço de slimes. Regras puras em shared/Storage.
--
-- Laboratório (data.inventory, limite data.maxSlots): onde os slimes lutam,
-- rendem na prateleira, entram na mutação, fusão e troca.
-- Depósito (data.depot, limite depotSlots): guarda o que não cabe. Captura com
-- o laboratório cheio vai direto para cá (antes o slime era perdido). Do
-- Depósito dá para trazer de volta, vender ou soltar; ele não luta nem rende.
--
-- O limite do laboratório sobe por:
--   * nível do jogador: +`amount` a cada `every` níveis, até `maxBonus`
--     (nv 10: +5 · nv 20: +10 · nv 80+: +40);
--   * melhoria "Armazém Ampliado" (Config/LabUpgrades, moedas, custo crescente);
--   * passes e pacotes que já davam espaço (todos têm o equivalente grátis acima).

local Storage = {
	levelSlots = { every = 2, amount = 1, maxBonus = 40 },
	depotSlots = 60,
	-- Contador do HUD: amarelo com `nearFree` vagas ou menos; vermelho cheio.
	nearFree = 3,
	-- Dica do tutorial na 1ª vez que sobrar `hintFree` vagas ou menos.
	hintFree = 3,
}

return Storage
