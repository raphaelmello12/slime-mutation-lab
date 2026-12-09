--!strict

-- Aparência dos slimes (só visual, zero efeito em regra). O SlimeModel lê isto.
--
-- Espaço das peças: o mesmo dos cosméticos (Config/Cosmetics). Corpo unitário
-- 1,2 × 1 × 1,2 centrado na origem, topo em y = 0,5, frente é -Z. O SlimeModel
-- estica X/Z pela largura/profundidade do kit e escala tudo pelo tamanho.
--
-- Formas: Ball (size[1] = diâmetro), Block, Ellipsoid, Wedge, VCylinder
-- {diâmetro, altura, diâmetro}, ZCylinder {diâmetro, diâmetro, profundidade} e
-- Band = faixa que abraça o corpo na altura offset[2] (size = {folga, espessura}).
--
-- Cor: {r, g, b} ou um token resolvido na hora de montar:
--   "body"   cor final do corpo (já com mutação)
--   "dark"   cor base escurecida      "light"  cor base clareada
--   "accent" kit.accent               "eye"    kit.eye (pupila)
--   "glint"  kit.glint (brilho do olho)
--
-- Flags opcionais: rot (graus X, Y, Z), material, transparency, reflectance,
-- neon, name, particles (chave de `particles`), light {brilho, alcance}
-- (luz só em chefe, para não pesar com dezenas de slimes na tela).
--
-- Espécie (species[slimeId]) escolhe uma variante por categoria: head, tail,
-- eyes, mouth, pattern. grand = true soma as peças `grand` do kit (os _04).

export type LookPart = {
	shape: string,
	size: { number },
	offset: { number },
	color: any,
	rot: { number }?,
	material: string?,
	transparency: number?,
	reflectance: number?,
	neon: boolean?,
	name: string?,
	particles: string?,
	light: { number }?,
}

export type BodyLook = {
	width: number,
	depth: number,
	material: string,
	reflectance: number,
	transparency: number,
}

export type ElementKit = {
	body: BodyLook,
	accent: { number },
	eye: { number },
	glint: { number },
	particles: string?,
	parts: { LookPart },
	grand: { LookPart },
}

export type SpeciesLook = {
	head: string,
	tail: string,
	eyes: string,
	mouth: string,
	pattern: string,
	grand: boolean,
}

local WHITE = { 245, 245, 250 }
local PINK = { 255, 150, 185 }
local GOLD = { 255, 200, 60 }
local MOUTH = { 45, 25, 35 }
local LEAF = { 90, 190, 80 }
local STEM = { 75, 150, 60 }

-- Monta uma peça. `extra` junta as flags opcionais.
local function p(
	shape: string,
	size: { number },
	offset: { number },
	color: any,
	extra: { [string]: any }?
): LookPart
	local spec: any = { shape = shape, size = size, offset = offset, color = color }
	if extra ~= nil then
		for key, value in extra do
			spec[key] = value
		end
	end
	return spec
end

-- Cópia espelhada no eixo X (lado esquerdo ↔ direito).
local function mirror(spec: LookPart): LookPart
	local copy = table.clone(spec)
	copy.offset = { -spec.offset[1], spec.offset[2], spec.offset[3] }
	local rot = spec.rot
	if rot ~= nil then
		copy.rot = { rot[1], -rot[2], -rot[3] }
	end
	return copy
end

local function pair(spec: LookPart): { LookPart }
	return { spec, mirror(spec) }
end

local function join(...: { LookPart }): { LookPart }
	local all: { LookPart } = {}
	for _, list in { ... } do
		for _, item in list do
			table.insert(all, item)
		end
	end
	return all
end

-- Ponto na superfície do corpo unitário. yaw 0 = frente (-Z), 90 = lado +X.
-- out > 1 afasta da superfície, < 1 afunda.
local function surf(yaw: number, y: number, out: number?): { number }
	local ry = math.clamp(y / 0.5, -1, 1)
	local radius = 0.6 * math.sqrt(1 - ry * ry) * (out or 1)
	local angle = math.rad(yaw)
	return { math.sin(angle) * radius, y, -math.cos(angle) * radius }
end

-- Rotação para uma peça fina em Z ficar deitada na superfície naquele yaw.
local function face(yaw: number, roll: number?): { number }
	return { 0, -yaw, roll or 0 }
end

-- Contas em anel inclinado (anel psíquico, por exemplo).
local function beads(
	count: number,
	radius: number,
	y: number,
	tilt: number,
	size: number,
	color: any,
	extra: { [string]: any }?
): { LookPart }
	local list: { LookPart } = {}
	for index = 1, count do
		local angle = (index - 1) / count * math.pi * 2
		local x = math.cos(angle) * radius
		local z = math.sin(angle) * radius
		table.insert(list, p("Ball", { size }, { x, y + math.sin(angle) * tilt, z }, color, extra))
	end
	return list
end

local function body(
	width: number,
	depth: number,
	material: string?,
	reflectance: number?,
	transparency: number?
): BodyLook
	return {
		width = width,
		depth = depth,
		material = material or "SmoothPlastic",
		reflectance = reflectance or 0.1,
		transparency = transparency or 0,
	}
end

-- Kits de elemento --------------------------------------------------------------

local elements: { [string]: ElementKit } = {
	Normal = {
		body = body(1, 1),
		accent = { 235, 95, 95 },
		eye = { 25, 25, 30 },
		glint = WHITE,
		parts = join(
			{
				-- Topete de cabelo.
				p(
					"Ellipsoid",
					{ 0.1, 0.24, 0.1 },
					{ 0, 0.56, -0.05 },
					"body",
					{ rot = { -25, 0, 10 } }
				),
				p("Ellipsoid", { 0.08, 0.17, 0.08 }, { 0.05, 0.6, 0.03 }, "body", {
					rot = { 20, 0, -35 },
				}),
			},
			-- Bochechas rosadas e pezinhos.
			pair(p("Ellipsoid", { 0.14, 0.08, 0.04 }, { 0.34, -0.02, -0.49 }, PINK, {
				rot = { 0, -34, 0 },
				transparency = 0.2,
			})),
			pair(p("Ellipsoid", { 0.24, 0.12, 0.26 }, { 0.24, -0.46, -0.2 }, "body"))
		),
		grand = {
			-- Cachecol.
			p("Band", { 0.04, 0.12 }, { 0, -0.3, 0 }, "accent", { material = "Fabric" }),
			p("Block", { 0.12, 0.24, 0.04 }, { 0.2, -0.42, 0.5 }, "accent", {
				material = "Fabric",
				rot = { 20, 20, -15 },
			}),
		},
	},

	Fogo = {
		body = body(1.05, 1.05, "SmoothPlastic", 0.15),
		accent = { 255, 150, 40 },
		eye = { 70, 20, 10 },
		glint = { 255, 190, 80 },
		parts = join(
			{
				-- Crista de chamas.
				p(
					"Ellipsoid",
					{ 0.3, 0.6, 0.28 },
					{ 0, 0.66, 0.04 },
					"accent",
					{ rot = { 12, 0, 0 } }
				),
				p("Ellipsoid", { 0.14, 0.34, 0.14 }, { 0, 0.62, -0.06 }, { 255, 225, 100 }, {
					neon = true,
					rot = { 8, 0, 0 },
					particles = "brasas",
					light = { 1.5, 10 },
				}),
			},
			pair(p("Ellipsoid", { 0.2, 0.44, 0.2 }, { 0.18, 0.56, 0.08 }, "accent", {
				rot = { 0, 0, -25 },
			})),
			-- Placas de lava esfriada com rachaduras acesas.
			pair(p("Ellipsoid", { 0.5, 0.36, 0.12 }, surf(70, -0.2, 0.96), { 80, 35, 25 }, {
				material = "Basalt",
				rot = face(70),
			})),
			pair(p("Block", { 0.035, 0.3, 0.03 }, surf(70, -0.2, 1.07), { 255, 170, 50 }, {
				neon = true,
				rot = face(70, 25),
			}))
		),
		grand = join(
			pair(p("Ellipsoid", { 0.16, 0.36, 0.16 }, { 0.32, 0.42, 0.12 }, "accent", {
				rot = { 0, 0, -40 },
			})),
			-- Fumacinhas.
			pair(p("Ball", { 0.12 }, { 0.36, 0.98, 0.1 }, { 70, 50, 50 }))
		),
	},

	Agua = {
		body = body(0.95, 0.95, "SmoothPlastic", 0.3, 0.12),
		accent = { 200, 235, 255 },
		eye = { 20, 40, 110 },
		glint = WHITE,
		particles = "bolhas",
		parts = {
			-- Ponta de gota, curvada para trás.
			p("Ellipsoid", { 0.5, 0.5, 0.5 }, { 0, 0.45, 0.03 }, "body", { transparency = 0.12 }),
			p("Ellipsoid", { 0.26, 0.36, 0.26 }, { 0, 0.72, 0.1 }, "body", {
				rot = { 25, 0, 0 },
				transparency = 0.12,
			}),
			p("Ellipsoid", { 0.13, 0.22, 0.13 }, { 0, 0.88, 0.2 }, "body", {
				rot = { 50, 0, 0 },
				transparency = 0.12,
			}),
			-- Barbatana nas costas.
			p("Wedge", { 0.05, 0.32, 0.34 }, { 0, 0.36, 0.42 }, "light", { rot = { 35, 0, 0 } }),
			-- Bolhas soltas e grudadas.
			p("Ball", { 0.11 }, { 0.62, 0.3, -0.15 }, "accent", {
				material = "Glass",
				transparency = 0.45,
			}),
			p("Ball", { 0.08 }, { -0.62, 0.05, 0.1 }, "accent", {
				material = "Glass",
				transparency = 0.45,
			}),
			p("Ball", { 0.07 }, { 0.42, 0.75, 0.12 }, "accent", {
				material = "Glass",
				transparency = 0.45,
			}),
			p("Ball", { 0.1 }, surf(55, -0.18, 0.98), "light", { transparency = 0.4 }),
		},
		grand = join(
			pair(p("Ellipsoid", { 0.05, 0.2, 0.3 }, { 0.58, -0.18, 0.05 }, "light", {
				rot = { 0, 20, -50 },
			})),
			{
				-- Pérola na ponta.
				p("Ball", { 0.12 }, { 0, 0.97, 0.28 }, { 245, 240, 250 }, { reflectance = 0.5 }),
			}
		),
	},

	Planta = {
		body = body(1.05, 1.05, "SmoothPlastic", 0.15),
		accent = { 255, 140, 150 },
		eye = { 20, 70, 20 },
		glint = WHITE,
		parts = join(
			{
				-- Broto.
				p("Block", { 0.04, 0.16, 0.04 }, { 0, 0.56, 0 }, STEM),
			},
			pair(p("Ellipsoid", { 0.34, 0.05, 0.18 }, { 0.15, 0.66, 0 }, LEAF, {
				rot = { 0, 0, 35 },
			})),
			{
				-- Flor na cabeça.
				p("Ellipsoid", { 0.18, 0.3, 0.06 }, surf(50, 0.36, 1.02), "accent", {
					rot = face(50),
				}),
				p("Ellipsoid", { 0.3, 0.18, 0.06 }, surf(50, 0.36, 1.02), "accent", {
					rot = face(50),
				}),
				p("Ball", { 0.09 }, surf(50, 0.36, 1.12), { 255, 220, 80 }, { neon = true }),
				-- Cauda de cipó com folha.
				p("Ellipsoid", { 0.07, 0.07, 0.34 }, { 0.05, -0.4, 0.66 }, STEM),
				p("Ellipsoid", { 0.07, 0.26, 0.07 }, { 0.05, -0.27, 0.83 }, STEM),
				p("Ball", { 0.09 }, { 0.05, -0.13, 0.8 }, STEM),
				p("Ellipsoid", { 0.2, 0.05, 0.13 }, { 0.05, -0.46, 0.88 }, LEAF, {
					rot = { 0, 20, 0 },
				}),
			}
		),
		grand = join(
			{
				-- Segunda flor, amarela.
				p("Ellipsoid", { 0.22, 0.22, 0.05 }, surf(-60, 0.25, 1.02), { 255, 220, 90 }, {
					rot = face(-60),
				}),
				p("Ball", { 0.07 }, surf(-60, 0.25, 1.1), { 255, 150, 60 }),
			},
			pair(p("Ellipsoid", { 0.28, 0.05, 0.15 }, { 0.1, 0.6, 0.14 }, LEAF, {
				rot = { 0, 60, 30 },
			}))
		),
	},

	Eletrico = {
		body = body(1, 1, "SmoothPlastic", 0.2, 0.05),
		accent = { 255, 250, 200 },
		eye = { 60, 40, 10 },
		glint = { 170, 220, 255 },
		parts = join(
			-- Antenas com bolas de faísca.
			pair(p("Ellipsoid", { 0.06, 0.36, 0.06 }, { 0.2, 0.62, 0 }, "body", {
				rot = { 0, 0, -18 },
			})),
			pair(p("Ball", { 0.15 }, { 0.26, 0.8, 0 }, { 255, 250, 210 }, {
				neon = true,
				particles = "faiscas",
				light = { 1.2, 8 },
			})),
			-- Raios escuros nos lados.
			pair(p("Block", { 0.07, 0.2, 0.04 }, surf(75, 0.12, 1.01), { 55, 45, 25 }, {
				rot = face(75, 25),
			})),
			pair(p("Block", { 0.06, 0.2, 0.04 }, surf(82, -0.04, 1.01), { 55, 45, 25 }, {
				rot = face(82, -35),
			})),
			pair(p("Block", { 0.06, 0.18, 0.04 }, surf(78, -0.2, 1.01), { 55, 45, 25 }, {
				rot = face(78, 25),
			}))
		),
		grand = {
			p("Ellipsoid", { 0.06, 0.44, 0.06 }, { 0, 0.68, 0.05 }, "body"),
			p("Ball", { 0.17 }, { 0, 0.92, 0.05 }, { 255, 250, 210 }, { neon = true }),
			p("Band", { 0.02, 0.06 }, { 0, -0.3, 0 }, "accent", { neon = true }),
		},
	},

	Gelo = {
		body = body(1.05, 1.05, "Ice", 0.25, 0.08),
		accent = { 235, 250, 255 },
		eye = { 20, 60, 140 },
		glint = WHITE,
		particles = "neve",
		parts = {
			-- Capa de neve no topo.
			p("Ellipsoid", { 0.85, 0.22, 0.85 }, { 0, 0.43, 0 }, { 250, 252, 255 }, {
				material = "Snow",
			}),
			-- Pingentes de gelo (prismas).
			p("Block", { 0.12, 0.42, 0.12 }, { 0, 0.68, 0.05 }, { 215, 245, 255 }, {
				material = "Glass",
				transparency = 0.15,
				rot = { 0, 45, 0 },
			}),
			p("Block", { 0.1, 0.32, 0.1 }, { -0.2, 0.6, 0.05 }, { 215, 245, 255 }, {
				material = "Glass",
				transparency = 0.15,
				rot = { 0, 45, 18 },
			}),
			p("Block", { 0.09, 0.28, 0.09 }, { 0.22, 0.58, 0 }, { 215, 245, 255 }, {
				material = "Glass",
				transparency = 0.15,
				rot = { 0, 45, -22 },
			}),
			-- Facetas: placas lisas que deixam o corpo "lapidado".
			p("Block", { 0.42, 0.36, 0.06 }, surf(50, -0.1, 0.98), "light", {
				material = "Ice",
				transparency = 0.35,
				rot = face(50, 15),
			}),
			p("Block", { 0.42, 0.36, 0.06 }, surf(-55, -0.05, 0.98), "light", {
				material = "Ice",
				transparency = 0.35,
				rot = face(-55, -20),
			}),
			p("Block", { 0.42, 0.36, 0.06 }, surf(140, 0.05, 0.98), "light", {
				material = "Ice",
				transparency = 0.35,
				rot = face(140, 10),
			}),
			p("Block", { 0.42, 0.36, 0.06 }, surf(-135, -0.2, 0.98), "light", {
				material = "Ice",
				transparency = 0.35,
				rot = face(-135, -8),
			}),
		},
		grand = join(
			pair(p("Block", { 0.09, 0.3, 0.09 }, { 0.12, 0.62, 0.22 }, { 215, 245, 255 }, {
				material = "Glass",
				transparency = 0.15,
				rot = { 0, 45, -10 },
			})),
			{
				p("Band", { 0.03, 0.12 }, { 0, -0.38, 0 }, "light", {
					material = "Ice",
					transparency = 0.3,
				}),
			}
		),
	},

	Lutador = {
		body = body(1.05, 1),
		accent = { 230, 40, 50 },
		eye = { 40, 20, 15 },
		glint = WHITE,
		parts = join(
			{
				-- Faixa na testa.
				p("Band", { 0.03, 0.12 }, { 0, 0.26, 0 }, "accent", { material = "Fabric" }),
			},
			pair(p("Block", { 0.06, 0.2, 0.04 }, { 0.07, 0.14, 0.56 }, "accent", {
				material = "Fabric",
				rot = { 25, 0, -30 },
			})),
			-- Punhos com faixa no pulso.
			pair(p("Ball", { 0.28 }, { 0.66, -0.12, -0.2 }, "light")),
			pair(p("Ellipsoid", { 0.1, 0.24, 0.24 }, { 0.58, -0.12, -0.2 }, WHITE, {
				material = "Fabric",
			}))
		),
		grand = {
			-- Cinturão de campeão.
			p("Band", { 0.03, 0.1 }, { 0, -0.25, 0 }, GOLD, { material = "Foil" }),
			p("Block", { 0.18, 0.13, 0.04 }, surf(0, -0.25, 1.05), GOLD, { material = "Foil" }),
		},
	},

	Veneno = {
		body = body(1, 1, "SmoothPlastic", 0.2, 0.06),
		accent = { 160, 255, 90 },
		eye = { 50, 15, 70 },
		glint = WHITE,
		particles = "toxico",
		parts = {
			-- Gotas escorrendo.
			p("Ellipsoid", { 0.13, 0.3, 0.13 }, { 0.38, -0.36, -0.36 }, "body"),
			p("Ellipsoid", { 0.13, 0.3, 0.13 }, { -0.5, -0.33, 0.1 }, "body"),
			p("Ellipsoid", { 0.13, 0.3, 0.13 }, { 0.15, -0.36, 0.5 }, "body"),
			-- Bolhas tóxicas no topo.
			p("Ball", { 0.16 }, { 0.15, 0.5, 0.05 }, "accent", { transparency = 0.2 }),
			p("Ball", { 0.12 }, { -0.12, 0.52, 0.1 }, "accent", { transparency = 0.2 }),
			p("Ball", { 0.08 }, { 0, 0.66, -0.05 }, "accent", { transparency = 0.2 }),
			-- Poça embaixo.
			p("Ellipsoid", { 1.45, 0.05, 1.45 }, { 0, -0.48, 0 }, "body", { transparency = 0.3 }),
		},
		grand = join(pair(p("Ball", { 0.1 }, { 0.45, 0.75, 0 }, "accent", { neon = true })), {
			p("Ellipsoid", { 0.05, 0.12, 0.05 }, { 0.06, -0.2, -0.58 }, "accent"),
		}),
	},

	Terra = {
		body = body(1.15, 1.1, "SmoothPlastic", 0.05),
		accent = { 120, 85, 50 },
		eye = { 50, 30, 15 },
		glint = WHITE,
		parts = join(
			{
				-- Barra de lama.
				p("Band", { 0.05, 0.18 }, { 0, -0.36, 0 }, "accent", { material = "Mud" }),
				-- Pedrinhas.
				p(
					"Ball",
					{ 0.13 },
					{ 0.18, 0.47, 0.05 },
					{ 140, 135, 125 },
					{ material = "Slate" }
				),
				p("Block", { 0.12, 0.09, 0.12 }, { -0.18, 0.46, -0.08 }, { 110, 100, 90 }, {
					material = "Slate",
					rot = { 10, 30, 5 },
				}),
				p(
					"Ball",
					{ 0.09 },
					{ -0.05, 0.5, 0.22 },
					{ 150, 140, 120 },
					{ material = "Slate" }
				),
				p("Block", { 0.1, 0.08, 0.1 }, { 0.42, -0.46, -0.42 }, { 110, 100, 90 }, {
					material = "Slate",
					rot = { 0, 20, 0 },
				}),
			},
			pair(
				p("Ellipsoid", { 0.22, 0.16, 0.05 }, surf(60, 0.15, 1), "dark", { rot = face(60) })
			)
		),
		grand = {
			-- Chifre de rocha e mais pedras.
			p("Wedge", { 0.12, 0.3, 0.25 }, { 0, 0.58, -0.05 }, { 140, 135, 125 }, {
				material = "Slate",
			}),
			p("Ball", { 0.1 }, { 0.3, 0.38, 0.2 }, { 150, 140, 120 }, { material = "Slate" }),
			p("Ball", { 0.08 }, { -0.32, 0.36, 0.18 }, { 150, 140, 120 }, { material = "Slate" }),
		},
	},

	Voador = {
		body = body(0.95, 0.95),
		accent = { 255, 255, 255 },
		eye = { 20, 30, 70 },
		glint = WHITE,
		parts = join(
			-- Asinhas.
			pair(p("Ellipsoid", { 0.06, 0.32, 0.46 }, { 0.6, 0.12, 0.15 }, "accent", {
				rot = { 0, 25, -25 },
			})),
			{
				-- Tufo de penas.
				p(
					"Ellipsoid",
					{ 0.08, 0.3, 0.12 },
					{ 0, 0.6, -0.05 },
					"light",
					{ rot = { -10, 0, 0 } }
				),
			},
			pair(p("Ellipsoid", { 0.08, 0.26, 0.12 }, { 0.07, 0.57, -0.04 }, "light", {
				rot = { -10, 0, -25 },
			})),
			-- Rabo de penas e patinhas.
			pair(p("Ellipsoid", { 0.08, 0.12, 0.36 }, { 0.07, -0.15, 0.68 }, "accent", {
				rot = { -20, 15, 0 },
			})),
			pair(p("Ellipsoid", { 0.12, 0.05, 0.16 }, { 0.2, -0.48, -0.2 }, { 255, 170, 60 }))
		),
		grand = pair(p("Ellipsoid", { 0.05, 0.24, 0.36 }, { 0.62, 0.36, 0.22 }, "accent", {
			rot = { 0, 30, -50 },
		})),
	},

	Psiquico = {
		body = body(1, 1, "SmoothPlastic", 0.2),
		accent = { 200, 100, 255 },
		eye = { 80, 20, 60 },
		glint = { 255, 220, 255 },
		particles = "psi",
		parts = join({
			-- Terceiro olho (joia) na testa.
			p("Block", { 0.2, 0.2, 0.04 }, { 0, 0.32, -0.455 }, GOLD, {
				material = "Foil",
				rot = { 40, 0, 45 },
			}),
			p("Block", { 0.14, 0.14, 0.05 }, { 0, 0.32, -0.47 }, "accent", {
				neon = true,
				rot = { 40, 0, 45 },
				light = { 1, 6 },
			}),
		}, beads(6, 0.85, 0.08, 0.12, 0.08, "accent", { neon = true, transparency = 0.1 })),
		grand = {
			-- Aura em disco atrás e joia flutuante.
			p("Ellipsoid", { 1, 1, 0.04 }, { 0, 0.25, 0.58 }, "accent", {
				neon = true,
				transparency = 0.7,
			}),
			p("Block", { 0.1, 0.1, 0.1 }, { 0, 0.88, 0 }, "accent", {
				neon = true,
				rot = { 45, 45, 0 },
			}),
		},
	},

	Inseto = {
		body = body(1, 1, "SmoothPlastic", 0.15),
		accent = { 80, 120, 30 },
		eye = { 30, 40, 10 },
		glint = WHITE,
		parts = join(
			-- Antenas.
			pair(p("Block", { 0.03, 0.3, 0.03 }, { 0.12, 0.62, -0.18 }, "dark", {
				rot = { -20, 0, -25 },
			})),
			pair(p("Ball", { 0.08 }, { 0.19, 0.76, -0.24 }, "dark")),
			{
				-- Carapaça nas costas com a linha do meio.
				p("Ellipsoid", { 1.28, 0.82, 1.02 }, { 0, 0.12, 0.14 }, "accent", {
					reflectance = 0.35,
				}),
				p("Ellipsoid", { 0.03, 0.84, 1.04 }, { 0, 0.12, 0.14 }, { 30, 40, 15 }),
			},
			-- Pintas da carapaça.
			pair(p("Ball", { 0.14 }, { 0.32, 0.36, 0.45 }, { 30, 40, 15 })),
			pair(p("Ball", { 0.12 }, { 0.44, 0.08, 0.49 }, { 30, 40, 15 }))
		),
		grand = {
			-- Chifre de besouro.
			p(
				"Ellipsoid",
				{ 0.12, 0.36, 0.12 },
				{ 0, 0.55, -0.32 },
				"dark",
				{ rot = { -35, 0, 0 } }
			),
			p("Ball", { 0.1 }, { 0, 0.7, -0.44 }, "dark"),
		},
	},

	Pedra = {
		body = body(1.1, 1.05, "SmoothPlastic", 0.15),
		accent = { 175, 110, 235 },
		eye = { 60, 35, 20 },
		glint = WHITE,
		parts = join(
			{
				-- Casco de placas de rocha.
				p("Block", { 0.5, 0.14, 0.42 }, { -0.08, 0.47, 0.05 }, { 120, 108, 95 }, {
					material = "Slate",
					rot = { 0, 15, -8 },
				}),
				p("Block", { 0.55, 0.45, 0.14 }, surf(180, 0, 0.97), { 120, 108, 95 }, {
					material = "Slate",
					rot = face(180),
				}),
			},
			pair(p("Block", { 0.48, 0.42, 0.14 }, surf(85, 0.02, 0.97), { 120, 108, 95 }, {
				material = "Slate",
				rot = face(85),
			})),
			pair(p("Block", { 0.4, 0.18, 0.12 }, surf(35, -0.38, 0.97), { 110, 98, 86 }, {
				material = "Slate",
				rot = face(35),
			})),
			{
				-- Cristais roxos.
				p("Block", { 0.14, 0.42, 0.14 }, { 0.2, 0.66, 0.05 }, "accent", {
					material = "Glass",
					transparency = 0.1,
					reflectance = 0.3,
					rot = { 0, 45, -12 },
					light = { 1, 8 },
				}),
				p("Block", { 0.1, 0.28, 0.1 }, { 0.36, 0.56, 0.06 }, "accent", {
					material = "Glass",
					transparency = 0.1,
					reflectance = 0.3,
					rot = { 0, 45, -35 },
				}),
				p("Block", { 0.09, 0.22, 0.09 }, { 0.12, 0.6, 0.22 }, "accent", {
					material = "Glass",
					transparency = 0.1,
					reflectance = 0.3,
					rot = { 20, 45, 0 },
				}),
			}
		),
		grand = {
			p("Block", { 0.1, 0.32, 0.1 }, { 0.05, 0.78, 0 }, "accent", {
				neon = true,
				rot = { 0, 45, 5 },
			}),
			p("Block", { 0.11, 0.3, 0.11 }, { -0.3, 0.55, 0.1 }, "accent", {
				material = "Glass",
				transparency = 0.1,
				rot = { 0, 45, 25 },
			}),
			p("Block", { 0.08, 0.2, 0.08 }, { -0.42, 0.44, 0.02 }, "accent", {
				material = "Glass",
				transparency = 0.1,
				rot = { 0, 45, 40 },
			}),
		},
	},

	Fantasma = {
		body = body(1, 1, "SmoothPlastic", 0.1, 0.35),
		accent = { 170, 240, 255 },
		eye = { 20, 15, 40 },
		glint = { 180, 255, 255 },
		particles = "espirito",
		parts = join(
			{
				-- Cauda de fumaça enrolando para cima.
				p(
					"Ellipsoid",
					{ 0.42, 0.34, 0.42 },
					{ 0, -0.28, 0.55 },
					"body",
					{ transparency = 0.4 }
				),
				p("Ellipsoid", { 0.26, 0.22, 0.3 }, { 0.06, -0.18, 0.82 }, "body", {
					rot = { -25, 0, 0 },
					transparency = 0.45,
				}),
				p("Ellipsoid", { 0.13, 0.14, 0.2 }, { 0.12, -0.02, 0.98 }, "body", {
					rot = { -45, 0, 0 },
					transparency = 0.5,
				}),
				-- Barra ondulada.
				p("Ball", { 0.22 }, { 0.35, -0.45, -0.25 }, "body", { transparency = 0.4 }),
				p("Ball", { 0.22 }, { -0.38, -0.45, -0.2 }, "body", { transparency = 0.4 }),
				p("Ball", { 0.2 }, { 0, -0.46, -0.42 }, "body", { transparency = 0.4 }),
			},
			pair(p("Ball", { 0.1 }, { 0.68, 0.35, -0.05 }, "accent", {
				neon = true,
				transparency = 0.2,
			}))
		),
		grand = {
			p("Ellipsoid", { 0.5, 0.04, 0.5 }, { 0, 0.72, 0 }, "accent", {
				neon = true,
				transparency = 0.3,
			}),
			p("Ball", { 0.12 }, { 0, 0.55, 0.7 }, "accent", { neon = true, transparency = 0.2 }),
		},
	},

	Dragao = {
		body = body(1.05, 1.05, "SmoothPlastic", 0.15),
		accent = { 255, 200, 90 },
		eye = { 30, 15, 50 },
		glint = WHITE,
		parts = join(
			-- Chifres para trás.
			pair(p("Wedge", { 0.08, 0.32, 0.2 }, { 0.24, 0.55, 0.08 }, "accent", {
				rot = { -15, 0, -15 },
			})),
			-- Asinhas de morcego.
			pair(p("Wedge", { 0.04, 0.45, 0.6 }, { 0.55, 0.2, 0.35 }, "dark", {
				rot = { 0, 35, -15 },
			})),
			{
				-- Espinhos nas costas.
				p(
					"Wedge",
					{ 0.05, 0.18, 0.2 },
					{ 0, 0.47, 0.22 },
					"accent",
					{ rot = { 25, 0, 0 } }
				),
				p(
					"Wedge",
					{ 0.05, 0.18, 0.2 },
					{ 0, 0.32, 0.43 },
					"accent",
					{ rot = { 50, 0, 0 } }
				),
				p(
					"Wedge",
					{ 0.05, 0.18, 0.2 },
					{ 0, 0.08, 0.57 },
					"accent",
					{ rot = { 80, 0, 0 } }
				),
			}
		),
		grand = join(
			pair(p("Wedge", { 0.06, 0.2, 0.14 }, { 0.33, 0.42, 0.1 }, "accent", {
				rot = { -10, 0, -35 },
			})),
			{
				p(
					"Wedge",
					{ 0.05, 0.2, 0.22 },
					{ 0, -0.18, 0.62 },
					"accent",
					{ rot = { 100, 0, 0 } }
				),
			}
		),
	},

	Sombrio = {
		body = body(1, 1, "SmoothPlastic", 0.1),
		accent = { 150, 60, 120 },
		eye = { 200, 40, 60 },
		glint = { 255, 220, 120 },
		particles = "sombra",
		parts = join(
			-- Orelhas pontudas (losango meio enterrado).
			pair(p("Block", { 0.26, 0.26, 0.07 }, { 0.3, 0.46, 0.04 }, "body", {
				rot = { 0, 0, 30 },
			})),
			pair(p("Block", { 0.13, 0.13, 0.03 }, { 0.3, 0.48, -0.01 }, "accent", {
				rot = { 0, 0, 30 },
			})),
			{
				-- Máscara de bandido na altura dos olhos.
				p("Band", { 0.03, 0.22 }, { 0, 0.1, 0 }, { 25, 20, 30 }),
			},
			pair(p("Ellipsoid", { 0.1, 0.1, 0.3 }, { 0.12, -0.3, 0.65 }, { 40, 30, 50 }, {
				rot = { -20, 20, 0 },
				transparency = 0.3,
			}))
		),
		grand = {
			-- Lua crescente na cabeça.
			p("Ellipsoid", { 0.26, 0.26, 0.05 }, { 0, 0.8, 0 }, { 255, 230, 120 }, { neon = true }),
			p("Ellipsoid", { 0.22, 0.22, 0.06 }, { 0.07, 0.82, -0.01 }, { 25, 20, 30 }),
		},
	},

	Metal = {
		body = body(1, 1, "Metal", 0.4),
		accent = { 120, 125, 140 },
		eye = { 20, 25, 35 },
		glint = { 150, 230, 255 },
		parts = {
			-- Placa e parafuso no topo.
			p("VCylinder", { 0.42, 0.08, 0.42 }, { 0, 0.49, 0 }, "accent", { material = "Metal" }),
			p("VCylinder", { 0.12, 0.06, 0.12 }, { 0, 0.55, 0 }, "dark", { material = "Metal" }),
			-- Faixas de chapa.
			p("Band", { 0.02, 0.08 }, { 0, 0.22, 0 }, "dark", { material = "Metal" }),
			p("Band", { 0.02, 0.08 }, { 0, -0.22, 0 }, "dark", { material = "Metal" }),
			-- Parafusos.
			p("Ball", { 0.08 }, surf(60, 0.22, 1.03), "accent", { material = "Metal" }),
			p("Ball", { 0.08 }, surf(-60, 0.22, 1.03), "accent", { material = "Metal" }),
			p("Ball", { 0.08 }, surf(120, -0.22, 1.03), "accent", { material = "Metal" }),
			p("Ball", { 0.08 }, surf(-120, -0.22, 1.03), "accent", { material = "Metal" }),
		},
		grand = {
			-- Engrenagem nas costas.
			p("ZCylinder", { 0.4, 0.4, 0.08 }, surf(180, 0.05, 1.02), "accent", {
				material = "Metal",
			}),
			p(
				"Block",
				{ 0.5, 0.08, 0.06 },
				surf(180, 0.05, 1.02),
				"accent",
				{ material = "Metal" }
			),
			p(
				"Block",
				{ 0.08, 0.5, 0.06 },
				surf(180, 0.05, 1.02),
				"accent",
				{ material = "Metal" }
			),
		},
	},

	Fada = {
		body = body(1, 1, "SmoothPlastic", 0.15),
		accent = { 255, 230, 250 },
		eye = { 120, 40, 90 },
		glint = WHITE,
		particles = "fada",
		parts = join(
			-- Asas de pétala.
			pair(p("Ellipsoid", { 0.05, 0.46, 0.32 }, { 0.48, 0.32, 0.38 }, "accent", {
				rot = { 0, 35, -25 },
				transparency = 0.25,
			})),
			pair(p("Ellipsoid", { 0.05, 0.3, 0.22 }, { 0.45, 0.04, 0.42 }, "accent", {
				rot = { 0, 35, -60 },
				transparency = 0.25,
			})),
			{
				-- Brilhinhos soltos.
				p("Block", { 0.07, 0.07, 0.07 }, { 0.55, 0.65, -0.1 }, { 255, 240, 150 }, {
					neon = true,
					rot = { 45, 45, 0 },
				}),
				p("Block", { 0.06, 0.06, 0.06 }, { -0.6, 0.45, 0 }, { 255, 255, 255 }, {
					neon = true,
					rot = { 45, 45, 0 },
				}),
				p("Block", { 0.05, 0.05, 0.05 }, { 0.1, 0.85, 0.15 }, { 255, 200, 240 }, {
					neon = true,
					rot = { 45, 45, 0 },
				}),
			}
		),
		grand = {
			-- Tiara com estrela.
			p("VCylinder", { 0.4, 0.04, 0.4 }, { 0, 0.5, 0 }, GOLD, { material = "Foil" }),
			p("Block", { 0.12, 0.12, 0.04 }, { 0, 0.58, -0.2 }, { 255, 240, 150 }, {
				neon = true,
				rot = { 0, 0, 45 },
			}),
		},
	},
}

-- Variantes por espécie -----------------------------------------------------------

local function eyePair(diameter: number, x: number, y: number, z: number): { LookPart }
	return pair(p("Ball", { diameter }, { x, y, z }, "eye", { name = "Olho" }))
end

local function glints(diameter: number, x: number, y: number, z: number): { LookPart }
	-- Os dois brilhos ficam do mesmo lado (luz vem de um lado só).
	return {
		p("Ball", { diameter }, { x, y, z }, "glint", { neon = true }),
		p("Ball", { diameter }, { x - 0.4, y, z }, "glint", { neon = true }),
	}
end

local smile = pair(p("Block", { 0.09, 0.03, 0.03 }, { 0.04, -0.1, -0.585 }, MOUTH, {
	rot = { 0, 0, 20 },
}))

local variants: { [string]: { [string]: { LookPart } } } = {
	head = {
		nenhum = {},
		chifre = {
			p(
				"Ellipsoid",
				{ 0.11, 0.4, 0.11 },
				{ 0, 0.62, -0.2 },
				"light",
				{ rot = { -20, 0, 0 } }
			),
			p("Ball", { 0.13 }, { 0, 0.47, -0.17 }, "accent"),
		},
		chifres = pair(p("Ellipsoid", { 0.1, 0.28, 0.1 }, { 0.22, 0.56, -0.05 }, "light", {
			rot = { 0, 0, -20 },
		})),
		chifres_curvos = join(
			pair(p("Ellipsoid", { 0.12, 0.3, 0.12 }, { 0.32, 0.42, 0 }, "light", {
				rot = { 0, 0, -55 },
			})),
			pair(p("Ellipsoid", { 0.1, 0.22, 0.1 }, { 0.46, 0.32, -0.08 }, "light", {
				rot = { -30, 0, -150 },
			}))
		),
		orelhas_gato = join(
			pair(p("Block", { 0.26, 0.26, 0.07 }, { 0.28, 0.45, 0.02 }, "body", {
				rot = { 0, 0, 30 },
			})),
			pair(p("Block", { 0.13, 0.13, 0.03 }, { 0.28, 0.47, -0.025 }, PINK, {
				rot = { 0, 0, 30 },
			}))
		),
		orelhas_coelho = join(
			pair(p("Ellipsoid", { 0.13, 0.42, 0.08 }, { 0.15, 0.68, 0.04 }, "body", {
				rot = { 0, 0, -12 },
			})),
			pair(p("Ellipsoid", { 0.07, 0.3, 0.03 }, { 0.155, 0.69, 0 }, PINK, {
				rot = { 0, 0, -12 },
			}))
		),
		antenas = join(
			pair(p("Block", { 0.035, 0.28, 0.035 }, { 0.15, 0.6, 0 }, "dark", {
				rot = { 0, 0, -20 },
			})),
			pair(p("Ball", { 0.1 }, { 0.2, 0.74, 0 }, "accent"))
		),
		topete = join(
			{
				p(
					"Ellipsoid",
					{ 0.14, 0.3, 0.14 },
					{ 0, 0.58, -0.12 },
					"body",
					{ rot = { -25, 0, 0 } }
				),
			},
			pair(p("Ellipsoid", { 0.1, 0.22, 0.1 }, { 0.08, 0.55, -0.1 }, "body", {
				rot = { -10, 0, -30 },
			}))
		),
		concha = {
			p("Ellipsoid", { 0.3, 0.16, 0.3 }, { 0.18, 0.47, 0.05 }, { 235, 225, 245 }, {
				rot = { 0, 0, -15 },
			}),
			p("Ellipsoid", { 0.22, 0.14, 0.22 }, { 0.2, 0.57, 0.05 }, { 225, 210, 240 }, {
				rot = { 0, 0, -15 },
			}),
			p("Ellipsoid", { 0.13, 0.14, 0.13 }, { 0.22, 0.66, 0.05 }, { 215, 200, 235 }, {
				rot = { 0, 0, -15 },
			}),
		},
		crista = {
			p("Wedge", { 0.05, 0.2, 0.22 }, { 0, 0.52, -0.14 }, "accent", { rot = { -10, 0, 0 } }),
			p("Wedge", { 0.05, 0.24, 0.24 }, { 0, 0.56, 0.06 }, "accent"),
			p("Wedge", { 0.05, 0.18, 0.2 }, { 0, 0.48, 0.26 }, "accent", { rot = { 20, 0, 0 } }),
		},
		cristal = {
			p("Block", { 0.12, 0.3, 0.12 }, { 0, 0.56, -0.15 }, "accent", {
				material = "Glass",
				transparency = 0.1,
				rot = { -15, 45, 0 },
			}),
			p("Block", { 0.08, 0.2, 0.08 }, { 0.1, 0.52, -0.1 }, "accent", {
				material = "Glass",
				transparency = 0.1,
				rot = { -10, 45, -25 },
			}),
		},
		folha = {
			p("Block", { 0.03, 0.12, 0.03 }, { -0.08, 0.52, 0 }, STEM),
			p("Ellipsoid", { 0.3, 0.05, 0.16 }, { -0.18, 0.58, 0 }, LEAF, { rot = { 0, 30, 25 } }),
		},
	},
	tail = {
		nenhuma = {},
		curta = { p("Ball", { 0.2 }, { 0, -0.28, 0.58 }, "body") },
		peixe = {
			p("Ellipsoid", { 0.12, 0.14, 0.26 }, { 0, -0.2, 0.6 }, "body"),
			p(
				"Ellipsoid",
				{ 0.05, 0.32, 0.2 },
				{ 0, -0.07, 0.75 },
				"light",
				{ rot = { 35, 0, 0 } }
			),
			p(
				"Ellipsoid",
				{ 0.05, 0.32, 0.2 },
				{ 0, -0.33, 0.75 },
				"light",
				{ rot = { -35, 0, 0 } }
			),
		},
		ponta = {
			p(
				"Ellipsoid",
				{ 0.14, 0.14, 0.36 },
				{ 0, -0.32, 0.66 },
				"body",
				{ rot = { -15, 0, 0 } }
			),
			p("Wedge", { 0.05, 0.16, 0.16 }, { 0, -0.24, 0.86 }, "dark"),
		},
		raio = {
			p(
				"Block",
				{ 0.06, 0.06, 0.2 },
				{ 0.04, -0.28, 0.64 },
				"accent",
				{ rot = { 0, 40, 0 } }
			),
			p("Block", { 0.06, 0.06, 0.2 }, { 0, -0.24, 0.78 }, "accent", { rot = { 0, -40, 0 } }),
			p("Block", { 0.06, 0.06, 0.2 }, { 0.04, -0.2, 0.92 }, "accent", { rot = { 0, 40, 0 } }),
		},
		espiral = {
			p("Ball", { 0.16 }, { 0, -0.34, 0.6 }, "body"),
			p("Ball", { 0.12 }, { 0, -0.24, 0.73 }, "body"),
			p("Ball", { 0.09 }, { 0, -0.11, 0.76 }, "light"),
		},
		raposa = {
			p("Ellipsoid", { 0.3, 0.3, 0.55 }, { 0, -0.2, 0.72 }, "body", { rot = { -30, 0, 0 } }),
			p("Ellipsoid", { 0.2, 0.22, 0.22 }, { 0, -0.04, 0.95 }, "light"),
		},
		ferrao = {
			p("Ellipsoid", { 0.16, 0.16, 0.22 }, { 0, -0.3, 0.6 }, "body"),
			p(
				"Ellipsoid",
				{ 0.12, 0.12, 0.18 },
				{ 0, -0.2, 0.74 },
				"body",
				{ rot = { -30, 0, 0 } }
			),
			p("Block", { 0.07, 0.07, 0.16 }, { 0, -0.08, 0.82 }, "dark", { rot = { -60, 0, 0 } }),
		},
		penas = join(
			{
				p(
					"Ellipsoid",
					{ 0.06, 0.3, 0.12 },
					{ 0, -0.12, 0.66 },
					"light",
					{ rot = { 50, 0, 0 } }
				),
			},
			pair(p("Ellipsoid", { 0.06, 0.26, 0.12 }, { 0.1, -0.14, 0.64 }, "light", {
				rot = { 50, 0, -25 },
			}))
		),
	},
	eyes = {
		redondo = join(eyePair(0.2, 0.2, 0.1, -0.52), glints(0.07, 0.24, 0.14, -0.6)),
		sonolento = join(
			eyePair(0.2, 0.2, 0.1, -0.52),
			-- Pálpebra da cor do corpo cobrindo a metade de cima.
			pair(p("Ellipsoid", { 0.26, 0.13, 0.14 }, { 0.2, 0.17, -0.55 }, "body"))
		),
		bravo = join(
			eyePair(0.18, 0.2, 0.08, -0.53),
			glints(0.06, 0.23, 0.11, -0.61),
			pair(p("Block", { 0.2, 0.045, 0.05 }, { 0.2, 0.21, -0.55 }, "dark", {
				rot = { 0, 0, 20 },
			}))
		),
		-- Olho grande com brilho grande (os _04 e as fadas).
		brilhante = join(eyePair(0.25, 0.21, 0.1, -0.5), glints(0.1, 0.26, 0.15, -0.6)),
		visor = {
			p("Block", { 0.7, 0.2, 0.06 }, { 0, 0.12, -0.53 }, "dark", { rot = { 12, 0, 0 } }),
			p("Block", { 0.62, 0.1, 0.04 }, { 0, 0.12, -0.56 }, "accent", {
				neon = true,
				name = "Olho",
				rot = { 12, 0, 0 },
			}),
		},
		feliz = join(
			pair(p("Block", { 0.11, 0.035, 0.04 }, { 0.235, 0.11, -0.55 }, "eye", {
				name = "Olho",
				rot = { 0, 0, -35 },
			})),
			pair(p("Block", { 0.11, 0.035, 0.04 }, { 0.165, 0.11, -0.55 }, "eye", {
				rot = { 0, 0, 35 },
			}))
		),
		ciclope = {
			p("Ball", { 0.32 }, { 0, 0.12, -0.48 }, "eye", { name = "Olho" }),
			p("Ball", { 0.1 }, { 0.06, 0.18, -0.62 }, "glint", { neon = true }),
			p("Ball", { 0.05 }, { -0.05, 0.06, -0.63 }, "glint", { neon = true }),
		},
		fenda = join(
			pair(p("Ball", { 0.2 }, { 0.2, 0.1, -0.52 }, { 255, 205, 60 }, { name = "Olho" })),
			pair(p("Block", { 0.04, 0.15, 0.03 }, { 0.2, 0.1, -0.615 }, "eye"))
		),
	},
	mouth = {
		nenhuma = {},
		sorriso = smile,
		presa = join(smile, {
			p("Block", { 0.035, 0.05, 0.03 }, { 0.05, -0.135, -0.58 }, WHITE),
		}),
		aberta = {
			p("Ellipsoid", { 0.15, 0.11, 0.05 }, { 0, -0.1, -0.58 }, MOUTH),
			p("Ellipsoid", { 0.09, 0.045, 0.03 }, { 0, -0.13, -0.6 }, PINK),
		},
		zigzag = {
			p(
				"Block",
				{ 0.06, 0.025, 0.03 },
				{ -0.05, -0.1, -0.585 },
				MOUTH,
				{ rot = { 0, 0, 35 } }
			),
			p("Block", { 0.06, 0.025, 0.03 }, { 0, -0.1, -0.588 }, MOUTH, { rot = { 0, 0, -35 } }),
			p(
				"Block",
				{ 0.06, 0.025, 0.03 },
				{ 0.05, -0.1, -0.585 },
				MOUTH,
				{ rot = { 0, 0, 35 } }
			),
		},
		gato = pair(p("Ellipsoid", { 0.075, 0.05, 0.03 }, { 0.035, -0.1, -0.585 }, MOUTH)),
		sorrisao = {
			p("Ellipsoid", { 0.24, 0.07, 0.05 }, { 0, -0.1, -0.575 }, MOUTH),
			p("Block", { 0.17, 0.025, 0.02 }, { 0, -0.085, -0.6 }, WHITE),
		},
		bico = {
			p("Block", { 0.1, 0.1, 0.1 }, { 0, -0.04, -0.6 }, { 255, 170, 60 }, {
				rot = { 0, 45, 0 },
			}),
		},
	},
	pattern = {
		nenhum = {},
		pintas = {
			p("Ball", { 0.14 }, surf(60, 0.22, 0.97), "light"),
			p("Ball", { 0.12 }, surf(-70, -0.12, 0.97), "light"),
			p("Ball", { 0.14 }, surf(140, 0.15, 0.97), "light"),
			p("Ball", { 0.12 }, surf(-130, -0.2, 0.97), "light"),
		},
		listras = {
			p("Band", { 0.03, 0.08 }, { 0, 0.2, 0 }, "dark"),
			p("Band", { 0.03, 0.08 }, { 0, -0.15, 0 }, "dark"),
		},
		barriga = {
			p("Ellipsoid", { 0.72, 0.55, 0.25 }, { 0, -0.2, -0.45 }, "light"),
		},
		bochechas = pair(p("Ellipsoid", { 0.15, 0.08, 0.05 }, { 0.33, -0.02, -0.49 }, PINK, {
			rot = { 0, -34, 0 },
			transparency = 0.15,
		})),
		manchas = {
			p("Ellipsoid", { 0.45, 0.35, 0.1 }, surf(110, 0.05), "dark", { rot = face(110, 20) }),
			p("Ellipsoid", { 0.4, 0.3, 0.1 }, surf(-120, -0.1), "dark", { rot = face(-120, -15) }),
		},
		dorsal = {
			p("Ellipsoid", { 0.2, 1.03, 1.2 }, { 0, 0, 0.07 }, "dark"),
		},
		sardas = join(
			pair(p("Ball", { 0.04 }, { 0.3, 0, -0.5 }, "dark")),
			pair(p("Ball", { 0.035 }, { 0.36, 0.03, -0.46 }, "dark"))
		),
	},
}

-- Espécies: { head, tail, eyes, mouth, pattern } por slime (_01.._04).
local CATEGORIES = { "head", "tail", "eyes", "mouth", "pattern" }

local ROWS: { [string]: { { string } } } = {
	normal = {
		{ "nenhum", "curta", "redondo", "sorriso", "nenhum" },
		{ "orelhas_gato", "nenhuma", "feliz", "gato", "sardas" },
		{ "topete", "raposa", "sonolento", "aberta", "pintas" },
		{ "orelhas_coelho", "espiral", "brilhante", "sorrisao", "barriga" },
	},
	fogo = {
		{ "nenhum", "nenhuma", "redondo", "sorriso", "nenhum" },
		{ "chifres", "ponta", "bravo", "presa", "nenhum" },
		{ "nenhum", "raposa", "feliz", "aberta", "manchas" },
		{ "chifres_curvos", "espiral", "brilhante", "sorrisao", "listras" },
	},
	agua = {
		{ "nenhum", "nenhuma", "redondo", "sorriso", "pintas" },
		{ "orelhas_gato", "peixe", "sonolento", "sorriso", "listras" },
		{ "concha", "peixe", "brilhante", "aberta", "nenhum" },
		{ "antenas", "peixe", "feliz", "sorrisao", "pintas" },
	},
	planta = {
		{ "nenhum", "nenhuma", "redondo", "sorriso", "nenhum" },
		{ "folha", "nenhuma", "sonolento", "gato", "pintas" },
		{ "chifres", "curta", "feliz", "aberta", "bochechas" },
		{ "crista", "nenhuma", "brilhante", "sorrisao", "dorsal" },
	},
	eletrico = {
		{ "nenhum", "nenhuma", "redondo", "sorriso", "nenhum" },
		{ "nenhum", "raio", "bravo", "zigzag", "listras" },
		{ "orelhas_gato", "curta", "feliz", "aberta", "nenhum" },
		{ "crista", "raio", "visor", "sorrisao", "dorsal" },
	},
	gelo = {
		{ "nenhum", "nenhuma", "redondo", "sorriso", "bochechas" },
		{ "chifre", "curta", "sonolento", "gato", "nenhum" },
		{ "orelhas_gato", "raposa", "brilhante", "aberta", "pintas" },
		{ "cristal", "ponta", "bravo", "presa", "dorsal" },
	},
	lutador = {
		{ "nenhum", "nenhuma", "bravo", "sorriso", "nenhum" },
		{ "topete", "curta", "redondo", "presa", "listras" },
		{ "chifres", "nenhuma", "sonolento", "sorrisao", "barriga" },
		{ "crista", "ponta", "brilhante", "zigzag", "dorsal" },
	},
	veneno = {
		{ "nenhum", "nenhuma", "redondo", "aberta", "nenhum" },
		{ "antenas", "curta", "sonolento", "sorriso", "pintas" },
		{ "chifres", "ferrao", "bravo", "presa", "listras" },
		{ "crista", "ferrao", "ciclope", "sorrisao", "manchas" },
	},
	terra = {
		{ "nenhum", "curta", "sonolento", "sorriso", "nenhum" },
		{ "orelhas_gato", "nenhuma", "redondo", "gato", "sardas" },
		{ "chifres", "ponta", "feliz", "aberta", "manchas" },
		{ "chifres_curvos", "raposa", "bravo", "presa", "barriga" },
	},
	voador = {
		{ "nenhum", "nenhuma", "redondo", "bico", "nenhum" },
		{ "topete", "penas", "feliz", "bico", "barriga" },
		{ "crista", "penas", "sonolento", "sorriso", "pintas" },
		{ "chifres", "penas", "brilhante", "bico", "listras" },
	},
	psiquico = {
		{ "nenhum", "nenhuma", "redondo", "sorriso", "nenhum" },
		{ "orelhas_coelho", "curta", "sonolento", "gato", "bochechas" },
		{ "antenas", "espiral", "feliz", "aberta", "dorsal" },
		{ "nenhum", "raposa", "ciclope", "nenhuma", "listras" },
	},
	inseto = {
		{ "nenhum", "nenhuma", "redondo", "sorriso", "nenhum" },
		{ "chifre", "curta", "bravo", "presa", "nenhum" },
		{ "nenhum", "ferrao", "brilhante", "zigzag", "barriga" },
		{ "chifres", "ferrao", "visor", "sorrisao", "listras" },
	},
	pedra = {
		{ "nenhum", "nenhuma", "redondo", "sorriso", "nenhum" },
		{ "chifres", "curta", "sonolento", "gato", "sardas" },
		{ "nenhum", "ponta", "bravo", "presa", "manchas" },
		{ "chifres_curvos", "ponta", "feliz", "sorrisao", "listras" },
	},
	fantasma = {
		{ "nenhum", "nenhuma", "redondo", "aberta", "nenhum" },
		{ "orelhas_gato", "nenhuma", "sonolento", "nenhuma", "bochechas" },
		{ "chifres", "nenhuma", "feliz", "zigzag", "nenhum" },
		{ "chifres_curvos", "nenhuma", "ciclope", "sorrisao", "listras" },
	},
	dragao = {
		{ "nenhum", "ponta", "fenda", "sorriso", "barriga" },
		{ "crista", "ponta", "bravo", "presa", "barriga" },
		{ "orelhas_gato", "raposa", "sonolento", "aberta", "listras" },
		{ "cristal", "ferrao", "brilhante", "sorrisao", "dorsal" },
	},
	sombrio = {
		{ "nenhum", "nenhuma", "redondo", "sorriso", "nenhum" },
		{ "nenhum", "raposa", "fenda", "presa", "nenhum" },
		{ "chifres", "ponta", "sonolento", "gato", "sardas" },
		{ "chifres_curvos", "raposa", "bravo", "sorrisao", "dorsal" },
	},
	metal = {
		{ "nenhum", "nenhuma", "redondo", "sorriso", "nenhum" },
		{ "antenas", "curta", "visor", "nenhuma", "nenhum" },
		{ "chifre", "ponta", "bravo", "zigzag", "dorsal" },
		{ "crista", "raio", "ciclope", "sorrisao", "listras" },
	},
	fada = {
		{ "nenhum", "nenhuma", "brilhante", "sorriso", "bochechas" },
		{ "orelhas_coelho", "curta", "feliz", "gato", "nenhum" },
		{ "antenas", "espiral", "redondo", "aberta", "pintas" },
		{ "chifre", "raposa", "brilhante", "sorrisao", "bochechas" },
	},
}

local function speciesLook(row: { string }, grand: boolean): SpeciesLook
	return {
		head = row[1],
		tail = row[2],
		eyes = row[3],
		mouth = row[4],
		pattern = row[5],
		grand = grand,
	}
end

local species: { [string]: SpeciesLook } = {}
for prefix, rows in ROWS do
	for index, row in rows do
		-- Os _04 (Épico/Lendário/Mítico) ganham as peças `grand` do kit.
		species[`slime_{prefix}_0{index}`] = speciesLook(row, index == 4)
	end
end

-- Mutantes (rodada 5): espécie própria; Épico/Lendário ganham as peças grand.
-- O SlimeModel ainda soma `hybridParts` peças do kit do segundo elemento.
local MUTANT_ROWS: { [string]: { any } } = {
	mut_vaporelo = { { "nenhum", "espiral", "sonolento", "aberta", "bochechas" }, false },
	mut_pimentinho = { { "crista", "ponta", "bravo", "presa", "pintas" }, false },
	mut_aguape = { { "orelhas_coelho", "curta", "feliz", "sorriso", "manchas" }, false },
	mut_geladinho = { { "nenhum", "curta", "brilhante", "gato", "bochechas" }, false },
	mut_lamacudo = { { "orelhas_gato", "curta", "sonolento", "sorrisao", "manchas" }, false },
	mut_grilofolha = { { "antenas", "ponta", "redondo", "zigzag", "listras" }, false },
	mut_cogumelento = { { "chifres", "nenhuma", "ciclope", "aberta", "pintas" }, false },
	mut_granizo = { { "cristal", "nenhuma", "fenda", "nenhuma", "sardas" }, false },
	mut_enguicho = { { "antenas", "raio", "feliz", "sorrisao", "listras" }, true },
	mut_vulcanito = { { "chifres_curvos", "ponta", "bravo", "presa", "dorsal" }, true },
	mut_parafusca = { { "chifre", "raio", "visor", "zigzag", "listras" }, true },
	mut_sonhim = { { "orelhas_coelho", "espiral", "brilhante", "sorriso", "bochechas" }, true },
	mut_trovoante = { { "crista", "raio", "fenda", "aberta", "dorsal" }, true },
	mut_punhaco = { { "chifre", "curta", "bravo", "presa", "barriga" }, true },
	mut_assombreu = { { "chifres_curvos", "raposa", "ciclope", "sorrisao", "listras" }, true },
	mut_fornalhudo = { { "cristal", "ferrao", "brilhante", "presa", "dorsal" }, true },
}
for id, entry in MUTANT_ROWS do
	species[id] = speciesLook(entry[1], entry[2])
end

-- Rodada 7: espécies do evento de Natal (o acessório vem de defaultCosmetics).
local EVENT_ROWS: { [string]: { any } } = {
	evt_floquinho = { { "nenhum", "curta", "feliz", "sorriso", "sardas" }, false },
	evt_biscoitinho = { { "orelhas_gato", "nenhuma", "redondo", "sorrisao", "pintas" }, false },
	evt_pinheirinho = { { "cristal", "ponta", "sonolento", "sorriso", "manchas" }, false },
	evt_sinetinho = { { "antenas", "curta", "brilhante", "gato", "listras" }, false },
	evt_estrelucia = { { "cristal", "espiral", "brilhante", "sorriso", "bochechas" }, true },
	evt_renilho = { { "chifres_curvos", "raposa", "feliz", "aberta", "barriga" }, true },
}
for id, entry in EVENT_ROWS do
	species[id] = speciesLook(entry[1], entry[2])
end

-- Rodada 8: Lendário (_05) e Mítico (_06) "ápice" de cada elemento. Sempre com
-- as peças grand do kit; o Mítico usa o rosto/padrão mais chamativo.
local APEX_LEGEND = { "chifres_curvos", "espiral", "brilhante", "sorrisao", "dorsal" }
local APEX_MYTHIC = { "cristal", "raposa", "brilhante", "sorrisao", "listras" }
local APEX_NO_LEGEND: { [string]: boolean } = {
	voador = true,
	psiquico = true,
	inseto = true,
	pedra = true,
	fantasma = true,
	dragao = true,
}
local APEX_NO_MYTHIC: { [string]: boolean } = { sombrio = true, metal = true }
local APEX_OVERRIDES: { [string]: { string } } = {
	slime_voador_06 = { "crista", "penas", "brilhante", "bico", "listras" },
	slime_agua_05 = { "concha", "peixe", "brilhante", "sorrisao", "pintas" },
	slime_agua_06 = { "antenas", "peixe", "brilhante", "sorrisao", "listras" },
	slime_fantasma_06 = { "chifres_curvos", "nenhuma", "ciclope", "sorrisao", "listras" },
	slime_fada_05 = { "orelhas_coelho", "espiral", "brilhante", "sorriso", "bochechas" },
	slime_fada_06 = { "chifre", "raposa", "brilhante", "sorrisao", "bochechas" },
	slime_planta_05 = { "folha", "curta", "brilhante", "sorrisao", "dorsal" },
	slime_eletrico_06 = { "crista", "raio", "visor", "sorrisao", "listras" },
}
for _, prefix in
	{
		"normal",
		"fogo",
		"agua",
		"planta",
		"eletrico",
		"gelo",
		"lutador",
		"veneno",
		"terra",
		"voador",
		"psiquico",
		"inseto",
		"pedra",
		"fantasma",
		"dragao",
		"sombrio",
		"metal",
		"fada",
	}
do
	for index, row in { APEX_LEGEND, APEX_MYTHIC } do
		local id = `slime_{prefix}_0{4 + index}`
		-- Elementos que já tinham Lendário (voador..dragão) ou Mítico (sombrio,
		-- metal) no _04 não ganham a espécie ápice correspondente.
		local skip = (index == 1 and APEX_NO_LEGEND[prefix])
			or (index == 2 and APEX_NO_MYTHIC[prefix])
		if not skip then
			species[id] = speciesLook(APEX_OVERRIDES[id] or row, true)
		end
	end
end

-- Estrelas ----------------------------------------------------------------------
-- Cada degrau vale para quem tem pelo menos aquelas estrelas (5★ soma o de 3★).
-- sizeBonus soma no tamanho do corpo; grand liga as peças `grand` do kit.

local stars = {
	[3] = {
		sizeBonus = 0.12,
		grand = true,
		parts = {
			-- Medalha dourada com joia no peito.
			p("ZCylinder", { 0.16, 0.16, 0.04 }, surf(35, -0.22, 1.01), GOLD, {
				material = "Foil",
				rot = face(35),
			}),
			p("Ball", { 0.08 }, surf(35, -0.22, 1.07), "accent", { neon = true }),
		},
	},
	[5] = {
		sizeBonus = 0.06,
		grand = true,
		-- Forma final: coroa e asas.
		parts = join(
			{
				p("VCylinder", { 0.5, 0.1, 0.5 }, { 0, 0.52, 0 }, GOLD, { material = "Foil" }),
				p("Ball", { 0.09 }, { 0, 0.53, -0.25 }, { 230, 40, 70 }, { neon = true }),
			},
			(function(): { LookPart }
				local points: { LookPart } = {}
				for index = 1, 4 do
					local angle = (index - 1) / 4 * math.pi * 2 + math.pi / 4
					table.insert(
						points,
						p(
							"Block",
							{ 0.09, 0.09, 0.04 },
							{ math.cos(angle) * 0.24, 0.6, math.sin(angle) * 0.24 },
							GOLD,
							{ material = "Foil", rot = { 0, -math.deg(angle) + 90, 45 } }
						)
					)
				end
				return points
			end)(),
			pair(p("Ellipsoid", { 0.07, 0.5, 0.7 }, { 0.58, 0.3, 0.4 }, "light", {
				reflectance = 0.2,
				rot = { 0, 30, -25 },
			}))
		),
	},
}

-- Mutações ----------------------------------------------------------------------
-- Trocam cor/material do corpo e somam peças; as peças do elemento continuam.
-- attribute vira um atributo no Model para o cliente animar (ex.: arco-íris).

local function specks(list: { { number } }, colors: { { number } }): { LookPart }
	local out: { LookPart } = {}
	for index, at in list do
		local color = colors[(index - 1) % #colors + 1]
		table.insert(out, p("Ball", { at[3] }, surf(at[1], at[2], 1), color, { neon = true }))
	end
	return out
end

local mutations = {
	Dourado = {
		body = { color = { 255, 205, 70 }, material = "Foil", reflectance = 0.35 },
		particles = "brilho_dourado",
		parts = {
			p("Block", { 0.1, 0.1, 0.02 }, surf(-40, 0.3, 1.01), WHITE, {
				neon = true,
				rot = face(-40, 45),
			}),
			p("Block", { 0.08, 0.08, 0.02 }, surf(60, -0.1, 1.01), WHITE, {
				neon = true,
				rot = face(60, 45),
			}),
			p("Block", { 0.07, 0.07, 0.02 }, surf(150, 0.2, 1.01), WHITE, {
				neon = true,
				rot = face(150, 45),
			}),
		},
	},
	ArcoIris = {
		body = { color = { 250, 240, 255 }, material = "SmoothPlastic", reflectance = 0.2 },
		attribute = "ArcoIris",
		parts = {
			p("Band", { 0.04, 0.13 }, { 0, 0.3, 0 }, { 255, 80, 80 }),
			p("Band", { 0.04, 0.13 }, { 0, 0.15, 0 }, { 255, 200, 70 }),
			p("Band", { 0.04, 0.13 }, { 0, 0, 0 }, { 90, 220, 110 }),
			p("Band", { 0.04, 0.13 }, { 0, -0.15, 0 }, { 80, 160, 255 }),
			p("Band", { 0.04, 0.13 }, { 0, -0.3, 0 }, { 170, 90, 255 }),
		},
	},
	Cosmico = {
		body = {
			color = { 45, 30, 100 },
			material = "Glass",
			reflectance = 0.3,
			transparency = 0.08,
		},
		particles = "poeira_estelar",
		parts = join(
			specks({
				{ -50, 0.3, 0.06 },
				{ 65, 0.05, 0.07 },
				{ 120, 0.3, 0.05 },
				{ 175, 0, 0.07 },
			}, { WHITE, { 140, 230, 255 }, { 255, 150, 230 } }),
			{
				-- Anel de planeta.
				p("Ellipsoid", { 1.9, 0.04, 1.9 }, { 0, 0.05, 0 }, { 190, 120, 255 }, {
					neon = true,
					transparency = 0.5,
					rot = { 12, 0, 8 },
				}),
			}
		),
	},
	-- Estilo pronto para uma mutação futura (ainda sem id em Config/Mutations).
	Cristal = {
		body = {
			color = { 200, 240, 255 },
			material = "Glass",
			reflectance = 0.4,
			transparency = 0.25,
		},
		particles = "brilho_dourado",
		parts = {
			p("Block", { 0.1, 0.3, 0.1 }, surf(70, 0.2, 1), { 220, 250, 255 }, {
				material = "Glass",
				transparency = 0.2,
				rot = { 0, 45, -30 },
			}),
			p("Block", { 0.08, 0.24, 0.08 }, surf(-80, 0, 1), { 220, 250, 255 }, {
				material = "Glass",
				transparency = 0.2,
				rot = { 0, 45, 35 },
			}),
			p("Block", { 0.09, 0.26, 0.09 }, surf(170, 0.25, 1), { 220, 250, 255 }, {
				material = "Glass",
				transparency = 0.2,
				rot = { 30, 45, 0 },
			}),
		},
	},
}

-- Partículas (textura padrão do Roblox, sem asset novo). size em espaço unitário.
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local particles = {
	brasas = {
		texture = FIRE,
		color = { 255, 150, 50 },
		rate = 6,
		lifetime = { 0.4, 0.8 },
		speed = { 0.5, 1.2 },
		size = 0.18,
		lightEmission = 1,
	},
	bolhas = {
		texture = SPARKLE,
		color = { 200, 235, 255 },
		rate = 3,
		lifetime = { 0.8, 1.4 },
		speed = { 0.3, 0.6 },
		size = 0.12,
		lightEmission = 0.3,
	},
	faiscas = {
		texture = SPARKLE,
		color = { 255, 250, 170 },
		rate = 4,
		lifetime = { 0.15, 0.35 },
		speed = { 1, 2 },
		size = 0.14,
		lightEmission = 1,
	},
	neve = {
		texture = SPARKLE,
		color = { 255, 255, 255 },
		rate = 3,
		lifetime = { 1, 1.6 },
		speed = { 0.2, 0.4 },
		size = 0.1,
		lightEmission = 0.5,
	},
	toxico = {
		texture = SMOKE,
		color = { 150, 255, 90 },
		rate = 3,
		lifetime = { 0.6, 1.1 },
		speed = { 0.3, 0.6 },
		size = 0.2,
		lightEmission = 0.4,
	},
	espirito = {
		texture = SMOKE,
		color = { 180, 240, 255 },
		rate = 3,
		lifetime = { 0.8, 1.4 },
		speed = { 0.2, 0.5 },
		size = 0.25,
		lightEmission = 0.6,
	},
	psi = {
		texture = SPARKLE,
		color = { 220, 130, 255 },
		rate = 3,
		lifetime = { 0.6, 1.2 },
		speed = { 0.3, 0.7 },
		size = 0.12,
		lightEmission = 0.8,
	},
	sombra = {
		texture = SMOKE,
		color = { 40, 30, 50 },
		rate = 3,
		lifetime = { 0.8, 1.4 },
		speed = { 0.2, 0.4 },
		size = 0.3,
		lightEmission = 0,
	},
	fada = {
		texture = SPARKLE,
		color = { 255, 200, 240 },
		rate = 4,
		lifetime = { 0.6, 1.2 },
		speed = { 0.2, 0.5 },
		size = 0.12,
		lightEmission = 1,
	},
	brilho_dourado = {
		texture = SPARKLE,
		color = { 255, 225, 120 },
		rate = 4,
		lifetime = { 0.5, 1 },
		speed = { 0.2, 0.5 },
		size = 0.14,
		lightEmission = 1,
	},
	poeira_estelar = {
		texture = SPARKLE,
		color = { 190, 160, 255 },
		rate = 5,
		lifetime = { 0.8, 1.5 },
		speed = { 0.1, 0.3 },
		size = 0.1,
		lightEmission = 1,
	},
}

local SlimeLooks = {
	elements = elements,
	variants = variants,
	categories = CATEGORIES,
	species = species,
	-- Peças do kit do 2º elemento somadas num mutante (só visual).
	hybridParts = 3,
	-- Slime sem espécie conhecida e chefes.
	defaultSpecies = speciesLook({ "nenhum", "nenhuma", "redondo", "sorriso", "nenhum" }, false),
	bossSpecies = speciesLook({ "nenhum", "nenhuma", "bravo", "presa", "nenhum" }, true),
	stars = stars,
	mutations = mutations,
	particles = particles,
	-- Para os testes: formas e tokens aceitos.
	shapes = { "Ball", "Block", "Wedge", "VCylinder", "ZCylinder", "Ellipsoid", "Band" },
	tokens = { "body", "dark", "light", "accent", "eye", "glint" },
}

return SlimeLooks
