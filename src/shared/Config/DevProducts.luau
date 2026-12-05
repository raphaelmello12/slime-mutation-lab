--!strict

-- Ids de produto são placeholders. Não publicar cobrança com eles.
-- Nenhum produto entrega slime, aura exclusiva ou item fora das tabelas de drop.
-- Pagar aumenta estoque ou sorte; o raro continua caindo no jogo.

export type ProductGrant = {
	chargeId: string,
	amount: number,
}

export type DevProductDef = {
	id: string,
	displayName: string,
	productId: number,
	grants: { ProductGrant },
	-- Soma na sorte base enquanto durar. 0 = produto sem sorte.
	luckBonus: number,
	-- Duração da sorte em segundos. Comprar de novo soma tempo (teto em Constants).
	durationSeconds: number,
}

local DevProducts: { DevProductDef } = {
	{
		id = "pacote_cargas_super",
		displayName = "Pacote de Cargas Super",
		productId = 1001,
		grants = { { chargeId = "carga_super", amount = 5 } },
		luckBonus = 0,
		durationSeconds = 0,
	},
	{
		id = "pacote_cargas_mestras",
		displayName = "Pacote de Cargas Mestras",
		productId = 1002,
		grants = { { chargeId = "carga_mestra", amount = 3 } },
		luckBonus = 0,
		durationSeconds = 0,
	},
	{
		id = "pocao_sorte",
		displayName = "Poção de sorte",
		productId = 1003,
		grants = {},
		luckBonus = 1,
		durationSeconds = 15 * 60,
	},
}

return DevProducts
