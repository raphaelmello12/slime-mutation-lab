--!strict

-- Rodada 10 (parte 0, itens 5/5b): Modo Laboratório / farm de moedas AFK.
-- Puro (roda no Lune). Config/Engagement.afk. O servidor passa `now` (os.time()).
--
-- data.afkFarm = {
--   active    = bool,      -- ligada na estação
--   startedAt = número,    -- início do tempo CONTÍNUO (degraus)
--   lastTick  = número,    -- último crédito (para retomar após reconexão)
--   day       = dia UTC,   -- para o teto diário
--   secondsToday = número, -- segundos que já renderam hoje
--   remainder = número,    -- fração de moeda guardada
-- }
-- Moedas da sessão ficam no servidor (zera ao sair).

local function loadSibling(name: string): any
	local ok, className = pcall(function()
		return script.ClassName
	end)
	if ok and className == "ModuleScript" then
		return require(script.Parent[name])
	end
	return (require :: any)("./" .. name)
end

local LabUpgrades = loadSibling("LabUpgrades")

local AfkFarm = {}

local function rules(config: any): any
	return (config.Engagement or {}).afk or {}
end

local function num(value: any): number
	if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return 0
	end
	return value
end

function AfkFarm.ensure(data: any): any
	local farm = data.afkFarm
	if type(farm) ~= "table" then
		farm = {}
		data.afkFarm = farm
	end
	farm.active = farm.active == true
	farm.startedAt = num(farm.startedAt)
	farm.lastTick = num(farm.lastTick)
	farm.day = math.floor(num(farm.day))
	farm.secondsToday = math.max(num(farm.secondsToday), 0)
	farm.remainder = math.clamp(num(farm.remainder), 0, 1)
	return farm
end

-- Multiplicador do degrau para `minutes` contínuos.
function AfkFarm.tierMult(config: any, minutes: number): number
	local mult = 1
	for _, tier in rules(config).tiers or {} do
		if minutes >= tier.minutes then
			mult = tier.mult
		end
	end
	return mult
end

-- Índice do degrau (1..n) e minutos até o próximo (nil no último).
function AfkFarm.tierInfo(config: any, minutes: number): (number, number?)
	local tiers = rules(config).tiers or {}
	local index = 1
	for i, tier in tiers do
		if minutes >= tier.minutes then
			index = i
		end
	end
	local nextTier = tiers[index + 1]
	return index, if nextTier ~= nil then nextTier.minutes - minutes else nil
end

function AfkFarm.basePerMinute(config: any, level: number): number
	local r = rules(config)
	return (r.base or 0) + (r.perLevel or 0) * math.max(math.floor(num(level)), 1)
end

function AfkFarm.perMinute(config: any, level: number, minutes: number): number
	return AfkFarm.basePerMinute(config, level) * AfkFarm.tierMult(config, minutes)
end

-- Fator dos frascos enquanto a farm está ligada (1 quando desligada).
function AfkFarm.flaskFactor(data: any, config: any): number
	local farm = data.afkFarm
	if type(farm) ~= "table" or farm.active ~= true then
		return 1
	end
	return rules(config).flaskFactor or 1
end

-- Liga. Se a última batida foi há pouco (reconexão anti-kick), o tempo contínuo segue.
function AfkFarm.start(data: any, config: any, now: number): boolean
	local farm = AfkFarm.ensure(data)
	local grace = rules(config).resumeGraceSeconds or 0
	local resumed = farm.startedAt > 0 and farm.lastTick > 0 and now - farm.lastTick <= grace
	if not resumed then
		farm.startedAt = now
	end
	farm.active = true
	farm.lastTick = now
	return resumed
end

-- Desliga e zera o tempo contínuo.
function AfkFarm.stop(data: any)
	local farm = AfkFarm.ensure(data)
	farm.active = false
	farm.startedAt = 0
end

function AfkFarm.minutesActive(data: any, now: number): number
	local farm = AfkFarm.ensure(data)
	if not farm.active or farm.startedAt <= 0 then
		return 0
	end
	return math.max(now - farm.startedAt, 0) / 60
end

-- Segundos que ainda podem render hoje (teto diário).
function AfkFarm.secondsLeftToday(data: any, config: any, now: number): number
	local farm = AfkFarm.ensure(data)
	local today = math.floor(now / 86400)
	local used = if farm.day == today then farm.secondsToday else 0
	return math.max((rules(config).maxHoursPerDay or 24) * 3600 - used, 0)
end

-- Um passo de `dt` segundos. `mult` = multiplicador de moedas (CoinBonus).
-- Devolve as moedas inteiras a creditar (o resto fica guardado).
function AfkFarm.step(
	data: any,
	config: any,
	now: number,
	dt: number,
	level: number,
	mult: number
): number
	local farm = AfkFarm.ensure(data)
	if not farm.active or dt <= 0 or dt ~= dt then
		return 0
	end
	local today = math.floor(now / 86400)
	if farm.day ~= today then
		farm.day = today
		farm.secondsToday = 0
	end
	local seconds = math.min(dt, AfkFarm.secondsLeftToday(data, config, now))
	farm.lastTick = now
	if seconds <= 0 then
		return 0
	end
	farm.secondsToday += seconds
	local minutes = AfkFarm.minutesActive(data, now)
	local amount = AfkFarm.perMinute(config, level, minutes)
			* LabUpgrades.farmMult(data, config)
			* seconds
			/ 60
			* math.max(num(mult), 0)
		+ farm.remainder
	local whole = math.floor(amount)
	farm.remainder = amount - whole
	return whole
end

return AfkFarm
