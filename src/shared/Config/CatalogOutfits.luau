--!strict

-- Rodada 8: trajes do personagem (só no jogo, feitos de peças soldadas por cima
-- do avatar — nada do catálogo do Roblox) e skins da Pistola de Vácuo.
-- Config/CosmeticCatalog soma preço e produto. Só visual.
--
-- Slots: chapeu, oculos, roupa (jaleco/macacão), mochila, luvas, pistola.
--
-- Espaços das peças (`at`), resolvidos por CosmeticAnchors.outfitRegion:
--   "head"           → studs de uma cabeça de referência 1,2 × 1,2 × 1,2 (centro na
--                      origem, topo y = 0,6, frente -Z); escala uniforme pela cabeça.
--   "torso"          → fração do tronco (UpperTorso no R15, Torso no R6): faces em ±0,5.
--                      Costas = z positivo.
--   "lhand"/"rhand"  → fração da mão (R15) ou da ponta do braço (R6).
--   "lleg"/"rleg"    → fração da coxa (R15) ou da metade de cima da perna (R6).
-- Formas: Ball, Block, Wedge, Ellipsoid, VCylinder {d, altura, d}, ZCylinder {d, d, prof.}.
--
-- Pistola: `skin` recolore as peças da pistola (LabService.buildGun) por papel:
--   metal (cano/funil), dark (cabo/aletas/tampas/mangueira), accent (tanque/gatilho),
--   glow (aro e gosma do frasco). `decor` = peças extras em studs relativas ao Handle
--   (cano 0,5 × 0,5 × 1,5; frente -Z; tanque em y 0,46).

type Part = { [string]: any }

local WHITE = { 248, 248, 252 }
local BLACK = { 30, 30, 36 }
local GOLD = { 255, 200, 60 }
local SILVER = { 200, 205, 215 }
local PINK = { 255, 140, 190 }
local HOTPINK = { 255, 70, 150 }
local RED = { 215, 45, 55 }
local GREEN = { 50, 160, 80 }
local LEAF = { 100, 200, 90 }
local BROWN = { 140, 90, 55 }
local ORANGE = { 255, 140, 40 }
local YELLOW = { 255, 225, 70 }
local BLUE = { 70, 140, 255 }
local NAVY = { 40, 50, 100 }
local PURPLE = { 140, 80, 210 }
local LILAC = { 200, 160, 255 }
local CYAN = { 70, 240, 255 }
local MAGENTA = { 255, 60, 220 }
local PASTEL_PINK = { 255, 200, 220 }
local PASTEL_BLUE = { 180, 220, 255 }
local PASTEL_YELLOW = { 255, 245, 180 }
local SLIME = { 110, 255, 150 }
local GUNMETAL = { 70, 80, 98 }
local DARK = { 34, 38, 48 }

local function p(
	at: string,
	shape: string,
	size: { number },
	offset: { number },
	color: { number },
	material: string?,
	rot: { number }?,
	transparency: number?
): Part
	return {
		at = at,
		shape = shape,
		size = size,
		offset = offset,
		color = color,
		material = material,
		rot = rot,
		transparency = transparency,
	}
end

local function join(...: { Part }): { Part }
	local all: { Part } = {}
	for _, list in { ... } do
		for _, item in list do
			table.insert(all, item)
		end
	end
	return all
end

-- Mesma peça nas duas mãos/pernas.
local function both(left: string, right: string, spec: Part): { Part }
	local a = table.clone(spec)
	a.at = left
	local b = table.clone(spec)
	b.at = right
	return { a, b }
end

-- Chapéus (cabeça) ------------------------------------------------------------------

local function hatTop(color: { number }, band: { number }, material: string?): { Part }
	return {
		p("head", "VCylinder", { 1.5, 0.08, 1.5 }, { 0, 0.62, 0 }, color, material),
		p("head", "VCylinder", { 0.95, 0.8, 0.95 }, { 0, 1.02, 0 }, color, material),
		p("head", "VCylinder", { 0.98, 0.14, 0.98 }, { 0, 0.72, 0 }, band, material),
	}
end

local function hatCone(color: { number }, brim: { number }?, tip: { number }?): { Part }
	local list: { Part } = {}
	if brim ~= nil then
		table.insert(list, p("head", "VCylinder", { 1.7, 0.07, 1.7 }, { 0, 0.62, 0 }, brim))
	end
	local widths = { 1.05, 0.78, 0.52, 0.26 }
	for index, width in widths do
		table.insert(
			list,
			p(
				"head",
				"VCylinder",
				{ width, 0.3, width },
				{ 0.04 * (index - 1), 0.78 + (index - 1) * 0.28, 0.03 * (index - 1) },
				color
			)
		)
	end
	if tip ~= nil then
		table.insert(list, p("head", "Ball", { 0.24 }, { 0.16, 1.78, 0.12 }, tip))
	end
	return list
end

local function hatBeanie(color: { number }, band: { number }, pom: { number }): { Part }
	return {
		p("head", "Ellipsoid", { 1.3, 0.8, 1.3 }, { 0, 0.5, 0.02 }, color, "Fabric"),
		p("head", "VCylinder", { 1.32, 0.2, 1.32 }, { 0, 0.32, 0.02 }, band, "Fabric"),
		p("head", "Ball", { 0.32 }, { 0, 0.94, 0.02 }, pom, "Fabric"),
	}
end

local function hatCap(color: { number }, visor: { number }): { Part }
	return {
		p("head", "Ellipsoid", { 1.3, 0.66, 1.3 }, { 0, 0.5, 0.02 }, color, "Fabric"),
		p("head", "Ellipsoid", { 0.9, 0.08, 0.7 }, { 0, 0.42, -0.62 }, visor, "Fabric"),
		p("head", "Ball", { 0.14 }, { 0, 0.84, 0.02 }, visor),
	}
end

local function hatStraw(color: { number }, band: { number }): { Part }
	return {
		p("head", "VCylinder", { 2.1, 0.06, 2.1 }, { 0, 0.6, 0 }, color, "Fabric"),
		p("head", "VCylinder", { 1.1, 0.42, 1.1 }, { 0, 0.82, 0 }, color, "Fabric"),
		p("head", "VCylinder", { 1.12, 0.12, 1.12 }, { 0, 0.68, 0 }, band, "Fabric"),
	}
end

local function hatCrown(color: { number }, gem: { number }): { Part }
	local list = {
		p("head", "VCylinder", { 1.2, 0.26, 1.2 }, { 0, 0.72, 0 }, color, "Foil"),
		p("head", "Ball", { 0.18 }, { 0, 0.74, -0.6 }, gem, "Neon"),
	}
	for index = 1, 6 do
		local angle = (index - 1) / 6 * math.pi * 2
		table.insert(
			list,
			p(
				"head",
				"Wedge",
				{ 0.14, 0.36, 0.2 },
				{ math.cos(angle) * 0.52, 1.0, math.sin(angle) * 0.52 },
				color,
				"Foil",
				{ 0, -math.deg(angle), 0 }
			)
		)
	end
	return list
end

local function headband(color: { number }, y: number?): Part
	return p("head", "VCylinder", { 1.3, 0.2, 1.3 }, { 0, y or 0.3, 0 }, color, "Fabric")
end

local function hatEars(
	band: { number },
	ear: { number },
	inner: { number },
	bunny: boolean?
): { Part }
	if bunny == true then
		return {
			p("head", "Ellipsoid", { 1.28, 0.1, 0.3 }, { 0, 0.62, 0 }, band),
			p("head", "Ellipsoid", { 0.24, 0.8, 0.12 }, { -0.25, 1.05, 0 }, ear, nil, { 0, 0, 10 }),
			p("head", "Ellipsoid", { 0.24, 0.8, 0.12 }, { 0.25, 1.05, 0 }, ear, nil, { 0, 0, -10 }),
			p(
				"head",
				"Ellipsoid",
				{ 0.14, 0.56, 0.05 },
				{ -0.25, 1.02, -0.06 },
				inner,
				nil,
				{ 0, 0, 10 }
			),
			p(
				"head",
				"Ellipsoid",
				{ 0.14, 0.56, 0.05 },
				{ 0.25, 1.02, -0.06 },
				inner,
				nil,
				{ 0, 0, -10 }
			),
		}
	end
	return {
		p("head", "Ellipsoid", { 1.28, 0.1, 0.3 }, { 0, 0.62, 0 }, band),
		p("head", "Wedge", { 0.1, 0.42, 0.4 }, { -0.4, 0.84, 0 }, ear, nil, { 0, 90, 12 }),
		p("head", "Wedge", { 0.1, 0.42, 0.4 }, { 0.4, 0.84, 0 }, ear, nil, { 0, -90, -12 }),
		p("head", "Wedge", { 0.05, 0.26, 0.24 }, { -0.4, 0.8, -0.07 }, inner, nil, { 0, 90, 12 }),
		p("head", "Wedge", { 0.05, 0.26, 0.24 }, { 0.4, 0.8, -0.07 }, inner, nil, { 0, -90, -12 }),
	}
end

local function hatHelmet(glass: { number }, ring: { number }): { Part }
	return {
		p("head", "Ball", { 1.75 }, { 0, 0.05, 0 }, glass, "Glass", nil, 0.75),
		p("head", "VCylinder", { 1.5, 0.22, 1.5 }, { 0, -0.66, 0 }, ring),
		p("head", "Ball", { 0.14 }, { 0.6, -0.5, -0.5 }, RED, "Neon"),
	}
end

local function hatPhones(band: { number }, cup: { number }, glow: { number }): { Part }
	return {
		p("head", "Ellipsoid", { 1.5, 0.1, 0.3 }, { 0, 0.66, 0 }, band),
		p("head", "ZCylinder", { 0.46, 0.46, 0.2 }, { -0.7, 0.05, 0 }, cup, nil, { 0, 90, 0 }),
		p("head", "ZCylinder", { 0.46, 0.46, 0.2 }, { 0.7, 0.05, 0 }, cup, nil, { 0, 90, 0 }),
		p("head", "ZCylinder", { 0.32, 0.32, 0.06 }, { -0.8, 0.05, 0 }, glow, "Neon", { 0, 90, 0 }),
		p("head", "ZCylinder", { 0.32, 0.32, 0.06 }, { 0.8, 0.05, 0 }, glow, "Neon", { 0, 90, 0 }),
	}
end

-- Óculos (frente da cabeça) ------------------------------------------------------------

local function specs(
	frame: { number },
	lens: { number },
	shape: string,
	material: string?
): { Part }
	local list: { Part } = {}
	for _, side in { -1, 1 } do
		local x = side * 0.24
		if shape == "round" then
			table.insert(
				list,
				p("head", "ZCylinder", { 0.34, 0.34, 0.05 }, { x, 0.12, -0.64 }, frame)
			)
			table.insert(
				list,
				p(
					"head",
					"ZCylinder",
					{ 0.27, 0.27, 0.04 },
					{ x, 0.12, -0.67 },
					lens,
					material or "Glass",
					nil,
					0.2
				)
			)
		elseif shape == "heart" then
			table.insert(
				list,
				p("head", "Ball", { 0.2 }, { x - 0.06, 0.15, -0.65 }, lens, material)
			)
			table.insert(
				list,
				p("head", "Ball", { 0.2 }, { x + 0.06, 0.15, -0.65 }, lens, material)
			)
			table.insert(
				list,
				p(
					"head",
					"Block",
					{ 0.2, 0.2, 0.05 },
					{ x, 0.08, -0.65 },
					lens,
					material,
					{ 0, 0, 45 }
				)
			)
		elseif shape == "star" then
			table.insert(
				list,
				p(
					"head",
					"Block",
					{ 0.26, 0.26, 0.04 },
					{ x, 0.12, -0.66 },
					lens,
					material or "Neon",
					{ 0, 0, 45 }
				)
			)
			table.insert(
				list,
				p(
					"head",
					"Block",
					{ 0.26, 0.26, 0.04 },
					{ x, 0.12, -0.66 },
					lens,
					material or "Neon"
				)
			)
		else
			table.insert(list, p("head", "Block", { 0.38, 0.24, 0.05 }, { x, 0.12, -0.64 }, frame))
			table.insert(
				list,
				p(
					"head",
					"Block",
					{ 0.3, 0.17, 0.04 },
					{ x, 0.12, -0.67 },
					lens,
					material or "Glass",
					nil,
					0.15
				)
			)
		end
	end
	table.insert(list, p("head", "Block", { 0.16, 0.04, 0.04 }, { 0, 0.14, -0.66 }, frame))
	table.insert(list, p("head", "Block", { 0.04, 0.04, 0.6 }, { -0.44, 0.14, -0.36 }, frame))
	table.insert(list, p("head", "Block", { 0.04, 0.04, 0.6 }, { 0.44, 0.14, -0.36 }, frame))
	return list
end

local function goggleSet(strap: { number }, frame: { number }, lens: { number }): { Part }
	return {
		p("head", "VCylinder", { 1.28, 0.14, 1.28 }, { 0, 0.16, 0 }, strap, "Fabric"),
		p("head", "ZCylinder", { 0.4, 0.4, 0.14 }, { -0.24, 0.16, -0.62 }, frame),
		p("head", "ZCylinder", { 0.4, 0.4, 0.14 }, { 0.24, 0.16, -0.62 }, frame),
		p(
			"head",
			"ZCylinder",
			{ 0.32, 0.32, 0.04 },
			{ -0.24, 0.16, -0.7 },
			lens,
			"Glass",
			nil,
			0.25
		),
		p(
			"head",
			"ZCylinder",
			{ 0.32, 0.32, 0.04 },
			{ 0.24, 0.16, -0.7 },
			lens,
			"Glass",
			nil,
			0.25
		),
	}
end

local function visor(color: { number }, strap: { number }): { Part }
	return {
		p("head", "Ellipsoid", { 1.1, 0.26, 0.2 }, { 0, 0.14, -0.6 }, color, "Neon", nil, 0.1),
		p("head", "VCylinder", { 1.26, 0.08, 1.26 }, { 0, 0.14, 0 }, strap),
	}
end

-- Roupa (tronco) -------------------------------------------------------------------------

local function coat(color: { number }, trim: { number }, emblem: { number }): { Part }
	return {
		p("torso", "Block", { 1.08, 1.04, 1.14 }, { 0, 0, 0 }, color, "Fabric"),
		p("torso", "Block", { 1.06, 0.42, 1.12 }, { 0, -0.7, 0 }, color, "Fabric"),
		p(
			"torso",
			"Wedge",
			{ 0.04, 0.3, 0.26 },
			{ -0.16, 0.38, -0.58 },
			trim,
			"Fabric",
			{ 0, 90, 180 }
		),
		p(
			"torso",
			"Wedge",
			{ 0.04, 0.3, 0.26 },
			{ 0.16, 0.38, -0.58 },
			trim,
			"Fabric",
			{ 0, -90, 180 }
		),
		p("torso", "Block", { 0.22, 0.16, 0.04 }, { 0.27, -0.18, -0.59 }, trim, "Fabric"),
		p("torso", "Ellipsoid", { 0.14, 0.18, 0.04 }, { -0.27, 0.24, -0.59 }, emblem, "Neon"),
		p("torso", "Block", { 0.03, 0.9, 0.03 }, { 0, -0.2, -0.59 }, trim, "Fabric"),
	}
end

local function jumpsuit(color: { number }, belt: { number }, accent: { number }): { Part }
	return join({
		p("torso", "Block", { 1.08, 1.04, 1.14 }, { 0, 0, 0 }, color, "Fabric"),
		p("torso", "Block", { 1.1, 0.1, 1.16 }, { 0, -0.44, 0 }, belt, "Fabric"),
		p("torso", "Block", { 0.22, 0.2, 0.04 }, { -0.25, 0.2, -0.59 }, accent, "Fabric"),
		p("torso", "Block", { 0.04, 0.8, 0.03 }, { 0.08, 0.02, -0.59 }, accent),
	}, both("lleg", "rleg", p("lleg", "Block", { 1.1, 1.04, 1.1 }, { 0, 0, 0 }, color, "Fabric")))
end

-- Mochila (costas) --------------------------------------------------------------------------

local function captureBag(color: { number }, glass: { number }, glow: { number }): { Part }
	return {
		p("torso", "Block", { 0.66, 0.78, 0.5 }, { 0, 0.04, 0.76 }, color, "Metal"),
		p(
			"torso",
			"VCylinder",
			{ 0.22, 0.6, 0.3 },
			{ -0.2, 0.04, 1.02 },
			glass,
			"Glass",
			nil,
			0.45
		),
		p("torso", "VCylinder", { 0.15, 0.48, 0.2 }, { -0.2, 0.02, 1.02 }, glow, "Neon"),
		p("torso", "VCylinder", { 0.22, 0.6, 0.3 }, { 0.2, 0.04, 1.02 }, glass, "Glass", nil, 0.45),
		p("torso", "VCylinder", { 0.15, 0.48, 0.2 }, { 0.2, 0.02, 1.02 }, glow, "Neon"),
		p("torso", "Block", { 0.06, 0.9, 0.06 }, { -0.3, 0.05, -0.53 }, DARK),
		p("torso", "Block", { 0.06, 0.9, 0.06 }, { 0.3, 0.05, -0.53 }, DARK),
	}
end

local function backBlock(color: { number }, flap: { number }, material: string?): { Part }
	return {
		p("torso", "Block", { 0.62, 0.72, 0.5 }, { 0, 0, 0.76 }, color, material or "Fabric"),
		p("torso", "Block", { 0.64, 0.22, 0.52 }, { 0, 0.26, 0.76 }, flap, material or "Fabric"),
		p("torso", "Block", { 0.06, 0.9, 0.06 }, { -0.3, 0.05, -0.53 }, flap),
		p("torso", "Block", { 0.06, 0.9, 0.06 }, { 0.3, 0.05, -0.53 }, flap),
	}
end

local function backCape(color: { number }, trim: { number }, material: string?): { Part }
	return {
		p(
			"torso",
			"Block",
			{ 0.96, 1.5, 0.06 },
			{ 0, -0.3, 0.6 },
			color,
			material or "Fabric",
			{ -6, 0, 0 }
		),
		p(
			"torso",
			"Block",
			{ 1.0, 0.12, 0.08 },
			{ 0, -1.02, 0.68 },
			trim,
			material or "Fabric",
			{ -6, 0, 0 }
		),
		p("torso", "Ellipsoid", { 0.16, 0.14, 0.1 }, { -0.4, 0.42, -0.5 }, GOLD, "Foil"),
		p("torso", "Ellipsoid", { 0.16, 0.14, 0.1 }, { 0.4, 0.42, -0.5 }, GOLD, "Foil"),
	}
end

-- Luvas ------------------------------------------------------------------------------------

local function gloves(color: { number }, cuff: { number }, material: string?): { Part }
	return join(
		both(
			"lhand",
			"rhand",
			p("lhand", "Block", { 1.2, 1.15, 1.2 }, { 0, 0, 0 }, color, material or "Fabric")
		),
		both(
			"lhand",
			"rhand",
			p("lhand", "Block", { 1.3, 0.3, 1.3 }, { 0, 0.5, 0 }, cuff, material or "Fabric")
		)
	)
end

-- Pistola -----------------------------------------------------------------------------------

local function skin(
	metal: { number },
	dark: { number },
	accent: { number },
	glow: { number },
	decor: { Part }?,
	metalMaterial: string?
): any
	return {
		metal = metal,
		dark = dark,
		accent = accent,
		glow = glow,
		metalMaterial = metalMaterial or "Metal",
		decor = decor or {},
	}
end

-- Peça decorativa da pistola (studs relativos ao Handle).
local function d(
	shape: string,
	size: { number },
	offset: { number },
	color: { number },
	material: string?,
	rot: { number }?
): Part
	return {
		shape = shape,
		size = size,
		offset = offset,
		color = color,
		material = material,
		rot = rot,
	}
end

-- Catálogo ------------------------------------------------------------------------------------

local items: { any } = {}

local function add(
	theme: string,
	id: string,
	pt: string,
	en: string,
	slot: string,
	rarity: string,
	build: any
)
	local def: any = {
		id = id,
		displayName = pt,
		nameEn = en,
		theme = theme,
		slot = slot,
		rarityId = rarity,
		kind = "traje",
		parts = {},
	}
	if slot == "pistola" then
		def.skin = build
	else
		def.parts = build
	end
	table.insert(items, def)
end

-- Laboratório (conjunto base do cientista).
add(
	"laboratorio",
	"jaleco_classico",
	"Jaleco Clássico",
	"Classic Lab Coat",
	"roupa",
	"Comum",
	coat(WHITE, { 220, 225, 235 }, SLIME)
)
add(
	"laboratorio",
	"macacao_lab",
	"Macacão do Laboratório",
	"Lab Jumpsuit",
	"roupa",
	"Incomum",
	jumpsuit({ 255, 170, 60 }, DARK, WHITE)
)
add(
	"laboratorio",
	"mochila_captura",
	"Mochila de Captura",
	"Capture Backpack",
	"mochila",
	"Raro",
	captureBag(GUNMETAL, { 220, 245, 255 }, SLIME)
)
add(
	"laboratorio",
	"luvas_lab",
	"Luvas de Laboratório",
	"Lab Gloves",
	"luvas",
	"Comum",
	gloves({ 120, 200, 255 }, WHITE, "SmoothPlastic")
)
add(
	"laboratorio",
	"oculos_lab",
	"Óculos de Proteção",
	"Safety Goggles",
	"oculos",
	"Comum",
	goggleSet({ 60, 60, 70 }, { 230, 230, 235 }, { 170, 240, 255 })
)
add(
	"laboratorio",
	"touca_lab",
	"Touca de Cientista",
	"Scientist Cap",
	"chapeu",
	"Incomum",
	hatBeanie(WHITE, { 110, 255, 150 }, { 110, 255, 150 })
)
add(
	"laboratorio",
	"skin_cromada",
	"Pistola Cromada",
	"Chrome Blaster",
	"pistola",
	"Raro",
	skin(SILVER, { 90, 95, 110 }, { 120, 200, 255 }, CYAN, nil, "Foil")
)

-- Fofos.
add(
	"fofos",
	"tiara_gatinho",
	"Tiara de Gatinho",
	"Kitty Headband",
	"chapeu",
	"Comum",
	hatEars(PINK, WHITE, PINK)
)
add(
	"fofos",
	"oculos_coracao_traje",
	"Óculos de Coração",
	"Heart Glasses",
	"oculos",
	"Incomum",
	specs(HOTPINK, PINK, "heart")
)
add(
	"fofos",
	"mochila_ursinho",
	"Mochila de Ursinho",
	"Teddy Backpack",
	"mochila",
	"Raro",
	join(backBlock({ 200, 150, 110 }, { 170, 120, 85 }), {
		p("torso", "Ball", { 0.24 }, { -0.25, 0.42, 0.76 }, { 200, 150, 110 }),
		p("torso", "Ball", { 0.24 }, { 0.25, 0.42, 0.76 }, { 200, 150, 110 }),
	})
)
add(
	"fofos",
	"skin_fofa",
	"Pistola Fofinha",
	"Cutie Blaster",
	"pistola",
	"Epico",
	skin(PASTEL_PINK, LILAC, HOTPINK, PINK, {
		d("Ball", { 0.24 }, { -0.08, 0.78, 0.2 }, HOTPINK),
		d("Ball", { 0.24 }, { 0.08, 0.78, 0.2 }, HOTPINK),
		d("Block", { 0.24, 0.24, 0.18 }, { 0, 0.7, 0.2 }, HOTPINK, nil, { 0, 0, 45 }),
	}, "SmoothPlastic")
)

-- Espaço.
add(
	"espaco",
	"capacete_espacial",
	"Capacete Espacial",
	"Space Helmet",
	"chapeu",
	"Epico",
	hatHelmet({ 200, 230, 255 }, WHITE)
)
add("espaco", "jetpack_traje", "Mochila a Jato", "Jetpack", "mochila", "Lendario", {
	p("torso", "VCylinder", { 0.3, 0.8, 0.4 }, { -0.18, 0.02, 0.8 }, SILVER, "Metal"),
	p("torso", "VCylinder", { 0.3, 0.8, 0.4 }, { 0.18, 0.02, 0.8 }, SILVER, "Metal"),
	p("torso", "Ellipsoid", { 0.2, 0.36, 0.3 }, { -0.18, -0.56, 0.8 }, ORANGE, "Neon"),
	p("torso", "Ellipsoid", { 0.2, 0.36, 0.3 }, { 0.18, -0.56, 0.8 }, ORANGE, "Neon"),
	p("torso", "Block", { 0.06, 0.9, 0.06 }, { -0.3, 0.05, -0.53 }, DARK),
	p("torso", "Block", { 0.06, 0.9, 0.06 }, { 0.3, 0.05, -0.53 }, DARK),
})
add(
	"espaco",
	"macacao_espacial",
	"Traje Espacial",
	"Space Suit",
	"roupa",
	"Raro",
	jumpsuit(WHITE, { 90, 100, 120 }, { 255, 120, 60 })
)
add(
	"espaco",
	"luvas_espaciais",
	"Luvas Espaciais",
	"Space Gloves",
	"luvas",
	"Incomum",
	gloves(WHITE, { 255, 120, 60 })
)
add(
	"espaco",
	"oculos_estelares",
	"Óculos Estelares",
	"Star Visor",
	"oculos",
	"Raro",
	visor({ 255, 190, 70 }, WHITE)
)
add(
	"espaco",
	"skin_cosmica",
	"Pistola Cósmica",
	"Cosmic Blaster",
	"pistola",
	"Mitico",
	skin({ 60, 40, 120 }, { 30, 20, 60 }, { 190, 120, 255 }, { 140, 230, 255 }, {
		d(
			"Ellipsoid",
			{ 1.3, 0.05, 1.3 },
			{ 0, 0.46, 0.2 },
			{ 190, 120, 255 },
			"Neon",
			{ 15, 0, 10 }
		),
		d("Ball", { 0.12 }, { 0.3, 0.75, 0.4 }, WHITE, "Neon"),
	}, "Glass")
)

-- Comida.
add("comida", "chapeu_chef", "Chapéu de Chef", "Chef Hat", "chapeu", "Comum", {
	p("head", "VCylinder", { 1.2, 0.3, 1.2 }, { 0, 0.7, 0 }, WHITE, "Fabric"),
	p("head", "Ball", { 0.7 }, { -0.25, 1.05, 0 }, WHITE, "Fabric"),
	p("head", "Ball", { 0.7 }, { 0.25, 1.05, 0 }, WHITE, "Fabric"),
	p("head", "Ball", { 0.72 }, { 0, 1.15, 0.1 }, WHITE, "Fabric"),
})
add("comida", "mochila_donut", "Mochila Donut", "Donut Backpack", "mochila", "Incomum", {
	p("torso", "ZCylinder", { 0.7, 1.0, 0.3 }, { 0, 0.05, 0.7 }, { 220, 170, 110 }),
	p("torso", "ZCylinder", { 0.62, 0.9, 0.1 }, { 0, 0.05, 0.86 }, PINK),
	p("torso", "ZCylinder", { 0.22, 0.32, 0.12 }, { 0, 0.05, 0.9 }, { 200, 150, 95 }),
	p("torso", "Block", { 0.06, 0.9, 0.06 }, { -0.3, 0.05, -0.53 }, DARK),
	p("torso", "Block", { 0.06, 0.9, 0.06 }, { 0.3, 0.05, -0.53 }, DARK),
})
add("comida", "avental_chef", "Avental de Confeiteiro", "Baker Apron", "roupa", "Raro", {
	p("torso", "Block", { 0.8, 1.0, 0.06 }, { 0, -0.05, -0.54 }, PASTEL_PINK, "Fabric"),
	p("torso", "Block", { 0.76, 0.5, 0.06 }, { 0, -0.75, -0.54 }, PASTEL_PINK, "Fabric"),
	p("torso", "Block", { 1.1, 0.08, 1.12 }, { 0, -0.3, 0 }, WHITE, "Fabric"),
	p("torso", "Block", { 0.3, 0.2, 0.04 }, { 0, -0.6, -0.58 }, WHITE, "Fabric"),
})
add(
	"comida",
	"skin_sorvete",
	"Pistola Sorvete",
	"Ice Cream Blaster",
	"pistola",
	"Epico",
	skin(PASTEL_PINK, { 120, 80, 50 }, { 230, 180, 110 }, PASTEL_YELLOW, {
		d("Ball", { 0.42 }, { 0, 0.8, 0.2 }, { 255, 230, 240 }),
		d("Ball", { 0.12 }, { 0.02, 1.02, 0.2 }, RED),
	}, "SmoothPlastic")
)

-- Fantasia.
add(
	"fantasia",
	"coroa_traje",
	"Coroa de Rei",
	"King Crown",
	"chapeu",
	"Lendario",
	hatCrown(GOLD, { 80, 120, 255 })
)
add(
	"fantasia",
	"armadura_traje",
	"Armadura Brilhante",
	"Shiny Armor",
	"roupa",
	"Epico",
	jumpsuit(SILVER, GOLD, { 80, 120, 255 })
)
add("fantasia", "capa_traje", "Capa Real", "Royal Cape", "mochila", "Raro", backCape(PURPLE, WHITE))
add(
	"fantasia",
	"skin_encantada",
	"Pistola Encantada",
	"Enchanted Blaster",
	"pistola",
	"Lendario",
	skin(
		LILAC,
		PURPLE,
		GOLD,
		{ 255, 150, 255 },
		{ d("Ball", { 0.2 }, { 0, 0.82, 0.2 }, { 255, 150, 255 }, "Neon") },
		"SmoothPlastic"
	)
)

-- Pirata.
add("pirata", "tricornio", "Tricórnio", "Tricorn Hat", "chapeu", "Raro", {
	p("head", "VCylinder", { 1.6, 0.08, 1.6 }, { 0, 0.62, 0 }, BLACK),
	p("head", "Ellipsoid", { 1.1, 0.6, 1.1 }, { 0, 0.78, 0 }, BLACK),
	p("head", "Block", { 1.5, 0.06, 0.06 }, { 0, 0.68, -0.72 }, GOLD, "Foil"),
	p("head", "Ball", { 0.2 }, { 0, 0.9, -0.58 }, WHITE),
})
add("pirata", "tapa_olho_traje", "Tapa-olho", "Eye Patch", "oculos", "Comum", {
	p("head", "ZCylinder", { 0.3, 0.3, 0.05 }, { 0.24, 0.14, -0.64 }, BLACK),
	p("head", "Block", { 1.3, 0.04, 0.04 }, { 0, 0.24, -0.5 }, BLACK, nil, { 0, 0, -18 }),
})
add(
	"pirata",
	"macacao_marujo",
	"Macacão de Marujo",
	"Sailor Overalls",
	"roupa",
	"Incomum",
	jumpsuit(NAVY, WHITE, RED)
)
add(
	"pirata",
	"casaco_pirata",
	"Casaco de Capitão",
	"Captain Coat",
	"roupa",
	"Epico",
	coat({ 130, 30, 40 }, GOLD, GOLD)
)
add(
	"pirata",
	"skin_pirata",
	"Pistola do Capitão",
	"Captain's Blaster",
	"pistola",
	"Raro",
	skin({ 200, 160, 70 }, BROWN, { 120, 75, 45 }, { 120, 200, 255 }, nil, "Foil")
)

-- Ninja.
add("ninja", "faixa_ninja_traje", "Faixa Ninja", "Ninja Headband", "chapeu", "Comum", {
	headband({ 40, 40, 60 }, 0.35),
	p("head", "ZCylinder", { 0.22, 0.22, 0.04 }, { 0, 0.35, -0.66 }, SILVER, "Metal"),
	p(
		"head",
		"Block",
		{ 0.1, 0.5, 0.04 },
		{ 0.1, 0.1, 0.68 },
		{ 40, 40, 60 },
		"Fabric",
		{ 15, 0, 15 }
	),
})
add("ninja", "mascara_ninja_traje", "Máscara Ninja", "Ninja Mask", "oculos", "Incomum", {
	p("head", "VCylinder", { 1.28, 0.42, 1.28 }, { 0, -0.24, 0 }, { 40, 40, 60 }, "Fabric"),
})
add(
	"ninja",
	"roupa_ninja",
	"Roupa Ninja",
	"Ninja Outfit",
	"roupa",
	"Raro",
	jumpsuit({ 45, 45, 65 }, RED, { 70, 70, 95 })
)
add(
	"ninja",
	"skin_sombra",
	"Pistola das Sombras",
	"Shadow Blaster",
	"pistola",
	"Lendario",
	skin({ 50, 50, 70 }, { 20, 20, 30 }, RED, { 255, 60, 80 }, nil, "SmoothPlastic")
)

-- Música.
add(
	"musica",
	"fones_traje",
	"Fones de DJ",
	"DJ Headphones",
	"chapeu",
	"Incomum",
	hatPhones(BLACK, BLACK, HOTPINK)
)
add(
	"musica",
	"oculos_rock_traje",
	"Óculos de Rock",
	"Rock Shades",
	"oculos",
	"Raro",
	specs(BLACK, { 255, 60, 90 }, "square", "Neon")
)
add("musica", "mochila_violao", "Violão nas Costas", "Back Guitar", "mochila", "Epico", {
	p(
		"torso",
		"Ellipsoid",
		{ 0.5, 0.6, 0.2 },
		{ 0.1, -0.15, 0.66 },
		{ 210, 140, 70 },
		"Wood",
		{ 0, 0, -30 }
	),
	p(
		"torso",
		"Ellipsoid",
		{ 0.4, 0.44, 0.2 },
		{ -0.08, 0.15, 0.66 },
		{ 210, 140, 70 },
		"Wood",
		{ 0, 0, -30 }
	),
	p("torso", "Block", { 0.07, 0.9, 0.08 }, { -0.3, 0.6, 0.66 }, BROWN, "Wood", { 0, 0, -30 }),
})
add(
	"musica",
	"skin_rock",
	"Pistola Rock",
	"Rock Blaster",
	"pistola",
	"Raro",
	skin(BLACK, { 60, 60, 70 }, HOTPINK, CYAN, nil, "SmoothPlastic")
)

-- Neon.
add(
	"neon",
	"visor_neon_traje",
	"Visor Neon",
	"Neon Visor",
	"oculos",
	"Raro",
	visor(CYAN, { 40, 40, 60 })
)
add(
	"neon",
	"jaqueta_neon",
	"Jaqueta Neon",
	"Neon Jacket",
	"roupa",
	"Epico",
	coat({ 30, 30, 50 }, MAGENTA, CYAN)
)
add(
	"neon",
	"luvas_neon",
	"Luvas Neon",
	"Neon Gloves",
	"luvas",
	"Incomum",
	gloves({ 30, 30, 50 }, CYAN, "Neon")
)
add(
	"neon",
	"mochila_captura_neon",
	"Mochila de Captura Neon",
	"Neon Capture Pack",
	"mochila",
	"Epico",
	captureBag(DARK, { 200, 240, 255 }, MAGENTA)
)
add(
	"neon",
	"skin_neon",
	"Pistola Neon",
	"Neon Blaster",
	"pistola",
	"Lendario",
	skin({ 30, 30, 50 }, { 20, 20, 30 }, MAGENTA, CYAN, {
		d("Block", { 0.06, 0.06, 1.4 }, { 0.27, 0, 0 }, CYAN, "Neon"),
		d("Block", { 0.06, 0.06, 1.4 }, { -0.27, 0, 0 }, MAGENTA, "Neon"),
	}, "SmoothPlastic")
)

-- Natureza.
add(
	"natureza",
	"coroa_flores_traje",
	"Coroa de Flores",
	"Flower Crown",
	"chapeu",
	"Incomum",
	(function(): { Part }
		local list = { p("head", "VCylinder", { 1.28, 0.1, 1.28 }, { 0, 0.55, 0 }, GREEN, "Grass") }
		for index = 1, 8 do
			local angle = (index - 1) / 8 * math.pi * 2
			local color = if index % 2 == 0 then PINK else YELLOW
			table.insert(
				list,
				p(
					"head",
					"Ball",
					{ 0.22 },
					{ math.cos(angle) * 0.62, 0.6, math.sin(angle) * 0.62 },
					color
				)
			)
		end
		return list
	end)()
)
add(
	"natureza",
	"mochila_folhas",
	"Mochila de Folhas",
	"Leaf Backpack",
	"mochila",
	"Raro",
	join(backBlock({ 110, 170, 90 }, { 80, 140, 60 }, "Grass"), {
		p("torso", "Ellipsoid", { 0.4, 0.5, 0.06 }, { 0.2, 0.3, 1.02 }, LEAF, nil, { 0, 0, -30 }),
	})
)
add(
	"natureza",
	"luvas_jardim",
	"Luvas de Jardineiro",
	"Garden Gloves",
	"luvas",
	"Comum",
	gloves(LEAF, { 240, 200, 80 })
)
add(
	"natureza",
	"skin_vinha",
	"Pistola de Vinha",
	"Vine Blaster",
	"pistola",
	"Epico",
	skin(
		{ 120, 90, 60 },
		{ 80, 60, 40 },
		LEAF,
		{ 255, 150, 200 },
		{ d("Ellipsoid", { 0.3, 0.06, 0.18 }, { 0.1, 0.74, 0.1 }, LEAF, nil, { 0, 0, 20 }) },
		"Wood"
	)
)

-- Praia.
add(
	"praia",
	"chapeu_praia_traje",
	"Chapéu de Praia",
	"Beach Hat",
	"chapeu",
	"Comum",
	hatStraw({ 255, 230, 160 }, { 70, 180, 255 })
)
add(
	"praia",
	"oculos_sol_traje",
	"Óculos de Sol",
	"Sunglasses",
	"oculos",
	"Comum",
	specs(BLACK, { 20, 20, 30 }, "square", "SmoothPlastic")
)
add("praia", "mochila_prancha", "Prancha nas Costas", "Back Surfboard", "mochila", "Raro", {
	p(
		"torso",
		"Ellipsoid",
		{ 0.4, 1.9, 0.08 },
		{ 0, 0.2, 0.62 },
		{ 80, 200, 255 },
		nil,
		{ 0, 0, 15 }
	),
	p("torso", "Ellipsoid", { 0.08, 1.8, 0.09 }, { 0, 0.2, 0.62 }, WHITE, nil, { 0, 0, 15 }),
})
add(
	"praia",
	"skin_surfe",
	"Pistola Surfe",
	"Surf Blaster",
	"pistola",
	"Raro",
	skin({ 80, 200, 255 }, WHITE, YELLOW, { 120, 255, 230 }, nil, "SmoothPlastic")
)

-- Esportes.
add(
	"esportes",
	"bone_traje",
	"Boné Esportivo",
	"Sports Cap",
	"chapeu",
	"Comum",
	hatCap(BLUE, WHITE)
)
add(
	"esportes",
	"luvas_esporte",
	"Luvas Esportivas",
	"Sports Gloves",
	"luvas",
	"Incomum",
	gloves(YELLOW, GREEN)
)
add(
	"esportes",
	"uniforme_traje",
	"Uniforme Esportivo",
	"Sports Uniform",
	"roupa",
	"Raro",
	jumpsuit({ 255, 220, 60 }, GREEN, WHITE)
)
add(
	"esportes",
	"skin_esportiva",
	"Pistola Esportiva",
	"Sports Blaster",
	"pistola",
	"Epico",
	skin(WHITE, GREEN, YELLOW, { 120, 255, 120 }, {
		d("Ball", { 0.36 }, { 0, 0.8, 0.2 }, WHITE),
		d("Ball", { 0.12 }, { 0, 0.85, 0.04 }, BLACK),
	}, "SmoothPlastic")
)

-- Festa.
add(
	"aniversario",
	"chapeu_festa_traje",
	"Chapéu de Festa",
	"Party Hat",
	"chapeu",
	"Comum",
	hatCone(HOTPINK, nil, YELLOW)
)
add(
	"aniversario",
	"oculos_festa_traje",
	"Óculos de Festa",
	"Party Glasses",
	"oculos",
	"Incomum",
	specs(YELLOW, CYAN, "star")
)
add("aniversario", "mochila_presente", "Mochila Presente", "Gift Backpack", "mochila", "Raro", {
	p("torso", "Block", { 0.66, 0.7, 0.6 }, { 0, 0, 0.8 }, PASTEL_BLUE),
	p("torso", "Block", { 0.1, 0.72, 0.62 }, { 0, 0, 0.8 }, HOTPINK),
	p("torso", "Block", { 0.68, 0.12, 0.62 }, { 0, 0, 0.8 }, HOTPINK),
	p("torso", "Ellipsoid", { 0.3, 0.16, 0.2 }, { -0.12, 0.42, 0.8 }, HOTPINK, nil, { 0, 0, 20 }),
	p("torso", "Ellipsoid", { 0.3, 0.16, 0.2 }, { 0.12, 0.42, 0.8 }, HOTPINK, nil, { 0, 0, -20 }),
})
add(
	"aniversario",
	"skin_confete",
	"Pistola de Confete",
	"Confetti Blaster",
	"pistola",
	"Epico",
	skin(PASTEL_BLUE, HOTPINK, YELLOW, MAGENTA, {
		d("Block", { 0.08, 0.08, 0.02 }, { 0.1, 0.72, 0 }, YELLOW, "Neon", { 0, 30, 20 }),
		d("Block", { 0.08, 0.08, 0.02 }, { -0.1, 0.7, 0.3 }, CYAN, "Neon", { 0, -30, 40 }),
		d("Block", { 0.08, 0.08, 0.02 }, { 0, 0.74, 0.5 }, MAGENTA, "Neon", { 0, 60, 10 }),
	}, "SmoothPlastic")
)

-- Natal (sazonal).
add(
	"natal",
	"gorro_natal_traje",
	"Gorro de Natal",
	"Santa Hat",
	"chapeu",
	"Comum",
	join(hatCone(RED, nil, WHITE), {
		p("head", "VCylinder", { 1.28, 0.2, 1.28 }, { 0, 0.62, 0 }, WHITE, "Fabric"),
	})
)
add(
	"natal",
	"sueter_natal_traje",
	"Suéter de Natal",
	"Holiday Sweater",
	"roupa",
	"Raro",
	join(jumpsuit(GREEN, WHITE, RED), {
		p("torso", "Block", { 1.1, 0.12, 1.16 }, { 0, 0.2, 0 }, WHITE, "Fabric"),
	})
)
add(
	"natal",
	"luvas_natal",
	"Luvas Vermelhas",
	"Red Mittens",
	"luvas",
	"Incomum",
	gloves(RED, WHITE)
)
add(
	"natal",
	"mochila_captura_natal",
	"Saco de Captura do Noel",
	"Santa's Capture Sack",
	"mochila",
	"Epico",
	{
		p("torso", "Ellipsoid", { 0.9, 1.0, 0.7 }, { 0, 0.05, 0.85 }, RED, "Fabric"),
		p("torso", "VCylinder", { 0.36, 0.14, 0.3 }, { 0, 0.6, 0.85 }, GOLD, "Foil"),
		p("torso", "Ball", { 0.3 }, { 0, 0.74, 0.85 }, WHITE, "Fabric"),
		p("torso", "Ball", { 0.16 }, { -0.2, 0.1, 1.2 }, SLIME, "Neon"),
		p("torso", "Block", { 0.06, 0.9, 0.06 }, { -0.3, 0.05, -0.53 }, WHITE),
		p("torso", "Block", { 0.06, 0.9, 0.06 }, { 0.3, 0.05, -0.53 }, WHITE),
	}
)
add(
	"natal",
	"skin_bengala",
	"Pistola Bengala",
	"Candy Cane Blaster",
	"pistola",
	"Lendario",
	skin(WHITE, RED, RED, { 120, 255, 150 }, {
		d("Ball", { 0.2 }, { 0, 0.78, 0.2 }, GOLD, "Neon"),
		d("Wedge", { 0.06, 0.24, 0.24 }, { 0, 0.92, 0.2 }, GOLD, "Neon", { 0, 90, 0 }),
	}, "SmoothPlastic")
)

-- Ano Novo (sazonal).
add(
	"ano_novo",
	"cartola_dourada_traje",
	"Cartola Dourada",
	"Golden Top Hat",
	"chapeu",
	"Raro",
	hatTop({ 30, 30, 40 }, GOLD)
)
add(
	"ano_novo",
	"oculos_estrela_traje",
	"Óculos de Estrela",
	"Star Glasses",
	"oculos",
	"Incomum",
	specs(GOLD, GOLD, "star", "Foil")
)
add(
	"ano_novo",
	"jaleco_lantejoula",
	"Jaleco de Lantejoulas",
	"Sequin Coat",
	"roupa",
	"Epico",
	coat({ 230, 190, 80 }, SILVER, WHITE)
)
add(
	"ano_novo",
	"skin_dourada",
	"Pistola Dourada",
	"Golden Blaster",
	"pistola",
	"Mitico",
	skin(GOLD, { 200, 150, 40 }, WHITE, YELLOW, {
		d("Ball", { 0.12 }, { 0.3, 0.6, 0.4 }, WHITE, "Neon"),
		d("Ball", { 0.1 }, { -0.3, 0.3, -0.2 }, WHITE, "Neon"),
	}, "Foil")
)

-- Halloween (sazonal).
add(
	"halloween",
	"chapeu_bruxa_traje",
	"Chapéu de Bruxa",
	"Witch Hat",
	"chapeu",
	"Incomum",
	join(
		hatCone({ 50, 30, 70 }, { 50, 30, 70 }, nil),
		{ p("head", "VCylinder", { 1.08, 0.1, 1.08 }, { 0, 0.72, 0 }, { 140, 80, 210 }) }
	)
)
add("halloween", "mochila_abobora", "Mochila Abóbora", "Pumpkin Backpack", "mochila", "Raro", {
	p("torso", "Ellipsoid", { 0.8, 0.75, 0.6 }, { 0, 0, 0.8 }, ORANGE),
	p("torso", "VCylinder", { 0.08, 0.2, 0.1 }, { 0, 0.44, 0.8 }, GREEN),
	p("torso", "Wedge", { 0.02, 0.12, 0.12 }, { -0.14, 0.08, 1.1 }, BLACK, nil, { 0, -90, 0 }),
	p("torso", "Wedge", { 0.02, 0.12, 0.12 }, { 0.14, 0.08, 1.1 }, BLACK, nil, { 0, -90, 0 }),
	p("torso", "Block", { 0.06, 0.9, 0.06 }, { -0.3, 0.05, -0.53 }, DARK),
	p("torso", "Block", { 0.06, 0.9, 0.06 }, { 0.3, 0.05, -0.53 }, DARK),
})
add(
	"halloween",
	"luvas_esqueleto",
	"Luvas de Esqueleto",
	"Skeleton Gloves",
	"luvas",
	"Incomum",
	gloves(BLACK, WHITE)
)
add(
	"halloween",
	"skin_abobora",
	"Pistola Abóbora",
	"Pumpkin Blaster",
	"pistola",
	"Lendario",
	skin({ 50, 30, 70 }, BLACK, ORANGE, { 180, 255, 80 }, {
		d("Ellipsoid", { 0.5, 0.38, 0.5 }, { 0, 0.82, 0.2 }, ORANGE),
		d("VCylinder", { 0.06, 0.12, 0.06 }, { 0, 1.04, 0.2 }, GREEN),
	}, "SmoothPlastic")
)

-- Namorados (sazonal).
add(
	"namorados",
	"oculos_amor",
	"Óculos do Amor",
	"Love Glasses",
	"oculos",
	"Comum",
	specs(RED, HOTPINK, "heart")
)
add("namorados", "mochila_coracao", "Mochila Coração", "Heart Backpack", "mochila", "Raro", {
	p("torso", "Ball", { 0.4 }, { -0.12, 0.12, 0.8 }, RED),
	p("torso", "Ball", { 0.4 }, { 0.12, 0.12, 0.8 }, RED),
	p("torso", "Block", { 0.36, 0.4, 0.4 }, { 0, -0.08, 0.8 }, RED, nil, { 0, 0, 45 }),
	p("torso", "Block", { 0.06, 0.9, 0.06 }, { -0.3, 0.05, -0.53 }, DARK),
	p("torso", "Block", { 0.06, 0.9, 0.06 }, { 0.3, 0.05, -0.53 }, DARK),
})
add(
	"namorados",
	"jaleco_rosa",
	"Jaleco Rosa",
	"Pink Lab Coat",
	"roupa",
	"Incomum",
	coat(PASTEL_PINK, HOTPINK, RED)
)
add(
	"namorados",
	"skin_cupido",
	"Pistola Cupido",
	"Cupid Blaster",
	"pistola",
	"Epico",
	skin(
		PASTEL_PINK,
		RED,
		HOTPINK,
		{ 255, 100, 140 },
		{ d("Wedge", { 0.04, 0.2, 0.5 }, { 0.3, 0.3, 0.3 }, WHITE, nil, { 0, 0, 20 }) },
		"SmoothPlastic"
	)
)

-- Páscoa (sazonal).
add(
	"pascoa",
	"orelhas_coelho_traje",
	"Orelhas de Coelho",
	"Bunny Ears",
	"chapeu",
	"Comum",
	hatEars(PASTEL_YELLOW, WHITE, PASTEL_PINK, true)
)
add("pascoa", "mochila_cesta", "Mochila Cesta", "Basket Backpack", "mochila", "Raro", {
	p("torso", "Block", { 0.66, 0.5, 0.5 }, { 0, -0.05, 0.76 }, { 200, 160, 90 }, "Fabric"),
	p("torso", "Ellipsoid", { 0.2, 0.26, 0.2 }, { -0.15, 0.28, 0.76 }, PASTEL_PINK),
	p("torso", "Ellipsoid", { 0.2, 0.26, 0.2 }, { 0.15, 0.28, 0.76 }, PASTEL_BLUE),
	p("torso", "Block", { 0.06, 0.9, 0.06 }, { -0.3, 0.05, -0.53 }, { 170, 130, 70 }),
	p("torso", "Block", { 0.06, 0.9, 0.06 }, { 0.3, 0.05, -0.53 }, { 170, 130, 70 }),
})
add(
	"pascoa",
	"luvas_pastel",
	"Luvas Pastel",
	"Pastel Gloves",
	"luvas",
	"Incomum",
	gloves(PASTEL_BLUE, PASTEL_PINK)
)
add(
	"pascoa",
	"skin_ovo",
	"Pistola Ovo Pintado",
	"Painted Egg Blaster",
	"pistola",
	"Epico",
	skin(
		PASTEL_BLUE,
		PASTEL_PINK,
		PASTEL_YELLOW,
		{ 190, 240, 190 },
		{ d("Ellipsoid", { 0.36, 0.46, 0.36 }, { 0, 0.82, 0.2 }, PASTEL_PINK) },
		"SmoothPlastic"
	)
)

-- Carnaval (sazonal).
add(
	"carnaval",
	"mascara_carnaval_traje",
	"Máscara de Carnaval",
	"Carnival Mask",
	"oculos",
	"Incomum",
	{
		p("head", "Ellipsoid", { 1.1, 0.3, 0.14 }, { 0, 0.14, -0.62 }, MAGENTA, "Foil"),
		p("head", "Ellipsoid", { 0.2, 0.14, 0.06 }, { -0.22, 0.14, -0.7 }, BLACK),
		p("head", "Ellipsoid", { 0.2, 0.14, 0.06 }, { 0.22, 0.14, -0.7 }, BLACK),
		p("head", "Wedge", { 0.06, 0.44, 0.2 }, { 0.5, 0.4, -0.5 }, YELLOW, nil, { 0, 90, -20 }),
	}
)
add("carnaval", "tiara_plumas_traje", "Tiara de Plumas", "Feather Tiara", "chapeu", "Raro", {
	headband(GOLD, 0.35),
	p("head", "Ellipsoid", { 0.18, 0.8, 0.08 }, { 0, 1.0, -0.4 }, MAGENTA),
	p("head", "Ellipsoid", { 0.18, 0.7, 0.08 }, { -0.25, 0.95, -0.35 }, CYAN, nil, { 0, 0, 20 }),
	p("head", "Ellipsoid", { 0.18, 0.7, 0.08 }, { 0.25, 0.95, -0.35 }, YELLOW, nil, { 0, 0, -20 }),
})
add(
	"carnaval",
	"macacao_carnaval",
	"Macacão de Lantejoulas",
	"Sequin Jumpsuit",
	"roupa",
	"Epico",
	jumpsuit(MAGENTA, GOLD, CYAN)
)
add(
	"carnaval",
	"skin_carnaval",
	"Pistola de Carnaval",
	"Carnival Blaster",
	"pistola",
	"Lendario",
	skin(
		MAGENTA,
		{ 80, 20, 120 },
		YELLOW,
		CYAN,
		{ d("Ellipsoid", { 0.1, 0.5, 0.06 }, { 0, 0.9, 0.3 }, CYAN, nil, { 0, 0, 15 }) },
		"Foil"
	)
)

-- Festa Junina (sazonal).
add(
	"junina",
	"chapeu_palha_traje",
	"Chapéu de Palha",
	"Straw Hat",
	"chapeu",
	"Comum",
	hatStraw({ 235, 205, 120 }, RED)
)
add(
	"junina",
	"roupa_xadrez",
	"Camisa Xadrez",
	"Plaid Shirt",
	"roupa",
	"Incomum",
	join(coat({ 230, 70, 60 }, WHITE, YELLOW), {
		p("torso", "Block", { 1.1, 0.05, 1.16 }, { 0, 0.15, 0 }, WHITE, "Fabric"),
		p("torso", "Block", { 1.1, 0.05, 1.16 }, { 0, -0.2, 0 }, WHITE, "Fabric"),
	})
)
add("junina", "mochila_balaio", "Balaio", "Woven Basket", "mochila", "Raro", {
	p("torso", "VCylinder", { 0.7, 0.6, 0.6 }, { 0, 0, 0.8 }, { 200, 160, 90 }, "Fabric"),
	p("torso", "Ellipsoid", { 0.2, 0.36, 0.2 }, { 0.1, 0.36, 0.8 }, YELLOW),
	p("torso", "Block", { 0.06, 0.9, 0.06 }, { -0.3, 0.05, -0.53 }, { 170, 130, 70 }),
	p("torso", "Block", { 0.06, 0.9, 0.06 }, { 0.3, 0.05, -0.53 }, { 170, 130, 70 }),
})
add(
	"junina",
	"skin_junina",
	"Pistola Caipira",
	"Country Blaster",
	"pistola",
	"Epico",
	skin({ 230, 70, 60 }, BROWN, { 235, 205, 120 }, ORANGE, {
		d("Wedge", { 0.02, 0.14, 0.12 }, { -0.2, 0.74, 0.2 }, YELLOW, nil, { 0, 90, 180 }),
		d("Wedge", { 0.02, 0.14, 0.12 }, { 0, 0.74, 0.2 }, BLUE, nil, { 0, 90, 180 }),
		d("Wedge", { 0.02, 0.14, 0.12 }, { 0.2, 0.74, 0.2 }, LEAF, nil, { 0, 90, 180 }),
	}, "SmoothPlastic")
)

return items
