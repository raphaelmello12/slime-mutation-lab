--!strict

-- Posições do mapa da fatia jogável (laboratório + Clareira).
-- O servidor monta as peças a partir daqui; o cliente acha a prateleira pelo nome.
-- Puro: vetores viram tabelas {x, y, z} para rodar no Lune.

export type Bounds = {
	center: { number },
	half: { number },
}

local WorldLayout = {
	groundTop = 0.1,
	lab = {
		center = { 0, 0, 0 },
		size = { 44, 12, 44 },
		spawn = { 0, 0, 8 },
		shelf = { 0, 3.3, -19.5 },
		shelfLength = 24,
		incubator = { -14, 0, -2 },
		shop = { 14, 0, -2 },
		terminal = { -17, 0, -18 },
	},
	zones = {
		clareira = {
			center = { 0, 0, 120 },
			half = { 45, 40, 40 },
		},
	} :: { [string]: Bounds },
	-- Portal decorativo da próxima zona (ainda bloqueada).
	nextZoneGate = { 0, 0, 158 },
	wildCount = 6,
	wildRespawnSeconds = 6,
	wildSpeed = 5,
	-- Folga ao checar se o jogador está na zona (studs).
	zoneMargin = 8,
}

-- Distância só no plano XZ: a altura é conferida com `half[2]`.
function WorldLayout.contains(bounds: Bounds, position: { number }, margin: number): boolean
	local dx = math.abs(position[1] - bounds.center[1])
	local dy = math.abs(position[2] - bounds.center[2])
	local dz = math.abs(position[3] - bounds.center[3])
	return dx <= bounds.half[1] + margin
		and dz <= bounds.half[3] + margin
		and dy <= bounds.half[2] + margin
end

-- Ponto aleatório dentro da zona, longe da borda. `rng` devolve [0, 1).
function WorldLayout.randomPoint(bounds: Bounds, inset: number, rng: () -> number): { number }
	local halfX = math.max(0, bounds.half[1] - inset)
	local halfZ = math.max(0, bounds.half[3] - inset)
	return {
		bounds.center[1] + (rng() * 2 - 1) * halfX,
		bounds.center[2],
		bounds.center[3] + (rng() * 2 - 1) * halfZ,
	}
end

return WorldLayout
