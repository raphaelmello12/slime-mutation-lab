--!strict

-- Pistola de Vácuo. Os níveis ficam no perfil do jogador.
-- Rodada 12: a pistola é o centro da caça (regras puras em shared/GunRules):
--   * mirar e clicar num selvagem começa a luta de longe (alcance `range`);
--   * com o selvagem atordoado, segurar o clique/toque nele aspira por
--     `aspire.seconds` (soltar cancela sem gastar a carga).
-- Três melhorias compradas com moedas (sumidouro, custo crescente):
--   * Precisão (gunLevel, a antiga): fator de captura = 1 + (nível - 1) ×
--     bonusPerLevel; teto em maxLevel (+27% no nv 10);
--   * Alcance: range.base + range.perLevel × nível;
--   * Aspiração rápida: aspire.baseSeconds - aspire.perLevel × nível (mínimo
--     minSeconds).
-- Custo da melhoria n (n = nível atual + 1): baseCost × growth^(n-1); pede o
-- nível de jogador minLevel + (n-1) × levelStep. Ajustado no simulate_economy.

local Gun = {
	id = "pistola_vacuo",
	displayName = "Pistola de Vácuo",
	startLevel = 1,
	maxLevel = 10,
	bonusPerLevel = 0.03,
	upgradeBaseCost = 120,
	range = {
		displayName = "Alcance",
		base = 30,
		perLevel = 4,
		maxLevel = 8,
		baseCost = 600,
		growth = 1.75,
		minLevel = 3,
		levelStep = 4,
	},
	aspire = {
		displayName = "Aspiração rápida",
		baseSeconds = 2,
		perLevel = 0.2,
		minSeconds = 1,
		maxLevel = 5,
		baseCost = 900,
		growth = 2,
		minLevel = 5,
		levelStep = 5,
	},
	-- Folga do servidor: distância (latência e o tamanho do slime) e tempo.
	rangeTolerance = 8,
	aspireTolerance = 0.3,
	-- Segurar além disto (s) sem concluir cancela (cliente travado/exploit).
	aspireTimeout = 8,
}

return Gun
