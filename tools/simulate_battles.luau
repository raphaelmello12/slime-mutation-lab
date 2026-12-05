-- Balanceamento da luta: taxa de vitória e rodadas médias em confrontos de referência.
-- `lune run tools/simulate_battles`  (opcional: número de lutas por confronto)
--
-- Serve para comparar a luta antes/depois de mudar fórmula ou atributos. Os times
-- usam IV médio (50%) quando o sistema de IV existe, para o número ser estável.

local process = require("@lune/process")

local config = require("./load_config")
local Battle = require("../src/shared/Battle")

local samples = tonumber(process.args[1]) or 200

-- Rodada 7: slime não tem nível; o 3º argumento é ignorado (mantido p/ as chamadas antigas).
local function mine(slimeId: string, stars: number?, _level: number?, ivs: any?): any
	return {
		uid = slimeId,
		slimeId = slimeId,
		mutations = {},
		stars = stars or 0,
		ivs = ivs,
	}
end

local function team(entries: { any }): { any }
	local list = {}
	for index, entry in entries do
		table.insert(list, Battle.fighterFromSlime(entry, config, `p{index}`))
	end
	return list
end

local function run(label: string, players: () -> { any }, enemies: () -> { any })
	local wins, rounds = 0, 0
	for seed = 1, samples do
		local result = Battle.resolve(players(), enemies(), seed * 7919, config)
		rounds += result.rounds
		if result.winner == "player" then
			wins += 1
		end
	end
	print(
		string.format(
			"%-58s vitória %5.1f%%  rodadas %5.1f",
			label,
			wins / samples * 100,
			rounds / samples
		)
	)
	return wins / samples, rounds / samples
end

local function wild(slimeId: string, difficulty: number): () -> { any }
	return function()
		return { Battle.wildFighter(slimeId, difficulty, config) }
	end
end

local function boss(id: string): () -> { any }
	return function()
		return { Battle.bossFighter(config.encountersById[id]) }
	end
end

local starter = function()
	return team({ mine("slime_fogo_01") })
end
local trio = function()
	return team({ mine("slime_fogo_01"), mine("slime_agua_02"), mine("slime_planta_01") })
end
local mid = function()
	return team({
		mine("slime_fogo_04", 2),
		mine("slime_pedra_02", 2),
		mine("slime_eletrico_02", 1),
	})
end

local results = {}
local function record(key: string, ...)
	results[key] = { run(...) }
end

print(`Lutas por confronto: {samples}`)
print("")
print("1 x 1 (mesma raridade, nível 1)")
record(
	"fogo_planta",
	"Brasinha vs Folhinha (vantagem de tipo)",
	starter,
	wild("slime_planta_01", 0)
)
record("fogo_agua", "Brasinha vs Gotícula (desvantagem)", starter, wild("slime_agua_01", 0))
record("fogo_normal", "Brasinha vs Gelatino (neutro)", starter, wild("slime_normal_01", 0))
record("pedra_eletrico", "Pedra comum vs Elétrico comum", function()
	return team({ mine("slime_pedra_01") })
end, wild("slime_eletrico_01", 0))
record("lutador_fantasma", "Lutador comum vs Fantasma comum", function()
	return team({ mine("slime_lutador_01") })
end, wild("slime_fantasma_01", 0))
record("psiquico_lutador", "Psíquico comum vs Lutador comum", function()
	return team({ mine("slime_psiquico_01") })
end, wild("slime_lutador_01", 0))
print("")
print("Inicial sozinho vs selvagens da Clareira")
record("starter_z1", "Brasinha vs Gelatino dif 0", starter, wild("slime_normal_01", 0))
record("starter_z1b", "Brasinha vs Fagulho dif 2", starter, wild("slime_fogo_02", 2))
print("")
print("Rodada 7: evento de Natal (Vila Nevada, aberta desde o nível 1)")
local function natalWild(slimeId: string): () -> { any }
	return wild(slimeId, config.encountersById.selvagem_natal.difficulty)
end
local iceStarter = function()
	return team({ mine("slime_gelo_01") })
end
record("natal_floquinho", "Inicial Gelo vs Floquinho", iceStarter, natalWild("evt_floquinho"))
record("natal_biscoitinho", "Brasinha vs Biscoitinho", starter, natalWild("evt_biscoitinho"))
record(
	"natal_pinheirinho",
	"Brasinha vs Pinheirinho (Incomum)",
	starter,
	natalWild("evt_pinheirinho")
)
record("natal_sinetinho", "Trio comum vs Sinetinho (Raro)", trio, natalWild("evt_sinetinho"))
record("natal_boss_trio", "Trio comum vs Monarca Natalino", trio, boss("boss_natal"))
record("natal_boss_mid", "Time médio vs Monarca Natalino", mid, boss("boss_natal"))
print("")
print("Trio comum vs selvagens")
record("trio_lvl3", "Trio comum vs Incomum dif 2", trio, wild("slime_normal_02", 2))
record("trio_lvl5", "Trio comum vs Raro dif 4", trio, wild("slime_terra_02", 4))
record("trio_epic", "Trio comum vs Épico nv 7 (super raro)", trio, wild("slime_fogo_04", 6))
print("")
print("Time médio (Épico 2★ + 2 Incomuns) vs chefes")
for _, encounter in config.Encounters do
	if encounter.kind == "boss" then
		record(
			`mid_{encounter.id}`,
			`Time médio vs {encounter.displayName}`,
			mid,
			boss(encounter.id)
		)
	end
end
record("trio_boss", "Trio comum vs Rei Magma", trio, boss("boss_vulcao"))

-- Rodada 6: Treinadores de Elemento (time igual ao do BattleService.fightTrainer).
local function trainer(id: string): () -> { any }
	return function()
		local list = {}
		for index, member in config.trainersById[id].team do
			local iv = member[4] or 50
			local fighter = Battle.fighterFromSlime({
				uid = `t{index}`,
				slimeId = member[1],
				mutations = {},
				stars = member[3],
				ivs = { hp = iv, atk = iv, def = iv, spAtk = iv, spDef = iv, spd = iv },
			}, config, `t{index}`)
			fighter.difficulty = member[2]
			fighter.side = "enemy"
			table.insert(list, fighter)
		end
		return list
	end
end
local strong = function()
	return team({
		mine(
			"slime_fogo_04",
			3,
			1,
			{ hp = 60, atk = 60, def = 60, spAtk = 60, spDef = 60, spd = 60 }
		),
		mine("slime_pedra_04", 3),
		mine("slime_eletrico_04", 2),
	})
end
local counter = function()
	return team({
		mine("slime_agua_04", 3),
		mine("slime_planta_04", 3),
		mine("slime_terra_04", 2),
	})
end
print("")
print("Treinadores de Elemento (trio comum / time médio / time forte: 3 Épicos 2-3★)")
for _, entry in config.Trainers do
	record(`trio_{entry.id}`, `Trio comum vs {entry.displayName}`, trio, trainer(entry.id))
	record(`mid_{entry.id}`, `Time médio vs {entry.displayName}`, mid, trainer(entry.id))
	record(`strong_{entry.id}`, `Time forte vs {entry.displayName}`, strong, trainer(entry.id))
	record(
		`counter_{entry.id}`,
		`Time forte alternativo (Água/Planta/Terra) vs {entry.displayName}`,
		counter,
		trainer(entry.id)
	)
end

-- Rodada 7: time que o jogador PODE usar no nível de entrada da zona de cada
-- treinador (Config/PlayerLevel.teamLevels), com vantagem de tipo e IV médio (50).
-- Meta: 1ª vitória possível na entrada (50–90%), sem ser automática.
local entryTeams = {
	treinador_clareira = {
		{ "slime_fogo_01", 0 },
		{ "slime_agua_01", 0 },
		{ "slime_lutador_01", 0 },
	},
	treinador_vulcao = { { "slime_agua_02", 1 }, { "slime_agua_01", 2 }, { "slime_terra_01", 2 } },
	treinador_pantano = {
		{ "slime_psiquico_03", 1 },
		{ "slime_eletrico_02", 3 },
		{ "slime_planta_01", 5 },
	},
	treinador_caverna = {
		{ "slime_agua_04", 1 },
		{ "slime_planta_04", 1 },
		{ "slime_lutador_03", 4 },
	},
	treinador_geleira = {
		{ "slime_fogo_04", 4 },
		{ "slime_lutador_04", 4 },
		{ "slime_pedra_04", 1 },
	},
	treinador_planalto = {
		{ "slime_pedra_04", 4 },
		{ "slime_terra_04", 5 },
		{ "slime_metal_04", 1 },
	},
}
print("")
print("Rodada 7: time permitido no nível de entrada da zona (com vantagem de tipo)")
for _, entry in config.Trainers do
	local picks = entryTeams[entry.id]
	if picks ~= nil then
		local zone = config.biomesById[entry.biomeId].order
		local level = config.PlayerLevel.zoneLevels[zone]
		local players = function()
			local list = {}
			for _, pick in picks do
				table.insert(list, mine(pick[1], pick[2]))
			end
			return team(list)
		end
		record(`entry_{entry.id}`, `nv{level} vs {entry.displayName}`, players, trainer(entry.id))
	end
end

return results
