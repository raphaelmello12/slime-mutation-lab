-- Rodada 11: bateria final. Regras puras dos bugs corrigidos nesta rodada.

local Receipts = require("../src/shared/Receipts")
local ShopLayout = require("../src/shared/ShopLayout")
local CosmeticShop = require("../src/shared/CosmeticShop")
local Capture = require("../src/shared/Capture")
local Trade = require("../src/shared/Trade")

return function(test, eq, close, config)
	local function options(restricted: boolean?): any
		return {
			historyLimit = 50,
			boostCapSeconds = 3600,
			restricted = restricted,
			paidRandomIds = config.Policy.paidRandomProducts,
			directPrice = 249,
		}
	end

	test("r11 loja: cosmético já comprado não é vendido de novo", function()
		local realeza = config.devProductsById.pacote_realeza
		local data = { cosmetics = {} }
		eq(Receipts.ownsAllCosmetics(data, realeza), false, "sem nada")
		data.cosmetics = { "coroa_dourada", "asas_anjo" }
		eq(Receipts.ownsAllCosmetics(data, realeza), false, "falta 1")
		table.insert(data.cosmetics, "rastro_arcoiris")
		eq(Receipts.ownsAllCosmetics(data, realeza), true, "tem todos")
		-- Pacote com outras coisas além do cosmético continua à venda (ou é 1x por conta).
		local direto = config.devProductsById.pacote_inicial_direto
		local full = { cosmetics = table.clone(direto.cosmeticIds) }
		eq(Receipts.ownsAllCosmetics(full, direto), false, "Pacote Direto tem mais itens")
		-- Produto sem cosmético nunca conta como "já tem".
		eq(Receipts.ownsAllCosmetics(full, config.devProductsById.ovo_premium_1), false, "ovo")
		-- Todo produto da loja que só dá cosméticos fica "Já é seu" quando tem tudo.
		for _, product in config.DevProducts do
			if type(product.cosmeticIds) == "table" and #product.cosmeticIds > 0 then
				local owner = { cosmetics = table.clone(product.cosmeticIds) }
				local onlyCosmetic = #product.grants == 0
					and (product.coins or 0) == 0
					and (product.slots or 0) == 0
					and product.onceOnly ~= true
				if onlyCosmetic then
					eq(Receipts.ownsAllCosmetics(owner, product), true, product.id)
				end
			end
		end
	end)

	test("r11 recibo: entrega dentro das tabelas existentes (sem trocar a referência)", function()
		local data = {
			coins = 10,
			charges = { basica = 2 },
			cosmetics = {},
			inventory = { { uid = "a" } },
			purchaseHistory = {},
		}
		local charges, cosmetics, inventory = data.charges, data.cosmetics, data.inventory
		local product = nil
		for _, candidate in config.DevProducts do
			if #candidate.grants > 0 and candidate.onceOnly ~= true then
				product = candidate
				break
			end
		end
		assert(product ~= nil, "produto com cargas")
		eq(Receipts.applyProduct(data, "r1", product, 0, options(false)), "granted", "entregou")
		eq(rawequal(data.charges, charges), true, "mesma tabela de cargas")
		eq(rawequal(data.cosmetics, cosmetics), true, "mesma tabela de cosméticos")
		eq(rawequal(data.inventory, inventory), true, "mesmo inventário")
		local grant = product.grants[1]
		eq(
			charges[grant.chargeId],
			(if grant.chargeId == "basica" then 2 else 0) + grant.amount,
			"carga creditada"
		)
		eq(
			Receipts.applyProduct(data, "r1", product, 0, options(false)),
			"duplicate",
			"idempotente"
		)
		local realeza = config.devProductsById.pacote_realeza
		eq(Receipts.applyProduct(data, "r2", realeza, 0, options(false)), "granted", "cosmético")
		eq(rawequal(data.cosmetics, cosmetics), true, "cosméticos na mesma tabela")
		eq(#cosmetics, 3, "3 cosméticos")
	end)

	test("r11 Ateliê: pacote em Robux só com o pacote inteiro faltando", function()
		local bundle = config.CosmeticCatalog.bundles[1]
		local data = { cosmetics = {}, coins = 0 }
		local forced = { [bundle.eventId or "x"] = true }
		eq(CosmeticShop.bundleRobuxDeny(data, config, bundle.id, 0, forced), nil, "nada seu")
		data.cosmetics = { bundle.itemIds[1] }
		eq(
			CosmeticShop.bundleRobuxDeny(data, config, bundle.id, 0, forced),
			"partly_owned",
			"parte sua"
		)
		data.cosmetics = table.clone(bundle.itemIds)
		eq(
			CosmeticShop.bundleRobuxDeny(data, config, bundle.id, 0, forced),
			"owned_all",
			"tudo seu"
		)
	end)

	test(
		"r11 loja: reroll garantido só na Estação; crédito direto visível em qualquer região",
		function()
			local rows = {}
			for _, product in config.DevProducts do
				if product.catalog ~= true then
					table.insert(rows, { id = product.id, category = product.category or "" })
				end
			end
			local offers = {}
			for _, row in rows do
				offers[row.id] = row.category ~= "direto"
			end
			local function has(tabs: any, id: string): boolean
				for _, list in tabs do
					for _, entry in list do
						if entry.row.id == id then
							return true
						end
					end
				end
				return false
			end
			local tabs = ShopLayout.build(
				config,
				{ products = rows, passes = {}, policy = { offers = offers } }
			)
			eq(has(tabs, "reroll_escolher"), false, "reroll fora da loja")
			eq(has(tabs, "slime_escolhido_epico"), false, "direto escondido sem crédito")
			tabs = ShopLayout.build(
				config,
				{
					products = rows,
					passes = {},
					policy = { offers = offers },
					directSlimeCredits = 1,
				}
			)
			eq(has(tabs, "slime_escolhido_epico"), true, "direto visível com crédito guardado")
		end
	)

	test("r11 captura: pity só conta atordoado e super raro tem contador próprio", function()
		eq(Capture.pityKey("Lendario", false), "Lendario", "normal")
		eq(Capture.pityKey("Lendario", true), "Lendario_super", "super raro")
		eq(Capture.pityKey("Lendario", nil), "Lendario", "nil = normal")
		eq(Capture.pityAfter(5, false, 6, true), 6, "falha atordoado conta")
		eq(Capture.pityAfter(5, false, 6, false), 5, "falha sem atordoar não conta")
		eq(Capture.pityAfter(5, true, 0, false), 0, "sucesso zera")
		-- Simula 1000 tiros sem atordoar: a pity nunca sobe.
		local pity = 0
		for _ = 1, 1000 do
			local success, nextPity = Capture.attempt(0, function()
				return 0.99
			end, pity, 30)
			pity = Capture.pityAfter(pity, success, nextPity, false)
		end
		eq(pity, 0, "sem atordoar, sem pity")
	end)

	test("r11 troca: aceite com versão velha da oferta é recusado", function()
		local session = Trade.newSession("t", 1, 2)
		eq(Trade.acceptMatches(session, 0), true, "versão inicial")
		Trade.setOffer(session, 1, { coins = 0, uids = { "raro" }, materials = {} })
		eq(Trade.acceptMatches(session, 0), false, "oferta mudou")
		eq(Trade.acceptMatches(session, 1), true, "viu a nova")
		Trade.setOffer(session, 1, { coins = 0, uids = { "lixo" }, materials = {} })
		eq(Trade.acceptMatches(session, 1), false, "trocou de novo antes do aceite")
		eq(Trade.acceptMatches(session, nil), false, "sem versão")
		eq(Trade.acceptMatches(session, "2"), false, "texto")
		-- Aceitar não muda a versão da oferta.
		Trade.accept(session, 2, 0, 3, nil)
		eq(Trade.acceptMatches(session, 2), true, "aceite não mexe na versão")
	end)
end
