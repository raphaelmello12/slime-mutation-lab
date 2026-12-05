-- Rodada 8 (0.1): em quantos dias cada perfil chega ao 1º Lendário e ao 1º Mítico
-- só com ovos de pool global (Ovo de Chefe grátis + Ovo Premium pago), que dividem
-- o MESMO contador de pity. Usa EggRules.open de verdade (mesmas chances do jogo).
-- `lune run tools/simulate_eggs`  (opcional: número de rodadas)
--
-- Perfis:
--   grátis 1 chefe/dia     1 Ovo de Chefe por dia
--   grátis 6 chefes/dia    6 Ovos de Chefe por dia (todos os chefes do mapa)
--   pagante N/semana       1 Ovo de Chefe por dia + N Ovos Premium por semana
-- Sorte 1 (sem poção). Ovos Básico/Bioma ficam fora (pool do bioma, chances
-- menores): o número é o do caminho "ovo de pool global".

local process = require("@lune/process")

local config = require("./load_config")
local EggRules = require("../src/shared/EggRules")
local RNG = require("../src/shared/RNG")

local runs = tonumber(process.args[1]) or 2000
local MAX_DAYS = 3650

local PROFILES = {
	{ name = "grátis, 1 chefe/dia", boss = 1, premiumPerWeek = 0 },
	{ name = "grátis, 6 chefes/dia", boss = 6, premiumPerWeek = 0 },
	{ name = "pagante, 1 chefe/dia + 3 premium/semana", boss = 1, premiumPerWeek = 3 },
	{ name = "pagante, 1 chefe/dia + 10 premium/semana", boss = 1, premiumPerWeek = 10 },
	{ name = "pagante, 6 chefes/dia + 10 premium/semana", boss = 6, premiumPerWeek = 10 },
}

local function runOnce(profile: any, seed: number): (number, number, number, number)
	local rng = RNG.makeStream(seed)
	local data = {
		eggBag = {},
		eggPity = {},
		inventory = {},
		maxSlots = math.huge,
		dex = {},
		stats = {},
	}
	local counter = 0
	local function uid(): string
		counter += 1
		return tostring(counter)
	end
	local firstLegendary, firstMythic = math.huge, math.huge
	local eggsLegendary, eggsMythic = math.huge, math.huge
	local opened = 0
	local function open(key: string, day: number)
		data.eggBag[key] = 1
		local results = EggRules.open(data, config, key, 1, 1, rng, uid, 0)
		table.clear(data.inventory)
		opened += 1
		local rarityId = results[1].rarityId
		if rarityId == "Lendario" and firstLegendary == math.huge then
			firstLegendary = day
			eggsLegendary = opened
		end
		if rarityId == "Mitico" then
			if firstMythic == math.huge then
				firstMythic = day
				eggsMythic = opened
			end
			if firstLegendary == math.huge then
				-- Mítico também conta como "Lendário ou melhor".
				firstLegendary = day
				eggsLegendary = opened
			end
		end
	end
	local premiumCredit = 0
	for day = 1, MAX_DAYS do
		for _ = 1, profile.boss do
			open("chefe", day)
		end
		premiumCredit += profile.premiumPerWeek / 7
		while premiumCredit >= 1 do
			premiumCredit -= 1
			open("premium", day)
		end
		if firstMythic ~= math.huge then
			break
		end
	end
	return firstLegendary, firstMythic, eggsLegendary, eggsMythic
end

local function percentile(list: { number }, p: number): number
	table.sort(list)
	return list[math.max(1, math.ceil(#list * p))]
end

local function fmt(value: number): string
	if value == math.huge then
		return `>{MAX_DAYS}`
	end
	return tostring(math.floor(value + 0.5))
end

local odds = EggRules.odds(config, "chefe", 1) :: any
local lines = {}
for _, rarity in odds.rarities do
	table.insert(lines, `{rarity.rarityId} {string.format("%.2f%%", rarity.probability * 100)}`)
end
print("Ovo de Chefe = Ovo Premium (mesmas chances): " .. table.concat(lines, " · "))
local pity = {}
for rarityId, count in config.EggTiers.pity do
	table.insert(pity, `{rarityId} em {count}`)
end
table.sort(pity)
print("Pity compartilhado: " .. table.concat(pity, ", "))
print(`{runs} rodadas por perfil. Dias (mediana / p90) e ovos abertos (mediana).`)
print("")
print(
	string.format(
		"%-46s %16s %16s %10s %10s",
		"perfil",
		"1º Lendário+",
		"1º Mítico",
		"ovos L",
		"ovos M"
	)
)
for _, profile in PROFILES do
	local legendary, mythic, eggsL, eggsM = {}, {}, {}, {}
	for run = 1, runs do
		local l, m, el, em =
			runOnce(profile, run * 7919 + profile.boss * 31 + profile.premiumPerWeek)
		table.insert(legendary, l)
		table.insert(mythic, m)
		table.insert(eggsL, el)
		table.insert(eggsM, em)
	end
	print(
		string.format(
			"%-46s %16s %16s %10s %10s",
			profile.name,
			`{fmt(percentile(legendary, 0.5))} / {fmt(percentile(legendary, 0.9))} d`,
			`{fmt(percentile(mythic, 0.5))} / {fmt(percentile(mythic, 0.9))} d`,
			fmt(percentile(eggsL, 0.5)),
			fmt(percentile(eggsM, 0.5))
		)
	)
end
