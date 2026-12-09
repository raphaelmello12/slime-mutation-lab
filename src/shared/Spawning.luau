--!strict

-- Qual slime nasce num bioma. Puro (roda no Lune).
-- 1. Com chance `superRare.spawnChance`, nasce um super raro de QUALQUER elemento.
-- 2. Senão, sorteia a tabela do bioma (Encounters.slimePool).
-- `odds` devolve exatamente as chances que `roll` usa, para a UI mostrar.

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

local Spawning = {}

export type SpawnOdds = {
	slimeId: string,
	probability: number,
	superRare: boolean,
}

-- Lista de super raros possíveis, com peso: rarityWeight / quantos daquela raridade.
function Spawning.superRarePool(config: any): { any }
	local rules = config.Hunting.superRare
	if type(rules) ~= "table" or type(rules.rarityWeights) ~= "table" then
		return {}
	end
	local excluded: { [string]: boolean } = {}
	for _, slimeId in rules.excludeSlimeIds or {} do
		excluded[slimeId] = true
	end
	local byRarity: { [string]: { string } } = {}
	-- Rodada 8: os Lendários/Míticos ápice também nascem como super raro.
	for _, source in { config.Slimes, config.ApexSlimes or {} } do
		for _, slime in source do
			if rules.rarityWeights[slime.rarityId] ~= nil and not excluded[slime.id] then
				local list = byRarity[slime.rarityId]
				if list == nil then
					list = {}
					byRarity[slime.rarityId] = list
				end
				table.insert(list, slime.id)
			end
		end
	end
	local pool = {}
	for rarityId, list in byRarity do
		local weight = rules.rarityWeights[rarityId]
		if type(weight) == "number" and weight > 0 then
			for _, slimeId in list do
				table.insert(pool, { id = slimeId, weight = weight / #list, luckExponent = 0 })
			end
		end
	end
	table.sort(pool, function(a, b)
		return a.id < b.id
	end)
	return pool
end

-- Rodada 5: `mods` do evento global (opcional):
-- { superRareMult = n, elementSpawnMult = { [elementId] = n } }.
export type Mods = { superRareMult: number?, elementSpawnMult: { [string]: number }? }

local function superChance(config: any, pool: { any }, mods: Mods?): number
	if #pool == 0 then
		return 0
	end
	local chance = config.Hunting.superRare.spawnChance
	if type(chance) ~= "number" then
		return 0
	end
	if mods ~= nil and type(mods.superRareMult) == "number" then
		chance *= mods.superRareMult
	end
	return math.clamp(chance, 0, 1)
end

local function elementMult(config: any, slimeId: string, mods: Mods?): number
	if mods == nil or type(mods.elementSpawnMult) ~= "table" then
		return 1
	end
	local definition = config.slimesById[slimeId]
	if definition == nil then
		return 1
	end
	return tonumber(mods.elementSpawnMult[definition.elementId]) or 1
end

local function boosted(pool: { any }, config: any, mods: Mods?): { any }
	if mods == nil then
		return pool
	end
	local list = {}
	for _, entry in pool do
		local copy = table.clone(entry)
		copy.weight *= elementMult(config, entry.id, mods)
		table.insert(list, copy)
	end
	return list
end

local function normalPool(encounter: any, config: any, mods: Mods?): { any }
	local pool = {}
	for _, entry in encounter.slimePool or {} do
		table.insert(pool, { id = entry.slimeId, weight = entry.weight, luckExponent = 0 })
	end
	return boosted(pool, config, mods)
end

function Spawning.odds(encounter: any, config: any, mods: Mods?): { SpawnOdds }
	local result: { SpawnOdds } = {}
	local supers = boosted(Spawning.superRarePool(config), config, mods)
	local pSuper = superChance(config, supers, mods)
	local normal = normalPool(encounter, config, mods)
	if #normal > 0 then
		for _, entry in RNG.probabilities(normal, 1) do
			table.insert(result, {
				slimeId = entry.id,
				probability = entry.probability * (1 - pSuper),
				superRare = false,
			})
		end
	end
	if pSuper > 0 then
		for _, entry in RNG.probabilities(supers, 1) do
			table.insert(result, {
				slimeId = entry.id,
				probability = entry.probability * pSuper,
				superRare = true,
			})
		end
	end
	return result
end

-- Devolve (slimeId, éSuperRaro). `rng` devolve [0, 1).
function Spawning.roll(
	encounter: any,
	config: any,
	rng: () -> number,
	mods: Mods?
): (string, boolean)
	local supers = boosted(Spawning.superRarePool(config), config, mods)
	local pSuper = superChance(config, supers, mods)
	local normal = normalPool(encounter, config, mods)
	if pSuper > 0 and (rng() < pSuper or #normal == 0) then
		return RNG.roll(supers, 1, rng), true
	end
	return RNG.roll(normal, 1, rng), false
end

-- Dificuldade do selvagem (rodada 7; não é nível de slime): a do bioma, mais o
-- bônus se for super raro.
function Spawning.difficulty(encounter: any, superRare: boolean, config: any): number
	local difficulty = if type(encounter.difficulty) == "number" then encounter.difficulty else 0
	if superRare then
		local bonus = config.Hunting.superRare.difficultyBonus
		if type(bonus) == "number" then
			difficulty += bonus
		end
	end
	return difficulty
end

return Spawning
