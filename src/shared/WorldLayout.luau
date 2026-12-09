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
		-- Rodada 8: NPC Comprador (venda de slimes) e Estação de Reroll de Elemento.
		buyer = { 7, 0, -14 },
		rerollStation = { -19, 0, 5 },
		-- Rodada 10: Estação de Farm (Modo Laboratório / moedas AFK), no meio do lab, longe dos outros prompts.
		farmStation = { 0, 0, -4 },
		-- Rodada 13: Vendedor de Cargas (moedas), logo depois da porta (+Z), no
		-- caminho de quem sai do spawn, à esquerda (os placares ficam à direita).
		-- Fica de frente para a porta.
		chargeVendor = { -8, 0, 30 },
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
	-- Rodada 7: mapa ~5x maior. Rodada 9: cada bioma dobrou de área de novo
	-- (>= 2x a rodada 7), crescendo para fora do hub. A parte nova é dividida em
	-- sub-regiões com visual próprio (`subregions`), tem um segundo ponto de viagem
	-- (`extraWaypoints`), cantos escondidos com super raros (`hidden`) e recebeu o
	-- chefe e o treinador (o jogador atravessa o bioma). Maior caminhada entre
	-- pontos importantes: ~20 s andando a partir do ponto de viagem mais perto.
	ground = { center = { 0, 0, 260 }, size = { 1100, 1300 } },
	zones = {
		clareira = { center = { 0, 0, 190 }, half = { 116, 40, 110 } },
		vulcao = { center = { -344, 0, 170 }, half = { 186, 40, 88 } },
		pantano = { center = { 344, 0, 170 }, half = { 186, 40, 88 } },
		caverna = { center = { -344, 0, 430 }, half = { 186, 40, 88 } },
		geleira = { center = { 344, 0, 430 }, half = { 186, 40, 88 } },
		planalto = { center = { 0, 0, 541 }, half = { 100, 40, 179 } },
		-- Rodada 7: zona do evento de Natal (atrás do laboratório). Só é montada e
		-- povoada durante o evento (SeasonalService); fora dele a área fica vazia.
		vila_nevada = { center = { 0, 0, -215 }, half = { 80, 40, 65 } },
	} :: { [string]: Bounds },
	-- Onde o chefe de cada bioma fica parado (centro no chão), no fundo do bioma.
	-- Rodada 9: os chefes foram para as sub-regiões novas (cavernas/mangue).
	bossSpots = {
		vulcao = { -470, 0, 215 },
		pantano = { 470, 0, 215 },
		caverna = { -470, 0, 470 },
		vila_nevada = { 0, 0, -258 },
	} :: { [string]: { number } },
	-- Trilhas: listas de pontos {x, z} ligando a praça a cada bioma. O último
	-- ponto é a entrada (portal) na borda do bioma.
	trails = {
		{ zoneId = "clareira", points = { { 0, 52 }, { 0, 80 } } },
		{ zoneId = "vulcao", points = { { 0, 52 }, { -60, 70 }, { -120, 110 }, { -158, 170 } } },
		{ zoneId = "pantano", points = { { 0, 52 }, { 60, 70 }, { 120, 110 }, { 158, 170 } } },
		{
			zoneId = "caverna",
			points = { { -128, 123 }, { -128, 310 }, { -250, 310 }, { -250, 342 } },
		},
		{
			zoneId = "geleira",
			points = { { 128, 123 }, { 128, 310 }, { 250, 310 }, { 250, 342 } },
		},
		{ zoneId = "planalto", points = { { 0, 300 }, { 0, 362 } } },
	},
	-- Pontos de interesse dentro de cada bioma (todos em {x, z}):
	--   waypoint: ponto de viagem (destrava ao chegar perto);
	--   trainer: onde fica o Treinador de Elemento;
	--   landmark: marco do tema (vulcão, árvore grande, torre...);
	--   clearings: {x, z, raio} clareiras abertas;
	--   secret: {x, z, meio-lado} área secreta murada com uma fresta (super raros);
	--   paths: caminhos internos (listas de pontos) da entrada às clareiras,
	--          ao chefe, ao treinador e perto da área secreta.
	-- Rodada 9:
	--   subregions: { id, name, kind, x, z, r } partes do bioma com visual próprio
	--          (kind: bosque, rio, ruinas, lava, caverna, cristais, lago, fendas, clareira);
	--   hidden: {x, z} cantos escondidos (1 vaga cada, chance de super raro alta);
	--   extraWaypoints: { id, name, x, z } segundo ponto de viagem do bioma.
	pois = {
		clareira = {
			waypoint = { 12, 94 },
			trainer = { -75, 276 },
			landmark = { 40, 130 },
			clearings = { { -50, 120, 14 }, { 45, 180, 14 } },
			secret = { 72, 206, 9 },
			paths = {
				{ { 0, 80 }, { 0, 120 }, { -50, 120 } },
				{ { 0, 120 }, { 0, 300 } },
				{ { 0, 250 }, { -75, 276 } },
				{ { 0, 170 }, { 45, 180 }, { 60, 196 } },
				{ { 0, 240 }, { 60, 262 } },
			},
			subregions = {
				{
					id = "bosque",
					name = "Bosque Antigo",
					kind = "bosque",
					x = -66,
					z = 250,
					r = 24,
				},
				{ id = "riacho", name = "Margem do Riacho", kind = "rio", x = 66, z = 268, r = 24 },
				{
					id = "jardim",
					name = "Jardim em Ruínas",
					kind = "ruinas",
					x = -98,
					z = 165,
					r = 13,
				},
			},
			hidden = { { 108, 292 }, { -108, 292 }, { 108, 88 } },
			extraWaypoints = { { id = "clareira_norte", name = "Bosque Antigo", x = -24, z = 286 } },
		},
		vulcao = {
			waypoint = { -172, 158 },
			trainer = { -420, 104 },
			landmark = { -280, 172 },
			clearings = { { -215, 215, 14 }, { -240, 120, 14 } },
			secret = { -330, 94, 9 },
			paths = {
				{
					{ -158, 170 },
					{ -215, 170 },
					{ -215, 215 },
					{ -310, 225 },
					{ -400, 205 },
					{ -470, 215 },
				},
				{ { -215, 170 }, { -240, 120 }, { -300, 112 }, { -420, 112 } },
				{ { -300, 112 }, { -316, 106 } },
			},
			subregions = {
				{ id = "lava", name = "Campo de Lava", kind = "lava", x = -398, z = 160, r = 22 },
				{
					id = "magma",
					name = "Cavernas de Magma",
					kind = "caverna",
					x = -470,
					z = 215,
					r = 30,
				},
				{
					id = "ruinas",
					name = "Ruínas Calcinadas",
					kind = "ruinas",
					x = -488,
					z = 118,
					r = 22,
				},
			},
			hidden = { { -522, 90 }, { -522, 250 }, { -372, 252 } },
			extraWaypoints = { { id = "vulcao_oeste", name = "Campo de Lava", x = -432, z = 186 } },
		},
		pantano = {
			waypoint = { 172, 158 },
			trainer = { 420, 104 },
			landmark = { 280, 172 },
			clearings = { { 215, 215, 14 }, { 240, 120, 14 } },
			secret = { 330, 94, 9 },
			paths = {
				{
					{ 158, 170 },
					{ 215, 170 },
					{ 215, 215 },
					{ 310, 225 },
					{ 400, 205 },
					{ 470, 215 },
				},
				{ { 215, 170 }, { 240, 120 }, { 300, 112 }, { 420, 112 } },
				{ { 300, 112 }, { 316, 106 } },
			},
			subregions = {
				{ id = "rio", name = "Margem do Rio", kind = "rio", x = 398, z = 160, r = 22 },
				{
					id = "mangue",
					name = "Mangue Profundo",
					kind = "bosque",
					x = 470,
					z = 215,
					r = 30,
				},
				{
					id = "ruinas",
					name = "Ruínas Afundadas",
					kind = "ruinas",
					x = 488,
					z = 118,
					r = 22,
				},
			},
			hidden = { { 522, 90 }, { 522, 250 }, { 372, 252 } },
			extraWaypoints = { { id = "pantano_leste", name = "Margem do Rio", x = 432, z = 186 } },
		},
		caverna = {
			waypoint = { -238, 356 },
			trainer = { -430, 372 },
			landmark = { -200, 380 },
			clearings = { { -300, 390, 14 }, { -200, 425, 14 } },
			secret = { -330, 506, 9 },
			paths = {
				{ { -250, 342 }, { -250, 400 }, { -200, 425 }, { -180, 470 } },
				{ { -250, 400 }, { -300, 390 }, { -285, 490 } },
				{ { -285, 490 }, { -316, 498 } },
				{ { -300, 390 }, { -430, 380 } },
				{ { -300, 420 }, { -400, 440 }, { -470, 470 } },
			},
			subregions = {
				{
					id = "cristais",
					name = "Galeria de Cristais",
					kind = "cristais",
					x = -384,
					z = 488,
					r = 20,
				},
				{
					id = "fenda",
					name = "Fenda Escura",
					kind = "caverna",
					x = -470,
					z = 470,
					r = 30,
				},
				{
					id = "lago",
					name = "Lago Subterrâneo",
					kind = "lago",
					x = -492,
					z = 380,
					r = 22,
				},
			},
			hidden = { { -522, 350 }, { -522, 512 }, { -430, 512 } },
			extraWaypoints = {
				{ id = "caverna_funda", name = "Galeria de Cristais", x = -436, z = 420 },
			},
		},
		geleira = {
			waypoint = { 238, 356 },
			trainer = { 430, 372 },
			landmark = { 200, 380 },
			clearings = { { 300, 390, 14 }, { 200, 425, 14 } },
			secret = { 330, 506, 9 },
			paths = {
				{ { 250, 342 }, { 250, 400 }, { 200, 425 }, { 180, 470 } },
				{ { 250, 400 }, { 300, 390 }, { 285, 490 } },
				{ { 285, 490 }, { 316, 498 } },
				{ { 300, 390 }, { 430, 380 } },
				{ { 300, 420 }, { 400, 440 }, { 470, 470 } },
			},
			subregions = {
				{
					id = "ruinas",
					name = "Ruínas Geladas",
					kind = "ruinas",
					x = 384,
					z = 488,
					r = 20,
				},
				{
					id = "cavernas",
					name = "Cavernas de Gelo",
					kind = "caverna",
					x = 470,
					z = 470,
					r = 30,
				},
				{ id = "lago", name = "Lago Congelado", kind = "lago", x = 492, z = 380, r = 22 },
			},
			hidden = { { 522, 350 }, { 522, 512 }, { 430, 512 } },
			extraWaypoints = { { id = "geleira_funda", name = "Lago Congelado", x = 436, z = 420 } },
		},
		planalto = {
			waypoint = { 12, 376 },
			trainer = { -50, 690 },
			landmark = { 40, 410 },
			clearings = { { -45, 420, 14 }, { 50, 470, 14 } },
			secret = { 75, 526, 9 },
			paths = {
				{ { 0, 362 }, { 0, 420 }, { -45, 420 } },
				{ { 0, 420 }, { 0, 690 }, { -50, 690 } },
				{ { 0, 470 }, { 50, 470 }, { 64, 512 } },
				{ { 0, 640 }, { 55, 640 } },
			},
			subregions = {
				{
					id = "torres",
					name = "Torres Quebradas",
					kind = "ruinas",
					x = -55,
					z = 600,
					r = 24,
				},
				{
					id = "raios",
					name = "Clareira dos Raios",
					kind = "clareira",
					x = 58,
					z = 640,
					r = 22,
				},
				{
					id = "penhasco",
					name = "Penhasco dos Ventos",
					kind = "fendas",
					x = 58,
					z = 696,
					r = 18,
				},
			},
			hidden = { { 92, 712 }, { -92, 572 }, { -92, 712 } },
			extraWaypoints = {
				{ id = "planalto_alto", name = "Torres Quebradas", x = 20, z = 620 },
			},
		},
	},
	-- Rodada 7: evento sazonal. Portal decorado no hub (perto da praça) que leva à
	-- Vila Nevada, chegada dentro da vila e portal de volta. Todos em {x, z}.
	seasonal = {
		hubPortal = { -30, 84 },
		arrival = { 0, -160 },
		returnPortal = { 0, -153 },
		-- Árvore de Natal do hub (ao lado da praça, fora das trilhas).
		hubTree = { -13, 72 },
	},
	-- Ponto de viagem do hub (ao norte da praça), sempre liberado.
	hubWaypoint = { 14, 66 },
	pathWidth = 5,
	-- Portal (arco com placa) na entrada de cada bioma: último ponto da trilha.
	trailWidth = 7,
	wildSize = 2.6,
	-- Folga ao checar se o jogador está na zona (studs).
	zoneMargin = 8,
	-- Selvagens não nascem nem param a menos disso do centro de um chefe: senão o
	-- "E" do selvagem rouba o "Desafiar" do chefe.
	bossClearance = 26,
	-- Rodada 7: selvagens nascem perto dos jogadores (dentro deste raio) e andam
	-- só em volta de onde nasceram.
	nearSpawnRadius = 70,
	wanderRadius = 22,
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
	-- Rodada 7: selvagem normal não nasce dentro da área secreta.
	for _ = 1, 8 do
		if not WorldLayout.inSecret(zoneId, point[1], point[3], 2) then
			break
		end
		point = WorldLayout.randomPoint(bounds, inset, rng)
	end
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

-- Rodada 7 ------------------------------------------------------------------------

local function distToSegment(px: number, pz: number, a: { number }, b: { number }): number
	local abx, abz = b[1] - a[1], b[2] - a[2]
	local lengthSq = abx * abx + abz * abz
	local t = if lengthSq > 0 then ((px - a[1]) * abx + (pz - a[2]) * abz) / lengthSq else 0
	t = math.clamp(t, 0, 1)
	local cx, cz = a[1] + abx * t, a[2] + abz * t
	return math.sqrt((px - cx) ^ 2 + (pz - cz) ^ 2)
end
WorldLayout.distToSegment = distToSegment

-- Está dentro da área secreta do bioma (com folga `margin`)?
function WorldLayout.inSecret(zoneId: string, x: number, z: number, margin: number?): boolean
	local poi = WorldLayout.pois[zoneId]
	local secret = if poi ~= nil then poi.secret else nil
	if secret == nil then
		return false
	end
	local extra = margin or 0
	return math.abs(x - secret[1]) <= secret[3] + extra
		and math.abs(z - secret[2]) <= secret[3] + extra
end

-- Lugar livre para decoração: fora dos caminhos, clareiras, área secreta e longe
-- da entrada, do ponto de viagem, do treinador e do chefe.
function WorldLayout.isOpen(zoneId: string, x: number, z: number, margin: number): boolean
	local poi = WorldLayout.pois[zoneId]
	if poi == nil then
		return true
	end
	local halfPath = WorldLayout.pathWidth / 2 + margin
	for _, path in poi.paths do
		for index = 1, #path - 1 do
			if distToSegment(x, z, path[index], path[index + 1]) < halfPath then
				return false
			end
		end
	end
	for _, clearing in poi.clearings do
		if math.sqrt((x - clearing[1]) ^ 2 + (z - clearing[2]) ^ 2) < clearing[3] + margin then
			return false
		end
	end
	if WorldLayout.inSecret(zoneId, x, z, margin + 3) then
		return false
	end
	-- Rodada 9: sub-regiões têm decoração própria; cantos escondidos ficam livres.
	for _, sub in poi.subregions or {} do
		if math.sqrt((x - sub.x) ^ 2 + (z - sub.z) ^ 2) < sub.r + margin then
			return false
		end
	end
	for _, spot in poi.hidden or {} do
		if math.sqrt((x - spot[1]) ^ 2 + (z - spot[2]) ^ 2) < 6 + margin then
			return false
		end
	end
	local spots = { poi.waypoint, poi.trainer, poi.landmark }
	for _, extra in poi.extraWaypoints or {} do
		table.insert(spots, { extra.x, extra.z })
	end
	local entry = WorldLayout.entryOf(zoneId)
	if entry ~= nil then
		table.insert(spots, { entry[1], entry[3] })
	end
	local boss = WorldLayout.bossSpots[zoneId]
	if boss ~= nil then
		table.insert(spots, { boss[1], boss[3] })
	end
	for _, spot in spots do
		if math.sqrt((x - spot[1]) ^ 2 + (z - spot[2]) ^ 2) < 12 + margin then
			return false
		end
	end
	return true
end

local function clampToZone(bounds: Bounds, x: number, z: number, inset: number): (number, number)
	local hx = math.max(0, bounds.half[1] - inset)
	local hz = math.max(0, bounds.half[3] - inset)
	return math.clamp(x, bounds.center[1] - hx, bounds.center[1] + hx),
		math.clamp(z, bounds.center[3] - hz, bounds.center[3] + hz)
end

local function clearOfBoss(zoneId: string, x: number, z: number): boolean
	local spot = WorldLayout.bossSpots[zoneId]
	if spot == nil then
		return true
	end
	local clearance = WorldLayout.bossClearance
	return (x - spot[1]) ^ 2 + (z - spot[3]) ^ 2 >= clearance * clearance
end

-- Ponto para um selvagem perto de `around` ({x, y, z}), dentro do bioma, fora da
-- arena do chefe e da área secreta. Se não achar, cai no wildPoint normal.
function WorldLayout.nearPoint(
	zoneId: string,
	around: { number },
	radius: number,
	rng: () -> number,
	minDistance: number?
): { number }
	local bounds = WorldLayout.zones[zoneId]
	local inner = math.clamp(minDistance or 0, 0, radius)
	for _ = 1, 16 do
		local angle = rng() * math.pi * 2
		local distance = inner + math.sqrt(rng()) * (radius - inner)
		local x, z = clampToZone(
			bounds,
			around[1] + math.cos(angle) * distance,
			around[3] + math.sin(angle) * distance,
			6
		)
		if clearOfBoss(zoneId, x, z) and not WorldLayout.inSecret(zoneId, x, z, 2) then
			return { x, bounds.center[2], z }
		end
	end
	return WorldLayout.wildPoint(zoneId, 6, rng)
end

-- Ponto aleatório dentro da área secreta (os super raros nascem aqui).
function WorldLayout.secretPoint(zoneId: string, rng: () -> number): { number }?
	local poi = WorldLayout.pois[zoneId]
	local secret = if poi ~= nil then poi.secret else nil
	if secret == nil then
		return nil
	end
	local inner = math.max(1, secret[3] - 2.5)
	return {
		secret[1] + (rng() * 2 - 1) * inner,
		WorldLayout.zones[zoneId].center[2],
		secret[2] + (rng() * 2 - 1) * inner,
	}
end

-- Rodada 9: sub-região onde o ponto está (ou nil).
function WorldLayout.subregionAt(zoneId: string, x: number, z: number): any?
	local poi = WorldLayout.pois[zoneId]
	if poi == nil then
		return nil
	end
	for _, sub in poi.subregions or {} do
		if (x - sub.x) ^ 2 + (z - sub.z) ^ 2 <= sub.r * sub.r then
			return sub
		end
	end
	return nil
end

-- Rodada 9: centros das sub-regiões e do miolo antigo, para espalhar os
-- selvagens ociosos pelo bioma inteiro (cada parte tem alguém andando).
function WorldLayout.idleAnchors(zoneId: string): { { number } }
	local list: { { number } } = {}
	local poi = WorldLayout.pois[zoneId]
	if poi == nil then
		local bounds = WorldLayout.zones[zoneId]
		if bounds ~= nil then
			table.insert(list, bounds.center)
		end
		return list
	end
	for _, clearing in poi.clearings do
		table.insert(list, { clearing[1], 0, clearing[2] })
	end
	for _, sub in poi.subregions or {} do
		table.insert(list, { sub.x, 0, sub.z })
	end
	return list
end

-- Pontos de viagem (hub + um por bioma). id do bioma = id do ponto.
function WorldLayout.waypoints(): { { id: string, zoneId: string?, name: string?, position: { number } } }
	local list = {
		{
			id = "hub",
			zoneId = nil,
			position = { WorldLayout.hubWaypoint[1], 0, WorldLayout.hubWaypoint[2] },
		},
	}
	local ids = {}
	for zoneId in WorldLayout.pois do
		table.insert(ids, zoneId)
	end
	table.sort(ids)
	for _, zoneId in ids do
		local poi = WorldLayout.pois[zoneId]
		local spot = poi.waypoint
		table.insert(list, { id = zoneId, zoneId = zoneId, position = { spot[1], 0, spot[2] } })
		-- Rodada 9: segundo ponto de viagem nas sub-regiões novas.
		for _, extra in poi.extraWaypoints or {} do
			table.insert(list, {
				id = extra.id,
				zoneId = zoneId,
				name = extra.name,
				position = { extra.x, 0, extra.z },
			})
		end
	end
	return list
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
