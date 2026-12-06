--!strict

-- Rodada 10 (parte 1): organização da LOJA. Regras puras em shared/ShopLayout.
--
-- Abas (nesta ordem). "moedas" junta o que se compra com moedas (cargas,
-- pistola e prateleira); as outras são Robux.
-- Todo produto cai numa aba pelo `tabById` ou, sem isso, pela `category` do
-- produto (`tabByCategory`). Produto sem aba vai para "aceleradores".
--
-- Selos (calculados, nunca inventados):
--   "Melhor valor"  → o produto de menor Robux por unidade dentro de `valueGroups`;
--   "Entrada"       → o mais barato da aba Destaques (entre entryMin e entryMax);
--   "-N%"           → pacote cujo conteúdo, pelos preços avulsos, vale N% a mais
--                     (shared/ShopLayout.bundleValue);
--   "1x por conta"  → oferta única.

local Shop = {
	tabs = {
		{ id = "destaques", label = "Destaques" },
		{ id = "ovos", label = "Ovos" },
		{ id = "passes", label = "Passes" },
		{ id = "cosmeticos", label = "Cosméticos" },
		{ id = "aceleradores", label = "Aceleradores" },
		{ id = "moedas", label = "Cargas (moedas)" },
	},
	-- Destaques: nesta ordem; some o que a região não permite ou já foi comprado.
	-- Ids de produtos (DevProducts) ou de passes (Monetization.gamePasses).
	featured = {
		"pacote_inicial_direto",
		"pacote_inicial",
		"treino_turbo",
		"ovo_premium_10",
		"moedas_x2",
		"sorte_servidor",
	},
	tabByCategory = {
		oferta = "destaques",
		ovos = "ovos",
		direto = "ovos",
		sorte = "aceleradores",
		treino = "aceleradores",
		reroll = "aceleradores",
	},
	tabById = {
		pacote_cargas_super = "aceleradores",
		pacote_cargas_mestras = "aceleradores",
		pocao_sorte = "aceleradores",
		pular_incubadora = "aceleradores",
		pacote_realeza = "cosmeticos",
	},
	-- Grupos do selo "Melhor valor": unidades que cada produto entrega.
	valueGroups = {
		{
			unit = "ovo",
			items = {
				{ id = "ovo_premium_1", units = 1 },
				{ id = "ovo_premium_3", units = 3 },
				{ id = "ovo_premium_10", units = 10 },
			},
		},
	},
	-- Faixa do produto de entrada (Robux).
	entryMin = 25,
	entryMax = 49,
	-- Pacote só ganha selo de desconto a partir disto (0,2 = 20%).
	minDiscountToShow = 0.2,
	-- Preço avulso de 1 espaço do laboratório (Espaço Extra: 99 R$ por 30).
	slotRobuxValue = 99 / 30,
}

return Shop
