-- Simulação de ritmo das estrelas: quantas horas de jogo até 1★..5★ por raridade.
-- `lune run tools/simulate_stars`  (opcional: `lune run tools/simulate_stars 500` = rodadas)
--
-- Modelo (premissas em Config/Pacing.luau; números de jogo nos outros configs):
-- - Jogador FOCADO numa espécie-alvo por raridade, jogando `playHoursPerDay` por dia.
-- - Cada ciclo: anda até um selvagem, luta (duração tirada do Battle.resolve com o
--   time de referência) e, se o alvo estava visível e o time venceu, faz o único
--   arremesso da luta (Hunting.throwsPerFight) com o selvagem derrotado.
--   Alvo visível = 1 − (1 − q)^wildCount, q = chance de nascer (Spawning.odds).
-- - Ganha drops de selvagem (moedas, cargas, fichas de ovo) a cada vitória e renda
--   passiva do inventário de referência; offline rende OFFLINE_INCOME_FACTOR por
--   até OFFLINE_CAP_SECONDS por dia.
-- - Ovos: se a espécie está num ovo liberado (zona inicial) ou ele tem fichas,
--   compra ovos com a sobra de moedas, guardando o custo da próxima fusão.
-- - Mítico usa o slime exclusivo do chefe (drop com pity), farmando o chefe.
-- - Funde sempre que tem 2 iguais e moedas (ou crédito Robux no cenário 3).
-- Cenários: normal (Carga Básica, fusão com moedas), pagante (carga premium em todo
-- arremesso), pagante+fusão Robux (premium + fusões pagas em Robux).

local process = require("@lune/process")

local config = require("./load_config")
local Constants = require("../src/shared/Constants")
local Battle = require("../src/shared/Battle")
local Capture = require("../src/shared/Capture")
local Drops = require("../src/shared/Drops")
local Fusion = require("../src/shared/Fusion")
local HatchRoll = require("../src/shared/HatchRoll")
local Spawning = require("../src/shared/Spawning")
local RNG = require("../src/shared/RNG")

local pacing = config.Pacing
local runs = tonumber(process.args[1]) or pacing.runs or 200
local START_ZONE = "clareira"
-- Ovos da incubadora por rodada (só para o relatório).
local breeds = 0

local function referenceIncome(): number
	-- Rodada 5: renda/segundo da prateleira de referência (só frascos expostos rendem).
	local total = 0
	for _, rarityId in pacing.referenceShelf or {} do
		total += (config.Flasks.perMinute[rarityId] or 0) / 60
	end
	return total
end

local currentTeam = pacing.referenceTeam

local function referenceTeam(): { any }
	local team = {}
	for index, entry in currentTeam do
		table.insert(
			team,
			Battle.fighterFromSlime({
				uid = `ref{index}`,
				slimeId = entry.slimeId,
				mutations = {},
				stars = entry.stars,
			}, config, `p{index}`)
		)
	end
	return team
end

-- Duração média (s) e taxa de vitória da luta contra `slimeId` no nível dado.
local function fightStats(slimeId: string, difficulty: number): (number, number)
	local rounds, wins = 0, 0
	local samples = 20
	for seed = 1, samples do
		local result = Battle.resolve(
			referenceTeam(),
			{ Battle.wildFighter(slimeId, difficulty, config) },
			seed * 7919,
			config
		)
		rounds += result.rounds
		if result.winner == "player" then
			wins += 1
		end
	end
	local seconds = 0.6 + (rounds / samples) * config.Hunting.battleRoundSeconds
	return seconds, wins / samples
end

local function bossFightStats(encounter: any): (number, number)
	local rounds, wins = 0, 0
	local samples = 10
	for seed = 1, samples do
		local result =
			Battle.resolve(referenceTeam(), { Battle.bossFighter(encounter) }, seed * 131, config)
		rounds += result.rounds
		if result.winner == "player" then
			wins += 1
		end
	end
	return 0.6 + (rounds / samples) * config.Hunting.battleRoundSeconds, wins / samples
end

-- Chance por ovo de sair a espécie (sorte 1). 0 se não está no ovo.
local function eggChance(egg: any, slimeId: string): number
	local zone = config.zonesById[egg.zoneId]
	local prepared = HatchRoll.prepare(
		egg,
		config.slimesById,
		config.Rarities,
		if zone ~= nil then zone.rarityWeights else nil
	)
	for _, rarity in HatchRoll.odds(prepared, 1) do
		for _, entry in rarity.slimes do
			if entry.id == slimeId then
				return entry.probability
			end
		end
	end
	return 0
end

type Scenario = { id: string, label: string, chargeId: string, robuxFusion: boolean }

local SCENARIOS: { Scenario } = {
	{
		id = "normal",
		label = "Normal (Carga Básica, fusão com moedas)",
		chargeId = pacing.normalChargeId,
		robuxFusion = false,
	},
	{
		id = "pagante",
		label = "Pagante (carga premium em todo arremesso)",
		chargeId = pacing.payerChargeId,
		robuxFusion = false,
	},
	{
		id = "pagante_fusao",
		label = "Pagante + fusões com Robux",
		chargeId = pacing.payerChargeId,
		robuxFusion = true,
	},
}

type Target = {
	rarityId: string,
	slimeId: string,
	biomeId: string,
	-- Preparado:
	encounter: any,
	q: number,
	superRare: boolean,
	level: number,
	visible: number,
	fightSeconds: number,
	targetWin: number,
	otherFightSeconds: number,
	boss: any?,
	bossSeconds: number,
	bossWin: number,
	eggs: { { egg: any, chance: number } },
}

local function prepareTarget(spec: any): Target
	currentTeam = if spec.team == "late" then pacing.lateTeam else pacing.referenceTeam
	local biome = config.biomesById[spec.biomeId]
	local encounter = config.encountersById[biome.encounterId]
	local q, superRare = 0, false
	local mostCommon, best = nil, -1
	for _, row in Spawning.odds(encounter, config) do
		if row.slimeId == spec.slimeId then
			q += row.probability
			superRare = superRare or row.superRare
		end
		if row.probability > best then
			best = row.probability
			mostCommon = row.slimeId
		end
	end
	local level = Spawning.difficulty(encounter, superRare, config)
	-- Rodada 7: perto do jogador ficam ~idleWildCount + perPlayerWilds (mapa 5x).
	local nearby = math.min(
		biome.wildCount,
		(biome.idleWildCount or biome.wildCount) + (config.Hunting.perPlayerWilds or 0)
	)
	local visible = 1 - (1 - q) ^ nearby
	local fightSeconds, targetWin = fightStats(spec.slimeId, level)
	local otherSeconds = fightStats(mostCommon :: string, encounter.difficulty)
	-- Chefe que dropa a espécie (ex.: exclusivo da caverna).
	local boss, bossSeconds, bossWin = nil, 0, 0
	for _, candidate in config.Encounters do
		if candidate.kind == "boss" then
			for _, drop in candidate.drops do
				if drop.kind == "slime" and drop.slimeId == spec.slimeId then
					boss = candidate
				end
			end
		end
	end
	if boss ~= nil then
		bossSeconds, bossWin = bossFightStats(boss)
	end
	local eggs = {}
	for _, egg in config.Eggs do
		local chance = eggChance(egg, spec.slimeId)
		if chance > 0 then
			table.insert(eggs, { egg = egg, chance = chance })
		end
	end
	return {
		rarityId = spec.rarityId,
		slimeId = spec.slimeId,
		biomeId = spec.biomeId,
		encounter = encounter,
		q = q,
		superRare = superRare,
		level = level,
		visible = visible,
		fightSeconds = fightSeconds,
		targetWin = targetWin,
		otherFightSeconds = otherSeconds,
		boss = boss,
		bossSeconds = bossSeconds,
		bossWin = bossWin,
		eggs = eggs,
	}
end

local function median(list: { number }): number
	if #list == 0 then
		return math.huge
	end
	table.sort(list)
	return list[math.floor((#list + 1) / 2)]
end

-- Uma rodada: devolve as horas de jogo até cada estrela (math.huge = não chegou)
-- e quantas cargas premium / fusões Robux usou.
local function runOnce(
	target: Target,
	scenario: Scenario,
	seed: number
): ({ number }, number, number)
	local rng = RNG.makeStream(seed)
	local rarity = config.raritiesById[target.rarityId]
	local rules = config.Combat.capture
	local charge = config.chargesById[scenario.chargeId]
	local basic = config.chargesById.carga_basica
	local chance = Capture.chance(
		Capture.baseFor(rarity, target.superRare, config.Hunting),
		Capture.chargeFactor(charge, rules),
		0,
		true,
		1,
		pacing.gunLevel or 1,
		rules,
		config.Gun
	)
	local passive = referenceIncome()
	local offlinePerDay = passive
		* math.min(config.Flasks.offlineCapSeconds, (24 - pacing.playHoursPerDay) * 3600)
		* (config.Flasks.offlineFactor or 1)
	local dayLength = pacing.playHoursPerDay * 3600
	local maxSeconds = pacing.maxHours * 3600

	local coins = Constants.STARTING_COINS
	local basicCharges = 5
	local tokens: { [string]: number } = {}
	local counts: { [number]: number } = {}
	for stars = 0, config.Fusion.maxStars do
		counts[stars] = 0
	end
	local reached = { math.huge, math.huge, math.huge, math.huge, math.huge }
	local pity = 0
	local dropPity: { [string]: number } = {}
	local bossPity: { [string]: number } = {}
	local premiumUsed, robuxFusions = 0, 0
	local t = 0
	local nextDay = dayLength
	local bossReadyAt = 0

	-- Cópias de 0★ que ainda faltam para o 5★ (o jogador focado para de juntar
	-- cópias extras: libera ou nem arremessa).
	local function copiesMissing(): number
		local have = 0
		for stars = 0, config.Fusion.maxStars do
			have += counts[stars] * 2 ^ stars
		end
		return Fusion.copiesFor(config.Fusion.maxStars) - have
	end

	local function addCopy()
		if copiesMissing() > 0 then
			counts[0] += 1
		end
	end

	local function applyDrop(entry: any)
		if entry == nil then
			return
		end
		if entry.kind == "currency" then
			coins += entry.amount or 0
		elseif entry.kind == "charge" and entry.chargeId == "carga_basica" then
			basicCharges += entry.amount or 1
		elseif entry.kind == "egg" then
			tokens[entry.eggId] = (tokens[entry.eggId] or 0) + 1
		elseif entry.kind == "slime" and entry.slimeId == target.slimeId then
			addCopy()
		end
	end

	local function tryFuse()
		local changed = true
		while changed do
			changed = false
			-- Da estrela mais alta para a mais baixa: moeda vai primeiro para subir o topo.
			for stars = config.Fusion.maxStars - 1, 0, -1 do
				if counts[stars] >= 2 then
					local cost = Fusion.cost(config, target.rarityId, stars + 1)
					if scenario.robuxFusion or coins >= cost then
						if scenario.robuxFusion then
							robuxFusions += 1
						else
							coins -= cost
						end
						counts[stars] -= 2
						counts[stars + 1] += 1
						changed = true
					end
				end
			end
		end
		for stars = 1, config.Fusion.maxStars do
			if reached[stars] == math.huge then
				local have = false
				for above = stars, config.Fusion.maxStars do
					if counts[above] > 0 then
						have = true
					end
				end
				if have then
					reached[stars] = t / 3600
				end
			end
		end
	end

	-- Moedas guardadas para a fusão mais cara que já está esperando (2 iguais).
	local function waitingFusionCost(): number
		local reserve = 0
		for stars = 0, config.Fusion.maxStars - 1 do
			if counts[stars] >= 2 then
				reserve = math.max(reserve, Fusion.cost(config, target.rarityId, stars + 1))
			end
		end
		return reserve
	end

	-- Incubadora de mutação (rodada 5). Pais da espécie-alvo: com 2+ cópias o ovo
	-- é 100% a espécie; com 1 cópia (par com outra espécie, sem mutante) é 50%.
	-- Com menos de 4 cópias os mesmos pais esperam a recarga entre ovos.
	local breeding = config.Breeding.byRarity[target.rarityId]
	local breedingAllowed = table.find(config.Breeding.excludedSlimeIds or {}, target.slimeId)
		== nil
	breeds = 0
	local function copies(): number
		local have = 0
		for stars = 0, config.Fusion.maxStars do
			have += counts[stars]
		end
		return have
	end
	local function breedOnce()
		local have = copies()
		if have < 1 or copiesMissing() <= 0 then
			return false
		end
		local reserve = if scenario.robuxFusion then 0 else waitingFusionCost()
		if coins - breeding.cost < reserve then
			return false
		end
		coins -= breeding.cost
		breeds += 1
		local copyChance = if have >= 2 then 1 else 0.5
		if rng() < copyChance then
			addCopy()
		end
		return true
	end
	-- Ovos por dia (tempo real): 1 deixado ao sair + os que cabem na hora de jogo,
	-- limitado pela recarga dos pais (com 4+ cópias dá para revezar pais).
	-- Ovos por dia (tempo real, fracionário): 1 deixado ao sair + os que cabem na
	-- hora de jogo, limitado pelo timer e pela recarga dos pais (com 4+ cópias dá
	-- para revezar pares e só o timer limita).
	local breedCredit = 0
	local function breedsPerDay(): number
		local online = if pacing.breedingOnline == true
			then math.floor(pacing.playHoursPerDay * 3600 / breeding.seconds)
			else 0
		local cycle = breeding.seconds + (if copies() >= 4 then 0 else breeding.cooldown)
		return math.min((pacing.breedingOfflinePerDay or 0) + online, 86400 / cycle)
	end

	local function hatch()
		for _, entry in target.eggs do
			local egg = entry.egg
			local unlocked = egg.zoneId == START_ZONE
			while (tokens[egg.id] or 0) > 0 do
				tokens[egg.id] -= 1
				if rng() < entry.chance then
					addCopy()
				end
			end
			if unlocked then
				local reserve = if scenario.robuxFusion then 0 else waitingFusionCost()
				while coins - egg.cost >= reserve and copiesMissing() > 0 do
					coins -= egg.cost
					t += pacing.secondsPerHatch or 3
					if rng() < entry.chance then
						addCopy()
					end
				end
			end
		end
	end

	while t < maxSeconds and reached[config.Fusion.maxStars] == math.huge do
		local cycle: number
		if target.boss ~= nil then
			-- Farm do chefe: luta quando ele volta; no intervalo, selvagens comuns.
			if t >= bossReadyAt then
				cycle = pacing.secondsToEngage + target.bossSeconds + pacing.secondsOverheadPerFight
				if rng() < target.bossWin then
					local entry, nextPity = Drops.roll(target.boss.drops, 1, rng, bossPity, true)
					bossPity = nextPity
					applyDrop(entry)
					bossReadyAt = t + cycle + target.boss.boss.respawnSeconds
				end
			else
				cycle = pacing.secondsToEngage
					+ target.otherFightSeconds
					+ pacing.secondsOverheadPerFight
				local entry, nextPity = Drops.roll(target.encounter.drops, 1, rng, dropPity, true)
				dropPity = nextPity
				applyDrop(entry)
			end
		else
			local isTarget = rng() < target.visible
			local fight = if isTarget then target.fightSeconds else target.otherFightSeconds
			cycle = pacing.secondsToEngage + fight + pacing.secondsOverheadPerFight
			if not isTarget then
				cycle += pacing.secondsPerSearch
			end
			local won = rng() < (if isTarget then target.targetWin else 1)
			if won then
				local entry, nextPity = Drops.roll(target.encounter.drops, 1, rng, dropPity, true)
				dropPity = nextPity
				applyDrop(entry)
			end
			if isTarget and won and copiesMissing() > 0 then
				local canThrow = true
				if charge.premium then
					premiumUsed += 1
				elseif basicCharges > 0 then
					basicCharges -= 1
				elseif coins >= basic.softCost then
					coins -= basic.softCost
				else
					canThrow = false
				end
				if canThrow then
					local success, nextPity = Capture.attempt(chance, rng, pity, rarity.capturePity)
					pity = nextPity
					if success then
						addCopy()
					end
				end
			end
		end
		t += cycle
		coins += passive * cycle
		if t >= nextDay then
			nextDay += dayLength
			coins += offlinePerDay
			if breedingAllowed then
				breedCredit += breedsPerDay()
				while breedCredit >= 1 do
					breedCredit -= 1
					breedOnce()
				end
			end
		end
		tryFuse()
		hatch()
		tryFuse()
	end
	return reached, premiumUsed, robuxFusions
end

local function formatHours(hours: number): string
	if hours == math.huge then
		return "   >" .. tostring(pacing.maxHours) .. "h"
	end
	return string.format("%7.1fh", hours)
end

local function formatDays(hours: number): string
	if hours == math.huge then
		return "—"
	end
	return string.format("%.1f d", hours / pacing.playHoursPerDay)
end

print("Simulação de estrelas (horas de JOGO até 1★..5★, mediana de " .. runs .. " rodadas)")
print(
	string.format(
		"Jogador: %d h/dia, renda passiva de referência %.2f moedas/s (%.0f/h), offline x%.2f",
		pacing.playHoursPerDay,
		referenceIncome(),
		referenceIncome() * 3600,
		config.Flasks.offlineFactor or 1
	)
)
print("")

local summary: { [string]: { [string]: { number } } } = {}
for _, spec in pacing.targets do
	local target = prepareTarget(spec)
	local definition = config.slimesById[target.slimeId]
	print(
		string.format(
			"%s — %s (%s): nasce %.3f%% no bioma, visível %.1f%%/ciclo, luta %.0fs (vitória %.0f%%)%s%s",
			target.rarityId,
			definition.displayName,
			target.biomeId,
			target.q * 100,
			target.visible * 100,
			target.fightSeconds,
			target.targetWin * 100,
			if target.boss ~= nil then `, drop do chefe {target.boss.displayName}` else "",
			if #target.eggs > 0 then `, em {#target.eggs} ovo(s)` else ""
		)
	)
	summary[target.rarityId] = {}
	for _, scenario in SCENARIOS do
		local perStar: { { number } } = { {}, {}, {}, {}, {} }
		local premium, robux = 0, 0
		for run = 1, runs do
			local reached, premiumUsed, robuxFusions = runOnce(target, scenario, run * 104729)
			for stars = 1, 5 do
				table.insert(perStar[stars], reached[stars])
			end
			premium += premiumUsed
			robux += robuxFusions
		end
		local medians = {}
		local cells = {}
		for stars = 1, 5 do
			medians[stars] = median(perStar[stars])
			table.insert(cells, formatHours(medians[stars]))
		end
		summary[target.rarityId][scenario.id] = medians
		local extra = ""
		if scenario.id ~= "normal" then
			extra = string.format("  (≈%d cargas premium", math.floor(premium / runs + 0.5))
			if scenario.robuxFusion then
				extra ..= string.format(", %d fusões Robux", math.floor(robux / runs + 0.5))
			end
			extra ..= ")"
		end
		print(
			string.format(
				"  %-42s %s  | 5★ = %s%s",
				scenario.label,
				table.concat(cells, " "),
				formatDays(medians[5]),
				extra
			)
		)
	end
	local normal = summary[target.rarityId].normal[5]
	local payer = summary[target.rarityId].pagante[5]
	if normal ~= math.huge and payer ~= math.huge and payer > 0 then
		print(string.format("  Pagante chega no 5★ %.2fx mais rápido.", normal / payer))
	end
	print("")
end
