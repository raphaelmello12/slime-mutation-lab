-- Rodada 9: teste de carga do gerente de selvagens com até 30 jogadores, usando a
-- MESMA lógica do servidor (shared/WildDensity.planBiome + WorldLayout).
--
-- `lune run tools/load_test_wilds [segundos] [semente]`
--
-- Cenários: todos os 30 na Clareira (pior caso), espalhados pelos 6 biomas e
-- metade num bioma só. Cada jogador procura o selvagem livre mais perto, anda até
-- ele (16 studs/s), luta 15–35 s, captura (a vaga renasce depois de
-- wildRespawnSeconds) e fica 5–20 s parado (menus) antes de procurar de novo.
--
-- Mede: maior tempo procurando sem um selvagem livre a até 40 studs, total de
-- selvagens (teto do servidor), custo do planejamento por rodada e se as vagas
-- voltam ao mínimo quando todos saem (sem vazamento).

local process = require("@lune/process")
local config = require("./load_config")
local WorldLayout = require("../src/shared/WorldLayout")
local WildDensity = require("../src/shared/WildDensity")
local RNG = require("../src/shared/RNG")

local hunting = config.Hunting
local DURATION = tonumber(process.args[1]) or 900
local SEED = tonumber(process.args[2]) or 9
local DT = 0.5
local REACH = 40
local PROMPT = 12
local WALK = hunting.walkSpeed
local INSTANCES_PER_WILD = 60 -- modelo + placa + prompt + ícones (medido no Studio, rodada 9)

local LoadTest = {}

local function dist(a: any, b: any): number
	return math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2)
end

-- Um cenário: `placement[i]` = bioma do jogador i. Devolve o relatório.
function LoadTest.run(name: string, placement: { string }, duration: number, seed: number): any
	local rng = RNG.makeStream(seed)
	local biomes = config.Hunting.biomes
	local state: { [string]: any } = {}
	for _, biome in biomes do
		state[biome.id] = { wilds = {}, waits = {} }
	end
	local players = {}
	for index, biomeId in placement do
		local bounds = WorldLayout.zones[biomeId]
		local p = WorldLayout.randomPoint(bounds, 10, rng)
		players[index] = {
			biomeId = biomeId,
			x = p[1],
			z = p[3],
			mode = "search",
			timer = 0,
			gap = 0,
			target = nil,
		}
	end
	local now = 0
	local nextTick = 0
	local maxGap = 0
	local gaps = {}
	local maxWilds = 0
	local maxPlanMs = 0
	local fights = 0
	-- Rodada 12: nascimentos por bioma (tools/simulate_legendary).
	local spawnsByBiome: { [string]: number } = {}
	local function anchorsOf(biomeId: string): { any }
		local list = {}
		for _, a in WorldLayout.idleAnchors(biomeId) do
			table.insert(list, { x = a[1], z = a[3] })
		end
		return list
	end
	local function tick(activePlayers: { any })
		local wants = {}
		local perBiome = {}
		for index, biome in biomes do
			local inside = {}
			for _, player in activePlayers do
				if player.biomeId == biome.id then
					table.insert(inside, player)
				end
			end
			perBiome[index] = inside
			wants[index] =
				{ desired = WildDensity.desired(biome, #inside, hunting), players = #inside }
		end
		local allocation = WildDensity.allocate(wants, hunting)
		local total = 0
		for index, biome in biomes do
			local s = state[biome.id]
			local started = os.clock()
			local plan = WildDensity.planBiome({
				wilds = s.wilds,
				waits = s.waits,
				players = perBiome[index],
				anchors = anchorsOf(biome.id),
				desired = allocation[index],
				now = now,
			}, hunting)
			maxPlanMs = math.max(maxPlanMs, (os.clock() - started) * 1000)
			for _, slot in plan.despawn do
				s.wilds[slot] = nil
			end
			for _, order in plan.spawn do
				local point
				if order.player ~= nil then
					local who = perBiome[index][order.player]
					point = WorldLayout.nearPoint(
						biome.id,
						{ who.x, 0, who.z },
						WorldLayout.nearSpawnRadius,
						rng,
						18
					)
				elseif order.anchor ~= nil then
					local anchor = anchorsOf(biome.id)[order.anchor]
					point = WorldLayout.nearPoint(biome.id, { anchor.x, 0, anchor.z }, 26, rng, 0)
				else
					point = WorldLayout.wildPoint(biome.id, 6, rng)
				end
				s.wilds[order.index] = { x = point[1], z = point[3], busy = false }
				if now > 0 and now < duration then
					spawnsByBiome[biome.id] = (spawnsByBiome[biome.id] or 0) + 1
				end
			end
			for _ in s.wilds do
				total += 1
			end
		end
		maxWilds = math.max(maxWilds, total)
		return total
	end

	while now < duration do
		if now >= nextTick then
			tick(players)
			nextTick = now + hunting.wildTickSeconds
		end
		for _, player in players do
			local s = state[player.biomeId]
			if player.mode == "search" then
				-- Selvagem livre mais perto (dentro do alcance de visão de 60).
				local best, bestIndex, bestD = nil, nil, math.huge
				for index, wild in s.wilds do
					if not wild.busy then
						local d = dist(player, wild)
						if d < bestD then
							best, bestIndex, bestD = wild, index, d
						end
					end
				end
				if best ~= nil and bestD <= REACH then
					if player.gap > 0 then
						table.insert(gaps, player.gap)
					end
					player.gap = 0
				else
					player.gap += DT
					maxGap = math.max(maxGap, player.gap)
				end
				if best ~= nil and bestD <= 80 then
					-- Anda até ele.
					local step = math.min(WALK * DT, bestD)
					if bestD > 0 then
						player.x += (best.x - player.x) / bestD * step
						player.z += (best.z - player.z) / bestD * step
					end
					if bestD - step <= PROMPT then
						best.busy = true
						player.mode = "fight"
						player.target = bestIndex
						player.timer = 15 + rng() * 20
						fights += 1
					end
				else
					-- Passeia pelo bioma.
					local bounds = WorldLayout.zones[player.biomeId]
					local goal = WorldLayout.randomPoint(bounds, 10, rng)
					local dx, dz = goal[1] - player.x, goal[3] - player.z
					local d = math.max(math.sqrt(dx * dx + dz * dz), 0.001)
					player.x += dx / d * WALK * DT
					player.z += dz / d * WALK * DT
				end
			elseif player.mode == "fight" then
				player.timer -= DT
				if player.timer <= 0 then
					-- Capturou: a vaga renasce depois do respawn.
					s.wilds[player.target] = nil
					s.waits[player.target] = now + hunting.wildRespawnSeconds
					player.mode = "pause"
					player.timer = 5 + rng() * 15
				end
			else
				player.timer -= DT
				if player.timer <= 0 then
					player.mode = "search"
				end
			end
		end
		now += DT
	end
	table.sort(gaps)
	local p95 = if #gaps > 0 then gaps[math.max(1, math.floor(#gaps * 0.95))] else 0
	-- Todos saem: em 2 min o mapa volta aos ociosos (nada fica preso).
	-- Quem sai no meio da luta solta o selvagem (BattleService.finishLost).
	for _, s in state do
		for _, wild in s.wilds do
			wild.busy = false
		end
	end
	local empty = {}
	local after = 0
	for _ = 1, math.ceil(120 / hunting.wildTickSeconds) do
		after = tick(empty)
		now += hunting.wildTickSeconds
	end
	local idleTotal = 0
	for _, biome in biomes do
		idleTotal += biome.idleWildCount
	end
	return {
		name = name,
		players = #placement,
		fights = fights,
		fightsPerHour = fights / #placement / (duration / 3600),
		maxGap = maxGap,
		p95Gap = p95,
		maxWilds = maxWilds,
		maxInstances = maxWilds * INSTANCES_PER_WILD,
		maxPlanMs = maxPlanMs,
		afterLeave = after,
		idleTotal = idleTotal,
		spawnsByBiome = spawnsByBiome,
		duration = duration,
	}
end

function LoadTest.scenarios(count: number): { { name: string, placement: { string } } }
	local biomes = config.Hunting.biomes
	local allIn = {}
	local spread = {}
	local half = {}
	for index = 1, count do
		allIn[index] = "clareira"
		spread[index] = biomes[(index - 1) % #biomes + 1].id
		half[index] = if index <= count / 2 then "caverna" else biomes[(index - 1) % #biomes + 1].id
	end
	return {
		{ name = "30 na Clareira", placement = allIn },
		{ name = "30 espalhados", placement = spread },
		{ name = "15 na Caverna + 15 espalhados", placement = half },
	}
end

-- selene: allow(global_usage)
if process.args[1] ~= "--module" and not _G.__LOAD_TEST_AS_MODULE then
	print(`Teste de carga dos selvagens ({DURATION} s simulados, teto {hunting.serverWildCap})`)
	for _, scenario in LoadTest.scenarios(hunting.maxServerPlayers) do
		local r = LoadTest.run(scenario.name, scenario.placement, DURATION, SEED)
		print(
			string.format(
				"%-30s lutas/h por jogador %5.1f | maior espera %4.1f s (p95 %4.1f s) | selvagens máx %3d (~%d instâncias) | plano %.2f ms | depois que todos saem %d (ociosos %d)",
				r.name,
				r.fightsPerHour,
				r.maxGap,
				r.p95Gap,
				r.maxWilds,
				r.maxInstances,
				r.maxPlanMs,
				r.afterLeave,
				r.idleTotal
			)
		)
	end
end

return LoadTest
