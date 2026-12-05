--!strict

-- Cargas de Contenção entram na Pistola de Vácuo. Cada uso consome uma carga.
-- auraId vazio não grava aura. softCost > 0 vende por moeda.
-- devProductId > 0 é placeholder de Developer Product (recibo ainda não ligado).
-- Super e Mestra também caem de chefes: pagar só enche o pente mais rápido.
-- premium = true: com Combat.capture.premiumAffectsChance = false (padrão),
-- a carga só grava a aura e a chance usa multiplicador 1 (sem pagar para ganhar).

export type ChargeDef = {
	id: string,
	displayName: string,
	multiplier: number,
	auraId: string,
	softCost: number,
	devProductId: number,
	premium: boolean,
}

local Charges: { ChargeDef } = {
	{
		id = "carga_basica",
		displayName = "Carga de Contenção Básica",
		multiplier = 1,
		auraId = "",
		softCost = 20,
		devProductId = 0,
		premium = false,
	},
	{
		id = "carga_boa",
		displayName = "Carga de Contenção Boa",
		multiplier = 1.35,
		auraId = "",
		softCost = 90,
		devProductId = 0,
		premium = false,
	},
	{
		id = "carga_super",
		displayName = "Carga de Contenção Super",
		multiplier = 1.8,
		auraId = "Brilho",
		softCost = 0,
		devProductId = 1001,
		premium = true,
	},
	{
		id = "carga_mestra",
		displayName = "Carga de Contenção Mestra",
		multiplier = 2.6,
		auraId = "Prisma",
		softCost = 0,
		devProductId = 1002,
		premium = true,
	},
}

return Charges
