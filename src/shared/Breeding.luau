--!strict

-- Laboratório de Mutação (rodada 5): incubadora de 2 pais. Puro (roda no Lune).
-- Números em Config/Breeding. O servidor chama deny → start → collect.
--
-- data.incubator = { a, b, startedAt, readyAt, rarityId } ou nil (vazia).
-- slime.breedReadyAt = quando o slime pode voltar a ser pai.

local function loadSibling(name: string): any
	local ok, className = pcall(function()
		return script.ClassName
	end)
	if ok and className == "ModuleScript" then
		return require(script.Parent[name])
	end
	return (require :: any)("./" .. name)
end

local Index = loadSibling("Index")
local Potential = loadSibling("Potential")

local Breeding = {}

export type Mods = {
	mutantChanceMult: number?,
	bonusAura: { auraId: string, chance: number }?,
}

local function find(data: any, uid: any): any?
	if type(uid) ~= "string" or type(data.inventory) ~= "table" then
		return nil
	end
	for _, slime in data.inventory do
		if slime.uid == uid then
			return slime
		end
	end
	return nil
end

-- true se o uid é pai de um ovo ainda não coletado (fica preso na incubadora).
function Breeding.isIncubating(data: any, uid: string): boolean
	local incubator = data.incubator
	return type(incubator) == "table" and (incubator.a == uid or incubator.b == uid)
end

-- A maior raridade dos dois pais define timer, custo e recarga.
function Breeding.topRarity(config: any, defA: any, defB: any): string
	local a = config.raritiesById[defA.rarityId]
	local b = config.raritiesById[defB.rarityId]
	return if (b.order or 0) > (a.order or 0) then defB.rarityId else defA.rarityId
end

function Breeding.mutantFor(config: any, defA: any, defB: any): any?
	if defA.elementId == defB.elementId then
		return nil
	end
	return config.mutantsByPair[Index.pairKey(defA.elementId, defB.elementId)]
end

-- Timer (s), custo (moedas), raridade e mutante possível do par.
function Breeding.plan(config: any, defA: any, defB: any): any
	local rarityId = Breeding.topRarity(config, defA, defB)
	local entry = config.Breeding.byRarity[rarityId]
	local mutant = Breeding.mutantFor(config, defA, defB)
	local seconds = entry.seconds
	if mutant ~= nil then
		seconds += config.Breeding.mutantPairExtraSeconds or 0
	end
	return {
		rarityId = rarityId,
		seconds = seconds,
		cost = entry.cost,
		mutantId = if mutant ~= nil then mutant.id else nil,
	}
end

-- Chances do resultado (espécies) e da aura. `mods` vem do evento global.
function Breeding.odds(config: any, defA: any, defB: any, mods: Mods?): any
	local rules = config.Breeding
	local mutant = Breeding.mutantFor(config, defA, defB)
	local mutantChance = 0
	if mutant ~= nil then
		local mult = if mods ~= nil and type(mods.mutantChanceMult) == "number"
			then mods.mutantChanceMult
			else 1
		mutantChance = math.clamp(rules.mutantChance * mult, 0, 1)
	end
	local rest = 1 - mutantChance
	local species: { [string]: number } = {}
	species[defA.id] = (species[defA.id] or 0) + rest / 2
	species[defB.id] = (species[defB.id] or 0) + rest / 2
	if mutant ~= nil and mutantChance > 0 then
		species[mutant.id] = (species[mutant.id] or 0) + mutantChance
	end
	local rows = {}
	for slimeId, probability in species do
		table.insert(rows, { slimeId = slimeId, probability = probability })
	end
	table.sort(rows, function(x, y)
		if x.probability ~= y.probability then
			return x.probability > y.probability
		end
		return x.slimeId < y.slimeId
	end)

	local auras: { [string]: number } = {}
	local totalWeight = 0
	for _, weight in rules.auraWeights or {} do
		totalWeight += weight
	end
	if totalWeight > 0 then
		for auraId, weight in rules.auraWeights do
			auras[auraId] = rules.auraChance * weight / totalWeight
		end
	end
	if mods ~= nil and type(mods.bonusAura) == "table" then
		local bonus = mods.bonusAura
		auras[bonus.auraId] = (auras[bonus.auraId] or 0) + bonus.chance
	end
	return { species = rows, auras = auras, mutantChance = mutantChance }
end

-- Códigos: "missing", "same", "busy", "cooldown", "exclusive", "not_enough_coins".
function Breeding.deny(data: any, config: any, uidA: any, uidB: any, now: number): string?
	if type(data.incubator) == "table" then
		return "busy"
	end
	local a = find(data, uidA)
	local b = find(data, uidB)
	if a == nil or b == nil then
		return "missing"
	end
	if uidA == uidB then
		return "same"
	end
	for _, slime in { a, b } do
		if type(slime.breedReadyAt) == "number" and slime.breedReadyAt > now then
			return "cooldown"
		end
	end
	local defA = config.slimesById[a.slimeId]
	local defB = config.slimesById[b.slimeId]
	if defA == nil or defB == nil then
		return "missing"
	end
	-- Drop exclusivo de chefe não se multiplica na incubadora.
	local excluded = config.Breeding.excludedSlimeIds or {}
	if table.find(excluded, a.slimeId) ~= nil or table.find(excluded, b.slimeId) ~= nil then
		return "exclusive"
	end
	local plan = Breeding.plan(config, defA, defB)
	if type(data.coins) ~= "number" or data.coins < plan.cost then
		return "not_enough_coins"
	end
	return nil
end

-- Começa a incubação (chame depois de deny == nil). Devolve o plano.
function Breeding.start(data: any, config: any, uidA: string, uidB: string, now: number): any
	local a = find(data, uidA) :: any
	local b = find(data, uidB) :: any
	local plan = Breeding.plan(config, config.slimesById[a.slimeId], config.slimesById[b.slimeId])
	data.coins -= plan.cost
	data.incubator = {
		a = uidA,
		b = uidB,
		startedAt = now,
		readyAt = now + plan.seconds,
		rarityId = plan.rarityId,
	}
	return plan
end

-- Usa um pulo guardado (comprado antes). Devolve false se não deu.
function Breeding.useSkip(data: any, now: number): boolean
	local incubator = data.incubator
	local skips = if type(data.incubatorSkips) == "number" then data.incubatorSkips else 0
	if type(incubator) ~= "table" or incubator.readyAt <= now or skips <= 0 then
		return false
	end
	data.incubatorSkips = skips - 1
	incubator.readyAt = now
	return true
end

local function pick(rows: { any }, field: string, roll: number): any?
	local acc = 0
	for _, row in rows do
		acc += row.probability
		if roll < acc then
			return row[field]
		end
	end
	return nil
end

-- Sorteia (espécie, aura). `rng` devolve [0, 1).
function Breeding.roll(
	config: any,
	defA: any,
	defB: any,
	rng: () -> number,
	mods: Mods?
): (string, string)
	local odds = Breeding.odds(config, defA, defB, mods)
	local slimeId = pick(odds.species, "slimeId", rng()) or odds.species[#odds.species].slimeId
	local auraRows = {}
	for auraId, probability in odds.auras do
		table.insert(auraRows, { auraId = auraId, probability = probability })
	end
	table.sort(auraRows, function(x, y)
		return x.auraId < y.auraId
	end)
	local auraId = pick(auraRows, "auraId", rng()) or ""
	return slimeId, auraId
end

-- Coleta o ovo pronto. Devolve (código de recusa ou nil, slime novo).
-- Códigos: "empty", "not_ready", "full", "missing_parent".
function Breeding.collect(
	data: any,
	config: any,
	now: number,
	rng: () -> number,
	uid: string,
	mods: Mods?
): (string?, any)
	local incubator = data.incubator
	if type(incubator) ~= "table" then
		return "empty", nil
	end
	if incubator.readyAt > now then
		return "not_ready", nil
	end
	if #data.inventory >= (data.maxSlots or math.huge) then
		return "full", nil
	end
	local a = find(data, incubator.a)
	local b = find(data, incubator.b)
	if a == nil or b == nil then
		-- Não deveria acontecer (pais presos). Libera a incubadora sem filhote.
		data.incubator = nil
		return "missing_parent", nil
	end
	local defA = config.slimesById[a.slimeId]
	local defB = config.slimesById[b.slimeId]
	local slimeId, auraId = Breeding.roll(config, defA, defB, rng, mods)
	local lock = if type(config.Trading) == "table" then config.Trading.lockSeconds or 0 else 0
	local child = {
		uid = uid,
		slimeId = slimeId,
		mutations = {},
		level = 1,
		obtainedAt = now,
		auraId = auraId,
		inFlask = true,
		stars = 0,
		-- Rodada 6: IV herdado dos pais (pode passar de 90 e chegar a 100).
		ivs = Potential.inherit(config, a, b, rng),
		tradeLockedUntil = now + lock,
	}
	table.insert(data.inventory, child)
	for _, parent in { a, b } do
		local def = config.slimesById[parent.slimeId]
		local entry = config.Breeding.byRarity[def.rarityId]
		parent.breedReadyAt = incubator.readyAt + (if entry ~= nil then entry.cooldown else 0)
	end
	data.incubator = nil
	return nil, child
end

return Breeding
