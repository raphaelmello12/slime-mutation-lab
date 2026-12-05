--!strict

-- Rodada 8: estilo GENÉRICO de raridade. Um módulo só (shared/RarityStyle) serve
-- slimes, ovos, cosméticos e itens futuros. Ids e pesos vêm de Config/Rarities;
-- aqui fica só o que é visual: gradiente do cartão, cor do texto, animação de
-- chocagem e anúncio no servidor.
--
-- hatch:
--   seconds      duração da revelação (sem contar o pular)
--   shakes       quantos balanços antes de rachar
--   cracks       rachaduras visíveis antes de abrir
--   particles    partículas na explosão
--   rays         raios de luz atrás do slime (0 = sem)
--   flash        cor do clarão
--   rainbow      tela arco-íris (só Mítico)
--   stars        estrelas caindo (Mítico)
--   soundKey     chave em Config/Audio.effects (placeholder 0 = silêncio)
--   music        música própria (Mítico)

export type HatchStyle = {
	seconds: number,
	shakes: number,
	cracks: number,
	particles: number,
	rays: number,
	flash: { number },
	rainbow: boolean,
	stars: boolean,
	soundKey: string,
	music: boolean,
}

export type Style = {
	gradient: { { number } },
	text: { number },
	stroke: { number },
	hatch: HatchStyle,
}

local function hatch(
	seconds: number,
	shakes: number,
	cracks: number,
	particles: number,
	rays: number,
	flash: { number },
	extra: { [string]: any }?
): HatchStyle
	local style: any = {
		seconds = seconds,
		shakes = shakes,
		cracks = cracks,
		particles = particles,
		rays = rays,
		flash = flash,
		rainbow = false,
		stars = false,
		soundKey = "choca",
		music = false,
	}
	for key, value in extra or {} do
		style[key] = value
	end
	return style
end

local RarityStyle = {
	byRarity = {
		Comum = {
			gradient = { { 205, 212, 222 }, { 140, 148, 162 } },
			text = { 255, 255, 255 },
			stroke = { 70, 76, 88 },
			hatch = hatch(2.2, 3, 2, 12, 0, { 255, 255, 255 }),
		},
		Incomum = {
			gradient = { { 140, 230, 150 }, { 50, 150, 80 } },
			text = { 255, 255, 255 },
			stroke = { 24, 80, 40 },
			hatch = hatch(2.6, 4, 2, 18, 0, { 200, 255, 210 }),
		},
		Raro = {
			gradient = { { 120, 200, 255 }, { 40, 100, 210 } },
			text = { 255, 255, 255 },
			stroke = { 20, 50, 120 },
			hatch = hatch(3.2, 5, 3, 28, 6, { 180, 220, 255 }, { soundKey = "choca_raro" }),
		},
		Epico = {
			gradient = { { 210, 150, 255 }, { 120, 50, 200 } },
			text = { 255, 255, 255 },
			stroke = { 60, 20, 110 },
			hatch = hatch(3.8, 6, 3, 40, 8, { 230, 190, 255 }, { soundKey = "choca_epico" }),
		},
		Lendario = {
			gradient = { { 255, 225, 110 }, { 230, 130, 30 } },
			text = { 255, 255, 255 },
			stroke = { 120, 60, 10 },
			hatch = hatch(
				4.8,
				7,
				4,
				70,
				12,
				{ 255, 235, 150 },
				{ stars = true, soundKey = "choca_lendario" }
			),
		},
		Mitico = {
			gradient = { { 255, 130, 200 }, { 120, 90, 255 } },
			text = { 255, 255, 255 },
			stroke = { 80, 20, 90 },
			hatch = hatch(
				6.5,
				9,
				5,
				120,
				18,
				{ 255, 255, 255 },
				{ rainbow = true, stars = true, soundKey = "choca_mitico", music = true }
			),
		},
	} :: { [string]: Style },
	-- Anúncio no servidor (0.3): chat a partir de `chatMin`; banner na tela de
	-- todos a partir de `bannerMin` (ids de Config/Rarities).
	announce = {
		chatMin = "Raro",
		bannerMin = "Lendario",
		bannerSeconds = 6,
	},
}

return RarityStyle
