--!strict

-- Prateleira do laboratório. Cada slot expõe um slime que já está num frasco.
-- shelfSlots no perfil começa em baseSlots e sobe até maxSlots.
-- Rodada 5: só slimes EXPOSTOS rendem moedas (Config/Flasks), então cada slot
-- vale muito mais. upgradeCosts[i] = preço do slot baseSlots + i.

local Showcase = {
	baseSlots = 3,
	maxSlots = 10,
	upgradeBaseCost = 200,
	upgradeCosts = { 1500, 4000, 9000, 18000, 35000, 60000, 100000 },
}

return Showcase
