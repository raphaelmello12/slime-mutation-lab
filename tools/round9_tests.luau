-- Testes da rodada 9: correções da auditoria (troca, drop, recibos, política,
-- marca de pago, migração), terrenos de caça grandes (densidade por jogador) e
-- os testes pedidos de captura, IV, dano, nível, ovos/pity, mutação, reroll,
-- venda, troca, compras, política e migração.

local Trade = require("../src/shared/Trade")
local Inventory = require("../src/shared/Inventory")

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
		for _, change in {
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
		} do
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
