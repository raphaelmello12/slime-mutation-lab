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
	-- Chance de captura com a Carga Básica, pistola nível 1 e sorte 1 com o
	-- selvagem derrotado (atordoado) ou quase sem HP. HP cheio = 25% disto.
	-- Rodada 4 (cópias escassas por causa da fusão): Comum 8%, Incomum 5%,
	-- Raro 3%, Épico 1,5%, Lendário 0,7%, Mítico 0,3%.
	captureBase: number,
	-- Falhas seguidas dessa raridade até a próxima captura ser garantida
	-- (~2,5x as tentativas esperadas, para não virar o caminho normal).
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
		captureBase = 0.08,
		capturePity = 30,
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
		captureBase = 0.05,
		capturePity = 50,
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
		captureBase = 0.03,
		capturePity = 80,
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
		captureBase = 0.015,
		capturePity = 160,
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
		captureBase = 0.007,
		capturePity = 350,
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
		captureBase = 0.003,
		capturePity = 800,
	},
}

return Rarities
