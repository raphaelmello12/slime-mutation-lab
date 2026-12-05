--!strict

-- Dezoito elementos genéricos, no espírito de um sistema clássico de tipos.
-- Só nomes. Sem criatura, sprite ou nome de franquia.

export type ElementDef = {
	id: string,
	displayName: string,
	order: number,
}

local Elements: { ElementDef } = {
	{ id = "Normal", displayName = "Normal", order = 1 },
	{ id = "Fogo", displayName = "Fogo", order = 2 },
	{ id = "Agua", displayName = "Água", order = 3 },
	{ id = "Planta", displayName = "Planta", order = 4 },
	{ id = "Eletrico", displayName = "Elétrico", order = 5 },
	{ id = "Gelo", displayName = "Gelo", order = 6 },
	{ id = "Lutador", displayName = "Lutador", order = 7 },
	{ id = "Veneno", displayName = "Veneno", order = 8 },
	{ id = "Terra", displayName = "Terra", order = 9 },
	{ id = "Voador", displayName = "Voador", order = 10 },
	{ id = "Psiquico", displayName = "Psíquico", order = 11 },
	{ id = "Inseto", displayName = "Inseto", order = 12 },
	{ id = "Pedra", displayName = "Pedra", order = 13 },
	{ id = "Fantasma", displayName = "Fantasma", order = 14 },
	{ id = "Dragao", displayName = "Dragão", order = 15 },
	{ id = "Sombrio", displayName = "Sombrio", order = 16 },
	{ id = "Metal", displayName = "Metal", order = 17 },
	{ id = "Fada", displayName = "Fada", order = 18 },
}

return Elements
