--!strict

-- Choca um ovo sem tocar em moeda, inventário ou DataStore.
-- O servidor valida o jogador e só então chama `roll`.
-- O módulo também roda no Lune (testes), onde não existe `script`.

local function loadRng(): any
	local ok, className = pcall(function()
		return script.ClassName
	end)
	if ok and className == "ModuleScript" then
		return require(script.Parent.RNG)
	end
	return (require :: any)("./RNG")
end

local RNG = loadRng()

export type LootEntry = {
	slimeId: string,
	weight: number,
}

export type EggLike = {
	id: string,
	loot: { LootEntry },
}

export type WeightedEntry = {
	id: string,
	weight: number,
	luckExponent: number?,
	order: number?,
	hatchPity: number?,
}

export type PreparedEgg = {
	eggId: string,
	rarityEntries: { WeightedEntry },
	slimePools: { [string]: { WeightedEntry } },
}

export type PityFloor = {
	id: string,
	order: number,
	hatchPity: number,
}

export type HatchPity = { [string]: number }

export type HatchResult = {
	slimeId: string,
	rarityId: string,
	mutations: { string },
	pity: HatchPity?,
}

local HatchRoll = {}

function HatchRoll.prepare(
	egg: EggLike,
	slimesById: { [string]: any },
	rarities: { any },
	rarityWeights: { [string]: number }?
): PreparedEgg
	local present: { [string]: boolean } = {}
	for _, loot in egg.loot do
		local slime = slimesById[loot.slimeId]
		if slime == nil then
			error(`Ovo "{egg.id}" referencia o slime desconhecido "{loot.slimeId}"`, 2)
		end
		present[slime.rarityId] = true
	end

	local rarityEntries: { WeightedEntry } = {}
	for _, rarity in rarities do
		local weight = rarity.weight
		if rarityWeights ~= nil and rarityWeights[rarity.id] ~= nil then
			weight = rarityWeights[rarity.id]
		end
		if present[rarity.id] == true and weight > 0 then
			table.insert(rarityEntries, {
				id = rarity.id,
				weight = weight,
				luckExponent = rarity.luckExponent,
				order = rarity.order,
				hatchPity = rarity.hatchPity,
			})
		end
	end
	if #rarityEntries == 0 then
		error(`Ovo "{egg.id}" não tem raridade rolável`, 2)
	end

	local slimePools: { [string]: { WeightedEntry } } = {}
	for _, loot in egg.loot do
		local slime = slimesById[loot.slimeId]
		local rarityId = slime.rarityId
		local pool = slimePools[rarityId]
		if pool == nil then
			pool = {}
			slimePools[rarityId] = pool
		end
		table.insert(pool, {
			id = loot.slimeId,
			weight = loot.weight,
			luckExponent = 0,
		})
	end

	return {
		eggId = egg.id,
		rarityEntries = rarityEntries,
		slimePools = slimePools,
	}
end

export type SlimeOdds = {
	id: string,
	probability: number,
}

export type RarityOdds = {
	id: string,
	probability: number,
	slimes: { SlimeOdds },
}

-- Chance exibida na loja: raridade com a sorte atual e slime dentro da raridade.
-- Não inclui pity (a pity só garante o piso, nunca baixa a chance mostrada).
function HatchRoll.odds(prepared: PreparedEgg, luck: number): { RarityOdds }
	local result: { RarityOdds } = {}
	for _, rarity in RNG.probabilities(prepared.rarityEntries, luck) do
		local slimes: { SlimeOdds } = {}
		local pool = prepared.slimePools[rarity.id]
		if pool ~= nil then
			for _, slime in RNG.probabilities(pool, 1) do
				table.insert(slimes, {
					id = slime.id,
					probability = rarity.probability * slime.probability,
				})
			end
		end
		table.insert(result, {
			id = rarity.id,
			probability = rarity.probability,
			slimes = slimes,
		})
	end
	return result
end

local function entriesAtLeast(entries: { WeightedEntry }, minOrder: number): { WeightedEntry }
	local eligible: { WeightedEntry } = {}
	for _, entry in entries do
		if (entry.order or 0) >= minOrder then
			table.insert(eligible, entry)
		end
	end
	return eligible
end

-- Rodada 17 (P6): um ovo que NÃO pode sortear a raridade do piso (nem melhor)
-- não mexe nesse piso. Antes, 249 Ovos da Clareira (sem Lendário) enchiam a
-- pity do Lendário e o 1º Ovo da Caverna saía Lendário garantido.
function HatchRoll.floorsFor(prepared: PreparedEgg, floors: { PityFloor }): { PityFloor }
	local reachable: { PityFloor } = {}
	for _, floor in floors do
		if #entriesAtLeast(prepared.rarityEntries, floor.order) > 0 then
			table.insert(reachable, floor)
		end
	end
	return reachable
end

local function advancePity(
	prepared: PreparedEgg,
	floors: { PityFloor },
	pity: HatchPity,
	resultOrder: number
): HatchPity
	local nextPity: HatchPity = table.clone(pity)
	for _, floor in HatchRoll.floorsFor(prepared, floors) do
		local previous = pity[floor.id] or 0
		nextPity[floor.id] = if resultOrder >= floor.order then 0 else previous + 1
	end
	return nextPity
end

function HatchRoll.roll(
	prepared: PreparedEgg,
	mutations: { any },
	luck: number,
	rng: () -> number,
	pity: HatchPity?,
	floors: { PityFloor }?
): HatchResult
	local rarityId: string
	local activeFloors = floors or {}
	if pity ~= nil then
		local ordered = table.clone(activeFloors)
		table.sort(ordered, function(a, b)
			return a.order > b.order
		end)
		activeFloors = ordered
		local forced: { WeightedEntry }? = nil
		for _, floor in activeFloors do
			if floor.hatchPity > 0 and (pity[floor.id] or 0) + 1 >= floor.hatchPity then
				local eligible = entriesAtLeast(prepared.rarityEntries, floor.order)
				if #eligible > 0 then
					forced = eligible
					break
				end
			end
		end
		if forced ~= nil then
			rarityId = RNG.roll(forced, luck, rng)
		else
			rarityId = RNG.roll(prepared.rarityEntries, luck, rng)
		end
	else
		rarityId = RNG.roll(prepared.rarityEntries, luck, rng)
	end

	local pool = prepared.slimePools[rarityId]
	if pool == nil then
		error(`Ovo "{prepared.eggId}" não tem slime da raridade "{rarityId}"`, 2)
	end

	local slimeId = RNG.roll(pool, 1, rng)
	local best = nil
	for _, mutation in mutations do
		if RNG.rollChance(mutation.chance, luck, rng) then
			if best == nil or (mutation.rank or 0) > (best.rank or 0) then
				best = mutation
			end
		end
	end
	local rolled: { string } = if best ~= nil then { best.id } else {}

	local resultOrder = 0
	for _, entry in prepared.rarityEntries do
		if entry.id == rarityId then
			resultOrder = entry.order or 0
		end
	end

	return {
		slimeId = slimeId,
		rarityId = rarityId,
		mutations = rolled,
		pity = if pity ~= nil then advancePity(prepared, activeFloors, pity, resultOrder) else nil,
	}
end

-- Rodada 17: pity de choca POR OVO (Config.Eggs). O perfil guarda
-- data.hatchPityByEgg = { [eggId] = { [raridade] = chocas sem ela } }.
-- O antigo data.hatchPity (um contador só para todos os ovos) fica zerado
-- depois da migração v7 e não é mais usado.

-- Pisos de pity da choca por moedas (Config.Rarities.hatchPity > 0).
function HatchRoll.coinFloors(config: any): { PityFloor }
	local floors: { PityFloor } = {}
	for _, rarity in config.Rarities do
		if type(rarity.hatchPity) == "number" and rarity.hatchPity > 0 then
			table.insert(
				floors,
				{ id = rarity.id, order = rarity.order, hatchPity = rarity.hatchPity }
			)
		end
	end
	table.sort(floors, function(a, b)
		return a.order < b.order
	end)
	return floors
end

function HatchRoll.prepareCoinEgg(config: any, egg: any): PreparedEgg
	local zone = config.zonesById[egg.zoneId]
	local weights = if zone ~= nil then zone.rarityWeights else nil
	return HatchRoll.prepare(egg, config.slimesById, config.Rarities, weights)
end

-- Contador do ovo (cria se faltar). Nunca devolve o de outro ovo.
function HatchRoll.eggCounters(data: any, eggId: string): HatchPity
	if type(data.hatchPityByEgg) ~= "table" then
		data.hatchPityByEgg = {}
	end
	local counters = data.hatchPityByEgg[eggId]
	if type(counters) ~= "table" then
		counters = {}
		data.hatchPityByEgg[eggId] = counters
	end
	return counters
end

export type PityRow = { rarityId: string, at: number, done: number, left: number }

-- "Garantido em N" de um ovo: só as raridades que ESTE ovo pode sortear.
function HatchRoll.pityRowsFor(
	prepared: PreparedEgg,
	floors: { PityFloor },
	counters: HatchPity?
): { PityRow }
	local rows: { PityRow } = {}
	for _, floor in HatchRoll.floorsFor(prepared, floors) do
		local done = if counters ~= nil then tonumber(counters[floor.id]) or 0 else 0
		table.insert(rows, {
			rarityId = floor.id,
			at = floor.hatchPity,
			done = done,
			left = math.max(1, floor.hatchPity - done),
		})
	end
	return rows
end

-- Migração v7 (justa, documentada em docs/economia.md seção 10): cada
-- contador antigo vai INTEIRO para UM ovo só, o MAIS BARATO que pode sortear
-- aquela raridade. Nada é duplicado (o progresso não vira N ovos garantidos)
-- e ninguém ganha acesso a um ovo melhor do que o que já podia usar: o
-- progresso cai no ovo de menor custo, em que a garantia vale menos.
-- Teto: hatchPity − 1 (a próxima choca daquele ovo pode garantir, como antes).
function HatchRoll.migrateLegacy(data: any, config: any)
	local legacy = data.hatchPity
	if type(legacy) ~= "table" then
		data.hatchPity = {}
		return
	end
	local floors = HatchRoll.coinFloors(config)
	for _, floor in floors do
		local count = tonumber(legacy[floor.id])
		if count ~= nil and count == count and count > 0 then
			local cheapest: any = nil
			for _, egg in config.Eggs or {} do
				local prepared = HatchRoll.prepareCoinEgg(config, egg)
				if #HatchRoll.floorsFor(prepared, { floor }) > 0 then
					if cheapest == nil or egg.cost < cheapest.cost then
						cheapest = egg
					end
				end
			end
			if cheapest ~= nil then
				local counters = HatchRoll.eggCounters(data, cheapest.id)
				local value = math.min(math.floor(count), floor.hatchPity - 1)
				counters[floor.id] = math.max(tonumber(counters[floor.id]) or 0, value)
			end
		end
		legacy[floor.id] = 0
	end
end

return HatchRoll
