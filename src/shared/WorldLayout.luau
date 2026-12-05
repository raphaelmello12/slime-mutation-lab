--!strict

-- Posições do mapa: laboratório (hub), praça, biomas de caça, trilhas e chefes.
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
		cosmeticShop = { 14, 0, 12 },
		-- Máquina de fusão de estrelas (rodada 4), espelhando o Ateliê.
		fusionBench = { -14, 0, 12 },
		-- Incubadora de Mutação (rodada 5), no canto do fundo à direita.
		mutationLab = { 16, 0, -13 },
		-- Estação de Treino de IV (rodada 6), no fundo à esquerda do centro.
		trainingStation = { -7, 0, -13 },
		-- Sala VIP (rodada 6): fora do laboratório, entre a porta e a Praça de Trocas.
		vipRoom = { -20, 0, 32 },
		-- Porta na parede da frente (+Z). O tutorial tranca aqui.
		doorWidth = 10,
		doorHeight = 9,
	},
	-- Placares globais (rodada 6): à direita de quem sai do laboratório, de frente para a porta.
	leaderboards = { center = { 24, 0, 30 }, spacing = 13 },
	plaza = {
		center = { 0, 0, 52 },
		radius = 14,
	},
	-- Praça de trocas (rodada 5): barracas em arco, a oeste da praça central,
	-- longe das trilhas. `stallRadius` é a distância do centro até cada barraca.
	tradePlaza = {
		center = { -46, 0, 30 },
		radius = 13,
		stallRadius = 10,
	},
	zones = {
		clareira = { center = { 0, 0, 125 }, half = { 40, 40, 32 } },
		vulcao = { center = { -150, 0, 120 }, half = { 42, 40, 40 } },
		pantano = { center = { 150, 0, 120 }, half = { 42, 40, 40 } },
		caverna = { center = { -150, 0, 265 }, half = { 42, 40, 40 } },
		geleira = { center = { 150, 0, 265 }, half = { 42, 40, 40 } },
		planalto = { center = { 0, 0, 275 }, half = { 40, 40, 40 } },
	} :: { [string]: Bounds },
	-- Onde o chefe de cada bioma fica parado (centro no chão).
	bossSpots = {
		vulcao = { -165, 0, 138 },
		pantano = { 165, 0, 138 },
		caverna = { -162, 0, 285 },
	} :: { [string]: { number } },
	-- Trilhas: listas de pontos {x, z} ligando a praça a cada bioma.
	trails = {
		{ zoneId = "clareira", points = { { 0, 52 }, { 0, 93 } } },
		{ zoneId = "vulcao", points = { { 0, 52 }, { -60, 70 }, { -108, 112 } } },
		{ zoneId = "pantano", points = { { 0, 52 }, { 60, 70 }, { 108, 112 } } },
		{
			zoneId = "caverna",
			points = { { -60, 70 }, { -75, 90 }, { -75, 195 }, { -150, 195 }, { -150, 225 } },
		},
		{
			zoneId = "geleira",
			points = { { 60, 70 }, { 75, 90 }, { 75, 195 }, { 150, 195 }, { 150, 225 } },
		},
		{ zoneId = "planalto", points = { { 0, 157 }, { 0, 235 } } },
	},
	-- Portal (arco com placa) na entrada de cada bioma: último ponto da trilha.
	trailWidth = 7,
	wildSize = 2.6,
	-- Folga ao checar se o jogador está na zona (studs).
	zoneMargin = 8,
	-- Selvagens não nascem nem param a menos disso do centro de um chefe: senão o
	-- "E" do selvagem rouba o "Desafiar" do chefe.
	bossClearance = 26,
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

-- Ponto para um selvagem: como randomPoint, mas fora da arena do chefe da zona.
-- Tenta algumas vezes; se não achar, empurra o ponto para a borda da folga.
function WorldLayout.wildPoint(zoneId: string, inset: number, rng: () -> number): { number }
	local bounds = WorldLayout.zones[zoneId]
	local spot = WorldLayout.bossSpots[zoneId]
	local point = WorldLayout.randomPoint(bounds, inset, rng)
	if spot == nil then
		return point
	end
	local clearance = WorldLayout.bossClearance
	for _ = 1, 12 do
		local dx = point[1] - spot[1]
		local dz = point[3] - spot[3]
		if dx * dx + dz * dz >= clearance * clearance then
			return point
		end
		point = WorldLayout.randomPoint(bounds, inset, rng)
	end
	-- Empurra na direção do centro da zona (sempre longe do chefe).
	local cx = bounds.center[1] - spot[1]
	local cz = bounds.center[3] - spot[3]
	local length = math.max(math.sqrt(cx * cx + cz * cz), 0.001)
	return { spot[1] + cx / length * clearance, bounds.center[2], spot[3] + cz / length * clearance }
end

-- Laboratório como Bounds (para o tutorial prender o jogador lá dentro).
function WorldLayout.labBounds(): Bounds
	local lab = WorldLayout.lab
	return {
		center = lab.center,
		half = { lab.size[1] / 2, 30, lab.size[3] / 2 },
	}
end

-- Ponto de entrada (portal) de um bioma: o último ponto da sua trilha.
function WorldLayout.entryOf(zoneId: string): { number }?
	for _, trail in WorldLayout.trails do
		if trail.zoneId == zoneId then
			local last = trail.points[#trail.points]
			return { last[1], 0, last[2] }
		end
	end
	return nil
end

-- Bioma onde a posição está (ou nil).
function WorldLayout.zoneAt(position: { number }, margin: number): string?
	for zoneId, bounds in WorldLayout.zones do
		if WorldLayout.contains(bounds, position, margin) then
			return zoneId
		end
	end
	return nil
end

return WorldLayout
