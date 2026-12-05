--!strict

-- kind "wild" pode ser capturado. kind "boss" só dá drop.
-- coopPlayers > 1 marca o chefe como cooperativo; a luta em si com vários
-- jogadores ainda é um stub (veja CoopBoss). Solo usa o mesmo resolver.
-- slime_fada_04 é o drop mais raro e não está em ovo nem em produto pago.

export type DropDef = {
	id: string,
	displayName: string,
	kind: string,
	weight: number,
	luckExponent: number,
	amount: number?,
	chargeId: string?,
	capsuleId: string?,
	eggId: string?,
	slimeId: string?,
	cosmeticId: string?,
	catalystId: string?,
	pityGroup: string?,
	pityAt: number?,
}

export type EncounterDef = {
	id: string,
	displayName: string,
	zoneId: string,
	kind: string,
	coopPlayers: number,
	level: number,
	slimePool: { { slimeId: string, weight: number } }?,
	elementId: string?,
	rarityId: string?,
	baseStats: { hp: number, atk: number, def: number, spd: number }?,
	drops: { DropDef },
}

local Encounters: { EncounterDef } = {
	{
		id = "selvagem_clareira",
		displayName = "Selvagem da Clareira",
		zoneId = "clareira",
		kind = "wild",
		coopPlayers = 1,
		level = 1,
		slimePool = {
			{ slimeId = "slime_normal_01", weight = 1 },
			{ slimeId = "slime_planta_01", weight = 1 },
			{ slimeId = "slime_inseto_01", weight = 1 },
		},
		drops = {
			{
				id = "clareira_moedas",
				displayName = "Moedas da clareira",
				kind = "currency",
				weight = 700,
				luckExponent = 0,
				amount = 15,
			},
			{
				id = "clareira_carga",
				displayName = "Carga de Contenção Básica",
				kind = "charge",
				weight = 220,
				luckExponent = 0.5,
				chargeId = "carga_basica",
				amount = 1,
			},
			{
				id = "clareira_ovo",
				displayName = "Ovo da Clareira",
				kind = "egg",
				weight = 60,
				luckExponent = 1,
				eggId = "ovo_clareira",
				amount = 1,
			},
			{
				id = "clareira_folhinha",
				displayName = "Folhinha",
				kind = "cosmetic",
				weight = 20,
				luckExponent = 2,
				cosmeticId = "folhinha",
				amount = 1,
			},
		},
	},
	{
		id = "boss_caverna",
		displayName = "Guardião da Caverna",
		zoneId = "caverna",
		kind = "boss",
		coopPlayers = 4,
		level = 12,
		elementId = "Pedra",
		rarityId = "Epico",
		baseStats = { hp = 520, atk = 30, def = 34, spd = 8 },
		drops = {
			{
				id = "caverna_moedas",
				displayName = "Bolsa de moedas",
				kind = "currency",
				weight = 560,
				luckExponent = 0,
				amount = 80,
			},
			{
				id = "caverna_carga_boa",
				displayName = "Carga de Contenção Boa",
				kind = "charge",
				weight = 220,
				luckExponent = 0.5,
				chargeId = "carga_boa",
				amount = 1,
			},
			{
				id = "caverna_carga_super",
				displayName = "Carga de Contenção Super",
				kind = "charge",
				weight = 120,
				luckExponent = 1,
				chargeId = "carga_super",
				amount = 1,
			},
			{
				id = "caverna_ovo",
				displayName = "Ovo da Caverna",
				kind = "egg",
				weight = 60,
				luckExponent = 1,
				eggId = "ovo_caverna",
				amount = 1,
			},
			{
				id = "caverna_catalisador",
				displayName = "Catalisador de mutação",
				kind = "catalyst",
				weight = 30,
				luckExponent = 2,
				catalystId = "catalisador_mutacao",
				amount = 1,
				pityGroup = "catalisador_caverna",
				pityAt = 25,
			},
			{
				id = "caverna_exclusivo",
				displayName = "Fada 4",
				kind = "slime",
				weight = 10,
				luckExponent = 3,
				slimeId = "slime_fada_04",
				amount = 1,
				pityGroup = "exclusivo_caverna",
				pityAt = 40,
			},
		},
	},
}

return Encounters
