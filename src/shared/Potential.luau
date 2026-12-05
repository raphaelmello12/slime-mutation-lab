--!strict

-- Potencial (IV) dos slimes: sorteio, nota, bônus no atributo, herança, fusão e treino.
-- Puro (roda no Lune). Números em Config/Potential.
--
-- slime.ivs = { hp = 0..100, atk = ..., def = ..., spAtk = ..., spDef = ..., spd = ... }

local function load(name: string): any
	local ok, className = pcall(function()
		return script.ClassName
	end)
	if ok and className == "ModuleScript" then
		return require(script.Parent[name])
	end
	return (require :: any)("./" .. name)
end

local RNG = load("RNG")

local Potential = {}

Potential.STATS = { "hp", "atk", "def", "spAtk", "spDef", "spd" }

local function settings(config: any): any
	return config.Potential or {}
end

local function clampIv(value: number): number
	return math.clamp(math.floor(value + 0.5), 0, 100)
end

-- Um IV sorteado. `floor` sobe o piso do meio (carga Robux).
function Potential.rollOne(config: any, rng: () -> number, floor: number?): number
	local roll = settings(config).roll or {}
	local perfect = roll.perfectChance or 0.003
	local high = roll.highChance or 0.017
	local pick = rng()
	if pick < perfect then
		return 100
	end
	if pick < perfect + high then
		return 91 + math.min(8, math.floor(rng() * 9))
	end
	local low = math.max(roll.floor or 0, floor or 0)
	local cap = roll.midCap or 90
	local mean = (rng() + rng() + rng()) / 3
	return math.clamp(math.floor(low + mean * (cap - low) + 0.5), 0, cap)
end

function Potential.roll(config: any, rng: () -> number, floor: number?): { [string]: number }
	local ivs: { [string]: number } = {}
	for _, stat in Potential.STATS do
		ivs[stat] = Potential.rollOne(config, rng, floor)
	end
	return ivs
end

-- Piso do meio da carga usada na captura (0 = sem bônus).
function Potential.chargeFloor(config: any, chargeId: string?): number
	local roll = settings(config).roll or {}
	local floors = roll.chargeFloor or {}
	local value = if chargeId ~= nil then floors[chargeId] else nil
	return if type(value) == "number" then value else 0
end

-- Hash estável de uma string (uid) para semente: saves antigos ganham IVs fixos.
function Potential.seedFrom(text: string): number
	local hash = 5381
	for index = 1, #text do
		hash = (hash * 33 + string.byte(text, index)) % 2147483629
	end
	return hash + 1
end

function Potential.rollFromUid(config: any, uid: string): { [string]: number }
	return Potential.roll(config, RNG.makeStream(Potential.seedFrom(uid)))
end

-- IVs válidos (cópia limpa) ou nil.
function Potential.clean(ivs: any): { [string]: number }?
	if type(ivs) ~= "table" then
		return nil
	end
	local result: { [string]: number } = {}
	for _, stat in Potential.STATS do
		local value = ivs[stat]
		if type(value) ~= "number" or value ~= value then
			return nil
		end
		result[stat] = clampIv(value)
	end
	return result
end

-- IVs do slime, ou 50 em tudo (selvagem, chefe, save sem campo).
function Potential.of(slime: any): { [string]: number }
	local clean = if type(slime) == "table" then Potential.clean(slime.ivs) else nil
	if clean ~= nil then
		return clean
	end
	local neutral: { [string]: number } = {}
	for _, stat in Potential.STATS do
		neutral[stat] = 50
	end
	return neutral
end

function Potential.average(ivs: any): number
	local total = 0
	for _, stat in Potential.STATS do
		total += if type(ivs) == "table" and type(ivs[stat]) == "number" then ivs[stat] else 0
	end
	return total / #Potential.STATS
end

-- Nota geral (F, D, C, B, A, S, S+) pela média.
function Potential.grade(config: any, ivs: any): string
	return Potential.gradeOfAverage(config, Potential.average(ivs))
end

function Potential.gradeOfAverage(config: any, average: number): string
	local result = "F"
	for _, grade in settings(config).grades or {} do
		if average >= grade.min - 1e-9 then
			result = grade.id
		end
	end
	return result
end

-- Fator do IV num atributo: 1 + bonusAtMax × IV / 100.
function Potential.factor(config: any, iv: number?): number
	local bonus = settings(config).bonusAtMax or 0.2
	local value = if type(iv) == "number" then math.clamp(iv, 0, 100) else 50
	return 1 + bonus * value / 100
end

-- Filhote da incubadora: cada atributo vem de um dos pais com pequena variação.
-- Pode passar de 90 e chegar a 100 (é o caminho de longo prazo para IV perfeito).
function Potential.inherit(config: any, a: any, b: any, rng: () -> number): { [string]: number }
	local rules = settings(config).inherit or {}
	local low = rules.variationMin or -3
	local high = rules.variationMax or 5
	local bestChance = rules.bestParentChance or 0
	local ivsA = Potential.of(a)
	local ivsB = Potential.of(b)
	local child: { [string]: number } = {}
	for _, stat in Potential.STATS do
		local base
		if rng() < bestChance then
			base = math.max(ivsA[stat], ivsB[stat])
		else
			base = if rng() < 0.5 then ivsA[stat] else ivsB[stat]
		end
		local variation = low + math.min(high - low, math.floor(rng() * (high - low + 1)))
		child[stat] = clampIv(base + variation)
	end
	return child
end

-- Fusão de estrelas: o maior IV de cada atributo entre os dois.
function Potential.mergeMax(a: any, b: any): { [string]: number }
	local ivsA = Potential.of(a)
	local ivsB = Potential.of(b)
	local merged: { [string]: number } = {}
	for _, stat in Potential.STATS do
		merged[stat] = math.max(ivsA[stat], ivsB[stat])
	end
	return merged
end

-- Treino --------------------------------------------------------------------------

function Potential.isStat(stat: any): boolean
	return type(stat) == "string" and table.find(Potential.STATS, stat) ~= nil
end

function Potential.trainCap(config: any): number
	local training = settings(config).training or {}
	return training.trainCap or 90
end

-- Custo em moedas da próxima sessão de treino deste atributo.
function Potential.trainCost(config: any, rarityId: string, currentIv: number): number
	local training = settings(config).training or {}
	local coins = training.coins or {}
	local mult = (training.rarityCostMult or {})[rarityId] or 1
	local growth = 1 + math.max(0, currentIv) / (coins.growthDiv or 30)
	local raw = (coins.baseCost or 150) * mult * growth * growth
	return math.max(10, math.floor(raw / 10 + 0.5) * 10)
end

-- Dia UTC (número inteiro) para o limite diário.
function Potential.dayOf(now: number): number
	return math.floor(now / 86400)
end

-- Sessões de treino com moedas usadas hoje (UTC).
function Potential.sessionsToday(data: any, now: number): number
	local training = data.training
	if type(training) ~= "table" or training.day ~= Potential.dayOf(now) then
		return 0
	end
	return if type(training.sessions) == "number" then training.sessions else 0
end

-- Pode treinar com moedas agora? Devolve (código de recusa ou nil, custo).
-- Códigos: "bad_stat", "capped", "cooldown", "daily_limit", "coins".
function Potential.canTrainCoins(
	config: any,
	data: any,
	slime: any,
	rarityId: string,
	stat: any,
	now: number
): (string?, number)
	if not Potential.isStat(stat) then
		return "bad_stat", 0
	end
	local ivs = Potential.of(slime)
	local cap = Potential.trainCap(config)
	if ivs[stat] >= cap then
		return "capped", 0
	end
	local cost = Potential.trainCost(config, rarityId, ivs[stat])
	local coins = (settings(config).training or {}).coins or {}
	local training = if type(data.training) == "table" then data.training else {}
	if type(training.readyAt) == "number" and training.readyAt > now then
		return "cooldown", cost
	end
	if Potential.sessionsToday(data, now) >= (coins.dailySessions or 6) then
		return "daily_limit", cost
	end
	if (data.coins or 0) < cost then
		return "coins", cost
	end
	return nil, cost
end

-- Aplica uma sessão. `mode` "coins" (cobra, recarga, conta no dia) ou "robux".
-- Devolve (código de recusa ou nil, pontos ganhos).
function Potential.train(
	config: any,
	data: any,
	slime: any,
	rarityId: string,
	stat: any,
	now: number,
	mode: string
): (string?, number)
	if not Potential.isStat(stat) then
		return "bad_stat", 0
	end
	local training = settings(config).training or {}
	local cap = Potential.trainCap(config)
	local ivs = Potential.of(slime)
	if ivs[stat] >= cap then
		return "capped", 0
	end
	local gain
	if mode == "coins" then
		local denial, cost = Potential.canTrainCoins(config, data, slime, rarityId, stat, now)
		if denial ~= nil then
			return denial, 0
		end
		data.coins -= cost
		local day = Potential.dayOf(now)
		local state = if type(data.training) == "table" then data.training else {}
		if state.day ~= day then
			state.day = day
			state.sessions = 0
		end
		state.sessions = (state.sessions or 0) + 1
		state.readyAt = now + ((training.coins or {}).cooldownSeconds or 0)
		data.training = state
		gain = (training.coins or {}).gain or 3
	elseif mode == "robux" then
		gain = (training.robux or {}).gain or 10
	else
		return "bad_mode", 0
	end
	local before = ivs[stat]
	ivs[stat] = math.min(cap, before + gain)
	slime.ivs = ivs
	return nil, ivs[stat] - before
end

return Potential
