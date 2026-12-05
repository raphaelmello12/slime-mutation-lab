--!strict

-- Dezoito elementos genéricos, no espírito de um sistema clássico de tipos.
-- Só nomes. Sem criatura, sprite ou nome de franquia.
-- color é só visual (cor do slime no mundo e no frasco).

export type ElementDef = {
	id: string,
	displayName: string,
	order: number,
	color: { number },
}

local Elements: { ElementDef } = {
	{ id = "Normal", displayName = "Normal", order = 1, color = { 214, 214, 200 } },
	{ id = "Fogo", displayName = "Fogo", order = 2, color = { 255, 120, 70 } },
	{ id = "Agua", displayName = "Água", order = 3, color = { 80, 160, 255 } },
	{ id = "Planta", displayName = "Planta", order = 4, color = { 110, 210, 100 } },
	{ id = "Eletrico", displayName = "Elétrico", order = 5, color = { 255, 220, 60 } },
	{ id = "Gelo", displayName = "Gelo", order = 6, color = { 170, 235, 255 } },
	{ id = "Lutador", displayName = "Lutador", order = 7, color = { 200, 90, 70 } },
	{ id = "Veneno", displayName = "Veneno", order = 8, color = { 170, 90, 210 } },
	{ id = "Terra", displayName = "Terra", order = 9, color = { 200, 160, 90 } },
	{ id = "Voador", displayName = "Voador", order = 10, color = { 170, 190, 255 } },
	{ id = "Psiquico", displayName = "Psíquico", order = 11, color = { 255, 110, 170 } },
	{ id = "Inseto", displayName = "Inseto", order = 12, color = { 170, 200, 60 } },
	{ id = "Pedra", displayName = "Pedra", order = 13, color = { 160, 140, 110 } },
	{ id = "Fantasma", displayName = "Fantasma", order = 14, color = { 120, 100, 170 } },
	{ id = "Dragao", displayName = "Dragão", order = 15, color = { 110, 80, 230 } },
	{ id = "Sombrio", displayName = "Sombrio", order = 16, color = { 90, 80, 90 } },
	{ id = "Metal", displayName = "Metal", order = 17, color = { 180, 185, 200 } },
	{ id = "Fada", displayName = "Fada", order = 18, color = { 255, 170, 220 } },
}

return Elements
