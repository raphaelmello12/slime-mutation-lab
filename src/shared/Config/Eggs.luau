--!strict

-- Cada ovo lista slimes, não raridades. A raridade vem do slime.
-- O sorteio usa os pesos globais das raridades presentes neste ovo.
-- ovo_ruinas (zona 4) cobre todas as raridades, inclusive Mítico.
-- slime_fada_04 fica de fora: drop exclusivo do chefe, nunca um produto pago.

export type EggLoot = {
	slimeId: string,
	weight: number,
}

export type EggDef = {
	id: string,
	displayName: string,
	cost: number,
	zoneId: string,
	loot: { EggLoot },
}

local Eggs: { EggDef } = {
	{
		id = "ovo_clareira",
		displayName = "Ovo da Clareira",
		-- Rodada 4: 50 → 300 (cada Comum do ovo custa ~2.200 moedas por cópia;
		-- ovo é fonte secundária de cópias, captura é a principal).
		cost = 300,
		zoneId = "clareira",
		loot = {
			{ slimeId = "slime_normal_01", weight = 1 },
			{ slimeId = "slime_normal_03", weight = 1 },
			{ slimeId = "slime_fogo_01", weight = 1 },
			{ slimeId = "slime_fogo_03", weight = 1 },
			{ slimeId = "slime_normal_02", weight = 1 },
			{ slimeId = "slime_fogo_02", weight = 1 },
			{ slimeId = "slime_agua_02", weight = 1 },
			{ slimeId = "slime_lutador_03", weight = 1 },
			{ slimeId = "slime_veneno_03", weight = 1 },
		},
	},
	{
		id = "ovo_caverna",
		displayName = "Ovo da Caverna",
		-- Rodada 8: 400 → 1.200 (5,6% de Lendário por 400 dava lucro vendendo ao
		-- Comprador; ver tools/simulate_economy e a regra anti-arbitragem).
		cost = 1200,
		zoneId = "caverna",
		loot = {
			{ slimeId = "slime_terra_03", weight = 1 },
			{ slimeId = "slime_voador_03", weight = 1 },
			{ slimeId = "slime_psiquico_03", weight = 1 },
			{ slimeId = "slime_normal_04", weight = 1 },
			{ slimeId = "slime_fogo_04", weight = 1 },
			{ slimeId = "slime_agua_04", weight = 1 },
			{ slimeId = "slime_voador_04", weight = 1 },
			{ slimeId = "slime_psiquico_04", weight = 1 },
		},
	},
	{
		id = "ovo_abismo",
		displayName = "Ovo do Abismo",
		-- Rodada 8: 2.500 → 500 (era quase só Comum por um preço alto).
		cost = 500,
		zoneId = "abismo",
		loot = {
			{ slimeId = "slime_normal_01", weight = 1 },
			{ slimeId = "slime_normal_03", weight = 1 },
			{ slimeId = "slime_normal_02", weight = 1 },
			{ slimeId = "slime_fogo_02", weight = 1 },
			{ slimeId = "slime_lutador_03", weight = 1 },
			{ slimeId = "slime_veneno_03", weight = 1 },
			{ slimeId = "slime_normal_04", weight = 1 },
			{ slimeId = "slime_fogo_04", weight = 1 },
			{ slimeId = "slime_voador_04", weight = 1 },
			{ slimeId = "slime_psiquico_04", weight = 1 },
		},
	},
	{
		id = "ovo_ruinas",
		displayName = "Ovo das Ruínas",
		-- Rodada 8: 8.000 → 600 (mesmo motivo; ainda tem 0,1% de Mítico).
		cost = 600,
		zoneId = "ruinas",
		loot = {
			{ slimeId = "slime_normal_01", weight = 1 },
			{ slimeId = "slime_normal_03", weight = 1 },
			{ slimeId = "slime_normal_02", weight = 1 },
			{ slimeId = "slime_fogo_02", weight = 1 },
			{ slimeId = "slime_lutador_03", weight = 1 },
			{ slimeId = "slime_veneno_03", weight = 1 },
			{ slimeId = "slime_normal_04", weight = 1 },
			{ slimeId = "slime_fogo_04", weight = 1 },
			{ slimeId = "slime_voador_04", weight = 1 },
			{ slimeId = "slime_psiquico_04", weight = 1 },
			{ slimeId = "slime_sombrio_04", weight = 1 },
			{ slimeId = "slime_metal_04", weight = 1 },
		},
	},
}

return Eggs
