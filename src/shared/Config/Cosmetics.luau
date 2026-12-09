--!strict

-- Cosméticos de slime. Zero efeito em atributo, renda, captura ou luta.
-- Cada slime equipa até um item por slot: cabeca, rosto, costas, rastro.
--
-- Preço:
--   coins > 0          → compra com moedas do jogo na loja.
--   productKey ~= ""   → Developer Product (Robux) em DevProducts.luau (id placeholder).
--                        Rodada 8 (regra de ouro): todo item de Robux também tem
--                        `coins` > 0 (sai de graça jogando, só que mais caro).
--   source "chefe"     → só cai de chefe (não se vende).
--   source "drop"      → só cai de luta comum (não se vende).
--
-- Modelo: peças em "espaço de slime unitário". O corpo é um elipsoide de
-- 1,2 × 1 × 1,2 centrado na origem (topo em y = 0,5) e a frente é -Z.
-- O SlimeModel escala tudo pelo tamanho do slime.
--
-- Formas: Ball (size[1] = diâmetro), Block, Ellipsoid, VCylinder {diâmetro,
-- altura, diâmetro}, ZCylinder {diâmetro, diâmetro, profundidade}, Wedge.
-- rot em graus (X, Y, Z). Rastro usa `trail` em vez de peças.

export type CosmeticPart = {
	shape: string,
	size: { number },
	offset: { number },
	color: { number },
	material: string?,
	rot: { number }?,
	transparency: number?,
}

export type CosmeticTrail = {
	color0: { number },
	color1: { number },
	rainbow: boolean?,
	lifetime: number,
	width: number,
	sparkles: boolean?,
}

export type CosmeticDef = {
	id: string,
	displayName: string,
	slot: string,
	source: string,
	coins: number,
	productKey: string,
	-- Preço só para mostrar (placeholder até criar o produto de verdade).
	robuxLabel: number,
	parts: { CosmeticPart },
	trail: CosmeticTrail?,
	description: string,
}

local GOLD = { 255, 200, 60 }
local BLACK = { 30, 30, 36 }
local WHITE = { 245, 245, 250 }

local function part(
	shape: string,
	size: { number },
	offset: { number },
	color: { number },
	material: string?,
	rot: { number }?,
	transparency: number?
): CosmeticPart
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

-- Pontas em círculo (coroa, auréola).
local function ring(
	count: number,
	radius: number,
	y: number,
	shape: string,
	size: { number },
	color: { number },
	material: string?,
	rot: { number }?
): { CosmeticPart }
	local list: { CosmeticPart } = {}
	for index = 1, count do
		local angle = (index - 1) / count * math.pi * 2
		local spin = rot or { 0, 0, 0 }
		table.insert(
			list,
			part(
				shape,
				size,
				{ math.cos(angle) * radius, y, math.sin(angle) * radius },
				color,
				material,
				{ spin[1], spin[2] - math.deg(angle), spin[3] }
			)
		)
	end
	return list
end

local function join(...: { CosmeticPart }): { CosmeticPart }
	local all: { CosmeticPart } = {}
	for _, list in { ... } do
		for _, item in list do
			table.insert(all, item)
		end
	end
	return all
end

local function item(def: any): CosmeticDef
	def.coins = def.coins or 0
	def.productKey = def.productKey or ""
	def.robuxLabel = def.robuxLabel or 0
	def.parts = def.parts or {}
	def.description = def.description or ""
	return def
end

local Cosmetics: { CosmeticDef } = {
	-- Cabeça ----------------------------------------------------------------
	item({
		id = "cartola",
		displayName = "Cartola",
		slot = "cabeca",
		source = "loja",
		coins = 300,
		description = "Elegância de cientista-chefe.",
		parts = {
			part("VCylinder", { 0.8, 0.06, 0.8 }, { 0, 0.46, 0 }, BLACK),
			part("VCylinder", { 0.5, 0.5, 0.5 }, { 0, 0.72, 0 }, BLACK),
			part("VCylinder", { 0.52, 0.08, 0.52 }, { 0, 0.52, 0 }, { 200, 40, 50 }),
		},
	}),
	item({
		id = "laco_rosa",
		displayName = "Laço Rosa",
		slot = "cabeca",
		source = "loja",
		coins = 150,
		description = "Um laço fofo no topo.",
		parts = {
			part("Ellipsoid", { 0.32, 0.22, 0.12 }, { -0.17, 0.5, 0 }, { 255, 120, 180 }, nil, {
				0,
				0,
				20,
			}),
			part("Ellipsoid", { 0.32, 0.22, 0.12 }, { 0.17, 0.5, 0 }, { 255, 120, 180 }, nil, {
				0,
				0,
				-20,
			}),
			part("Ball", { 0.14 }, { 0, 0.5, 0 }, { 230, 80, 150 }),
		},
	}),
	item({
		id = "aureola",
		displayName = "Auréola",
		slot = "cabeca",
		source = "loja",
		coins = 600,
		description = "Brilha em cima da cabeça.",
		parts = ring(10, 0.3, 0.85, "Ball", { 0.1 }, { 255, 240, 150 }, "Neon"),
	}),
	item({
		id = "coroa_dourada",
		displayName = "Coroa Dourada",
		slot = "cabeca",
		source = "robux",
		productKey = "cosm_coroa_dourada",
		coins = 40000,
		robuxLabel = 99,
		description = "Coroa de ouro com joias.",
		parts = join({
			part("VCylinder", { 0.62, 0.14, 0.62 }, { 0, 0.53, 0 }, GOLD, "Foil"),
			part("Ball", { 0.1 }, { 0, 0.55, -0.31 }, { 220, 40, 60 }, "Neon"),
		}, ring(5, 0.27, 0.68, "Wedge", { 0.08, 0.2, 0.12 }, GOLD, "Foil")),
	}),
	item({
		id = "chapeu_mago",
		displayName = "Chapéu de Mago",
		slot = "cabeca",
		source = "robux",
		productKey = "cosm_chapeu_mago",
		coins = 25000,
		robuxLabel = 79,
		description = "Chapéu pontudo com estrela.",
		parts = {
			part("VCylinder", { 0.9, 0.05, 0.9 }, { 0, 0.46, 0 }, { 90, 60, 170 }),
			part("VCylinder", { 0.55, 0.18, 0.55 }, { 0, 0.57, 0 }, { 90, 60, 170 }),
			part("VCylinder", { 0.42, 0.18, 0.42 }, { 0, 0.74, 0 }, { 100, 70, 185 }),
			part("VCylinder", { 0.28, 0.18, 0.28 }, { 0.02, 0.9, 0 }, { 110, 80, 200 }),
			part("VCylinder", { 0.14, 0.16, 0.14 }, { 0.05, 1.04, 0 }, { 120, 90, 215 }),
			part("Ball", { 0.14 }, { 0, 0.66, -0.25 }, { 255, 230, 90 }, "Neon"),
		},
	}),
	item({
		id = "folhinha",
		displayName = "Folhinha",
		slot = "cabeca",
		source = "drop",
		description = "Cai dos selvagens da Clareira.",
		parts = {
			part("Ellipsoid", { 0.32, 0.06, 0.18 }, { 0.12, 0.6, 0 }, { 90, 190, 80 }, nil, {
				0,
				0,
				25,
			}),
			part("Block", { 0.04, 0.18, 0.04 }, { 0, 0.54, 0 }, { 80, 120, 50 }),
		},
	}),
	-- Rosto -----------------------------------------------------------------
	item({
		id = "oculos_redondos",
		displayName = "Óculos Redondos",
		slot = "rosto",
		source = "loja",
		coins = 200,
		description = "Para ler relatórios de mutação.",
		parts = {
			part("ZCylinder", { 0.26, 0.26, 0.04 }, { -0.2, 0.1, -0.56 }, BLACK, "Glass", nil, 0.3),
			part("ZCylinder", { 0.26, 0.26, 0.04 }, { 0.2, 0.1, -0.56 }, BLACK, "Glass", nil, 0.3),
			part("Block", { 0.16, 0.03, 0.03 }, { 0, 0.12, -0.57 }, BLACK),
		},
	}),
	item({
		id = "bigode",
		displayName = "Bigode Chique",
		slot = "rosto",
		source = "loja",
		coins = 120,
		description = "Um bigode que impõe respeito.",
		parts = {
			part("Ellipsoid", { 0.26, 0.08, 0.06 }, { -0.12, -0.08, -0.58 }, { 70, 45, 30 }, nil, {
				0,
				0,
				15,
			}),
			part("Ellipsoid", { 0.26, 0.08, 0.06 }, { 0.12, -0.08, -0.58 }, { 70, 45, 30 }, nil, {
				0,
				0,
				-15,
			}),
		},
	}),
	item({
		id = "oculos_estrela",
		displayName = "Óculos Estrela",
		slot = "rosto",
		source = "robux",
		productKey = "cosm_oculos_estrela",
		coins = 15000,
		robuxLabel = 49,
		description = "Óculos de estrela que brilham.",
		parts = {
			part("Block", { 0.22, 0.22, 0.03 }, { -0.2, 0.1, -0.57 }, { 255, 220, 60 }, "Neon", {
				0,
				0,
				45,
			}),
			part("Block", { 0.22, 0.22, 0.03 }, { -0.2, 0.1, -0.57 }, { 255, 220, 60 }, "Neon"),
			part("Block", { 0.22, 0.22, 0.03 }, { 0.2, 0.1, -0.57 }, { 255, 220, 60 }, "Neon", {
				0,
				0,
				45,
			}),
			part("Block", { 0.22, 0.22, 0.03 }, { 0.2, 0.1, -0.57 }, { 255, 220, 60 }, "Neon"),
		},
	}),
	-- Costas ----------------------------------------------------------------
	item({
		id = "capa_heroi",
		displayName = "Capa de Herói",
		slot = "costas",
		source = "loja",
		coins = 400,
		description = "Capa vermelha esvoaçante.",
		parts = {
			part("Block", { 0.9, 0.85, 0.04 }, { 0, -0.05, 0.6 }, { 210, 40, 50 }, "Fabric", {
				-12,
				0,
				0,
			}),
			part("Ball", { 0.1 }, { 0, 0.32, 0.55 }, GOLD, "Foil"),
		},
	}),
	-- Rodada 10: vem no Pacote Inicial Direto; também sai por moedas (regra de ouro).
	item({
		id = "mochila_frascos",
		displayName = "Mochila de Frascos",
		slot = "costas",
		source = "robux",
		productKey = "pacote_inicial_direto",
		coins = 20000,
		robuxLabel = 79,
		description = "Mochila de cientista com dois frascos brilhantes.",
		parts = {
			part("Block", { 0.55, 0.5, 0.22 }, { 0, 0.02, 0.62 }, { 120, 80, 50 }, "Fabric"),
			part("VCylinder", { 0.14, 0.3, 0.14 }, { -0.16, 0.36, 0.66 }, { 90, 255, 160 }, "Neon"),
			part("VCylinder", { 0.14, 0.3, 0.14 }, { 0.16, 0.36, 0.66 }, { 120, 180, 255 }, "Neon"),
			part("Block", { 0.5, 0.06, 0.24 }, { 0, -0.1, 0.62 }, GOLD, "Foil"),
		},
	}),
	item({
		id = "asas_morcego",
		displayName = "Asas de Morcego",
		slot = "costas",
		source = "loja",
		coins = 500,
		description = "Asas pontudas e sombrias.",
		parts = {
			part("Wedge", { 0.04, 0.45, 0.6 }, { -0.55, 0.2, 0.35 }, { 60, 40, 80 }, nil, {
				0,
				-35,
				15,
			}),
			part("Wedge", { 0.04, 0.45, 0.6 }, { 0.55, 0.2, 0.35 }, { 60, 40, 80 }, nil, {
				0,
				35,
				-15,
			}),
		},
	}),
	item({
		id = "asas_anjo",
		displayName = "Asas de Anjo",
		slot = "costas",
		source = "robux",
		productKey = "cosm_asas_anjo",
		coins = 40000,
		robuxLabel = 99,
		description = "Asas brancas e macias.",
		parts = {
			part(
				"Ellipsoid",
				{ 0.08, 0.5, 0.75 },
				{ -0.55, 0.22, 0.4 },
				WHITE,
				nil,
				{ 0, -30, 20 }
			),
			part("Ellipsoid", { 0.08, 0.5, 0.75 }, { 0.55, 0.22, 0.4 }, WHITE, nil, { 0, 30, -20 }),
			part(
				"Ellipsoid",
				{ 0.06, 0.32, 0.5 },
				{ -0.62, 0.05, 0.45 },
				WHITE,
				nil,
				{ 0, -40, 30 }
			),
			part(
				"Ellipsoid",
				{ 0.06, 0.32, 0.5 },
				{ 0.62, 0.05, 0.45 },
				WHITE,
				nil,
				{ 0, 40, -30 }
			),
		},
	}),
	-- Rastro ----------------------------------------------------------------
	item({
		id = "rastro_brilho",
		displayName = "Rastro de Brilho",
		slot = "rastro",
		source = "loja",
		coins = 350,
		description = "Deixa um rastro azul cintilante.",
		trail = {
			color0 = { 170, 230, 255 },
			color1 = { 255, 255, 255 },
			lifetime = 0.6,
			width = 0.5,
			sparkles = true,
		},
	}),
	item({
		id = "rastro_arcoiris",
		displayName = "Rastro Arco-íris",
		slot = "rastro",
		source = "robux",
		productKey = "cosm_rastro_arcoiris",
		coins = 50000,
		robuxLabel = 129,
		description = "Um arco-íris por onde passa.",
		trail = {
			color0 = { 255, 80, 80 },
			color1 = { 120, 80, 255 },
			rainbow = true,
			lifetime = 0.8,
			width = 0.6,
		},
	}),
	-- Só de chefe -------------------------------------------------------------
	item({
		id = "coroa_magma",
		displayName = "Coroa de Magma",
		slot = "cabeca",
		source = "chefe",
		description = "Cai do Rei Magma, no Vulcão.",
		parts = join({
			part("VCylinder", { 0.66, 0.16, 0.66 }, { 0, 0.53, 0 }, { 60, 40, 40 }, "Basalt"),
		}, ring(6, 0.28, 0.7, "Wedge", { 0.09, 0.24, 0.12 }, { 255, 110, 30 }, "Neon")),
	}),
	item({
		id = "chifres_magma",
		displayName = "Chifres de Magma",
		slot = "rosto",
		source = "chefe",
		description = "Cai do Rei Magma, no Vulcão.",
		parts = {
			part("Wedge", { 0.1, 0.35, 0.18 }, { -0.36, 0.42, -0.1 }, { 80, 50, 40 }, "Basalt", {
				0,
				0,
				25,
			}),
			part("Wedge", { 0.1, 0.35, 0.18 }, { 0.36, 0.42, -0.1 }, { 80, 50, 40 }, "Basalt", {
				0,
				0,
				-25,
			}),
		},
	}),
	item({
		id = "chapeu_vitoria_regia",
		displayName = "Chapéu Vitória-régia",
		slot = "cabeca",
		source = "chefe",
		description = "Cai da Matriarca do Lodo, no Pântano.",
		parts = {
			part("VCylinder", { 0.95, 0.05, 0.95 }, { 0, 0.47, 0 }, { 70, 160, 80 }, "Grass"),
			part("Ball", { 0.16 }, { 0.12, 0.55, 0.05 }, { 255, 140, 200 }),
			part("Ball", { 0.12 }, { -0.1, 0.53, -0.12 }, { 255, 190, 230 }),
			part("Ball", { 0.08 }, { 0.12, 0.62, 0.05 }, { 255, 230, 120 }, "Neon"),
		},
	}),
	item({
		id = "elmo_cristal",
		displayName = "Elmo de Cristal",
		slot = "cabeca",
		source = "chefe",
		description = "Cai do Guardião da Caverna.",
		parts = {
			part("Ellipsoid", { 0.9, 0.4, 0.9 }, { 0, 0.4, 0 }, { 120, 120, 130 }, "Slate"),
			part("Wedge", { 0.12, 0.4, 0.2 }, { -0.3, 0.68, 0 }, { 150, 220, 255 }, "Glass", {
				0,
				0,
				20,
			}, 0.2),
			part("Wedge", { 0.12, 0.4, 0.2 }, { 0.3, 0.68, 0 }, { 150, 220, 255 }, "Glass", {
				0,
				0,
				-20,
			}, 0.2),
			part("Wedge", { 0.14, 0.5, 0.2 }, { 0, 0.75, 0 }, { 190, 240, 255 }, "Neon"),
		},
	}),
	item({
		id = "armadura_pedra",
		displayName = "Armadura de Pedra",
		slot = "costas",
		source = "chefe",
		description = "Cai do Guardião da Caverna.",
		parts = {
			part("VCylinder", { 1.28, 0.2, 1.28 }, { 0, -0.05, 0 }, { 110, 105, 100 }, "Slate"),
			part("Block", { 0.3, 0.2, 0.4 }, { -0.6, 0.15, 0 }, { 130, 125, 120 }, "Slate", {
				0,
				0,
				20,
			}),
			part("Block", { 0.3, 0.2, 0.4 }, { 0.6, 0.15, 0 }, { 130, 125, 120 }, "Slate", {
				0,
				0,
				-20,
			}),
		},
	}),
}

-- Rodada 6: recompensas (source "recompensa"; não se vendem nem caem em luta).
-- Um rastro por elemento ao completar o elemento na Slimedex, a coroa da
-- Slimedex completa, a capa do 7º dia de login e a faixa VIP.
local ELEMENT_TRAILS: { any } = {
	{ "Normal", "Normal", { 214, 214, 200 } },
	{ "Fogo", "Fogo", { 255, 120, 70 } },
	{ "Agua", "Água", { 80, 160, 255 } },
	{ "Planta", "Planta", { 110, 210, 100 } },
	{ "Eletrico", "Elétrico", { 255, 220, 60 } },
	{ "Gelo", "Gelo", { 170, 235, 255 } },
	{ "Lutador", "Lutador", { 200, 90, 70 } },
	{ "Veneno", "Veneno", { 170, 90, 210 } },
	{ "Terra", "Terra", { 200, 160, 90 } },
	{ "Voador", "Voador", { 170, 190, 255 } },
	{ "Psiquico", "Psíquico", { 255, 110, 170 } },
	{ "Inseto", "Inseto", { 170, 200, 60 } },
	{ "Pedra", "Pedra", { 160, 140, 110 } },
	{ "Fantasma", "Fantasma", { 120, 100, 170 } },
	{ "Dragao", "Dragão", { 110, 80, 230 } },
	{ "Sombrio", "Sombrio", { 90, 80, 90 } },
	{ "Metal", "Metal", { 180, 185, 200 } },
	{ "Fada", "Fada", { 255, 170, 220 } },
}
for _, entry in ELEMENT_TRAILS do
	local elementId, name, color = entry[1], entry[2], entry[3]
	table.insert(
		Cosmetics,
		item({
			id = `rastro_dex_{string.lower(elementId)}`,
			displayName = `Rastro {name}`,
			slot = "rastro",
			source = "recompensa",
			description = `Prêmio por completar o elemento {name} na Slimedex.`,
			trail = {
				color0 = color,
				color1 = WHITE,
				lifetime = 0.7,
				width = 0.55,
				sparkles = true,
			},
		})
	)
end

table.insert(
	Cosmetics,
	item({
		id = "coroa_slimedex",
		displayName = "Coroa da Slimedex",
		slot = "cabeca",
		source = "recompensa",
		description = "Só para quem completou a Slimedex inteira.",
		parts = join(
			{ part("VCylinder", { 0.7, 0.12, 0.7 }, { 0, 0.5, 0 }, GOLD, "Neon") },
			ring(6, 0.3, 0.64, "Wedge", { 0.12, 0.22, 0.12 }, { 120, 220, 255 }, "Neon")
		),
	})
)
table.insert(
	Cosmetics,
	item({
		id = "capa_constancia",
		displayName = "Capa da Constância",
		slot = "costas",
		source = "recompensa",
		description = "Prêmio do 7º dia seguido de login.",
		parts = {
			part("Block", { 0.9, 0.8, 0.06 }, { 0, -0.05, 0.62 }, { 60, 170, 255 }, nil, {
				-12,
				0,
				0,
			}),
			part("Ball", { 0.16 }, { 0, 0.3, 0.6 }, GOLD, "Neon"),
		},
	})
)
table.insert(
	Cosmetics,
	item({
		id = "faixa_vip",
		displayName = "Faixa VIP",
		slot = "cabeca",
		source = "recompensa",
		-- Rodada 8 (regra de ouro): também sai com moedas no Ateliê.
		coins = 30000,
		description = "Passe VIP ou 30.000 moedas no Ateliê.",
		parts = {
			part("VCylinder", { 1.0, 0.1, 1.0 }, { 0, 0.32, 0 }, GOLD, "Neon"),
			part("Ball", { 0.2 }, { 0, 0.36, -0.5 }, { 255, 80, 120 }, "Neon"),
		},
	})
)

-- Rodada 7: Natal (source "evento"). Loja de Natal (Flocos), calendário do
-- Advento, chefe Monarca Natalino e Passe de Natal. Também são os acessórios que
-- as espécies de Natal já usam (Config/EventSlimes.defaultCosmetics).
local RED = { 210, 40, 50 }
local GREEN = { 40, 150, 70 }
local SNOW = { 250, 250, 255 }
local NATAL: { CosmeticDef } = {
	item({
		id = "gorro_natal",
		displayName = "Gorro de Natal",
		slot = "cabeca",
		source = "evento",
		description = "Loja de Natal (Flocos).",
		parts = {
			part("VCylinder", { 0.72, 0.12, 0.72 }, { 0, 0.46, 0 }, SNOW, "Fabric"),
			part("Wedge", { 0.5, 0.42, 0.5 }, { 0.04, 0.72, 0 }, RED, "Fabric", { 0, 90, -12 }),
			part("Ball", { 0.16 }, { 0.16, 0.92, 0 }, SNOW, "Fabric"),
		},
	}),
	item({
		id = "cachecol_natal",
		displayName = "Cachecol Listrado",
		slot = "rosto",
		source = "evento",
		description = "Loja de Natal (Flocos).",
		parts = {
			part("VCylinder", { 1.16, 0.12, 1.16 }, { 0, -0.04, 0 }, RED, "Fabric"),
			part("VCylinder", { 1.17, 0.04, 1.17 }, { 0, -0.04, 0 }, SNOW, "Fabric"),
			part("Block", { 0.14, 0.34, 0.05 }, { 0.22, -0.2, -0.56 }, RED, "Fabric", { 0, 0, 8 }),
		},
	}),
	item({
		id = "chifre_rena",
		displayName = "Chifres de Rena",
		slot = "cabeca",
		source = "evento",
		description = "Loja de Natal (Flocos).",
		parts = {
			part(
				"VCylinder",
				{ 0.06, 0.34, 0.06 },
				{ -0.22, 0.6, 0 },
				{ 140, 95, 60 },
				"Wood",
				{ 0, 0, 18 }
			),
			part(
				"VCylinder",
				{ 0.06, 0.34, 0.06 },
				{ 0.22, 0.6, 0 },
				{ 140, 95, 60 },
				"Wood",
				{ 0, 0, -18 }
			),
			part(
				"VCylinder",
				{ 0.05, 0.18, 0.05 },
				{ -0.33, 0.7, 0 },
				{ 140, 95, 60 },
				"Wood",
				{ 0, 0, 60 }
			),
			part(
				"VCylinder",
				{ 0.05, 0.18, 0.05 },
				{ 0.33, 0.7, 0 },
				{ 140, 95, 60 },
				"Wood",
				{ 0, 0, -60 }
			),
			part("Ball", { 0.14 }, { 0, 0.05, -0.6 }, RED, "Neon"),
		},
	}),
	item({
		id = "sueter_natal",
		displayName = "Suéter de Natal",
		slot = "costas",
		source = "evento",
		description = "Loja de Natal (Flocos).",
		parts = {
			part("VCylinder", { 1.24, 0.3, 1.24 }, { 0, -0.18, 0 }, GREEN, "Fabric"),
			part("VCylinder", { 1.25, 0.06, 1.25 }, { 0, -0.12, 0 }, SNOW, "Fabric"),
			part("Ball", { 0.1 }, { 0, -0.14, -0.62 }, RED, "Fabric"),
		},
	}),
	item({
		id = "laco_natal",
		displayName = "Laço de Presente",
		slot = "cabeca",
		source = "evento",
		description = "Calendário do Advento.",
		parts = {
			part("Ellipsoid", { 0.3, 0.2, 0.14 }, { -0.15, 0.56, 0 }, RED, nil, { 0, 0, 20 }),
			part("Ellipsoid", { 0.3, 0.2, 0.14 }, { 0.15, 0.56, 0 }, RED, nil, { 0, 0, -20 }),
			part("Ball", { 0.12 }, { 0, 0.56, 0 }, GOLD),
		},
	}),
	item({
		id = "pisca_pisca",
		displayName = "Pisca-pisca",
		slot = "costas",
		source = "evento",
		description = "Calendário do Advento.",
		parts = join(
			{ part("VCylinder", { 1.22, 0.03, 1.22 }, { 0, 0.08, 0 }, GREEN) },
			ring(4, 0.61, 0.08, "Ball", { 0.09 }, RED, "Neon"),
			ring(4, 0.61, 0.08, "Ball", { 0.09 }, GOLD, "Neon", { 0, 45, 0 })
		),
	}),
	item({
		id = "estrela_natal",
		displayName = "Estrela da Árvore",
		slot = "cabeca",
		source = "evento",
		description = "Calendário do Advento.",
		parts = {
			part("Wedge", { 0.08, 0.3, 0.3 }, { 0, 0.68, 0 }, GOLD, "Neon", { 0, 90, 0 }),
			part("Wedge", { 0.08, 0.3, 0.3 }, { 0, 0.62, 0 }, GOLD, "Neon", { 180, 90, 0 }),
			part("VCylinder", { 0.06, 0.12, 0.06 }, { 0, 0.5, 0 }, GOLD),
		},
	}),
	item({
		id = "coroa_natalina",
		displayName = "Coroa Natalina",
		slot = "cabeca",
		source = "chefe",
		description = "Cai do Monarca Natalino, na Vila Nevada (só no Natal).",
		parts = join({
			part("VCylinder", { 0.66, 0.14, 0.66 }, { 0, 0.52, 0 }, SNOW, "Fabric"),
			part("VCylinder", { 0.6, 0.12, 0.6 }, { 0, 0.62, 0 }, RED, "Fabric"),
		}, ring(5, 0.27, 0.74, "Wedge", { 0.08, 0.2, 0.1 }, GOLD, "Neon")),
	}),
	item({
		id = "manto_noel",
		displayName = "Manto Natalino",
		slot = "costas",
		source = "recompensa",
		-- Rodada 8 (regra de ouro): também na Loja de Natal (Flocos).
		description = "Passe de Natal ou Loja de Natal (Flocos).",
		parts = {
			part("Block", { 0.9, 0.7, 0.06 }, { 0, 0.02, 0.6 }, RED, "Fabric", { -12, 0, 0 }),
			part("Block", { 0.94, 0.1, 0.08 }, { 0, -0.34, 0.66 }, SNOW, "Fabric", { -12, 0, 0 }),
			part("Ball", { 0.12 }, { 0, 0.34, 0.55 }, GOLD, "Neon"),
		},
	}),
	item({
		id = "rastro_neve",
		displayName = "Rastro de Neve",
		slot = "rastro",
		source = "evento",
		description = "Presente do dia 25 do calendário.",
		trail = {
			color0 = { 255, 255, 255 },
			color1 = { 170, 220, 255 },
			lifetime = 0.9,
			width = 0.5,
			sparkles = true,
		},
	}),
}
for _, natalItem in NATAL do
	table.insert(Cosmetics, natalItem)
end

return Cosmetics
