--!strict

-- Rodada 10 (parte 0, item 5c): sumidouros de moedas úteis e repetíveis.
-- Regras puras em shared/LabUpgrades. Painel "Melhorias" no menu.
--
-- Melhorias do laboratório (permanentes, custo crescente):
--   custo(n) = baseCost × growth^(n-1), arredondado; nível n pede o nível de
--   jogador minLevel + (n-1) × levelStep.
-- Consumível: Tônico de Sorte (moedas), preço sobe com o nível do jogador, então
-- continua sendo um gasto útil do começo ao fim do jogo.
-- Teto combinado de sorte: passes × poção × servidor × grupo × tônico ≤ luckCap.

local LabUpgrades = {
	upgrades = {
		{
			id = "destilador",
			displayName = "Destilador de Frascos",
			description = "+1,5% de moedas dos frascos da prateleira por nível (até +60%).",
			effectPerLevel = 0.015,
			maxLevel = 40,
			baseCost = 2500,
			growth = 1.28,
			minLevel = 5,
			levelStep = 2,
		},
		{
			id = "incubadora",
			displayName = "Incubadora Rápida",
			description = "-4% no tempo da mutação por nível.",
			effectPerLevel = 0.04,
			maxLevel = 10,
			baseCost = 6000,
			growth = 1.6,
			minLevel = 10,
			levelStep = 5,
		},
		{
			id = "estacao_farm",
			displayName = "Estação de Farm Turbo",
			description = "+8% de moedas da Estação de Farm por nível.",
			effectPerLevel = 0.08,
			maxLevel = 10,
			baseCost = 4000,
			growth = 1.55,
			minLevel = 5,
			levelStep = 6,
		},
		{
			id = "armazem",
			displayName = "Armazém Ampliado",
			description = "+5 espaços de slime por nível.",
			effectPerLevel = 5,
			maxLevel = 10,
			-- Rodada 12: libera cedo (nv 3), porque o limite de slimes aparece
			-- logo nos primeiros dias (playtest). Custo ajustado no simulate_economy.
			-- Rodada 17: 1.500 × 1,8 a cada 5 níveis → 1.000 × 1,7 a cada 4 níveis
			-- (o 10º nível sai no nv 39 e custa 120 mil, antes nv 48 e ~300 mil).
			baseCost = 1000,
			growth = 1.7,
			minLevel = 3,
			levelStep = 4,
		},
	},
	tonic = {
		id = "tonico_sorte",
		displayName = "Tônico de Sorte",
		description = "+0,5 de sorte por 10 min (ovos, capturas e drops). Comprar de novo soma tempo até 1 h.",
		luckBonus = 0.5,
		durationSeconds = 10 * 60,
		capSeconds = 60 * 60,
		-- preço = max(minCost, costPerLevel × nível + costPerLevelSq × nível²)
		-- (nv 20: 6.200 · nv 50: 27.500 · nv 100: 95.000)
		costPerLevel = 150,
		costPerLevelSq = 8,
		minCost = 600,
		minLevel = 6,
	},
	-- Teto da sorte total (todas as fontes juntas).
	luckCap = 8,
}

return LabUpgrades
