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
local Fusion = require(Shared:WaitForChild("Fusion")) :: any
local SkillRules = require(Shared:WaitForChild("SkillRules")) :: any
local Nickname = require(Shared:WaitForChild("Nickname")) :: any
local Breeding = require(Shared:WaitForChild("Breeding")) :: any
local Trade = require(Shared:WaitForChild("Trade")) :: any
local Passes = require(Shared:WaitForChild("Passes")) :: any
local Potential = require(Shared:WaitForChild("Potential")) :: any
local Quests = require(Shared:WaitForChild("Quests")) :: any
local Dex = require(Shared:WaitForChild("Dex")) :: any
local PlayerLevel = require(Shared:WaitForChild("PlayerLevel")) :: any
local TravelRules = require(Shared:WaitForChild("TravelRules")) :: any
local TrainerRules = require(Shared:WaitForChild("TrainerRules")) :: any
local EggRules = require(Shared:WaitForChild("EggRules")) :: any
local SellRules = require(Shared:WaitForChild("SellRules")) :: any
local Reroll = require(Shared:WaitForChild("Reroll")) :: any
local Compliance = require(Shared:WaitForChild("Compliance")) :: any
local LabUpgrades = require(Shared:WaitForChild("LabUpgrades")) :: any
local Storage = require(Shared:WaitForChild("Storage")) :: any
local GunRules = require(Shared:WaitForChild("GunRules")) :: any
local ZoneGate = require(Shared:WaitForChild("ZoneGate")) :: any
local Hints = require(Shared:WaitForChild("Hints")) :: any
local WildRare = require(Shared:WaitForChild("WildRare")) :: any
local ChargeShop = require(Shared:WaitForChild("ChargeShop")) :: any
local RareHunt = require(Shared:WaitForChild("RareHunt")) :: any
local Rankings = require(Shared:WaitForChild("Rankings")) :: any

local Snapshot = {}

-- Rodada 10 (5c): melhorias do laboratório e Tônico de Sorte.
function Snapshot.labUpgrades(data: any, config: any, now: number): any
	local rules = config.LabUpgrades
	if type(rules) ~= "table" then
		return nil
	end
	local playerLevel = PlayerLevel.of(data, config)
	local rows = {}
	for _, upgrade in rules.upgrades do
		local level = LabUpgrades.level(data, upgrade.id)
		local total = upgrade.effectPerLevel * level
		local effectText = if upgrade.id == "armazem"
			then `+{total} espaços`
			elseif upgrade.id == "incubadora" then `-{math.floor(total * 100 + 0.5)}% no tempo`
			else `+{(string.format("%.1f", total * 100):gsub("%.0$", ""):gsub("%.", ","))}%`
		table.insert(rows, {
			id = upgrade.id,
			displayName = upgrade.displayName,
			description = upgrade.description,
			level = level,
			maxLevel = upgrade.maxLevel,
			cost = LabUpgrades.cost(config, upgrade.id, level),
			requiredLevel = LabUpgrades.requiredLevel(config, upgrade.id, level + 1),
			effectText = effectText,
		})
	end
	local tonic = rules.tonic
	return {
		upgrades = rows,
		tonic = if tonic ~= nil
			then {
				displayName = tonic.displayName,
				description = tonic.description,
				cost = LabUpgrades.tonicCost(config, playerLevel),
				minLevel = tonic.minLevel,
				seconds = LabUpgrades.tonicSeconds(data, now),
			}
			else nil,
	}
end

-- Rodada 6: Potencial (IV) de um slime: nota, IV e valor efetivo de cada atributo
-- e o custo do próximo treino com moedas.
-- Rodada 9 (auditoria, conformidade): produto com cargas mostra a chance de
-- captura de cada carga já no cartão da loja, antes da compra. Rodada 10 (S12):
-- vale para todo produto com cargas, mesmo fora da lista de aleatórios pagos.
local function productDescription(config: any, product: any): string
	local text = Receipts.describe(product, config.chargesById, config.cosmeticsById)
	local seen = {}
	for _, grant in product.grants or {} do
		if not seen[grant.chargeId] then
			seen[grant.chargeId] = true
			text ..= " | " .. Capture.oddsText(config, grant.chargeId)
		end
	end
	return text
end

local function potentialInfo(
	config: any,
	slime: any,
	definition: any,
	mutations: { string },
	stars: number
): any
	local ivs = Potential.of(slime)
	local stats = Power.effectiveStats(
		definition.baseStats,
		0,
		definition.rarityId,
		mutations,
		config,
		stars,
		ivs
	)
	local grade = Potential.grade(config, ivs)
	local cap = Potential.trainCap(config)
	local rows = {}
	for _, stat in Potential.STATS do
		table.insert(rows, {
			id = stat,
			name = config.Potential.names[stat],
			short = config.Potential.short[stat],
			iv = ivs[stat],
			value = math.floor((stats[stat] or 0) + 0.5),
			trainCost = if ivs[stat] < cap
				then Potential.trainCost(config, definition.rarityId, ivs[stat])
				else 0,
		})
	end
	return {
		grade = grade,
		gradeColor = config.Potential.gradeColors[grade] or { 255, 255, 255 },
		average = math.floor(Potential.average(ivs) + 0.5),
		ivs = ivs,
		stats = rows,
	}
end

-- Regras e estado do treino (Estação de Treino).
local function trainingInfo(data: any, config: any, now: number): any
	local rules = config.Potential.training
	local turbo = config.devProductsById.treino_turbo
	local state = if type(data.training) == "table" then data.training else {}
	return {
		cap = rules.trainCap,
		coinGain = rules.coins.gain,
		robuxGain = rules.robux.gain,
		dailySessions = rules.coins.dailySessions,
		sessionsLeft = math.max(0, rules.coins.dailySessions - Potential.sessionsToday(data, now)),
		cooldownLeft = if type(state.readyAt) == "number"
			then math.max(0, state.readyAt - now)
			else 0,
		cooldownSeconds = rules.coins.cooldownSeconds,
		credits = if type(data.trainingCredits) == "number" then data.trainingCredits else 0,
		turboProductId = if turbo ~= nil then turbo.productId else 0,
		turboRobux = if turbo ~= nil then turbo.robuxLabel or 0 else 0,
		bonusAtMax = config.Potential.bonusAtMax,
	}
end

local function badgeRows(data: any, config: any): { any }
	local rows = {}
	local owned = if type(data.badges) == "table" then data.badges else {}
	for _, badge in config.Badges do
		table.insert(rows, {
			id = badge.id,
			name = badge.displayName,
			description = badge.description or "",
			earnedAt = if type(owned[badge.id]) == "number" then owned[badge.id] else 0,
		})
	end
	for _, trainer in config.Trainers do
		table.insert(rows, {
			id = trainer.id,
			name = trainer.badgeName,
			description = `Vença {trainer.displayName} ({trainer.title}).`,
			earnedAt = if type(owned[trainer.id]) == "number" then owned[trainer.id] else 0,
			trainer = true,
		})
	end
	return rows
end

local function passRows(data: any, config: any, seasonalId: string?): { any }
	local rows = {}
	for _, pass in Passes.list(config) do
		-- Rodada 7: passe sazonal só aparece durante o evento (ou para quem tem).
		local hidden = pass.seasonalId ~= nil
			and pass.seasonalId ~= seasonalId
			and not Passes.owns(data, pass.id)
		if hidden then
			continue
		end
		table.insert(rows, {
			id = pass.id,
			displayName = pass.displayName,
			description = pass.description,
			robuxLabel = pass.robuxLabel or 0,
			gamePassId = pass.gamePassId or 0,
			owned = Passes.owns(data, pass.id),
		})
	end
	return rows
end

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

-- Rodada 17: pity de choca por ovo. Cache do ovo preparado por config.
local coinEggCache: { [any]: { [string]: any } } = setmetatable({}, { __mode = "k" }) :: any

local function eggPityRows(data: any, config: any, egg: any): { any }
	local cache = coinEggCache[config]
	if cache == nil then
		cache = { floors = HatchRoll.coinFloors(config) }
		coinEggCache[config] = cache
	end
	local eggPrepared = cache[egg.id]
	if eggPrepared == nil then
		eggPrepared = HatchRoll.prepareCoinEgg(config, egg)
		cache[egg.id] = eggPrepared
	end
	local byEgg = if type(data.hatchPityByEgg) == "table" then data.hatchPityByEgg else {}
	local counters = if type(byEgg[egg.id]) == "table" then byEgg[egg.id] else nil
	local rows = {}
	for _, row in HatchRoll.pityRowsFor(eggPrepared, cache.floors, counters) do
		local rarity = config.raritiesById[row.rarityId]
		table.insert(rows, {
			rarityId = row.rarityId,
			rarityName = if rarity ~= nil then rarity.displayName else row.rarityId,
			at = row.at,
			left = row.left,
		})
	end
	return rows
end

-- Golpes do slime: os 3 do elemento, com "aprendido" e quantas estrelas faltam.
local function skillRows(config: any, elementId: string, rarityId: string, stars: number): { any }
	local rows = {}
	local kit = config.skillsByElement[elementId]
	if kit == nil then
		return rows
	end
	local missing = SkillRules.missingPoints(config, rarityId, stars)
	for _, kind in SkillRules.KINDS do
		local skill = kit[kind]
		if skill ~= nil then
			table.insert(rows, {
				id = skill.id,
				name = skill.displayName,
				kind = kind,
				kindName = SkillRules.KIND_NAMES[kind],
				power = skill.power,
				cooldown = skill.cooldown,
				description = skill.description,
				effectText = SkillRules.effectText(config, skill.effect),
				learned = missing[kind] == 0,
				starsMissing = missing[kind],
			})
		end
	end
	return rows
end

-- Dados da fusão de um slime: parceiros, custo, faixa Robux e antes/depois.
local function fusionInfo(data: any, config: any, slime: any): any
	local stars = Fusion.starsOf(slime)
	local maxStars = Fusion.maxStars(config)
	if stars >= maxStars then
		return { maxed = true, partners = {}, cost = 0 }
	end
	local coins, bracket = Fusion.quote(data, config, slime.uid)
	return {
		maxed = false,
		partners = Fusion.partners(data, config, slime.uid),
		cost = coins,
		affordable = type(data.coins) == "number" and data.coins >= coins,
		hasCredit = Fusion.creditFor(data, config, coins) ~= nil,
		bracketId = if bracket ~= nil then bracket.id else "",
		bracketName = if bracket ~= nil then bracket.displayName else "",
		robuxLabel = if bracket ~= nil then bracket.robuxLabel else "",
		productKey = if bracket ~= nil then bracket.productKey else "",
		preview = Fusion.preview(config, slime),
	}
end

function Snapshot.starsText(stars: number, maxStars: number): string
	return string.rep("★", stars) .. string.rep("☆", math.max(0, maxStars - stars))
end

local MATERIAL_NAMES: { [string]: string } = {
	nucleo_magma = "Núcleo de Magma",
	perola_lodo = "Pérola do Lodo",
	cristal_ancestral = "Cristal Ancestral",
}

-- Rodada 12: Depósito (linhas leves para o Armazém e a venda).
function Snapshot.depot(data: any, config: any, now: number): { any }
	local rows = {}
	for _, slime in (if type(data.depot) == "table" then data.depot else {}) do
		local definition = config.slimesById[slime.slimeId]
		local rarity = if definition ~= nil then config.raritiesById[definition.rarityId] else nil
		local element = if definition ~= nil then config.elementsById[definition.elementId] else nil
		local stars = Fusion.starsOf(slime)
		table.insert(rows, {
			uid = slime.uid,
			slimeId = slime.slimeId,
			displayName = if definition ~= nil then definition.displayName else slime.slimeId,
			label = Nickname.display(
				slime,
				if definition ~= nil then definition.displayName else slime.slimeId
			),
			elementId = if definition ~= nil then definition.elementId else "",
			elementName = if element ~= nil then element.displayName else "",
			secondaryElementId = if definition ~= nil
				then definition.secondaryElementId or ""
				else "",
			rarityId = if definition ~= nil then definition.rarityId else "",
			rarityName = if rarity ~= nil then rarity.displayName else "",
			rarityOrder = if rarity ~= nil then rarity.order else 0,
			rarityColor = if rarity ~= nil then rarity.color else { 255, 255, 255 },
			stars = stars,
			starsText = Snapshot.starsText(stars, Fusion.maxStars(config)),
			ivAverage = Potential.average(Potential.of(slime)),
			auraId = if type(slime.auraId) == "string" then slime.auraId else "",
			favorite = slime.favorite == true,
			locked = slime.locked == true,
			inDepot = true,
			visual = CosmeticRules.visual(slime, data, config),
			sellPrice = if definition ~= nil
				then SellRules.price(config, slime, PlayerLevel.of(data, config))
				else 0,
			sellWarn = definition ~= nil and SellRules.needsWarning(config, slime),
			sellDeny = SellRules.slimeDeny(data, slime, now, nil) or "",
		})
	end
	return rows
end

-- Rodada 12: espaço (contador da HUD, Armazém, aviso de cheio).
function Snapshot.storage(data: any, config: any, playerLevel: number): any
	local used = Storage.used(data)
	local max = tonumber(data.maxSlots) or 0
	local nextLevel = nil
	local current = Storage.levelSlots(config, playerLevel)
	for level = playerLevel + 1, playerLevel + 20 do
		if Storage.levelSlots(config, level) > current then
			nextLevel = level
			break
		end
	end
	local armazemLevel = LabUpgrades.level(data, "armazem")
	return {
		used = used,
		max = max,
		state = Storage.fillState(config, used, max),
		depotUsed = Storage.depotUsed(data),
		depotMax = Storage.depotMax(config),
		levelSlots = current,
		nextLevelSlot = nextLevel,
		armazemCost = LabUpgrades.cost(config, "armazem", armazemLevel),
		armazemDeny = LabUpgrades.deny(data, config, "armazem", playerLevel),
	}
end

-- Rodada 12: melhorias da pistola (Precisão, Alcance, Aspiração rápida).
function Snapshot.gun(data: any, config: any, playerLevel: number): any
	local rows = {}
	for _, track in GunRules.TRACKS do
		local rules = config.Gun[track]
		local level = GunRules.level(data, track)
		local cost = GunRules.upgradeCost(config, track, level)
		table.insert(rows, {
			id = track,
			displayName = rules.displayName,
			level = level,
			maxLevel = rules.maxLevel,
			cost = cost or 0,
			levelNeeded = if cost ~= nil
				then GunRules.upgradeLevelNeeded(config, track, level)
				else 0,
			deny = GunRules.upgradeDeny(data, config, track, playerLevel) or "",
		})
	end
	return {
		range = GunRules.range(config, data),
		aspireSeconds = GunRules.aspireSeconds(config, data),
		tracks = rows,
	}
end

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
		-- Rodada 12: dica única (zonas por nível, laboratório quase cheio).
		hint = Hints.next(data, config),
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
			-- Rodada 12: Lendário/Mítico do bioma pelo modelo shiny (por nascimento,
			-- sozinho no bioma e sem sorte extra).
			local chances = WildRare.chances(config, {})
			for _, rarityId in WildRare.RARITIES do
				local pool = WildRare.pool(config, biome, rarityId)
				local rarity = config.raritiesById[rarityId]
				for _, slimeId in pool do
					local slime = config.slimesById[slimeId]
					table.insert(rows, {
						displayName = if slime ~= nil then slime.displayName else slimeId,
						rarityName = rarity.displayName,
						rarityColor = rarity.color,
						probability = chances[rarityId] / #pool,
						superRare = true,
					})
				end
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
				requiredLevel = config.PlayerLevel.zoneLevels[biome.order] or 1,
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
				respawnSeconds = boss.boss.respawnSeconds,
				capturable = false,
				drops = dropRows(boss.drops, luck),
			}
		end
		table.insert(result, entry)
	end
	return result
end

-- Rodada 14: progresso individual do jogador com Lendário/Mítico selvagens:
-- derrotas até o próximo garantido (anti-azar) e tentativas até a captura
-- garantida (pity). Não muda o perfil.
function Snapshot.rareHunt(data: any, config: any): any
	local rows = {}
	local hunt = if type(data.rareHunt) == "table" then data.rareHunt else {}
	local pity = if type(data.capturePity) == "table" then data.capturePity else {}
	for _, rarityId in { "Lendario", "Mitico" } do
		local limit = RareHunt.threshold(config, rarityId) or 0
		local pityAt = Capture.pityAt(config, rarityId, true) or 0
		local rarity = config.raritiesById[rarityId]
		table.insert(rows, {
			rarityId = rarityId,
			rarityName = if rarity ~= nil then rarity.displayName else rarityId,
			spawnLeft = math.max(0, limit - (tonumber(hunt[rarityId]) or 0)),
			spawnEvery = limit,
			-- Rodada 17: ou em N minutos de caça ativa (o que vier primeiro).
			minutesLeft = RareHunt.minutesLeft(data, config, rarityId),
			captureLeft = math.max(
				1,
				pityAt - (tonumber(pity[Capture.pityKey(rarityId, true)]) or 0)
			),
			captureAt = pityAt,
		})
	end
	return rows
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
		-- Rodada 12: modelo shiny e captura própria do super raro.
		wildRare = {
			legendary = config.Hunting.wildRare.chance.Lendario,
			mythic = config.Hunting.wildRare.chance.Mitico,
			hiddenMult = config.Hunting.wildRare.hiddenMult,
			legendaryCapture = (superRare.captureBase or {}).Lendario,
			mythicCapture = (superRare.captureBase or {}).Mitico,
			legendaryPity = (superRare.capturePity or {}).Lendario,
			mythicPity = (superRare.capturePity or {}).Mitico,
			-- Rodada 14: anti-azar e reserva.
			legendaryEvery = (config.Hunting.wildRare.antiAzar or {}).Lendario,
			mythicEvery = (config.Hunting.wildRare.antiAzar or {}).Mitico,
			reserveSeconds = config.Hunting.wildRare.reserveSeconds,
		},
		stunSeconds = config.Hunting.stunSeconds,
		throwsPerFight = config.Hunting.throwsPerFight or 1,
		rarities = rarities,
	}
end

function Snapshot.cosmetics(data: any, config: any): { any }
	local list = {}
	for _, item in config.Cosmetics do
		-- Rodada 8: o catálogo novo vai pelo remote CosmeticShopState (leve).
		if item.catalog == true then
			continue
		end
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

-- Regras e créditos da fusão (painel Fusão).
function Snapshot.fusion(data: any, config: any): any
	local brackets = {}
	local credits = if type(data.fusionCredits) == "table" then data.fusionCredits else {}
	for _, bracket in config.Fusion.robuxBrackets do
		local product = config.devProductsById[bracket.productKey]
		table.insert(brackets, {
			id = bracket.id,
			displayName = bracket.displayName,
			maxCoins = bracket.maxCoins,
			robuxLabel = bracket.robuxLabel,
			productKey = bracket.productKey,
			productId = if product ~= nil then product.productId else 0,
			credits = if type(credits[bracket.id]) == "number" then credits[bracket.id] else 0,
		})
	end
	local rarities = {}
	for _, rarity in config.Rarities do
		local entry = config.Fusion.byRarity[rarity.id]
		if entry ~= nil then
			table.insert(rarities, {
				rarityName = rarity.displayName,
				rarityColor = rarity.color,
				statPerStar = entry.statPerStar,
				baseCost = entry.baseCost,
			})
		end
	end
	local pending = data.pendingFusion
	return {
		maxStars = config.Fusion.maxStars,
		brackets = brackets,
		rarities = rarities,
		pending = if type(pending) == "table"
			then { a = pending.a, b = pending.b, bracketId = pending.bracketId }
			else nil,
	}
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

-- Rodada 5 ---------------------------------------------------------------------

local function speciesName(config: any, slimeId: string): string
	local definition = config.slimesById[slimeId]
	return if definition ~= nil then definition.displayName else slimeId
end

-- Slimedex: todas as espécies (72 + mutantes), vistas ou não.
function Snapshot.dex(data: any, config: any): any
	local seen = if type(data.dex) == "table" then data.dex else {}
	local rows = {}
	local count = 0
	-- Rodada 6: melhor Potencial (média dos IVs) que você tem de cada espécie.
	local best: { [string]: number } = {}
	for _, owned in data.inventory or {} do
		local average = Potential.average(Potential.of(owned))
		if best[owned.slimeId] == nil or average > best[owned.slimeId] then
			best[owned.slimeId] = average
		end
	end
	for _, slime in config.AllSlimes do
		local element = config.elementsById[slime.elementId]
		local second = if slime.secondaryElementId ~= nil
			then config.elementsById[slime.secondaryElementId]
			else nil
		local rarity = config.raritiesById[slime.rarityId]
		local wasSeen = seen[slime.id] == true
		if wasSeen then
			count += 1
		end
		table.insert(rows, {
			slimeId = slime.id,
			displayName = slime.displayName,
			elementId = slime.elementId,
			elementName = if element ~= nil then element.displayName else slime.elementId,
			elementOrder = if element ~= nil then element.order else 99,
			secondaryName = if second ~= nil then second.displayName else "",
			secondaryElementId = slime.secondaryElementId or "",
			-- Rodada 7: espécie de evento sazonal (categoria "Eventos" na Slimedex).
			eventId = slime.eventId or "",
			rarityName = if rarity ~= nil then rarity.displayName else slime.rarityId,
			rarityColor = if rarity ~= nil then rarity.color else { 255, 255, 255 },
			rarityOrder = if rarity ~= nil then rarity.order else 0,
			mutant = slime.mutant == true,
			description = slime.description or "",
			seen = wasSeen,
			bestGrade = if best[slime.id] ~= nil
				then Potential.gradeOfAverage(config, best[slime.id])
				else "",
		})
	end
	return { rows = rows, seen = count, total = #rows }
end

-- Laboratório de Mutação (rodada 8): estado atual + regras para a UI. As chances
-- de uma mistura são calculadas no cliente com shared/Breeding (mesma fórmula
-- do sorteio) a partir de `breedInput` de cada slime.
function Snapshot.incubator(data: any, config: any, now: number, mods: any): any
	local incubator = data.incubator
	local rules = config.Breeding
	local result: any = {
		busy = type(incubator) == "table",
		skips = if type(data.incubatorSkips) == "number" then data.incubatorSkips else 0,
		skipProductKey = rules.skipProductKey,
		skipProductId = 0,
		mutantChance = rules.mutantChance,
		auraChance = rules.auraChance,
		minInputs = rules.minInputs,
		maxInputs = rules.maxInputs,
		mods = mods,
	}
	local product = config.devProductsById[rules.skipProductKey or ""]
	if product ~= nil then
		result.skipProductId = product.productId
	end
	local rows = {}
	for _, rarity in config.Rarities do
		local entry = rules.byRarity[rarity.id]
		if entry ~= nil then
			table.insert(rows, {
				rarityId = rarity.id,
				rarityName = rarity.displayName,
				rarityColor = rarity.color,
				seconds = entry.seconds,
				cooldown = entry.resultCooldown,
				cost = entry.cost,
			})
		end
	end
	result.rules = rows
	if type(incubator) == "table" then
		result.readyAt = incubator.readyAt
		result.secondsLeft = math.max(0, incubator.readyAt - now)
		result.total = math.max(1, incubator.readyAt - (incubator.startedAt or incubator.readyAt))
		result.ready = incubator.readyAt <= now
		local names = {}
		for _, input in if type(incubator.inputs) == "table" then incubator.inputs else {} do
			local def = config.slimesById[input.slimeId]
			table.insert(names, if def ~= nil then def.displayName else tostring(input.slimeId))
		end
		result.parentNames = names
	end
	return result
end

-- Rodada 8: ovos por tier, pity, Ovo de Chefe do dia e chances (tela "Chances").
function Snapshot.eggTiers(data: any, config: any, luck: number, now: number): any
	local rows = EggRules.rows(data, config)
	local odds = {}
	for _, row in rows do
		odds[row.key] = EggRules.odds(config, row.key, luck)
	end
	local premiumKey = EggRules.key("premium")
	if odds[premiumKey] == nil then
		odds[premiumKey] = EggRules.odds(config, premiumKey, luck)
	end
	local chefeKey = EggRules.key("chefe")
	if odds[chefeKey] == nil then
		odds[chefeKey] = EggRules.odds(config, chefeKey, luck)
	end
	local bosses = {}
	for _, encounter in config.Encounters do
		if encounter.kind == "boss" then
			table.insert(bosses, {
				id = encounter.id,
				displayName = encounter.displayName,
				ready = EggRules.bossEggReady(data, encounter.id, now),
			})
		end
	end
	return {
		rows = rows,
		odds = odds,
		pity = EggRules.pityRows(data, config),
		used = EggRules.bagUsed(data, config),
		max = EggRules.bagMax(data, config),
		expandCost = EggRules.expandCost(data, config) or 0,
		counts = config.EggTiers.openCounts,
		bosses = bosses,
		nextResetIn = 86400 - (now % 86400),
		premiumKey = premiumKey,
	}
end

-- Rodada 8: política do jogador (PolicyService) e o que a loja pode oferecer.
function Snapshot.policy(config: any, policy: any): any
	local value = if type(policy) == "table" then policy else Compliance.fromPolicyInfo(config, nil)
	local offers = {}
	for _, product in config.DevProducts do
		offers[product.id] = Compliance.canOffer(config, value, product.id)
	end
	local choices = {}
	for _, slimeId in Compliance.directSlimeChoices(config, EggRules.pool(config, "chefe", nil)) do
		local def = config.slimesById[slimeId]
		if def ~= nil then
			table.insert(choices, {
				slimeId = slimeId,
				displayName = def.displayName,
				elementId = def.elementId,
				rarityId = def.rarityId,
			})
		end
	end
	return {
		paidRandomRestricted = value.paidRandomRestricted == true,
		paidTradingAllowed = value.paidTradingAllowed ~= false,
		offers = offers,
		directChoices = choices,
	}
end

-- Últimas trocas (só para mostrar ao próprio jogador).
local function tradeLogRows(data: any, config: any): { any }
	local rows = {}
	if type(data.tradeLog) ~= "table" then
		return rows
	end
	for index, entry in data.tradeLog do
		if index > 10 then
			break
		end
		local function side(offer: any): string
			local parts = {}
			if type(offer) == "table" then
				if (offer.coins or 0) > 0 then
					table.insert(parts, `{offer.coins} moedas`)
				end
				for _, slime in offer.slimes or {} do
					table.insert(parts, speciesName(config, slime.slimeId))
				end
			end
			return if #parts > 0 then table.concat(parts, ", ") else "nada"
		end
		table.insert(rows, {
			at = entry.at,
			with = entry.with,
			gave = side(entry.gave),
			got = side(entry.got),
			fee = entry.fee or 0,
		})
	end
	return rows
end

-- Rodada 16: relógio adiantado só no teste do Studio (StudioDebug "rankingClock").
function Snapshot.rankingClockOffset(): number
	local ok, offset = pcall(function()
		return game:GetService("ReplicatedStorage"):GetAttribute("RankingClockOffset")
	end)
	return if ok and type(offset) == "number" then offset else 0
end

-- Rodada 16: { mine = { [boardId] = valor }, prize = { { b, p } }, podiums }.
function Snapshot.ranking(data: any, config: any, now: number): any
	local mine = {}
	local rules = config.Leaderboards or {}
	for _, list in { rules.boards or {}, rules.weekly or {} } do
		for _, board in list do
			mine[board.id] = Rankings.valueOf(board.id, data, config, now)
		end
	end
	local prize = if type(data.weeklyPrize) == "table" then data.weeklyPrize else {}
	return {
		mine = mine,
		prize = Rankings.activePrize(data, config, now),
		podiums = Rankings.sane(prize.podiums),
	}
end

function Snapshot.build(data: any, config: any, luck: number, _pending: any, extras: any): any
	local now = os.time()
	local extraEarly = if type(extras) == "table" then extras else {}
	local teamSize = Passes.teamSize(data, config)
	-- Rodada 7: só lutam os slimes liberados pelo nível do jogador.
	local playerLevel = PlayerLevel.of(data, config)
	local eligible = {}
	for _, slime in data.inventory do
		if PlayerLevel.canBattle(data, config, slime) then
			table.insert(eligible, slime)
		end
	end
	local fighters = Team.resolve(eligible, data.team, teamSize)
	local explicitTeam = if type(data.team) == "table" then data.team else {}
	local placed = if type(data.shelf) == "table" then data.shelf else {}
	local fighterUids = {}
	for _, slime in fighters do
		table.insert(fighterUids, slime.uid)
	end

	local inventory = {}
	local byUid: { [string]: any } = {}
	for _, slime in data.inventory do
		local definition = config.slimesById[slime.slimeId]
		local rarity = if definition ~= nil then config.raritiesById[definition.rarityId] else nil
		local element = if definition ~= nil then config.elementsById[definition.elementId] else nil
		local aura = if type(slime.auraId) == "string" then config.aurasById[slime.auraId] else nil
		local mutations = if type(slime.mutations) == "table" then slime.mutations else {}
		local poder = 0
		local stars = Fusion.starsOf(slime)
		local potential = nil
		if definition ~= nil then
			poder = Power.of(
				definition.baseStats,
				0,
				definition.rarityId,
				mutations,
				config,
				stars,
				Potential.of(slime)
			)
			potential = potentialInfo(config, slime, definition, mutations, stars)
		end
		local rerollable = definition ~= nil and config.Reroll.rarities[definition.rarityId] == true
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
			stars = stars,
			starsText = Snapshot.starsText(stars, Fusion.maxStars(config)),
			skills = if definition ~= nil
				then skillRows(config, definition.elementId, definition.rarityId, stars)
				else {},
			fusion = fusionInfo(data, config, slime),
			-- Rodada 5.
			nickname = if type(slime.nickname) == "string" then slime.nickname else "",
			label = Nickname.display(
				slime,
				if definition ~= nil then definition.displayName else slime.slimeId
			),
			mutant = definition ~= nil and definition.mutant == true,
			tradeLockLeft = Trade.lockLeft(slime, now),
			breedCooldownLeft = if type(slime.breedReadyAt) == "number"
				then math.max(0, slime.breedReadyAt - now)
				else 0,
			incubating = Breeding.isIncubating(data, slime.uid),
			flaskPerMinute = Income.flaskPerMinute(slime, config),
			-- Rodada 6.
			potential = potential,
			grade = if potential ~= nil then potential.grade else "",
			gradeColor = if potential ~= nil then potential.gradeColor else { 255, 255, 255 },
			-- Rodada 7: nível do JOGADOR para pôr no time de batalha, e elementos (ícones).
			teamLevel = PlayerLevel.slimeTeamLevel(config, slime),
			canBattle = PlayerLevel.slimeTeamLevel(config, slime) <= playerLevel,
			secondaryElementId = if definition ~= nil
				then definition.secondaryElementId or ""
				else "",
			-- Rodada 8: bolsa (favorito/cadeado), venda, reroll e entrada da mutação.
			favorite = slime.favorite == true,
			locked = slime.locked == true,
			ivAverage = Potential.average(Potential.of(slime)),
			sellPrice = if definition ~= nil
				then SellRules.price(config, slime, PlayerLevel.of(data, config))
				else 0,
			sellWarn = definition ~= nil and SellRules.needsWarning(config, slime),
			sellDeny = SellRules.slimeDeny(data, slime, now, fighterUids) or "",
			rerollDeny = if rerollable
				then Reroll.randomDeny(data, config, slime.uid, now) or ""
				else "rarity",
			rerollCost = if rerollable then Reroll.cost(config, slime, now) else 0,
			rerollOdds = if rerollable then Reroll.odds(config, slime) else nil,
			breedInput = if definition ~= nil
				then {
					slimeId = slime.slimeId,
					rarityId = definition.rarityId,
					elementId = definition.elementId,
					secondaryElementId = definition.secondaryElementId,
					stars = stars,
					ivAverage = Potential.average(Potential.of(slime)),
					hasAura = type(slime.auraId) == "string" and slime.auraId ~= "",
				}
				else nil,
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
			-- Rodada 17: "Garantido em N" deste ovo (contador só dele).
			pity = eggPityRows(data, config, egg),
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
				stars = row.stars,
				starsText = row.starsText,
				label = row.label,
				flaskPerMinute = row.flaskPerMinute,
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
			requiredLevel = PlayerLevel.chargeLevel(config, charge.id),
			-- Rodada 10: regras da carga especial à vista no cartão.
			ivFloor = Potential.chargeFloor(config, charge.id),
			-- Rodada 13: mercado com moedas. `coinBase` = carga comum de moedas
			-- (Básica/Boa); Super/Mestra são premium (Robux, chefes, missões), mas
			-- também saem por moedas a partir do nível delas.
			coinBase = charge.premium ~= true and (charge.softCost or 0) > 0,
			isPremium = charge.premium == true,
			bundles = (function()
				local list = {}
				for _, amount in ChargeShop.amounts(config) do
					local price = ChargeShop.price(config, charge.id, amount)
					if price ~= nil then
						table.insert(list, { amount = amount, price = price })
					end
				end
				return list
			end)(),
		})
	end
	-- Rodada 13: cargas grátis de emergência (0 cargas e sem moedas).
	local rescueDenial, rescueLeft = ChargeShop.rescueDeny(data, config, os.time())
	local rescueRules = ((config.Economy or {}).chargeShop or {}).rescue or {}
	local chargeShop = {
		lowAt = ((config.Economy or {}).chargeShop or {}).lowAt or 0,
		rescueReady = rescueDenial == nil,
		rescueCooldown = if rescueDenial == "cooldown" then rescueLeft else 0,
		rescueAmount = rescueRules.amount or 0,
		totalCharges = ChargeShop.totalCharges(data),
	}

	local products = {}
	for _, product in config.DevProducts do
		-- Rodada 8: produtos do catálogo de cosméticos ficam no Ateliê (Config).
		if product.catalog == true then
			continue
		end
		table.insert(products, {
			id = product.id,
			displayName = product.displayName,
			productId = product.productId,
			description = productDescription(config, product),
			kind = if type(product.cosmeticIds) == "table" and #product.cosmeticIds > 0
				then "cosmetico"
				else "geral",
			-- Rodada 6.
			category = product.category or "",
			robuxLabel = product.robuxLabel or 0,
			onceOwned = product.onceOnly == true
				and type(data.onceProducts) == "table"
				and data.onceProducts[product.id] == true,
			-- Rodada 11: só cosméticos e o jogador já tem todos.
			owned = Receipts.ownsAllCosmetics(data, product),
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
		incomePerSecond = Income.shelfPerSecond(data, config, extraEarly.flaskMult or 1)
			* (extra.coinMult or Passes.coinMultiplier(data, config))
			* (
				if type(data.afkFarm) == "table" and data.afkFarm.active == true
					then ((config.Engagement or {}).afk or {}).flaskFactor or 1
					else 1
			),
		inventory = inventory,
		team = teamUids,
		teamExplicit = #explicitTeam > 0,
		teamSize = teamSize,
		eggs = eggs,
		mutationOdds = mutationOdds,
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
		shelfMax = Passes.shelfMax(data, config),
		shelfUpgradeCost = if shelfSlots < Passes.shelfMax(data, config)
			then Shelf.upgradeCost(shelfSlots, config.Showcase)
			else 0,
		charges = charges,
		chargeShop = chargeShop,
		products = products,
		items = items,
		tutorial = Snapshot.tutorial(data, config),
		-- Rodada 12.
		depot = Snapshot.depot(data, config, now),
		storage = Snapshot.storage(data, config, playerLevel),
		gun = Snapshot.gun(data, config, playerLevel),
		nextArea = ZoneGate.nextArea(data, config),
		areas = ZoneGate.rows(data, config),
		biomes = Snapshot.biomes(config, luck),
		captureRules = Snapshot.captureRules(config),
		rareHunt = Snapshot.rareHunt(data, config),
		cosmetics = Snapshot.cosmetics(data, config),
		materials = Snapshot.materials(data),
		encounters = encounters,
		fusion = Snapshot.fusion(data, config),
		-- Rodada 5.
		dex = Snapshot.dex(data, config),
		incubator = Snapshot.incubator(data, config, now, extraEarly.breedingMods),
		flaskPending = if type(data.flaskPending) == "number" then data.flaskPending else 0,
		flaskOfflineFactor = config.Flasks.offlineFactor,
		flaskOfflineHours = (config.Flasks.offlineCapSeconds or 0) / 3600,
		flaskMult = extraEarly.flaskMult or 1,
		nicknameMax = config.Nicknames.maxLength,
		trading = {
			feeRate = config.Trading.feeRate,
			lockHours = (config.Trading.lockSeconds or 0) / 3600,
			minAccountAgeDays = config.Trading.minAccountAgeDays,
			maxSlimes = config.Trading.maxSlimesPerSide,
			log = tradeLogRows(data, config),
		},
		-- Rodada 6.
		training = trainingInfo(data, config, now),
		missions = Quests.rows(data, config, now),
		dexRewards = Dex.rows(data, config),
		trainers = TrainerRules.rows(data, config, now),
		badges = badgeRows(data, config),
		titles = if type(data.titles) == "table" then table.clone(data.titles) else {},
		activeTitle = if type(data.activeTitle) == "string" then data.activeTitle else "",
		passes = passRows(data, config, extra.seasonalId),
		-- Rodada 7: evento sazonal ativo (painel Natal) ou nil.
		seasonal = extra.seasonal,
		vip = Passes.isVip(data, config),
		coinMultiplier = extra.coinMult or Passes.coinMultiplier(data, config),
		-- Rodada 10: bônus de moedas (amigos, Premium, passes), farm AFK, favorito.
		coinBonus = extra.coinBonus or {},
		coinBonusCap = (config.Engagement or {}).coinBonus,
		friendsInServer = extra.friendsInServer or 0,
		premium = extra.premium == true,
		farm = extra.farm,
		labUpgrades = Snapshot.labUpgrades(data, config, now),
		engagement = {
			favoritePrompted = data.favoritePrompted == true,
			notifyPrompted = data.notifyPrompted == true,
		},
		group = {
			active = (config.Monetization.group.groupId or 0) > 0,
			groupId = config.Monetization.group.groupId or 0,
			claimed = data.groupRewardClaimed == true,
			rewardText = extraEarly.groupRewardText or "",
			luckBonus = config.Monetization.group.luckBonus or 0,
		},
		settings = if type(data.settings) == "table"
			then table.clone(data.settings)
			else { sound = true, music = true, lowGraphics = false },
		serverLuckSeconds = extraEarly.serverLuckSeconds or 0,
		serverLuckBy = extraEarly.serverLuckBy or "",
		potentialRules = {
			names = config.Potential.names,
			short = config.Potential.short,
			stats = Potential.STATS,
			bonusAtMax = config.Potential.bonusAtMax,
			grades = config.Potential.grades,
		},
		-- Rodada 7: nível do jogador (barra do HUD, travas de zona, prateleira).
		level = PlayerLevel.progress(config, data.xp),
		zoneLevels = config.PlayerLevel.zoneLevels,
		shelfNextLevel = PlayerLevel.shelfSlotLevel(config, shelfSlots + 1),
		travel = TravelRules.rows(data, config),
		serverTime = now,
		-- Rodada 16: valores do jogador em cada ranking (linha "Você") e o
		-- prêmio semanal valendo agora.
		ranking = Snapshot.ranking(data, config, now + Snapshot.rankingClockOffset()),
		-- Rodada 8.
		eggTiers = Snapshot.eggTiers(data, config, luck, now),
		policy = Snapshot.policy(config, extra.policy),
		selling = {
			maxBulk = config.Selling.maxBulk,
			lastSpeciesWarn = true,
		},
		reroll = {
			productKey = config.Reroll.productKey,
			credits = if type(data.rerollCredits) == "number" then data.rerollCredits else 0,
		},
		directSlimeCredits = if type(data.directSlimeCredits) == "number"
			then data.directSlimeCredits
			else 0,
		alwaysSkipHatch = type(data.settings) == "table" and data.settings.skipHatch == true,
	}
end

return Snapshot
