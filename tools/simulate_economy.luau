-- Rodada 8 (0.9/0.10): simulação da economia de moedas por 30 dias.
-- `lune run tools/simulate_economy`  (opcional: rodadas, padrão 40)
--
-- Jogador de 1 h/dia e de 3 h/dia. Usa as regras puras do jogo (Drops, Spawning,
-- Capture, Fusion, EggRules, Breeding, SellRules) e as premissas de Config/Pacing.
--
-- FONTES: derrotas de selvagens (Drops), frascos da prateleira (online e
-- offline), missões diárias/semanais, loot de chefe, venda ao Comprador.
-- GASTOS: Cargas Básicas (cada arremesso), fusão/estrelas, treino de IV,
-- mutação, expansões (prateleira, pistola, espaço de ovos), cosméticos.
-- (Taxa de troca fica fora: depende de outro jogador.)
--
-- Estratégia do jogador simulado (simples e gananciosa, em ordem de prioridade):
--   1. Funde toda dupla igual (mesma espécie e estrelas) que conseguir pagar.
--   2. Expõe na prateleira os slimes que mais rendem; compra slot/pistola quando
--      sobra o dobro do preço.
--   3. Mutação: quando o laboratório está livre, mistura as 3 "sobras" de maior
--      raridade (slimes fora da prateleira que não têm par para fundir).
--   4. Treina IV (até as sessões do dia) e compra cosmético com o excedente.
--   5. Armazém cheio: vende as sobras de menor valor.
-- Relatório: saldo médio por dia, total de cada fonte/gasto e dia do 1º Lendário
-- e do 1º Mítico pela mutação (e por qualquer fonte).

local process = require("@lune/process")

local config = require("./load_config")
local Drops = require("../src/shared/Drops")
local Spawning = require("../src/shared/Spawning")
local Capture = require("../src/shared/Capture")
local Fusion = require("../src/shared/Fusion")
local EggRules = require("../src/shared/EggRules")
local Breeding = require("../src/shared/Breeding")
local SellRules = require("../src/shared/SellRules")
local Shelf = require("../src/shared/Shelf")
local Potential = require("../src/shared/Potential")
local RNG = require("../src/shared/RNG")

local runs = tonumber(process.args[1]) or 40
local DAYS = tonumber(process.args[2]) or 30
local pacing = config.Pacing

-- Zona em que o jogador caça por dia de jogo (progressão aproximada).
local ZONE_BY_DAY = { "clareira", "clareira", "vulcao", "vulcao", "pantano", "pantano", "caverna" }
local FIGHT_SECONDS = 14
local MAX_SLOTS = 60
local BOSSES = { "boss_vulcao", "boss_pantano", "boss_caverna" }

local PROFILES = {
	{ id = "1h", hours = 1, bossesPerDay = 1, trainSessions = 2, cosmeticReserve = 20000 },
	{ id = "3h", hours = 3, bossesPerDay = 3, trainSessions = 6, cosmeticReserve = 40000 },
}

local wildByZone: { [string]: any } = {}
for _, encounter in config.Encounters do
	if encounter.kind == "wild" and wildByZone[encounter.zoneId] == nil then
		wildByZone[encounter.zoneId] = encounter
	end
end

local function rarityOf(slimeId: string): string
	local def = config.slimesById[slimeId]
	return if def ~= nil then def.rarityId else "Comum"
end

local function order(rarityId: string): number
	return config.raritiesById[rarityId].order
end

local function runOnce(profile: any, seed: number): any
	local rng = RNG.makeStream(seed)
	local counter = 0
	local function uid(): string
		counter += 1
		return `s{counter}`
	end
	local data: any = {
		coins = 500,
		inventory = {},
		maxSlots = MAX_SLOTS,
		eggBag = {},
		eggPity = {},
		dex = {},
		stats = {},
		shelfSlots = config.Showcase.baseSlots,
		gunLevel = config.Gun.startLevel,
	}
	local sources: { [string]: number } = {}
	local sinks: { [string]: number } = {}
	local function earn(kind: string, amount: number)
		data.coins += amount
		sources[kind] = (sources[kind] or 0) + amount
	end
	local function spend(kind: string, amount: number)
		data.coins -= amount
		sinks[kind] = (sinks[kind] or 0) + amount
	end
	local firstLegendary, firstMythic = math.huge, math.huge
	local firstLegendaryMut, firstMythicMut = math.huge, math.huge
	local mutations = 0
	local function addSlime(slimeId: string, day: number, viaMutation: boolean, ivs: any?)
		table.insert(data.inventory, {
			uid = uid(),
			slimeId = slimeId,
			stars = 0,
			mutations = {},
			auraId = "",
			ivs = ivs or Potential.roll(config, rng, 0),
			obtainedAt = 0,
		})
		local rarityId = rarityOf(slimeId)
		if rarityId == "Lendario" or rarityId == "Mitico" then
			firstLegendary = math.min(firstLegendary, day)
			if viaMutation then
				firstLegendaryMut = math.min(firstLegendaryMut, day)
			end
		end
		if rarityId == "Mitico" then
			firstMythic = math.min(firstMythic, day)
			if viaMutation then
				firstMythicMut = math.min(firstMythicMut, day)
			end
		end
	end

	local function shelfIncomePerSecond(): number
		local rates = {}
		for _, slime in data.inventory do
			local rate = (config.Flasks.perMinute[rarityOf(slime.slimeId)] or 0)
				* (1 + config.Flasks.starBonus * (slime.stars or 0))
			table.insert(rates, rate)
		end
		table.sort(rates, function(a, b)
			return a > b
		end)
		local total = 0
		for index = 1, math.min(#rates, data.shelfSlots) do
			total += rates[index]
		end
		return total / 60
	end

	local function tryFuse()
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
					if data.coins >= cost then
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

	-- Sobras: fora da prateleira e sem par para fundir.
	local function spares(): { any }
		local shelf = {}
		local sortedBy = table.clone(data.inventory)
		table.sort(sortedBy, function(a, b)
			return order(rarityOf(a.slimeId)) * 10 + (a.stars or 0)
				> order(rarityOf(b.slimeId)) * 10 + (b.stars or 0)
		end)
		for index = 1, math.min(#sortedBy, data.shelfSlots + 3) do
			shelf[sortedBy[index]] = true
		end
		local counts: { [string]: number } = {}
		for _, slime in data.inventory do
			local key = `{slime.slimeId}#{slime.stars or 0}`
			counts[key] = (counts[key] or 0) + 1
		end
		local list = {}
		for _, slime in data.inventory do
			if not shelf[slime] and counts[`{slime.slimeId}#{slime.stars or 0}`] == 1 then
				table.insert(list, slime)
			end
		end
		return list
	end

	local labReadyAt = 0
	local pendingChild: any = nil
	local function tryMutation(now: number, day: number)
		if pendingChild ~= nil and now >= labReadyAt then
			addSlime(pendingChild, day, true, nil)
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
			return order(rarityOf(a.slimeId)) * 10 + (a.stars or 0)
				> order(rarityOf(b.slimeId)) * 10 + (b.stars or 0)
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
		local slimeId = Breeding.rollFor(config, inputs, rng, nil)
		pendingChild = slimeId
		labReadyAt = now + plan.seconds
		mutations += 1
	end

	local function sellOverflow()
		if #data.inventory < MAX_SLOTS - 5 then
			return
		end
		local list = spares()
		table.sort(list, function(a, b)
			return SellRules.price(config, a) < SellRules.price(config, b)
		end)
		for index = 1, math.min(#list, 15) do
			earn("venda", SellRules.price(config, list[index]))
			table.remove(data.inventory, table.find(data.inventory, list[index]))
		end
	end

	local function openEggs(day: number)
		for key, amount in data.eggBag do
			if type(amount) == "number" and amount > 0 and #data.inventory + amount < MAX_SLOTS then
				for _, row in EggRules.open(data, config, key, amount, 1, rng, uid, 0) do
					-- EggRules.open já pôs no inventário; registra marcos.
					local rarityId = row.rarityId
					if rarityId == "Lendario" or rarityId == "Mitico" then
						firstLegendary = math.min(firstLegendary, day)
					end
					if rarityId == "Mitico" then
						firstMythic = math.min(firstMythic, day)
					end
				end
			end
		end
	end

	local basic = config.chargesById.carga_basica
	local rules = config.Combat.capture
	local daily = {}
	local cycle = pacing.secondsToEngage
		+ FIGHT_SECONDS
		+ pacing.secondsOverheadPerFight
		+ pacing.secondsPerSearch * 0.5
	local dropPity = {}
	local bossPity = {}
	local freeCharges = 0
	local clock = 0
	for day = 1, DAYS do
		local start = data.coins
		local zone = ZONE_BY_DAY[math.min(day, #ZONE_BY_DAY)]
		local encounter = wildByZone[zone]
		local fights = math.floor(profile.hours * 3600 / cycle)
		local trainLeft = profile.trainSessions
		for fight = 1, fights do
			local now = clock + fight * cycle
			local slimeId, superRare = Spawning.roll(encounter, config, rng)
			local entry, nextPity = Drops.roll(encounter.drops, 1, rng, dropPity, true)
			dropPity = nextPity
			if entry ~= nil then
				if entry.kind == "currency" then
					earn("derrotas", entry.amount or 0)
				elseif entry.kind == "charge" and entry.chargeId == "carga_basica" then
					freeCharges += entry.amount or 1
				end
			end
			for _, key in EggRules.wildDrops(config, zone, rng) do
				EggRules.add(data, config, key, 1)
			end
			-- Um arremesso por luta (Carga Básica) se ainda cabe no armazém.
			if #data.inventory < MAX_SLOTS then
				local canThrow = true
				if freeCharges > 0 then
					freeCharges -= 1
				elseif data.coins >= basic.softCost then
					spend("cargas", basic.softCost)
				else
					canThrow = false
				end
				if canThrow then
					local rarity = config.raritiesById[rarityOf(slimeId)]
					local chance = Capture.chance(
						Capture.baseFor(rarity, superRare, config.Hunting),
						1,
						0,
						true,
						1,
						data.gunLevel,
						rules,
						config.Gun
					)
					if rng() < chance then
						addSlime(slimeId, day, false, nil)
					end
				end
			end
			earn("frascos", shelfIncomePerSecond() * cycle)
			if fight % 20 == 0 then
				tryFuse()
				tryMutation(now, day)
				sellOverflow()
				if trainLeft > 0 and #data.inventory > 0 then
					local cost = config.Potential.training.coins.baseCost * 2
					if data.coins >= cost * 3 then
						spend("treino_iv", cost)
						trainLeft -= 1
					end
				end
			end
		end
		-- Chefes do dia: loot e Ovo de Chefe garantido.
		for index = 1, profile.bossesPerDay do
			local boss = config.encountersById[BOSSES[((index - 1) % #BOSSES) + 1]]
			if boss ~= nil then
				local entry, nextPity = Drops.roll(boss.drops, 1, rng, bossPity, true)
				bossPity = nextPity
				if entry ~= nil and entry.kind == "currency" then
					earn("chefes", entry.amount or 0)
				elseif entry ~= nil and entry.kind == "slime" then
					addSlime(entry.slimeId, day, false, nil)
				end
				EggRules.add(data, config, "chefe", 1)
			end
		end
		openEggs(day)
		-- Missões: todas as diárias (média) e as semanais no 7º dia.
		local dailyCoins = 0
		for _, mission in config.Missions.daily do
			dailyCoins += (mission.reward or {}).coins or 0
		end
		earn("missoes", dailyCoins / #config.Missions.daily * config.Missions.dailyCount)
		if day % 7 == 0 then
			local weeklyCoins = 0
			for _, mission in config.Missions.weekly do
				weeklyCoins += (mission.reward or {}).coins or 0
			end
			earn("missoes", weeklyCoins / #config.Missions.weekly * config.Missions.weeklyCount)
		end
		-- Offline: frascos × fator, até o teto.
		local offlineSeconds =
			math.min(config.Flasks.offlineCapSeconds, (24 - profile.hours) * 3600)
		earn("frascos", shelfIncomePerSecond() * offlineSeconds * config.Flasks.offlineFactor)
		clock += 86400
		tryMutation(clock, day)
		tryFuse()
		-- Expansões quando sobra o dobro do preço.
		if data.shelfSlots < config.Showcase.maxSlots then
			local cost = Shelf.upgradeCost(data.shelfSlots, config.Showcase)
			if data.coins >= cost * 2 then
				spend("expansoes", cost)
				data.shelfSlots += 1
			end
		end
		if data.gunLevel < config.Gun.maxLevel then
			local cost = Shelf.gunUpgradeCost(data.gunLevel, config.Gun)
			if data.coins >= cost * 2 then
				spend("expansoes", cost)
				data.gunLevel += 1
			end
		end
		local eggCost = EggRules.expandCost(data, config)
		if
			eggCost ~= nil
			and EggRules.bagUsed(data, config) >= EggRules.bagMax(data, config) - 2
			and data.coins >= eggCost * 2
		then
			spend("expansoes", eggCost)
			EggRules.expand(data, config)
		end
		-- Cosmético (Raro, 5.000) com o excedente acima da reserva.
		while data.coins > profile.cosmeticReserve + 5000 do
			spend("cosmeticos", 5000)
		end
		table.insert(daily, { start = start, finish = data.coins, slimes = #data.inventory })
	end
	return {
		daily = daily,
		sources = sources,
		sinks = sinks,
		firstLegendary = firstLegendary,
		firstMythic = firstMythic,
		firstLegendaryMut = firstLegendaryMut,
		firstMythicMut = firstMythicMut,
		mutations = mutations,
	}
end

local function median(list: { number }): number
	table.sort(list)
	return list[math.max(1, math.floor((#list + 1) / 2))]
end

local function fmt(value: number): string
	if value == math.huge then
		return `>{DAYS}`
	end
	return tostring(value)
end

local only = process.args[3]
for _, profile in PROFILES do
	if only ~= nil and profile.id ~= only then
		continue
	end
	local balances: { { number } } = {}
	local earned: { { number } } = {}
	local totalsIn: { [string]: number } = {}
	local totalsOut: { [string]: number } = {}
	local fl, fm, flm, fmm, muts = {}, {}, {}, {}, {}
	for run = 1, runs do
		local result = runOnce(profile, run * 104729 + profile.hours)
		for day, row in result.daily do
			balances[day] = balances[day] or {}
			table.insert(balances[day], row.finish)
			earned[day] = earned[day] or {}
			table.insert(earned[day], row.finish - row.start)
		end
		for kind, amount in result.sources do
			totalsIn[kind] = (totalsIn[kind] or 0) + amount / runs
		end
		for kind, amount in result.sinks do
			totalsOut[kind] = (totalsOut[kind] or 0) + amount / runs
		end
		table.insert(fl, result.firstLegendary)
		table.insert(fm, result.firstMythic)
		table.insert(flm, result.firstLegendaryMut)
		table.insert(fmm, result.firstMythicMut)
		table.insert(muts, result.mutations)
	end
	print(`=== Jogador {profile.id}/dia, {DAYS} dias, mediana de {runs} rodadas ===`)
	print("dia  saldo   (variação no dia)")
	for day = 1, DAYS do
		if day <= 7 or day % 5 == 0 then
			print(string.format("%3d  %7d (%+d)", day, median(balances[day]), median(earned[day])))
		end
	end
	local totalIn, totalOut = 0, 0
	print(`Fontes (média total em {DAYS} dias):`)
	local kinds = {}
	for kind in totalsIn do
		table.insert(kinds, kind)
	end
	table.sort(kinds)
	for _, kind in kinds do
		totalIn += totalsIn[kind]
		print(string.format("  + %-10s %9d", kind, totalsIn[kind]))
	end
	print(`Gastos (média total em {DAYS} dias):`)
	kinds = {}
	for kind in totalsOut do
		table.insert(kinds, kind)
	end
	table.sort(kinds)
	for _, kind in kinds do
		totalOut += totalsOut[kind]
		print(string.format("  - %-10s %9d", kind, totalsOut[kind]))
	end
	print(
		string.format(
			"  entrou %d, saiu %d (%.0f%% gasto)",
			totalIn,
			totalOut,
			totalOut / math.max(1, totalIn) * 100
		)
	)
	print(
		`Mutações em {DAYS} dias: {median(muts)}. 1º Lendário+: dia {fmt(median(fl))} (pela mutação: {fmt(
			median(flm)
		)}). `
			.. `1º Mítico: dia {fmt(median(fm))} (pela mutação: {fmt(median(fmm))}).`
	)
	print("")
end
