--!strict

-- Rodada 8 (parte 0.6): conformidade Roblox e Brasil. Regras em shared/Compliance.
--
-- "Item aleatório pago" = qualquer coisa aleatória comprada com Robux (ou com
-- moeda comprável com Robux; por isso o jogo NÃO vende moedas por Robux):
--   Ovo Premium e as cargas de captura vendidas por Robux.
-- Para esses: chances em % antes da compra (botão "Chances"), sorte/pity em
-- números e, onde PolicyService.ArePaidRandomItemsRestricted (Brasil, Reino Unido,
-- Austrália, Bélgica, Holanda...), o produto some e entra a alternativa direta.
-- IsPaidItemTradingAllowed = false → slime vindo de compra aleatória paga não
-- entra em troca.

local Policy = {
	-- Dev products (ids de DevProducts) que são itens aleatórios pagos.
	paidRandomProducts = {
		"ovo_premium_1",
		"ovo_premium_3",
		"ovo_premium_10",
		"pacote_cargas_super",
		"pacote_cargas_mestras",
		"pacote_inicial",
	},
	-- Alternativa direta (garantida) mostrada onde o aleatório pago é restrito.
	directAlternatives = { "slime_escolhido_epico" },
	-- Se o PolicyService falhar, trata como restrito (lado seguro).
	assumeRestrictedOnError = true,
	-- Compra direta de slime: raridade e IV fixo (nada sorteado).
	directSlime = { rarityId = "Epico", iv = 50 },
	-- Nada aleatório pago na lista de produtos vendáveis por moedas.
	sellsCoinsForRobux = false,
}

return Policy
