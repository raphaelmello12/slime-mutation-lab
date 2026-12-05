--!strict

-- Pesos das zonas 4–6. A soma é 1000:
-- 550 = 55%, 270 = 27%, 120 = 12%, 50 = 5%, 9 = 0,9%, 1 = 0,1%.
-- Zonas 1–3 trocam Lendário para 10 (1%) e Mítico para 0. Ver Zones.luau.
-- luckExponent 1 só em Épico, Lendário e Mítico: a sorte multiplica esses pesos.
-- hatchPity é o número de chocas sem essa raridade ou melhor até garantir o piso.

export type RarityId = "Comum" | "Incomum" | "Raro" | "Epico" | "Lendario" | "Mitico"

export type RarityDef = {
	id: RarityId,
	displayName: string,
	weight: number,
	luckExponent: number,
	order: number,
	hatchPity: number,
	color: { number },
	-- Multiplica HP/ATK/DEF/SPD na batalha. Não mexe na renda.
	statMultiplier: number,
	-- Chance base de captura com carga x1, pistola nível 1, HP cheio e sorte 1.
	captureBase: number,
	-- Falhas seguidas dessa raridade até a próxima captura ser garantida.
	capturePity: number,
}

local Rarities: { RarityDef } = {
	{
		id = "Comum",
		displayName = "Comum",
		weight = 550,
		luckExponent = 0,
		order = 1,
		hatchPity = 0,
		color = { 176, 184, 196 },
		statMultiplier = 1,
		captureBase = 0.45,
		capturePity = 8,
	},
	{
		id = "Incomum",
		displayName = "Incomum",
		weight = 270,
		luckExponent = 0,
		order = 2,
		hatchPity = 0,
		color = { 96, 196, 120 },
		statMultiplier = 1.04,
		captureBase = 0.3,
		capturePity = 12,
	},
	{
		id = "Raro",
		displayName = "Raro",
		weight = 120,
		luckExponent = 0,
		order = 3,
		hatchPity = 0,
		color = { 80, 160, 240 },
		statMultiplier = 1.08,
		captureBase = 0.18,
		capturePity = 20,
	},
	{
		id = "Epico",
		displayName = "Épico",
		weight = 50,
		luckExponent = 1,
		order = 4,
		hatchPity = 40,
		color = { 176, 112, 232 },
		statMultiplier = 1.12,
		captureBase = 0.1,
		capturePity = 30,
	},
	{
		id = "Lendario",
		displayName = "Lendário",
		weight = 9,
		luckExponent = 1,
		order = 5,
		hatchPity = 250,
		color = { 240, 180, 64 },
		statMultiplier = 1.18,
		captureBase = 0.05,
		capturePity = 45,
	},
	{
		id = "Mitico",
		displayName = "Mítico",
		weight = 1,
		luckExponent = 1,
		order = 6,
		hatchPity = 2500,
		color = { 240, 96, 128 },
		statMultiplier = 1.25,
		captureBase = 0.02,
		capturePity = 60,
	},
}

return Rarities
