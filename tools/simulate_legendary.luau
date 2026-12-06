-- Rodada 12: quantos Lendários/Míticos selvagens um jogador VÊ por hora no
-- modelo "shiny" (shared/WildRare), com 1, 10 e 30 jogadores no servidor.
--
-- `lune run tools/simulate_legendary [segundos=1800] [semente=9]`
--
-- Usa o mesmo gerente de selvagens do teste de carga (tools/load_test_wilds:
-- WildDensity.planBiome + WorldLayout, jogadores procurando, lutando e
-- capturando) para contar os NASCIMENTOS por bioma por hora. Cada nascimento
-- tem a chance do WildRare de virar raro. O aviso vai para todos que estão no
-- bioma, então cada jogador "vê" os raros do bioma onde está.
--
-- Premissas (escritas no relatório): 70% do tempo de jogo caçando (o resto é
-- laboratório, ovos, menus); sem sorte extra (x1) e com sorte média x2 (poção ou
-- Sorte do Servidor parte do tempo). Os cantos escondidos (x12) ficam de fora
-- (conta conservadora: eles só somam).

local process = require("@lune/process")
local config = require("./load_config")
local WildRare = require("../src/shared/WildRare")

-- selene: allow(global_usage)
_G.__LOAD_TEST_AS_MODULE = true
local LoadTest = require("./load_test_wilds")

local DURATION = tonumber(process.args[1]) or 1800
local SEED = tonumber(process.args[2]) or 9
local HUNT_SHARE = 0.7

local Sim = {}

-- Cenários: `count` jogadores espalhados pelos biomas que o nível libera.
-- Jogador do começo do jogo fica na Clareira; os outros se dividem.
function Sim.placement(count: number, mode: string): { string }
	local biomes = config.Hunting.biomes
	local list = {}
	for index = 1, count do
		if mode == "clareira" then
			list[index] = "clareira"
		else
			list[index] = biomes[(index - 1) % #biomes + 1].id
		end
	end
	return list
end

-- Raros vistos por hora por jogador (média), com a sorte `luck`.
function Sim.perPlayerHour(report: any, placement: { string }, luck: number): any
	local hours = report.duration / 3600
	local inBiome: { [string]: number } = {}
	for _, biomeId in placement do
		inBiome[biomeId] = (inBiome[biomeId] or 0) + 1
	end
	local legend, myth, spawns = 0, 0, 0
	for biomeId, players in inBiome do
		local chances = WildRare.chances(config, { luck = luck, players = players })
		local perHour = (report.spawnsByBiome[biomeId] or 0) / hours
		-- Cada um dos `players` no bioma vê todos os raros dele.
		legend += players * perHour * chances.Lendario
		myth += players * perHour * chances.Mitico
		spawns += players * perHour
	end
	local n = #placement
	return {
		spawnsSeen = spawns / n,
		Lendario = legend / n * HUNT_SHARE,
		Mitico = myth / n * HUNT_SHARE,
	}
end

function Sim.run(duration: number, seed: number): { any }
	local rows = {}
	for _, scenario in
		{
			{ name = "1 jogador (Clareira)", count = 1, mode = "clareira" },
			{ name = "10 jogadores espalhados", count = 10, mode = "espalhados" },
			{ name = "10 na Clareira", count = 10, mode = "clareira" },
			{ name = "30 jogadores espalhados", count = 30, mode = "espalhados" },
			{ name = "30 na Clareira", count = 30, mode = "clareira" },
		}
	do
		local placement = Sim.placement(scenario.count, scenario.mode)
		local report = LoadTest.run(scenario.name, placement, duration, seed)
		for _, luck in { 1, 2 } do
			local r = Sim.perPlayerHour(report, placement, luck)
			table.insert(rows, {
				name = scenario.name,
				luck = luck,
				spawnsSeen = r.spawnsSeen,
				legendPerHour = r.Lendario,
				mythPerHour = r.Mitico,
				firstLegendHours = if r.Lendario > 0 then 1 / r.Lendario else math.huge,
				firstMythHours = if r.Mitico > 0 then 1 / r.Mitico else math.huge,
			})
		end
	end
	return rows
end

-- selene: allow(global_usage)
if not _G.__LEGENDARY_AS_MODULE then
	local rare = config.Hunting.wildRare
	print(
		`Lendário/Mítico selvagem (shiny): Lendário 1/{math.floor(1 / rare.chance.Lendario + 0.5)}, Mítico 1/{math.floor(
			1 / rare.chance.Mitico + 0.5
		)} por nascimento ÷ (jogadores no bioma)^{rare.crowdExponent}; {math.floor(
			HUNT_SHARE * 100
		)}% do jogo caçando; {DURATION} s simulados.`
	)
	print(
		"| Cenário | Sorte | Nascimentos vistos/h | Lendários/h | 1º Lendário (h, média) | Míticos/h | 1º Mítico (h, média) |"
	)
	print("|---|---|---|---|---|---|---|")
	for _, row in Sim.run(DURATION, SEED) do
		print(
			string.format(
				"| %s | x%d | %.0f | %.3f | %.1f | %.4f | %.1f |",
				row.name,
				row.luck,
				row.spawnsSeen,
				row.legendPerHour,
				row.firstLegendHours,
				row.mythPerHour,
				row.firstMythHours
			)
		)
	end
end

return Sim
