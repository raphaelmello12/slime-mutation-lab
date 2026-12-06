--!strict

-- Rodada 10 (5c): melhorias do laboratório e Tônico de Sorte. Puro (Lune).
-- data.labUpgrades = { [id] = nível }   data.tonicUntil = os.time() do fim

local LabUpgrades = {}

local function rules(config: any): any
	return config.LabUpgrades or { upgrades = {}, tonic = nil, luckCap = math.huge }
end

function LabUpgrades.def(config: any, id: string): any?
	for _, upgrade in rules(config).upgrades do
		if upgrade.id == id then
			return upgrade
		end
	end
	return nil
end

function LabUpgrades.level(data: any, id: string): number
	local levels = data.labUpgrades
	local value = if type(levels) == "table" then levels[id] else nil
	if type(value) ~= "number" or value ~= value or value < 0 then
		return 0
	end
	return math.floor(value)
end

-- Preço do PRÓXIMO nível (nil no máximo).
function LabUpgrades.cost(config: any, id: string, currentLevel: number): number?
	local upgrade = LabUpgrades.def(config, id)
	if upgrade == nil or currentLevel >= upgrade.maxLevel then
		return nil
	end
	local raw = upgrade.baseCost * upgrade.growth ^ currentLevel
	-- Arredonda para 2 algarismos significativos (preço "bonito").
	local magnitude = 10 ^ math.max(math.floor(math.log10(raw)) - 1, 0)
	return math.floor(raw / magnitude + 0.5) * magnitude
end

function LabUpgrades.requiredLevel(config: any, id: string, nextLevel: number): number
	local upgrade = LabUpgrades.def(config, id)
	if upgrade == nil then
		return math.huge
	end
	return upgrade.minLevel + (nextLevel - 1) * upgrade.levelStep
end

-- Códigos: "unknown", "max", "level", "not_enough_coins".
function LabUpgrades.deny(data: any, config: any, id: string, playerLevel: number): string?
	local upgrade = LabUpgrades.def(config, id)
	if upgrade == nil then
		return "unknown"
	end
	local current = LabUpgrades.level(data, id)
	local cost = LabUpgrades.cost(config, id, current)
	if cost == nil then
		return "max"
	end
	if playerLevel < LabUpgrades.requiredLevel(config, id, current + 1) then
		return "level"
	end
	if (data.coins or 0) < cost then
		return "not_enough_coins"
	end
	return nil
end

-- Compra (chame depois de deny == nil). Devolve (novo nível, preço).
function LabUpgrades.buy(data: any, config: any, id: string): (number, number)
	local upgrade = LabUpgrades.def(config, id) :: any
	local current = LabUpgrades.level(data, id)
	local cost = LabUpgrades.cost(config, id, current) :: number
	data.coins -= cost
	if type(data.labUpgrades) ~= "table" then
		data.labUpgrades = {}
	end
	data.labUpgrades[id] = current + 1
	if id == "armazem" then
		data.maxSlots = (data.maxSlots or 0) + upgrade.effectPerLevel
	end
	return current + 1, cost
end

local function effect(data: any, config: any, id: string): number
	local upgrade = LabUpgrades.def(config, id)
	if upgrade == nil then
		return 0
	end
	return upgrade.effectPerLevel * math.min(LabUpgrades.level(data, id), upgrade.maxLevel)
end

function LabUpgrades.flaskMult(data: any, config: any): number
	return 1 + effect(data, config, "destilador")
end

function LabUpgrades.incubatorMult(data: any, config: any): number
	return math.max(1 - effect(data, config, "incubadora"), 0.1)
end

function LabUpgrades.farmMult(data: any, config: any): number
	return 1 + effect(data, config, "estacao_farm")
end

-- Tônico de Sorte ----------------------------------------------------------------

function LabUpgrades.tonicCost(config: any, playerLevel: number): number
	local tonic = rules(config).tonic
	if tonic == nil then
		return math.huge
	end
	local level = math.max(math.floor(playerLevel), 1)
	return math.max(
		tonic.minCost,
		tonic.costPerLevel * level + (tonic.costPerLevelSq or 0) * level * level
	)
end

function LabUpgrades.tonicSeconds(data: any, now: number): number
	local untilTime = data.tonicUntil
	if type(untilTime) ~= "number" or untilTime ~= untilTime or untilTime <= now then
		return 0
	end
	return untilTime - now
end

-- Códigos: "level", "not_enough_coins", "cap".
function LabUpgrades.tonicDeny(data: any, config: any, playerLevel: number, now: number): string?
	local tonic = rules(config).tonic
	if tonic == nil or playerLevel < tonic.minLevel then
		return "level"
	end
	if LabUpgrades.tonicSeconds(data, now) + tonic.durationSeconds > tonic.capSeconds then
		return "cap"
	end
	if (data.coins or 0) < LabUpgrades.tonicCost(config, playerLevel) then
		return "not_enough_coins"
	end
	return nil
end

function LabUpgrades.buyTonic(data: any, config: any, playerLevel: number, now: number): number
	local tonic = rules(config).tonic
	local cost = LabUpgrades.tonicCost(config, playerLevel)
	data.coins -= cost
	data.tonicUntil = now + LabUpgrades.tonicSeconds(data, now) + tonic.durationSeconds
	return cost
end

function LabUpgrades.tonicBonus(data: any, config: any, now: number): number
	local tonic = rules(config).tonic
	if tonic == nil or LabUpgrades.tonicSeconds(data, now) <= 0 then
		return 0
	end
	return tonic.luckBonus
end

-- Teto combinado da sorte.
function LabUpgrades.capLuck(config: any, luck: number): number
	return math.min(luck, rules(config).luckCap or math.huge)
end

return LabUpgrades
