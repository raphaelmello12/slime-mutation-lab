-- Testes da rodada 8 (parte 2): catálogo de cosméticos (Ateliê 2.0).
-- Catálogo ≥ 120 itens de slime, 6–10 por tema, encaixe nas 18 silhuetas,
-- trajes nos dois rigs, temporada por data, loja do dia, pacotes, recibos,
-- regra de ouro, traje/conjuntos e textos em inglês.

local CosmeticShop = require("../src/shared/CosmeticShop")
local CosmeticRules = require("../src/shared/CosmeticRules")
local CosmeticAnchors = require("../src/shared/CosmeticAnchors")
local FreePaths = require("../src/shared/FreePaths")
local Receipts = require("../src/shared/Receipts")
local Seasonal = require("../src/shared/Seasonal")
local Locale = require("../src/shared/Locale")
local ProfileData = require("../src/shared/ProfileData")

local OPTIONS = { historyLimit = 50, boostCapSeconds = 3600 }

-- Temas pedidos (+ Ano Novo, que liga junto com o Natal).
local REQUIRED_THEMES = {
	"fofos",
	"natal",
	"halloween",
	"namorados",
	"pascoa",
	"carnaval",
	"junina",
	"aniversario",
	"praia",
	"esportes",
	"laboratorio",
	"espaco",
	"comida",
	"fantasia",
	"pirata",
	"ninja",
	"musica",
	"neon",
	"natureza",
	"ano_novo",
}

-- Nada de marca, personagem ou franquia de terceiros.
local BLOCKED_WORDS = {
	"pok",
	"pika",
	"nintendo",
	"mario",
	"zelda",
	"kirby",
	"sonic",
	"disney",
	"marvel",
	"nike",
	"adidas",
	"puma",
	"flamengo",
	"corinthians",
	"palmeiras",
	"barcelona",
	"real madrid",
	"fifa",
	"nba",
	"minecraft",
	"fortnite",
	"hello kitty",
}

local function at(year: number, month: number, day: number, hour: number?): number
	return Seasonal.toUnix({ year, month, day, hour or 12, 0, 0 })
end

local function slime(uid: string): any
	return {
		uid = uid,
		slimeId = "slime_fogo_01",
		mutations = {},
		obtainedAt = 0,
		auraId = "",
		inFlask = false,
		stars = 0,
	}
end

local function profile(coins: number?): any
	return {
		coins = coins or 0,
		inventory = { slime("a") },
		cosmetics = {},
		equipped = {},
		purchaseHistory = {},
		charges = {},
	}
end

local function firstOf(config: any, predicate: (any) -> boolean): any
	for _, list in { config.CosmeticCatalog.slimeItems, config.CosmeticCatalog.outfits } do
		for _, item in list do
			if predicate(item) then
				return item
			end
		end
	end
	error("nenhum item casa com o filtro")
end

return function(test: any, eq: any, _close: any, config: any)
	local catalog = config.CosmeticCatalog

	test("cosméticos r8: catálogo ≥ 120 itens de slime, 6–10 por tema", function()
		assert(#catalog.slimeItems >= 120, `só {#catalog.slimeItems} itens de slime`)
		local perTheme: { [string]: number } = {}
		for _, item in catalog.slimeItems do
			perTheme[item.theme] = (perTheme[item.theme] or 0) + 1
		end
		for _, themeId in REQUIRED_THEMES do
			assert(CosmeticShop.theme(config, themeId) ~= nil, `tema {themeId} sem config`)
			local count = perTheme[themeId] or 0
			assert(count >= 6 and count <= 10, `tema {themeId} com {count} itens de slime`)
		end
		for themeId in perTheme do
			assert(CosmeticShop.theme(config, themeId) ~= nil, `tema desconhecido {themeId}`)
		end
		-- Todos os slots novos aparecem.
		local slots: { [string]: boolean } = {}
		for _, item in catalog.slimeItems do
			slots[item.slot] = true
		end
		for _, slot in CosmeticRules.SLOTS do
			assert(slots[slot], `slot {slot} sem item no catálogo`)
		end
	end)

	test("cosméticos r8: ids, nomes, raridades, preços e sem marcas", function()
		for _, list in { catalog.slimeItems, catalog.outfits } do
			for _, item in list do
				assert(config.cosmeticsById[item.id] == item, `{item.id} fora do índice`)
				assert(config.raritiesById[item.rarityId] ~= nil, `{item.id} raridade`)
				assert(type(item.displayName) == "string" and item.displayName ~= "", item.id)
				assert(type(item.nameEn) == "string" and item.nameEn ~= "", `{item.id} sem nome en`)
				eq(item.coins, catalog.Pricing.coins[item.rarityId], `{item.id} preço da raridade`)
				local robux = catalog.Pricing.robux[item.rarityId]
				if robux ~= nil then
					eq(item.robuxLabel, robux, `{item.id} Robux`)
					assert(config.devProductsById[item.productKey] ~= nil, `{item.id} sem produto`)
				else
					eq(item.productKey, "", `{item.id} não deveria ter Robux`)
				end
				local text = string.lower(item.displayName .. " " .. item.nameEn .. " " .. item.id)
				for _, word in BLOCKED_WORDS do
					assert(string.find(text, word, 1, true) == nil, `{item.id} cita "{word}"`)
				end
				for _, field in
					{ "atk", "hp", "def", "spd", "multiplier", "luck", "income", "power" }
				do
					eq(item[field], nil, `{item.id} tem campo de atributo {field}`)
				end
			end
		end
	end)

	test("cosméticos r8: todo item de slime cabe nas 18 silhuetas", function()
		local elements = CosmeticAnchors.elementIds(config.SlimeLooks)
		eq(#elements, 18, "18 silhuetas de elemento")
		for _, slot in CosmeticRules.SLOTS do
			for _, elementId in elements do
				local anchor = CosmeticAnchors.forKit(slot, config.SlimeLooks.elements[elementId])
				assert(anchor ~= nil and anchor.slot == slot, `sem âncora {slot}/{elementId}`)
			end
		end
		for _, item in config.Cosmetics do
			for _, elementId in elements do
				local problem = CosmeticAnchors.check(item, config.SlimeLooks.elements[elementId])
				assert(problem == nil, `{item.id} em {elementId}: {tostring(problem)}`)
			end
			local plain = CosmeticAnchors.check(item, nil)
			assert(plain == nil, `{item.id} no slime liso: {tostring(plain)}`)
			if item.slot == "rastro" then
				assert(type(item.trail) == "table", `{item.id} rastro sem trail`)
			elseif item.slot == "efeito" then
				assert(type(item.effect) == "table", `{item.id} efeito sem partículas`)
				assert(#item.effect.colors >= 1, `{item.id} efeito sem cor`)
			elseif item.slot == "corpo" then
				assert(type(item.body) == "table" or #item.parts > 0, `{item.id} corpo vazio`)
			else
				assert(#item.parts > 0, `{item.id} sem peças`)
			end
		end
		-- A escala automática acompanha a silhueta (corpo largo = chapéu maior).
		local wide = CosmeticAnchors.forKit("cabeca", { body = { width = 1.15, depth = 1.1 } })
		local narrow = CosmeticAnchors.forKit("cabeca", { body = { width = 0.95, depth = 0.95 } })
		assert(wide.scale > narrow.scale, "escala por silhueta")
	end)

	test("cosméticos r8: trajes e skins da pistola (R6 e R15)", function()
		local slots: { [string]: number } = {}
		local skinsByTheme: { [string]: boolean } = {}
		for _, item in catalog.outfits do
			eq(item.kind, "traje", `{item.id} tipo`)
			assert(table.find(CosmeticAnchors.OUTFIT_SLOTS, item.slot) ~= nil, `{item.id} slot`)
			local problem = CosmeticAnchors.checkOutfit(item)
			assert(problem == nil, `{item.id}: {tostring(problem)}`)
			slots[item.slot] = (slots[item.slot] or 0) + 1
			if item.slot == "pistola" then
				skinsByTheme[item.theme] = true
			end
		end
		for _, slot in CosmeticAnchors.OUTFIT_SLOTS do
			assert((slots[slot] or 0) >= 3, `slot de traje {slot} com poucos itens`)
		end
		for _, themeId in REQUIRED_THEMES do
			assert(skinsByTheme[themeId], `tema {themeId} sem skin de pistola`)
		end
		-- Mochila de captura e jaleco existem.
		assert(config.cosmeticsById.mochila_captura ~= nil, "mochila de captura")
		assert(config.cosmeticsById.jaleco_classico ~= nil, "jaleco")
	end)

	test("cosméticos r8: temporada por data (volta todo ano)", function()
		local natalItem = firstOf(config, function(item)
			return item.theme == "natal"
		end)
		local halloweenItem = firstOf(config, function(item)
			return item.theme == "halloween"
		end)
		local yearRound = firstOf(config, function(item)
			return item.theme == "fofos"
		end)
		eq(CosmeticShop.inSeason(config, natalItem, at(2026, 12, 5)), false, "05/12 sem Natal")
		eq(CosmeticShop.inSeason(config, natalItem, at(2026, 12, 15, 0)), true, "15/12 abre")
		eq(CosmeticShop.inSeason(config, natalItem, at(2027, 1, 6, 23)), true, "06/01 ainda")
		eq(CosmeticShop.inSeason(config, natalItem, at(2027, 1, 7, 0)), false, "07/01 fecha")
		eq(CosmeticShop.inSeason(config, natalItem, at(2027, 12, 20)), true, "volta em 2027")
		eq(CosmeticShop.inSeason(config, natalItem, at(2030, 12, 31)), true, "e em 2030")
		eq(CosmeticShop.inSeason(config, yearRound, at(2026, 7, 1)), true, "fofos o ano todo")
		-- Ano Novo ligado; os outros preparados e desligados.
		eq(CosmeticShop.eventActive(config, "ano_novo", at(2026, 12, 31)), true, "Ano Novo")
		eq(
			CosmeticShop.eventActive(config, "ano_novo", at(2026, 12, 20)),
			false,
			"antes do Ano Novo"
		)
		for _, eventId in { "carnaval", "pascoa", "namorados", "junina", "halloween" } do
			local event = CosmeticShop.event(config, eventId)
			assert(event ~= nil, `evento {eventId}`)
			eq(event.enabled, false, `{eventId} preparado e desligado`)
			eq(event.forceInStudio, false, `{eventId} sem forçar`)
		end
		eq(CosmeticShop.inSeason(config, halloweenItem, at(2026, 10, 31)), false, "desligado")
		eq(
			CosmeticShop.inSeason(config, halloweenItem, at(2026, 10, 31), { halloween = true }),
			true,
			"forçado no Studio"
		)
		for _, event in catalog.events do
			eq(event.forceInStudio, false, `{event.id} forceInStudio desligado para publicar`)
		end
		-- Páscoa e Carnaval mudam de data sozinhos.
		eq(CosmeticShop.easterDay(2026), Seasonal.daysFromCivil(2026, 4, 5), "Páscoa 2026")
		eq(CosmeticShop.easterDay(2027), Seasonal.daysFromCivil(2027, 3, 28), "Páscoa 2027")
		eq(CosmeticShop.easterDay(2028), Seasonal.daysFromCivil(2028, 4, 16), "Páscoa 2028")
		local carnaval = table.clone(CosmeticShop.event(config, "carnaval") :: any)
		carnaval.enabled = true
		local probe = table.clone(config)
		probe.CosmeticCatalog = table.clone(catalog)
		probe.CosmeticCatalog.events = { carnaval }
		eq(
			CosmeticShop.eventActive(probe, "carnaval", at(2027, 2, 9)),
			true,
			"Carnaval 2027 (09/02)"
		)
		eq(
			CosmeticShop.eventActive(probe, "carnaval", at(2028, 2, 29)),
			true,
			"Carnaval 2028 (29/02)"
		)
		eq(CosmeticShop.eventActive(probe, "carnaval", at(2027, 3, 20)), false, "fora do Carnaval")
		-- Comprar fora de temporada é recusado (moedas e Robux).
		local data = profile(10 ^ 9)
		eq(
			CosmeticShop.buyDeny(data, config, natalItem.id, at(2026, 12, 5)),
			"off_season",
			"moedas fora de temporada"
		)
		eq(CosmeticShop.buyDeny(data, config, natalItem.id, at(2026, 12, 20)), nil, "no Natal pode")
		local natalPaid = firstOf(config, function(item)
			return item.theme == "natal" and item.productKey ~= ""
		end)
		eq(
			CosmeticShop.robuxDeny(data, config, natalPaid.id, at(2026, 12, 5)),
			"off_season",
			"Robux fora de temporada"
		)
		eq(
			CosmeticShop.robuxDeny(data, config, natalPaid.id, at(2026, 12, 24)),
			nil,
			"Robux no Natal"
		)
		eq(
			CosmeticShop.bundleDeny(data, config, "pacote_natal", at(2026, 12, 5)),
			"off_season",
			"pacote fora de temporada"
		)
	end)

	test("cosméticos r8: loja do dia determinística por dia UTC (6–8 itens)", function()
		local day = CosmeticShop.dayKey(at(2026, 12, 5))
		local first = CosmeticShop.dailyShop(config, day)
		local again = CosmeticShop.dailyShop(config, day)
		eq(table.concat(first, ","), table.concat(again, ","), "mesmo dia, mesma loja")
		assert(#first >= 6 and #first <= 8, `loja do dia com {#first} itens`)
		local seen: { [string]: boolean } = {}
		local outfits = 0
		for _, id in first do
			assert(not seen[id], `{id} repetido`)
			seen[id] = true
			local item = config.cosmeticsById[id]
			eq(CosmeticShop.eventOf(config, item), nil, `{id} sazonal na loja do dia`)
			if item.kind == "traje" then
				outfits += 1
			end
		end
		eq(outfits, catalog.shop.dailyOutfits, "trajes na loja do dia")
		-- A troca é à meia-noite UTC: 23:59 e 00:00 são dias diferentes.
		eq(
			CosmeticShop.dayKey(Seasonal.toUnix({ 2026, 12, 5, 23, 59, 59 })),
			day,
			"23:59:59 ainda é o mesmo dia"
		)
		eq(
			CosmeticShop.dayKey(Seasonal.toUnix({ 2026, 12, 6, 0, 0, 0 })),
			day + 1,
			"meia-noite troca"
		)
		eq(
			CosmeticShop.secondsToReset(Seasonal.toUnix({ 2026, 12, 5, 23, 0, 0 })),
			3600,
			"contagem"
		)
		local changed = false
		for offset = 1, 7 do
			if
				table.concat(CosmeticShop.dailyShop(config, day + offset), ",")
				~= table.concat(first, ",")
			then
				changed = true
			end
		end
		assert(changed, "a loja muda com os dias")
		-- Desconto da loja do dia.
		local now = at(2026, 12, 5)
		local item = config.cosmeticsById[first[1]]
		local expected = math.floor(item.coins * (1 - catalog.shop.dailyDiscount) + 0.5)
		eq(CosmeticShop.coinPrice(config, item, now), expected, "preço com desconto")
		local data = profile(expected)
		eq(CosmeticShop.buyDeny(data, config, item.id, now), nil, "dá para comprar com o desconto")
		eq(CosmeticShop.buy(data, config, item.id, now), expected, "cobrou o desconto")
		eq(data.coins, 0, "saldo")
		eq(CosmeticShop.buyDeny(data, config, item.id, now), "owned", "já tem")
	end)

	test("cosméticos r8: pacote por tema com desconto (só o que falta)", function()
		local now = at(2026, 7, 1)
		local bundle = CosmeticShop.bundle(config, "pacote_fofos") :: any
		assert(bundle ~= nil, "pacote Fofos")
		local data = profile(0)
		local quote = CosmeticShop.bundleQuote(data, config, bundle)
		local sum = 0
		for _, id in bundle.itemIds do
			sum += config.cosmeticsById[id].coins
			eq(CosmeticShop.themeOf(config.cosmeticsById[id]), "fofos", `{id} é do tema`)
		end
		eq(quote.value, sum, "valor cheio")
		eq(quote.coins, catalog.round50(sum * (1 - catalog.shop.bundleDiscount)), "25% de desconto")
		assert(quote.coins < sum, "pacote sai mais barato")
		eq(
			CosmeticShop.bundleDeny(data, config, "pacote_fofos", now),
			"not_enough_coins",
			"sem moedas"
		)
		-- Ter um item baixa o preço.
		CosmeticRules.grant(data, { bundle.itemIds[1] })
		local smaller = CosmeticShop.bundleQuote(data, config, bundle)
		assert(smaller.coins < quote.coins, "preço cai com item que já tem")
		eq(#smaller.missing, #bundle.itemIds - 1, "falta um a menos")
		data.coins = smaller.coins
		eq(CosmeticShop.bundleDeny(data, config, "pacote_fofos", now), nil, "pode")
		local price, added = CosmeticShop.buyBundle(data, config, "pacote_fofos")
		eq(price, smaller.coins, "cobrou")
		eq(added, #bundle.itemIds - 1, "entregou o que faltava")
		eq(data.coins, 0, "saldo")
		eq(CosmeticShop.bundleDeny(data, config, "pacote_fofos", now), "owned_all", "já tem tudo")
		eq(CosmeticShop.bundleDeny(data, config, "nada", now), "unknown", "pacote desconhecido")
		-- Todo tema tem pacote com produto Robux.
		for _, themeId in REQUIRED_THEMES do
			local themed = CosmeticShop.bundle(config, `pacote_{themeId}`)
			assert(themed ~= nil, `sem pacote {themeId}`)
			assert(config.devProductsById[themed.productKey] ~= nil, `pacote {themeId} sem produto`)
		end
	end)

	test("cosméticos r8: recibo Robux idempotente (item e pacote)", function()
		local data = profile(0)
		local paid = firstOf(config, function(item)
			return item.productKey ~= ""
		end)
		local product = config.devProductsById[paid.productKey]
		eq(product.productId > 0, true, "id fictício dos testes")
		eq(
			Receipts.apply(data, "c1", product.productId, config.DevProducts, 0, OPTIONS),
			"granted",
			"entregou"
		)
		eq(CosmeticRules.owns(data, paid.id), true, "tem o item")
		eq(
			Receipts.apply(data, "c1", product.productId, config.DevProducts, 0, OPTIONS),
			"duplicate",
			"mesmo recibo não entrega de novo"
		)
		eq(#data.cosmetics, 1, "sem duplicar")
		local bundle = CosmeticShop.bundle(config, "pacote_espaco") :: any
		local bundleProduct = config.devProductsById[bundle.productKey]
		eq(
			Receipts.apply(data, "c2", bundleProduct.productId, config.DevProducts, 0, OPTIONS),
			"granted",
			"pacote"
		)
		for _, id in bundle.itemIds do
			eq(CosmeticRules.owns(data, id), true, `pacote entregou {id}`)
		end
		local before = #data.cosmetics
		Receipts.apply(data, "c3", bundleProduct.productId, config.DevProducts, 0, OPTIONS)
		eq(#data.cosmetics, before, "pacote de novo não duplica itens")
		-- Placeholder: na config real os ids do catálogo começam em 0.
		local ids = require("../src/shared/Config/CosmeticProductIds")
		for key, id in ids do
			assert(type(key) == "string" and type(id) == "number", "CosmeticProductIds: chave/id")
		end
	end)

	test("cosméticos r8: regra de ouro (todo cosmético pago sai de graça)", function()
		eq(
			table.concat(FreePaths.cosmeticViolations(config), ", "),
			"",
			"cosmético pago sem caminho grátis"
		)
		for _, list in { catalog.slimeItems, catalog.outfits } do
			for _, item in list do
				assert(item.coins > 0, `{item.id} sem preço em moedas`)
			end
		end
		-- Itens antigos: os de Robux ganharam preço em moedas; VIP e Passe de Natal também.
		for _, item in config.Cosmetics do
			if item.productKey ~= "" then
				assert(item.coins > 0, `{item.id} só Robux`)
			end
		end
		assert(config.cosmeticsById.faixa_vip.coins > 0, "Faixa VIP com moedas")
		local natal = config.seasonalById.natal
		eq(Seasonal.shopItem(natal, "manto_noel") ~= nil, true, "Manto Natalino na Loja de Natal")
		for _, pass in config.Monetization.gamePasses do
			if pass.cosmeticId ~= nil then
				assert(FreePaths.free(config).cosmetics[pass.cosmeticId], `{pass.id} exclusivo`)
			end
		end
		-- Pacotes de Robux só têm itens que também saem com moedas.
		for _, product in config.DevProducts do
			for _, id in product.cosmeticIds or {} do
				assert(FreePaths.free(config).cosmetics[id], `{product.id}: {id} exclusivo`)
			end
		end
	end)

	test("cosméticos r8: slots novos no visual do slime (corpo e efeito)", function()
		local data = profile(0)
		local body = firstOf(config, function(item)
			return item.slot == "corpo"
		end)
		local effect = firstOf(config, function(item)
			return item.slot == "efeito"
		end)
		CosmeticRules.grant(data, { body.id, effect.id })
		eq(CosmeticRules.equipDeny(data, config, "a", "corpo", body.id), nil, "corpo")
		CosmeticRules.equip(data, "a", "corpo", body.id)
		CosmeticRules.equip(data, "a", "efeito", effect.id)
		local visual = CosmeticRules.visual(data.inventory[1], data, config)
		assert(
			table.find(visual.cosmetics, body.id) ~= nil,
			"corpo no visual (replica nos acompanhantes)"
		)
		assert(table.find(visual.cosmetics, effect.id) ~= nil, "efeito no visual")
		-- Traje não vai no slime.
		local outfit = config.cosmeticsById.jaleco_classico
		CosmeticRules.grant(data, { outfit.id })
		eq(
			CosmeticRules.equipDeny(data, config, "a", "roupa", outfit.id),
			"bad_slot",
			"traje no slime"
		)
	end)

	test("cosméticos r8: traje do personagem, esconder e atributo", function()
		local data = profile(0)
		eq(
			CosmeticShop.outfitDeny(data, config, "roupa", "jaleco_classico"),
			"not_owned",
			"não tem"
		)
		CosmeticRules.grant(data, { "jaleco_classico", "touca_lab", "skin_cromada", "cartola" })
		eq(CosmeticShop.outfitDeny(data, config, "chapeu", "jaleco_classico"), "wrong_slot", "slot")
		eq(CosmeticShop.outfitDeny(data, config, "chapeu", "cartola"), "unknown", "item de slime")
		eq(CosmeticShop.outfitDeny(data, config, "pe", "touca_lab"), "bad_slot", "slot ruim")
		for slot, id in
			{ roupa = "jaleco_classico", chapeu = "touca_lab", pistola = "skin_cromada" }
		do
			eq(CosmeticShop.outfitDeny(data, config, slot, id), nil, slot)
			CosmeticShop.equipOutfit(data, slot, id)
		end
		eq(
			CosmeticShop.outfitAttribute(data),
			"touca_lab,jaleco_classico",
			"atributo sem a pistola"
		)
		local parsed = CosmeticShop.parseOutfit(config, "touca_lab,jaleco_classico,nada,cartola")
		eq(table.concat(parsed, ","), "touca_lab,jaleco_classico", "cliente ignora id estranho")
		eq(CosmeticShop.gunSkin(data, config) ~= nil, true, "skin da pistola")
		CosmeticShop.setHidden(data, true)
		eq(CosmeticShop.outfitAttribute(data), "", "escondido")
		CosmeticShop.setHidden(data, false)
		eq(data.outfitHidden, nil, "mostrar limpa")
		-- Provar troca só o mesmo slot do mesmo tipo.
		local tried = CosmeticShop.tryOn(config, { "touca_lab", "jaleco_classico" }, "chapeu_chef")
		eq(table.concat(tried, ","), "jaleco_classico,chapeu_chef", "provar")
		-- Item que saiu do perfil some do traje (ProfileData chama o prune).
		table.remove(data.cosmetics, table.find(data.cosmetics, "touca_lab"))
		CosmeticRules.prune(data, config)
		eq(data.outfit.chapeu, nil, "prune tirou o chapéu")
		eq(data.outfit.roupa, "jaleco_classico", "prune manteve o jaleco")
	end)

	test("cosméticos r8: conjuntos favoritos", function()
		local data = profile(0)
		CosmeticRules.grant(data, { "jaleco_classico", "cartola", "touca_lab" })
		CosmeticShop.equipOutfit(data, "roupa", "jaleco_classico")
		CosmeticRules.equip(data, "a", "cabeca", "cartola")
		eq(CosmeticShop.saveSetDeny(data, config, 0), "bad_index", "índice 0")
		eq(CosmeticShop.saveSetDeny(data, config, catalog.shop.maxSets + 1), "bad_index", "teto")
		eq(CosmeticShop.saveSetDeny(data, config, 1), nil, "pode")
		CosmeticShop.saveSet(data, config, 1, "a")
		eq(#CosmeticShop.sets(data), 1, "salvou")
		-- Troca tudo e aplica o conjunto de volta.
		CosmeticShop.equipOutfit(data, "roupa", "")
		CosmeticShop.equipOutfit(data, "chapeu", "touca_lab")
		CosmeticRules.equip(data, "a", "cabeca", "")
		eq(CosmeticShop.applySetDeny(data, 1, "a"), nil, "aplicar")
		eq(CosmeticShop.applySetDeny(data, 2, "a"), "bad_index", "conjunto vazio")
		eq(CosmeticShop.applySetDeny(data, 1, "zz"), "missing_slime", "slime sumiu")
		eq(CosmeticShop.applySet(data, config, 1, "a"), 2, "vestiu 2 itens")
		eq(data.outfit.roupa, "jaleco_classico", "traje voltou")
		eq(data.outfit.chapeu, nil, "conjunto substitui o traje")
		eq(CosmeticRules.equippedFor(data, "a").cabeca, "cartola", "slime voltou")
		CosmeticShop.deleteSet(data, 1)
		eq(#CosmeticShop.sets(data), 0, "apagou")
		-- Lixo no save não quebra.
		data.cosmeticSets = { "lixo", { outfit = { roupa = 5 } } }
		data.outfit = "lixo"
		data.outfitHidden = "sim"
		CosmeticRules.prune(data, config)
		eq(#data.cosmeticSets, 1, "conjunto inválido some")
		eq(data.outfit, nil, "traje inválido some")
		eq(data.outfitHidden, nil, "flag inválida some")
	end)

	test("cosméticos r8: perfil antigo sem campos novos (nil-safe)", function()
		local data = profile(0)
		data.cosmetics = nil
		data.equipped = nil
		ProfileData.sanitize(data, config, 3)
		local view = CosmeticShop.view(data, config, at(2026, 12, 20))
		eq(#view.owned, 0, "sem itens")
		eq(next(view.outfit), nil, "sem traje")
		eq(view.hidden, false, "visível")
		assert(#view.daily >= 6, "loja do dia")
		assert(table.find(view.activeEvents, "natal") ~= nil, "Natal ativo em 20/12")
		local featured = view.featured
		assert(featured.weekTheme ~= nil, "tema da semana")
		assert(table.find(featured.eventThemes, "natal") ~= nil, "Natal nos destaques")
		-- O tema da semana gira.
		local nextWeek = CosmeticShop.featured(config, at(2026, 12, 27))
		assert(nextWeek.weekTheme ~= featured.weekTheme, "tema da semana muda")
	end)

	test("cosméticos r8: textos do catálogo em pt e en", function()
		local keys = Locale.keys()
		for _, list in { catalog.slimeItems, catalog.outfits } do
			for _, item in list do
				local entry = keys[`cosm.{item.id}`]
				assert(entry ~= nil, `sem chave cosm.{item.id}`)
				eq(entry.pt, item.displayName, `{item.id} pt`)
				eq(entry.en, item.nameEn, `{item.id} en`)
			end
		end
		for _, theme in catalog.themes do
			assert(keys[`cosm.theme.{theme.id}`] ~= nil, `tema {theme.id} sem texto`)
		end
		for _, key in
			{
				"atelier.tab.daily",
				"atelier.tab.featured",
				"atelier.tab.bundles",
				"atelier.tab.wardrobe",
			}
		do
			assert(keys[key] ~= nil and keys[key].en ~= "", `sem {key}`)
		end
	end)
end
