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
	-- Rodada 6. Rodada 8: NENHUM produto pode dar moedas (Config/Policy).
	coins: number?,
	-- Rodada 8: Ovos Premium, crédito de reroll garantido e de slime direto.
	premiumEggs: number?,
	rerollCredit: boolean?,
	directSlimeCredit: boolean?,
	-- Oferta única por conta. Recibo repetido (raro) vira `onceFallbackCoins`.
	onceOnly: boolean?,
	onceFallbackCoins: number?,
	-- Sorte do Servidor: todos os jogadores do servidor ganham (Config/Monetization).
	serverLuck: boolean?,
	-- Treino Turbo: 1 crédito de treino Robux (sem recarga, até 90%).
	trainingCredit: boolean?,
	-- Rodada 10: espaços extras no laboratório (inventário de slimes).
	slots: number?,
	-- Texto e preço sugerido para a loja (placeholder).
	robuxLabel: number?,
	category: string?,
}

local DevProducts: { DevProductDef } = {
	{
		id = "pacote_cargas_super",
		displayName = "Pacote de Cargas Super",
		robuxLabel = 99,
		productId = 0,
		grants = { { chargeId = "carga_super", amount = 5 } },
		luckBonus = 0,
		durationSeconds = 0,
	},
	{
		id = "pacote_cargas_mestras",
		displayName = "Pacote de Cargas Mestras",
		robuxLabel = 149,
		productId = 0,
		grants = { { chargeId = "carga_mestra", amount = 3 } },
		luckBonus = 0,
		durationSeconds = 0,
	},
	{
		id = "pocao_sorte",
		displayName = "Poção de sorte",
		robuxLabel = 49,
		productId = 0,
		grants = {},
		luckBonus = 1,
		durationSeconds = 15 * 60,
	},
	-- Cosméticos (Robux). Ids 2001+ são placeholders. Item puramente visual.
	{
		id = "cosm_coroa_dourada",
		displayName = "Coroa Dourada",
		robuxLabel = 99,
		productId = 0,
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		cosmeticIds = { "coroa_dourada" },
	},
	{
		id = "cosm_chapeu_mago",
		displayName = "Chapéu de Mago",
		robuxLabel = 79,
		productId = 0,
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		cosmeticIds = { "chapeu_mago" },
	},
	{
		id = "cosm_oculos_estrela",
		displayName = "Óculos Estrela",
		robuxLabel = 59,
		productId = 0,
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		cosmeticIds = { "oculos_estrela" },
	},
	{
		id = "cosm_asas_anjo",
		displayName = "Asas de Anjo",
		robuxLabel = 149,
		productId = 0,
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		cosmeticIds = { "asas_anjo" },
	},
	{
		id = "cosm_rastro_arcoiris",
		displayName = "Rastro Arco-íris",
		robuxLabel = 129,
		productId = 0,
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		cosmeticIds = { "rastro_arcoiris" },
	},
	{
		id = "pacote_realeza",
		displayName = "Pacote Realeza (cosméticos)",
		robuxLabel = 299,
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
		robuxLabel = 25,
		productId = 0,
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		fusionCredit = "fusao_p",
	},
	{
		id = "fusao_robux_m",
		displayName = "Fusão M (até 6.000 moedas)",
		robuxLabel = 49,
		productId = 0,
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		fusionCredit = "fusao_m",
	},
	{
		id = "fusao_robux_g",
		displayName = "Fusão G (até 15.000 moedas)",
		robuxLabel = 99,
		productId = 0,
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		fusionCredit = "fusao_g",
	},
	{
		id = "fusao_robux_xg",
		displayName = "Fusão XG (até 60.000 moedas)",
		robuxLabel = 199,
		productId = 0,
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		fusionCredit = "fusao_xg",
	},
	{
		id = "fusao_robux_xxg",
		displayName = "Fusão XXG (até 200.000 moedas)",
		robuxLabel = 399,
		productId = 0,
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		fusionCredit = "fusao_xxg",
	},

	-- Laboratório de Mutação (rodada 5). Id 4001 é PLACEHOLDER. Só pula o timer:
	-- o sorteio do ovo é o mesmo, e os pais continuam obrigatórios.
	{
		id = "pular_incubadora",
		displayName = "Pular incubadora",
		robuxLabel = 49,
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
		-- Rodada 10: 99 → 59. Avulso o conteúdo vale ~109 R$ (3 Super + 1 Mestra).
		robuxLabel = 59,
		category = "oferta",
		grants = {
			{ chargeId = "carga_super", amount = 3 },
			{ chargeId = "carga_mestra", amount = 1 },
		},
		luckBonus = 0,
		durationSeconds = 0,
		-- Rodada 8: sem moedas (o jogo não vende moedas por Robux). Recibo repetido
		-- entrega as cargas de novo (a pessoa pagou).
		onceOnly = true,
	},
	-- Rodada 10 (AUDITORIA 4.4): Pacote Inicial DIRETO. Só itens fixos, nada
	-- aleatório: aparece em qualquer região. Tudo também sai jogando (regra de
	-- ouro): a Mochila de Frascos custa moedas na loja de cosméticos, o Treino
	-- Turbo e a fusão têm versão por moedas e os espaços vêm do Armazém.
	{
		id = "pacote_inicial_direto",
		displayName = "Pacote Inicial Direto (oferta única)",
		productId = 0,
		robuxLabel = 79,
		category = "oferta",
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		cosmeticIds = { "mochila_frascos" },
		trainingCredit = true,
		fusionCredit = "fusao_m",
		slots = 5,
		onceOnly = true,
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
	-- Rodada 8 -------------------------------------------------------------------
	-- Ovo Premium (item ALEATÓRIO pago): mesmo pool e chances do Ovo de Chefe
	-- (grátis), com pity e piso de IV um pouco maior. Some onde
	-- ArePaidRandomItemsRestricted (Config/Policy). Chances na tela "Chances".
	{
		id = "ovo_premium_1",
		displayName = "Ovo Premium",
		productId = 0,
		robuxLabel = 49,
		category = "ovos",
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		premiumEggs = 1,
	},
	{
		id = "ovo_premium_3",
		displayName = "3 Ovos Premium",
		productId = 0,
		robuxLabel = 129,
		category = "ovos",
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		premiumEggs = 3,
	},
	{
		id = "ovo_premium_10",
		displayName = "10 Ovos Premium",
		productId = 0,
		robuxLabel = 399,
		category = "ovos",
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		premiumEggs = 10,
	},
	-- Reroll de elemento GARANTIDO (escolhe o elemento). Compra direta, não aleatória.
	{
		id = "reroll_escolher",
		displayName = "Escolher Elemento (reroll garantido)",
		productId = 0,
		robuxLabel = 199,
		category = "reroll",
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		rerollCredit = true,
	},
	-- Alternativa DIRETA onde o aleatório pago é restrito (Brasil etc.): escolhe
	-- uma espécie Épica que também sai de graça no Ovo de Chefe; IV fixo 50.
	{
		id = "slime_escolhido_epico",
		displayName = "Slime Épico à Escolha (garantido)",
		productId = 0,
		robuxLabel = 249,
		category = "direto",
		grants = {},
		luckBonus = 0,
		durationSeconds = 0,
		directSlimeCredit = true,
	},
}

return DevProducts
