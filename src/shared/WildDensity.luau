--!strict

-- Rodada 9: quantos selvagens cada bioma quer e perto de quem nascem. Puro (roda
-- no Lune, usado pelo WorldService e pelo teste de carga tools/load_test_wilds).
--
-- Regras (números em Config.Hunting):
--   * Bioma vazio: `idleWildCount`.
--   * Com N jogadores: idle + `perPlayerWilds` × N, até o teto do bioma
--     (`wildCount`).
--   * Soma dos biomas nunca passa de `serverWildCap` (desempenho com 30 jogadores):
--     se passar, todos encolhem na mesma proporção, mas cada bioma com gente
--     garante `minPerPlayer` por jogador.
--   * Nasce perto do jogador com MENOS selvagens livres por perto (ninguém fica
--     sem ter o que atacar quando o bioma está cheio).
--   * Livre a mais de `despawnDistance` de todo jogador some.

export type Point = { x: number, z: number }

local WildDensity = {}

local function dist2(a: Point, b: Point): number
	local dx, dz = a.x - b.x, a.z - b.z
	return dx * dx + dz * dz
end

-- Quantos o bioma quer, sem olhar o teto do servidor.
function WildDensity.desired(biome: any, players: number, hunting: any): number
	local idle = biome.idleWildCount or biome.wildCount or 0
	if players <= 0 then
		return idle
	end
	local cap = biome.wildCount or idle
	return math.min(cap, idle + (hunting.perPlayerWilds or 0) * players)
end

-- Divide o teto do servidor. `wants[i] = { desired, players }`. Devolve a lista
-- final na mesma ordem (inteiros, soma <= cap, a menos que o piso por jogador
-- sozinho já passe do teto).
function WildDensity.allocate(
	wants: { { desired: number, players: number } },
	hunting: any
): { number }
	local cap = hunting.serverWildCap or math.huge
	local total = 0
	for _, want in wants do
		total += want.desired
	end
	local result: { number } = {}
	if total <= cap then
		for index, want in wants do
			result[index] = want.desired
		end
		return result
	end
	local floorPer = hunting.minPerPlayer or 0
	local scale = cap / total
	local used = 0
	for index, want in wants do
		local share = math.floor(want.desired * scale)
		local floorValue = math.min(want.desired, floorPer * want.players)
		result[index] = math.max(share, floorValue)
		used += result[index]
	end
	-- Sobra do arredondamento vai para quem tem mais jogadores.
	local order = {}
	for index in wants do
		table.insert(order, index)
	end
	table.sort(order, function(a, b)
		if wants[a].players ~= wants[b].players then
			return wants[a].players > wants[b].players
		end
		return a < b
	end)
	local guard = 0
	while used < cap and guard < 1000 do
		guard += 1
		local gave = false
		for _, index in order do
			if used >= cap then
				break
			end
			if result[index] < wants[index].desired then
				result[index] += 1
				used += 1
				gave = true
			end
		end
		if not gave then
			break
		end
	end
	return result
end

-- Quantos livres estão a até `radius` de cada jogador.
function WildDensity.nearbyCounts(players: { Point }, wilds: { Point }, radius: number): { number }
	local r2 = radius * radius
	local counts: { number } = {}
	for index, player in players do
		local count = 0
		for _, wild in wilds do
			if dist2(player, wild) <= r2 then
				count += 1
			end
		end
		counts[index] = count
	end
	return counts
end

-- Índice do jogador que mais precisa de um selvagem (menos livres por perto).
-- Empate: o primeiro. nil sem jogadores.
function WildDensity.neediest(counts: { number }): number?
	local best: number? = nil
	local bestCount = math.huge
	for index, count in counts do
		if count < bestCount then
			best = index
			bestCount = count
		end
	end
	return best
end

-- O selvagem livre em `at` está longe de todos os jogadores?
function WildDensity.farFromAll(at: Point, players: { Point }, distance: number): boolean
	local d2 = distance * distance
	for _, player in players do
		if dist2(at, player) < d2 then
			return false
		end
	end
	return true
end

-- Uma rodada do gerente num bioma (vagas normais; secretas/escondidas à parte).
-- input = {
--   wilds = { [índice] = { x, z, busy } },  -- selvagens vivos nas vagas normais
--   waits = { [índice] = instante em que a vaga pode renascer },
--   players = { Point }, anchors = { Point } (centros das sub-regiões),
--   desired = número, now = número,
-- }
-- Devolve { despawn = { índice }, spawn = { { index, player?, anchor? } } }.
function WildDensity.planBiome(input: any, hunting: any): any
	local despawn: { number } = {}
	local spawn: { any } = {}
	local players: { Point } = input.players
	local distance = hunting.despawnDistance or 120
	local alive: { [number]: any } = {}
	for index, wild in input.wilds do
		local remove = false
		if not wild.busy then
			local far = #players > 0 and WildDensity.farFromAll(wild, players, distance)
			local surplus = index > input.desired
				and (#players == 0 or WildDensity.farFromAll(wild, players, 40))
			remove = far or surplus
		end
		if remove then
			table.insert(despawn, index)
		else
			alive[index] = wild
		end
	end
	table.sort(despawn)
	local free: { Point } = {}
	for _, wild in alive do
		if not wild.busy then
			table.insert(free, wild)
		end
	end
	local counts = WildDensity.nearbyCounts(players, free, hunting.nearbyRadius or 60)
	local anchors = input.anchors or {}
	local budget = hunting.maxSpawnsPerTick or math.huge
	for index = 1, input.desired do
		if #spawn >= budget then
			break
		end
		if alive[index] == nil and (input.waits[index] or 0) <= input.now then
			if #players > 0 then
				local who = WildDensity.neediest(counts) :: number
				counts[who] += 1
				table.insert(spawn, { index = index, player = who })
			elseif #anchors > 0 then
				table.insert(spawn, { index = index, anchor = (index - 1) % #anchors + 1 })
			else
				table.insert(spawn, { index = index })
			end
		end
	end
	return { despawn = despawn, spawn = spawn }
end

return WildDensity
