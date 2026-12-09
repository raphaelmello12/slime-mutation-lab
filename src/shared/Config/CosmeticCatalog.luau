--!strict

-- Rodada 8: CATÁLOGO DE COSMÉTICOS (Ateliê 2.0). Só visual: nenhum item muda
-- Poder, renda, captura, sorte ou luta.
--
-- Aqui ficam: temas, eventos dos itens sazonais (janelas que voltam TODO ano),
-- preços por raridade, loja do dia, destaques e pacotes por tema.
-- Os itens em si:
--   CatalogSlime.luau   → acessórios de slime (cabeca, rosto, costas, corpo, rastro, efeito)
--   CatalogOutfits.luau → trajes do personagem e skins da Pistola de Vácuo
-- O Index soma os itens de slime em `Cosmetics`, os trajes em `Outfits`, os dois
-- em `cosmeticsById` e os produtos Robux gerados aqui em `DevProducts`.
-- Regras puras em shared/CosmeticShop.luau.
--
-- REGRA DE OURO: nada pago com Robux é exclusivo. Todo item do catálogo tem
-- `coins > 0` (compra com moedas). Robux é só um atalho a mais. Conferido por
-- FreePaths e por tools/round8_cosmetics_tests.
--
-- Produtos Robux: ids em Config/CosmeticProductIds.luau (0 = ainda não criado).
-- Lista completa em docs/catalogo-cosmeticos.md (`lune run tools/gen_cosmetic_catalog`).

local function loadSibling(name: string): any
	local ok, className = pcall(function()
		return script.ClassName
	end)
	if ok and className == "ModuleScript" then
		return require(script.Parent[name])
	end
	return (require :: any)("./" .. name)
end

local Pricing = {
	-- Moedas por raridade (ids de Config/Rarities).
	coins = {
		Comum = 500,
		Incomum = 1500,
		Raro = 5000,
		Epico = 15000,
		Lendario = 40000,
		Mitico = 100000,
	},
	-- Robux (preço sugerido) só para Lendário e Mítico. As moedas continuam valendo.
	robux = {
		Lendario = 149,
		Mitico = 299,
	},
}

-- Eventos dos itens sazonais. A janela volta TODO ano (o item volta no ano seguinte).
--   window = { start = {mês, dia}, finish = {mês, dia} }  (UTC, dias inteiros;
--            fim antes do início = atravessa o Ano Novo)
--   easter = { início, fim } em dias a partir do Domingo de Páscoa (Carnaval e
--            Páscoa mudam de data todo ano; a conta é feita sozinha).
--   seasonalId = evento de Config/Seasonal que também liga (Natal da Vila Nevada,
--            inclusive quando forçado no Studio).
--   enabled = false → preparado, mas desligado (os itens não aparecem à venda).
-- Testar no Studio: atributo `ForcarEventoCosmetico = "halloween"` no Workspace
-- (vários: "halloween,pascoa"), ou `forceInStudio = true` aqui.
local Events = {
	{
		id = "natal",
		displayName = "Natal",
		nameEn = "Christmas",
		window = { start = { 12, 15 }, finish = { 1, 6 } },
		seasonalId = "natal",
		enabled = true,
		forceInStudio = false,
	},
	{
		id = "ano_novo",
		displayName = "Ano Novo",
		nameEn = "New Year",
		window = { start = { 12, 26 }, finish = { 1, 6 } },
		enabled = true,
		forceInStudio = false,
	},
	{
		-- Do sábado de 2 semanas antes até a Quarta-feira de Cinzas (Páscoa − 46).
		id = "carnaval",
		displayName = "Carnaval",
		nameEn = "Carnival",
		easter = { -57, -46 },
		enabled = false,
		forceInStudio = false,
	},
	{
		id = "pascoa",
		displayName = "Páscoa",
		nameEn = "Easter",
		easter = { -14, 1 },
		enabled = false,
		forceInStudio = false,
	},
	{
		-- Dia dos Namorados do Brasil (12/06).
		id = "namorados",
		displayName = "Dia dos Namorados",
		nameEn = "Valentine's Day",
		window = { start = { 6, 1 }, finish = { 6, 13 } },
		enabled = false,
		forceInStudio = false,
	},
	{
		id = "junina",
		displayName = "Festa Junina",
		nameEn = "June Festival",
		window = { start = { 6, 1 }, finish = { 7, 15 } },
		enabled = false,
		forceInStudio = false,
	},
	{
		id = "halloween",
		displayName = "Halloween",
		nameEn = "Halloween",
		window = { start = { 10, 18 }, finish = { 11, 2 } },
		enabled = false,
		forceInStudio = false,
	},
}

-- Temas (ordem da vitrine). `eventId` = tema sazonal (só vende no evento).
-- `color` = cor do selo do tema na UI.
local Themes = {
	{ id = "fofos", displayName = "Fofos", nameEn = "Cute", color = { 255, 150, 200 } },
	{
		id = "laboratorio",
		displayName = "Laboratório",
		nameEn = "Lab",
		color = { 110, 255, 150 },
	},
	{ id = "espaco", displayName = "Espaço", nameEn = "Space", color = { 140, 120, 255 } },
	{ id = "comida", displayName = "Comida", nameEn = "Food", color = { 255, 180, 90 } },
	{
		id = "fantasia",
		displayName = "Fantasia",
		nameEn = "Fantasy",
		color = { 200, 150, 255 },
	},
	{ id = "pirata", displayName = "Pirata", nameEn = "Pirate", color = { 190, 140, 80 } },
	{ id = "ninja", displayName = "Ninja", nameEn = "Ninja", color = { 120, 120, 150 } },
	{ id = "musica", displayName = "Música", nameEn = "Music", color = { 255, 110, 170 } },
	{ id = "neon", displayName = "Neon", nameEn = "Neon", color = { 80, 255, 255 } },
	{
		id = "natureza",
		displayName = "Natureza",
		nameEn = "Nature",
		color = { 120, 210, 90 },
	},
	{ id = "praia", displayName = "Praia", nameEn = "Beach", color = { 90, 200, 255 } },
	{
		id = "esportes",
		displayName = "Esportes",
		nameEn = "Sports",
		color = { 255, 220, 80 },
	},
	{
		id = "aniversario",
		displayName = "Festa",
		nameEn = "Party",
		color = { 255, 130, 120 },
	},
	{
		id = "natal",
		displayName = "Natal",
		nameEn = "Christmas",
		color = { 220, 60, 70 },
		eventId = "natal",
	},
	{
		id = "ano_novo",
		displayName = "Ano Novo",
		nameEn = "New Year",
		color = { 255, 210, 90 },
		eventId = "ano_novo",
	},
	{
		id = "carnaval",
		displayName = "Carnaval",
		nameEn = "Carnival",
		color = { 255, 90, 200 },
		eventId = "carnaval",
	},
	{
		id = "pascoa",
		displayName = "Páscoa",
		nameEn = "Easter",
		color = { 200, 230, 160 },
		eventId = "pascoa",
	},
	{
		id = "namorados",
		displayName = "Namorados",
		nameEn = "Valentine's",
		color = { 255, 90, 120 },
		eventId = "namorados",
	},
	{
		id = "junina",
		displayName = "Festa Junina",
		nameEn = "June Festival",
		color = { 240, 170, 70 },
		eventId = "junina",
	},
	{
		id = "halloween",
		displayName = "Halloween",
		nameEn = "Halloween",
		color = { 255, 130, 30 },
		eventId = "halloween",
	},
	-- Itens antigos (rodadas 3–7): loja clássica, chefes, Slimedex, login e Natal.
	{
		id = "classico",
		displayName = "Clássicos",
		nameEn = "Classics",
		color = { 200, 200, 210 },
	},
}

-- Loja do dia: o mesmo sorteio para todo mundo (pela data UTC), troca à meia-noite UTC.
local Shop = {
	-- Itens por dia (6 a 8): `dailyOutfits` deles são trajes/skins, o resto de slime.
	dailyCount = 8,
	dailyOutfits = 2,
	-- Desconto dos itens da loja do dia (sobre o preço em moedas).
	dailyDiscount = 0.2,
	-- Peso de cada raridade no sorteio da loja do dia.
	dailyWeights = {
		Comum = 30,
		Incomum = 26,
		Raro = 20,
		Epico = 12,
		Lendario = 6,
		Mitico = 2,
	},
	-- Destaques: tema da semana (gira entre os temas não sazonais; troca na
	-- segunda 00:00 UTC) + temas dos eventos ativos + estes itens fixos.
	featuredExtra = { "coroa_real", "efeito_fogos", "skin_neon" },
	-- Pacotes: um por tema, com desconto sobre a soma das moedas dos itens que faltam.
	bundleDiscount = 0.25,
	-- Conjuntos favoritos salvos (traje + visual de um slime).
	maxSets = 6,
	-- Preço Robux dos pacotes (degraus; o pacote pega o menor degrau que cobre o
	-- valor em moedas com desconto / coinsPerRobux).
	bundleRobuxTiers = { 99, 149, 199, 249, 299, 399, 499 },
	coinsPerRobux = 400,
}

local slimeItems = loadSibling("CatalogSlime")
local outfits = loadSibling("CatalogOutfits")
local productIds = loadSibling("CosmeticProductIds")

local function round50(value: number): number
	return math.max(50, math.floor(value / 50 + 0.5) * 50)
end

local function productIdOf(key: string): number
	local id = productIds[key]
	return if type(id) == "number" then id else 0
end

-- Preço e produto de cada item do catálogo (itens antigos de Config/Cosmetics
-- não passam aqui).
local products: { any } = {}
local function priced(list: { any })
	for _, item in list do
		item.catalog = true
		item.source = "loja"
		if item.coins == nil then
			item.coins = Pricing.coins[item.rarityId] or 0
		end
		local robux = Pricing.robux[item.rarityId]
		if item.productKey == nil and robux ~= nil then
			item.productKey = `cosm_{item.id}`
			item.robuxLabel = robux
		end
		item.productKey = item.productKey or ""
		item.robuxLabel = item.robuxLabel or 0
		item.description = item.description or ""
		if item.productKey ~= "" then
			table.insert(products, {
				id = item.productKey,
				displayName = item.displayName,
				productId = productIdOf(item.productKey),
				grants = {},
				luckBonus = 0,
				durationSeconds = 0,
				cosmeticIds = { item.id },
				robuxLabel = item.robuxLabel,
				category = "cosmetico",
				catalog = true,
			})
		end
	end
end
priced(slimeItems)
priced(outfits)

-- Pacote por tema: todos os itens do catálogo do tema (slime + traje + skin).
local Bundles: { any } = {}
for _, theme in Themes do
	if theme.id ~= "classico" then
		local ids: { string } = {}
		local value = 0
		for _, list in { slimeItems, outfits } do
			for _, item in list do
				if item.theme == theme.id then
					table.insert(ids, item.id)
					value += item.coins
				end
			end
		end
		if #ids > 0 then
			local target = value * (1 - Shop.bundleDiscount) / Shop.coinsPerRobux
			local robux = Shop.bundleRobuxTiers[#Shop.bundleRobuxTiers]
			for _, tier in Shop.bundleRobuxTiers do
				if tier >= target then
					robux = tier
					break
				end
			end
			local key = `pacote_tema_{theme.id}`
			local bundle = {
				id = `pacote_{theme.id}`,
				displayName = `Pacote {theme.displayName}`,
				nameEn = `{theme.nameEn} Bundle`,
				theme = theme.id,
				eventId = theme.eventId,
				itemIds = ids,
				-- Valor cheio (antes do desconto) só para mostrar a economia.
				fullCoins = value,
				productKey = key,
				robuxLabel = robux,
			}
			table.insert(Bundles, bundle)
			table.insert(products, {
				id = key,
				displayName = bundle.displayName,
				productId = productIdOf(key),
				grants = {},
				luckBonus = 0,
				durationSeconds = 0,
				cosmeticIds = table.clone(ids),
				robuxLabel = robux,
				category = "cosmetico",
				catalog = true,
			})
		end
	end
end

return {
	Pricing = Pricing,
	events = Events,
	themes = Themes,
	shop = Shop,
	bundles = Bundles,
	slimeItems = slimeItems,
	outfits = outfits,
	products = products,
	round50 = round50,
}
