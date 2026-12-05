-- Rodada 7: ritmo do NÍVEL DO JOGADOR (Config/PlayerLevel).
-- lune run tools/simulate_xp [horasPorDia] [batalhasPorHora]
--
-- Premissas (do Raphael): ~40 batalhas/h, ~6 capturas/h, ~1 chefe/h, jogador
-- sempre na zona mais alta liberada pelo nível (zona 1 até nv7, zona 2 nv8–14,
-- zona 3 nv15–24, zona 4 nv25–39, zona 5 nv40–59, zona 6 nv60+), 3 missões
-- diárias e 3 semanais feitas, 1ª vitória contra o treinador da zona ao entrar
-- nela e revanche diária contra todos os treinadores já vencidos.
-- O chefe da hora é o da zona mais alta liberada que tem chefe.
-- Alvo: 3 h/dia → nv20 entre o dia 6 e o 8.

local process = require("@lune/process")
local config = require("./load_config")
local PlayerLevel = require("../src/shared/PlayerLevel")

local hoursPerDay = tonumber(process.args[1]) or 3
local battlesPerHour = tonumber(process.args[2]) or 40
local capturesPerHour = 6
local bossesPerHour = 1

local sources = config.PlayerLevel.sources
local zoneLevels = config.PlayerLevel.zoneLevels

-- XP médio de uma derrota em cada zona (pela tabela de spawn do bioma + super raros).
local function averageWildXp(biome: any): number
	local zone = biome.order
	local encounter = config.encountersById[biome.encounterId]
	local totalWeight = 0
	for _, entry in encounter.slimePool do
		totalWeight += entry.weight
	end
	local normal = 0
	for _, entry in encounter.slimePool do
		local definition = config.slimesById[entry.slimeId]
		normal += entry.weight / totalWeight * PlayerLevel.wildXp(
			config,
			definition.rarityId,
			zone,
			false
		)
	end
	local superChance = config.Hunting.superRare.spawnChance
	local weights = config.Hunting.superRare.rarityWeights
	local weightSum = 0
	for _, weight in weights do
		weightSum += weight
	end
	local super = 0
	for rarityId, weight in weights do
		super += weight / weightSum * PlayerLevel.wildXp(config, rarityId, zone, true)
	end
	return normal * (1 - superChance) + super * superChance
end

local byZone = {}
for _, biome in config.Hunting.biomes do
	byZone[biome.order] = {
		biome = biome,
		wild = averageWildXp(biome),
		boss = biome.bossEncounterId ~= "",
	}
end

local function zoneFor(level: number): number
	local zone = 1
	for index, needed in zoneLevels do
		if level >= needed and byZone[index] ~= nil then
			zone = index
		end
	end
	return zone
end

local function bossZoneFor(zone: number): number?
	for index = zone, 1, -1 do
		if byZone[index] ~= nil and byZone[index].boss then
			return index
		end
	end
	return nil
end

print(
	`Nível do jogador: {hoursPerDay} h/dia, {battlesPerHour} batalhas/h, {capturesPerHour} capturas/h, {bossesPerHour} chefe/h`
)
print("")
print("XP médio por derrota (sem VIP):")
for zone = 1, 6 do
	local entry = byZone[zone]
	if entry ~= nil then
		print(
			string.format(
				"  zona %d %-20s derrota %5.1f  captura +%5.1f  chefe %s  treinador %d / %d",
				zone,
				entry.biome.displayName,
				entry.wild,
				entry.wild * sources.captureBonus,
				if entry.boss then tostring(PlayerLevel.bossXp(config, zone)) else "-",
				PlayerLevel.trainerXp(config, zone, true),
				PlayerLevel.trainerXp(config, zone, false)
			)
		)
	end
end
print("")

local step = 0.05 -- horas
local data = { xp = 0 }
local hours = 0
local beaten: { [number]: boolean } = {}
local reached: { [number]: number } = {}
local dayDone = -1
local missionPerDay = 3 * sources.dailyMission + 3 * sources.weeklyMission / 7
local maxHours = 2000 * hoursPerDay
local lastLevel = 1

while PlayerLevel.of(data, config) < config.PlayerLevel.maxLevel and hours < maxHours do
	local day = math.floor(hours / hoursPerDay)
	if day ~= dayDone then
		dayDone = day
		-- Missões e revanches do dia (1x por dia por treinador).
		PlayerLevel.add(data, config, missionPerDay)
		for zone in beaten do
			PlayerLevel.add(data, config, PlayerLevel.trainerXp(config, zone, false))
		end
	end
	local level = PlayerLevel.of(data, config)
	local zone = zoneFor(level)
	if not beaten[zone] then
		beaten[zone] = true
		PlayerLevel.add(data, config, PlayerLevel.trainerXp(config, zone, true))
	end
	local entry = byZone[zone]
	local gain = step
		* (battlesPerHour * entry.wild + capturesPerHour * entry.wild * sources.captureBonus)
	local bossZone = bossZoneFor(zone)
	if bossZone ~= nil then
		gain += step * bossesPerHour * PlayerLevel.bossXp(config, bossZone)
	end
	PlayerLevel.add(data, config, gain)
	hours += step
	local now = PlayerLevel.of(data, config)
	for l = lastLevel + 1, now do
		reached[l] = hours
	end
	lastLevel = now
end

local anchors = {
	{ 5, 740, 0.8 },
	{ 10, 4880, 4.5 },
	{ 15, 14070, 12 },
	{ 20, 29530, 21 },
	{ 30, 83150, 17 * 3 },
	{ 40, 172530, 32 * 3 },
	{ 50, 333580, 55 * 3 },
	{ 60, 622280, 96 * 3 },
	{ 80, 1771750, 240 * 3 },
	{ 100, 4042080, 520 * 3 },
}
print("Nível  XP total     horas (alvo)       dias a " .. hoursPerDay .. " h (alvo)")
for _, anchor in anchors do
	local level, total, targetHours = anchor[1], anchor[2], anchor[3]
	local h = reached[level]
	print(
		string.format(
			"nv%-4d %-12d %7.1f (%6.1f)   %6.1f (%6.1f)%s",
			level,
			PlayerLevel.totalFor(config, level),
			h or -1,
			targetHours,
			(h or -1) / hoursPerDay,
			targetHours / 3,
			if PlayerLevel.totalFor(config, level) ~= total then "  CURVA DIFERENTE!" else ""
		)
	)
end

local day20 = (reached[20] or math.huge) / hoursPerDay
print("")
if hoursPerDay == 3 then
	if day20 >= 6 and day20 <= 8 then
		print(string.format("OK: nv20 no dia %.1f (alvo 6–8).", day20))
	else
		print(
			string.format(
				"FORA DO ALVO: nv20 no dia %.1f (alvo 6–8). Ajuste as fontes de XP.",
				day20
			)
		)
		process.exit(1)
	end
end
