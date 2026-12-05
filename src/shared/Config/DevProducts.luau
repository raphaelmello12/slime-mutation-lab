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
	-- Cosméticos entregues (só visual). Já ter o item não duplica.
	cosmeticIds: { string }?,
	-- Faixa de Fusion.robuxBrackets: o recibo dá 1 crédito de fusão dessa faixa.
	fusionCredit: string?,
	-- Rodada 5: deixa o ovo da incubadora pronto (ou guarda 1 pulo se não houver).
	incubatorSkip: boolean?,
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
	-- Cosméticos (Robux). Ids 2001+ são placeholders. Item puramente visual.
	{
		id = "cosm_coroa_dourada",
		displayName = "Coroa Dourada",
		productId = 2001,
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		cosmeticIds = { "coroa_dourada" },
	},
	{
		id = "cosm_chapeu_mago",
		displayName = "Chapéu de Mago",
		productId = 2002,
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		cosmeticIds = { "chapeu_mago" },
	},
	{
		id = "cosm_oculos_estrela",
		displayName = "Óculos Estrela",
		productId = 2003,
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		cosmeticIds = { "oculos_estrela" },
	},
	{
		id = "cosm_asas_anjo",
		displayName = "Asas de Anjo",
		productId = 2004,
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		cosmeticIds = { "asas_anjo" },
	},
	{
		id = "cosm_rastro_arcoiris",
		displayName = "Rastro Arco-íris",
		productId = 2005,
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		cosmeticIds = { "rastro_arcoiris" },
	},
	{
		id = "pacote_realeza",
		displayName = "Pacote Realeza (cosméticos)",
		productId = 2010,
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		cosmeticIds = { "coroa_dourada", "asas_anjo", "rastro_arcoiris" },
	},
	-- Fusão com Robux (rodada 4). Ids 3001+ são PLACEHOLDERS. Só pagam as moedas de
	-- uma fusão: os dois slimes iguais continuam obrigatórios (estrela não se compra).
	{
		id = "fusao_robux_p",
		displayName = "Fusão P (até 2.500 moedas)",
		productId = 3001,
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		fusionCredit = "fusao_p",
	},
	{
		id = "fusao_robux_m",
		displayName = "Fusão M (até 6.000 moedas)",
		productId = 3002,
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		fusionCredit = "fusao_m",
	},
	{
		id = "fusao_robux_g",
		displayName = "Fusão G (até 15.000 moedas)",
		productId = 3003,
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		fusionCredit = "fusao_g",
	},
	{
		id = "fusao_robux_xg",
		displayName = "Fusão XG (até 60.000 moedas)",
		productId = 3004,
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		fusionCredit = "fusao_xg",
	},
	-- Laboratório de Mutação (rodada 5). Id 4001 é PLACEHOLDER. Só pula o timer:
	-- o sorteio do ovo é o mesmo, e os pais continuam obrigatórios.
	{
		id = "pular_incubadora",
		displayName = "Pular incubadora",
		productId = 4001,
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		incubatorSkip = true,
	},
}

return DevProducts
