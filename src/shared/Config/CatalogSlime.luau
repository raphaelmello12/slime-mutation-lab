--!strict

-- Rodada 8: acessórios de slime do catálogo (Config/CosmeticCatalog soma preço
-- e produto). Só visual.
--
-- Espaço: o slime unitário de Config/Cosmetics (corpo 1,2 × 1 × 1,2, topo em
-- y = 0,5, frente -Z). CosmeticAnchors encaixa em cada uma das 18 silhuetas.
-- Formas: Ball, Block, Wedge, Ellipsoid, VCylinder, ZCylinder e Band (faixa que
-- abraça o corpo na altura offset[2]; size = {folga, espessura}).
--
-- Slots novos:
--   corpo  → `body` {color, material, reflectance} pinta o corpo (uma mutação
--            continua mandando na cor) + `parts` de estampa (bolinhas, listras...).
--   efeito → `effect` (partículas em volta do slime).

type Part = { [string]: any }

local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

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
local PASTEL_GREEN = { 190, 240, 190 }
local PASTEL_YELLOW = { 255, 245, 180 }
local RAINBOW = { RED, ORANGE, YELLOW, LEAF, BLUE, PURPLE }

local function p(
	shape: string,
	size: { number },
	offset: { number },
	color: { number },
	material: string?,
	rot: { number }?,
	transparency: number?
): Part
	return {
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

-- Cópia espelhada em X.
local function mirror(spec: Part): Part
	local copy = table.clone(spec)
	copy.offset = { -spec.offset[1], spec.offset[2], spec.offset[3] }
	if spec.rot ~= nil then
		copy.rot = { spec.rot[1], -spec.rot[2], -spec.rot[3] }
	end
	return copy
end

local function pair(spec: Part): { Part }
	return { spec, mirror(spec) }
end

-- Ponto na superfície do corpo unitário. yaw 0 = frente, 90 = lado +X.
local function surf(yaw: number, y: number, out: number?): { number }
	local ry = math.clamp(y / 0.5, -1, 1)
	local radius = 0.6 * math.sqrt(1 - ry * ry) * (out or 1)
	local angle = math.rad(yaw)
	return { math.sin(angle) * radius, y, -math.cos(angle) * radius }
end

local function face(yaw: number, roll: number?): { number }
	return { 0, -yaw, roll or 0 }
end

-- Peças em círculo (coroa, auréola, estrelas).
local function ring(
	count: number,
	radius: number,
	y: number,
	shape: string,
	size: { number },
	color: { number },
	material: string?,
	phase: number?
): { Part }
	local list: { Part } = {}
	for index = 1, count do
		local angle = (index - 1) / count * math.pi * 2 + math.rad(phase or 0)
		table.insert(
			list,
			p(
				shape,
				size,
				{ math.cos(angle) * radius, y, math.sin(angle) * radius },
				color,
				material,
				{ 0, -math.deg(angle), 0 }
			)
		)
	end
	return list
end

-- Pintinhas espalhadas na superfície (estampas).
local SPOTS = {
	{ -40, 0.25 },
	{ 30, 0.32 },
	{ 80, 0.05 },
	{ 140, 0.25 },
	{ -120, 0.1 },
	{ 180, -0.1 },
	{ -75, -0.2 },
	{ 20, -0.25 },
	{ 110, -0.28 },
	{ -160, 0.3 },
}
local function specks(
	size: number,
	colors: { { number } },
	material: string?,
	count: number?
): { Part }
	local list: { Part } = {}
	for index = 1, math.min(count or #SPOTS, #SPOTS) do
		local at = SPOTS[index]
		local color = colors[(index - 1) % #colors + 1]
		table.insert(list, p("Ball", { size }, surf(at[1], at[2], 0.98), color, material))
	end
	return list
end

local function stripes(
	ys: { number },
	thickness: number,
	colors: { { number } },
	material: string?
): { Part }
	local list: { Part } = {}
	for index, y in ys do
		table.insert(
			list,
			p("Band", { 0.02, thickness }, { 0, y, 0 }, colors[(index - 1) % #colors + 1], material)
		)
	end
	return list
end

-- Moldes ----------------------------------------------------------------------

local function bow(color: { number }, knot: { number }, y: number?): { Part }
	local height = y or 0.52
	return {
		p("Ellipsoid", { 0.32, 0.22, 0.12 }, { -0.17, height, 0 }, color, nil, { 0, 0, 20 }),
		p("Ellipsoid", { 0.32, 0.22, 0.12 }, { 0.17, height, 0 }, color, nil, { 0, 0, -20 }),
		p("Ball", { 0.14 }, { 0, height, 0 }, knot),
	}
end

local function catEars(color: { number }, inner: { number }, material: string?): { Part }
	return join({
		p("Wedge", { 0.06, 0.26, 0.24 }, { -0.24, 0.6, 0 }, color, material, { 0, 90, 12 }),
		p("Wedge", { 0.06, 0.26, 0.24 }, { 0.24, 0.6, 0 }, color, material, { 0, -90, -12 }),
	}, {
		p("Wedge", { 0.03, 0.16, 0.14 }, { -0.24, 0.58, -0.04 }, inner, material, { 0, 90, 12 }),
		p("Wedge", { 0.03, 0.16, 0.14 }, { 0.24, 0.58, -0.04 }, inner, material, { 0, -90, -12 }),
	})
end

local function bunnyEars(color: { number }, inner: { number }): { Part }
	return join(
		pair(p("Ellipsoid", { 0.14, 0.46, 0.08 }, { 0.13, 0.76, 0.02 }, color, nil, { 0, 0, -10 })),
		pair(p("Ellipsoid", { 0.08, 0.32, 0.03 }, { 0.13, 0.74, -0.03 }, inner, nil, { 0, 0, -10 }))
	)
end

local function crown(
	color: { number },
	gem: { number },
	points: number,
	material: string?
): { Part }
	return join({
		p("VCylinder", { 0.62, 0.14, 0.62 }, { 0, 0.53, 0 }, color, material),
		p("Ball", { 0.1 }, { 0, 0.55, -0.31 }, gem, "Neon"),
	}, ring(points, 0.27, 0.68, "Wedge", { 0.08, 0.2, 0.12 }, color, material))
end

local function tiara(color: { number }, gem: { number }): { Part }
	return {
		p("Ellipsoid", { 0.7, 0.05, 0.7 }, { 0, 0.44, 0 }, color, "Foil"),
		p("Wedge", { 0.06, 0.2, 0.16 }, { 0, 0.56, -0.28 }, color, "Foil", { 0, 90, 0 }),
		p("Ball", { 0.09 }, { 0, 0.52, -0.33 }, gem, "Neon"),
		p("Ball", { 0.06 }, { -0.16, 0.5, -0.28 }, gem, "Neon"),
		p("Ball", { 0.06 }, { 0.16, 0.5, -0.28 }, gem, "Neon"),
	}
end

local function topHat(color: { number }, band: { number }, material: string?): { Part }
	return {
		p("VCylinder", { 0.8, 0.06, 0.8 }, { 0, 0.46, 0 }, color, material),
		p("VCylinder", { 0.5, 0.5, 0.5 }, { 0, 0.72, 0 }, color, material),
		p("VCylinder", { 0.52, 0.08, 0.52 }, { 0, 0.52, 0 }, band, material),
	}
end

-- Chapéu cônico (bruxa, mago, festa). `brim` = aba (nil = sem aba).
local function cone(color: { number }, brim: { number }?, tip: { number }?, tall: number?): { Part }
	local height = tall or 1
	local list: { Part } = {}
	if brim ~= nil then
		table.insert(list, p("VCylinder", { 0.92, 0.05, 0.92 }, { 0, 0.46, 0 }, brim))
	end
	local widths = { 0.56, 0.42, 0.28, 0.14 }
	for index, width in widths do
		table.insert(
			list,
			p(
				"VCylinder",
				{ width, 0.18 * height, width },
				{ 0.02 * (index - 1), 0.56 + (index - 1) * 0.17 * height, 0.02 * (index - 1) },
				color
			)
		)
	end
	if tip ~= nil then
		table.insert(list, p("Ball", { 0.14 }, { 0.08, 0.56 + 3.7 * 0.17 * height, 0.08 }, tip))
	end
	return list
end

local function cap(color: { number }, visor: { number }): { Part }
	return {
		p("Ellipsoid", { 0.66, 0.34, 0.66 }, { 0, 0.5, 0 }, color, "Fabric"),
		p("Ellipsoid", { 0.46, 0.05, 0.34 }, { 0, 0.5, -0.34 }, visor, "Fabric"),
		p("Ball", { 0.08 }, { 0, 0.67, 0 }, visor),
	}
end

local function beanie(color: { number }, band: { number }, pom: { number }): { Part }
	return {
		p("Ellipsoid", { 0.7, 0.42, 0.7 }, { 0, 0.5, 0 }, color, "Fabric"),
		p("VCylinder", { 0.72, 0.1, 0.72 }, { 0, 0.4, 0 }, band, "Fabric"),
		p("Ball", { 0.18 }, { 0, 0.74, 0 }, pom, "Fabric"),
	}
end

local function strawHat(color: { number }, band: { number }): { Part }
	return {
		p("VCylinder", { 1.12, 0.04, 1.12 }, { 0, 0.46, 0 }, color, "Fabric"),
		p("VCylinder", { 0.56, 0.22, 0.56 }, { 0, 0.58, 0 }, color, "Fabric"),
		p("VCylinder", { 0.58, 0.06, 0.58 }, { 0, 0.5, 0 }, band, "Fabric"),
	}
end

local function headband(color: { number }, y: number?): Part
	return p("Band", { 0.03, 0.09 }, { 0, y or 0.32, 0 }, color, "Fabric")
end

local function antennas(color: { number }, tip: { number }): { Part }
	return join(
		pair(p("VCylinder", { 0.04, 0.32, 0.04 }, { 0.14, 0.64, 0 }, color, nil, { 0, 0, -18 })),
		pair(p("Ball", { 0.12 }, { 0.2, 0.8, 0 }, tip, "Neon"))
	)
end

-- Óculos. shape: "round", "square", "heart", "star".
local function glasses(
	frame: { number },
	lens: { number },
	shape: string,
	material: string?
): { Part }
	local list: { Part } = {}
	for _, side in { -1, 1 } do
		local x = side * 0.2
		if shape == "round" then
			table.insert(list, p("ZCylinder", { 0.26, 0.26, 0.04 }, { x, 0.1, -0.56 }, frame))
			table.insert(
				list,
				p(
					"ZCylinder",
					{ 0.2, 0.2, 0.03 },
					{ x, 0.1, -0.58 },
					lens,
					material or "Glass",
					nil,
					0.2
				)
			)
		elseif shape == "square" then
			table.insert(list, p("Block", { 0.28, 0.2, 0.04 }, { x, 0.1, -0.56 }, frame))
			table.insert(
				list,
				p(
					"Block",
					{ 0.22, 0.14, 0.03 },
					{ x, 0.1, -0.58 },
					lens,
					material or "Glass",
					nil,
					0.15
				)
			)
		elseif shape == "heart" then
			table.insert(list, p("Ball", { 0.15 }, { x - 0.05, 0.13, -0.57 }, lens, material))
			table.insert(list, p("Ball", { 0.15 }, { x + 0.05, 0.13, -0.57 }, lens, material))
			table.insert(
				list,
				p("Block", { 0.15, 0.15, 0.04 }, { x, 0.07, -0.57 }, lens, material, { 0, 0, 45 })
			)
		else
			table.insert(
				list,
				p(
					"Block",
					{ 0.2, 0.2, 0.03 },
					{ x, 0.1, -0.57 },
					lens,
					material or "Neon",
					{ 0, 0, 45 }
				)
			)
			table.insert(
				list,
				p("Block", { 0.2, 0.2, 0.03 }, { x, 0.1, -0.57 }, lens, material or "Neon")
			)
		end
	end
	table.insert(list, p("Block", { 0.14, 0.03, 0.03 }, { 0, 0.12, -0.58 }, frame))
	return list
end

local function goggles(strap: { number }, lens: { number }, frame: { number }): { Part }
	return {
		p("Band", { 0.02, 0.07 }, { 0, 0.14, 0 }, strap, "Fabric"),
		p("ZCylinder", { 0.3, 0.3, 0.08 }, { -0.19, 0.14, -0.56 }, frame),
		p("ZCylinder", { 0.3, 0.3, 0.08 }, { 0.19, 0.14, -0.56 }, frame),
		p("ZCylinder", { 0.24, 0.24, 0.04 }, { -0.19, 0.14, -0.6 }, lens, "Glass", nil, 0.25),
		p("ZCylinder", { 0.24, 0.24, 0.04 }, { 0.19, 0.14, -0.6 }, lens, "Glass", nil, 0.25),
	}
end

local function cheeks(color: { number }): { Part }
	return pair(
		p("Ellipsoid", { 0.16, 0.09, 0.04 }, { 0.32, -0.02, -0.5 }, color, nil, { 0, -34, 0 })
	)
end

local function scarf(color: { number }, stripe: { number }): { Part }
	return {
		p("Band", { 0.04, 0.12 }, { 0, -0.06, 0 }, color, "Fabric"),
		p("Band", { 0.05, 0.04 }, { 0, -0.06, 0 }, stripe, "Fabric"),
		p("Block", { 0.14, 0.32, 0.05 }, { 0.22, -0.2, -0.56 }, color, "Fabric", { 0, 0, 8 }),
	}
end

local function medal(ribbon: { number }, disc: { number }): { Part }
	return {
		p("Band", { 0.03, 0.05 }, { 0, -0.12, 0 }, ribbon, "Fabric"),
		p("ZCylinder", { 0.2, 0.2, 0.04 }, { 0, -0.24, -0.58 }, disc, "Foil"),
		p("Ball", { 0.07 }, { 0, -0.24, -0.6 }, WHITE, "Neon"),
	}
end

local function cape(color: { number }, trim: { number }?, material: string?): { Part }
	local list = {
		p(
			"Block",
			{ 0.9, 0.85, 0.04 },
			{ 0, -0.05, 0.6 },
			color,
			material or "Fabric",
			{ -12, 0, 0 }
		),
		p("Ball", { 0.1 }, { 0, 0.32, 0.55 }, GOLD, "Foil"),
	}
	if trim ~= nil then
		table.insert(
			list,
			p("Block", { 0.94, 0.1, 0.08 }, { 0, -0.46, 0.68 }, trim, "Fabric", { -12, 0, 0 })
		)
	end
	return list
end

-- Asas. kind: "anjo", "morcego", "fada", "borboleta", "neon".
local function wings(kind: string, color: { number }, second: { number }?): { Part }
	if kind == "morcego" then
		return pair(
			p("Wedge", { 0.04, 0.45, 0.6 }, { 0.55, 0.2, 0.35 }, color, nil, { 0, 35, -15 })
		)
	elseif kind == "fada" then
		return join(
			pair(
				p(
					"Ellipsoid",
					{ 0.04, 0.5, 0.32 },
					{ 0.42, 0.3, 0.5 },
					color,
					"Glass",
					{ 0, 30, -25 },
					0.35
				)
			),
			pair(
				p(
					"Ellipsoid",
					{ 0.04, 0.32, 0.22 },
					{ 0.38, -0.05, 0.52 },
					second or color,
					"Glass",
					{
						0,
						30,
						20,
					},
					0.35
				)
			)
		)
	elseif kind == "borboleta" then
		return join(
			pair(
				p("Ellipsoid", { 0.04, 0.55, 0.5 }, { 0.45, 0.28, 0.5 }, color, nil, { 0, 30, -20 })
			),
			pair(p("Ellipsoid", { 0.04, 0.36, 0.34 }, { 0.42, -0.08, 0.52 }, second or color, nil, {
				0,
				30,
				25,
			})),
			pair(p("Ball", { 0.1 }, { 0.47, 0.32, 0.47 }, WHITE, "Neon"))
		)
	elseif kind == "neon" then
		return join(
			pair(
				p("Block", { 0.04, 0.12, 0.7 }, { 0.5, 0.35, 0.45 }, color, "Neon", { 0, 30, -20 })
			),
			pair(
				p(
					"Block",
					{ 0.04, 0.1, 0.55 },
					{ 0.5, 0.18, 0.45 },
					second or color,
					"Neon",
					{ 0, 30, -5 }
				)
			),
			pair(
				p("Block", { 0.04, 0.08, 0.4 }, { 0.48, 0.02, 0.45 }, color, "Neon", { 0, 30, 10 })
			)
		)
	end
	return join(
		pair(p("Ellipsoid", { 0.08, 0.5, 0.75 }, { 0.55, 0.22, 0.4 }, color, nil, { 0, 30, -20 })),
		pair(
			p(
				"Ellipsoid",
				{ 0.06, 0.32, 0.5 },
				{ 0.62, 0.05, 0.45 },
				second or color,
				nil,
				{ 0, 40, -30 }
			)
		)
	)
end

local function backpack(color: { number }, flap: { number }): { Part }
	return {
		p("Block", { 0.56, 0.5, 0.3 }, { 0, 0.02, 0.66 }, color, "Fabric"),
		p("Block", { 0.58, 0.16, 0.32 }, { 0, 0.22, 0.66 }, flap, "Fabric"),
		p("Ball", { 0.08 }, { 0, 0.14, 0.82 }, GOLD, "Foil"),
	}
end

-- Coisa pendurada nas costas e um pouco acima (balão, sombrinha...).
local function balloon(color: { number }): { Part }
	return {
		p("Ellipsoid", { 0.46, 0.54, 0.46 }, { 0.32, 1.25, 0.48 }, color, nil, nil, 0.05),
		p("Wedge", { 0.08, 0.08, 0.08 }, { 0.32, 0.96, 0.48 }, color, nil, { 180, 0, 0 }),
		p("Block", { 0.02, 0.62, 0.02 }, { 0.28, 0.62, 0.52 }, WHITE, nil, { 0, 0, 6 }),
	}
end

-- Coisa em cima da cabeça.
local function topper(parts: { Part }): { Part }
	return parts
end

-- Rastros e efeitos --------------------------------------------------------------

local function trail(color0: { number }, color1: { number }, extra: { [string]: any }?): any
	local spec: any = { color0 = color0, color1 = color1, lifetime = 0.7, width = 0.55 }
	for key, value in extra or {} do
		spec[key] = value
	end
	return spec
end

local function effect(colors: { { number } }, extra: { [string]: any }?): any
	local spec: any = {
		texture = SPARKLE,
		colors = colors,
		rate = 6,
		lifetime = { 0.6, 1.2 },
		speed = { 0.3, 0.8 },
		size = 0.14,
		lightEmission = 0.8,
	}
	for key, value in extra or {} do
		spec[key] = value
	end
	return spec
end

-- Catálogo ----------------------------------------------------------------------

local items: { any } = {}

-- `build` = lista de peças, ou tabela {parts, trail, body, effect}.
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
		kind = "slime",
		parts = {},
	}
	if build[1] ~= nil then
		def.parts = build
	else
		def.parts = build.parts or {}
		def.trail = build.trail
		def.body = build.body
		def.effect = build.effect
	end
	table.insert(items, def)
end

-- Fofos -----------------------------------------------------------------------
add(
	"fofos",
	"orelhas_gatinho",
	"Orelhas de Gatinho",
	"Kitty Ears",
	"cabeca",
	"Comum",
	catEars(WHITE, PINK)
)
add(
	"fofos",
	"orelhas_coelho",
	"Orelhas de Coelho",
	"Bunny Ears",
	"cabeca",
	"Incomum",
	bunnyEars(WHITE, PINK)
)
add(
	"fofos",
	"coracao_topo",
	"Coraçãozinho",
	"Little Heart",
	"cabeca",
	"Comum",
	topper({
		p("Ball", { 0.2 }, { -0.07, 0.66, 0 }, HOTPINK),
		p("Ball", { 0.2 }, { 0.07, 0.66, 0 }, HOTPINK),
		p("Block", { 0.2, 0.2, 0.16 }, { 0, 0.58, 0 }, HOTPINK, nil, { 0, 0, 45 }),
	})
)
add("fofos", "laco_lilas", "Laço Lilás", "Lilac Bow", "cabeca", "Incomum", bow(LILAC, PURPLE))
add(
	"fofos",
	"bochechas_rosadas",
	"Bochechas Rosadas",
	"Rosy Cheeks",
	"rosto",
	"Comum",
	cheeks(PINK)
)
add(
	"fofos",
	"oculos_coracao",
	"Óculos de Coração",
	"Heart Glasses",
	"rosto",
	"Incomum",
	glasses(HOTPINK, PINK, "heart")
)
add(
	"fofos",
	"asinhas_fada",
	"Asinhas de Fada",
	"Fairy Wings",
	"costas",
	"Raro",
	wings("fada", PASTEL_BLUE, PASTEL_PINK)
)
add("fofos", "corpo_bolinhas", "Estampa de Bolinhas", "Polka Dots", "corpo", "Raro", {
	parts = specks(0.16, { WHITE }),
})
add("fofos", "efeito_estrelinhas", "Estrelinhas", "Twinkles", "efeito", "Epico", {
	effect = effect({ YELLOW, PASTEL_PINK, WHITE }, { rate = 5 }),
})
add("fofos", "rastro_coracoes", "Rastro de Corações", "Heart Trail", "rastro", "Lendario", {
	trail = trail(HOTPINK, PASTEL_PINK, { sparkles = true, lifetime = 0.9 }),
})

-- Laboratório -------------------------------------------------------------------
add(
	"laboratorio",
	"oculos_protecao",
	"Óculos de Proteção",
	"Safety Goggles",
	"rosto",
	"Comum",
	goggles({ 60, 60, 70 }, { 170, 240, 255 }, { 230, 230, 235 })
)
add("laboratorio", "jaleco_mini", "Jaleco Mini", "Mini Lab Coat", "corpo", "Incomum", {
	parts = {
		p("Band", { 0.03, 0.42 }, { 0, -0.2, 0 }, WHITE, "Fabric"),
		p("Wedge", { 0.04, 0.16, 0.16 }, { -0.12, 0.04, -0.56 }, WHITE, "Fabric", { 0, 90, 180 }),
		p("Wedge", { 0.04, 0.16, 0.16 }, { 0.12, 0.04, -0.56 }, WHITE, "Fabric", { 0, -90, 180 }),
		p("Block", { 0.14, 0.12, 0.03 }, { 0.22, -0.22, -0.56 }, { 220, 225, 235 }, "Fabric"),
		p("VCylinder", { 0.03, 0.12, 0.03 }, { 0.2, -0.16, -0.58 }, BLUE),
		p("Ball", { 0.05 }, { 0, -0.15, -0.6 }, { 120, 130, 150 }),
		p("Ball", { 0.05 }, { 0, -0.3, -0.56 }, { 120, 130, 150 }),
	},
})
add(
	"laboratorio",
	"tubo_ensaio",
	"Tubo de Ensaio",
	"Test Tube",
	"cabeca",
	"Raro",
	topper({
		p(
			"VCylinder",
			{ 0.16, 0.42, 0.16 },
			{ 0.08, 0.7, 0 },
			{ 220, 245, 255 },
			"Glass",
			{ 0, 0, -12 },
			0.5
		),
		p(
			"VCylinder",
			{ 0.12, 0.22, 0.12 },
			{ 0.06, 0.6, 0 },
			{ 110, 255, 150 },
			"Neon",
			{ 0, 0, -12 }
		),
		p("VCylinder", { 0.19, 0.04, 0.19 }, { 0.12, 0.91, 0 }, SILVER, nil, { 0, 0, -12 }),
	})
)
add("laboratorio", "mochila_tanque", "Tanque de Gosma", "Goo Tank", "costas", "Epico", {
	p("VCylinder", { 0.3, 0.6, 0.3 }, { -0.17, 0.05, 0.66 }, { 220, 245, 255 }, "Glass", nil, 0.45),
	p("VCylinder", { 0.3, 0.6, 0.3 }, { 0.17, 0.05, 0.66 }, { 220, 245, 255 }, "Glass", nil, 0.45),
	p("VCylinder", { 0.22, 0.44, 0.22 }, { -0.17, 0.02, 0.66 }, { 110, 255, 150 }, "Neon"),
	p("VCylinder", { 0.22, 0.44, 0.22 }, { 0.17, 0.02, 0.66 }, { 255, 120, 220 }, "Neon"),
	p("Block", { 0.64, 0.08, 0.34 }, { 0, 0.36, 0.66 }, { 70, 80, 98 }, "Metal"),
	p("Block", { 0.64, 0.08, 0.34 }, { 0, -0.26, 0.66 }, { 70, 80, 98 }, "Metal"),
})
add(
	"laboratorio",
	"atomo_orbita",
	"Átomo em Órbita",
	"Orbiting Atom",
	"cabeca",
	"Lendario",
	join({
		p("Ball", { 0.16 }, { 0, 0.82, 0 }, { 110, 255, 150 }, "Neon"),
		p("Ellipsoid", { 0.62, 0.03, 0.22 }, { 0, 0.82, 0 }, CYAN, "Neon", { 0, 0, 25 }, 0.2),
		p("Ellipsoid", { 0.62, 0.03, 0.22 }, { 0, 0.82, 0 }, CYAN, "Neon", { 0, 60, -25 }, 0.2),
		p("Ellipsoid", { 0.62, 0.03, 0.22 }, { 0, 0.82, 0 }, CYAN, "Neon", { 0, 120, 25 }, 0.2),
	}, ring(3, 0.3, 0.82, "Ball", { 0.07 }, WHITE, "Neon"))
)
add("laboratorio", "efeito_bolhas_quimicas", "Bolhas Químicas", "Chem Bubbles", "efeito", "Raro", {
	effect = effect({ { 110, 255, 150 }, { 180, 255, 120 } }, { rate = 4, speed = { 0.4, 0.9 } }),
})
add(
	"laboratorio",
	"mochila_amostras",
	"Mochila de Amostras",
	"Sample Backpack",
	"costas",
	"Incomum",
	join(backpack({ 230, 235, 245 }, { 110, 255, 150 }), {
		p("VCylinder", { 0.08, 0.2, 0.08 }, { -0.14, 0.34, 0.7 }, { 110, 255, 150 }, "Neon"),
		p("VCylinder", { 0.08, 0.2, 0.08 }, { 0.14, 0.34, 0.7 }, { 255, 120, 220 }, "Neon"),
	})
)
add("laboratorio", "rastro_quimico", "Rastro Químico", "Chem Trail", "rastro", "Incomum", {
	trail = trail({ 110, 255, 150 }, { 40, 120, 70 }),
})

-- Espaço --------------------------------------------------------------------------
add(
	"espaco",
	"capacete_astronauta",
	"Capacete de Astronauta",
	"Astronaut Helmet",
	"cabeca",
	"Epico",
	{
		p("Ball", { 1.42 }, { 0, 0.06, 0 }, { 200, 230, 255 }, "Glass", nil, 0.75),
		p("Band", { 0.06, 0.12 }, { 0, -0.3, 0 }, WHITE, "SmoothPlastic"),
		p("Ball", { 0.1 }, { 0.5, -0.24, -0.4 }, { 255, 80, 80 }, "Neon"),
	}
)
add(
	"espaco",
	"antenas_alien",
	"Antenas de Alien",
	"Alien Antennae",
	"cabeca",
	"Incomum",
	antennas(LEAF, { 180, 255, 120 })
)
add("espaco", "visor_espacial", "Visor Espacial", "Space Visor", "rosto", "Incomum", {
	p("Ellipsoid", { 0.76, 0.22, 0.12 }, { 0, 0.12, -0.54 }, { 255, 190, 70 }, "Glass", nil, 0.2),
	p("Band", { 0.02, 0.05 }, { 0, 0.12, 0 }, WHITE),
})
add("espaco", "jetpack", "Mochila a Jato", "Jetpack", "costas", "Lendario", {
	p("VCylinder", { 0.28, 0.62, 0.28 }, { -0.17, 0.05, 0.68 }, SILVER, "Metal"),
	p("VCylinder", { 0.28, 0.62, 0.28 }, { 0.17, 0.05, 0.68 }, SILVER, "Metal"),
	p("Ball", { 0.28 }, { -0.17, 0.36, 0.68 }, RED),
	p("Ball", { 0.28 }, { 0.17, 0.36, 0.68 }, RED),
	p("Ellipsoid", { 0.18, 0.3, 0.18 }, { -0.17, -0.38, 0.68 }, ORANGE, "Neon"),
	p("Ellipsoid", { 0.18, 0.3, 0.18 }, { 0.17, -0.38, 0.68 }, ORANGE, "Neon"),
})
add("espaco", "anel_saturno", "Anel de Saturno", "Saturn Ring", "corpo", "Raro", {
	parts = {
		p(
			"Ellipsoid",
			{ 1.9, 0.04, 1.9 },
			{ 0, 0.02, 0 },
			{ 230, 190, 120 },
			"Neon",
			{ 12, 0, 8 },
			0.35
		),
		p(
			"Ellipsoid",
			{ 1.6, 0.05, 1.6 },
			{ 0, 0.02, 0 },
			{ 255, 230, 170 },
			nil,
			{ 12, 0, 8 },
			0.2
		),
	},
})
add("espaco", "corpo_galaxia", "Galáxia", "Galaxy", "corpo", "Mitico", {
	body = { color = { 45, 30, 100 }, material = "Glass", reflectance = 0.3 },
	parts = specks(0.07, { WHITE, CYAN, PINK }, "Neon"),
})
add("espaco", "efeito_poeira_estelar", "Poeira Estelar", "Stardust", "efeito", "Epico", {
	effect = effect({ { 190, 160, 255 }, WHITE }, { rate = 7, speed = { 0.1, 0.3 }, size = 0.1 }),
})
add("espaco", "rastro_cometa", "Rastro de Cometa", "Comet Trail", "rastro", "Raro", {
	trail = trail({ 160, 220, 255 }, { 120, 80, 255 }, { sparkles = true, lifetime = 1 }),
})

-- Comida ----------------------------------------------------------------------------
add(
	"comida",
	"donut_cabeca",
	"Donut",
	"Donut",
	"cabeca",
	"Comum",
	topper({
		p("Ellipsoid", { 0.5, 0.18, 0.5 }, { 0, 0.58, 0 }, { 220, 170, 110 }),
		p("Ellipsoid", { 0.46, 0.08, 0.46 }, { 0, 0.66, 0 }, PINK),
		p("VCylinder", { 0.16, 0.2, 0.16 }, { 0, 0.62, 0 }, { 200, 150, 95 }),
		p("Block", { 0.06, 0.02, 0.02 }, { 0.12, 0.7, 0.05 }, YELLOW, nil, { 0, 30, 0 }),
		p("Block", { 0.06, 0.02, 0.02 }, { -0.1, 0.7, -0.08 }, BLUE, nil, { 0, -40, 0 }),
		p("Block", { 0.06, 0.02, 0.02 }, { 0.02, 0.7, 0.15 }, LEAF, nil, { 0, 80, 0 }),
	})
)
add(
	"comida",
	"sorvete_cabeca",
	"Sorvete",
	"Ice Cream",
	"cabeca",
	"Incomum",
	topper({
		p("Ball", { 0.34 }, { 0, 0.66, 0 }, PASTEL_PINK),
		p("Ball", { 0.3 }, { 0, 0.88, 0 }, { 120, 80, 50 }),
		p("Ball", { 0.1 }, { 0.02, 1.04, 0 }, RED),
		p("Ellipsoid", { 0.36, 0.08, 0.36 }, { 0, 0.55, 0 }, { 230, 180, 110 }),
	})
)
add(
	"comida",
	"pizza_fatia",
	"Fatia de Pizza",
	"Pizza Slice",
	"cabeca",
	"Raro",
	topper({
		p("Wedge", { 0.06, 0.42, 0.36 }, { 0, 0.72, 0 }, { 255, 210, 90 }, nil, { 0, 90, 180 }),
		p("Block", { 0.4, 0.07, 0.07 }, { 0, 0.92, 0 }, { 210, 150, 80 }),
		p("ZCylinder", { 0.08, 0.08, 0.02 }, { 0.06, 0.82, -0.04 }, RED),
		p("ZCylinder", { 0.07, 0.07, 0.02 }, { -0.06, 0.74, -0.04 }, RED),
	})
)
add(
	"comida",
	"oculos_limao",
	"Óculos de Limão",
	"Lemon Glasses",
	"rosto",
	"Incomum",
	glasses({ 255, 240, 120 }, { 200, 255, 120 }, "round", "SmoothPlastic")
)
add("comida", "torrada_costas", "Torrada", "Toast", "costas", "Comum", {
	p("Block", { 0.56, 0.56, 0.1 }, { 0, 0.05, 0.66 }, { 240, 200, 130 }),
	p("Block", { 0.62, 0.62, 0.08 }, { 0, 0.05, 0.69 }, { 180, 120, 60 }),
	p("Ellipsoid", { 0.26, 0.2, 0.04 }, { 0.05, 0.08, 0.6 }, YELLOW),
})
add("comida", "corpo_morango", "Morango", "Strawberry", "corpo", "Epico", {
	body = { color = { 235, 55, 70 } },
	parts = join(
		specks(0.06, { PASTEL_YELLOW }),
		ring(5, 0.18, 0.47, "Wedge", { 0.06, 0.1, 0.22 }, GREEN, nil, 0)
	),
})
add("comida", "efeito_granulado", "Granulado", "Sprinkles", "efeito", "Raro", {
	effect = effect({ PINK, YELLOW, BLUE, LEAF }, { rate = 6, size = 0.1 }),
})
add("comida", "rastro_calda", "Rastro de Calda", "Syrup Trail", "rastro", "Lendario", {
	trail = trail({ 120, 70, 40 }, PINK, { lifetime = 0.9 }),
})

-- Fantasia / medieval -----------------------------------------------------------------
add(
	"fantasia",
	"coroa_real",
	"Coroa Real",
	"Royal Crown",
	"cabeca",
	"Lendario",
	crown(GOLD, { 80, 120, 255 }, 7, "Foil")
)
add("fantasia", "elmo_cavaleiro", "Elmo de Cavaleiro", "Knight Helmet", "cabeca", "Epico", {
	p("Ellipsoid", { 0.86, 0.5, 0.86 }, { 0, 0.42, 0 }, SILVER, "Metal"),
	p("Block", { 0.5, 0.04, 0.05 }, { 0, 0.42, -0.42 }, BLACK),
	p("Wedge", { 0.06, 0.34, 0.3 }, { 0, 0.8, 0.05 }, RED, "Fabric", { 0, 90, 0 }),
})
add(
	"fantasia",
	"tiara_princesa",
	"Tiara de Princesa",
	"Princess Tiara",
	"cabeca",
	"Raro",
	tiara(GOLD, PINK)
)
add(
	"fantasia",
	"capa_real",
	"Capa Real",
	"Royal Cape",
	"costas",
	"Raro",
	cape(PURPLE, WHITE, "Fabric")
)
add("fantasia", "escudo_costas", "Escudo", "Shield", "costas", "Incomum", {
	p("ZCylinder", { 0.62, 0.62, 0.07 }, { 0, 0.02, 0.68 }, SILVER, "Metal"),
	p("ZCylinder", { 0.5, 0.5, 0.06 }, { 0, 0.02, 0.7 }, BLUE),
	p("Block", { 0.08, 0.36, 0.04 }, { 0, 0.02, 0.74 }, GOLD, "Foil"),
	p("Block", { 0.3, 0.08, 0.04 }, { 0, 0.06, 0.74 }, GOLD, "Foil"),
})
add("fantasia", "efeito_magia", "Faíscas Mágicas", "Magic Sparks", "efeito", "Epico", {
	effect = effect({ LILAC, { 255, 200, 255 }, CYAN }, { rate = 6 }),
})
add("fantasia", "rastro_encantado", "Rastro Encantado", "Enchanted Trail", "rastro", "Mitico", {
	trail = trail(LILAC, CYAN, { rainbow = true, sparkles = true, lifetime = 1 }),
})

-- Pirata ------------------------------------------------------------------------------
add("pirata", "chapeu_pirata", "Chapéu Pirata", "Pirate Hat", "cabeca", "Raro", {
	p("VCylinder", { 0.9, 0.05, 0.9 }, { 0, 0.46, 0 }, BLACK),
	p("Ellipsoid", { 0.6, 0.34, 0.6 }, { 0, 0.56, 0 }, BLACK),
	p("Wedge", { 0.06, 0.3, 0.8 }, { 0, 0.6, -0.18 }, BLACK, nil, { 0, 0, 0 }),
	p("Block", { 0.86, 0.04, 0.04 }, { 0, 0.5, -0.38 }, GOLD, "Foil"),
	p("Ball", { 0.12 }, { 0, 0.66, -0.3 }, WHITE),
})
add("pirata", "tapa_olho", "Tapa-olho", "Eye Patch", "rosto", "Comum", {
	p("ZCylinder", { 0.22, 0.22, 0.04 }, { 0.2, 0.12, -0.57 }, BLACK),
	p("Block", { 0.9, 0.03, 0.03 }, { 0, 0.2, -0.48 }, BLACK, nil, { 0, 0, -18 }),
})
add("pirata", "bandana_pirata", "Bandana Pirata", "Pirate Bandana", "cabeca", "Incomum", {
	p("Ellipsoid", { 0.7, 0.3, 0.7 }, { 0, 0.44, 0 }, RED, "Fabric"),
	p("Ball", { 0.06 }, { -0.15, 0.55, -0.25 }, WHITE),
	p("Ball", { 0.06 }, { 0.12, 0.58, -0.2 }, WHITE),
	p("Block", { 0.08, 0.22, 0.04 }, { 0.08, 0.28, 0.4 }, RED, "Fabric", { 20, 0, 15 }),
	p("Block", { 0.08, 0.2, 0.04 }, { -0.04, 0.28, 0.4 }, RED, "Fabric", { 20, 0, -10 }),
})
add("pirata", "papagaio", "Papagaio Amigo", "Parrot Pal", "costas", "Epico", {
	p("Ellipsoid", { 0.22, 0.32, 0.24 }, { 0.42, 0.5, 0.18 }, { 60, 200, 80 }),
	p("Ball", { 0.18 }, { 0.42, 0.7, 0.12 }, { 60, 200, 80 }),
	p("Wedge", { 0.06, 0.08, 0.1 }, { 0.42, 0.68, 0.02 }, YELLOW, nil, { 180, 0, 0 }),
	p("Ball", { 0.05 }, { 0.47, 0.73, 0.06 }, BLACK),
	p("Ellipsoid", { 0.08, 0.3, 0.14 }, { 0.42, 0.34, 0.32 }, RED, nil, { -30, 0, 0 }),
	p("Ellipsoid", { 0.05, 0.22, 0.16 }, { 0.53, 0.5, 0.2 }, BLUE),
})
add("pirata", "mochila_bau", "Baú do Tesouro", "Treasure Chest", "costas", "Raro", {
	p("Block", { 0.56, 0.36, 0.34 }, { 0, -0.04, 0.68 }, BROWN, "Wood"),
	p("Ellipsoid", { 0.56, 0.24, 0.34 }, { 0, 0.14, 0.68 }, { 120, 75, 45 }, "Wood"),
	p("Block", { 0.58, 0.05, 0.36 }, { 0, 0.12, 0.68 }, GOLD, "Foil"),
	p("Ball", { 0.08 }, { 0, 0.04, 0.86 }, GOLD, "Foil"),
})
add("pirata", "corpo_marinheiro", "Listras de Marinheiro", "Sailor Stripes", "corpo", "Incomum", {
	body = { color = WHITE },
	parts = stripes({ 0.25, 0.05, -0.15, -0.35 }, 0.07, { NAVY }),
})
add("pirata", "rastro_mar", "Rastro do Mar", "Sea Trail", "rastro", "Raro", {
	trail = trail({ 60, 140, 220 }, { 200, 240, 255 }),
})
add("pirata", "efeito_moedas", "Chuva de Moedas", "Coin Shower", "efeito", "Lendario", {
	effect = effect({ GOLD, { 255, 240, 150 } }, { rate = 5, size = 0.16 }),
})

-- Ninja -------------------------------------------------------------------------------
add("ninja", "faixa_ninja", "Faixa Ninja", "Ninja Headband", "cabeca", "Comum", {
	headband({ 40, 40, 60 }, 0.3),
	p("ZCylinder", { 0.14, 0.14, 0.02 }, { 0, 0.3, -0.48 }, SILVER, "Metal"),
	p("Block", { 0.07, 0.26, 0.03 }, { 0.06, 0.2, 0.5 }, { 40, 40, 60 }, "Fabric", { 20, 0, 18 }),
	p("Block", { 0.07, 0.24, 0.03 }, { -0.04, 0.2, 0.5 }, { 40, 40, 60 }, "Fabric", { 20, 0, -12 }),
})
add("ninja", "mascara_ninja", "Máscara Ninja", "Ninja Mask", "rosto", "Incomum", {
	p("Band", { 0.03, 0.2 }, { 0, -0.12, 0 }, { 40, 40, 60 }, "Fabric"),
})
add("ninja", "katana_costas", "Katana de Treino", "Training Katana", "costas", "Raro", {
	p("Block", { 0.06, 0.95, 0.04 }, { 0, 0.15, 0.66 }, SILVER, "Metal", { 0, 0, 40 }),
	p("Block", { 0.08, 0.3, 0.06 }, { -0.36, -0.28, 0.66 }, BLACK, "Fabric", { 0, 0, 40 }),
	p("ZCylinder", { 0.14, 0.14, 0.04 }, { -0.26, -0.16, 0.66 }, GOLD),
})
add(
	"ninja",
	"estrela_ninja",
	"Estrela Ninja",
	"Ninja Star",
	"cabeca",
	"Raro",
	topper({
		p("Block", { 0.3, 0.3, 0.03 }, { 0, 0.72, 0 }, SILVER, "Metal", { 0, 0, 45 }),
		p("Block", { 0.3, 0.3, 0.03 }, { 0, 0.72, 0 }, SILVER, "Metal"),
		p("ZCylinder", { 0.08, 0.08, 0.05 }, { 0, 0.72, 0 }, BLACK),
	})
)
add("ninja", "corpo_ninja", "Roupa Ninja", "Ninja Suit", "corpo", "Epico", {
	body = { color = { 45, 45, 65 } },
	parts = { p("Band", { 0.03, 0.08 }, { 0, -0.18, 0 }, RED, "Fabric") },
})
add("ninja", "efeito_fumaca", "Fumaça Ninja", "Ninja Smoke", "efeito", "Lendario", {
	effect = effect({ { 90, 90, 110 }, { 160, 160, 180 } }, {
		texture = SMOKE,
		rate = 3,
		size = 0.3,
		lightEmission = 0,
		speed = { 0.2, 0.4 },
	}),
})
add("ninja", "rastro_sombra", "Rastro de Sombra", "Shadow Trail", "rastro", "Incomum", {
	trail = trail({ 60, 50, 80 }, { 20, 20, 30 }),
})

-- Música --------------------------------------------------------------------------------
add("musica", "fones_ouvido", "Fones de Ouvido", "Headphones", "cabeca", "Incomum", {
	p("Ellipsoid", { 0.9, 0.06, 0.2 }, { 0, 0.5, 0 }, BLACK, nil, { 0, 0, 0 }),
	p("ZCylinder", { 0.26, 0.26, 0.12 }, { -0.58, 0.18, 0 }, BLACK, nil, { 0, 90, 0 }),
	p("ZCylinder", { 0.26, 0.26, 0.12 }, { 0.58, 0.18, 0 }, BLACK, nil, { 0, 90, 0 }),
	p("ZCylinder", { 0.18, 0.18, 0.04 }, { -0.64, 0.18, 0 }, HOTPINK, "Neon", { 0, 90, 0 }),
	p("ZCylinder", { 0.18, 0.18, 0.04 }, { 0.64, 0.18, 0 }, HOTPINK, "Neon", { 0, 90, 0 }),
})
add(
	"musica",
	"nota_musical",
	"Nota Musical",
	"Music Note",
	"cabeca",
	"Comum",
	topper({
		p("Ellipsoid", { 0.18, 0.13, 0.1 }, { -0.04, 0.6, 0 }, BLACK, nil, { 0, 0, 20 }),
		p("Block", { 0.04, 0.36, 0.04 }, { 0.04, 0.76, 0 }, BLACK),
		p("Block", { 0.14, 0.06, 0.04 }, { 0.1, 0.92, 0 }, BLACK, nil, { 0, 0, -25 }),
	})
)
add(
	"musica",
	"oculos_rock",
	"Óculos de Rock",
	"Rock Shades",
	"rosto",
	"Raro",
	glasses(BLACK, { 255, 60, 90 }, "square", "Neon")
)
add("musica", "violao_costas", "Violão", "Guitar", "costas", "Epico", {
	p(
		"Ellipsoid",
		{ 0.42, 0.5, 0.12 },
		{ 0.08, -0.06, 0.66 },
		{ 210, 140, 70 },
		"Wood",
		{ 0, 0, -30 }
	),
	p(
		"Ellipsoid",
		{ 0.34, 0.36, 0.12 },
		{ -0.08, 0.2, 0.66 },
		{ 210, 140, 70 },
		"Wood",
		{ 0, 0, -30 }
	),
	p("ZCylinder", { 0.12, 0.12, 0.02 }, { 0.02, 0.04, 0.6 }, BLACK),
	p("Block", { 0.07, 0.6, 0.05 }, { -0.28, 0.5, 0.66 }, BROWN, "Wood", { 0, 0, -30 }),
})
add("musica", "corpo_teclado", "Teclado de Piano", "Piano Keys", "corpo", "Raro", {
	body = { color = WHITE },
	parts = stripes({ -0.1 }, 0.2, { BLACK }),
})
add("musica", "efeito_notas", "Notas no Ar", "Floating Notes", "efeito", "Lendario", {
	effect = effect({ HOTPINK, CYAN, YELLOW }, { rate = 4, size = 0.18, speed = { 0.4, 0.9 } }),
})
add(
	"musica",
	"gorro_dj",
	"Gorro de DJ",
	"DJ Beanie",
	"cabeca",
	"Comum",
	beanie(BLACK, HOTPINK, CYAN)
)
add("musica", "rastro_ritmo", "Rastro do Ritmo", "Rhythm Trail", "rastro", "Raro", {
	trail = trail(HOTPINK, CYAN, { sparkles = true }),
})

-- Neon / cyber ---------------------------------------------------------------------------
add("neon", "visor_neon", "Visor Neon", "Neon Visor", "rosto", "Raro", {
	p("Ellipsoid", { 0.74, 0.14, 0.1 }, { 0, 0.12, -0.54 }, CYAN, "Neon", nil, 0.1),
	p("Band", { 0.02, 0.04 }, { 0, 0.12, 0 }, { 40, 40, 60 }),
})
add(
	"neon",
	"oculos_pixel",
	"Óculos de Pixel",
	"Pixel Shades",
	"rosto",
	"Comum",
	glasses(BLACK, BLACK, "square", "SmoothPlastic")
)
add(
	"neon",
	"orelhas_neon",
	"Orelhas Neon",
	"Neon Ears",
	"cabeca",
	"Incomum",
	catEars({ 40, 40, 60 }, MAGENTA, nil)
)
add("neon", "moicano_neon", "Moicano Neon", "Neon Mohawk", "cabeca", "Epico", {
	p("Wedge", { 0.08, 0.3, 0.22 }, { 0, 0.62, -0.18 }, MAGENTA, "Neon", { 0, 180, 0 }),
	p("Wedge", { 0.08, 0.36, 0.22 }, { 0, 0.66, 0 }, CYAN, "Neon", { 0, 180, 0 }),
	p("Wedge", { 0.08, 0.3, 0.22 }, { 0, 0.62, 0.18 }, MAGENTA, "Neon", { 0, 180, 0 }),
})
add(
	"neon",
	"asas_digitais",
	"Asas Digitais",
	"Digital Wings",
	"costas",
	"Lendario",
	wings("neon", CYAN, MAGENTA)
)
add("neon", "corpo_grade_neon", "Grade Neon", "Neon Grid", "corpo", "Epico", {
	body = { color = { 30, 30, 50 } },
	parts = stripes({ 0.3, 0.1, -0.1, -0.3 }, 0.03, { CYAN, MAGENTA }, "Neon"),
})
add("neon", "efeito_pixels", "Pixels", "Pixels", "efeito", "Raro", {
	effect = effect({ CYAN, MAGENTA }, { rate = 6, size = 0.12, lightEmission = 1 }),
})
add("neon", "rastro_neon", "Rastro Neon", "Neon Trail", "rastro", "Incomum", {
	trail = trail(MAGENTA, CYAN),
})

-- Natureza -------------------------------------------------------------------------------
add(
	"natureza",
	"coroa_flores",
	"Coroa de Flores",
	"Flower Crown",
	"cabeca",
	"Incomum",
	join(
		{ p("VCylinder", { 0.66, 0.06, 0.66 }, { 0, 0.46, 0 }, GREEN, "Grass") },
		ring(6, 0.32, 0.5, "Ball", { 0.14 }, PINK, nil, 0),
		ring(6, 0.32, 0.52, "Ball", { 0.07 }, YELLOW, nil, 0)
	)
)
add(
	"natureza",
	"broto",
	"Broto",
	"Sprout",
	"cabeca",
	"Comum",
	topper({
		p("VCylinder", { 0.04, 0.2, 0.04 }, { 0, 0.58, 0 }, GREEN),
		p("Ellipsoid", { 0.22, 0.05, 0.12 }, { -0.1, 0.68, 0 }, LEAF, nil, { 0, 0, 25 }),
		p("Ellipsoid", { 0.22, 0.05, 0.12 }, { 0.1, 0.68, 0 }, LEAF, nil, { 0, 0, -25 }),
	})
)
add(
	"natureza",
	"chapeu_cogumelo",
	"Chapéu de Cogumelo",
	"Mushroom Cap",
	"cabeca",
	"Raro",
	join(
		{
			p("Ellipsoid", { 0.96, 0.42, 0.96 }, { 0, 0.52, 0 }, RED),
		},
		specks(0.1, { WHITE }, nil, 0),
		{
			p("Ball", { 0.14 }, { 0.2, 0.68, -0.15 }, WHITE),
			p("Ball", { 0.12 }, { -0.22, 0.66, 0.1 }, WHITE),
			p("Ball", { 0.1 }, { 0.05, 0.73, 0.22 }, WHITE),
			p("Ball", { 0.11 }, { -0.05, 0.72, -0.25 }, WHITE),
		}
	)
)
add(
	"natureza",
	"oculos_folha",
	"Óculos de Folha",
	"Leaf Glasses",
	"rosto",
	"Incomum",
	glasses(GREEN, LEAF, "round", "SmoothPlastic")
)
add(
	"natureza",
	"asas_borboleta",
	"Asas de Borboleta",
	"Butterfly Wings",
	"costas",
	"Epico",
	wings("borboleta", ORANGE, YELLOW)
)
add("natureza", "corpo_musgo", "Musgo", "Moss", "corpo", "Raro", {
	body = { color = { 110, 170, 90 }, material = "Grass" },
	parts = specks(0.14, { LEAF, GREEN }, "Grass", 6),
})
add("natureza", "efeito_folhas", "Folhas ao Vento", "Falling Leaves", "efeito", "Lendario", {
	effect = effect({ LEAF, { 240, 180, 60 }, GREEN }, {
		texture = SMOKE,
		rate = 3,
		size = 0.16,
		lightEmission = 0.1,
	}),
})
add("natureza", "rastro_petalas", "Rastro de Pétalas", "Petal Trail", "rastro", "Raro", {
	trail = trail(PASTEL_PINK, WHITE, { sparkles = true }),
})

-- Praia ----------------------------------------------------------------------------------
add(
	"praia",
	"oculos_sol",
	"Óculos de Sol",
	"Sunglasses",
	"rosto",
	"Comum",
	glasses(BLACK, { 20, 20, 30 }, "square", "SmoothPlastic")
)
add(
	"praia",
	"chapeu_praia",
	"Chapéu de Praia",
	"Beach Hat",
	"cabeca",
	"Incomum",
	strawHat({ 255, 230, 160 }, { 70, 180, 255 })
)
add(
	"praia",
	"estrela_mar",
	"Estrela-do-mar",
	"Starfish",
	"cabeca",
	"Comum",
	topper(
		join(
			ring(5, 0.12, 0.55, "Ellipsoid", { 0.22, 0.06, 0.1 }, { 255, 130, 90 }, nil, 0),
			{ p("Ball", { 0.14 }, { 0, 0.56, 0 }, { 255, 150, 100 }) }
		)
	)
)
add(
	"praia",
	"snorkel",
	"Snorkel",
	"Snorkel",
	"rosto",
	"Incomum",
	join(goggles(YELLOW, { 120, 220, 255 }, YELLOW), {
		p("VCylinder", { 0.07, 0.6, 0.07 }, { 0.44, 0.3, -0.3 }, YELLOW),
		p("ZCylinder", { 0.09, 0.09, 0.14 }, { 0.44, 0.62, -0.32 }, ORANGE),
	})
)
add("praia", "prancha_surf", "Prancha de Surfe", "Surfboard", "costas", "Raro", {
	p("Ellipsoid", { 0.36, 1.1, 0.06 }, { 0, 0.15, 0.66 }, { 80, 200, 255 }, nil, { 0, 0, 20 }),
	p("Ellipsoid", { 0.08, 1.0, 0.07 }, { 0, 0.15, 0.66 }, WHITE, nil, { 0, 0, 20 }),
})
add("praia", "corpo_boia", "Boia", "Swim Ring", "corpo", "Epico", {
	parts = {
		p("Band", { 0.16, 0.22 }, { 0, -0.28, 0 }, { 255, 90, 90 }),
		p("Band", { 0.17, 0.06 }, { 0, -0.28, 0 }, WHITE),
	},
})
add("praia", "efeito_bolhas", "Bolhinhas", "Bubbles", "efeito", "Raro", {
	effect = effect(
		{ { 200, 235, 255 }, WHITE },
		{ rate = 4, lightEmission = 0.3, speed = { 0.3, 0.6 } }
	),
})
add("praia", "rastro_onda", "Rastro de Onda", "Wave Trail", "rastro", "Epico", {
	trail = trail({ 60, 200, 255 }, WHITE, { sparkles = true, width = 0.6 }),
})

-- Esportes (genéricos, sem marca nem clube) ------------------------------------------------
add(
	"esportes",
	"bola_topo",
	"Bola",
	"Ball",
	"cabeca",
	"Comum",
	topper({
		p("Ball", { 0.36 }, { 0, 0.66, 0 }, WHITE),
		p("Ball", { 0.12 }, { 0, 0.72, -0.13 }, BLACK),
		p("Ball", { 0.1 }, { 0.13, 0.7, 0.04 }, BLACK),
		p("Ball", { 0.1 }, { -0.12, 0.72, 0.06 }, BLACK),
	})
)
add(
	"esportes",
	"bone_esportivo",
	"Boné Esportivo",
	"Sports Cap",
	"cabeca",
	"Incomum",
	cap(BLUE, WHITE)
)
add("esportes", "apito", "Apito", "Whistle", "rosto", "Comum", {
	p("Band", { 0.03, 0.03 }, { 0, -0.12, 0 }, RED, "Fabric"),
	p("ZCylinder", { 0.1, 0.1, 0.16 }, { 0.08, -0.2, -0.62 }, SILVER, "Metal"),
	p("Ball", { 0.12 }, { 0.08, -0.2, -0.55 }, SILVER, "Metal"),
})
add(
	"esportes",
	"medalha_ouro",
	"Medalha de Ouro",
	"Gold Medal",
	"rosto",
	"Epico",
	medal(BLUE, GOLD)
)
add("esportes", "chuteiras", "Chuteiras", "Cleats", "corpo", "Raro", {
	parts = {
		p("Ellipsoid", { 0.28, 0.14, 0.34 }, { -0.24, -0.46, -0.18 }, { 255, 90, 40 }),
		p("Ellipsoid", { 0.28, 0.14, 0.34 }, { 0.24, -0.46, -0.18 }, { 255, 90, 40 }),
		p("Block", { 0.2, 0.03, 0.04 }, { -0.24, -0.42, -0.3 }, WHITE),
		p("Block", { 0.2, 0.03, 0.04 }, { 0.24, -0.42, -0.3 }, WHITE),
	},
})
add("esportes", "trofeu_costas", "Troféu", "Trophy", "costas", "Lendario", {
	p("VCylinder", { 0.36, 0.3, 0.36 }, { 0, 0.18, 0.7 }, GOLD, "Foil"),
	p("Ball", { 0.12 }, { -0.21, 0.2, 0.7 }, GOLD, "Foil"),
	p("Ball", { 0.12 }, { 0.21, 0.2, 0.7 }, GOLD, "Foil"),
	p("VCylinder", { 0.08, 0.18, 0.08 }, { 0, -0.04, 0.7 }, GOLD, "Foil"),
	p("Block", { 0.3, 0.1, 0.24 }, { 0, -0.16, 0.7 }, BROWN, "Wood"),
})
add("esportes", "corpo_uniforme", "Uniforme Listrado", "Striped Jersey", "corpo", "Raro", {
	body = { color = { 255, 220, 60 } },
	parts = stripes({ 0.2, -0.05, -0.3 }, 0.09, { GREEN }),
})
add("esportes", "rastro_esportivo", "Rastro Veloz", "Speed Trail", "rastro", "Incomum", {
	trail = trail(YELLOW, GREEN, { lifetime = 0.5 }),
})

-- Festa / aniversário -----------------------------------------------------------------------
add(
	"aniversario",
	"chapeu_festa",
	"Chapéu de Festa",
	"Party Hat",
	"cabeca",
	"Comum",
	join(cone(HOTPINK, nil, YELLOW, 1.1), {
		p("Band", { 0.01, 0.04 }, { 0, 0.62, 0 }, YELLOW),
	})
)
add(
	"aniversario",
	"bolo_cabeca",
	"Bolinho com Vela",
	"Cupcake",
	"cabeca",
	"Raro",
	topper({
		p("VCylinder", { 0.36, 0.18, 0.36 }, { 0, 0.58, 0 }, { 230, 180, 110 }),
		p("Ball", { 0.4 }, { 0, 0.72, 0 }, PASTEL_PINK),
		p("VCylinder", { 0.05, 0.18, 0.05 }, { 0, 0.98, 0 }, PASTEL_BLUE),
		p("Ellipsoid", { 0.07, 0.11, 0.07 }, { 0, 1.12, 0 }, YELLOW, "Neon"),
	})
)
add("aniversario", "lingua_sogra", "Língua de Sogra", "Party Blower", "rosto", "Incomum", {
	p("ZCylinder", { 0.06, 0.06, 0.32 }, { 0, -0.1, -0.74 }, HOTPINK),
	p("ZCylinder", { 0.1, 0.1, 0.06 }, { 0, -0.1, -0.92 }, YELLOW),
})
add("aniversario", "balao_costas", "Balão", "Balloon", "costas", "Raro", balloon({ 255, 80, 120 }))
add("aniversario", "presente_costas", "Presente", "Gift Box", "costas", "Incomum", {
	p("Block", { 0.46, 0.46, 0.46 }, { 0, 0.05, 0.72 }, PASTEL_BLUE),
	p("Block", { 0.08, 0.47, 0.47 }, { 0, 0.05, 0.72 }, HOTPINK),
	p("Block", { 0.47, 0.47, 0.08 }, { 0, 0.05, 0.72 }, HOTPINK),
	p("Ellipsoid", { 0.2, 0.12, 0.08 }, { -0.08, 0.32, 0.72 }, HOTPINK, nil, { 0, 0, 20 }),
	p("Ellipsoid", { 0.2, 0.12, 0.08 }, { 0.08, 0.32, 0.72 }, HOTPINK, nil, { 0, 0, -20 }),
})
add("aniversario", "corpo_confeitado", "Cobertura de Bolo", "Frosting", "corpo", "Epico", {
	parts = join(
		{ p("Band", { 0.04, 0.12 }, { 0, 0.3, 0 }, PASTEL_PINK) },
		specks(0.05, { YELLOW, BLUE, LEAF, WHITE }, nil, 8)
	),
})
add("aniversario", "efeito_confete", "Confete", "Confetti", "efeito", "Lendario", {
	effect = effect(RAINBOW, { rate = 8, size = 0.12 }),
})
add("aniversario", "rastro_festa", "Rastro de Festa", "Party Trail", "rastro", "Incomum", {
	trail = trail(HOTPINK, YELLOW, { sparkles = true }),
})

-- Natal (sazonal) ---------------------------------------------------------------------------
add(
	"natal",
	"gorro_elfo",
	"Gorro de Elfo",
	"Elf Hat",
	"cabeca",
	"Incomum",
	join(cone(GREEN, nil, RED, 1.1), {
		p("VCylinder", { 0.66, 0.1, 0.66 }, { 0, 0.48, 0 }, RED, "Fabric"),
	})
)
add(
	"natal",
	"sino_dourado",
	"Sino Dourado",
	"Golden Bell",
	"cabeca",
	"Comum",
	topper({
		p("Ellipsoid", { 0.3, 0.3, 0.3 }, { 0, 0.66, 0 }, GOLD, "Foil"),
		p("VCylinder", { 0.34, 0.06, 0.34 }, { 0, 0.54, 0 }, GOLD, "Foil"),
		p("Ball", { 0.08 }, { 0, 0.5, 0 }, { 200, 150, 40 }),
		p("Ellipsoid", { 0.2, 0.1, 0.08 }, { -0.08, 0.84, 0 }, RED, nil, { 0, 0, 20 }),
		p("Ellipsoid", { 0.2, 0.1, 0.08 }, { 0.08, 0.84, 0 }, RED, nil, { 0, 0, -20 }),
	})
)
add(
	"natal",
	"oculos_floco",
	"Óculos Floco de Neve",
	"Snowflake Glasses",
	"rosto",
	"Incomum",
	glasses({ 170, 220, 255 }, WHITE, "star", "Neon")
)
add("natal", "bengala_doce", "Bengala Doce", "Candy Cane", "costas", "Raro", {
	p("VCylinder", { 0.1, 0.7, 0.1 }, { 0.22, 0.05, 0.66 }, WHITE, nil, { 0, 0, -15 }),
	p("VCylinder", { 0.11, 0.06, 0.11 }, { 0.2, 0.2, 0.66 }, RED, nil, { 0, 0, -15 }),
	p("VCylinder", { 0.11, 0.06, 0.11 }, { 0.24, -0.05, 0.66 }, RED, nil, { 0, 0, -15 }),
	p("VCylinder", { 0.11, 0.06, 0.11 }, { 0.27, -0.25, 0.66 }, RED, nil, { 0, 0, -15 }),
	p("Ellipsoid", { 0.28, 0.12, 0.12 }, { 0.08, 0.42, 0.66 }, RED, nil, { 0, 0, 20 }),
})
add("natal", "corpo_biscoito", "Biscoito de Gengibre", "Gingerbread", "corpo", "Epico", {
	body = { color = { 170, 110, 60 } },
	parts = join(stripes({ 0.32, -0.32 }, 0.04, { WHITE }), {
		p("Ball", { 0.08 }, surf(0, 0.0, 1), RED),
		p("Ball", { 0.08 }, surf(0, -0.15, 1), LEAF),
	}),
})
add("natal", "efeito_neve", "Flocos de Neve", "Snowflakes", "efeito", "Lendario", {
	effect = effect(
		{ WHITE, { 200, 230, 255 } },
		{ rate = 5, speed = { 0.2, 0.4 }, lifetime = { 1, 1.6 } }
	),
})
add("natal", "rastro_bengala", "Rastro Doce", "Candy Trail", "rastro", "Raro", {
	trail = trail(RED, WHITE),
})

-- Ano Novo (sazonal) --------------------------------------------------------------------------
add(
	"ano_novo",
	"cartola_brilho",
	"Cartola Brilhante",
	"Sparkly Top Hat",
	"cabeca",
	"Raro",
	topHat({ 30, 30, 40 }, GOLD, "Foil")
)
add(
	"ano_novo",
	"tiara_estrela",
	"Tiara de Estrela",
	"Star Tiara",
	"cabeca",
	"Incomum",
	tiara(SILVER, YELLOW)
)
add(
	"ano_novo",
	"oculos_festa",
	"Óculos de Festa",
	"Party Glasses",
	"rosto",
	"Incomum",
	glasses(GOLD, GOLD, "star", "Foil")
)
add(
	"ano_novo",
	"capa_lantejoula",
	"Capa de Lantejoulas",
	"Sequin Cape",
	"costas",
	"Epico",
	cape({ 230, 190, 80 }, SILVER, "Foil")
)
add("ano_novo", "corpo_dourado", "Banho de Ouro", "Gold Shine", "corpo", "Lendario", {
	body = { color = { 255, 210, 90 }, material = "Foil", reflectance = 0.3 },
	parts = specks(0.06, { WHITE }, "Neon", 6),
})
add("ano_novo", "efeito_fogos", "Fogos de Artifício", "Fireworks", "efeito", "Mitico", {
	effect = effect({ RED, YELLOW, CYAN, MAGENTA, LEAF }, {
		rate = 10,
		speed = { 1, 2 },
		lifetime = { 0.4, 0.8 },
		size = 0.16,
		lightEmission = 1,
	}),
})
add(
	"ano_novo",
	"rastro_confete_dourado",
	"Rastro de Confete Dourado",
	"Gold Confetti Trail",
	"rastro",
	"Raro",
	{
		trail = trail(GOLD, WHITE, { sparkles = true }),
	}
)

-- Halloween (sazonal) --------------------------------------------------------------------------
add(
	"halloween",
	"abobora_cabeca",
	"Aboborinha",
	"Little Pumpkin",
	"cabeca",
	"Comum",
	topper({
		p("Ellipsoid", { 0.42, 0.32, 0.42 }, { 0, 0.64, 0 }, ORANGE),
		p("Ellipsoid", { 0.12, 0.33, 0.44 }, { 0, 0.64, 0 }, { 230, 110, 20 }),
		p("VCylinder", { 0.06, 0.12, 0.06 }, { 0, 0.84, 0 }, GREEN),
		p("Wedge", { 0.02, 0.07, 0.07 }, { -0.08, 0.68, -0.21 }, BLACK, nil, { 0, 90, 0 }),
		p("Wedge", { 0.02, 0.07, 0.07 }, { 0.08, 0.68, -0.21 }, BLACK, nil, { 0, 90, 0 }),
	})
)
add(
	"halloween",
	"chapeu_bruxa",
	"Chapéu de Bruxa",
	"Witch Hat",
	"cabeca",
	"Incomum",
	join(cone({ 50, 30, 70 }, { 50, 30, 70 }, nil, 1.2), {
		p("VCylinder", { 0.58, 0.07, 0.58 }, { 0, 0.52, 0 }, { 140, 80, 210 }),
		p("Block", { 0.1, 0.1, 0.03 }, { 0, 0.52, -0.3 }, GOLD, "Foil"),
	})
)
add(
	"halloween",
	"morcego_cabeca",
	"Morceguinho",
	"Little Bat",
	"cabeca",
	"Raro",
	topper({
		p("Ball", { 0.24 }, { 0, 0.68, 0 }, { 60, 40, 80 }),
		p("Wedge", { 0.03, 0.18, 0.3 }, { -0.22, 0.7, 0 }, { 60, 40, 80 }, nil, { 0, 90, 20 }),
		p("Wedge", { 0.03, 0.18, 0.3 }, { 0.22, 0.7, 0 }, { 60, 40, 80 }, nil, { 0, -90, -20 }),
		p("Ball", { 0.05 }, { -0.05, 0.71, -0.11 }, YELLOW, "Neon"),
		p("Ball", { 0.05 }, { 0.05, 0.71, -0.11 }, YELLOW, "Neon"),
	})
)
add(
	"halloween",
	"mascara_fantasminha",
	"Máscara de Fantasminha",
	"Ghost Mask",
	"rosto",
	"Incomum",
	{
		p("Ellipsoid", { 0.7, 0.4, 0.1 }, { 0, 0.08, -0.55 }, WHITE, nil, nil, 0.1),
		p("Ellipsoid", { 0.12, 0.16, 0.04 }, { -0.14, 0.12, -0.61 }, BLACK),
		p("Ellipsoid", { 0.12, 0.16, 0.04 }, { 0.14, 0.12, -0.61 }, BLACK),
	}
)
add(
	"halloween",
	"capa_vampiro",
	"Capa de Vampiro",
	"Vampire Cape",
	"costas",
	"Epico",
	join(cape(BLACK, RED, "Fabric"), {
		p("Wedge", { 0.9, 0.22, 0.06 }, { 0, 0.32, 0.6 }, RED, "Fabric", { 0, 180, 0 }),
	})
)
add("halloween", "corpo_abobora", "Abóbora", "Pumpkin", "corpo", "Raro", {
	body = { color = ORANGE },
	parts = {
		p("Ellipsoid", { 0.1, 0.96, 0.06 }, surf(0, 0, 0.99), { 220, 100, 20 }, nil, face(0)),
		p("Ellipsoid", { 0.1, 0.96, 0.06 }, surf(60, 0, 0.99), { 220, 100, 20 }, nil, face(60)),
		p("Ellipsoid", { 0.1, 0.96, 0.06 }, surf(-60, 0, 0.99), { 220, 100, 20 }, nil, face(-60)),
		p("Ellipsoid", { 0.1, 0.96, 0.06 }, surf(120, 0, 0.99), { 220, 100, 20 }, nil, face(120)),
		p("Ellipsoid", { 0.1, 0.96, 0.06 }, surf(-120, 0, 0.99), { 220, 100, 20 }, nil, face(-120)),
		p("VCylinder", { 0.08, 0.12, 0.08 }, { 0, 0.54, 0 }, GREEN),
	},
})
add("halloween", "efeito_morcegos", "Revoada Sombria", "Spooky Swirl", "efeito", "Lendario", {
	effect = effect({ { 120, 60, 170 }, { 40, 30, 50 } }, {
		texture = SMOKE,
		rate = 4,
		size = 0.24,
		lightEmission = 0.2,
	}),
})
add("halloween", "rastro_fantasma", "Rastro Fantasma", "Ghost Trail", "rastro", "Incomum", {
	trail = trail({ 200, 255, 220 }, { 120, 100, 170 }),
})

-- Namorados (sazonal) --------------------------------------------------------------------------
add(
	"namorados",
	"tiara_coracoes",
	"Tiara de Corações",
	"Heart Headband",
	"cabeca",
	"Raro",
	join(
		{
			headband(RED, 0.36),
		},
		pair(p("Ball", { 0.14 }, { 0.2, 0.62, 0 }, HOTPINK)),
		pair(p("VCylinder", { 0.03, 0.22, 0.03 }, { 0.17, 0.5, 0 }, RED, nil, { 0, 0, -12 }))
	)
)
add(
	"namorados",
	"coroa_rosas",
	"Coroa de Rosas",
	"Rose Crown",
	"cabeca",
	"Epico",
	join(
		{ p("VCylinder", { 0.66, 0.06, 0.66 }, { 0, 0.46, 0 }, GREEN, "Grass") },
		ring(7, 0.32, 0.52, "Ball", { 0.15 }, RED, nil, 0)
	)
)
add(
	"namorados",
	"bochechas_coracao",
	"Bochechas de Coração",
	"Heart Cheeks",
	"rosto",
	"Comum",
	join(
		pair(p("Ball", { 0.08 }, { 0.3, 0.0, -0.5 }, HOTPINK)),
		pair(p("Ball", { 0.08 }, { 0.36, 0.0, -0.46 }, HOTPINK)),
		pair(p("Block", { 0.08, 0.08, 0.04 }, { 0.33, -0.04, -0.49 }, HOTPINK, nil, { 0, -34, 45 }))
	)
)
add(
	"namorados",
	"asas_cupido",
	"Asas de Cupido",
	"Cupid Wings",
	"costas",
	"Epico",
	wings("anjo", WHITE, PASTEL_PINK)
)
add("namorados", "corpo_coracoes", "Estampa de Corações", "Heart Print", "corpo", "Raro", {
	body = { color = PASTEL_PINK },
	parts = specks(0.12, { HOTPINK, RED }),
})
add("namorados", "efeito_coracoes", "Corações no Ar", "Floating Hearts", "efeito", "Lendario", {
	effect = effect({ HOTPINK, RED, PINK }, { rate = 4, size = 0.18 }),
})
add("namorados", "rastro_rosa", "Rastro Rosa", "Rose Trail", "rastro", "Incomum", {
	trail = trail(RED, PINK),
})

-- Páscoa (sazonal) ------------------------------------------------------------------------------
add(
	"pascoa",
	"orelhas_pascoa",
	"Orelhas de Páscoa",
	"Easter Ears",
	"cabeca",
	"Incomum",
	join(bunnyEars(PASTEL_YELLOW, PASTEL_PINK), bow(PASTEL_BLUE, WHITE, 0.5))
)
add("pascoa", "casca_ovo", "Casca de Ovo", "Eggshell", "cabeca", "Comum", {
	p("Ellipsoid", { 0.7, 0.36, 0.7 }, { 0, 0.52, 0 }, PASTEL_YELLOW),
	p("Wedge", { 0.7, 0.1, 0.12 }, { 0, 0.36, 0 }, PASTEL_YELLOW, nil, { 0, 0, 180 }),
})
add(
	"pascoa",
	"focinho_coelho",
	"Focinho de Coelho",
	"Bunny Nose",
	"rosto",
	"Comum",
	join(
		{
			p("Ball", { 0.1 }, { 0, 0.0, -0.6 }, PINK),
		},
		pair(
			p(
				"Block",
				{ 0.24, 0.015, 0.015 },
				{ 0.18, -0.02, -0.58 },
				{ 90, 90, 100 },
				nil,
				{ 0, 0, 8 }
			)
		)
	)
)
add("pascoa", "cesta_ovos", "Cesta de Ovos", "Egg Basket", "costas", "Raro", {
	p("VCylinder", { 0.52, 0.3, 0.52 }, { 0, -0.02, 0.7 }, { 200, 160, 90 }, "Fabric"),
	p("Ellipsoid", { 0.16, 0.2, 0.16 }, { -0.12, 0.18, 0.7 }, PASTEL_PINK),
	p("Ellipsoid", { 0.16, 0.2, 0.16 }, { 0.12, 0.18, 0.66 }, PASTEL_BLUE),
	p("Ellipsoid", { 0.16, 0.2, 0.16 }, { 0, 0.2, 0.8 }, PASTEL_GREEN),
	p("Block", { 0.04, 0.3, 0.04 }, { -0.22, 0.28, 0.7 }, { 170, 130, 70 }),
	p("Block", { 0.04, 0.3, 0.04 }, { 0.22, 0.28, 0.7 }, { 170, 130, 70 }),
	p("Block", { 0.48, 0.04, 0.04 }, { 0, 0.43, 0.7 }, { 170, 130, 70 }),
})
add("pascoa", "corpo_ovo_pintado", "Ovo Pintado", "Painted Egg", "corpo", "Epico", {
	body = { color = PASTEL_BLUE },
	parts = stripes(
		{ 0.28, 0.08, -0.12, -0.32 },
		0.07,
		{ PASTEL_PINK, PASTEL_YELLOW, PASTEL_GREEN }
	),
})
add("pascoa", "efeito_confete_pastel", "Confete Pastel", "Pastel Confetti", "efeito", "Raro", {
	effect = effect(
		{ PASTEL_PINK, PASTEL_BLUE, PASTEL_YELLOW, PASTEL_GREEN },
		{ rate = 6, size = 0.12 }
	),
})
add("pascoa", "rastro_pastel", "Rastro Pastel", "Pastel Trail", "rastro", "Lendario", {
	trail = trail(PASTEL_PINK, PASTEL_BLUE, { sparkles = true, lifetime = 0.9 }),
})

-- Carnaval (sazonal) -------------------------------------------------------------------------------
add("carnaval", "mascara_carnaval", "Máscara de Carnaval", "Carnival Mask", "rosto", "Incomum", {
	p("Ellipsoid", { 0.76, 0.22, 0.08 }, { 0, 0.12, -0.55 }, MAGENTA, "Foil"),
	p("Ellipsoid", { 0.14, 0.1, 0.04 }, { -0.16, 0.12, -0.6 }, BLACK),
	p("Ellipsoid", { 0.14, 0.1, 0.04 }, { 0.16, 0.12, -0.6 }, BLACK),
	p("Wedge", { 0.04, 0.3, 0.14 }, { 0.36, 0.3, -0.45 }, YELLOW, nil, { 0, 90, -20 }),
})
add(
	"carnaval",
	"tiara_plumas",
	"Tiara de Plumas",
	"Feather Tiara",
	"cabeca",
	"Raro",
	join({
		headband(GOLD, 0.34),
	}, {
		p("Ellipsoid", { 0.12, 0.5, 0.05 }, { 0, 0.78, -0.12 }, MAGENTA, nil, nil),
		p("Ellipsoid", { 0.12, 0.44, 0.05 }, { -0.16, 0.74, -0.08 }, CYAN, nil, { 0, 0, 20 }),
		p("Ellipsoid", { 0.12, 0.44, 0.05 }, { 0.16, 0.74, -0.08 }, YELLOW, nil, { 0, 0, -20 }),
	})
)
add(
	"carnaval",
	"confete_cabeca",
	"Chuva de Confete",
	"Confetti Topper",
	"cabeca",
	"Comum",
	topper(
		join(
			ring(6, 0.18, 0.56, "Block", { 0.06, 0.06, 0.02 }, MAGENTA, nil, 0),
			ring(6, 0.1, 0.62, "Block", { 0.06, 0.06, 0.02 }, YELLOW, nil, 30)
		)
	)
)
add("carnaval", "sombrinha_frevo", "Sombrinha Colorida", "Colorful Umbrella", "costas", "Epico", {
	p("VCylinder", { 0.03, 0.9, 0.03 }, { 0.3, 0.6, 0.5 }, BLACK),
	p("Ellipsoid", { 0.8, 0.22, 0.8 }, { 0.3, 1.08, 0.5 }, RED),
	p("Ellipsoid", { 0.6, 0.24, 0.6 }, { 0.3, 1.1, 0.5 }, YELLOW),
	p("Ellipsoid", { 0.4, 0.26, 0.4 }, { 0.3, 1.12, 0.5 }, LEAF),
	p("Ellipsoid", { 0.2, 0.28, 0.2 }, { 0.3, 1.14, 0.5 }, BLUE),
})
add("carnaval", "corpo_lantejoulas", "Lantejoulas", "Sequins", "corpo", "Epico", {
	parts = specks(0.08, { MAGENTA, CYAN, YELLOW, LEAF }, "Neon"),
})
add("carnaval", "efeito_serpentina", "Serpentina", "Streamers", "efeito", "Raro", {
	effect = effect(RAINBOW, { rate = 6, size = 0.14, speed = { 0.6, 1.2 } }),
})
add("carnaval", "rastro_carnaval", "Rastro de Carnaval", "Carnival Trail", "rastro", "Lendario", {
	trail = trail(MAGENTA, YELLOW, { rainbow = true, sparkles = true }),
})

-- Festa Junina (sazonal) ------------------------------------------------------------------------------
add(
	"junina",
	"chapeu_palha",
	"Chapéu de Palha",
	"Straw Hat",
	"cabeca",
	"Comum",
	join(strawHat({ 235, 205, 120 }, RED), {
		p("Wedge", { 0.04, 0.1, 0.1 }, { 0.22, 0.6, -0.2 }, YELLOW, nil, { 0, 90, 0 }),
	})
)
add(
	"junina",
	"milho_cabeca",
	"Espiga de Milho",
	"Corn Cob",
	"cabeca",
	"Incomum",
	topper({
		p("Ellipsoid", { 0.2, 0.44, 0.2 }, { 0, 0.74, 0 }, YELLOW),
		p("Ellipsoid", { 0.1, 0.4, 0.2 }, { -0.1, 0.68, 0 }, LEAF, nil, { 0, 0, 20 }),
		p("Ellipsoid", { 0.1, 0.4, 0.2 }, { 0.1, 0.68, 0 }, LEAF, nil, { 0, 0, -20 }),
	})
)
add("junina", "lenco_xadrez", "Lenço Xadrez", "Plaid Scarf", "rosto", "Incomum", scarf(RED, WHITE))
add(
	"junina",
	"bigode_festa",
	"Bigodinho Pintado",
	"Painted Mustache",
	"rosto",
	"Comum",
	join(
		pair(p("Ellipsoid", { 0.2, 0.06, 0.04 }, { 0.1, -0.08, -0.58 }, BLACK, nil, { 0, 0, -15 })),
		specks(0.03, { BROWN }, nil, 3)
	)
)
add(
	"junina",
	"bandeirinhas",
	"Bandeirinhas",
	"Bunting Flags",
	"costas",
	"Epico",
	join(
		{
			p("Block", { 1.0, 0.02, 0.02 }, { 0, 0.36, 0.56 }, BLACK),
		},
		(function(): { Part }
			local list: { Part } = {}
			for index = 1, 5 do
				local x = -0.4 + (index - 1) * 0.2
				table.insert(
					list,
					p(
						"Wedge",
						{ 0.02, 0.16, 0.14 },
						{ x, 0.28, 0.57 },
						RAINBOW[index],
						nil,
						{ 0, 90, 180 }
					)
				)
			end
			return list
		end)()
	)
)
add("junina", "corpo_xadrez", "Xadrez Caipira", "Country Plaid", "corpo", "Raro", {
	body = { color = { 230, 70, 60 } },
	parts = join(stripes({ 0.3, 0.1, -0.1, -0.3 }, 0.04, { WHITE }), {
		p("Ellipsoid", { 0.05, 0.98, 0.04 }, surf(0, 0, 1), WHITE, nil, face(0)),
		p("Ellipsoid", { 0.05, 0.98, 0.04 }, surf(90, 0, 1), WHITE, nil, face(90)),
		p("Ellipsoid", { 0.05, 0.98, 0.04 }, surf(-90, 0, 1), WHITE, nil, face(-90)),
		p("Ellipsoid", { 0.05, 0.98, 0.04 }, surf(180, 0, 1), WHITE, nil, face(180)),
	}),
})
add("junina", "efeito_fagulhas", "Fagulhas de Fogueira", "Bonfire Sparks", "efeito", "Raro", {
	effect = effect({ ORANGE, YELLOW }, {
		texture = FIRE,
		rate = 5,
		size = 0.12,
		speed = { 0.6, 1.2 },
		lightEmission = 1,
	}),
})
add(
	"junina",
	"rastro_bandeirinhas",
	"Rastro de Bandeirinhas",
	"Bunting Trail",
	"rastro",
	"Lendario",
	{
		trail = trail(RED, YELLOW, { rainbow = true }),
	}
)

return items
