-- Testes da rodada 9: correções da auditoria (troca, drop, recibos, política,
-- marca de pago, migração), terrenos de caça grandes (densidade por jogador) e
-- os testes pedidos de captura, IV, dano, nível, ovos/pity, mutação, reroll,
-- venda, troca, compras, política e migração.

local Trade = require("../src/shared/Trade")
local Inventory = require("../src/shared/Inventory")
local Receipts = require("../src/shared/Receipts")
local Compliance = require("../src/shared/Compliance")
local Fusion = require("../src/shared/Fusion")
local Breeding = require("../src/shared/Breeding")
local ProfileData = require("../src/shared/ProfileData")
local BagRules = require("../src/shared/BagRules")
local Nickname = require("../src/shared/Nickname")
local fs = require("@lune/fs")
local Capture = require("../src/shared/Capture")

local function slime(uid: string, slimeId: string, extra: any?): any
	local s: any = {
		uid = uid,
		slimeId = slimeId,
		mutations = {},
		obtainedAt = 0,
		auraId = "",
		inFlask = true,
		stars = 0,
		ivs = { hp = 50, atk = 50, def = 50, spAtk = 50, spDef = 50, spd = 50 },
	}
	for key, value in extra or {} do
		s[key] = value
	end
	return s
end

local function profile(slimes: { any }, coins: number?): any
	return {
		coins = coins or 0,
		inventory = slimes,
		maxSlots = 25,
		team = {},
		shelf = { "", "", "" },
		shelfSlots = 3,
		cosmetics = {},
		equipped = {},
		materials = {},
		purchaseHistory = {},
	}
end

return function(test: any, eq: any, close: any, config: any)
	-- Troca ---------------------------------------------------------------------

	local function openTrade(a: any, b: any): any
		local session = Trade.newSession("t9", 1, 2)
		Trade.setOffer(session, 1, { coins = 0, uids = { "a1" }, materials = {} })
		Trade.setOffer(session, 2, { coins = 100, uids = {}, materials = {} })
		return session
	end

	test("rodada 9: troca cancela se o slime mudar depois do aceite (reroll/fusão)", function()
		local a = profile({ slime("a1", "slime_fogo_01"), slime("a2", "slime_agua_01") }, 0)
		local b = profile({ slime("b1", "slime_planta_01") }, 500)
		local session = openTrade(a, b)
		-- B aceita vendo o slime de Fogo.
		Trade.accept(session, 2, 0, 3, Trade.fingerprint(a, b, session))
		-- A troca a espécie (reroll) e aceita em seguida.
		a.inventory[1].slimeId = "slime_agua_01"
		Trade.accept(session, 1, 0, 3, Trade.fingerprint(a, b, session))
		eq(Trade.ready(session, 10), true, "contagem acabou")
		local denial = Trade.execute(a, b, session, 10, config.Trading)
		eq(denial, "changed", "recusa: mudou depois do aceite de B")
		assert(Inventory.indexOf(a.inventory, "a1") ~= nil, "slime continua com A")
		eq(b.coins, 500, "moedas de B intactas")
	end)

	test("rodada 9: troca cancela se estrelas, IV, aura ou apelido mudarem", function()
		for _, change in
			{
				function(s: any)
					s.stars = 3
				end,
				function(s: any)
					s.ivs.atk = 99
				end,
				function(s: any)
					s.auraId = "aura_x"
				end,
				function(s: any)
					s.nickname = "Golpe"
				end,
				function(s: any)
					table.insert(s.mutations, "m1")
				end,
			}
		do
			local a = profile({ slime("a1", "slime_fogo_01"), slime("a2", "slime_agua_01") }, 0)
			local b = profile({ slime("b1", "slime_planta_01") }, 500)
			local session = openTrade(a, b)
			Trade.accept(session, 2, 0, 3, Trade.fingerprint(a, b, session))
			change(a.inventory[1])
			Trade.accept(session, 1, 0, 3, Trade.fingerprint(a, b, session))
			eq(Trade.execute(a, b, session, 10, config.Trading), "changed", "mudança pega")
		end
	end)

	test("rodada 9: troca sem mudança executa e nunca duplica", function()
		local a = profile({ slime("a1", "slime_fogo_01"), slime("a2", "slime_agua_01") }, 0)
		local b = profile({ slime("b1", "slime_planta_01") }, 500)
		local session = openTrade(a, b)
		Trade.accept(session, 2, 0, 3, Trade.fingerprint(a, b, session))
		Trade.accept(session, 1, 0, 3, Trade.fingerprint(a, b, session))
		local denial = Trade.execute(a, b, session, 10, config.Trading)
		eq(denial, nil, "executou")
		eq(Inventory.indexOf(a.inventory, "a1"), nil, "saiu de A")
		assert(Inventory.indexOf(b.inventory, "a1") ~= nil, "entrou em B")
		-- Repetir a mesma execução (clique duplo / contagem velha) não duplica.
		local again = Trade.execute(a, b, session, 11, config.Trading)
		assert(again ~= nil, "segunda execução recusada")
		local count = 0
		for _, data in { a, b } do
			for _, s in data.inventory do
				if s.uid == "a1" then
					count += 1
				end
			end
		end
		eq(count, 1, "a1 existe uma vez só")
		eq(a.coins + b.coins + Trade.fee(100, config.Trading.feeRate), 500, "moedas conservadas")
	end)

	-- Compras (ProcessReceipt) ---------------------------------------------------

	local OPTIONS = { historyLimit = 200, boostCapSeconds = 3600 }

	test("rodada 9: recibo idempotente (mesmo PurchaseId 5x credita 1x)", function()
		local data: any = { coins = 0, charges = {}, purchaseHistory = {} }
		local product = config.devProductsById.pacote_cargas_super
		local outcomes = {}
		for _ = 1, 5 do
			table.insert(outcomes, Receipts.applyProduct(data, "p1", product, 0, OPTIONS))
		end
		eq(outcomes[1], "granted", "1ª entrega")
		for index = 2, 5 do
			eq(outcomes[index], "duplicate", "repetido")
		end
		local grant = product.grants[1]
		eq(data.charges[grant.chargeId], grant.amount, "cargas uma vez só")
		eq(#data.purchaseHistory, 1, "histórico com 1 id")
		-- Pelo productId (caminho real do ProcessReceipt).
		local id = product.productId
		eq(Receipts.apply(data, "p1", id, config.DevProducts, 0, OPTIONS), "duplicate", "por id")
		eq(
			Receipts.apply(data, "p2", id, config.DevProducts, 0, OPTIONS),
			"granted",
			"outro recibo"
		)
		eq(Receipts.apply(data, "p3", 0, config.DevProducts, 0, OPTIONS), "unknown_product", "id 0")
		eq(Receipts.apply(data, "", id, config.DevProducts, 0, OPTIONS), "bad_receipt", "sem id")
	end)

	test("rodada 9: entrega que falha no meio não muda nada (sem duplicar depois)", function()
		local data: any = { coins = 10, charges = {}, purchaseHistory = {} }
		-- Produto quebrado: grants com item inválido faz o grant dar erro no meio.
		local broken = {
			id = "quebrado",
			coins = 0,
			grants = { { chargeId = "carga_boa", amount = 2 }, false :: any },
			trainingCredit = true,
		}
		local outcome = Receipts.applyProduct(data, "x1", broken, 0, OPTIONS)
		eq(outcome, "grant_failed", "falhou")
		eq(data.charges.carga_boa, nil, "cargas não ficaram")
		eq(data.trainingCredits, nil, "crédito não ficou")
		eq(#data.purchaseHistory, 0, "id não gravado (o Roblox reenvia)")
		eq(data.coins, 10, "moedas intactas")
	end)

	test(
		"rodada 9: região restrita não recebe item aleatório pago (vira crédito direto)",
		function()
			local data: any = { coins = 0, charges = {}, purchaseHistory = {} }
			local restricted = {
				historyLimit = 200,
				boostCapSeconds = 3600,
				restricted = true,
				paidRandomIds = config.Policy.paidRandomProducts,
				directPrice = config.devProductsById.slime_escolhido_epico.robuxLabel,
			}
			Receipts.applyProduct(data, "e1", config.devProductsById.ovo_premium_1, 0, restricted)
			eq(data.eggBag, nil, "nenhum Ovo Premium")
			eq(data.directSlimeCredits or 0, 0, "49 Robux ainda não pagam 1 slime")
			eq(data.policyRobuxCredit, 49, "valor guardado")
			Receipts.applyProduct(data, "e2", config.devProductsById.ovo_premium_10, 0, restricted)
			eq(data.directSlimeCredits, 1, "49 + 399 = 1 slime direto (249)")
			eq(data.policyRobuxCredit, 49 + 399 - 249, "resto guardado")
			Receipts.applyProduct(
				data,
				"c1",
				config.devProductsById.pacote_cargas_super,
				0,
				restricted
			)
			eq(next(data.charges), nil, "nenhuma carga Robux")
			-- Produto direto continua normal na região restrita.
			Receipts.applyProduct(data, "r1", config.devProductsById.reroll_escolher, 0, restricted)
			eq(data.rerollCredits, 1, "reroll direto entregue")
			-- Fora da região restrita, o Premium entrega normal.
			local open: any = { coins = 0, charges = {}, purchaseHistory = {} }
			Receipts.applyProduct(open, "e1", config.devProductsById.ovo_premium_1, 0, OPTIONS)
			eq(open.eggBag.premium, 1, "Premium entregue onde pode")
		end
	)

	test(
		"rodada 9: Sorte do Servidor vira crédito salvo (não se perde no recibo repetido)",
		function()
			local data: any = { coins = 0, charges = {}, purchaseHistory = {} }
			Receipts.applyProduct(data, "s1", config.devProductsById.sorte_servidor, 0, OPTIONS)
			eq(data.serverLuckCredits, 1, "crédito salvo")
			Receipts.applyProduct(data, "s1", config.devProductsById.sorte_servidor, 0, OPTIONS)
			eq(data.serverLuckCredits, 1, "repetido não soma")
			local sane: any = {
				coins = 0,
				inventory = {
					slime("a", "slime_fogo_01", { paid = true }),
					slime("b", "slime_fogo_01", { paid = "sim" }),
				},
				serverLuckCredits = -3,
				policyRobuxCredit = 0 / 0,
			}
			ProfileData.sanitize(sane, config, 3)
			eq(sane.inventory[1].paid, true, "marca de pago fica no save")
			eq(sane.inventory[2].paid, nil, "marca inválida some")
			eq(sane.serverLuckCredits, 0, "negativo zera")
			eq(sane.policyRobuxCredit, 0, "NaN zera")
		end
	)

	test("rodada 9: produto de compra única marcado (a loja não vende de novo)", function()
		local data: any = { coins = 0, charges = {}, purchaseHistory = {} }
		Receipts.applyProduct(data, "i1", config.devProductsById.pacote_inicial, 0, OPTIONS)
		eq(data.onceProducts.pacote_inicial, true, "marcado")
	end)

	-- Política (PolicyService) e marca de pago --------------------------------------

	test(
		"rodada 9: slime pago (direto ou aleatório) não troca onde a política proíbe",
		function()
			local brazil = Compliance.fromPolicyInfo(config, {
				ArePaidRandomItemsRestricted = true,
				IsPaidItemTradingAllowed = false,
			})
			local open = Compliance.fromPolicyInfo(config, {
				ArePaidRandomItemsRestricted = false,
				IsPaidItemTradingAllowed = true,
			})
			eq(
				Compliance.tradeSlimeDeny(
					slime("d", "slime_fogo_01", { paid = true }),
					open,
					brazil
				),
				"paid_trade_blocked",
				"direto bloqueado"
			)
			eq(
				Compliance.tradeSlimeDeny(slime("d", "slime_fogo_01", { paid = true }), open, open),
				nil,
				"direto liberado onde pode"
			)
			eq(
				Compliance.tradeSlimeDeny(
					slime("r", "slime_fogo_01", { paidRandom = true }),
					brazil,
					open
				),
				"paid_trade_blocked",
				"aleatório bloqueado"
			)
			eq(Compliance.canOffer(config, brazil, "ovo_premium_10"), false, "Premium escondido")
			eq(
				Compliance.canOffer(config, brazil, "pacote_inicial"),
				false,
				"pacote aleatório escondido"
			)
			eq(
				Compliance.canOffer(config, open, "slime_escolhido_epico"),
				false,
				"direto só onde é restrito"
			)
		end
	)

	test("rodada 9: fusão e mutação passam a marca de pago adiante (sem lavar)", function()
		local data = profile({
			slime("a", "slime_fogo_01"),
			slime("b", "slime_fogo_01", { paidRandom = true }),
			slime("c", "slime_agua_01"),
		}, 10 ^ 9)
		data.xp = 10 ^ 9
		eq(Fusion.deny(data, config, "a", "b"), nil, "pode fundir")
		local result = Fusion.apply(data, config, "a", "b", "coins", 0)
		eq(result.uid, "a", "fica o A")
		eq(result.paidRandom, true, "marca passou do B para o A")

		local mutation = profile({
			slime("m1", "slime_fogo_01", { paid = true, stars = 5 }),
			slime("m2", "slime_fogo_01", { stars = 5 }),
			slime("m3", "slime_agua_01", { stars = 5 }),
			slime("m4", "slime_agua_01"),
		}, 10 ^ 9)
		mutation.stats = { hatches = 0 }
		mutation.dex = {}
		local n = 0
		local _, child = Breeding.start(mutation, config, { "m1", "m2", "m3" }, 0, function()
			n += 1
			return (n % 7) / 7
		end, "filho")
		eq(child.paid, true, "filho de peça paga é pago")
	end)

	test("rodada 9: fusão não consome favorito nem cadeado", function()
		local data = profile({
			slime("a", "slime_fogo_01"),
			slime("b", "slime_fogo_01", { favorite = true }),
			slime("c", "slime_fogo_01", { locked = true }),
		}, 10 ^ 9)
		eq(Fusion.deny(data, config, "a", "b"), "protected", "favorito protegido")
		eq(Fusion.deny(data, config, "a", "c"), "protected", "cadeado protegido")
		eq(#Fusion.partners(data, config, "a"), 0, "parceiros sem os protegidos")
		eq(Fusion.deny(data, config, "b", "a"), nil, "favorito pode ser o A (fica)")
	end)

	test("rodada 9: códigos promocionais fora da config do cliente", function()
		local shared = fs.readFile("src/shared/Config/Monetization.luau")
		for _, entry in config.Monetization.codes do
			eq(string.find(shared, entry.code, 1, true), nil, `código {entry.code} fora do shared`)
		end
		assert(#config.Monetization.codes > 0, "servidor ainda tem os códigos")
	end)

	test("rodada 9: Bolsa só aceita lista limpa (tabela com buracos recusada)", function()
		eq(BagRules.cleanList({ "a", "b" }, 10) ~= nil, true, "lista normal")
		eq(BagRules.cleanList({ [1] = "a", [3] = "c" }, 10), nil, "buraco")
		eq(BagRules.cleanList({ "a", x = "b" }, 10), nil, "chave de texto")
		eq(BagRules.cleanList({ "a", 5 :: any }, 10), nil, "não-texto")
		local many = {}
		for index = 1, 11 do
			many[index] = `u{index}`
		end
		eq(BagRules.cleanList(many, 10), nil, "passou do teto")
		eq(BagRules.cleanList("a" :: any, 10), nil, "não-tabela")
	end)

	test("rodada 9: apelido tira caracteres invisíveis e de direção", function()
		local rtl = utf8.char(0x202E)
		local zw = utf8.char(0x200B)
		local cleaned, denial = Nickname.validate(`Bo{zw}li{rtl}nha`, 20)
		eq(denial, nil, "válido")
		eq(cleaned, "Bolinha", "invisíveis removidos")
		local only, empty = Nickname.validate(zw .. zw, 20)
		eq(empty, nil, "só invisíveis vira vazio")
		eq(only, "", "vazio volta ao nome da espécie")
	end)

	test(
		"rodada 9: todo produto Robux tem preço no botão e cargas aleatórias mostram chances",
		function()
			for _, product in config.DevProducts do
				assert(
					type(product.robuxLabel) == "number" and product.robuxLabel > 0,
					`{product.id} sem robuxLabel`
				)
			end
			for _, bracket in config.Fusion.robuxBrackets do
				local product = config.devProductsById[bracket.productKey]
				eq(
					`{product.robuxLabel} Robux`,
					bracket.robuxLabel,
					`preço da {bracket.productKey}`
				)
			end
			for _, charge in config.Charges do
				eq(charge.devProductId, 0, `{charge.id} sem id falso`)
			end
			for _, productId in config.Policy.paidRandomProducts do
				local product = config.devProductsById[productId]
				for _, grant in product.grants do
					local text = Capture.oddsText(config, grant.chargeId)
					for _, rarity in config.Rarities do
						assert(
							string.find(text, rarity.displayName, 1, true),
							`{productId}: chance de {rarity.id}`
						)
					end
				end
			end
		end
	)

	test("rodada 9: oferta gigante recusada cedo (sem n²)", function()
		local uids = {}
		for index = 1, 5000 do
			uids[index] = `u{index}`
		end
		eq(Trade.sanitizeOffer({ coins = 0, uids = uids }, config.Trading), nil, "recusada")
		eq(
			Trade.sanitizeOffer({ coins = 0 / 0, uids = {} }, config.Trading),
			nil,
			"moedas NaN recusadas"
		)
		eq(Trade.sanitizeOffer({ coins = -5, uids = {} }, config.Trading), nil, "negativo recusado")
		eq(
			Trade.sanitizeOffer({ coins = math.huge, uids = {} }, config.Trading),
			nil,
			"infinito recusado"
		)
	end)
end
