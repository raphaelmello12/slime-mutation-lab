--!strict

-- Aura própria de raridade. Lendário e Mítico SEMPRE têm a sua, somada à aura
-- de captura (Brilho/Prisma). Cosmético puro: não entra em renda, Poder nem dano.

export type RarityAuraDef = {
	id: string,
	rarityId: string,
	displayName: string,
	-- "raios" = raios dourados saindo do corpo; "redemoinho" = estrelas girando.
	style: string,
	primaryColor: { number },
	secondaryColor: { number },
}

local RarityAuras: { RarityAuraDef } = {
	{
		id = "raios_dourados",
		rarityId = "Lendario",
		displayName = "Raios Dourados",
		style = "raios",
		primaryColor = { 255, 210, 80 },
		secondaryColor = { 255, 245, 190 },
	},
	{
		id = "redemoinho_cosmico",
		rarityId = "Mitico",
		displayName = "Redemoinho Cósmico",
		style = "redemoinho",
		primaryColor = { 150, 90, 255 },
		secondaryColor = { 90, 220, 255 },
	},
}

return RarityAuras
