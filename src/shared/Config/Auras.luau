--!strict

-- Cosmético puro. Não entra em renda, Poder nem dano.
-- O cliente liga Highlight e ParticleEmitter por id.

export type AuraDef = {
	id: string,
	displayName: string,
	highlightColor: { number },
	particleColor: { number },
	particleRate: number,
	-- Na fusão fica a aura de maior rank.
	rank: number,
}

local Auras: { AuraDef } = {
	{
		id = "Brilho",
		displayName = "Brilho",
		highlightColor = { 186, 230, 255 },
		particleColor = { 220, 245, 255 },
		particleRate = 6,
		rank = 1,
	},
	{
		id = "Prisma",
		displayName = "Prisma",
		highlightColor = { 255, 170, 214 },
		particleColor = { 186, 255, 214 },
		particleRate = 14,
		rank = 2,
	},
	-- Rodada 7: aura do evento de Natal (drop raro do Monarca Natalino e presente
	-- do dia 25 do calendário). Só cosmética, como as outras.
	{
		id = "aurora_natalina",
		displayName = "Aurora Natalina",
		highlightColor = { 120, 255, 190 },
		particleColor = { 200, 255, 230 },
		particleRate = 16,
		rank = 3,
	},
}

return Auras
