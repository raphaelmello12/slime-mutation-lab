--!strict

-- Cada mutação é um teste à parte. Se mais de uma sair, só a de maior `rank` fica.
-- `multiplier` é a renda. `statMultiplier` é o Poder. Nenhum dos dois empilha.

export type MutationDef = {
	id: string,
	displayName: string,
	chance: number,
	multiplier: number,
	statMultiplier: number,
	rank: number,
}

local Mutations: { MutationDef } = {
	{
		id = "Dourado",
		displayName = "Dourado",
		chance = 1 / 50,
		multiplier = 2,
		statMultiplier = 1.1,
		rank = 1,
	},
	{
		id = "ArcoIris",
		displayName = "Arco-íris",
		chance = 1 / 500,
		multiplier = 5,
		statMultiplier = 1.2,
		rank = 2,
	},
	{
		id = "Cosmico",
		displayName = "Cósmico",
		chance = 1 / 5000,
		multiplier = 20,
		statMultiplier = 1.35,
		rank = 3,
	},
}

return Mutations
