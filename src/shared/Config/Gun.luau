--!strict

-- Pistola de Vácuo. O nível fica no perfil do jogador.
-- Fator de captura = 1 + (nível - 1) * bonusPerLevel. Nível 1 não dá bônus.

local Gun = {
	id = "pistola_vacuo",
	displayName = "Pistola de Vácuo",
	startLevel = 1,
	maxLevel = 10,
	bonusPerLevel = 0.03,
	upgradeBaseCost = 120,
}

return Gun
