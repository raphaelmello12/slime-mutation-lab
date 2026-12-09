--!strict

-- Laboratório de Mutação (rodada 8, parte 0.10). Puro (roda no Lune).
-- Números e regras em Config/Breeding. O servidor chama deny → start → collect.
--
-- data.incubator = { startedAt, readyAt, rarityId, inputs = { {slimeId, stars} },
--                    child = slime pronto (sorteado no start) } ou nil.
-- slime.breedReadyAt = até quando o slime não pode entrar no laboratório.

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
local LabUpgrades = loadSibling("LabUpgrades")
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

local function order(config: any, rarityId: string): number
	local rarity = config.raritiesById[rarityId]
	return if rarity ~= nil then rarity.order else 0
end

local function rarityByOrder(config: any, value: number): string
	local best = config.Rarities[1]
	for _, rarity in config.Rarities do
		if rarity.order == value then
			return rarity.id
		end
		if rarity.order < value and rarity.order > best.order then
			best = rarity
		end
	end
	return best.id
end

-- Rodada 8: os slimes entram consumidos, então ninguém fica "preso". Mantido
-- para quem ainda pergunta (sempre false no modelo novo).
function Breeding.isIncubating(_data: any, _uid: string): boolean
	return false
end

function Breeding.starMult(config: any, stars: number): number
	local rule = config.Breeding.starMult
	return rule.base + rule.perStar * math.clamp(stars, 0, 5)
end

local function stars(slime: any): number
	return if type(slime.stars) == "number" then slime.stars else 0
end

-- Descrição mínima de um slime da entrada (para as chances e o sorteio).
local function describe(config: any, slime: any): any
	local def = config.slimesById[slime.slimeId]
	return {
		slimeId = slime.slimeId,
		rarityId = def.rarityId,
		elementId = def.elementId,
		secondaryElementId = def.secondaryElementId,
		stars = stars(slime),
		ivAverage = Potential.average(Potential.of(slime)),
		hasAura = type(slime.auraId) == "string" and slime.auraId ~= "",
	}
end

-- Elementos da entrada (inclui o 2º elemento dos híbridos), sem repetir.
local function elementsOf(inputs: { any }): { string }
	local list = {}
	for _, input in inputs do
		for _, elementId in { input.elementId, input.secondaryElementId } do
			if type(elementId) == "string" and table.find(list, elementId) == nil then
				table.insert(list, elementId)
			end
		end
	end
	table.sort(list)
	return list
end

-- Chances por raridade { [raridade] = p } para uma entrada já descrita.
function Breeding.rarityOdds(config: any, inputs: { any }): { [string]: number }
	local rules = config.Breeding
	local count = #inputs
	local minOrder, sumOrder, sumMult = math.huge, 0, 0
	local mitico, lendario, ivSum, auras = 0, 0, 0, 0
	for _, input in inputs do
		local o = order(config, input.rarityId)
		minOrder = math.min(minOrder, o)
		sumOrder += o
		local mult = Breeding.starMult(config, input.stars)
		sumMult += mult
		local apex = rules.apexChances[input.rarityId] or { mitico = 0, lendario = 0 }
		mitico += apex.mitico * mult
		lendario += apex.lendario * mult
		ivSum += input.ivAverage
		if input.hasAura then
			auras += 1
		end
	end
	mitico /= count
	lendario /= count
	local bonus = math.min(
		rules.maxBonus,
		rules.ivBonus * (ivSum / count) / 100 + rules.auraBonus * auras / count
	)
	local factor = (1 + bonus) * (if count < 3 then rules.twoInputFactor else 1)
	mitico *= factor
	lendario *= factor
	local lendarioOrder = order(config, "Lendario")
	local miticoOrder = order(config, "Mitico")
	local result: { [string]: number } = {}
	if minOrder >= miticoOrder then
		result.Mitico = 1
		return result
	end
	mitico = math.min(mitico, rules.caps.Mitico)
	if minOrder >= lendarioOrder then
		result.Mitico = mitico
		result.Lendario = 1 - mitico
		return result
	end
	lendario = math.min(lendario, rules.caps.Lendario)
	result.Mitico = mitico
	result.Lendario = lendario
	local rest = 1 - mitico - lendario
	local baseOrder = math.max(minOrder, math.floor(sumOrder / count))
	local epicoOrder = order(config, "Epico")
	baseOrder = math.min(baseOrder, epicoOrder)
	local baseId = rarityByOrder(config, baseOrder)
	if baseOrder < epicoOrder then
		local up = math.clamp(rules.upgradeChance * (sumMult / count), 0, 1)
		local upId = rarityByOrder(config, baseOrder + 1)
		result[upId] = (result[upId] or 0) + rest * up
		result[baseId] = (result[baseId] or 0) + rest * (1 - up)
	else
		result[baseId] = (result[baseId] or 0) + rest
	end
	return result
end

local function excluded(config: any, slimeId: string): boolean
	return table.find(config.Breeding.excludedSlimeIds or {}, slimeId) ~= nil
end

-- Espécies (não mutantes) que podem sair com essa raridade para esses elementos.
local function speciesFor(config: any, rarityId: string, elements: { string }): { string }
	local list = {}
	local function consider(def: any)
		if
			def.rarityId == rarityId
			and def.mutant ~= true
			and def.eventId == nil
			and not excluded(config, def.id)
			and (#elements == 0 or table.find(elements, def.elementId) ~= nil)
		then
			table.insert(list, def.id)
		end
	end
	for _, def in config.Slimes do
		consider(def)
	end
	for _, def in config.ApexSlimes or {} do
		consider(def)
	end
	table.sort(list)
	return list
end

-- Mutantes dos pares de elementos da entrada com essa raridade.
local function mutantsFor(config: any, rarityId: string, elements: { string }): { string }
	local list = {}
	for i = 1, #elements do
		for j = i + 1, #elements do
			local mutant = config.mutantsByPair[Index.pairKey(elements[i], elements[j])]
			if
				mutant ~= nil
				and mutant.rarityId == rarityId
				and table.find(list, mutant.id) == nil
			then
				table.insert(list, mutant.id)
			end
		end
	end
	table.sort(list)
	return list
end

-- Tabela completa: por raridade, chance e espécies possíveis (com chance).
function Breeding.oddsFor(config: any, inputs: { any }, mods: Mods?): any
	local rules = config.Breeding
	local elements = elementsOf(inputs)
	local mutantMult = if mods ~= nil and type(mods.mutantChanceMult) == "number"
		then mods.mutantChanceMult
		else 1
	local mutantChance = math.clamp(rules.mutantChance * mutantMult, 0, 1)
	local rows = {}
	local species: { [string]: number } = {}
	for rarityId, probability in Breeding.rarityOdds(config, inputs) do
		if probability > 0 then
			local normal = speciesFor(config, rarityId, elements)
			local mutants = mutantsFor(config, rarityId, elements)
			if #normal == 0 and #mutants == 0 then
				normal = speciesFor(config, rarityId, {})
			end
			local mutantShare = if #mutants == 0 then 0 elseif #normal == 0 then 1 else mutantChance
			for _, id in normal do
				species[id] = (species[id] or 0) + probability * (1 - mutantShare) / #normal
			end
			for _, id in mutants do
				species[id] = (species[id] or 0) + probability * mutantShare / #mutants
			end
			table.insert(rows, {
				rarityId = rarityId,
				order = order(config, rarityId),
				probability = probability,
				mutantShare = mutantShare,
				normal = normal,
				mutants = mutants,
			})
		end
	end
	table.sort(rows, function(a, b)
		return a.order > b.order
	end)
	local speciesRows = {}
	for slimeId, probability in species do
		table.insert(speciesRows, { slimeId = slimeId, probability = probability })
	end
	table.sort(speciesRows, function(a, b)
		if a.probability ~= b.probability then
			return a.probability > b.probability
		end
		return a.slimeId < b.slimeId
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
	return { rarities = rows, species = speciesRows, auras = auras, elements = elements }
end

local function topRarity(config: any, inputs: { any }): string
	local best = inputs[1].rarityId
	for _, input in inputs do
		if order(config, input.rarityId) > order(config, best) then
			best = input.rarityId
		end
	end
	return best
end

-- Custo, timer e raridade-base da entrada.
function Breeding.planFor(config: any, inputs: { any }): any
	local rarityId = topRarity(config, inputs)
	local entry = config.Breeding.byRarity[rarityId]
	return { rarityId = rarityId, seconds = entry.seconds, cost = entry.cost }
end

-- Lista de slimes (do inventário) → entrada descrita. nil se algum não existe.
function Breeding.describeUids(data: any, config: any, uids: { any }): { any }?
	local inputs = {}
	for _, uid in uids do
		local slime = find(data, uid)
		if slime == nil or config.slimesById[slime.slimeId] == nil then
			return nil
		end
		table.insert(inputs, describe(config, slime))
	end
	return inputs
end

-- true se precisa da confirmação extra (Épico+, aura ou IV alto).
function Breeding.needsWarning(config: any, inputs: { any }): boolean
	local rules = config.Breeding
	for _, input in inputs do
		if order(config, input.rarityId) >= order(config, rules.warnRarity) then
			return true
		end
		if input.hasAura or input.ivAverage >= rules.warnIvAverage then
			return true
		end
	end
	return false
end

-- Códigos: "busy", "count", "missing", "same", "favorite", "locked",
-- "cooldown", "exclusive", "last_slimes", "not_enough_coins".
function Breeding.deny(data: any, config: any, uids: any, now: number): string?
	local rules = config.Breeding
	if type(data.incubator) == "table" then
		return "busy"
	end
	if type(uids) ~= "table" or #uids < rules.minInputs or #uids > rules.maxInputs then
		return "count"
	end
	local seen: { [string]: boolean } = {}
	for _, uid in uids do
		if type(uid) ~= "string" then
			return "missing"
		end
		if seen[uid] then
			return "same"
		end
		seen[uid] = true
		local slime = find(data, uid)
		if slime == nil or config.slimesById[slime.slimeId] == nil then
			return "missing"
		end
		if slime.favorite == true then
			return "favorite"
		end
		if slime.locked == true then
			return "locked"
		end
		if type(slime.breedReadyAt) == "number" and slime.breedReadyAt > now then
			return "cooldown"
		end
		if excluded(config, slime.slimeId) then
			return "exclusive"
		end
	end
	-- Sempre sobra pelo menos 1 slime no laboratório (o resultado chega depois).
	if #data.inventory - #uids < 1 then
		return "last_slimes"
	end
	local inputs = Breeding.describeUids(data, config, uids) :: { any }
	local plan = Breeding.planFor(config, inputs)
	if type(data.coins) ~= "number" or data.coins < plan.cost then
		return "not_enough_coins"
	end
	return nil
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
function Breeding.rollFor(
	config: any,
	inputs: { any },
	rng: () -> number,
	mods: Mods?
): (string, string)
	local odds = Breeding.oddsFor(config, inputs, mods)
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

local function takeSlime(data: any, uid: string): any
	for index, slime in data.inventory do
		if slime.uid == uid then
			table.remove(data.inventory, index)
			if type(data.shelf) == "table" then
				for slot, placed in data.shelf do
					if placed == uid then
						data.shelf[slot] = ""
					end
				end
			end
			if type(data.team) == "table" then
				local teamIndex = table.find(data.team, uid)
				while teamIndex ~= nil do
					table.remove(data.team, teamIndex)
					teamIndex = table.find(data.team, uid)
				end
			end
			if type(data.equipped) == "table" then
				data.equipped[uid] = nil
			end
			return slime
		end
	end
	return nil
end

-- Começa (chame depois de deny == nil): CONSOME a entrada, paga e já sorteia
-- o resultado (guardado em incubator.child). Devolve (plano, filho).
function Breeding.start(
	data: any,
	config: any,
	uids: { string },
	now: number,
	rng: () -> number,
	childUid: string,
	mods: Mods?
): (any, any)
	local inputs = Breeding.describeUids(data, config, uids) :: { any }
	local plan = Breeding.planFor(config, inputs)
	-- Rodada 10: Incubadora Rápida (melhoria do laboratório).
	plan.seconds = math.max(math.floor(plan.seconds * LabUpgrades.incubatorMult(data, config)), 1)
	local consumed = {}
	for _, uid in uids do
		table.insert(consumed, takeSlime(data, uid))
	end
	data.coins -= plan.cost
	table.sort(consumed, function(a, b)
		return Potential.average(Potential.of(a)) > Potential.average(Potential.of(b))
	end)
	local slimeId, auraId = Breeding.rollFor(config, inputs, rng, mods)
	local def = config.slimesById[slimeId]
	local entry = config.Breeding.byRarity[def.rarityId] or config.Breeding.byRarity.Comum
	local lock = if type(config.Trading) == "table" then config.Trading.lockSeconds or 0 else 0
	local readyAt = now + plan.seconds
	local child = {
		uid = childUid,
		slimeId = slimeId,
		mutations = {},
		obtainedAt = readyAt,
		auraId = auraId,
		inFlask = true,
		stars = 0,
		-- IV herdado dos dois melhores da entrada (pode passar de 90).
		ivs = Potential.inherit(config, consumed[1], consumed[2], rng),
		tradeLockedUntil = readyAt + lock,
		breedReadyAt = readyAt + entry.resultCooldown,
	}
	-- Rodada 9 (auditoria S4): filho de peça paga também é pago (Compliance).
	for _, input in consumed do
		if input.paidRandom == true then
			child.paidRandom = true
		end
		if input.paid == true then
			child.paid = true
		end
	end
	local summary = {}
	for _, input in inputs do
		table.insert(summary, { slimeId = input.slimeId, stars = input.stars })
	end
	data.incubator = {
		startedAt = now,
		readyAt = readyAt,
		rarityId = plan.rarityId,
		inputs = summary,
		child = child,
	}
	return plan, child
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

-- Coleta o slime pronto. Códigos: "empty", "not_ready", "full".
function Breeding.collect(data: any, config: any, now: number): (string?, any)
	local incubator = data.incubator
	if type(incubator) ~= "table" or type(incubator.child) ~= "table" then
		data.incubator = nil
		return "empty", nil
	end
	if incubator.readyAt > now then
		return "not_ready", nil
	end
	if #data.inventory >= (data.maxSlots or math.huge) then
		return "full", nil
	end
	local child = incubator.child
	-- Pulo com Robux: o timer acabou antes; as travas contam a partir de agora.
	if child.obtainedAt > now then
		local shift = child.obtainedAt - now
		child.obtainedAt = now
		child.tradeLockedUntil -= shift
		child.breedReadyAt -= shift
	end
	table.insert(data.inventory, child)
	data.incubator = nil
	local _ = config
	return nil, child
end

return Breeding
