-- Testes puros do sorteio, da renda e das regras de choca.
-- Roda fora do Studio: `lune run tools/run_tests`

local config = require("./load_config")

-- Rodada 6: os productId da config são placeholders (0) até o Raphael criar os
-- produtos no Creator Hub. Para testar o caminho do recibo, os testes dão ids
-- fictícios únicos aos produtos (como se já estivessem publicados).
for index, product in config.DevProducts do
	if product.productId == 0 then
		product.productId = 900000 + index
	end
end
local RNG = require("../src/shared/RNG")
local HatchRoll = require("../src/shared/HatchRoll")
local HatchRules = require("../src/shared/HatchRules")
local Income = require("../src/shared/Income")
local Index = require("../src/shared/Index")
local ValidateConfig = require("../src/shared/ValidateConfig")
local RateLimiter = require("../src/server/Services/RateLimiter")
local Odds = require("./odds")

local failures: { string } = {}
local passed = 0

local function test(name: string, fn: () -> ())
	local ok, err = xpcall(fn, function(message)
		return debug.traceback(tostring(message), 2)
	end)
	if ok then
		passed += 1
		print(`ok   {name}`)
	else
		table.insert(failures, name)
		print(`FAIL {name}`)
		print(err)
	end
end

local function eq(actual: any, expected: any, message: string)
	if actual ~= expected then
		error(`{message}: esperado {tostring(expected)}, obteve {tostring(actual)}`, 2)
	end
end

local function close(actual: number, expected: number, tol: number, message: string)
	if math.abs(actual - expected) > tol then
		error(`{message}: esperado {expected} ± {tol}, obteve {actual}`, 2)
	end
end

local function fails(fn: () -> (), fragment: string)
	local ok, err = pcall(fn)
	if ok then
		error(`deveria falhar contendo "{fragment}"`, 2)
	end
	if string.find(tostring(err), fragment, 1, true) == nil then
		error(`erro não contém "{fragment}": {err}`, 2)
	end
end

local function scripted(samples: { number }): () -> number
	local index = 0
	return function(): number
		index += 1
		local sample = samples[index]
		if sample == nil then
			error("gerador scriptado esgotou os valores", 2)
		end
		return sample
	end
end

local function probabilityOf(entries: { RNG.WeightedEntry }, luck: number, id: string): number
	for _, probability in RNG.probabilities(entries, luck) do
		if probability.id == id then
			return probability.probability
		end
	end
	error(`id ausente {id}`)
end

test("pesos iniciais das raridades", function()
	local expected = {
		Comum = 550,
		Incomum = 270,
		Raro = 120,
		Epico = 50,
		Lendario = 9,
		Mitico = 1,
	}
	local total = 0
	for _, rarity in config.Rarities do
		eq(rarity.weight, expected[rarity.id], rarity.id)
		total += rarity.weight
	end
	eq(total, 1000, "soma dos pesos")
	eq(config.raritiesById.Comum.luckExponent, 0, "sorte não mexe no comum")
	eq(config.raritiesById.Incomum.luckExponent, 0, "sorte não mexe no incomum")
	eq(config.raritiesById.Raro.luckExponent, 0, "sorte não mexe no raro")
	eq(config.raritiesById.Epico.luckExponent, 1, "sorte no épico")
	eq(config.raritiesById.Epico.hatchPity, 40, "pity épico")
	eq(config.raritiesById.Lendario.hatchPity, 250, "pity lendário")
	eq(config.raritiesById.Mitico.hatchPity, 2500, "pity mítico")

	for _, rarity in config.Rarities do
		local rate = probabilityOf(config.Rarities, 1, rarity.id)
		close(rate, rarity.weight / total, 1e-12, rarity.id)
	end
end)

test("probabilidades somam 1", function()
	local total = 0
	for _, probability in RNG.probabilities(config.Rarities, 1) do
		total += probability.probability
	end
	close(total, 1, 1e-12, "soma")
end)

test("sorte 1 não muda a proporção", function()
	local base = RNG.probabilities(config.Rarities, 1)
	local again = RNG.probabilities(config.Rarities, 1)
	for index, probability in base do
		close(probability.probability, again[index].probability, 0, probability.id)
	end
end)

test("sorte maior puxa o mítico e alivia o comum", function()
	local commonAt1 = probabilityOf(config.Rarities, 1, "Comum")
	local mythicAt1 = probabilityOf(config.Rarities, 1, "Mitico")
	local commonAt2 = probabilityOf(config.Rarities, 2, "Comum")
	local mythicAt2 = probabilityOf(config.Rarities, 2, "Mitico")
	if mythicAt2 / commonAt2 <= mythicAt1 / commonAt1 then
		error("a razão mítico/comum deveria subir com sorte 2")
	end
	if commonAt2 >= commonAt1 then
		error("comum deveria ficar menos provável com sorte 2")
	end
	if mythicAt2 <= mythicAt1 then
		error("mítico deveria ficar mais provável com sorte 2")
	end
end)

test("expoentes iguais ignoram a sorte", function()
	local entries: { RNG.WeightedEntry } = {
		{ id = "A", weight = 1, luckExponent = 2 },
		{ id = "B", weight = 3, luckExponent = 2 },
	}
	close(probabilityOf(entries, 1, "A"), probabilityOf(entries, 5, "A"), 1e-12, "A")
	close(probabilityOf(entries, 1, "A"), 0.25, 1e-12, "peso")
end)

test("rolagem determinística nas bordas", function()
	local entries: { RNG.WeightedEntry } = {
		{ id = "A", weight = 1, luckExponent = 0 },
		{ id = "B", weight = 1, luckExponent = 0 },
	}
	eq(RNG.roll(entries, 1, scripted({ 0 })), "A", "zero")
	eq(RNG.roll(entries, 1, scripted({ 0.499999 })), "A", "logo abaixo de 0,5")
	eq(RNG.roll(entries, 1, scripted({ 0.5 })), "B", "metade")
	eq(RNG.roll(entries, 1, scripted({ 0.999999 })), "B", "quase 1")
end)

test("gerador inválido, peso e sorte", function()
	local entries: { RNG.WeightedEntry } = {
		{ id = "A", weight = 1, luckExponent = 0 },
	}
	fails(function()
		RNG.roll(entries, 1, scripted({ 1 }))
	end, "[0, 1)")
	fails(function()
		RNG.roll({}, 1, scripted({ 0 }))
	end, "vazia")
	fails(function()
		RNG.roll({ { id = "A", weight = -1, luckExponent = 0 } }, 1, scripted({ 0 }))
	end, "negativo")
	fails(function()
		RNG.roll(entries, 0, scripted({ 0 }))
	end, "Luck")
end)

test("chance de mutação respeita o teto de 100%", function()
	close(RNG.chance(1 / 50, 1), 1 / 50, 1e-15, "dourado")
	eq(RNG.chance(0.8, 2), 1, "teto")
	eq(RNG.rollChance(0.8, 2, scripted({ 0.999 })), true, "sempre dentro do teto")
	eq(RNG.rollChance(1 / 50, 1, scripted({ 0.019 })), true, "abaixo")
	eq(RNG.rollChance(1 / 50, 1, scripted({ 0.02 })), false, "no limite")
end)

test("mutações configuradas", function()
	local byId = config.mutationsById
	close(byId.Dourado.chance, 1 / 50, 1e-15, "Dourado")
	close(byId.ArcoIris.chance, 1 / 500, 1e-15, "Arco-íris")
	close(byId.Cosmico.chance, 1 / 5000, 1e-15, "Cósmico")
	eq(byId.Dourado.multiplier, 2, "x2")
	eq(byId.ArcoIris.multiplier, 5, "x5")
	eq(byId.Cosmico.multiplier, 20, "x20")
end)

test("ovo da clareira não rola épico ou acima", function()
	local egg = config.eggsById.ovo_clareira
	local prepared = HatchRoll.prepare(
		egg,
		config.slimesById,
		config.Rarities,
		config.zonesById.clareira.rarityWeights
	)
	eq(#prepared.rarityEntries, 3, "três raridades")
	local rates = RNG.probabilities(prepared.rarityEntries, 1)
	close(rates[1].probability, 550 / 940, 1e-12, "comum")
	close(rates[2].probability, 270 / 940, 1e-12, "incomum")
	close(rates[3].probability, 120 / 940, 1e-12, "raro")
	for _ = 1, 200 do
		local result = HatchRoll.roll(prepared, config.Mutations, 50, function()
			return 0.999
		end)
		local slime = config.slimesById[result.slimeId]
		if
			slime.rarityId ~= "Comum"
			and slime.rarityId ~= "Incomum"
			and slime.rarityId ~= "Raro"
		then
			error(`raridade fora do ovo: {slime.rarityId}`)
		end
	end
end)

test("choca scriptada só sai dourada", function()
	local egg = {
		id = "ovo_teste",
		loot = {
			{ slimeId = "slime_normal_01", weight = 1 },
		},
	}
	local prepared = HatchRoll.prepare(egg, config.slimesById, config.Rarities)
	local result = HatchRoll.roll(prepared, config.Mutations, 1, scripted({ 0, 0, 0, 0.5, 0.5 }))
	eq(result.slimeId, "slime_normal_01", "slime")
	eq(result.rarityId, "Comum", "raridade")
	eq(#result.mutations, 1, "uma mutação")
	eq(result.mutations[1], "Dourado", "qual")
end)

test("regras de choca", function()
	local egg = { cost = 50, zoneId = "clareira" }
	eq(
		HatchRules.deny({
			coins = 50,
			inventoryCount = 24,
			maxSlots = 25,
			unlockedZones = { "clareira" },
			egg = egg,
		}),
		nil,
		"pode"
	)
	eq(
		HatchRules.deny({
			coins = 49,
			inventoryCount = 0,
			maxSlots = 25,
			unlockedZones = { "clareira" },
			egg = egg,
		}),
		"not_enough_coins",
		"pobre"
	)
	eq(
		HatchRules.deny({
			coins = 999,
			inventoryCount = 25,
			maxSlots = 25,
			unlockedZones = { "clareira" },
			egg = egg,
		}),
		"inventory_full",
		"cheio"
	)
	eq(
		HatchRules.deny({
			coins = 999,
			inventoryCount = 0,
			maxSlots = 25,
			unlockedZones = { "clareira" },
			egg = { cost = 50, zoneId = "abismo" },
		}),
		"locked_zone",
		"zona"
	)
	eq(
		HatchRules.deny({
			coins = 999,
			inventoryCount = 0,
			maxSlots = 25,
			unlockedZones = { "clareira" },
			egg = nil,
		}),
		"unknown_egg",
		"ovo"
	)
end)

test("renda, resto e teto offline", function()
	local whole, leftover = Income.grant(0, 1, 1)
	eq(whole, 1, "inteiro")
	close(leftover, 0, 1e-9, "resto zero")

	whole, leftover = Income.grant(0.4, 0.4, 1)
	eq(whole, 0, "ainda fracionário")
	close(leftover, 0.8, 1e-9, "resto 0,8")

	whole, leftover = Income.grant(0.4, 0.4, 2)
	eq(whole, 1, "virou moeda")
	close(leftover, 0.2, 1e-9, "resto 0,2")

	eq(Income.cappedSeconds(-5, 8 * 3600), 0, "negativo")
	eq(Income.cappedSeconds(10 * 3600, 8 * 3600), 8 * 3600, "teto")

	local seconds = Income.cappedSeconds(10 * 3600, 8 * 3600)
	whole, leftover = Income.grant(0, 2, seconds)
	eq(whole, 2 * 8 * 3600, "offline")
	close(leftover, 0, 1e-6, "offline resto")

	local multiplier =
		Income.mutationMultiplier({ "Dourado", "ArcoIris", "Cosmico" }, config.mutationsById)
	eq(multiplier, 20, "só o cósmico")

	local perSecond = Income.slimePerSecond({
		slimeId = "slime_normal_01",
		mutations = { "Dourado" },
	}, config.slimesById, config.mutationsById)
	local base = config.slimesById.slime_normal_01.baseIncome
	close(perSecond, base * 2, 1e-12, "base * mutação (sem nível de slime)")
end)

test("limite de pedidos", function()
	local limiter = RateLimiter.new(5, 1)
	for stamp = 1, 5 do
		eq(limiter:allow("jogador", stamp * 0.1), true, `pedido {stamp}`)
	end
	eq(limiter:allow("jogador", 0.5), false, "sexto")
	eq(limiter:allow("outro", 0.5), true, "chave separada")
	eq(limiter:allow("jogador", 1.2), true, "janela andou")
	limiter:forget("jogador")
	eq(limiter:allow("jogador", 1.2), true, "esquecido")
end)

test("config publicada é válida", function()
	local problems = ValidateConfig.collect(config)
	if #problems > 0 then
		error(table.concat(problems, "\n"))
	end
end)

test("config aponta elemento desconhecido", function()
	local broken = Index.build({
		Rarities = {
			{
				id = "Comum",
				displayName = "Comum",
				weight = 1,
				luckExponent = 0,
				color = { 1, 2, 3 },
			},
		},
		Mutations = {},
		Elements = { { id = "Grama", displayName = "Grama" } },
		Zones = { { id = "clareira", displayName = "Clareira", order = 1 } },
		Slimes = {
			{
				id = "slime_x",
				displayName = "X",
				elementId = "Vazio",
				rarityId = "Comum",
				baseIncome = 1,
			},
		},
		Eggs = {
			{
				id = "ovo_x",
				displayName = "X",
				cost = 1,
				zoneId = "clareira",
				loot = { { slimeId = "slime_x", weight = 1 } },
			},
		},
		Auras = config.Auras,
		Charges = config.Charges,
		Encounters = {},
		DevProducts = {},
		TypeChart = config.TypeChart,
		Combat = config.Combat,
		Gun = config.Gun,
		Showcase = config.Showcase,
	})
	local problems = ValidateConfig.collect(broken)
	if #problems == 0 then
		error("deveria reclamar do elemento")
	end
end)

test("id duplicado", function()
	fails(function()
		Index.byId({ { id = "a" }, { id = "a" } }, "Slime")
	end, "duplicado")
end)

local extra = require("./extra_tests")
extra(test, eq, close, config)

local mvp = require("./mvp_tests")
mvp(test, eq, close, config)

local round3 = require("./round3_tests")
round3(test, eq, close, config)

local round4 = require("./round4_tests")
round4(test, eq, close, config)

local looks = require("./looks_tests")
looks(test, eq, close, config)

local round5 = require("./round5_tests")
round5(test, eq, close, config)

local round6 = require("./round6_tests")
round6(test, eq, close, config)
local round7 = require("./round7_tests")
round7(test, eq, close, config)
-- Rodada 8, parte 2: catálogo de cosméticos.
local round8Cosmetics = require("./round8_cosmetics_tests")
round8Cosmetics(test, eq, close, config)
local round8 = require("./round8_tests")
round8(test, eq, close, config)
-- Rodada 9: auditoria, terrenos de caça grandes e testes pesados.
local round9 = require("./round9_tests")
round9(test, eq, close, config)
local round9b = require("./round9b_tests")
round9b(test, eq, close, config)
-- Rodada 10: parte 0 (convite, Premium, farm AFK, avisos) e loja.
local round10 = require("./round10_tests")
round10(test, eq, close, config)

local round11 = require("./round11_tests")
round11(test, eq, close, config)
-- Rodada 12: pistola, áreas, Lendário/Mítico shiny e limite de slimes.
local round12 = require("./round12_tests")
round12(test, eq, close, config)
-- Rodada 13: cargas com aura, mercado de cargas e economia por nível.
local round13 = require("./round13_tests")
round13(test, eq, close, config)
-- Rodada 14: Lendário/Mítico por jogador (anti-azar, reserva, pity individual).
local round14 = require("./round14_tests")
round14(test, eq, close, config)
-- Rodada 15: pendências da rodada 14 (A2, A3, B1) e bateria de bugs.
local round15 = require("./round15_tests")
round15(test, eq, close, config)
local round15Bugs = require("./round15_bugs_tests")
round15Bugs(test, eq, close, config)
-- Rodada 16: rankings semanais, novos globais e prêmio cosmético semanal.
local round16 = require("./round16_tests")
round16(test, eq, close, config)
-- Rodada 17: pity por ovo, anti-azar por tempo, laboratório.
local round17 = require("./round17_tests")
round17(test, eq, close, config)

test("simulação de 200000 chocas", function()
	local report = Odds.simulate(200000, 2)
	print(table.concat(report.lines, "\n"))
	if not report.ok then
		error("distribuição fora da tolerância")
	end
end)

print("")
print(`{passed} testes ok, {#failures} falharam.`)
if #failures > 0 then
	error("Falhas: " .. table.concat(failures, ", "))
end
