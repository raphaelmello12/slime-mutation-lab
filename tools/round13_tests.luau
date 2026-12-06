-- Rodada 13: cargas com aura (uso sem trava de nível, chance mostrada = aplicada,
-- aura gravada, pity), mercado de cargas com moedas e economia por nível.

local GunRules = require("../src/shared/GunRules")
local Capture = require("../src/shared/Capture")
local Rewards = require("../src/shared/Rewards")
local Receipts = require("../src/shared/Receipts")
local PlayerLevel = require("../src/shared/PlayerLevel")
local ChargeShop = require("../src/shared/ChargeShop")
local CoinRewards = require("../src/shared/CoinRewards")
local SellRules = require("../src/shared/SellRules")
local Hints = require("../src/shared/Hints")

return function(test, eq, close, config)
	local function aspireOk(): any
		return {
			hasSession = true,
			kind = "wild",
			sameTarget = true,
			stunned = true,
			stunnedLeft = 3,
			distance = 10,
			range = 30,
			chargeKnown = true,
			chargeOwned = 1,
			throwsLeft = 1,
			space = true,
		}
	end

	test("r13 cargas: toda carga possuída pode ser usada em qualquer nível", function()
		-- Causa do bug: o servidor aplicava PlayerLevel.chargeLevels (nv 12/25) no
		-- USO. Agora o input não tem nível: só "a carga existe" e "você tem".
		for _, charge in config.Charges do
			local input = aspireOk()
			eq(GunRules.aspireStartDeny(config, input), nil, `{charge.id} liberada`)
		end
		local input = aspireOk()
		input.chargeKnown = false
		eq(GunRules.aspireStartDeny(config, input), "bad_charge", "carga desconhecida")
		input = aspireOk()
		input.chargeOwned = 0
		eq(GunRules.aspireStartDeny(config, input), "no_charge", "sem carga")
		-- A trava de nível continua existindo para COMPRAR com moedas.
		eq(PlayerLevel.chargeLevel(config, "carga_super") > 1, true, "Super compra pede nível")
	end)

	test("r13 cargas: chance mostrada = chance do servidor, para todas", function()
		local expected = {
			carga_basica = 0.08,
			carga_boa = 0.108,
			carga_super = 0.152,
			carga_mestra = 0.2,
		}
		local target = { rarityId = "Comum", superRare = false, hpFraction = 0, stunned = true }
		local rows = Capture.rows(config, target, 1, 1, 0, {
			carga_basica = 4,
			carga_boa = 3,
			carga_super = 2,
			carga_mestra = 1,
		})
		eq(#rows, #config.Charges, "uma linha por carga")
		for _, row in rows do
			local server = Capture.chargeChance(config, target, row.chargeId, 1, 1)
			close(row.chance, server, 1e-9, `{row.chargeId} painel = servidor`)
			close(server, expected[row.chargeId], 1e-6, `{row.chargeId} valor do painel`)
		end
		-- Com sorte e pistola melhor, continuam iguais.
		local luckyTarget =
			{ rarityId = "Raro", superRare = false, hpFraction = 0.3, stunned = false }
		for _, row in Capture.rows(config, luckyTarget, 2, 3, 0, {}) do
			close(
				row.chance,
				Capture.chargeChance(config, luckyTarget, row.chargeId, 2, 3),
				1e-9,
				`{row.chargeId} com sorte`
			)
		end
	end)

	test("r13 cargas: aura prometida é a gravada (painel = captura)", function()
		local target = { rarityId = "Comum", superRare = false, hpFraction = 0, stunned = true }
		for _, row in Capture.rows(config, target, 1, 1, 0, {}) do
			local auraId = Capture.auraFor(config, row.chargeId)
			local aura = config.aurasById[auraId]
			eq(if aura ~= nil then aura.displayName else "", row.auraName, `{row.chargeId} aura`)
		end
		eq(Capture.auraFor(config, "carga_super"), "Brilho", "Super grava Brilho")
		eq(Capture.auraFor(config, "carga_mestra"), "Prisma", "Mestra grava Prisma")
		eq(Capture.auraFor(config, "carga_basica"), "", "Básica sem aura")
		eq(Capture.auraFor(config, "nao_existe"), "", "desconhecida sem aura")
	end)

	test("r13 cargas: contagem (xN) vem do perfil e cai 1 por uso", function()
		local target = { rarityId = "Comum", superRare = false, hpFraction = 0, stunned = true }
		local owned = { carga_super = 3, carga_mestra = 1 }
		local function countOf(id: string): number
			for _, row in Capture.rows(config, target, 1, 1, 0, owned) do
				if row.chargeId == id then
					return row.owned
				end
			end
			return -1
		end
		eq(countOf("carga_super"), 3, "x3")
		owned.carga_super -= 1
		eq(countOf("carga_super"), 2, "x2 depois do uso")
		eq(countOf("carga_basica"), 0, "x0 sem entrada")
	end)

	test("r13 cargas: grátis (missão, código, evento, Robux) chegam no pente", function()
		local data: any = { coins = 0, charges = {} }
		Rewards.grant(data, config, { charges = { carga_super = 1, carga_mestra = 2 } })
		eq(data.charges.carga_super, 1, "Super de recompensa")
		eq(data.charges.carga_mestra, 2, "Mestra de recompensa")
		local product = config.devProductsById.pacote_cargas_super
		Receipts.grant(data, product, 0, 3600)
		eq(data.charges.carga_super, 6, "pacote Robux soma 5")
	end)

	test("r13 cargas: 'captura garantida em N' fecha em 100% na N-ésima", function()
		for _, rarity in config.Rarities do
			local pityAt = Capture.pityAt(config, rarity.id, false)
			if pityAt ~= nil then
				local pity = 0
				local tries = 0
				local caught = false
				while not caught and tries < pityAt + 1 do
					tries += 1
					local shown = Capture.displayed(0.01, pity, pityAt)
					local ok, nextPity = Capture.attempt(shown, function()
						return 0.999
					end, pity, pityAt)
					caught = ok
					pity = Capture.pityAfter(pity, ok, nextPity, true)
				end
				eq(tries, pityAt, `{rarity.id}: garantida na tentativa {pityAt}`)
			end
		end
	end)

	test("r13 config: Economy chega no jogo (Index.build)", function()
		-- Lição da rodada 12 (Config.Storage não chegava): Economy precisa estar
		-- no Index e no load_config.
		eq(type(config.Economy), "table", "Config.Economy")
		eq(type(config.Economy.chargeShop), "table", "chargeShop")
		eq(type(config.Economy.wild), "table", "wild")
	end)

	test("r13 mercado: x1/x10/x50 com desconto, Básica barata", function()
		eq(ChargeShop.price(config, "carga_basica", 1), 15, "x1")
		eq(ChargeShop.price(config, "carga_basica", 10), 135, "x10 (−10%)")
		eq(ChargeShop.price(config, "carga_basica", 50), 600, "x50 (−20%)")
		eq(ChargeShop.cheapestUnit(config, "carga_basica"), 12, "12 cada no x50")
		eq(ChargeShop.price(config, "carga_basica", 7), nil, "quantidade fora do cardápio")
		eq(ChargeShop.price(config, "carga_super", 10) ~= nil, true, "Super tem pacote por moedas")
		for _, charge in config.Charges do
			local unit1 = ChargeShop.unitPrice(config, charge.id, 1)
			local unit10 = ChargeShop.unitPrice(config, charge.id, 10)
			local unit50 = ChargeShop.unitPrice(config, charge.id, 50)
			if unit1 ~= nil then
				eq(
					unit10 < unit1 and unit50 < unit10,
					true,
					`{charge.id}: pacote maior mais barato`
				)
			end
		end
	end)

	test("r13 mercado: compra valida nível (só na compra), moedas e quantidade", function()
		local data: any = { coins = 600, charges = {} }
		eq(ChargeShop.buyDeny(data, config, "carga_basica", 50, 1, 1), nil, "pode x50")
		eq(ChargeShop.buyDeny(data, config, "carga_basica", 3, 1, 1), "bad_amount", "x3")
		eq(ChargeShop.buyDeny(data, config, "nada", 1, 1, 1), "bad_charge", "id")
		eq(ChargeShop.buyDeny(data, config, "carga_super", 1, 5, 12), "level", "Super nv 12")
		data.coins = 100
		eq(ChargeShop.buyDeny(data, config, "carga_basica", 10, 1, 1), "coins", "sem moedas")
		data.coins = 600
		eq(ChargeShop.buy(data, config, "carga_basica", 50), 600, "pagou")
		eq(data.coins, 0, "descontou")
		eq(data.charges.carga_basica, 50, "50 no pente")
	end)

	test("r13 mercado: nunca travado (cargas grátis com 0 cargas e 0 moedas)", function()
		local rescue = config.Economy.chargeShop.rescue
		local data: any = { coins = 0, charges = {} }
		eq((ChargeShop.rescueDeny(data, config, 1000)), nil, "pode pegar")
		eq(ChargeShop.rescue(data, config, 1000), rescue.amount, "ganhou")
		eq(data.charges[rescue.chargeId], rescue.amount, "no pente")
		data.charges[rescue.chargeId] = 0
		local denial, left = ChargeShop.rescueDeny(data, config, 1010)
		eq(denial, "cooldown", "espera")
		eq(left, rescue.cooldownSeconds - 10, "segundos que faltam")
		eq((ChargeShop.rescueDeny(data, config, 1000 + rescue.cooldownSeconds)), nil, "liberou")
		data.coins = 15
		eq((ChargeShop.rescueDeny(data, config, 99999)), "has_coins", "tem moedas para 1")
		data.coins = 0
		data.charges.carga_super = 1
		eq((ChargeShop.rescueDeny(data, config, 99999)), "has_charges", "tem uma Super")
		eq(ChargeShop.isLow(config, 0), true, "0 é pouco")
		eq(ChargeShop.isLow(config, config.Economy.chargeShop.lowAt), false, "no limite não")
	end)

	test("r13 economia: moedas sobem com o nível do selvagem e a zona", function()
		eq(CoinRewards.wildLevel(config, 1, "Comum"), 1, "Clareira Comum nv 1")
		eq(CoinRewards.wildLevel(config, 6, "Mitico"), 72, "Mítico do Planalto nv 72")
		local last = 0
		for zone = 1, #config.PlayerLevel.zoneLevels do
			local level = CoinRewards.wildLevel(config, zone, "Comum")
			local win = CoinRewards.wildWin(config, level)
			eq(win > last, true, `zona {zone} paga mais que a anterior`)
			last = win
			eq(CoinRewards.wildLoss(config, level) < win, true, "derrota paga menos")
			eq(CoinRewards.wildLoss(config, level) > 0, true, "derrota paga algo")
		end
		eq(
			CoinRewards.wildWin(config, CoinRewards.wildLevel(config, 2, "Epico"))
				> CoinRewards.wildWin(config, CoinRewards.wildLevel(config, 2, "Comum")),
			true,
			"raridade mais alta paga mais"
		)
		eq(CoinRewards.wildWin(config, 1), 12, "nv 1 = 12")
		eq(CoinRewards.boss(config, 120, 1), 120, "chefe zona 1 sem bônus")
		eq(
			CoinRewards.boss(config, 120, 3) > CoinRewards.boss(config, 120, 2),
			true,
			"chefe escala"
		)
	end)

	test("r13 economia: 15 min caçando no nv 1-10 compram dezenas de Básicas", function()
		-- Conta simples (sem diárias nem frascos): ~76 lutas/h na Clareira, cada uma
		-- paga a vitória + o drop de moedas (~71%).
		local cycle = config.Pacing.secondsToEngage
			+ 14
			+ config.Pacing.secondsOverheadPerFight
			+ config.Pacing.secondsPerSearch * 0.5
		local fights = 15 * 60 / cycle
		local coinChance = 700 / (700 + 220 + 60)
		local coins = fights * CoinRewards.wildExpected(config, 1, coinChance)
		local charges = coins / ChargeShop.cheapestUnit(config, "carga_basica")
		eq(charges >= 20, true, `só das lutas: {math.floor(charges)} Básicas em 15 min`)
	end)

	test("r13 venda: sobe com raridade, estrelas e nível do jogador (com teto)", function()
		local def = nil
		for _, slime in config.Slimes do
			if slime.rarityId == "Comum" then
				def = slime
				break
			end
		end
		local function price(stars: number, level: number): number
			return SellRules.price(config, {
				slimeId = def.id,
				stars = stars,
				ivs = { hp = 50, atk = 50, def = 50, spAtk = 50, spDef = 50, spd = 50 },
			}, level)
		end
		eq(price(1, 1) > price(0, 1), true, "estrela")
		eq(price(0, 30) > price(0, 1), true, "nível")
		eq(price(0, 100), price(0, 60), "teto do nível")
		eq(CoinRewards.sellLevelMult(config, 100), config.Economy.sellLevel.levelCap, "teto ×1,5")
		eq(CoinRewards.sellLevelMult(config, nil), 1, "sem nível = ×1")
	end)

	test("r13 dica: onde comprar cargas aparece logo depois do tutorial, uma vez", function()
		local data: any = { tutorialDone = true, inventory = {}, maxSlots = 25 }
		local hint = Hints.next(data, config)
		eq(hint ~= nil and hint.id, "cargas", "primeira dica")
		eq(string.find(hint.text, "Vendedor de Cargas", 1, true) ~= nil, true, "fala do vendedor")
		Hints.markSeen(data, "cargas")
		eq(Hints.next(data, config), nil, "não repete")
		eq(Hints.next({ tutorialDone = false }, config), nil, "não no tutorial")
	end)
end
