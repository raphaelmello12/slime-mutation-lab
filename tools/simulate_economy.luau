-- Rodada 10 (5c): simulação da economia de moedas do nível 1 ao fim do jogo.
-- `lune run tools/simulate_economy [rodadas=6] [dias=520] [perfil] [modo]`
--   modo "antes" = sem nada da rodada 10 (sem farm, melhorias, tônico, Super/Mestra
--   por moedas, convite/Premium) para comparar com o mesmo modelo.
--   modo "r12" = números da rodada 12 no modelo da rodada 13 (comparação justa).
--
-- Rodada 13: faixas 1-10, 10-20, 20-50, 50-100; moedas por nível do selvagem;
-- Básicas compradas em pacote (x50/x10/x1) e cargas grátis quando zera; venda
-- pelo nível do jogador; chefe escala com a zona; frascos offline coletados no
-- login; colunas "% do disponível gasto/dia" (meta 70-90%), "AFK/ativo",
-- "Básicas compradas/h" e "lutas sem carga".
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
local RareHunt = require("../src/shared/RareHunt")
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
-- Rodada 13: moedas por nível do selvagem/zona, venda por nível e mercado de cargas.
local CoinRewards = require("../src/shared/CoinRewards")
local ChargeShop = require("../src/shared/ChargeShop")

local runs = tonumber(process.args[1]) or 6
local DAYS = tonumber(process.args[2]) or 520
local onlyProfile = process.args[3]
local mode = process.args[4] or "depois"
local BEFORE = mode == "antes"
-- Rodada 13: "r12" = mesmo modelo, com os números da rodada 12 (moedas fixas por
-- bioma só no drop, Básica 20 avulsa, Boa 90, venda sem nível, chefe sem escala
-- de zona). Para comparar antes/depois da rodada 13.
local R12 = mode == "r12"
if R12 then
	config.Economy = {}
	config.chargesById.carga_basica.softCost = 20
	config.chargesById.carga_boa.softCost = 90
	config.Engagement.afk.flaskFactor = 0.25
	config.Selling.baseByRarity = {
		Comum = 90,
		Incomum = 150,
		Raro = 240,
		Epico = 480,
		Lendario = 2300,
		Mitico = 5500,
	}
end
-- Sem as mudanças da rodada 13 (modos "antes" e "r12").
local OLD13 = BEFORE or R12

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

-- Rodada 13: quatro faixas (o começo separado em 1-10 e 10-20).
local PHASES = {
	{ id = "nv 1-10", from = 1, to = 9 },
	{ id = "nv 10-20", from = 10, to = 19 },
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
			-- Rodada 13: % do disponível (saldo do começo do dia + ganho) gasto no dia.
			dailyUse = {},
			chargesBought = 0,
			noChargeFights = 0,
			rescues = 0,
			fights = 0,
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

	local currentLevel = 1
	local pendingOffline = 0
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
		local sellLevel = currentLevel
		table.sort(list, function(a, b)
			return SellRules.price(config, a, sellLevel) < SellRules.price(config, b, sellLevel)
		end)
		for index = 1, math.min(#list, 10) do
			earn("venda", SellRules.price(config, list[index], sellLevel))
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
	-- Rodada 13: estoque de Básicas (drops, compras em pacote, cargas grátis).
	local freeCharges = if OLD13 then 0 else 5
	local lastRescue = -math.huge
	local rescueRules = (config.Economy.chargeShop or {}).rescue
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

	-- Rodada 15 (B4): capturas e tentativas dos raros selvagens.
	local rareStats = {
		Lendario = { caught = 0, attempts = 0 },
		Mitico = { caught = 0, attempts = 0 },
	}
	for day = 1, DAYS do
		local level = levelAt(activeHours)
		currentLevel = level
		currentPhase = phaseOf(level)
		phases[currentPhase].days += 1
		-- Coleta dos frascos offline no login.
		earn("frascos_offline", pendingOffline, true)
		pendingOffline = 0
		local dayStartBalance = data.coins
		local dayStartPhase = currentPhase
		local dayStartSpent = phases[currentPhase].spent
		local biome = biomeFor(level)
		local encounter = config.encountersById[biome.encounterId]
		local fights = math.floor(profile.hours * 3600 / cycle)
		local trainLeft = math.floor(profile.trainPerHour * profile.hours)
		-- O jogador guarda 20% do que ganhou ontem (e no mínimo 200 × nível).
		-- Rodada 15 (B4): raro selvagem da rodada 14 (RareHunt + WildRare + pity e
		-- bônus amortecidos de Capture.chargeChance). Compra Básicas no x50 quando
		-- faltam; sem moedas, usa as grátis. Conta tentativas e cargas por raridade.
		local function huntRare()
			local rarityId = RareHunt.onDefeat(data, config)
			local slimeId: string? = nil
			if rarityId ~= nil then
				local pool = WildRare.pool(config, biome, rarityId)
				slimeId = pool[math.floor(rng() * #pool) + 1]
			else
				local rolledId, rolledRarity = WildRare.roll(config, biome, rng, {})
				slimeId, rarityId = rolledId, rolledRarity
			end
			if slimeId == nil or rarityId == nil then
				return
			end
			RareHunt.reset(data, rarityId)
			local victoryLevel =
				CoinRewards.wildLevel(config, CoinRewards.zoneOf(config, biome.id), rarityId)
			earn("derrotas", CoinRewards.wildWin(config, victoryLevel) * coinMult())
			if #data.inventory >= data.maxSlots then
				return
			end
			local key = Capture.pityKey(rarityId, true)
			local pityAt = Capture.pityAt(config, rarityId, true)
			data.capturePity = data.capturePity or {}
			local stats = rareStats[rarityId]
			for _ = 1, 500 do
				if freeCharges <= 0 then
					local price = ChargeShop.price(config, "carga_basica", 50)
					if price ~= nil and data.coins - price >= 0 then
						spend("cargas", price)
						freeCharges += 50
					else
						freeCharges += (rescueRules and rescueRules.amount) or 5
					end
				end
				freeCharges -= 1
				stats.attempts += 1
				local chance = Capture.chargeChance(config, {
					rarityId = rarityId,
					superRare = true,
					hpFraction = 0,
					stunned = true,
				}, "carga_basica", 1, data.gunLevel)
				local pity = data.capturePity[key] or 0
				local ok, nextPity = Capture.attempt(chance, rng, pity, pityAt)
				data.capturePity[key] = Capture.pityAfter(pity, ok, nextPity, true)
				if ok then
					stats.caught += 1
					addSlime(slimeId, nil)
					return
				end
			end
		end

		local reserve = math.max(200 * level, 0.2 * lastDayEarned)
		local dayStartEarned = totalEarned()
		for fight = 1, fights do
			local now = clock + fight * cycle
			level = levelAt(activeHours + fight * cycle / 3600)
			currentLevel = level
			if phaseOf(level) ~= currentPhase then
				currentPhase = phaseOf(level)
			end
			phases[currentPhase].fights += 1
			-- Rodada 13: hora ativa contada por luta (a faixa pode mudar no meio do dia).
			phases[currentPhase].activeHours += profile.hours / fights
			local slimeId, superRare = Spawning.roll(encounter, config, rng)
			if OLD13 then
				-- Rodada 12: troca shiny por Lendário/Mítico do bioma.
				local rareId = WildRare.roll(config, biome, rng, {})
				if rareId ~= nil then
					slimeId, superRare = rareId, true
				end
			else
				-- Rodada 15 (B4): raro do jeito da rodada 14. Cada derrota conta no
				-- anti-azar e sorteia o renascimento; o raro nasce A MAIS (não
				-- troca a luta), o jogador vence e tenta até capturar.
				huntRare()
			end
			local entry, nextPity = Drops.roll(encounter.drops, 1, rng, dropPity, true)
			dropPity = nextPity
			local wildLevel = CoinRewards.wildLevel(
				config,
				CoinRewards.zoneOf(config, biome.id),
				rarityOf(slimeId)
			)
			if not OLD13 then
				-- Rodada 13: vitória paga sempre, pelo nível do selvagem.
				earn("derrotas", CoinRewards.wildWin(config, wildLevel) * coinMult())
			end
			if entry ~= nil then
				if entry.kind == "currency" then
					earn(
						"derrotas",
						(
							if OLD13
								then entry.amount or 0
								else CoinRewards.wildBonus(config, wildLevel)
						) * coinMult()
					)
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
				elseif OLD13 and data.coins >= basic.softCost then
					spend("cargas", basic.softCost)
					phases[currentPhase].chargesBought += 1
				elseif not OLD13 then
					-- Rodada 13: compra no maior pacote que cabe (x50, x10, x1).
					for _, amount in { 50, 10, 1 } do
						local price = ChargeShop.price(config, "carga_basica", amount)
						local keep = if amount == 1 then 0 else reserve
						if price ~= nil and data.coins - price >= keep then
							spend("cargas", price)
							freeCharges += amount
							phases[currentPhase].chargesBought += amount
							break
						end
					end
					if
						freeCharges == 0
						and rescueRules ~= nil
						and now - lastRescue >= rescueRules.cooldownSeconds
					then
						-- Sem carga e sem moedas: Básicas grátis.
						freeCharges += rescueRules.amount
						lastRescue = now
						phases[currentPhase].rescues += 1
					end
					if freeCharges > 0 then
						freeCharges -= 1
					else
						charge = nil
					end
				else
					charge = nil
				end
				if charge == nil then
					phases[currentPhase].noChargeFights += 1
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
					local amount = entry.amount or 0
					if not OLD13 then
						amount = CoinRewards.boss(config, amount, bossBiome.order)
					end
					earn("chefes", amount * coinMult())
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
		-- Offline: o resto do dia, com o teto de 8 h (só passes). Rodada 13: fica
		-- pendente e é coletado no login do dia seguinte (como no jogo).
		local offlineSeconds = math.min(
			config.Flasks.offlineCapSeconds,
			(24 - profile.hours - profile.afkHours) * 3600
		)
		pendingOffline = shelfPerSecond()
			* offlineSeconds
			* config.Flasks.offlineFactor
			* coinMult(true)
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
		-- Rodada 13: % do que estava disponível no dia que foi gasto.
		local daySpent = phases[currentPhase].spent - dayStartSpent
		local available = dayStartBalance + lastDayEarned
		if dayStartPhase == currentPhase and available > 0 and daySpent >= 0 then
			table.insert(phases[currentPhase].dailyUse, daySpent / available * 100)
		end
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
		rareStats = rareStats,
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
			dailyUse = {},
			huntRate = {},
			chargesPerHour = {},
			noChargePct = {},
			rescuesPerHour = {},
			endBalance = {},
			balanceDays = {},
			days = {},
			sources = {},
			sinks = {},
		}
	end
	local finals, levels, d20, d50, d100, cosLeft = {}, {}, {}, {}, {}, {}
	local rareTotals = {
		Lendario = { caught = 0, attempts = 0 },
		Mitico = { caught = 0, attempts = 0 },
	}
	for run = 1, runs do
		local result = runOnce(profile, run * 104729 + profile.hours * 7 + profile.afkHours)
		for index, p in result.phases do
			if p.days > 0 then
				local bucket = perPhase[index]
				table.insert(bucket.activeRate, p.earnActive / math.max(p.activeHours, 1e-9))
				table.insert(bucket.afkRate, if p.afkHours > 0 then p.earnAfk / p.afkHours else 0)
				table.insert(bucket.spentPct, p.spent / math.max(p.earnActive + p.earnAfk, 1) * 100)
				table.insert(bucket.dailyUse, median(table.clone(p.dailyUse)))
				-- Só o que entra durante a caça (lutas + frascos online), sem diárias.
				table.insert(
					bucket.huntRate,
					((p.sources.derrotas or 0) + (p.sources.frascos or 0))
						/ math.max(p.activeHours, 1e-9)
				)
				table.insert(bucket.chargesPerHour, p.chargesBought / math.max(p.activeHours, 1e-9))
				table.insert(bucket.noChargePct, p.noChargeFights / math.max(p.fights, 1) * 100)
				table.insert(bucket.rescuesPerHour, p.rescues / math.max(p.activeHours, 1e-9))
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
		for rarityId, stats in result.rareStats do
			rareTotals[rarityId].caught += stats.caught / runs
			rareTotals[rarityId].attempts += stats.attempts / runs
		end
	end
	local function rareText(rarityId: string): string
		local t = rareTotals[rarityId]
		return string.format(
			"%.0f capturados (%.1f tentativas cada)",
			t.caught,
			t.attempts / math.max(t.caught, 1)
		)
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
	if not OLD13 then
		-- Rodada 15 (B4): raros selvagens do jeito da rodada 14.
		print(
			`Raros selvagens (média por rodada): Lendário {rareText("Lendario")}, Mítico {rareText(
				"Mitico"
			)}`
		)
	end
	print("")
	print(
		"| Fase | Dias | Moedas/h ativo | Moedas/h AFK (farm+frascos) | AFK/ativo | % gasto (fase) | % do disponível gasto/dia | Básicas compradas/h | Lutas sem carga | Saldo no fim | Saldo em dias de renda |"
	)
	print("|---|---|---|---|---|---|---|---|---|---|---|")
	for index, phase in PHASES do
		local bucket = perPhase[index]
		if #bucket.days > 0 then
			local active = median(table.clone(bucket.activeRate))
			local afk = median(table.clone(bucket.afkRate))
			print(
				string.format(
					"| %s | %s | %s | %s | %s | %.0f%% | %.0f%% | %s | %.1f%% | %s | %.1f |",
					phase.id,
					tostring(median(bucket.days)),
					fmt(active),
					if profile.afkHours > 0 then fmt(afk) else "—",
					if profile.afkHours > 0
						then string.format("%.0f%%", afk / math.max(active, 1) * 100)
						else "—",
					median(bucket.spentPct),
					median(bucket.dailyUse),
					fmt(median(bucket.chargesPerHour)),
					median(bucket.noChargePct),
					fmt(median(bucket.endBalance)),
					median(bucket.balanceDays)
				)
			)
			if index == 1 then
				local unit = ChargeShop.cheapestUnit(config, "carga_basica")
					or config.chargesById.carga_basica.softCost
				local hunt = median(table.clone(bucket.huntRate))
				print(
					string.format(
						"|  ↳ 15 min caçando no %s (só lutas + frascos, sem diárias) = %s moedas = %d Cargas Básicas (%s cada no x50) |  |  |  |  |  |  |  |  |  |  |",
						phase.id,
						fmt(hunt / 4),
						math.floor(hunt / 4 / unit),
						fmt(unit)
					)
				)
			end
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
