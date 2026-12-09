--!strict

-- Rodada 8 (parte 0.6): conformidade Roblox e Brasil. Regras em shared/Compliance.
--
-- "Item aleatório pago" = qualquer coisa aleatória comprada com Robux (ou com
-- moeda comprável com Robux; por isso o jogo NÃO vende moedas por Robux):
--   só o Ovo Premium.
--
-- Rodada 10 (S12, decisão do Raphael): os pacotes de cargas e o Pacote Inicial
-- SAÍRAM da lista. O que se compra é fixo e conhecido antes da compra (ex.: 5
-- Cargas Super); nada é sorteado no recibo. O sorteio só acontece depois, ao
-- USAR a carga numa captura, igual à carga ganha jogando, e a chance de captura
-- de cada carga continua no cartão da loja (transparência). Com isso:
--   * os pacotes voltam a aparecer em regiões restritas (Brasil);
--   * o slime capturado com carga paga não precisa de marca de "pago" (S12).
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
