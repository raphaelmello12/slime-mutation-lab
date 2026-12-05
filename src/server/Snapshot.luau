--!strict

-- Cópia só de leitura para a UI. Não inclui coinRemainder, lastSeen nem recibos.
-- Toda chance mostrada ao jogador é calculada aqui, com a mesma fórmula do sorteio.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Income = require(Shared:WaitForChild("Income")) :: any
local HatchRules = require(Shared:WaitForChild("HatchRules")) :: any
local HatchRoll = require(Shared:WaitForChild("HatchRoll")) :: any
local Power = require(Shared:WaitForChild("Power")) :: any
local Capture = require(Shared:WaitForChild("Capture")) :: any
local Shelf = require(Shared:WaitForChild("Shelf")) :: any
local Team = require(Shared:WaitForChild("Team")) :: any
local RNG = require(Shared:WaitForChild("RNG")) :: any
local Receipts = require(Shared:WaitForChild("Receipts")) :: any
local Spawning = require(Shared:WaitForChild("Spawning")) :: any
local CosmeticRules = require(Shared:WaitForChild("CosmeticRules")) :: any

local Snapshot = {}

local preparedByEgg: { [string]: any } = {}

local function prepared(egg: any, config: any): any
	local cached = preparedByEgg[egg.id]
	if cached == nil then
		local zone = config.zonesById[egg.zoneId]
		local weights = if zone ~= nil then zone.rarityWeights else nil
		cached = HatchRoll.prepare(egg, config.slimesById, config.Rarities, weights)
		preparedByEgg[egg.id] = cached
	end
	return cached
end

local function mutationNames(mutationIds: { string }, config: any): { string }
	local names: { string } = {}
	for _, mutationId in mutationIds do
		local mutation = config.mutationsById[mutationId]
		table.insert(names, if mutation ~= nil then mutation.displayName else mutationId)
	end
	return names
end

local function eggOdds(egg: any, config: any, luck: number): { any }
	local rows = {}
	for _, rarity in HatchRoll.odds(prepared(egg, config), luck) do
		local definition = config.raritiesById[rarity.id]
		local slimes = {}
		for _, entry in rarity.slimes do
			local slime = config.slimesById[entry.id]
			table.insert(slimes, {
				displayName = if slime ~= nil then slime.displayName else entry.id,
				probability = entry.probability,
			})
		end
		table.insert(rows, {
			rarityId = rarity.id,
			rarityName = if definition ~= nil then definition.displayName else rarity.id,
			rarityColor = if definition ~= nil then definition.color else { 255, 255, 255 },
			probability = rarity.probability,
			slimes = slimes,
		})
	end
	return rows
end

local function pityRows(data: any, config: any): { any }
	local rows = {}
	local counters = if type(data.hatchPity) == "table" then data.hatchPity else {}
	for _, rarity in config.Rarities do
		if type(rarity.hatchPity) == "number" and rarity.hatchPity > 0 then
			local count = counters[rarity.id]
			if type(count) ~= "number" then
				count = 0
			end
			table.insert(rows, {
				rarityName = rarity.displayName,
				at = rarity.hatchPity,
				left = math.max(1, rarity.hatchPity - count),
			})
		end
	end
	return rows
end

local MATERIAL_NAMES: { [string]: string } = {
	nucleo_magma = "Núcleo de Magma",
	perola_lodo = "Pérola do Lodo",
	cristal_ancestral = "Cristal Ancestral",
}

function Snapshot.tutorial(data: any, config: any): any
	local choices = {}
	for _, choice in config.Tutorial.choices do
		local element = config.elementsById[choice.elementId]
		local slime = config.slimesById[choice.slimeId]
		table.insert(choices, {
			elementId = choice.elementId,
			elementName = if element ~= nil then element.displayName else choice.elementId,
			elementColor = if element ~= nil then element.color else nil,
			slimeName = if slime ~= nil then slime.displayName else choice.slimeId,
		})
	end
	local zone = config.biomesById[config.Tutorial.firstZoneId]
	return {
		done = data.tutorialDone == true,
		choices = choices,
		firstZoneId = config.Tutorial.firstZoneId,
		firstZoneName = if zone ~= nil then zone.displayName else "",
		guideSeconds = config.Tutorial.guideSeconds,
	}
end

local function dropRows(drops: { any }, luck: number): { any }
	local rows = {}
	for _, row in RNG.probabilities(drops, luck) do
		local name = row.id
		for _, drop in drops do
			if drop.id == row.id then
				name = drop.displayName
			end
		end
		table.insert(rows, { displayName = name, probability = row.probability })
	end
	return rows
end

-- Chances de spawn por bioma (com os super raros) e dados dos chefes.
local biomeCache: { any }? = nil
function Snapshot.biomes(config: any, luck: number): { any }
	if biomeCache == nil then
		local list = {}
		for _, biome in config.Hunting.biomes do
			local encounter = config.encountersById[biome.encounterId]
			local rows = {}
			for _, odd in Spawning.odds(encounter, config) do
				local slime = config.slimesById[odd.slimeId]
				local rarity = config.raritiesById[slime.rarityId]
				table.insert(rows, {
					displayName = slime.displayName,
					rarityName = rarity.displayName,
					rarityColor = rarity.color,
					probability = odd.probability,
					superRare = odd.superRare,
				})
			end
			local elementNames = {}
			for _, elementId in biome.elementIds do
				local element = config.elementsById[elementId]
				table.insert(
					elementNames,
					if element ~= nil then element.displayName else elementId
				)
			end
			table.insert(list, {
				id = biome.id,
				displayName = biome.displayName,
				order = biome.order,
				level = encounter.level,
				elementNames = elementNames,
				spawns = rows,
				bossEncounterId = biome.bossEncounterId,
			})
		end
		biomeCache = list
	end
	local result = {}
	for _, cached in biomeCache :: { any } do
		local entry = table.clone(cached)
		local boss = config.encountersById[cached.bossEncounterId]
		if boss ~= nil then
			entry.boss = {
				displayName = boss.displayName,
				level = boss.level,
				respawnSeconds = boss.boss.respawnSeconds,
				capturable = false,
				drops = dropRows(boss.drops, luck),
			}
		end
		table.insert(result, entry)
	end
	return result
end

function Snapshot.captureRules(config: any): any
	local rules = config.Combat.capture
	local superRare = config.Hunting.superRare
	local rarities = {}
	for _, rarity in config.Rarities do
		table.insert(rarities, {
			rarityName = rarity.displayName,
			rarityColor = rarity.color,
			base = rarity.captureBase,
		})
	end
	return {
		hpFactorFull = rules.hpFactorFull,
		hpFactorLow = rules.hpFactorLow,
		stunnedFactor = rules.stunnedFactor,
		chanceCap = rules.chanceCap,
		premiumAffectsChance = rules.premiumAffectsChance == true,
		superRareSpawnChance = superRare.spawnChance,
		superRareCaptureMultiplier = superRare.captureMultiplier,
		stunSeconds = config.Hunting.stunSeconds,
		rarities = rarities,
	}
end

function Snapshot.cosmetics(data: any, config: any): { any }
	local list = {}
	for _, item in config.Cosmetics do
		local product = if item.productKey ~= ""
			then config.devProductsById[item.productKey]
			else nil
		table.insert(list, {
			id = item.id,
			displayName = item.displayName,
			slot = item.slot,
			slotName = CosmeticRules.SLOT_NAMES[item.slot] or item.slot,
			source = item.source,
			coins = item.coins,
			robuxLabel = item.robuxLabel,
			productId = if product ~= nil then product.productId else 0,
			productKey = item.productKey,
			description = item.description,
			owned = CosmeticRules.owns(data, item.id),
		})
	end
	return list
end

function Snapshot.materials(data: any): { any }
	local list = {}
	if type(data.materials) == "table" then
		for materialId, amount in data.materials do
			if type(amount) == "number" and amount > 0 then
				table.insert(list, {
					id = materialId,
					displayName = MATERIAL_NAMES[materialId] or materialId,
					amount = amount,
				})
			end
		end
	end
	return list
end

function Snapshot.build(data: any, config: any, luck: number, _pending: any, extras: any): any
	local teamSize = config.Combat.teamSize
	local fighters = Team.resolve(data.inventory, data.team, teamSize)
	local explicitTeam = if type(data.team) == "table" then data.team else {}
	local placed = if type(data.shelf) == "table" then data.shelf else {}

	local inventory = {}
	local byUid: { [string]: any } = {}
	for _, slime in data.inventory do
		local definition = config.slimesById[slime.slimeId]
		local rarity = if definition ~= nil then config.raritiesById[definition.rarityId] else nil
		local element = if definition ~= nil then config.elementsById[definition.elementId] else nil
		local aura = if type(slime.auraId) == "string" then config.aurasById[slime.auraId] else nil
		local mutations = if type(slime.mutations) == "table" then slime.mutations else {}
		local level = if type(slime.level) == "number" then slime.level else 1
		local poder = 0
		if definition ~= nil then
			poder = Power.of(definition.baseStats, level, definition.rarityId, mutations, config)
		end
		local row = {
			uid = slime.uid,
			slimeId = slime.slimeId,
			displayName = if definition ~= nil then definition.displayName else slime.slimeId,
			elementId = if definition ~= nil then definition.elementId else "",
			elementName = if element ~= nil then element.displayName else "",
			elementColor = if element ~= nil then element.color else nil,
			rarityId = if definition ~= nil then definition.rarityId else "",
			rarityName = if rarity ~= nil then rarity.displayName else "",
			rarityOrder = if rarity ~= nil then rarity.order else 0,
			rarityColor = if rarity ~= nil then rarity.color else { 255, 255, 255 },
			mutations = mutations,
			mutationNames = mutationNames(mutations, config),
			level = level,
			incomePerSecond = Income.slimePerSecond(slime, config.slimesById, config.mutationsById),
			power = poder,
			auraId = if type(slime.auraId) == "string" then slime.auraId else "",
			auraName = if aura ~= nil then aura.displayName else "",
			inFlask = slime.inFlask == true,
			inTeam = table.find(explicitTeam, slime.uid) ~= nil,
			fighting = table.find(fighters, slime) ~= nil,
			onShelf = table.find(placed, slime.uid) ~= nil,
			obtainedAt = if type(slime.obtainedAt) == "number" then slime.obtainedAt else 0,
			visual = CosmeticRules.visual(slime, data, config),
			equipped = CosmeticRules.equippedFor(data, slime.uid),
			rarityAuraName = if definition ~= nil
					and config.rarityAurasByRarity[definition.rarityId] ~= nil
				then config.rarityAurasByRarity[definition.rarityId].displayName
				else "",
		}
		table.insert(inventory, row)
		byUid[slime.uid] = row
	end

	local eggs = {}
	for _, egg in config.Eggs do
		local zone = config.zonesById[egg.zoneId]
		local unlocked = HatchRules.hasZone(data.unlockedZones, egg.zoneId)
		local tokens = 0
		if type(data.eggTokens) == "table" and type(data.eggTokens[egg.id]) == "number" then
			tokens = data.eggTokens[egg.id]
		end
		table.insert(eggs, {
			id = egg.id,
			displayName = egg.displayName,
			cost = egg.cost,
			zoneId = egg.zoneId,
			zoneName = if zone ~= nil then zone.displayName else egg.zoneId,
			unlocked = unlocked,
			tokens = tokens,
			affordable = unlocked and (tokens > 0 or data.coins >= egg.cost),
			odds = if unlocked then eggOdds(egg, config, luck) else {},
		})
	end

	local mutationOdds = {}
	for _, mutation in config.Mutations do
		table.insert(mutationOdds, {
			displayName = mutation.displayName,
			probability = RNG.chance(mutation.chance, luck),
			multiplier = mutation.multiplier,
		})
	end

	local gunLevel = if type(data.gunLevel) == "number"
		then data.gunLevel
		else config.Gun.startLevel
	local shelfSlots = if type(data.shelfSlots) == "number"
		then data.shelfSlots
		else config.Showcase.baseSlots
	local shelf = {}
	for index = 1, shelfSlots do
		local uid = placed[index]
		local row = if type(uid) == "string" then byUid[uid] else nil
		if row == nil or uid == "" then
			table.insert(shelf, { slot = index, empty = true, uid = "" })
		else
			table.insert(shelf, {
				slot = index,
				empty = false,
				uid = uid,
				displayName = row.displayName,
				rarityName = row.rarityName,
				rarityColor = row.rarityColor,
				elementColor = row.elementColor,
				mutationNames = row.mutationNames,
				auraId = row.auraId,
				auraName = row.auraName,
				inFlask = row.inFlask,
				visual = row.visual,
				rarityAuraName = row.rarityAuraName,
			})
		end
	end

	local charges = {}
	for _, charge in config.Charges do
		local owned = 0
		if type(data.charges) == "table" and type(data.charges[charge.id]) == "number" then
			owned = data.charges[charge.id]
		end
		local aura = config.aurasById[charge.auraId]
		table.insert(charges, {
			id = charge.id,
			displayName = charge.displayName,
			owned = owned,
			multiplier = charge.multiplier,
			auraId = charge.auraId,
			auraName = if aura ~= nil then aura.displayName else "",
			softCost = charge.softCost,
			devProductId = charge.devProductId,
			premium = charge.premium == true and config.Combat.capture.premiumAffectsChance ~= true,
		})
	end

	local products = {}
	for _, product in config.DevProducts do
		table.insert(products, {
			id = product.id,
			displayName = product.displayName,
			productId = product.productId,
			description = Receipts.describe(product, config.chargesById, config.cosmeticsById),
			kind = if type(product.cosmeticIds) == "table" and #product.cosmeticIds > 0
				then "cosmetico"
				else "geral",
		})
	end

	local items = {}
	if type(data.catalysts) == "table" then
		for itemId, amount in data.catalysts do
			if type(amount) == "number" and amount > 0 then
				table.insert(items, {
					displayName = "Catalisador de mutação",
					id = itemId,
					amount = amount,
				})
			end
		end
	end

	local encounters = {}
	for _, encounter in config.Encounters do
		table.insert(encounters, {
			id = encounter.id,
			displayName = encounter.displayName,
			kind = encounter.kind,
			zoneId = encounter.zoneId,
			unlocked = HatchRules.hasZone(data.unlockedZones, encounter.zoneId),
			coopPlayers = encounter.coopPlayers,
		})
	end

	local teamUids = {}
	for _, slime in fighters do
		table.insert(teamUids, slime.uid)
	end

	local extra = if type(extras) == "table" then extras else {}
	return {
		coins = data.coins,
		maxSlots = data.maxSlots,
		usedSlots = #data.inventory,
		luck = luck,
		luckBoostSeconds = extra.luckBoostSeconds or 0,
		isStudio = extra.isStudio == true,
		incomePerSecond = Income.perSecond(data.inventory, config.slimesById, config.mutationsById),
		inventory = inventory,
		team = teamUids,
		teamExplicit = #explicitTeam > 0,
		teamSize = teamSize,
		eggs = eggs,
		mutationOdds = mutationOdds,
		hatchPity = pityRows(data, config),
		gunLevel = gunLevel,
		gunMaxLevel = config.Gun.maxLevel,
		gunName = config.Gun.displayName,
		gunBonus = Capture.gunFactor(gunLevel, config.Gun),
		gunNextBonus = Capture.gunFactor(gunLevel + 1, config.Gun),
		gunUpgradeCost = if gunLevel < config.Gun.maxLevel
			then Shelf.gunUpgradeCost(gunLevel, config.Gun)
			else 0,
		shelf = shelf,
		shelfSlots = shelfSlots,
		shelfMax = config.Showcase.maxSlots,
		shelfUpgradeCost = if shelfSlots < config.Showcase.maxSlots
			then Shelf.upgradeCost(shelfSlots, config.Showcase)
			else 0,
		charges = charges,
		products = products,
		items = items,
		tutorial = Snapshot.tutorial(data, config),
		biomes = Snapshot.biomes(config, luck),
		captureRules = Snapshot.captureRules(config),
		cosmetics = Snapshot.cosmetics(data, config),
		materials = Snapshot.materials(data),
		encounters = encounters,
	}
end

return Snapshot
