-- Rodada 14: simulação da JORNADA COMPLETA (nível 1 → fim do conteúdo) e de
-- servidores com 1, 10 e 30 jogadores (raros por jogador).
--
-- `lune run tools/simulate_journey [rodadas=3] [dias=400] [lutas/h=77] [modo]`
--   modo "r13" = raros como na rodada 13 (sorteio ~1/285 e ~1/1660 por derrota,
--   equivalente ao 1/600 e 1/3500 por nascimento; sem anti-azar; captura 7%/3,5%
--   com pity 6/8), para comparar a economia antes/depois.
-- Saída em markdown (salva em docs/sim/jornada-r14.md).
--
-- Reaproveita as regras reais: PlayerLevel (XP por derrota/captura/chefe/
-- treinador/missões), Spawning, Drops, CoinRewards, ChargeShop, Capture
-- (chance por carga, pity do super raro), EggRules, Breeding, Fusion, Storage,
-- SellRules, Shelf, GunRules, LabUpgrades, AfkFarm, CoinBonus, Potential,
-- WildRare (sorteio do bioma) e RareHunt (anti-azar, reserva, tetos, avisos).
--
-- PREMISSAS (o que é modelo, não jogo):
--   * Caça ativa: ciclo de Config/Pacing (andar 15 s + luta 14 s + extra 8 s +
--     metade da busca 10 s) = ~77 lutas/h. 10% do tempo ativo vai para
--     laboratório/menus. Toda luta contra selvagem normal é vencida.
--   * Raro: luta de 37 s, vitória 90% (se perder, luta de novo; ele não foge);
--     cada tentativa de captura leva 3 s (segurar 2 s + recarga 1 s). O jogador
--     tenta até capturar: usa Super de pacote (pagante), Boa se sobra moeda
--     (nv >= 6), senão Básica. Sem carga e sem moeda: espera as 5 grátis (3 min).
--   * Selvagem normal: 1 arremesso de Básica (1ª captura garantida).
--   * Sorte x1 (sem poções). Pagante: Moedas x2 + VIP e 1 pacote de 5 Super/semana.
--   * Chefe: 1 por hora ativa (o da zona mais alta liberada que tem chefe).
--   * Treinador: 1ª vitória ao entrar na zona e revanche diária dos já vencidos.
--   * Missões: 3 diárias + 3 semanais feitas (XP e moedas médias da config).
--   * Gastos na ordem do tools/simulate_economy (fusão, mutação, expansões,
--     melhorias, pistola, tônico, cosméticos), com reserva.
--   * NÃO modela: time de batalha travado por nível, derrotas em zona difícil,
--     trocas entre jogadores, eventos sazonais, códigos.

local process = require("@lune/process")
-- Rodada 17: SIM_TRACE=<perfil> imprime o laboratório dia a dia (diagnóstico).
local TRACE = process.env.SIM_TRACE
local TRACE_DAYS = tonumber(process.env.SIM_TRACE_DAYS) or 120

local config = require("./load_config")
local PlayerLevel = require("../src/shared/PlayerLevel")
local Spawning = require("../src/shared/Spawning")
local Drops = require("../src/shared/Drops")
local CoinRewards = require("../src/shared/CoinRewards")
local ChargeShop = require("../src/shared/ChargeShop")
local Capture = require("../src/shared/Capture")
local EggRules = require("../src/shared/EggRules")
local Breeding = require("../src/shared/Breeding")
local Fusion = require("../src/shared/Fusion")
local Storage = require("../src/shared/Storage")
local SellRules = require("../src/shared/SellRules")
local Shelf = require("../src/shared/Shelf")
local GunRules = require("../src/shared/GunRules")
local LabUpgrades = require("../src/shared/LabUpgrades")
local AfkFarm = require("../src/shared/AfkFarm")
local CoinBonus = require("../src/shared/CoinBonus")
local Potential = require("../src/shared/Potential")
local RNG = require("../src/shared/RNG")
local WildRare = require("../src/shared/WildRare")
local RareHunt = require("../src/shared/RareHunt")
local WorldLayout = require("../src/shared/WorldLayout")

-- selene: allow(global_usage)
_G.__LOAD_TEST_AS_MODULE = true
local LoadTest = require("./load_test_wilds")

local RUNS = tonumber(process.args[1]) or 3
local DAYS = tonumber(process.args[2]) or 400
local FIGHTS_PER_HOUR = tonumber(process.args[3])
local MODE = process.args[4] or "r14"
if MODE == "r13" then
	config.Hunting.wildRare.chance = { Lendario = 1 / 285, Mitico = 1 / 1660 }
	config.Hunting.wildRare.antiAzar = { Lendario = 1e9, Mitico = 1e9 }
	config.Hunting.superRare.captureBase = { Lendario = 0.07, Mitico = 0.035 }
	config.Hunting.superRare.capturePity = { Lendario = 6, Mitico = 8 }
end

local pacing = config.Pacing
local FIGHT_SECONDS = 14
local CYCLE = pacing.secondsToEngage
	+ FIGHT_SECONDS
	+ pacing.secondsOverheadPerFight
	+ pacing.secondsPerSearch * 0.5
if FIGHTS_PER_HOUR ~= nil then
	CYCLE = 3600 / FIGHTS_PER_HOUR
end
local LAB_SHARE = 0.1
local RARE_FIGHT_SECONDS = 37
local RARE_WIN = 0.9
local ATTEMPT_SECONDS = 3
local rareRules = config.Hunting.wildRare
local superRules = config.Hunting.superRare

local biomes = table.clone(config.Hunting.biomes)
table.sort(biomes, function(a, b)
	return a.order < b.order
end)
local zoneLevels = config.PlayerLevel.zoneLevels

local function fmt(value: number): string
	local rounded = math.floor(value + 0.5)
	local text = tostring(math.abs(rounded)):reverse():gsub("(%d%d%d)", "%1."):reverse()
	if text:sub(1, 1) == "." then
		text = text:sub(2)
	end
	return (if rounded < 0 then "-" else "") .. text
end

local function median(list: { number }): number
	if #list == 0 then
		return math.huge
	end
	local sorted = table.clone(list)
	table.sort(sorted)
	local n = #sorted
	if n % 2 == 1 then
		return sorted[(n + 1) / 2]
	end
	local a, b = sorted[n / 2], sorted[n / 2 + 1]
	return if b == math.huge then math.huge else (a + b) / 2
end

local function percentile(list: { number }, p: number): number
	if #list == 0 then
		return math.huge
	end
	local sorted = table.clone(list)
	table.sort(sorted)
	return sorted[math.clamp(math.ceil(#sorted * p), 1, #sorted)]
end

local function mean(list: { number }): number
	if #list == 0 then
		return 0
	end
	local sum = 0
	for _, v in list do
		sum += v
	end
	return sum / #list
end

local function rarityOf(slimeId: string): string
	local def = config.slimesById[slimeId]
	return if def ~= nil then def.rarityId else "Comum"
end

local function order(rarityId: string): number
	return config.raritiesById[rarityId].order
end

local function rarityName(rarityId: string): string
	return config.raritiesById[rarityId].displayName
end

local function biomeFor(level: number): any
	local chosen = biomes[1]
	for _, biome in biomes do
		if level >= (zoneLevels[biome.order] or math.huge) then
			chosen = biome
		end
	end
	return chosen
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
local xpSources = config.PlayerLevel.sources
local dailyMissionXp = 3 * xpSources.dailyMission
local weeklyMissionXp = 3 * xpSources.weeklyMission

local cosmeticPrices = {}
for _, list in { config.Cosmetics, config.Outfits } do
	for _, item in list do
		if type(item.coins) == "number" and item.coins > 0 then
			table.insert(cosmeticPrices, item.coins)
		end
	end
end
table.sort(cosmeticPrices)

local BANDS = {
	{ id = "nv 1-10", from = 1, to = 9 },
	{ id = "nv 10-20", from = 10, to = 19 },
	{ id = "nv 20-50", from = 20, to = 49 },
	{ id = "nv 50-100", from = 50, to = 100 },
}
local function bandOf(level: number): number
	for index, band in BANDS do
		if level >= band.from and level <= band.to then
			return index
		end
	end
	return #BANDS
end

local PROFILES = {
	{ id = "casual", label = "casual (30 min/dia)", hours = 0.5, afkHours = 0 },
	{ id = "regular", label = "regular (1,5 h/dia)", hours = 1.5, afkHours = 0 },
	{ id = "hardcore", label = "hardcore (4,5 h/dia)", hours = 4.5, afkHours = 0 },
	{ id = "afk", label = "AFK-pesado (1 h ativo + 8 h farm)", hours = 1, afkHours = 8 },
	{
		id = "pagante",
		label = "pagante leve (1,5 h/dia + Moedas x2/VIP + 5 Super/semana)",
		hours = 1.5,
		afkHours = 0,
		passes = { "moedas_x2", "vip" },
		superPerWeek = 5,
	},
}

-- Marcos na ordem em que aparecem no relatório.
local MILESTONES: { string } = { "Tutorial (1º ovo chocado)", "1ª captura" }
for _, rarity in config.Rarities do
	if rarity.id ~= "Comum" then
		table.insert(MILESTONES, `1º {rarity.displayName} obtido`)
	end
end
for _, mark in
	{
		"1º Lendário selvagem VISTO",
		"1º Lendário selvagem CAPTURADO",
		"1º Mítico selvagem VISTO",
		"1º Mítico selvagem CAPTURADO",
	}
do
	table.insert(MILESTONES, mark)
end
for _, biome in biomes do
	if biome.order > 1 then
		table.insert(MILESTONES, `Zona {biome.order} liberada ({biome.displayName})`)
	end
end
for _, mark in
	{
		"nv 10",
		"nv 20",
		"nv 50",
		"nv 100",
		"1º ovo do bioma chocado",
		"1º Ovo de Chefe chocado",
		"1ª mutação",
		"1ª fusão 1★",
		"1ª fusão 3★",
		"1ª fusão 5★",
		"1º chefe vencido",
		"Todos os chefes vencidos",
		"Todos os treinadores vencidos",
		"Pistola no máximo (nível + alcance + aspiração)",
		"Laboratório no máximo (melhorias)",
		"Laboratório cheio (1ª vez)",
		"Depósito usado (1ª vez)",
	}
do
	table.insert(MILESTONES, mark)
end

-- Uma jornada ------------------------------------------------------------------------

local function runJourney(profile: any, seed: number): any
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
		xp = 0,
		inventory = {},
		depot = {},
		maxSlots = 25,
		eggBag = {},
		eggPity = {},
		dex = {},
		stats = {},
		shelfSlots = config.Showcase.baseSlots,
		gunLevel = config.Gun.startLevel,
		passes = passes,
		labUpgrades = {},
		charges = { carga_basica = 5 },
		capturePity = {},
		rareHunt = {},
		lifetime = { captures = 0 },
	}
	local vip = passes.vip == true
	local xpMult = PlayerLevel.multiplier(config, vip)
	local activeSeconds = 0
	local day = 0
	local milestones: { [string]: { day: number, hours: number } } = {}
	local novelties: { number } = {}
	local bands = {}
	for index = 1, #BANDS do
		bands[index] = { earn = {}, spend = {}, hours = 0, xp = 0 }
	end
	local stuck = { noCharge = 0, rescueWait = 0, fullBoth = 0, labFull = 0 }
	local rares = { Lendario = {}, Mitico = {} }
	local levelHours: { [number]: number } = {}

	local function level(): number
		return PlayerLevel.of(data, config)
	end
	local function hours(): number
		return activeSeconds / 3600
	end
	local function mark(name: string)
		if milestones[name] == nil then
			milestones[name] = { day = day, hours = hours() }
			table.insert(novelties, hours())
		end
	end
	local function earn(kind: string, amount: number)
		if amount <= 0 then
			return
		end
		data.coins += amount
		local b = bands[bandOf(level())]
		b.earn[kind] = (b.earn[kind] or 0) + amount
	end
	local function record(kind: string, amount: number)
		local b = bands[bandOf(level())]
		b.spend[kind] = (b.spend[kind] or 0) + amount
	end
	local function spend(kind: string, amount: number)
		data.coins -= amount
		record(kind, amount)
	end
	local function coinMult(offline: boolean?): number
		return CoinBonus.multiplier(data, config, { offline = offline == true })
	end
	local lastLevel = 1
	local function addXp(amount: number)
		local before = level()
		local b = bands[bandOf(before)]
		b.xp += amount * xpMult
		PlayerLevel.add(data, config, amount * xpMult)
		local now = level()
		for l = lastLevel + 1, now do
			levelHours[l] = hours()
			if l == 10 or l == 20 or l == 50 or l == 100 then
				mark(`nv {l}`)
			end
			for _, biome in biomes do
				if biome.order > 1 and zoneLevels[biome.order] == l then
					mark(`Zona {biome.order} liberada ({biome.displayName})`)
				end
			end
		end
		lastLevel = math.max(lastLevel, now)
		Storage.syncLevelSlots(data, config, now)
	end
	local function noteSlime(slimeId: string)
		local rarityId = rarityOf(slimeId)
		if rarityId ~= "Comum" then
			mark(`1º {rarityName(rarityId)} obtido`)
		end
		if data.dex[slimeId] ~= true then
			data.dex[slimeId] = true
			table.insert(novelties, hours())
		end
	end
	local function newSlime(slimeId: string): any
		return {
			uid = uid(),
			slimeId = slimeId,
			stars = 0,
			mutations = {},
			auraId = "",
			ivs = Potential.roll(config, rng, 0),
			obtainedAt = 0,
		}
	end
	local function addSlime(slimeId: string): boolean
		local full = Storage.isFull(data)
		if full then
			stuck.labFull += 1
			mark("Laboratório cheio (1ª vez)")
		end
		local where = Storage.addNew(data, config, newSlime(slimeId))
		if where == "depot" then
			mark("Depósito usado (1ª vez)")
		elseif where == nil then
			stuck.fullBoth += 1
			return false
		end
		noteSlime(slimeId)
		return true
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
		return total / 60 * LabUpgrades.flaskMult(data, config)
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
					local target = (a.stars or 0) + 1
					local cost = Fusion.cost(config, rarityOf(a.slimeId), target)
					if data.coins - cost >= reserve then
						spend("fusao", cost)
						a.stars = target
						table.remove(data.inventory, table.find(data.inventory, b))
						if target == 1 or target == 3 or target == 5 then
							mark(`1ª fusão {target}★`)
						end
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
			if addSlime(pendingChild) then
				mark("1ª mutação")
			end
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
		labReadyAt = now + plan.seconds * LabUpgrades.incubatorMult(data, config)
	end

	local function sellOverflow()
		if #data.inventory < data.maxSlots - 3 and #data.depot < Storage.depotMax(config) - 3 then
			return
		end
		local list = spares()
		local lvl = level()
		table.sort(list, function(a, b)
			return SellRules.price(config, a, lvl) < SellRules.price(config, b, lvl)
		end)
		for index = 1, math.min(#list, 10) do
			earn("venda", SellRules.price(config, list[index], lvl))
			table.remove(data.inventory, table.find(data.inventory, list[index]))
		end
		-- Depósito: vende os de menor raridade sem estrela.
		if #data.depot >= Storage.depotMax(config) - 3 then
			table.sort(data.depot, function(a, b)
				return order(rarityOf(a.slimeId)) < order(rarityOf(b.slimeId))
			end)
			for _ = 1, 10 do
				local slime = data.depot[1]
				if slime == nil or order(rarityOf(slime.slimeId)) >= 5 then
					break
				end
				earn("venda", SellRules.price(config, slime, lvl))
				table.remove(data.depot, 1)
			end
		end
		-- Rodada 17: Depósito lotado só de raros (o jogador vende ou funde quando
		-- o jogo avisa): vende os 5 mais baratos sem estrela.
		if #data.depot >= Storage.depotMax(config) - 3 then
			local plain = {}
			for _, slime in data.depot do
				if (slime.stars or 0) == 0 then
					table.insert(plain, slime)
				end
			end
			table.sort(plain, function(a, b)
				return SellRules.price(config, a, lvl) < SellRules.price(config, b, lvl)
			end)
			for index = 1, math.min(5, #plain) do
				earn("venda", SellRules.price(config, plain[index], lvl))
				table.remove(data.depot, table.find(data.depot, plain[index]))
			end
		end
	end

	local function openEggs(now: number)
		for key, amount in data.eggBag do
			if
				type(amount) == "number"
				and amount > 0
				and #data.inventory + amount < data.maxSlots
			then
				local tier = EggRules.parse(config, key)
				local results = EggRules.open(data, config, key, amount, 1, rng, uid, now)
				for _, result in results do
					noteSlime(result.slimeId)
				end
				if tier ~= nil and tier.id == "bioma" then
					mark("1º ovo do bioma chocado")
				elseif tier ~= nil and tier.id == "chefe" then
					mark("1º Ovo de Chefe chocado")
				end
			end
		end
	end

	local gunDone, labDone = false, false
	local function buyProgress(reserve: number)
		local lvl = level()
		local bought = true
		while bought do
			bought = false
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
					spend("pistola", cost)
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
			local bestId, bestCost = nil, math.huge
			for _, upgrade in config.LabUpgrades.upgrades do
				if upgrade.id == "estacao_farm" and profile.afkHours <= 0 then
					continue
				end
				if LabUpgrades.deny(data, config, upgrade.id, lvl) == nil then
					local cost =
						LabUpgrades.cost(config, upgrade.id, LabUpgrades.level(data, upgrade.id))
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
				if GunRules.upgradeDeny(data, config, track, lvl) == nil then
					local cost =
						GunRules.upgradeCost(config, track, GunRules.level(data, track)) :: number
					if data.coins - cost >= reserve then
						record("pistola", GunRules.buyUpgrade(data, config, track))
						bought = true
					end
				end
			end
		end
		if not gunDone and data.gunLevel >= config.Gun.maxLevel then
			local all = true
			for _, track in GunRules.TRACKS do
				if GunRules.upgradeDeny(data, config, track, 999) ~= "max" then
					all = false
				end
			end
			if all then
				gunDone = true
				mark("Pistola no máximo (nível + alcance + aspiração)")
			end
		end
		if not labDone then
			local all = true
			for _, upgrade in config.LabUpgrades.upgrades do
				if upgrade.id == "estacao_farm" and profile.afkHours <= 0 then
					continue
				end
				if LabUpgrades.deny(data, config, upgrade.id, 999) ~= "max" then
					all = false
				end
			end
			if all then
				labDone = true
				mark("Laboratório no máximo (melhorias)")
			end
		end
	end

	-- Cargas -------------------------------------------------------------------------
	local lastRescue = -math.huge
	local rescueRules = (config.Economy.chargeShop or {}).rescue
	local function owned(chargeId: string): number
		return data.charges[chargeId] or 0
	end
	local function buyCharges(chargeId: string, keep: number): boolean
		for _, amount in { 50, 10, 1 } do
			local price = ChargeShop.price(config, chargeId, amount)
			local need = if amount == 1 then 0 else keep
			if price ~= nil and data.coins - price >= need then
				spend("cargas", price)
				data.charges[chargeId] = owned(chargeId) + amount
				return true
			end
		end
		return false
	end
	-- Pega uma carga para o arremesso (compra se precisar). Devolve chargeId ou nil
	-- e os segundos esperando cargas grátis.
	local function takeCharge(preferBoa: boolean, reserve: number): (string?, number)
		local waited = 0
		if owned("carga_super") > 0 and preferBoa then
			data.charges.carga_super -= 1
			return "carga_super", 0
		end
		if preferBoa and level() >= (config.PlayerLevel.chargeLevels.carga_boa or 6) then
			if owned("carga_boa") <= 0 then
				buyCharges("carga_boa", reserve)
			end
			if owned("carga_boa") > 0 then
				data.charges.carga_boa -= 1
				return "carga_boa", 0
			end
		end
		if owned("carga_basica") <= 0 then
			buyCharges("carga_basica", if preferBoa then 0 else reserve)
		end
		if owned("carga_basica") <= 0 and rescueRules ~= nil then
			stuck.noCharge += 1
			local now = activeSeconds
			if now - lastRescue < rescueRules.cooldownSeconds then
				waited = rescueRules.cooldownSeconds - (now - lastRescue)
				stuck.rescueWait += waited
			end
			data.charges.carga_basica = owned("carga_basica") + rescueRules.amount
			lastRescue = now + waited
		end
		if owned("carga_basica") > 0 then
			data.charges.carga_basica -= 1
			return "carga_basica", waited
		end
		return nil, waited
	end

	-- Raro selvagem: luta e tenta até capturar. Devolve segundos gastos.
	local function huntRare(slimeId: string, rarityId: string, biome: any, _reserve: number): number
		mark(`1º {rarityName(rarityId)} selvagem VISTO`)
		local spent = 0
		local zone = biome.order
		repeat
			spent += RARE_FIGHT_SECONDS
		until rng() < RARE_WIN
		addXp(PlayerLevel.wildXp(config, rarityId, zone, true))
		earn(
			"derrotas",
			CoinRewards.wildWin(config, CoinRewards.wildLevel(config, zone, rarityId)) * coinMult()
		)
		local key = Capture.pityKey(rarityId, true)
		local pityAt = Capture.pityAt(config, rarityId, true)
		local attempts, coinsBefore = 0, 0
		for _, amount in bands[bandOf(level())].spend do
			coinsBefore += amount
		end
		local chargesUsed: { [string]: number } = {}
		while true do
			local chargeId, waited = takeCharge(true, 0)
			spent += waited
			if chargeId == nil then
				spent += 60
				continue
			end
			chargesUsed[chargeId] = (chargesUsed[chargeId] or 0) + 1
			attempts += 1
			spent += ATTEMPT_SECONDS
			local chance = Capture.chargeChance(config, {
				rarityId = rarityId,
				superRare = true,
				hpFraction = 0,
				stunned = true,
			}, chargeId, 1, data.gunLevel)
			local pity = data.capturePity[key] or 0
			local ok, nextPity = Capture.attempt(chance, rng, pity, pityAt)
			data.capturePity[key] = Capture.pityAfter(pity, ok, nextPity, true)
			if ok then
				break
			end
		end
		local coinsAfter = 0
		for _, amount in bands[bandOf(level())].spend do
			coinsAfter += amount
		end
		data.lifetime.captures += 1
		addXp(PlayerLevel.captureXp(config, rarityId, zone, true))
		local captured = addSlime(slimeId)
		if captured then
			mark(`1º {rarityName(rarityId)} selvagem CAPTURADO`)
		end
		table.insert(rares[rarityId], {
			attempts = attempts,
			coins = math.max(0, coinsAfter - coinsBefore),
			hours = hours(),
			charges = chargesUsed,
		})
		return spent
	end

	-- Tutorial: 1º ovo (Comum escolhido).
	addSlime(config.Tutorial.choices[1].slimeId)
	mark("Tutorial (1º ovo chocado)")

	local dropPity, bossPity = {}, {}
	local beatenTrainers: { [string]: boolean } = {}
	local beatenBosses: { [string]: boolean } = {}
	local bossCount = 0
	for _, biome in biomes do
		if biome.bossEncounterId ~= "" then
			bossCount += 1
		end
	end
	local trainerCount = #config.Trainers
	local cosmeticIndex = 1
	local lastDayEarned = 0
	local pendingOffline = 0
	local clock = 0
	local finishedDay = nil
	local nextBoss = 3600

	local function totalEarned(): number
		local sum = 0
		for _, b in bands do
			for _, v in b.earn do
				sum += v
			end
		end
		return sum
	end

	for d = 1, DAYS do
		day = d
		earn("frascos_offline", pendingOffline)
		pendingOffline = 0
		local reserve = math.max(200 * level(), 0.2 * lastDayEarned)
		local dayStartEarned = totalEarned()
		if profile.superPerWeek ~= nil and d % 7 == 1 then
			data.charges.carga_super = owned("carga_super") + profile.superPerWeek
		end
		-- Missões, login, treinadores do dia.
		addXp(dailyMissionXp)
		earn("missoes", dailyMissionCoins)
		if d % 7 == 0 then
			addXp(weeklyMissionXp)
			earn("missoes", weeklyMissionCoins)
		end
		earn("login", loginCoins)
		for _, trainer in config.Trainers do
			local b = config.biomesById[trainer.biomeId]
			if b ~= nil and level() >= (zoneLevels[b.order] or math.huge) then
				if not beatenTrainers[trainer.id] then
					beatenTrainers[trainer.id] = true
					addXp(PlayerLevel.trainerXp(config, b.order, true))
					earn("treinadores", (trainer.firstReward or {}).coins or 0)
					table.insert(novelties, hours())
				else
					addXp(PlayerLevel.trainerXp(config, b.order, false))
					earn("treinadores", (trainer.rematchReward or {}).coins or 0)
				end
			end
		end
		local count = 0
		for _ in beatenTrainers do
			count += 1
		end
		if count >= trainerCount then
			mark("Todos os treinadores vencidos")
		end

		local budget = profile.hours * 3600 * (1 - LAB_SHARE)
		local used = 0
		local fight = 0
		while used < budget do
			fight += 1
			used += CYCLE
			activeSeconds += CYCLE / (1 - LAB_SHARE)
			local lvl = level()
			bands[bandOf(lvl)].hours += CYCLE / (1 - LAB_SHARE) / 3600
			local biome = biomeFor(lvl)
			local zone = biome.order
			local encounter = config.encountersById[biome.encounterId]
			local slimeId = Spawning.roll(encounter, config, rng)
			local rarityId = rarityOf(slimeId)
			local wildLevel = CoinRewards.wildLevel(config, zone, rarityId)
			addXp(PlayerLevel.wildXp(config, rarityId, zone, false))
			earn("derrotas", CoinRewards.wildWin(config, wildLevel) * coinMult())
			local entry, nextPity = Drops.roll(encounter.drops, 1, rng, dropPity, true)
			dropPity = nextPity
			if entry ~= nil then
				if entry.kind == "currency" then
					earn("derrotas", CoinRewards.wildBonus(config, wildLevel) * coinMult())
				elseif entry.kind == "charge" and entry.chargeId then
					data.charges[entry.chargeId] = owned(entry.chargeId) + (entry.amount or 1)
				end
			end
			for _, key in EggRules.wildDrops(config, biome.id, rng) do
				EggRules.add(data, config, key, 1)
			end
			-- Captura do selvagem normal (1 arremesso de Básica).
			if Storage.captureTarget(data, config) ~= nil then
				local chargeId, waited = takeCharge(false, reserve)
				used += waited
				activeSeconds += waited
				if chargeId ~= nil then
					local chance = Capture.chargeChance(config, {
						rarityId = rarityId,
						superRare = false,
						hpFraction = 0,
						stunned = true,
					}, chargeId, 1, data.gunLevel)
					local guaranteed =
						Capture.firstGuaranteed(config, rarityId, true, data.lifetime.captures)
					if guaranteed or rng() < chance then
						data.lifetime.captures += 1
						addXp(PlayerLevel.captureXp(config, rarityId, zone, false))
						if addSlime(slimeId) then
							mark("1ª captura")
						end
					end
				end
			else
				stuck.fullBoth += 1
			end
			-- Raros: anti-azar (prioridade) ou sorteio do renascimento.
			-- Rodada 17: relógio de parede do dia (o tempo ativo do garantido por
			-- tempo só anda entre derrotas da mesma sessão).
			local due = RareHunt.onDefeat(
				data,
				config,
				1e9 + d * 86400 + math.floor(used / (1 - LAB_SHARE))
			)
			local rareId, rareRarity = nil, nil
			if due ~= nil then
				local pool = WildRare.pool(config, biome, due)
				if #pool > 0 then
					rareId, rareRarity = pool[math.floor(rng() * #pool) + 1], due
				end
			else
				rareId, rareRarity = WildRare.roll(config, biome, rng, { luck = 1 })
			end
			if rareId ~= nil and rareRarity ~= nil then
				RareHunt.reset(data, rareRarity)
				local seconds = huntRare(rareId, rareRarity, biome, reserve)
				used += seconds
				activeSeconds += seconds
			end
			-- Chefe por hora ativa.
			if activeSeconds >= nextBoss then
				nextBoss += 3600
				local bossBiome = nil
				for _, b in biomes do
					if
						b.bossEncounterId ~= ""
						and level() >= (zoneLevels[b.order] or math.huge)
					then
						bossBiome = b
					end
				end
				if bossBiome ~= nil then
					local boss = config.encountersById[bossBiome.bossEncounterId]
					addXp(PlayerLevel.bossXp(config, bossBiome.order))
					mark("1º chefe vencido")
					if not beatenBosses[boss.id] then
						beatenBosses[boss.id] = true
						table.insert(novelties, hours())
						local n = 0
						for _ in beatenBosses do
							n += 1
						end
						if n >= bossCount then
							mark("Todos os chefes vencidos")
						end
					end
					local bossEntry, nextBossPity = Drops.roll(boss.drops, 1, rng, bossPity, true)
					bossPity = nextBossPity
					if bossEntry ~= nil and bossEntry.kind == "currency" then
						earn(
							"chefes",
							CoinRewards.boss(config, bossEntry.amount or 0, bossBiome.order)
								* coinMult()
						)
					elseif bossEntry ~= nil and bossEntry.kind == "slime" then
						addSlime(bossEntry.slimeId)
					end
					EggRules.add(data, config, "chefe", 1)
				end
			end
			earn("frascos", shelfPerSecond() * CYCLE * coinMult())
			if fight % 20 == 0 then
				tryFuse(reserve)
				tryMutation(clock + used)
				sellOverflow()
				buyProgress(reserve)
				openEggs(clock + used)
			end
			if fight % math.max(math.floor(600 / CYCLE), 1) == 0 then
				local cost = LabUpgrades.tonicCost(config, level())
				if
					level() >= config.LabUpgrades.tonic.minLevel
					and data.coins - cost >= reserve * 2
				then
					spend("tonico", cost)
				end
			end
		end
		openEggs(clock)
		-- Farm AFK.
		if profile.afkHours > 0 then
			local farmData: any = data
			AfkFarm.start(farmData, config, clock + 1)
			local afkSeconds = profile.afkHours * 3600
			local total = 0
			for t = 60, afkSeconds, 60 do
				total += AfkFarm.step(farmData, config, clock + 1 + t, 60, level(), coinMult())
			end
			-- Exploração: AFK na estação não conta derrotas nem rola raro.
			local before = table.clone(RareHunt.state(data))
			for _ = 1, 50 do
				if RareHunt.onDefeat(data, config) ~= nil then
					error("AFK venceu o anti-azar")
				end
			end
			for k, v in before do
				if RareHunt.state(data)[k] ~= v then
					error("AFK mudou o anti-azar")
				end
			end
			AfkFarm.stop(farmData)
			earn("farm_afk", total)
			earn(
				"frascos_afk",
				shelfPerSecond()
					* afkSeconds
					* coinMult()
					* (config.Engagement.afk.flaskFactor or 1)
			)
		end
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
		buyProgress(reserve)
		while
			cosmeticIndex <= #cosmeticPrices
			and data.coins - cosmeticPrices[cosmeticIndex] >= reserve * 4
		do
			spend("cosmeticos", cosmeticPrices[cosmeticIndex])
			cosmeticIndex += 1
		end
		lastDayEarned = totalEarned() - dayStartEarned
		if TRACE == profile.id and d <= TRACE_DAYS then
			print(
				`TRACE d{d} nv{level()} lab {#data.inventory}/{data.maxSlots} dep {#data.depot} armazem {LabUpgrades.level(
					data,
					"armazem"
				)} moedas {math.floor(data.coins)} ganho {math.floor(lastDayEarned)} cheio {stuck.labFull}`
			)
		end
		if level() >= 100 and finishedDay == nil then
			finishedDay = d
		end
		if finishedDay ~= nil and d >= finishedDay + 14 then
			break
		end
	end

	-- Tédio: intervalos >= 3 h ativas sem novidade (marco, espécie nova na
	-- Slimedex, chefe/treinador novo). Subir de nível e fundir cópias NÃO contam.
	table.sort(novelties)
	local boredom = {}
	local prev = 0
	for _, t in novelties do
		if t - prev >= 3 then
			table.insert(boredom, { from = prev, to = t })
		end
		prev = t
	end
	if hours() - prev >= 3 then
		table.insert(boredom, { from = prev, to = hours() })
	end
	return {
		milestones = milestones,
		bands = bands,
		stuck = stuck,
		rares = rares,
		boredom = boredom,
		finalLevel = level(),
		finalHours = hours(),
		finalDay = day,
		levelHours = levelHours,
		coins = data.coins,
		dexCount = (function()
			local n = 0
			for _ in data.dex do
				n += 1
			end
			return n
		end)(),
	}
end

-- Servidores (raros por jogador) -----------------------------------------------------

local function exp(rng: () -> number, average: number): number
	return -math.log(1 - rng() * 0.999999) * average
end

local function runServer(name: string, placement: { string }, simHours: number, seed: number): any
	local report = LoadTest.run(name, placement, 900, seed)
	local fph = report.fightsPerHour
	local rng = RNG.makeStream(seed + 17)
	local players = {}
	for index, biomeId in placement do
		players[index] = {
			biomeId = biomeId,
			data = { rareHunt = {}, capturePity = {}, charges = {} },
			nextDefeat = exp(rng, 3600 / fph),
			busyUntil = 0,
			pos = WorldLayout.randomPoint(WorldLayout.zones[biomeId], 10, rng),
			seen = {},
			captured = {},
			lastOwn = { Lendario = 0, Mitico = 0 },
			gaps = { Lendario = {}, Mitico = {} },
			notices = 0,
			own = { Lendario = 0, Mitico = 0 },
			caught = { Lendario = 0, Mitico = 0 },
			attempts = { Lendario = {}, Mitico = {} },
			stolenTried = 0,
			stolenBlocked = 0,
		}
	end
	local alive: { [string]: { any } } = {}
	local maxAlive: { [string]: number } = {}
	local capBlocked = { sorteio = 0, garantia = 0 }
	local spawned = { Lendario = 0, Mitico = 0 }
	local expired = 0
	local endT = simHours * 3600
	local DT = 2
	local radius = RareHunt.noticeRadius(config)
	local reserve = RareHunt.reserveSeconds(config)
	local function dist(a: any, b: any): number
		return math.sqrt((a[1] - b[1]) ^ 2 + (a[3] - b[3]) ^ 2)
	end
	local function startCapture(p: any, rare: any, t: number)
		rare.busy = true
		local key = Capture.pityKey(rare.rarityId, true)
		local pityAt = Capture.pityAt(config, rare.rarityId, true)
		local attempts = 0
		repeat
			attempts += 1
			local chance = Capture.chargeChance(config, {
				rarityId = rare.rarityId,
				superRare = true,
				hpFraction = 0,
				stunned = true,
			}, "carga_basica", 1, 5)
			local pity = p.data.capturePity[key] or 0
			local ok, nextPity = Capture.attempt(chance, rng, pity, pityAt)
			p.data.capturePity[key] = Capture.pityAfter(pity, ok, nextPity, true)
		until ok
		table.insert(p.attempts[rare.rarityId], attempts)
		p.busyUntil = t + RARE_FIGHT_SECONDS + attempts * ATTEMPT_SECONDS
		rare.doneAt = p.busyUntil
		rare.taker = p
	end
	local t = 0
	while t < endT do
		t += DT
		-- Posições mudam a cada minuto (os jogadores andam pelo bioma).
		if t % 60 == 0 then
			for _, p in players do
				p.pos = WorldLayout.randomPoint(WorldLayout.zones[p.biomeId], 10, rng)
			end
		end
		for biomeId, list in alive do
			for index = #list, 1, -1 do
				local rare = list[index]
				if rare.doneAt ~= nil and t >= rare.doneAt then
					local p = rare.taker
					p.caught[rare.rarityId] += 1
					if p.captured[rare.rarityId] == nil then
						p.captured[rare.rarityId] = t
					end
					table.remove(list, index)
				elseif not rare.busy and RareHunt.expired(config, rare.spawnedAt, t) then
					expired += 1
					table.remove(list, index)
				elseif not rare.busy then
					-- Dono livre pega; depois da reserva, outro notificado e livre pega.
					local owner = rare.owner
					if t >= owner.busyUntil then
						startCapture(owner, rare, t)
					else
						for _, p in players do
							if
								p ~= owner
								and p.biomeId == biomeId
								and t >= p.busyUntil
								and rare.notified[p]
							then
								p.stolenTried += 1
								local left = RareHunt.reservedFor({
									reservedFor = owner,
									reservedUntil = rare.spawnedAt + reserve,
								}, p :: any, t)
								if left ~= nil then
									p.stolenBlocked += 1
								else
									startCapture(p, rare, t)
									break
								end
							end
						end
					end
				end
			end
		end
		for _, p in players do
			if t < p.busyUntil or t < p.nextDefeat then
				continue
			end
			p.nextDefeat = t + exp(rng, 3600 / fph)
			local biome = config.biomesById[p.biomeId]
			local list = alive[p.biomeId] or {}
			alive[p.biomeId] = list
			local due = RareHunt.onDefeat(p.data, config, 1e9 + math.floor(t))
			local rarityId, source = nil, nil
			if due ~= nil then
				if RareHunt.fits(config, #list, "garantia") then
					rarityId, source = due, "garantia"
				else
					capBlocked.garantia += 1
				end
			else
				local _, rolled = WildRare.roll(config, biome, rng, { luck = 1 })
				if rolled ~= nil then
					if RareHunt.fits(config, #list, "sorteio") then
						rarityId, source = rolled, "sorteio"
					else
						capBlocked.sorteio += 1
					end
				end
			end
			if rarityId ~= nil and source ~= nil then
				RareHunt.reset(p.data, rarityId)
				spawned[rarityId] += 1
				p.own[rarityId] += 1
				table.insert(p.gaps[rarityId], (t - p.lastOwn[rarityId]) / 3600)
				p.lastOwn[rarityId] = t
				local rare = { rarityId = rarityId, owner = p, spawnedAt = t, notified = {} }
				table.insert(list, rare)
				maxAlive[p.biomeId] = math.max(maxAlive[p.biomeId] or 0, #list)
				local scope = RareHunt.noticeScope(config, rarityId)
				for _, q in players do
					local hear = q == p
						or scope == "server"
						or (q.biomeId == p.biomeId and dist(q.pos, p.pos) <= radius)
					if hear then
						rare.notified[q] = true
						q.notices += 1
						if q.seen[rarityId] == nil then
							q.seen[rarityId] = t
						end
					end
				end
			end
		end
	end
	local function collect(field: string, rarityId: string): { number }
		local list = {}
		for _, p in players do
			table.insert(list, (p[field][rarityId] or endT * 10) / 3600)
		end
		return list
	end
	local result = {
		name = name,
		players = #placement,
		fph = fph,
		perPlayer = {},
		server = {},
		noticesPerHour = 0,
		maxAlive = 0,
		capBlocked = capBlocked,
		expired = expired,
		steal = { tried = 0, blocked = 0 },
	}
	for _, rarityId in { "Lendario", "Mitico" } do
		local own, caught, gaps, attempts = 0, 0, {}, {}
		for _, p in players do
			own += p.own[rarityId]
			caught += p.caught[rarityId]
			for _, g in p.gaps[rarityId] do
				table.insert(gaps, g)
			end
			for _, a in p.attempts[rarityId] do
				table.insert(attempts, a)
			end
		end
		result.perPlayer[rarityId] = {
			ownPerHour = own / #players / simHours,
			caughtPerHour = caught / #players / simHours,
			seen = median(collect("seen", rarityId)),
			captured = median(collect("captured", rarityId)),
			gapP90 = percentile(gaps, 0.9),
			gapMax = percentile(gaps, 1),
			attempts = mean(attempts),
		}
		result.server[rarityId] = spawned[rarityId] / simHours
	end
	local notices = 0
	for _, p in players do
		notices += p.notices
		result.steal.tried += p.stolenTried
		result.steal.blocked += p.stolenBlocked
	end
	result.noticesPerHour = notices / #players / simHours
	for _, m in maxAlive do
		result.maxAlive = math.max(result.maxAlive, m)
	end
	return result
end

-- Saída ------------------------------------------------------------------------------

local function when(m: any): string
	if m == nil then
		return "—"
	end
	return string.format("dia %.0f · %.1f h", m.day, m.hours)
end

print(`# Simulação da jornada completa e dos servidores (rodada 14, modo {MODE})`)
print("")
print(
	`{RUNS} rodadas por perfil (mediana), até {DAYS} dias. Ciclo de caça {math.floor(CYCLE)} s = {math.floor(
		3600 / CYCLE + 0.5
	)} lutas/h de caça; {math.floor(LAB_SHARE * 100)}% do tempo ativo em laboratório/menus. Raros: sorteio por derrota Lendário 1/{math.floor(
		1 / rareRules.chance.Lendario + 0.5
	)}, Mítico 1/{math.floor(1 / rareRules.chance.Mitico + 0.5)}; anti-azar {rareRules.antiAzar.Lendario}/{rareRules.antiAzar.Mitico} derrotas; captura do raro {string.format(
		"%.1f%%/%.1f%%",
		superRules.captureBase.Lendario * 100,
		superRules.captureBase.Mitico * 100
	)} com pity {superRules.capturePity.Lendario}/{superRules.capturePity.Mitico}.`
)
print("")

local journeys = {}
-- Rodada 17: SIM_ONLY=regular,hardcore roda só esses perfis e para antes dos
-- servidores (iteração rápida de balanceamento).
local ONLY = process.env.SIM_ONLY
if ONLY ~= nil and ONLY ~= "" then
	local kept = {}
	for _, profile in PROFILES do
		if string.find("," .. ONLY .. ",", "," .. profile.id .. ",", 1, true) ~= nil then
			table.insert(kept, profile)
		end
	end
	PROFILES = kept
end
for _, profile in PROFILES do
	local list = {}
	for run = 1, RUNS do
		table.insert(list, runJourney(profile, run * 7919 + math.floor(profile.hours * 10)))
	end
	journeys[profile.id] = list
end

local function medianMark(list: { any }, name: string): any
	local days, hrs = {}, {}
	for _, r in list do
		local m = r.milestones[name]
		if m ~= nil then
			table.insert(days, m.day)
			table.insert(hrs, m.hours)
		end
	end
	if #days < math.ceil(#list / 2) then
		return nil
	end
	return { day = median(days), hours = median(hrs) }
end

print("## 1. Linha do tempo por perfil (mediana: dia · horas ATIVAS acumuladas)")
print("")
local header = "| Marco |"
local sep = "|---|"
for _, profile in PROFILES do
	header ..= ` {profile.id} |`
	sep ..= "---|"
end
print(header)
print(sep)
for _, name in MILESTONES do
	local row = `| {name} |`
	for _, profile in PROFILES do
		row ..= ` {when(medianMark(journeys[profile.id], name))} |`
	end
	print(row)
end
local finalRow = "| **Fim da simulação** |"
for _, profile in PROFILES do
	local lv, dy, hr = {}, {}, {}
	for _, r in journeys[profile.id] do
		table.insert(lv, r.finalLevel)
		table.insert(dy, r.finalDay)
		table.insert(hr, r.finalHours)
	end
	finalRow ..= string.format(
		" nv %.0f · dia %.0f · %.0f h |",
		median(lv),
		median(dy),
		median(hr)
	)
end
print(finalRow)
print("")
print("Perfis:")
for _, profile in PROFILES do
	print(`- **{profile.id}**: {profile.label}`)
end
print("")

print("## 2. Lendário e Mítico selvagens na jornada (média por raro)")
print("")
print(
	"| Perfil | Lendários capturados | Tentativas/Lendário | Moedas em cargas/Lendário | Míticos capturados | Tentativas/Mítico | Moedas em cargas/Mítico |"
)
print("|---|---|---|---|---|---|---|")
for _, profile in PROFILES do
	local lc, la, lm, mc, ma, mm = {}, {}, {}, {}, {}, {}
	for _, r in journeys[profile.id] do
		table.insert(lc, #r.rares.Lendario)
		table.insert(mc, #r.rares.Mitico)
		for _, x in r.rares.Lendario do
			table.insert(la, x.attempts)
			table.insert(lm, x.coins)
		end
		for _, x in r.rares.Mitico do
			table.insert(ma, x.attempts)
			table.insert(mm, x.coins)
		end
	end
	print(
		string.format(
			"| %s | %.0f | %.1f | %s | %.0f | %.1f | %s |",
			profile.id,
			median(lc),
			mean(la),
			fmt(mean(lm)),
			median(mc),
			mean(ma),
			fmt(mean(mm))
		)
	)
end
print("")

print("## 3. Moedas por fonte e por faixa (média por rodada)")
print("")
for _, profile in PROFILES do
	print(`### {profile.id}`)
	print("")
	print("| Faixa | Horas ativas | Moedas/h ativa | Ganho por fonte | Gasto por destino | XP/h |")
	print("|---|---|---|---|---|---|")
	for index, band in BANDS do
		local hrs, earnTotal, xp = 0, 0, 0
		local earnBy, spendBy = {}, {}
		for _, r in journeys[profile.id] do
			local b = r.bands[index]
			hrs += b.hours / RUNS
			xp += b.xp / RUNS
			for k, v in b.earn do
				earnBy[k] = (earnBy[k] or 0) + v / RUNS
				earnTotal += v / RUNS
			end
			for k, v in b.spend do
				spendBy[k] = (spendBy[k] or 0) + v / RUNS
			end
		end
		if hrs > 0 then
			local function list(map: any): string
				local keys = {}
				for k in map do
					table.insert(keys, k)
				end
				table.sort(keys, function(a, b)
					return map[a] > map[b]
				end)
				local parts = {}
				for i = 1, math.min(5, #keys) do
					table.insert(parts, `{keys[i]} {fmt(map[keys[i]])}`)
				end
				return table.concat(parts, ", ")
			end
			print(
				string.format(
					"| %s | %.0f | %s | %s | %s | %s |",
					band.id,
					hrs,
					fmt(earnTotal / hrs),
					list(earnBy),
					list(spendBy),
					fmt(xp / hrs)
				)
			)
		end
	end
	print("")
end

print("## 4. Tédio, travas e paredes")
print("")
print(
	"| Perfil | Períodos >= 3 h ativas sem novidade | Maior período | Lutas sem carga (esperou grátis) | Espera total por cargas grátis | Captura perdida (lab + Depósito cheios) | Capturas com lab cheio (foram ao Depósito) |"
)
print("|---|---|---|---|---|---|---|")
for _, profile in PROFILES do
	local count, longest, noCharge, wait, full, labFull = {}, {}, {}, {}, {}, {}
	for _, r in journeys[profile.id] do
		table.insert(count, #r.boredom)
		local best = 0
		for _, b in r.boredom do
			best = math.max(best, b.to - b.from)
		end
		table.insert(longest, best)
		table.insert(noCharge, r.stuck.noCharge)
		table.insert(wait, r.stuck.rescueWait / 60)
		table.insert(full, r.stuck.fullBoth)
		table.insert(labFull, r.stuck.labFull)
	end
	print(
		string.format(
			"| %s | %.0f | %.1f h | %.0f | %.0f min | %.0f | %.0f |",
			profile.id,
			median(count),
			median(longest),
			median(noCharge),
			median(wait),
			median(full),
			median(labFull)
		)
	)
end
print("")
-- Tédio detalhado (1ª rodada do regular e do hardcore).
for _, id in { "regular", "hardcore" } do
	if journeys[id] == nil then
		continue
	end
	local r = journeys[id][1]
	local parts = {}
	for i = 1, math.min(8, #r.boredom) do
		local b = r.boredom[i]
		table.insert(parts, string.format("%.0f–%.0f h", b.from, b.to))
	end
	print(
		`- {id} (rodada 1): períodos sem novidade: {if #parts > 0
			then table.concat(parts, "; ")
			else "nenhum"}{if #r.boredom > 8 then ` … (+{#r.boredom - 8})` else ""}`
	)
end
print("")
-- Paredes: horas por bloco de 10 níveis. Parede = o bloco custa (em horas) mais
-- que 1,5x o que a curva de XP sozinha explicaria (XP/h caiu).
print(
	"Horas ativas por bloco de 10 níveis (mediana). Parede = horas do bloco ÷ horas do anterior > 1,5 × (XP do bloco ÷ XP do anterior):"
)
print("")
print("| Bloco | XP do bloco | casual | regular | hardcore | afk | pagante |")
print("|---|---|---|---|---|---|---|")
local walls = {}
local blockXp = {}
for block = 0, 9 do
	local from, to = block * 10 + 1, block * 10 + 10
	blockXp[block] = PlayerLevel.totalFor(config, to) - PlayerLevel.totalFor(config, from)
	local row = `| nv {from}-{to} | {fmt(blockXp[block])} |`
	for _, profile in PROFILES do
		local spans = {}
		for _, r in journeys[profile.id] do
			local a = if from == 1 then 0 else r.levelHours[from]
			local b = r.levelHours[to]
			if a ~= nil and b ~= nil then
				table.insert(spans, b - a)
			end
		end
		local value = median(spans)
		row ..= if value == math.huge then " — |" else string.format(" %.1f h |", value)
		walls[profile.id] = walls[profile.id] or {}
		if value ~= math.huge then
			walls[profile.id][block] = value
		end
	end
	print(row)
end
print("")
local anyWall = false
for _, profile in PROFILES do
	local w = walls[profile.id]
	for block = 1, 9 do
		if w[block] ~= nil and w[block - 1] ~= nil then
			local ratio = (w[block] / w[block - 1]) / (blockXp[block] / blockXp[block - 1])
			if ratio > 1.5 then
				anyWall = true
				print(
					string.format(
						"- Parede (%s): nv %d-%d leva %.1fx mais horas que o anterior, além do que a curva pede (XP/h caiu).",
						profile.id,
						block * 10 + 1,
						block * 10 + 10,
						ratio
					)
				)
			end
		end
	end
end
if not anyWall then
	print("- Nenhuma parede: o tempo por bloco cresce no ritmo da curva de XP (XP/h não cai).")
end
print("")

if ONLY ~= nil and ONLY ~= "" then
	process.exit(0)
end
print("## 5. Servidores: raros por jogador (sorteio por derrota + anti-azar)")
print("")
local SIM_HOURS = 40
local scenarios = {}
local function placement(count: number, mode: string): { string }
	local list = {}
	for index = 1, count do
		list[index] = if mode == "clareira"
			then "clareira"
			else biomes[(index - 1) % #biomes + 1].id
	end
	return list
end
for _, s in
	{
		{ "1 jogador (Clareira)", 1, "clareira" },
		{ "10 espalhados", 10, "espalhados" },
		{ "10 na Clareira", 10, "clareira" },
		{ "30 espalhados", 30, "espalhados" },
		{ "30 na Clareira", 30, "clareira" },
	}
do
	table.insert(scenarios, runServer(s[1], placement(s[2], s[3]), SIM_HOURS, 31 + s[2]))
end
print(
	`{SIM_HOURS} h de servidor por cenário, todos caçando sem parar (lutas/h do teste de carga com disputa por selvagem). Captura com Básica, pistola nv 5. "Ver" = raro nasceu para você ou você recebeu o aviso.`
)
print("")
print(
	"| Cenário | Lutas/h por jogador | Lendários/h por jogador (próprios) | Míticos/h por jogador | Lendários/h no servidor | Míticos/h no servidor | Avisos/h por jogador | 1º Lendário visto (h, mediana) | 1º Lendário capturado | 1º Mítico visto | 1º Mítico capturado |"
)
print("|---|---|---|---|---|---|---|---|---|---|---|")
for _, r in scenarios do
	local L, M = r.perPlayer.Lendario, r.perPlayer.Mitico
	print(
		string.format(
			"| %s | %.0f | %.2f | %.2f | %.1f | %.1f | %.1f | %.2f | %.2f | %.2f | %.2f |",
			r.name,
			r.fph,
			L.ownPerHour,
			M.ownPerHour,
			r.server.Lendario,
			r.server.Mitico,
			r.noticesPerHour,
			L.seen,
			L.captured,
			M.seen,
			M.captured
		)
	)
end
print("")
print(
	"| Cenário | Intervalo P90 entre Lendários próprios | Maior | P90 Míticos | Maior | Tentativas/Lendário | Tentativas/Mítico | Máx. raros vivos num bioma | Bloqueios do teto (sorteio/garantia) | Raros que sumiram sem captura | Tentativas de pegar raro reservado (bloqueadas) |"
)
print("|---|---|---|---|---|---|---|---|---|---|---|")
for _, r in scenarios do
	local L, M = r.perPlayer.Lendario, r.perPlayer.Mitico
	print(
		string.format(
			"| %s | %.2f h | %.2f h | %.2f h | %.2f h | %.1f | %.1f | %d | %d / %d | %d | %d (%d) |",
			r.name,
			L.gapP90,
			L.gapMax,
			M.gapP90,
			M.gapMax,
			L.attempts,
			M.attempts,
			r.maxAlive,
			r.capBlocked.sorteio,
			r.capBlocked.garantia,
			r.expired,
			r.steal.tried,
			r.steal.blocked
		)
	)
end
print("")

print("## 6. Explorações e regras de justiça")
print("")
-- Pity individual com 2 jogadores.
do
	local a = { capturePity = {} }
	local b = { capturePity = {} }
	local key = Capture.pityKey("Lendario", true)
	local pityAt = Capture.pityAt(config, "Lendario", true)
	local rng = RNG.makeStream(5)
	for _ = 1, 10 do
		local pity = a.capturePity[key] or 0
		local _, nextPity = Capture.attempt(0, rng, pity, pityAt)
		a.capturePity[key] = Capture.pityAfter(pity, false, nextPity, true)
	end
	local before = a.capturePity[key]
	local bCaught = 0
	for _ = 1, 9000 do
		local pity = b.capturePity[key] or 0
		local chance = Capture.chargeChance(config, {
			rarityId = "Lendario",
			superRare = true,
			hpFraction = 0,
			stunned = true,
		}, "carga_basica", 1, 1)
		local ok, nextPity = Capture.attempt(chance, rng, pity, pityAt)
		b.capturePity[key] = Capture.pityAfter(pity, ok, nextPity, true)
		if ok then
			bCaught += 1
		end
	end
	print(
		`- **Pity individual (2 jogadores)**: A fez 10 tentativas (contador {before}). B fez 9.000 tentativas e capturou {bCaught} Lendários. Contador de A depois: {a.capturePity[key]} (não mudou: {a.capturePity[key] == before}). Os contadores ficam no perfil de cada um (data.capturePity).`
	)
	local ha = { rareHunt = {} }
	local hb = { rareHunt = {} }
	for _ = 1, 30 do
		RareHunt.onDefeat(ha, config)
	end
	for _ = 1, 5000 do
		RareHunt.onDefeat(hb, config)
	end
	print(
		`- **Anti-azar individual**: A com 30 derrotas = {RareHunt.state(ha).Lendario}; B derrotou 5.000 e A continua {RareHunt.state(
			ha
		).Lendario} (faltam {RareHunt.left(ha, config, "Lendario")} para o garantido de A).`
	)
end
-- Canto escondido.
do
	local base = WildRare.chances(config, { luck = 1 })
	local hidden = WildRare.chances(config, { luck = 1, hidden = true })
	local campCycle = FIGHT_SECONDS
		+ config.Hunting.wildRespawnSeconds
		+ pacing.secondsOverheadPerFight
		+ 5
	local campPerHour = 3600 / campCycle
	local normalPerHour = 3600 / CYCLE
	print(
		string.format(
			"- **Acampar canto escondido** (x%d, renasce em %d s, ~%.0f derrotas/h ali): %.2f Lendários/h e %.3f Míticos/h só do sorteio, contra %.2f e %.3f caçando normal (%.0f derrotas/h). Com o anti-azar por cima: o campeiro ganha ~%.0f%% mais Lendários (o canto é 1 vaga e escondido; decidir se isso é recompensa ou exploração).",
			rareRules.hiddenMult,
			config.Hunting.wildRespawnSeconds,
			campPerHour,
			campPerHour * hidden.Lendario,
			campPerHour * hidden.Mitico,
			normalPerHour * base.Lendario,
			normalPerHour * base.Mitico,
			normalPerHour,
			(
				(
						campPerHour * hidden.Lendario
						+ campPerHour / rareRules.antiAzar.Lendario * (1 - hidden.Lendario) ^ 30
					)
					/ (normalPerHour * base.Lendario + normalPerHour / rareRules.antiAzar.Lendario * (1 - base.Lendario) ^ 30)
				- 1
			) * 100
		)
	)
	local lucky = WildRare.chances(config, { luck = 8, hidden = true, eventMult = 5 })
	print(
		string.format(
			"- **Teto por sorteio** (sorte x8 + canto + evento x5): Lendário %.1f%%, Mítico %.2f%% por derrota (teto maxChance).",
			lucky.Lendario * 100,
			lucky.Mitico * 100
		)
	)
end
do
	local afk = { rareHunt = {}, afkFarm = { active = true } }
	local spawnedForAfk = 0
	for _ = 1, 10000 do
		if RareHunt.onDefeat(afk, config) ~= nil then
			spawnedForAfk += 1
		end
	end
	print(
		`- **AFK na estação de farm**: 10.000 "derrotas" com a farm ligada → {spawnedForAfk} garantidos, contador {RareHunt.state(
			afk
		).Lendario}. E a farm AFK não derrota selvagens, então também não sorteia.`
	)
	local wild = { reservedFor = 111, reservedUntil = 75 }
	print(
		`- **Roubo de raro reservado**: outro jogador aos 10 s → bloqueado (faltam {math.floor(
			RareHunt.reservedFor(wild, 222, 10) or 0
		)} s); o dono → {if RareHunt.reservedFor(wild, 111, 10) == nil
			then "pode"
			else "bloqueado"}; outro aos 80 s → {if RareHunt.reservedFor(wild, 222, 80) == nil
			then "pode (reserva acabou)"
			else "bloqueado"}.`
	)
end
print("")
