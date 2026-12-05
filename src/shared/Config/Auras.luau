--!strict

-- Cosmético puro. Não entra em renda, Poder nem dano.
-- O cliente liga Highlight e ParticleEmitter por id.

export type AuraDef = {
	id: string,
	displayName: string,
	highlightColor: { number },
	particleColor: { number },
	particleRate: number,
}

local Auras: { AuraDef } = {
	{
		id = "Brilho",
		displayName = "Brilho",
		highlightColor = { 186, 230, 255 },
		particleColor = { 220, 245, 255 },
		particleRate = 6,
	},
	{
		id = "Prisma",
		displayName = "Prisma",
		highlightColor = { 255, 170, 214 },
		particleColor = { 186, 255, 214 },
		particleRate = 14,
	},
}

return Auras
