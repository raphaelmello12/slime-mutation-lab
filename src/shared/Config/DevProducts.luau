--!strict

-- Rodada 6: TODOS os productId são placeholders (0). Crie cada produto no Creator
-- Hub → Monetização → Developer Products e troque o 0 pelo id real (lista em
-- NOTES-RODADA-6.md). Com 0, o botão de compra avisa "produto ainda não criado" e
-- o recibo nunca casa com o produto (Receipts.findProduct ignora id 0).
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
	-- Rodada 6.
	coins: number?,
	-- Oferta única por conta. Recibo repetido (raro) vira `onceFallbackCoins`.
	onceOnly: boolean?,
	onceFallbackCoins: number?,
	-- Sorte do Servidor: todos os jogadores do servidor ganham (Config/Monetization).
	serverLuck: boolean?,
	-- Treino Turbo: 1 crédito de treino Robux (sem recarga, até 90%).
	trainingCredit: boolean?,
	-- Texto e preço sugerido para a loja (placeholder).
	robuxLabel: number?,
	category: string?,
}

local DevProducts: { DevProductDef } = {
	{
		id = "pacote_cargas_super",
		displayName = "Pacote de Cargas Super",
		productId = 0,
		grants = { { chargeId = "carga_super", amount = 5 } },
		luckBonus = 0,
		durationSeconds = 0,
	},
	{
		id = "pacote_cargas_mestras",
		displayName = "Pacote de Cargas Mestras",
		productId = 0,
		grants = { { chargeId = "carga_mestra", amount = 3 } },
		luckBonus = 0,
		durationSeconds = 0,
	},
	{
		id = "pocao_sorte",
		displayName = "Poção de sorte",
		productId = 0,
		grants = {},
		luckBonus = 1,
		durationSeconds = 15 * 60,
	},
	-- Cosméticos (Robux). Ids 2001+ são placeholders. Item puramente visual.
	{
		id = "cosm_coroa_dourada",
		displayName = "Coroa Dourada",
		productId = 0,
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		cosmeticIds = { "coroa_dourada" },
	},
	{
		id = "cosm_chapeu_mago",
		displayName = "Chapéu de Mago",
		productId = 0,
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		cosmeticIds = { "chapeu_mago" },
	},
	{
		id = "cosm_oculos_estrela",
		displayName = "Óculos Estrela",
		productId = 0,
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		cosmeticIds = { "oculos_estrela" },
	},
	{
		id = "cosm_asas_anjo",
		displayName = "Asas de Anjo",
		productId = 0,
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		cosmeticIds = { "asas_anjo" },
	},
	{
		id = "cosm_rastro_arcoiris",
		displayName = "Rastro Arco-íris",
		productId = 0,
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		cosmeticIds = { "rastro_arcoiris" },
	},
	{
		id = "pacote_realeza",
		displayName = "Pacote Realeza (cosméticos)",
		productId = 0,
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
		productId = 0,
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		fusionCredit = "fusao_p",
	},
	{
		id = "fusao_robux_m",
		displayName = "Fusão M (até 6.000 moedas)",
		productId = 0,
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		fusionCredit = "fusao_m",
	},
	{
		id = "fusao_robux_g",
		displayName = "Fusão G (até 15.000 moedas)",
		productId = 0,
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		fusionCredit = "fusao_g",
	},
	{
		id = "fusao_robux_xg",
		displayName = "Fusão XG (até 60.000 moedas)",
		productId = 0,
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
		productId = 0,
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		incubatorSkip = true,
	},
	-- Rodada 6 -------------------------------------------------------------------
	{
		id = "pacote_inicial",
		displayName = "Pacote Inicial (oferta única)",
		productId = 0,
		robuxLabel = 99,
		category = "oferta",
		grants = {
			{ chargeId = "carga_super", amount = 3 },
			{ chargeId = "carga_mestra", amount = 1 },
		},
		luckBonus = 0,
		durationSeconds = 0,
		coins = 3000,
		onceOnly = true,
		onceFallbackCoins = 3000,
	},
	{
		id = "sorte_servidor",
		displayName = "Sorte do Servidor (15 min)",
		productId = 0,
		robuxLabel = 149,
		category = "sorte",
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		serverLuck = true,
	},
	{
		id = "treino_turbo",
		displayName = "Treino Turbo",
		productId = 0,
		robuxLabel = 25,
		category = "treino",
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		trainingCredit = true,
	},
	{
		id = "moedas_p",
		displayName = "Saco de Moedas (5.000)",
		productId = 0,
		robuxLabel = 49,
		category = "moedas",
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		coins = 5000,
	},
	{
		id = "moedas_m",
		displayName = "Baú de Moedas (20.000)",
		productId = 0,
		robuxLabel = 149,
		category = "moedas",
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		coins = 20000,
	},
	{
		id = "moedas_g",
		displayName = "Cofre de Moedas (75.000)",
		productId = 0,
		robuxLabel = 449,
		category = "moedas",
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		coins = 75000,
	},
}

return DevProducts
