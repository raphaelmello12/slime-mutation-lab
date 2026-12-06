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
--     (rodada 17: +1 por nível, nv 10: +10 · nv 20: +20 · nv 40+: +40; antes
--     +1 a cada 2 níveis, +40 só no nv 80);
--   * melhoria "Armazém Ampliado" (Config/LabUpgrades, moedas, custo crescente);
--   * passes e pacotes que já davam espaço (todos têm o equivalente grátis acima).

local Storage = {
	-- Rodada 17: every 2 → 1. Com os frascos 35/85 (rodada 15) o regular enchia
	-- o laboratório no dia ~10-18 (antes: dia 112). Agora ~dia 100
	-- (tools/simulate_journey; docs/economia.md seção 10).
	levelSlots = { every = 1, amount = 1, maxBonus = 40 },
	depotSlots = 60,
	-- Contador do HUD: amarelo com `nearFree` vagas ou menos; vermelho cheio.
	nearFree = 3,
	-- Dica do tutorial na 1ª vez que sobrar `hintFree` vagas ou menos.
	hintFree = 3,
}

return Storage
