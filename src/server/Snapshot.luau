--!strict

-- Cópia só de leitura para a UI. Não inclui coinRemainder nem lastSeen.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Income = require(Shared:WaitForChild("Income")) :: any
local HatchRules = require(Shared:WaitForChild("HatchRules")) :: any
local Power = require(Shared:WaitForChild("Power")) :: any
local Capture = require(Shared:WaitForChild("Capture")) :: any
local Shelf = require(Shared:WaitForChild("Shelf")) :: any

local Snapshot = {}

local function mutationNames(mutationIds: { string }, config: any): { string }
	local names: { string } = {}
	for _, mutationId in mutationIds do
		local mutation = config.mutationsById[mutationId]
		table.insert(names, if mutation ~= nil then mutation.displayName else mutationId)
	end
	return names
end

function Snapshot.build(data: any, config: any, luck: number, pending: any): any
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
			rarityId = if definition ~= nil then definition.rarityId else "",
			rarityName = if rarity ~= nil then rarity.displayName else "",
			rarityColor = if rarity ~= nil then rarity.color else { 255, 255, 255 },
			mutations = mutations,
			mutationNames = mutationNames(mutations, config),
			level = level,
			incomePerSecond = Income.slimePerSecond(slime, config.slimesById, config.mutationsById),
			power = poder,
			auraId = if type(slime.auraId) == "string" then slime.auraId else "",
			auraName = if aura ~= nil then aura.displayName else "",
			inFlask = slime.inFlask == true,
		}
		table.insert(inventory, row)
		byUid[slime.uid] = row
	end

	local eggs = {}
	for _, egg in config.Eggs do
		local zone = config.zonesById[egg.zoneId]
		local unlocked = HatchRules.hasZone(data.unlockedZones, egg.zoneId)
		table.insert(eggs, {
			id = egg.id,
			displayName = egg.displayName,
			cost = egg.cost,
			zoneId = egg.zoneId,
			zoneName = if zone ~= nil then zone.displayName else egg.zoneId,
			unlocked = unlocked,
			affordable = unlocked and data.coins >= egg.cost,
		})
	end

	local gunLevel = if type(data.gunLevel) == "number"
		then data.gunLevel
		else config.Gun.startLevel
	local shelfSlots = if type(data.shelfSlots) == "number"
		then data.shelfSlots
		else config.Showcase.baseSlots
	local shelf = {}
	local placed = if type(data.shelf) == "table" then data.shelf else {}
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
				rarityColor = row.rarityColor,
				auraId = row.auraId,
				auraName = row.auraName,
				inFlask = row.inFlask,
			})
		end
	end

	local charges = {}
	for _, charge in config.Charges do
		local owned = 0
		if type(data.charges) == "table" and type(data.charges[charge.id]) == "number" then
			owned = data.charges[charge.id]
		end
		table.insert(charges, {
			id = charge.id,
			displayName = charge.displayName,
			owned = owned,
			multiplier = charge.multiplier,
			auraId = charge.auraId,
			softCost = charge.softCost,
			devProductId = charge.devProductId,
		})
	end

	local pendingCapture = nil
	if type(pending) == "table" then
		local rarity = config.raritiesById[pending.rarityId]
		local definition = config.slimesById[pending.slimeId]
		local pityCount = 0
		if
			type(data.capturePity) == "table"
			and type(data.capturePity[pending.rarityId]) == "number"
		then
			pityCount = data.capturePity[pending.rarityId]
		end
		local chances = {}
		if rarity ~= nil then
			for _, charge in config.Charges do
				local chance = Capture.chance(
					rarity.captureBase,
					charge.multiplier,
					pending.hpFraction,
					luck,
					gunLevel,
					config.Combat,
					config.Gun
				)
				local shown = Capture.displayed(chance, pityCount, rarity.capturePity)
				table.insert(chances, {
					chargeId = charge.id,
					displayName = charge.displayName,
					chance = shown,
					owned = if type(data.charges) == "table"
						then data.charges[charge.id] or 0
						else 0,
				})
			end
		end
		pendingCapture = {
			slimeId = pending.slimeId,
			displayName = if definition ~= nil then definition.displayName else pending.slimeId,
			rarityName = if rarity ~= nil then rarity.displayName else "",
			hpFraction = pending.hpFraction,
			chances = chances,
		}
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

	return {
		coins = data.coins,
		maxSlots = data.maxSlots,
		usedSlots = #data.inventory,
		luck = luck,
		incomePerSecond = Income.perSecond(data.inventory, config.slimesById, config.mutationsById),
		inventory = inventory,
		eggs = eggs,
		powerNote = "Poder",
		gunLevel = gunLevel,
		gunName = config.Gun.displayName,
		gunBonus = Capture.gunFactor(gunLevel, config.Gun),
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
		pendingCapture = pendingCapture,
		encounters = encounters,
	}
end

return Snapshot
