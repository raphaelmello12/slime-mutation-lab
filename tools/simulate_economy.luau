-- Rodada 10 (5c): simulação da economia de moedas do nível 1 ao fim do jogo.
-- `lune run tools/simulate_economy [rodadas=6] [dias=520] [perfil] [modo]`
--   modo "antes" = sem nada da rodada 10 (sem farm, melhorias, tônico, Super/Mestra
--   por moedas, convite/Premium) para comparar com o mesmo modelo.
--
-- Perfis:
--   casual  1 h/dia ativo
--   3h      3 h/dia ativo
--   afk     1 h/dia ativo + 8 h/dia parado na Estação de Farm
--   pagante 3 h/dia + Moedas x2 + VIP, 1 amigo no servidor e Premium
--
-- O nível vem das horas ATIVAS (mesma curva do tools/simulate_xp, que bate as
-- âncoras: nv20 ≈ 20 h, nv50 ≈ 150 h, nv100 ≈ 1.470 h). A zona de caça é a mais
-- alta liberada pelo nível (Config/PlayerLevel.zoneLevels).
--
-- FONTES: derrotas (Drops), frascos online/offline, missões, login, revanche
-- diária dos treinadores, loot de chefe, venda, farm AFK.
-- GASTOS: Carga Básica por arremesso, Super por moedas nos alvos Épicos+, fusão,
-- mutação, treino de IV, expansões (prateleira/pistola/ovos), melhorias do lab,
-- Tônico de Sorte, cosméticos (catálogo FINITO: 2,9 mi de moedas no total).
--
-- Estratégia: gasta no que é útil quando sobra (cada gasto tem uma reserva), em
-- ordem: fusão > mutação > expansões > melhorias > treino > tônico > cosméticos.

local process = require("@lune/process")

local config = require("./load_config")
local Drops = require("../src/shared/Drops")
local Spawning = require("../src/shared/Spawning")
local WildRare = require("../src/shared/WildRare")
local Capture = require("../src/shared/Capture")
local Fusion = require("../src/shared/Fusion")
local EggRules = require("../src/shared/EggRules")
local Breeding = require("../src/shared/Breeding")
local SellRules = require("../src/shared/SellRules")
local Shelf = require("../src/shared/Shelf")
local Potential = require("../src/shared/Potential")
local RNG = require("../src/shared/RNG")
local CoinBonus = require("../src/shared/CoinBonus")
local AfkFarm = require("../src/shared/AfkFarm")
local LabUpgrades = require("../src/shared/LabUpgrades")
-- Rodada 12: melhorias da pistola (alcance, aspirar) e vagas por nível.
local GunRules = require("../src/shared/GunRules")
local Storage = require("../src/shared/Storage")

local runs = tonumber(process.args[1]) or 6
local DAYS = tonumber(process.args[2]) or 520
local onlyProfile = process.args[3]
local mode = process.args[4] or "depois"
local BEFORE = mode == "antes"

local pacing = config.Pacing
-- "antes" = valores da rodada 9 (frascos de Lendário/Mítico antes do ajuste).
if BEFORE then
	config.Flasks.perMinute.Lendario = 90
	config.Flasks.perMinute.Mitico = 360
end
local FIGHT_SECONDS = 14

-- Horas ativas acumuladas → nível (tools/simulate_xp, 40 lutas/h).
local LEVEL_BY_HOURS = {
	{ 0, 1 },
	{ 0.1, 5 },
	{ 4.5, 10 },
	{ 11.8, 15 },
	{ 20.3, 20 },
	{ 46, 30 },
	{ 85, 40 },
	{ 150, 50 },
	{ 267, 60 },
	{ 669, 80 },
	{ 1469, 100 },
}

local function levelAt(hours: number): number
	for index = #LEVEL_BY_HOURS, 1, -1 do
		local row = LEVEL_BY_HOURS[index]
		if hours >= row[1] then
			local nextRow = LEVEL_BY_HOURS[index + 1]
			if nextRow == nil then
				return 100
			end
			local t = (hours - row[1]) / (nextRow[1] - row[1])
			return math.floor(row[2] + t * (nextRow[2] - row[2]))
		end
	end
	return 1
end

local PHASES = {
	{ id = "nv 1-20", from = 1, to = 19 },
	{ id = "nv 20-50", from = 20, to = 49 },
	{ id = "nv 50-100", from = 50, to = 100 },
}
local function phaseOf(level: number): number
	for index, phase in PHASES do
		if level >= phase.from and level <= phase.to then
			return index
		end
	end
	return #PHASES
end

local PROFILES = {
	{ id = "casual", hours = 1, afkHours = 0, trainPerHour = 1 },
	{ id = "3h", hours = 3, afkHours = 0, trainPerHour = 1 },
	{ id = "afk", hours = 1, afkHours = 8, trainPerHour = 1 },
	{
		id = "pagante",
		hours = 3,
		afkHours = 0,
		trainPerHour = 1,
		passes = { "moedas_x2", "vip" },
		friends = 1,
		premium = true,
	},
}

local biomes = table.clone(config.Hunting.biomes)
table.sort(biomes, function(a, b)
	return a.order < b.order
end)
local zoneLevels = config.PlayerLevel.zoneLevels

local function biomeFor(level: number): any
	local chosen = biomes[1]
	for _, biome in biomes do
		if level >= (zoneLevels[biome.order] or math.huge) then
			chosen = biome
		end
	end
	return chosen
end

local cosmeticPrices = {}
for _, list in { config.Cosmetics, config.Outfits } do
	for _, item in list do
		if type(item.coins) == "number" and item.coins > 0 then
			table.insert(cosmeticPrices, item.coins)
		end
	end
end
table.sort(cosmeticPrices)

local function rarityOf(slimeId: string): string
	local def = config.slimesById[slimeId]
	return if def ~= nil then def.rarityId else "Comum"
end

local function order(rarityId: string): number
	return config.raritiesById[rarityId].order
end

local dailyMissionCoins = 0
for _, mission in config.Missions.daily do
	dailyMissionCoins += (mission.reward or {}).coins or 0
end
dailyMissionCoins = dailyMissionCoins / #config.Missions.daily * config.Missions.dailyCount
local weeklyMissionCoins = 0
for _, mission in config.Missions.weekly do
	weeklyMissionCoins += (mission.reward or {}).coins or 0
end
weeklyMissionCoins = weeklyMissionCoins / #config.Missions.weekly * config.Missions.weeklyCount
local loginCoins = 0
for _, day in config.Missions.login do
	loginCoins += day.coins or 0
end
loginCoins /= #config.Missions.login

local function runOnce(profile: any, seed: number): any
	local rng = RNG.makeStream(seed)
	local counter = 0
	local function uid(): string
		counter += 1
		return `s{counter}`
	end
	local passes = {}
	for _, id in profile.passes or {} do
		passes[id] = true
	end
	local data: any = {
		coins = 150,
		inventory = {},
		maxSlots = 25 + (if passes.espaco_extra then 30 else 0),
		eggBag = {},
		eggPity = {},
		dex = {},
		stats = {},
		shelfSlots = config.Showcase.baseSlots,
		gunLevel = config.Gun.startLevel,
		passes = passes,
		labUpgrades = {},
	}
	local ctx = if BEFORE
		then {}
		else { friends = profile.friends or 0, premium = profile.premium == true }
	local function coinMult(offline: boolean?): number
		if BEFORE then
			local mult = 1
			for _, pass in config.Monetization.gamePasses do
				if passes[pass.id] then
					mult *= (pass.coinMultiplier or 1) * (1 + (pass.coinBonus or 0))
				end
			end
			return mult
		end
		local c = table.clone(ctx)
		c.offline = offline == true
		return CoinBonus.multiplier(data, config, c)
	end
	local function flaskMult(): number
		return if BEFORE then 1 else LabUpgrades.flaskMult(data, config)
	end

	-- Contabilidade por fase: [fase] = { active, afk, earnActive, earnAfk, spent, sources, sinks, endBalance }
	local phases = {}
	for index = 1, #PHASES do
		phases[index] = {
			activeHours = 0,
			afkHours = 0,
			earnActive = 0,
			earnAfk = 0,
			spent = 0,
			sources = {},
			sinks = {},
			endBalance = 0,
			days = 0,
		}
	end
	local currentPhase = 1
	local function earn(kind: string, amount: number, afk: boolean?)
		if amount <= 0 then
			return
		end
		data.coins += amount
		local p = phases[currentPhase]
		if afk then
			p.earnAfk += amount
		else
			p.earnActive += amount
		end
		p.sources[kind] = (p.sources[kind] or 0) + amount
	end
	-- Gasto que a regra pura já descontou (melhoria, espaço de ovos).
	local function record(kind: string, amount: number)
		local p = phases[currentPhase]
		p.spent += amount
		p.sinks[kind] = (p.sinks[kind] or 0) + amount
	end
	local function spend(kind: string, amount: number)
		data.coins -= amount
		local p = phases[currentPhase]
		p.spent += amount
		p.sinks[kind] = (p.sinks[kind] or 0) + amount
	end

	local function addSlime(slimeId: string, ivs: any?)
		table.insert(data.inventory, {
			uid = uid(),
			slimeId = slimeId,
			stars = 0,
			mutations = {},
			auraId = "",
			ivs = ivs or Potential.roll(config, rng, 0),
			obtainedAt = 0,
		})
	end

	local function shelfPerSecond(): number
		local rates = {}
		for _, slime in data.inventory do
			table.insert(
				rates,
				(config.Flasks.perMinute[rarityOf(slime.slimeId)] or 0)
					* (1 + config.Flasks.starBonus * (slime.stars or 0))
			)
		end
		table.sort(rates, function(a, b)
			return a > b
		end)
		local total = 0
		for index = 1, math.min(#rates, data.shelfSlots) do
			total += rates[index]
		end
		return total / 60 * flaskMult()
	end

	local function tryFuse(reserve: number)
		local changed = true
		while changed do
			changed = false
			local groups: { [string]: { any } } = {}
			for _, slime in data.inventory do
				if (slime.stars or 0) < config.Fusion.maxStars then
					local key = `{slime.slimeId}#{slime.stars or 0}`
					groups[key] = groups[key] or {}
					table.insert(groups[key], slime)
				end
			end
			for _, list in groups do
				if #list >= 2 then
					local a, b = list[1], list[2]
					local cost = Fusion.cost(config, rarityOf(a.slimeId), (a.stars or 0) + 1)
					if data.coins - cost >= reserve then
						spend("fusao", cost)
						a.stars = (a.stars or 0) + 1
						table.remove(data.inventory, table.find(data.inventory, b))
						changed = true
						break
					end
				end
			end
		end
	end

	local function spares(): { any }
		local sorted = table.clone(data.inventory)
		table.sort(sorted, function(a, b)
			return order(rarityOf(a.slimeId)) * 10 + (a.stars or 0)
				> order(rarityOf(b.slimeId)) * 10 + (b.stars or 0)
		end)
		local keep = {}
		for index = 1, math.min(#sorted, data.shelfSlots + 3) do
			keep[sorted[index]] = true
		end
		local counts: { [string]: number } = {}
		for _, slime in data.inventory do
			local key = `{slime.slimeId}#{slime.stars or 0}`
			counts[key] = (counts[key] or 0) + 1
		end
		local list = {}
		for _, slime in data.inventory do
			if not keep[slime] and counts[`{slime.slimeId}#{slime.stars or 0}`] == 1 then
				table.insert(list, slime)
			end
		end
		return list
	end

	local labReadyAt = 0
	local pendingChild: any = nil
	local function tryMutation(now: number)
		if pendingChild ~= nil and now >= labReadyAt then
			addSlime(pendingChild, nil)
			pendingChild = nil
		end
		if pendingChild ~= nil then
			return
		end
		local list = spares()
		if #list < 3 then
			return
		end
		table.sort(list, function(a, b)
			return order(rarityOf(a.slimeId)) > order(rarityOf(b.slimeId))
		end)
		local picks = { list[1], list[2], list[3] }
		local inputs = {}
		for _, slime in picks do
			local def = config.slimesById[slime.slimeId]
			table.insert(inputs, {
				slimeId = slime.slimeId,
				rarityId = def.rarityId,
				elementId = def.elementId,
				secondaryElementId = def.secondaryElementId,
				stars = slime.stars or 0,
				ivAverage = Potential.average(Potential.of(slime)),
				hasAura = false,
			})
		end
		local plan = Breeding.planFor(config, inputs)
		if data.coins < plan.cost * 2 then
			return
		end
		spend("mutacao", plan.cost)
		for _, slime in picks do
			table.remove(data.inventory, table.find(data.inventory, slime))
		end
		pendingChild = Breeding.rollFor(config, inputs, rng, nil)
		local seconds = plan.seconds
		if not BEFORE then
			seconds *= LabUpgrades.incubatorMult(data, config)
		end
		labReadyAt = now + seconds
	end

	local function sellOverflow()
		if #data.inventory < data.maxSlots - 3 then
			return
		end
		local list = spares()
		table.sort(list, function(a, b)
			return SellRules.price(config, a) < SellRules.price(config, b)
		end)
		for index = 1, math.min(#list, 10) do
			earn("venda", SellRules.price(config, list[index]))
			table.remove(data.inventory, table.find(data.inventory, list[index]))
		end
	end

	local function openEggs()
		for key, amount in data.eggBag do
			if
				type(amount) == "number"
				and amount > 0
				and #data.inventory + amount < data.maxSlots
			then
				EggRules.open(data, config, key, amount, 1, rng, uid, 0)
			end
		end
	end

	-- Compras de progresso (reserva = quanto o jogador mantém no bolso).
	local function buyProgress(level: number, reserve: number)
		if not BEFORE then
			Storage.syncLevelSlots(data, config, level)
		end
		local bought = true
		while bought do
			bought = false
			-- Prateleira e pistola (os mais úteis).
			if data.shelfSlots < config.Showcase.maxSlots then
				local cost = Shelf.upgradeCost(data.shelfSlots, config.Showcase)
				if data.coins - cost >= reserve then
					spend("expansoes", cost)
					data.shelfSlots += 1
					bought = true
				end
			end
			if data.gunLevel < config.Gun.maxLevel then
				local cost = Shelf.gunUpgradeCost(data.gunLevel, config.Gun)
				if data.coins - cost >= reserve then
					spend("expansoes", cost)
					data.gunLevel += 1
					bought = true
				end
			end
			local eggCost = EggRules.expandCost(data, config)
			if eggCost ~= nil and data.coins - eggCost >= reserve * 2 then
				EggRules.expand(data, config)
				record("expansoes", eggCost)
				bought = true
			end
			if not BEFORE then
				-- Melhoria mais barata disponível.
				local bestId, bestCost = nil, math.huge
				for _, upgrade in config.LabUpgrades.upgrades do
					if upgrade.id == "estacao_farm" and profile.afkHours <= 0 then
						continue
					end
					if LabUpgrades.deny(data, config, upgrade.id, level) == nil then
						local cost = LabUpgrades.cost(
							config,
							upgrade.id,
							LabUpgrades.level(data, upgrade.id)
						)
						if cost ~= nil and cost < bestCost then
							bestId, bestCost = upgrade.id, cost
						end
					end
				end
				if bestId ~= nil and data.coins - bestCost >= reserve then
					local _, cost = LabUpgrades.buy(data, config, bestId)
					record("melhorias", cost)
					bought = true
				end
				for _, track in GunRules.TRACKS do
					if GunRules.upgradeDeny(data, config, track, level) == nil then
						local cost = GunRules.upgradeCost(
							config,
							track,
							GunRules.level(data, track)
						) :: number
						if data.coins - cost >= reserve then
							record("pistola", GunRules.buyUpgrade(data, config, track))
							bought = true
						end
					end
				end
			end
		end
	end

	local basic = config.chargesById.carga_basica
	local super = config.chargesById.carga_super
	local rules = config.Combat.capture
	local cycle = pacing.secondsToEngage
		+ FIGHT_SECONDS
		+ pacing.secondsOverheadPerFight
		+ pacing.secondsPerSearch * 0.5
	local dropPity = {}
	local bossPity = {}
	local freeCharges = 0
	local clock = 0
	local activeHours = 0
	local cosmeticIndex = 1
	local beatenTrainers: { [string]: boolean } = {}
	local finalLevel = 1
	local dayReached: { [number]: number } = {}
	local lastDayEarned = 0
	local rerollsThisWeek = 0
	local function totalEarned(): number
		local sum = 0
		for _, p in phases do
			sum += p.earnActive + p.earnAfk
		end
		return sum
	end

	for day = 1, DAYS do
		local level = levelAt(activeHours)
		currentPhase = phaseOf(level)
		phases[currentPhase].days += 1
		local biome = biomeFor(level)
		local encounter = config.encountersById[biome.encounterId]
		local fights = math.floor(profile.hours * 3600 / cycle)
		local trainLeft = math.floor(profile.trainPerHour * profile.hours)
		-- O jogador guarda 20% do que ganhou ontem (e no mínimo 200 × nível).
		local reserve = math.max(200 * level, 0.2 * lastDayEarned)
		local dayStartEarned = totalEarned()
		for fight = 1, fights do
			local now = clock + fight * cycle
			level = levelAt(activeHours + fight * cycle / 3600)
			local slimeId, superRare = Spawning.roll(encounter, config, rng)
			-- Rodada 12: troca shiny por Lendário/Mítico do bioma.
			local rareId = WildRare.roll(config, biome, rng, {})
			if rareId ~= nil then
				slimeId, superRare = rareId, true
			end
			local entry, nextPity = Drops.roll(encounter.drops, 1, rng, dropPity, true)
			dropPity = nextPity
			if entry ~= nil then
				if entry.kind == "currency" then
					earn("derrotas", (entry.amount or 0) * coinMult())
				elseif entry.kind == "charge" and entry.chargeId == "carga_basica" then
					freeCharges += entry.amount or 1
				end
			end
			for _, key in EggRules.wildDrops(config, encounter.zoneId, rng) do
				EggRules.add(data, config, key, 1)
			end
			if #data.inventory < data.maxSlots then
				local rarityId = rarityOf(slimeId)
				local charge = basic
				-- Rodada 10: Super por moedas nos Épicos+ (e super raros) quando sobra.
				if
					not BEFORE
					and level >= 12
					and (order(rarityId) >= 4 or superRare)
					and data.coins - super.softCost >= reserve * 3
				then
					charge = super
					spend("cargas", super.softCost)
				elseif freeCharges > 0 then
					freeCharges -= 1
				elseif data.coins >= basic.softCost then
					spend("cargas", basic.softCost)
				else
					charge = nil
				end
				if charge ~= nil then
					local chance = Capture.chance(
						Capture.baseFor(config.raritiesById[rarityId], superRare, config.Hunting),
						Capture.chargeFactor(charge, rules),
						0,
						true,
						1,
						data.gunLevel,
						rules,
						config.Gun
					)
					if rng() < chance then
						addSlime(slimeId, nil)
					end
				end
			end
			earn("frascos", shelfPerSecond() * cycle * coinMult())
			if fight % 20 == 0 then
				tryFuse(reserve)
				tryMutation(now)
				sellOverflow()
				buyProgress(level, reserve)
				if trainLeft > 0 and #data.inventory > 0 then
					local cost = config.Potential.training.coins.baseCost * 2
					if data.coins - cost >= reserve then
						spend("treino_iv", cost)
						trainLeft -= 1
					end
				end
			end
			-- Tônico de Sorte: um por 10 min de jogo ativo quando sobra.
			if not BEFORE and fight % math.max(math.floor(600 / cycle), 1) == 0 then
				local cost = LabUpgrades.tonicCost(config, level)
				if
					level >= config.LabUpgrades.tonic.minLevel
					and data.coins - cost >= reserve * 2
				then
					spend("tonico", cost)
				end
			end
		end
		activeHours += profile.hours
		phases[currentPhase].activeHours += profile.hours
		level = levelAt(activeHours)
		-- Chefe por hora ativa (zona mais alta com chefe).
		local bossBiome = nil
		for _, b in biomes do
			if b.bossEncounterId ~= "" and level >= (zoneLevels[b.order] or math.huge) then
				bossBiome = b
			end
		end
		if bossBiome ~= nil then
			local boss = config.encountersById[bossBiome.bossEncounterId]
			for _ = 1, profile.hours do
				local entry, nextPity = Drops.roll(boss.drops, 1, rng, bossPity, true)
				bossPity = nextPity
				if entry ~= nil and entry.kind == "currency" then
					earn("chefes", (entry.amount or 0) * coinMult())
				elseif entry ~= nil and entry.kind == "slime" then
					addSlime(entry.slimeId, nil)
				end
			end
			EggRules.add(data, config, "chefe", 1)
		end
		openEggs()
		-- Missões, login e revanche dos treinadores.
		earn("missoes", dailyMissionCoins)
		if day % 7 == 0 then
			earn("missoes", weeklyMissionCoins)
		end
		earn("login", loginCoins)
		for _, trainer in config.Trainers do
			local zoneOrder = config.biomesById[trainer.biomeId]
				and config.biomesById[trainer.biomeId].order
			if zoneOrder ~= nil and level >= (zoneLevels[zoneOrder] or math.huge) then
				if not beatenTrainers[trainer.id] then
					beatenTrainers[trainer.id] = true
					earn("treinadores", (trainer.firstReward or {}).coins or 0)
				else
					earn("treinadores", (trainer.rematchReward or {}).coins or 0)
				end
			end
		end
		-- Farm AFK (Estação de Farm).
		if not BEFORE and profile.afkHours > 0 then
			local farmData: any = data
			AfkFarm.start(farmData, config, clock + 1)
			local afkSeconds = profile.afkHours * 3600
			local total = 0
			local step = 60
			for t = step, afkSeconds, step do
				total += AfkFarm.step(farmData, config, clock + 1 + t, step, level, coinMult())
			end
			AfkFarm.stop(farmData)
			earn("farm_afk", total, true)
			-- Frascos rendem online enquanto está parado na estação.
			earn(
				"frascos_afk",
				shelfPerSecond()
					* afkSeconds
					* coinMult()
					* (config.Engagement.afk.flaskFactor or 1),
				true
			)
			phases[currentPhase].afkHours += profile.afkHours
		end
		-- Offline: o resto do dia, com o teto de 8 h (só passes).
		local offlineSeconds = math.min(
			config.Flasks.offlineCapSeconds,
			(24 - profile.hours - profile.afkHours) * 3600
		)
		earn(
			"frascos_offline",
			shelfPerSecond() * offlineSeconds * config.Flasks.offlineFactor * coinMult(true),
			true
		)
		clock += 86400
		tryMutation(clock)
		tryFuse(reserve)
		buyProgress(level, reserve)
		-- Reroll de elemento (já existia): caça do elemento certo num Lendário/Mítico.
		-- Custo dobra a cada uso na semana; zera a cada 7 dias.
		if day % 7 == 1 then
			rerollsThisWeek = 0
		end
		local bestRarity = nil
		for _, slime in data.inventory do
			local rarityId = rarityOf(slime.slimeId)
			if config.Reroll.rarities[rarityId] then
				if bestRarity == nil or order(rarityId) > order(bestRarity) then
					bestRarity = rarityId
				end
			end
		end
		while bestRarity ~= nil and rerollsThisWeek < 6 do
			local cost = config.Reroll.baseCost[bestRarity] * config.Reroll.growth ^ rerollsThisWeek
			if data.coins - cost < reserve * 2 then
				break
			end
			spend("reroll", cost)
			rerollsThisWeek += 1
		end
		-- Cosméticos (catálogo finito) com o que sobra acima de uma reserva maior.
		while
			cosmeticIndex <= #cosmeticPrices
			and data.coins - cosmeticPrices[cosmeticIndex] >= reserve * 4
		do
			spend("cosmeticos", cosmeticPrices[cosmeticIndex])
			cosmeticIndex += 1
		end
		phases[currentPhase].endBalance = data.coins
		lastDayEarned = totalEarned() - dayStartEarned
		finalLevel = level
		for _, mark in { 20, 50, 100 } do
			if dayReached[mark] == nil and level >= mark then
				dayReached[mark] = day
			end
		end
		if level >= 100 and day >= (dayReached[100] or 0) + 30 then
			break
		end
	end
	return {
		phases = phases,
		finalLevel = finalLevel,
		finalBalance = data.coins,
		dayReached = dayReached,
		cosmeticsLeft = #cosmeticPrices - cosmeticIndex + 1,
	}
end

local function median(list: { number }): number
	if #list == 0 then
		return 0
	end
	table.sort(list)
	return list[math.max(1, math.floor((#list + 1) / 2))]
end

local function fmt(value: number): string
	local rounded = math.floor(value + 0.5)
	local text = tostring(math.abs(rounded)):reverse():gsub("(%d%d%d)", "%1."):reverse()
	if text:sub(1, 1) == "." then
		text = text:sub(2)
	end
	return (if rounded < 0 then "-" else "") .. text
end

print(`# Economia ({mode}), {runs} rodadas, até {DAYS} dias (mediana)`)
print("")
for _, profile in PROFILES do
	if onlyProfile ~= nil and onlyProfile ~= "" and onlyProfile ~= profile.id then
		continue
	end
	local perPhase = {}
	for index = 1, #PHASES do
		perPhase[index] = {
			activeRate = {},
			afkRate = {},
			spentPct = {},
			endBalance = {},
			balanceDays = {},
			days = {},
			sources = {},
			sinks = {},
		}
	end
	local finals, levels, d20, d50, d100, cosLeft = {}, {}, {}, {}, {}, {}
	for run = 1, runs do
		local result = runOnce(profile, run * 104729 + profile.hours * 7 + profile.afkHours)
		for index, p in result.phases do
			if p.days > 0 then
				local bucket = perPhase[index]
				table.insert(bucket.activeRate, p.earnActive / math.max(p.activeHours, 1e-9))
				table.insert(bucket.afkRate, if p.afkHours > 0 then p.earnAfk / p.afkHours else 0)
				table.insert(bucket.spentPct, p.spent / math.max(p.earnActive + p.earnAfk, 1) * 100)
				table.insert(bucket.endBalance, p.endBalance)
				table.insert(
					bucket.balanceDays,
					p.endBalance / math.max((p.earnActive + p.earnAfk) / math.max(p.days, 1), 1)
				)
				table.insert(bucket.days, p.days)
				for kind, amount in p.sources do
					bucket.sources[kind] = (bucket.sources[kind] or 0) + amount / runs
				end
				for kind, amount in p.sinks do
					bucket.sinks[kind] = (bucket.sinks[kind] or 0) + amount / runs
				end
			end
		end
		table.insert(finals, result.finalBalance)
		table.insert(levels, result.finalLevel)
		table.insert(d20, result.dayReached[20] or math.huge)
		table.insert(d50, result.dayReached[50] or math.huge)
		table.insert(d100, result.dayReached[100] or math.huge)
		table.insert(cosLeft, result.cosmeticsLeft)
	end
	local function dayText(value: number): string
		return if value == math.huge then `>{DAYS}` else tostring(value)
	end
	print(
		`## {profile.id}: {profile.hours} h ativo/dia{if profile.afkHours > 0
			then ` + {profile.afkHours} h AFK`
			else ""}{if profile.passes then " + passes x2/VIP, 1 amigo, Premium" else ""}`
	)
	print(
		`nv20 no dia {dayText(median(d20))}, nv50 no dia {dayText(median(d50))}, nv100 no dia {dayText(
			median(d100)
		)} · nível final {median(levels)} · saldo final {fmt(median(finals))} · cosméticos sobrando {median(
			cosLeft
		)}`
	)
	print("")
	print(
		"| Fase | Dias | Moedas/h ativo | Moedas/h AFK (farm+frascos) | % gasto | Saldo no fim | Saldo em dias de renda |"
	)
	print("|---|---|---|---|---|---|---|")
	for index, phase in PHASES do
		local bucket = perPhase[index]
		if #bucket.days > 0 then
			print(
				string.format(
					"| %s | %s | %s | %s | %.0f%% | %s | %.1f |",
					phase.id,
					tostring(median(bucket.days)),
					fmt(median(bucket.activeRate)),
					if profile.afkHours > 0 then fmt(median(bucket.afkRate)) else "—",
					median(bucket.spentPct),
					fmt(median(bucket.endBalance)),
					median(bucket.balanceDays)
				)
			)
		end
	end
	print("")
	for index, phase in PHASES do
		local bucket = perPhase[index]
		if #bucket.days > 0 then
			local parts = {}
			local kinds = {}
			for kind in bucket.sources do
				table.insert(kinds, kind)
			end
			table.sort(kinds)
			for _, kind in kinds do
				table.insert(parts, `{kind} {fmt(bucket.sources[kind])}`)
			end
			print(`- {phase.id} fontes: {table.concat(parts, ", ")}`)
			parts, kinds = {}, {}
			for kind in bucket.sinks do
				table.insert(kinds, kind)
			end
			table.sort(kinds)
			for _, kind in kinds do
				table.insert(parts, `{kind} {fmt(bucket.sinks[kind])}`)
			end
			print(`- {phase.id} gastos: {table.concat(parts, ", ")}`)
		end
	end
	print("")
end
