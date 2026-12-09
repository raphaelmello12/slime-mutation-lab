--!strict

-- Rodada 13: moedas que escalam com o nível. Puro (Lune).
-- Números em Config/Economy. Usado por BattleService (luta e chefe),
-- SellRules (venda) e tools/simulate_economy.

local CoinRewards = {}

local function economy(config: any): any
	return config.Economy or {}
end

local function number(value: any, fallback: number): number
	if type(value) == "number" and value == value then
		return value
	end
	return fallback
end

-- Zona (1..6) de um bioma: a mesma do XP (LevelService.zoneOf).
function CoinRewards.zoneOf(config: any, biomeId: string?): number
	local biome = if type(biomeId) == "string" then config.biomesById[biomeId] else nil
	if biome == nil then
		return 1
	end
	return if type(biome.xpZone) == "number" then biome.xpZone else biome.order
end

-- Nível do selvagem: entrada da zona + bônus da raridade.
function CoinRewards.wildLevel(config: any, zone: number, rarityId: string): number
	local levels = (config.PlayerLevel or {}).zoneLevels or {}
	local entry = number(levels[math.clamp(math.floor(zone), 1, math.max(#levels, 1))], 1)
	local bonus = ((economy(config).wildLevel or {}).rarityBonus or {})[rarityId]
	return math.max(1, math.floor(entry + number(bonus, 0)))
end

-- Moedas da vitória contra um selvagem do nível `level` (antes do bônus de moedas).
function CoinRewards.wildWin(config: any, level: number): number
	local rules = economy(config).wild or {}
	local base = number(rules.winBase, 0)
	local per = number(rules.perLevel, 0)
	return math.floor(base * (1 + per * (math.max(level, 1) - 1)) + 0.5)
end

-- Drop "moedas" da tabela (bônus por cima da vitória).
function CoinRewards.wildBonus(config: any, level: number): number
	local share = number((economy(config).wild or {}).bonusShare, 0)
	return math.floor(CoinRewards.wildWin(config, level) * share + 0.5)
end

-- Derrota (o time caiu). Fugir não paga.
function CoinRewards.wildLoss(config: any, level: number): number
	local share = number((economy(config).wild or {}).lossShare, 0)
	return math.floor(CoinRewards.wildWin(config, level) * share + 0.5)
end

-- Moedas médias por vitória (vitória + bônus × chance do drop de moedas).
function CoinRewards.wildExpected(config: any, level: number, coinDropChance: number): number
	return CoinRewards.wildWin(config, level)
		+ CoinRewards.wildBonus(config, level) * coinDropChance
end

-- Moedas do drop de chefe na zona `zone`.
function CoinRewards.boss(config: any, amount: number, zone: number): number
	local step = number((economy(config).boss or {}).zoneStep, 0)
	return math.floor(amount * (1 + step * (math.max(zone, 1) - 1)) + 0.5)
end

-- Multiplicador da venda pelo nível do jogador.
function CoinRewards.sellLevelMult(config: any, playerLevel: number?): number
	local rules = economy(config).sellLevel or {}
	local level = math.max(number(playerLevel, 1), 1)
	local mult = 1 + number(rules.perLevel, 0) * (level - 1)
	return math.min(mult, number(rules.levelCap, 1))
end

return CoinRewards
