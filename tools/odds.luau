-- Simula N chocas e compara a frequência com a config.
-- Tolerância: 6 desvios-padrão do binomial (e pelo menos meia contagem),
-- mais qui-quadrado no nível 0,001 quando cada balde espera >= 5.

local config = require("./load_config")
local RNG = require("../src/shared/RNG")
local HatchRoll = require("../src/shared/HatchRoll")
local TypeChart = require("../src/shared/TypeChart")
local Capture = require("../src/shared/Capture")

local CHI_CRITICAL_001: { [number]: number } = {
	[1] = 10.828,
	[2] = 13.816,
	[3] = 16.266,
	[4] = 18.467,
	[5] = 20.515,
	[6] = 22.458,
	[7] = 24.322,
	[8] = 26.125,
	[9] = 27.877,
	[10] = 29.588,
	[11] = 31.264,
	[12] = 32.909,
	[13] = 34.528,
	[14] = 36.123,
	[15] = 37.697,
}

local Odds = {}

function Odds.makeRng(seed: number): () -> number
	local state = math.floor(seed) % 2147483647
	if state <= 0 then
		state += 2147483646
	end
	return function(): number
		state = (state * 48271) % 2147483647
		return (state - 1) / 2147483646
	end
end

local function completeEgg(): (any, any)
	for _, egg in config.Eggs do
		local zone = config.zonesById[egg.zoneId]
		local prepared =
			HatchRoll.prepare(egg, config.slimesById, config.Rarities, zone.rarityWeights)
		if #prepared.rarityEntries == #config.Rarities then
			return egg, prepared
		end
	end
	error(
		"Nenhum ovo de zona 4–6 cobre todas as raridades. Mantenha ovo_ruinas para a simulação."
	)
end

local function tolerance(rate: number, hatches: number): number
	local standardError = math.sqrt(rate * (1 - rate) / hatches)
	return math.max(6 * standardError, 0.5 / hatches)
end

local function percentage(rate: number): string
	return string.format("%8.4f%%", rate * 100)
end

local function addRow(
	lines: { string },
	failures: { string },
	label: string,
	expected: number,
	count: number,
	hatches: number
)
	local observed = count / hatches
	local delta = (observed - expected) * 100
	local allowed = tolerance(expected, hatches)
	local ok = math.abs(observed - expected) <= allowed
	local mark = if ok then "ok" else "FORA"
	table.insert(
		lines,
		string.format(
			"%-16s  %s  %s  %+8.4f pp  ±%7.4f pp  %s",
			label,
			percentage(expected),
			percentage(observed),
			delta,
			allowed * 100,
			mark
		)
	)
	if not ok then
		table.insert(failures, label)
	end
end

local function chiSquare(
	ids: { string },
	counts: { [string]: number },
	rates: { [string]: number },
	hatches: number
): number
	local chi = 0
	for _, id in ids do
		local expected = rates[id] * hatches
		local diff = counts[id] - expected
		chi += (diff * diff) / expected
	end
	return chi
end

function Odds.simulate(hatches: number, seed: number): { ok: boolean, lines: { string } }
	if hatches < 1 then
		error("N precisa ser pelo menos 1")
	end

	local egg, prepared = completeEgg()
	local rng = Odds.makeRng(seed)
	local lines: { string } = {}
	local failures: { string } = {}

	local rarityRates: { [string]: number } = {}
	local rarityIds: { string } = {}
	for _, probability in RNG.probabilities(prepared.rarityEntries, 1) do
		rarityRates[probability.id] = probability.probability
		table.insert(rarityIds, probability.id)
	end

	local slimeRates: { [string]: number } = {}
	local slimeIds: { string } = {}
	for rarityId, pool in prepared.slimePools do
		local poolWeight = 0
		for _, entry in pool do
			poolWeight += entry.weight
		end
		for _, entry in pool do
			slimeRates[entry.id] = rarityRates[rarityId] * (entry.weight / poolWeight)
			table.insert(slimeIds, entry.id)
		end
	end
	table.sort(slimeIds)

	local mutationRates: { [string]: number } = {}
	local mutationIds: { string } = {}
	for _, mutation in config.Mutations do
		local surviveHigher = 1
		for _, other in config.Mutations do
			if other.rank > mutation.rank then
				surviveHigher *= 1 - RNG.chance(other.chance, 1)
			end
		end
		mutationRates[mutation.id] = RNG.chance(mutation.chance, 1) * surviveHigher
		table.insert(mutationIds, mutation.id)
	end

	local rarityCounts: { [string]: number } = {}
	local slimeCounts: { [string]: number } = {}
	local mutationCounts: { [string]: number } = {}
	for id, _rate in rarityRates do
		rarityCounts[id] = 0
	end
	for id, _rate in slimeRates do
		slimeCounts[id] = 0
	end
	for id, _rate in mutationRates do
		mutationCounts[id] = 0
	end

	for _ = 1, hatches do
		local result = HatchRoll.roll(prepared, config.Mutations, 1, rng)
		local slime = config.slimesById[result.slimeId]
		if slime == nil or slime.rarityId ~= result.rarityId then
			error(`Choca incoerente: slime {result.slimeId} não é {result.rarityId}`)
		end
		rarityCounts[result.rarityId] += 1
		slimeCounts[result.slimeId] += 1
		for _, mutationId in result.mutations do
			mutationCounts[mutationId] += 1
		end
	end

	table.insert(
		lines,
		`Simulação de {hatches} chocas — {egg.displayName} ({egg.id}) — sorte 1 — seed {seed}`
	)
	table.insert(
		lines,
		"Com sorte 1, a chance é peso / soma. Se várias mutações saem, só a de maior rank fica."
	)
	table.insert(lines, "")
	table.insert(lines, "Raridade            Esperado    Observado       Delta     Tolerância")
	for _, rarity in config.Rarities do
		addRow(
			lines,
			failures,
			rarity.displayName,
			rarityRates[rarity.id],
			rarityCounts[rarity.id],
			hatches
		)
	end

	table.insert(lines, "")
	table.insert(lines, "Mutação             Esperado    Observado       Delta     Tolerância")
	for _, mutation in config.Mutations do
		local label = `{mutation.displayName} (1/{math.floor(1 / mutation.chance + 0.5)})`
		addRow(
			lines,
			failures,
			label,
			mutationRates[mutation.id],
			mutationCounts[mutation.id],
			hatches
		)
	end

	table.insert(lines, "")
	table.insert(lines, "Slime               Esperado    Observado       Delta     Tolerância")
	for _, slimeId in slimeIds do
		local slime = config.slimesById[slimeId]
		addRow(
			lines,
			failures,
			slime.displayName,
			slimeRates[slimeId],
			slimeCounts[slimeId],
			hatches
		)
	end

	local function checkChi(
		title: string,
		ids: { string },
		counts: { [string]: number },
		rates: { [string]: number }
	)
		local smallest = math.huge
		for _, id in ids do
			smallest = math.min(smallest, rates[id] * hatches)
		end
		if smallest < 5 then
			table.insert(
				lines,
				`{title}: qui-quadrado ignorado (algum balde espera menos de 5; aumente N)`
			)
			return
		end
		local degrees = #ids - 1
		local critical = CHI_CRITICAL_001[degrees]
		if critical == nil then
			error(`Sem valor crítico para {degrees} graus de liberdade`)
		end
		local chi = chiSquare(ids, counts, rates, hatches)
		local ok = chi <= critical
		table.insert(
			lines,
			string.format(
				"%s: qui-quadrado %.2f (limite 0,001 = %.2f, gl = %d) %s",
				title,
				chi,
				critical,
				degrees,
				if ok then "ok" else "FORA"
			)
		)
		if not ok then
			table.insert(failures, title)
		end
	end

	local function expectMultiplier(attacker: string, defender: string, expected: number)
		local got = TypeChart.multiplier(config.TypeChart, attacker, defender)
		local ok = got == expected
		table.insert(
			lines,
			string.format(
				"Tipo %-10s → %-10s  x%.2f  %s",
				attacker,
				defender,
				got,
				if ok then "ok" else "FORA"
			)
		)
		if not ok then
			table.insert(failures, `{attacker}->{defender}`)
		end
	end

	table.insert(lines, "")
	table.insert(
		lines,
		"Multiplicadores de tipo (matriz no modelo clássico de 18 tipos, só a mecânica)"
	)
	expectMultiplier("Fogo", "Planta", 2)
	expectMultiplier("Fogo", "Agua", 0.5)
	expectMultiplier("Normal", "Fogo", 1)
	expectMultiplier("Eletrico", "Agua", 2)
	expectMultiplier("Fada", "Dragao", 2)

	local boss = config.encountersById.boss_caverna
	local dropRates: { [string]: number } = {}
	local dropCounts: { [string]: number } = {}
	for _, probability in RNG.probabilities(boss.drops, 1) do
		dropRates[probability.id] = probability.probability
		dropCounts[probability.id] = 0
	end
	local dropRng = Odds.makeRng(seed + 17)
	for _ = 1, hatches do
		local dropId = RNG.roll(boss.drops, 1, dropRng)
		dropCounts[dropId] += 1
	end
	table.insert(lines, "")
	table.insert(lines, "Drop do Guardião (sorte 1, sem pity)   Esperado    Observado")
	for _, entry in boss.drops do
		addRow(
			lines,
			failures,
			entry.displayName,
			dropRates[entry.id],
			dropCounts[entry.id],
			hatches
		)
	end

	local captureChance = Capture.chance(
		config.raritiesById.Comum.captureBase,
		Capture.chargeFactor(config.chargesById.carga_basica, config.Combat.capture),
		0,
		true,
		1,
		1,
		config.Combat.capture,
		config.Gun
	)
	local captureHits = 0
	local captureRng = Odds.makeRng(seed + 29)
	for _ = 1, hatches do
		if captureRng() < captureChance then
			captureHits += 1
		end
	end
	table.insert(lines, "")
	table.insert(lines, "Captura Comum atordoado, carga básica, pistola nv 1, sorte 1")
	addRow(lines, failures, "Aspirado", captureChance, captureHits, hatches)

	table.insert(lines, "")
	checkChi("Raridades", rarityIds, rarityCounts, rarityRates)
	checkChi("Slimes", slimeIds, slimeCounts, slimeRates)
	-- Mutações não formam uma única multinomial: cada uma é um teste à parte.
	for _, mutationId in mutationIds do
		checkChi(mutationId, { "sim", "não" }, {
			["sim"] = mutationCounts[mutationId],
			["não"] = hatches - mutationCounts[mutationId],
		}, {
			["sim"] = mutationRates[mutationId],
			["não"] = 1 - mutationRates[mutationId],
		})
	end

	local ok = #failures == 0
	table.insert(lines, "")
	if ok then
		table.insert(lines, "Resultado: dentro da tolerância.")
	else
		table.insert(lines, "Resultado: fora da tolerância em " .. table.concat(failures, ", "))
	end

	return {
		ok = ok,
		lines = lines,
	}
end

return Odds
