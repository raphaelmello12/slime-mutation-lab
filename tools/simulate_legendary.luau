-- Rodada 12: quantos Lendários/Míticos selvagens um jogador VÊ por hora.
-- Rodada 14: modelo POR JOGADOR (shared/RareHunt + shared/WildRare):
--   (a) cada derrota faz o slime renascer; o renascimento sorteia um raro com
--       `wildRare.chance` (sem dividir pelos jogadores), perto de quem derrotou;
--   (b) anti-azar: `wildRare.antiAzar` derrotas do próprio jogador sem um raro
--       dele = um garantido.
-- E a CAPTURA: o raro não foge; o jogador tenta até capturar (Capture.attempt
-- com a pity individual `_super`), ~3 s por tentativa, com Básica ou Boa.
--
-- `lune run tools/simulate_legendary [horas=400] [semente=9]`
--
-- Lutas por hora por jogador vêm do teste de carga (tools/load_test_wilds: 15-35 s
-- de luta, 5-20 s parado, disputa por selvagens), em 1, 10 e 30 jogadores. O
-- relatório mostra por HORA DE CAÇA ATIVA e por hora de jogo (70% caçando).

local process = require("@lune/process")
local config = require("./load_config")
local WildRare = require("../src/shared/WildRare")
local RareHunt = require("../src/shared/RareHunt")
local Capture = require("../src/shared/Capture")
local ChargeShop = require("../src/shared/ChargeShop")
local RNG = require("../src/shared/RNG")

-- selene: allow(global_usage)
_G.__LOAD_TEST_AS_MODULE = true
local LoadTest = require("./load_test_wilds")

local HOURS = tonumber(process.args[1]) or 400
local SEED = tonumber(process.args[2]) or 9
-- Rodada 17: "ritmos" = só os cenários de ritmo fixo (40/60/80/95 derrotas/h
-- × 1/10/30 jogadores), para o garantido por tempo de caça ativa.
local MODE = process.args[3] or "todos"
-- Relógio de parede simulado (os.time) para o garantido por tempo.
local EPOCH = 1796601600
local HUNT_SHARE = 0.7
local SECONDS_PER_ATTEMPT = 3 -- segurar 2 s + recarga
local RARE_FIGHT_SECONDS = 30 -- luta contra o raro (mais forte que o normal)
local rules = config.Hunting.wildRare

local Sim = {}

-- Um jogador caçando `hours` horas ativas com `fightsPerHour` derrotas por hora.
-- Devolve as métricas dele. `chargeId` = carga usada nos raros.
function Sim.hunter(fightsPerHour: number, hours: number, seed: number, chargeId: string): any
	local rng = RNG.makeStream(seed)
	local data: any = { capturePity = {}, rareHunt = {} }
	local biome = config.Hunting.biomes[1]
	local fightSeconds = 3600 / fightsPerHour
	local t = 0
	local limit = hours * 3600
	local result = {
		seen = { Lendario = 0, Mitico = 0 },
		bySource = { sorteio = 0, garantia = 0 },
		captured = { Lendario = 0, Mitico = 0 },
		attempts = { Lendario = 0, Mitico = 0 },
		firstSeen = {},
		firstCaught = {},
		gaps = { Lendario = {}, Mitico = {} },
		lastSeen = { Lendario = 0, Mitico = 0 },
		defeats = 0,
		reasons = { derrotas = 0, tempo = 0, sorteio = 0 },
	}
	local chance = {
		Lendario = Capture.chargeChance(
			config,
			{ rarityId = "Lendario", superRare = true, hpFraction = 0, stunned = true },
			chargeId,
			1,
			1
		),
		Mitico = Capture.chargeChance(
			config,
			{ rarityId = "Mitico", superRare = true, hpFraction = 0, stunned = true },
			chargeId,
			1,
			1
		),
	}
	local function seeRare(rarityId: string, source: string)
		result.seen[rarityId] += 1
		result.bySource[source] += 1
		if result.firstSeen[rarityId] == nil then
			result.firstSeen[rarityId] = t / 3600
		end
		table.insert(result.gaps[rarityId], (t - result.lastSeen[rarityId]) / 3600)
		result.lastSeen[rarityId] = t
		RareHunt.reset(data, rarityId)
		-- Luta e tenta até capturar (o raro não foge; a pity é dele).
		t += RARE_FIGHT_SECONDS
		local key = Capture.pityKey(rarityId, true)
		local pityAt = Capture.pityAt(config, rarityId, true)
		while true do
			local count = data.capturePity[key] or 0
			local success, nextPity = Capture.attempt(chance[rarityId], rng, count, pityAt)
			data.capturePity[key] = Capture.pityAfter(count, success, nextPity, true)
			result.attempts[rarityId] += 1
			t += SECONDS_PER_ATTEMPT
			if success then
				result.captured[rarityId] += 1
				if result.firstCaught[rarityId] == nil then
					result.firstCaught[rarityId] = t / 3600
				end
				break
			end
		end
	end
	while t < limit do
		-- Rodada 17: o intervalo entre derrotas varia (0,5× a 1,5× da média).
		t += fightSeconds * (0.5 + rng())
		result.defeats += 1
		local due, reason = RareHunt.onDefeat(data, config, EPOCH + math.floor(t))
		if due ~= nil then
			result.reasons[reason or "derrotas"] += 1
			seeRare(due, "garantia")
		else
			local _, rarityId = WildRare.roll(config, biome, rng, {})
			if rarityId ~= nil then
				result.reasons.sorteio += 1
				seeRare(rarityId, "sorteio")
			end
		end
	end
	result.hours = t / 3600
	return result
end

local function percentile(list: { number }, p: number): number
	if #list == 0 then
		return 0
	end
	local sorted = table.clone(list)
	table.sort(sorted)
	return sorted[math.clamp(math.ceil(#sorted * p), 1, #sorted)]
end

local function mean(list: { number }): number
	local total = 0
	for _, value in list do
		total += value
	end
	return if #list > 0 then total / #list else 0
end

-- Cenários: `count` jogadores (todos na Clareira ou espalhados).
function Sim.scenarios(mode: string?): { any }
	local biomes = config.Hunting.biomes
	local list = {}
	local base = {
		{ name = "1 jogador", count = 1, mode = "clareira" },
		-- Ritmo mais lento (Config/Pacing: andar + luta + menus ≈ 77 lutas/h).
		{ name = "1 jogador, ritmo do Pacing", count = 1, mode = "clareira", fixedFph = 77 },
		{ name = "10 espalhados", count = 10, mode = "espalhados" },
		{ name = "10 na Clareira", count = 10, mode = "clareira" },
		{ name = "30 espalhados", count = 30, mode = "espalhados" },
		{ name = "30 na Clareira", count = 30, mode = "clareira" },
	}
	if mode == "ritmos" then
		base = {}
		for _, fph in { 40, 60, 80, 95 } do
			for _, count in { 1, 10, 30 } do
				table.insert(base, {
					name = `{fph}/h, {count} jogador(es)`,
					count = count,
					mode = if count == 30 then "clareira" else "espalhados",
					fixedFph = fph,
				})
			end
		end
	end
	for _, scenario in base do
		local placement = {}
		for index = 1, scenario.count do
			placement[index] = if scenario.mode == "clareira"
				then "clareira"
				else biomes[(index - 1) % #biomes + 1].id
		end
		scenario.placement = placement
		table.insert(list, scenario)
	end
	return list
end

function Sim.run(hours: number, seed: number, chargeId: string, mode: string?): { any }
	local rows = {}
	for _, scenario in Sim.scenarios(mode) do
		local fph = scenario.fixedFph
		if fph == nil then
			fph = LoadTest.run(scenario.name, scenario.placement, 1800, seed).fightsPerHour
		end
		-- Vários jogadores = várias corridas independentes (o contador é de cada um).
		local runs = math.max(scenario.count, 12)
		local agg = {
			firstL = {},
			firstM = {},
			caughtL = {},
			caughtM = {},
			perHourL = {},
			perHourM = {},
			gapL = {},
			gapM = {},
			attemptsL = {},
			attemptsM = {},
			fromRoll = 0,
			total = 0,
			byTime = 0,
		}
		for run = 1, runs do
			local r = Sim.hunter(fph, hours, seed * 7919 + run * 104729, chargeId)
			table.insert(agg.firstL, r.firstSeen.Lendario or math.huge)
			table.insert(agg.firstM, r.firstSeen.Mitico or math.huge)
			table.insert(agg.caughtL, r.firstCaught.Lendario or math.huge)
			table.insert(agg.caughtM, r.firstCaught.Mitico or math.huge)
			table.insert(agg.perHourL, r.seen.Lendario / r.hours)
			table.insert(agg.perHourM, r.seen.Mitico / r.hours)
			for _, g in r.gaps.Lendario do
				table.insert(agg.gapL, g)
			end
			for _, g in r.gaps.Mitico do
				table.insert(agg.gapM, g)
			end
			table.insert(agg.attemptsL, r.attempts.Lendario / math.max(r.captured.Lendario, 1))
			table.insert(agg.attemptsM, r.attempts.Mitico / math.max(r.captured.Mitico, 1))
			agg.fromRoll += r.bySource.sorteio
			agg.byTime += r.reasons.tempo
			agg.total += r.bySource.sorteio + r.bySource.garantia
		end
		local perL, perM = mean(agg.perHourL), mean(agg.perHourM)
		-- Raros vivos ao mesmo tempo no bioma mais cheio (aprox.): nascimentos/s ×
		-- tempo médio de vida (reserva + luta + tentativas, ~2-4 min).
		local maxInBiome = 0
		local inBiome: { [string]: number } = {}
		for _, biomeId in scenario.placement do
			inBiome[biomeId] = (inBiome[biomeId] or 0) + 1
			maxInBiome = math.max(maxInBiome, inBiome[biomeId])
		end
		local lifeSeconds = RARE_FIGHT_SECONDS
			+ SECONDS_PER_ATTEMPT * (mean(agg.attemptsL) + mean(agg.attemptsM)) / 2
			+ 60
		table.insert(rows, {
			name = scenario.name,
			count = scenario.count,
			fph = fph,
			perL = perL,
			perM = perM,
			serverL = perL * scenario.count,
			serverM = perM * scenario.count,
			firstL = percentile(agg.firstL, 0.5),
			firstM = percentile(agg.firstM, 0.5),
			caughtL = percentile(agg.caughtL, 0.5),
			caughtM = percentile(agg.caughtM, 0.5),
			gapL90 = percentile(agg.gapL, 0.9),
			gapM90 = percentile(agg.gapM, 0.9),
			gapLmax = percentile(agg.gapL, 1),
			gapMmax = percentile(agg.gapM, 1),
			attemptsL = mean(agg.attemptsL),
			attemptsM = mean(agg.attemptsM),
			rollShare = agg.fromRoll / math.max(agg.total, 1),
			timeShare = agg.byTime / math.max(agg.total, 1),
			aliveInBiome = (perL + perM) * maxInBiome * lifeSeconds / 3600,
			-- Avisos por hora para quem está no servidor: Míticos de todos + Lendários
			-- próprios (os de quem está perto somam um pouco a mais).
			noticesPerHour = perM * scenario.count + perL,
		})
	end
	return rows
end

local function hoursText(value: number): string
	if value == math.huge then
		return "nunca"
	end
	if value < 1 then
		return string.format("%.0f min", value * 60)
	end
	return string.format("%.1f h", value)
end

local function timeText(): string
	local active = rules.activeTime
	if type(active) ~= "table" then
		return " (sem garantido por tempo)"
	end
	return ` ou {active.seconds.Lendario / 60} min / {active.seconds.Mitico / 3600} h de caça ativa (mín. {active.minDefeats.Lendario} / {active.minDefeats.Mitico} derrotas), o que vier primeiro`
end

-- selene: allow(global_usage)
if not _G.__LEGENDARY_AS_MODULE then
	local sr = config.Hunting.superRare
	print(
		`# Lendário/Mítico selvagem por jogador (rodada 17), {HOURS} h de caça por jogador simulado`
	)
	print("")
	print(
		`Sorteio por renascimento depois de derrota: Lendário 1/{math.floor(
			1 / rules.chance.Lendario + 0.5
		)}, Mítico 1/{math.floor(1 / rules.chance.Mitico + 0.5)} (sem dividir pelos jogadores). Anti-azar: {rules.antiAzar.Lendario} / {rules.antiAzar.Mitico} derrotas{timeText()}. Captura no atordoado: {sr.captureBase.Lendario * 100}% / {sr.captureBase.Mitico * 100}% com pity {sr.capturePity.Lendario} / {sr.capturePity.Mitico}. Tempo = horas de CAÇA ATIVA (divida por {HUNT_SHARE} para horas de jogo).`
	)
	for _, chargeId in { "carga_basica", "carga_boa" } do
		local charge = config.chargesById[chargeId]
		local unit = ChargeShop.cheapestUnit(config, chargeId) or charge.softCost
		print("")
		print(`## Com {charge.displayName} nos raros ({unit} moedas cada no maior pacote)`)
		print("")
		print(
			"| Cenário | Derrotas/h por jogador | Lendários/h por jogador | Míticos/h por jogador | Lendários/h no servidor | Míticos/h no servidor | 1º Lendário visto (mediana) | 1º Lendário capturado | 1º Mítico visto | 1º Mítico capturado | Tentativas por Lendário | Tentativas por Mítico | Intervalo Lendário P90 / máx | Intervalo Mítico P90 / máx | % vindos do sorteio | % garantido por tempo | Raros vivos no bioma mais cheio | Avisos/h por jogador |"
		)
		print("|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|")
		for _, row in Sim.run(HOURS, SEED, chargeId, MODE) do
			print(
				string.format(
					"| %s | %.0f | %.2f | %.2f | %.1f | %.1f | %s | %s | %s | %s | %.1f (%d moedas) | %.1f (%d moedas) | %s / %s | %s / %s | %.0f%% | %.0f%% | %.1f | %.1f |",
					row.name,
					row.fph,
					row.perL,
					row.perM,
					row.serverL,
					row.serverM,
					hoursText(row.firstL),
					hoursText(row.caughtL),
					hoursText(row.firstM),
					hoursText(row.caughtM),
					row.attemptsL,
					math.floor(row.attemptsL * unit + 0.5),
					row.attemptsM,
					math.floor(row.attemptsM * unit + 0.5),
					hoursText(row.gapL90),
					hoursText(row.gapLmax),
					hoursText(row.gapM90),
					hoursText(row.gapMmax),
					row.rollShare * 100,
					row.timeShare * 100,
					row.aliveInBiome,
					row.noticesPerHour
				)
			)
		end
	end
end

return Sim
