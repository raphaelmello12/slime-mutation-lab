--!strict

-- Rodada 8 (parte 0.1): ovos por tier, inventário de ovos, drop de selvagem,
-- ovo diário de chefe, abertura (1/3/8) com pity compartilhado. Puro (Lune).
-- Números em Config/EggTiers. O servidor (EggService) só valida e chama isto.
--
-- Chave de ovo no inventário:
--   "basico:<bioma>" / "bioma:<bioma>"  (pool do bioma)
--   "chefe" / "premium"                  (pool global)
--
-- data.eggBag      = { [chave] = quantidade }   (ovos grátis + premium)
-- data.eggBagMax   = espaço para ovos GRÁTIS (Premium não ocupa)
-- data.eggPity     = contador compartilhado chefe + premium ({ [raridade] = n })
-- data.bossEggDay  = { [encounterId] = dia UTC do último Ovo de Chefe }

local function loadSibling(name: string): any
	local ok, className = pcall(function()
		return script.ClassName
	end)
	if ok and className == "ModuleScript" then
		return require(script.Parent[name])
	end
	return (require :: any)("./" .. name)
end

local HatchRoll = loadSibling("HatchRoll")
local RNG = loadSibling("RNG")
local Potential = loadSibling("Potential")

local EggRules = {}

local DAY = 86400

function EggRules.dayOf(now: number): number
	return math.floor(now / DAY)
end

function EggRules.key(tierId: string, biomeId: string?): string
	if biomeId ~= nil and biomeId ~= "" then
		return `{tierId}:{biomeId}`
	end
	return tierId
end

-- (tier, bioma ou nil). Chave inválida → nil.
function EggRules.parse(config: any, key: any): (any?, string?)
	if type(key) ~= "string" or #key > 64 then
		return nil, nil
	end
	local tierId, biomeId = string.match(key, "^([%w_]+):([%w_]+)$")
	if tierId == nil then
		tierId = key
	end
	local tier = config.EggTiers.tiers[tierId]
	if tier == nil then
		return nil, nil
	end
	if tier.pool == "biome" then
		if biomeId == nil or EggRules.biome(config, biomeId) == nil then
			return nil, nil
		end
		return tier, biomeId
	end
	if biomeId ~= nil then
		return nil, nil
	end
	return tier, nil
end

-- Só os biomas fixos (Hunting.biomes); biomas de evento ficam fora.
function EggRules.biome(config: any, biomeId: string): any?
	for _, biome in config.Hunting.biomes do
		if biome.id == biomeId then
			return biome
		end
	end
	return nil
end

local function excluded(config: any, slimeId: string): boolean
	return table.find(config.EggTiers.excludeSlimeIds or {}, slimeId) ~= nil
end

-- Espécies que podem nascer (nada de mutante, evento ou exclusivo de chefe).
local function hatchable(config: any, def: any): boolean
	return def ~= nil and def.mutant ~= true and def.eventId == nil and not excluded(config, def.id)
end

local function sortedLoot(set: { [string]: boolean }): { any }
	local loot = {}
	for slimeId in set do
		table.insert(loot, { slimeId = slimeId, weight = 1 })
	end
	table.sort(loot, function(a, b)
		return a.slimeId < b.slimeId
	end)
	return loot
end

-- Pool do bioma: espécies da tabela de spawn + todas as espécies (base e ápice)
-- dos elementos do bioma. Pool global: todas as espécies que podem nascer.
function EggRules.pool(config: any, tierId: string, biomeId: string?): { any }
	local tier = config.EggTiers.tiers[tierId]
	local set: { [string]: boolean } = {}
	local candidates = {}
	for _, def in config.Slimes do
		table.insert(candidates, def)
	end
	for _, def in config.ApexSlimes or {} do
		table.insert(candidates, def)
	end
	if tier.pool == "global" then
		for _, def in candidates do
			if hatchable(config, def) then
				set[def.id] = true
			end
		end
		return sortedLoot(set)
	end
	local biome = EggRules.biome(config, biomeId or "")
	if biome == nil then
		return {}
	end
	local encounter = config.encountersById[biome.encounterId]
	if encounter ~= nil then
		for _, entry in encounter.slimePool or {} do
			local def = config.slimesById[entry.slimeId]
			if hatchable(config, def) then
				set[def.id] = true
			end
		end
	end
	for _, def in candidates do
		if hatchable(config, def) and table.find(biome.elementIds, def.elementId) ~= nil then
			set[def.id] = true
		end
	end
	return sortedLoot(set)
end

function EggRules.rarityWeights(config: any, tierId: string, biomeId: string?): { [string]: number }
	local tier = config.EggTiers.tiers[tierId]
	if tier.rarityWeightsByOrder ~= nil then
		local biome = EggRules.biome(config, biomeId or "")
		local order = if biome ~= nil then biome.order else 1
		return tier.rarityWeightsByOrder[order] or tier.rarityWeightsByOrder[1]
	end
	return tier.rarityWeights
end

local preparedCache: { [any]: { [string]: any } } = setmetatable({}, { __mode = "k" }) :: any

function EggRules.prepared(config: any, key: string): any?
	local tier, biomeId = EggRules.parse(config, key)
	if tier == nil then
		return nil
	end
	local cache = preparedCache[config]
	if cache == nil then
		cache = {}
		preparedCache[config] = cache
	end
	if cache[key] ~= nil then
		return cache[key]
	end
	local loot = EggRules.pool(config, tier.id, biomeId)
	if #loot == 0 then
		return nil
	end
	local prepared = HatchRoll.prepare(
		{ id = key, loot = loot },
		config.slimesById,
		config.Rarities,
		EggRules.rarityWeights(config, tier.id, biomeId)
	)
	cache[key] = prepared
	return prepared
end

-- Pisos de pity (só tiers com pity).
function EggRules.pityFloors(config: any): { any }
	local floors = {}
	for rarityId, count in config.EggTiers.pity or {} do
		local rarity = config.raritiesById[rarityId]
		if rarity ~= nil and type(count) == "number" and count > 0 then
			table.insert(floors, { id = rarityId, order = rarity.order, hatchPity = count })
		end
	end
	table.sort(floors, function(a, b)
		return a.order < b.order
	end)
	return floors
end

-- Linhas do contador de pity: quantas aberturas faltam para cada garantia.
function EggRules.pityRows(data: any, config: any): { any }
	local pity = if type(data.eggPity) == "table" then data.eggPity else {}
	local rows = {}
	for _, floor in EggRules.pityFloors(config) do
		local done = pity[floor.id] or 0
		table.insert(rows, {
			rarityId = floor.id,
			at = floor.hatchPity,
			done = done,
			left = math.max(1, floor.hatchPity - done),
		})
	end
	return rows
end

-- Chances por slime (somando 1) com a sorte atual, mais aura e pity.
-- Conformidade (0.6): é isto que a tela "Chances" mostra antes da compra.
function EggRules.odds(config: any, key: string, luck: number): any?
	local tier = EggRules.parse(config, key)
	local prepared = EggRules.prepared(config, key)
	if tier == nil or prepared == nil then
		return nil
	end
	local rows = {}
	local total = 0
	for _, rarity in HatchRoll.odds(prepared, luck) do
		for _, slime in rarity.slimes do
			local def = config.slimesById[slime.id]
			table.insert(rows, {
				slimeId = slime.id,
				displayName = if def ~= nil then def.displayName else slime.id,
				rarityId = rarity.id,
				elementId = if def ~= nil then def.elementId else "",
				probability = slime.probability,
			})
			total += slime.probability
		end
	end
	local rarities = {}
	for _, rarity in HatchRoll.odds(prepared, luck) do
		table.insert(rarities, { rarityId = rarity.id, probability = rarity.probability })
	end
	local auras = {}
	local weightTotal = 0
	for _, weight in config.EggTiers.auraWeights do
		weightTotal += weight
	end
	for auraId, weight in config.EggTiers.auraWeights do
		table.insert(auras, {
			auraId = auraId,
			probability = tier.auraChance * weight / weightTotal,
		})
	end
	table.sort(auras, function(a, b)
		return a.probability > b.probability
	end)
	return {
		key = key,
		tierId = tier.id,
		slimes = rows,
		rarities = rarities,
		auras = auras,
		total = total,
		luck = luck,
		pity = tier.pity == true,
		ivFloor = tier.ivFloor or 0,
	}
end

-- Inventário ------------------------------------------------------------------

function EggRules.count(data: any, key: string): number
	local bag = if type(data.eggBag) == "table" then data.eggBag else {}
	local value = bag[key]
	return if type(value) == "number" then value else 0
end

function EggRules.bagMax(data: any, config: any): number
	local rules = config.EggTiers.bag
	local value = data.eggBagMax
	if type(value) ~= "number" then
		return rules.base
	end
	return math.clamp(value, rules.base, rules.max)
end

-- Ovos grátis guardados (Premium não ocupa espaço).
function EggRules.bagUsed(data: any, config: any): number
	local used = 0
	for key, amount in if type(data.eggBag) == "table" then data.eggBag else {} do
		local tier = EggRules.parse(config, key)
		if tier ~= nil and tier.paid ~= true and type(amount) == "number" then
			used += amount
		end
	end
	return used
end

-- Guarda até `amount` ovos. Devolve quantos couberam (Premium sempre cabe).
function EggRules.add(data: any, config: any, key: string, amount: number): number
	local tier = EggRules.parse(config, key)
	if tier == nil or amount <= 0 then
		return 0
	end
	local fits = amount
	if tier.paid ~= true then
		fits = math.min(amount, EggRules.bagMax(data, config) - EggRules.bagUsed(data, config))
	end
	if fits <= 0 then
		return 0
	end
	if type(data.eggBag) ~= "table" then
		data.eggBag = {}
	end
	data.eggBag[key] = EggRules.count(data, key) + fits
	return fits
end

function EggRules.expandCost(data: any, config: any): number?
	local rules = config.EggTiers.bag
	local current = EggRules.bagMax(data, config)
	if current >= rules.max then
		return nil
	end
	local index = math.floor((current - rules.base) / rules.step) + 1
	return rules.expandCosts[index]
end

-- Códigos: "max", "not_enough_coins".
function EggRules.expand(data: any, config: any): (string?, number)
	local cost = EggRules.expandCost(data, config)
	if cost == nil then
		return "max", 0
	end
	if type(data.coins) ~= "number" or data.coins < cost then
		return "not_enough_coins", cost
	end
	data.coins -= cost
	data.eggBagMax = EggRules.bagMax(data, config) + config.EggTiers.bag.step
	return nil, cost
end

-- Fontes grátis -----------------------------------------------------------------

-- Ovos que caem de um selvagem derrotado no bioma (lista de chaves).
function EggRules.wildDrops(config: any, biomeId: string, rng: () -> number): { string }
	local biome = EggRules.biome(config, biomeId)
	if biome == nil then
		return {}
	end
	local drops = config.EggTiers.drops
	local result = {}
	if rng() < drops.basicoChance then
		table.insert(result, EggRules.key("basico", biomeId))
	end
	local biomaChance = drops.biomaChanceByOrder[biome.order] or 0
	if biomaChance > 0 and rng() < biomaChance then
		table.insert(result, EggRules.key("bioma", biomeId))
	end
	return result
end

-- Ovo de Chefe diário. Códigos: "claimed_today", "bag_full".
-- Bolsa cheia NÃO marca o dia (dá para vencer de novo depois de abrir espaço).
function EggRules.claimBossEgg(data: any, config: any, bossId: string, now: number): string?
	if type(data.bossEggDay) ~= "table" then
		data.bossEggDay = {}
	end
	local today = EggRules.dayOf(now)
	if data.bossEggDay[bossId] == today then
		return "claimed_today"
	end
	if EggRules.add(data, config, "chefe", 1) == 0 then
		return "bag_full"
	end
	data.bossEggDay[bossId] = today
	return nil
end

function EggRules.bossEggReady(data: any, bossId: string, now: number): boolean
	local days = if type(data.bossEggDay) == "table" then data.bossEggDay else {}
	return days[bossId] ~= EggRules.dayOf(now)
end

-- Abertura --------------------------------------------------------------------

function EggRules.validCount(config: any, count: any): boolean
	return type(count) == "number" and table.find(config.EggTiers.openCounts, count) ~= nil
end

-- Códigos: "unknown", "bad_count", "no_eggs", "inventory_full".
function EggRules.openDeny(data: any, config: any, key: any, count: any): string?
	local tier = EggRules.parse(config, key)
	if tier == nil or EggRules.prepared(config, key) == nil then
		return "unknown"
	end
	if not EggRules.validCount(config, count) then
		return "bad_count"
	end
	if EggRules.count(data, key) < count then
		return "no_eggs"
	end
	local used = if type(data.inventory) == "table" then #data.inventory else 0
	if used + count > (data.maxSlots or math.huge) then
		return "inventory_full"
	end
	return nil
end

local function rollAura(config: any, tier: any, rng: () -> number): string
	if rng() >= (tier.auraChance or 0) then
		return ""
	end
	local rows = {}
	for auraId, weight in config.EggTiers.auraWeights do
		table.insert(rows, { id = auraId, weight = weight, luckExponent = 0 })
	end
	table.sort(rows, function(a, b)
		return a.id < b.id
	end)
	return RNG.roll(rows, 1, rng)
end

-- Abre `count` ovos (chame depois de openDeny == nil). TODO o sorteio acontece
-- aqui, antes de qualquer animação: pular a animação nunca muda o resultado.
-- Devolve a lista de resultados (já colocados no inventário).
function EggRules.open(
	data: any,
	config: any,
	key: string,
	count: number,
	luck: number,
	rng: () -> number,
	makeUid: () -> string,
	now: number
): { any }
	local tier = EggRules.parse(config, key) :: any
	local prepared = EggRules.prepared(config, key)
	local floors = if tier.pity == true then EggRules.pityFloors(config) else nil
	if tier.pity == true and type(data.eggPity) ~= "table" then
		data.eggPity = {}
	end
	local seen = if type(data.dex) == "table" then table.clone(data.dex) else {}
	local lock = if type(config.Trading) == "table" then config.Trading.lockSeconds or 0 else 0
	data.eggBag[key] = EggRules.count(data, key) - count
	if data.eggBag[key] <= 0 then
		data.eggBag[key] = nil
	end
	local results = {}
	for _ = 1, count do
		local result = HatchRoll.roll(
			prepared,
			config.Mutations,
			luck,
			rng,
			if tier.pity == true then data.eggPity else nil,
			floors
		)
		if tier.pity == true and result.pity ~= nil then
			data.eggPity = result.pity
		end
		local slime = {
			uid = makeUid(),
			slimeId = result.slimeId,
			mutations = result.mutations,
			obtainedAt = now,
			auraId = rollAura(config, tier, rng),
			inFlask = true,
			stars = 0,
			ivs = Potential.roll(config, rng, tier.ivFloor or 0),
			tradeLockedUntil = now + lock,
			-- 0.6: veio de item aleatório pago (troca bloqueada onde a política pede).
			paidRandom = if tier.paid == true then true else nil,
		}
		table.insert(data.inventory, slime)
		local isNew = seen[result.slimeId] ~= true
		seen[result.slimeId] = true
		table.insert(results, {
			uid = slime.uid,
			slimeId = slime.slimeId,
			rarityId = result.rarityId,
			auraId = slime.auraId,
			mutations = slime.mutations,
			ivs = slime.ivs,
			ivAverage = Potential.average(slime.ivs),
			isNew = isNew,
		})
	end
	if type(data.stats) == "table" then
		data.stats.eggsOpened = (data.stats.eggsOpened or 0) + count
	end
	return results
end

-- Linhas do painel de ovos (sem chances; essas vão por EggRules.odds).
function EggRules.rows(data: any, config: any): { any }
	local rows = {}
	local bag = if type(data.eggBag) == "table" then data.eggBag else {}
	for key, amount in bag do
		local tier, biomeId = EggRules.parse(config, key)
		if tier ~= nil and type(amount) == "number" and amount > 0 then
			local biome = if biomeId ~= nil then EggRules.biome(config, biomeId) else nil
			table.insert(rows, {
				key = key,
				tierId = tier.id,
				displayName = if biome ~= nil
					then `{tier.displayName} ({biome.displayName})`
					else tier.displayName,
				amount = amount,
				color = tier.color,
				spots = tier.spots,
				paid = tier.paid == true,
				order = table.find(config.EggTiers.order, tier.id) or 99,
				biomeOrder = if biome ~= nil then biome.order else 0,
			})
		end
	end
	table.sort(rows, function(a, b)
		if a.order ~= b.order then
			return a.order > b.order
		end
		if a.biomeOrder ~= b.biomeOrder then
			return a.biomeOrder > b.biomeOrder
		end
		return a.key < b.key
	end)
	return rows
end

return EggRules
