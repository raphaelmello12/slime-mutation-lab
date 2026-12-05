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
	for _, slime in config.Slimes do
		if rules.rarityWeights[slime.rarityId] ~= nil and not excluded[slime.id] then
			local list = byRarity[slime.rarityId]
			if list == nil then
				list = {}
				byRarity[slime.rarityId] = list
			end
			table.insert(list, slime.id)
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

local function superChance(config: any, pool: { any }): number
	if #pool == 0 then
		return 0
	end
	local chance = config.Hunting.superRare.spawnChance
	if type(chance) ~= "number" then
		return 0
	end
	return math.clamp(chance, 0, 1)
end

local function normalPool(encounter: any): { any }
	local pool = {}
	for _, entry in encounter.slimePool or {} do
		table.insert(pool, { id = entry.slimeId, weight = entry.weight, luckExponent = 0 })
	end
	return pool
end

function Spawning.odds(encounter: any, config: any): { SpawnOdds }
	local result: { SpawnOdds } = {}
	local supers = Spawning.superRarePool(config)
	local pSuper = superChance(config, supers)
	local normal = normalPool(encounter)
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
function Spawning.roll(encounter: any, config: any, rng: () -> number): (string, boolean)
	local supers = Spawning.superRarePool(config)
	local pSuper = superChance(config, supers)
	local normal = normalPool(encounter)
	if pSuper > 0 and (rng() < pSuper or #normal == 0) then
		return RNG.roll(supers, 1, rng), true
	end
	return RNG.roll(normal, 1, rng), false
end

-- Nível do selvagem: o do bioma, mais o bônus se for super raro.
function Spawning.level(encounter: any, superRare: boolean, config: any): number
	local level = if type(encounter.level) == "number" then encounter.level else 1
	if superRare then
		local bonus = config.Hunting.superRare.levelBonus
		if type(bonus) == "number" then
			level += bonus
		end
	end
	return level
end

return Spawning
