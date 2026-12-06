-- Rodada 13: cargas com aura (uso sem trava de nível, chance mostrada = aplicada,
-- aura gravada, pity), mercado de cargas com moedas e economia por nível.

local GunRules = require("../src/shared/GunRules")
local Capture = require("../src/shared/Capture")
local Rewards = require("../src/shared/Rewards")
local Receipts = require("../src/shared/Receipts")
local PlayerLevel = require("../src/shared/PlayerLevel")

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
end
