--!strict

-- Cargas de Contenção entram na Pistola de Vácuo. Cada uso consome uma carga.
-- auraId vazio não grava aura. softCost > 0 vende por moeda (preço de 1;
-- pacotes x10/x50 com desconto em Config/Economy.chargeShop).
-- Rodada 13: o nível de PlayerLevel.chargeLevels trava só a COMPRA com moedas;
-- carga que o jogador tem sempre pode ser usada.
-- devProductId > 0 é placeholder de Developer Product (recibo ainda não ligado).
-- Super e Mestra também caem de chefes: pagar só enche o pente mais rápido.
-- premium = true (Robux): com Combat.capture.premiumAffectsChance = true (rodada 4,
-- decisão do Raphael) a chance é multiplicada (~1,9x na Super) E a captura sempre
-- grava a aura. Comum derrotado: Básica 8%, Boa 10,8%, Super 15,2%, Mestra 20%.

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
		-- Rodada 13: 20 → 15 (x10 por 135, x50 por 600 = 12 cada; Config/Economy).
		softCost = 15,
		devProductId = 0,
		premium = false,
	},
	{
		id = "carga_boa",
		displayName = "Carga de Contenção Boa",
		multiplier = 1.35,
		auraId = "",
		-- Rodada 13: 90 → 40 (a Boa custava 4,5× a Básica por +35% de chance).
		softCost = 40,
		devProductId = 0,
		premium = false,
	},
	{
		id = "carga_super",
		displayName = "Carga de Contenção Super",
		multiplier = 1.9,
		auraId = "Brilho",
		-- Rodada 10 (5c + regra de ouro): também à venda por moedas (nv 12), caro.
		softCost = 2500,
		devProductId = 0,
		premium = true,
	},
	{
		id = "carga_mestra",
		displayName = "Carga de Contenção Mestra",
		multiplier = 2.5,
		auraId = "Prisma",
		-- Rodada 10: à venda por moedas a partir do nv 25.
		softCost = 15000,
		devProductId = 0,
		premium = true,
	},
}

return Charges
