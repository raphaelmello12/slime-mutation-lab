-- Testes da fatia jogável: recibos, poção, time, liberar, chances do ovo e perfil.

local Receipts = require("../src/shared/Receipts")
local Boosts = require("../src/shared/Boosts")
local Team = require("../src/shared/Team")
local Inventory = require("../src/shared/Inventory")
local HatchRoll = require("../src/shared/HatchRoll")
local ProfileData = require("../src/shared/ProfileData")
local ValidateConfig = require("../src/shared/ValidateConfig")
local Constants = require("../src/shared/Constants")
local WorldLayout = require("../src/shared/WorldLayout")
local RNG = require("../src/shared/RNG")

local OPTIONS = { historyLimit = 3, boostCapSeconds = 3600 }

local function slime(uid: string, slimeId: string?, inFlask: boolean?): any
	return {
		uid = uid,
		slimeId = slimeId or "slime_normal_01",
		mutations = {},
		obtainedAt = 0,
		auraId = "",
		inFlask = if inFlask == nil then true else inFlask,
	}
end

return function(test, eq, close, config)
	-- Rodada 6: ids reais saem da config (placeholders viram ids fictícios no run_tests).
	local SUPER = config.devProductsById.pacote_cargas_super.productId
	local MESTRA = config.devProductsById.pacote_cargas_mestras.productId
	local POCAO = config.devProductsById.pocao_sorte.productId
	test("recibo credita uma vez por PurchaseId", function()
		local data: any = { charges = { carga_super = 1 } }
		local first = Receipts.apply(data, "compra-1", SUPER, config.DevProducts, 100, OPTIONS)
		eq(first, "granted", "primeira entrega")
		eq(data.charges.carga_super, 6, "5 cargas super")
		local again = Receipts.apply(data, "compra-1", SUPER, config.DevProducts, 100, OPTIONS)
		eq(again, "duplicate", "mesmo recibo")
		eq(data.charges.carga_super, 6, "não credita de novo")
	end)

	test("recibo de produto desconhecido não credita", function()
		local data: any = {}
		eq(
			Receipts.apply(data, "x", 999999, config.DevProducts, 0, OPTIONS),
			"unknown_product",
			"produto"
		)
		eq(data.purchaseHistory, nil, "não grava histórico")
		local empty = Receipts.apply(data, "", SUPER, config.DevProducts, 0, OPTIONS)
		eq(empty, "bad_receipt", "id vazio")
	end)

	test("histórico de recibos tem teto", function()
		local data: any = {}
		for index = 1, 5 do
			Receipts.apply(data, `c{index}`, MESTRA, config.DevProducts, 0, OPTIONS)
		end
		eq(#data.purchaseHistory, 3, "teto")
		eq(data.purchaseHistory[1], "c5", "mais novo primeiro")
		eq(data.charges.carga_mestra, 15, "3 por pacote")
	end)

	test("poção de sorte tem prazo e teto", function()
		local data: any = {}
		Receipts.apply(data, "p1", POCAO, config.DevProducts, 1000, OPTIONS)
		eq(data.luckBoostUntil, 1000 + 900, "15 min")
		eq(Boosts.luckMultiplier(1, data.luckBoostUntil, data.luckBoostBonus, 1500), 2, "ativa")
		eq(Boosts.luckMultiplier(1, data.luckBoostUntil, data.luckBoostBonus, 1900), 1, "acabou")
		for index = 2, 10 do
			Receipts.apply(data, `p{index}`, POCAO, config.DevProducts, 1000, OPTIONS)
		end
		eq(data.luckBoostUntil, 1000 + 3600, "teto de 1 h no teste")
		eq(Boosts.remaining(data.luckBoostUntil, 1000), 3600, "restante")
		eq(Boosts.remaining(nil, 1000), 0, "sem poção")
	end)

	test("nenhum produto entrega slime nem o raro do chefe", function()
		for _, product in config.DevProducts do
			for _, grant in product.grants do
				if config.chargesById[grant.chargeId] == nil then
					error(`{product.id} entrega algo que não é carga`)
				end
			end
		end
	end)

	test("config valida produto repetido e sorte sem prazo", function()
		eq(#ValidateConfig.collect(config), 0, "config atual limpa")
		local broken = table.clone(config)
		broken.DevProducts = {
			{ id = "a", productId = 5, grants = {}, luckBonus = 0, durationSeconds = 0 },
			{ id = "b", productId = 5, grants = {}, luckBonus = 1, durationSeconds = 0 },
		}
		local relevant = 0
		for _, message in ValidateConfig.collect(broken) do
			if
				string.find(message, "repete o productId", 1, true)
				or string.find(message, "sem durationSeconds", 1, true)
			then
				relevant += 1
			end
		end
		eq(relevant, 2, "dois problemas")
	end)

	test("time escolhido, cheio e fallback", function()
		local data: any = {
			inventory = { slime("a"), slime("b"), slime("c"), slime("d") },
			team = {},
		}
		local resolved = Team.resolve(data.inventory, data.team, 3)
		eq(#resolved, 3, "fallback usa os 3 primeiros")
		eq(resolved[1].uid, "a", "ordem do inventário")

		local denial, added = Team.toggle(data, "d", 3)
		eq(denial, nil, "entra")
		eq(added, true, "entrou")
		resolved = Team.resolve(data.inventory, data.team, 3)
		eq(#resolved, 1, "só o escolhido")
		eq(resolved[1].uid, "d", "slime d")

		Team.toggle(data, "a", 3)
		Team.toggle(data, "b", 3)
		eq(select(1, Team.toggle(data, "c", 3)), "full", "time cheio")
		denial, added = Team.toggle(data, "a", 3)
		eq(added, false, "sai do time")
		eq(#data.team, 2, "dois no time")
		eq(select(1, Team.toggle(data, "zzz", 3)), "missing", "uid desconhecido")
	end)

	test("time ignora slime liberado e repetido", function()
		local data: any = { inventory = { slime("a"), slime("b") }, team = { "x", "b", "b" } }
		Team.prune(data, 3)
		eq(#data.team, 1, "só b")
		eq(data.team[1], "b", "b fica")
	end)

	test("liberar tira da prateleira e do time", function()
		local data: any = {
			inventory = { slime("a"), slime("b") },
			shelf = { "b", "", "" },
			team = { "b", "a" },
		}
		local denial, removed = Inventory.release(data, "b")
		eq(denial, nil, "liberou")
		eq(removed.uid, "b", "slime certo")
		eq(#data.inventory, 1, "um sobrou")
		eq(data.shelf[1], "", "slot vazio")
		eq(#data.shelf, 3, "prateleira mantém slots")
		eq(#data.team, 1, "time sem b")
		eq(select(1, Inventory.release(data, "a")), "last_slime", "não libera o último")
		eq(select(1, Inventory.release(data, "nada")), "missing", "uid desconhecido")
		eq(select(1, Inventory.release(data, 42)), "missing", "tipo errado")
	end)

	test("chances do ovo somam 100% e batem com a zona", function()
		local egg = config.eggsById.ovo_clareira
		local weights = config.zonesById[egg.zoneId].rarityWeights
		local prepared = HatchRoll.prepare(egg, config.slimesById, config.Rarities, weights)
		local odds = HatchRoll.odds(prepared, 1)
		local total = 0
		local slimeTotal = 0
		for _, rarity in odds do
			total += rarity.probability
			for _, entry in rarity.slimes do
				slimeTotal += entry.probability
			end
		end
		close(total, 1, 1e-9, "raridades")
		close(slimeTotal, 1, 1e-9, "slimes")

		local present = 0
		for _, entry in prepared.rarityEntries do
			present += entry.weight
		end
		for _, rarity in odds do
			close(rarity.probability, weights[rarity.id] / present, 1e-9, rarity.id)
		end
	end)

	test("sorte aumenta só Épico+ nas chances do ovo", function()
		local egg = config.eggsById.ovo_ruinas
		local weights = config.zonesById[egg.zoneId].rarityWeights
		local prepared = HatchRoll.prepare(egg, config.slimesById, config.Rarities, weights)
		local base = HatchRoll.odds(prepared, 1)
		local lucky = HatchRoll.odds(prepared, 2)
		for index, rarity in base do
			local definition = config.raritiesById[rarity.id]
			if definition.luckExponent > 0 then
				if lucky[index].probability <= rarity.probability then
					error(`{rarity.id} deveria subir com sorte`)
				end
			elseif lucky[index].probability >= rarity.probability then
				error(`{rarity.id} deveria cair com sorte`)
			end
		end
	end)

	test("perfil: quarentena, prateleira e números", function()
		local data: any = {
			coins = -5,
			coinRemainder = 0 / 0,
			inventory = {
				slime("a"),
				slime("a"),
				slime("b", "slime_que_saiu"),
				slime("c", "slime_normal_02", false),
				{ uid = "d", slimeId = "slime_normal_01", mutations = { "Dourado", "Sumiu" } },
			},
			charges = { carga_basica = -3, carga_boa = 2.5 },
			unlockedZones = {},
			shelfSlots = 99,
			shelf = { "a", "a", "c", "b", 5 },
			team = { "b", "a" },
		}
		local notes = ProfileData.sanitize(data, config, 3)
		eq(#notes, 2, "duas entradas para a quarentena")
		eq(#data.quarantine, 2, "a repetido e slime_que_saiu")
		eq(#data.inventory, 3, "a, c, d")
		eq(data.coins, 0, "moeda negativa vira 0")
		eq(data.coinRemainder, 0, "NaN vira 0")
		eq(data.charges.carga_basica, 0, "carga negativa")
		eq(data.charges.carga_boa, 2, "carga inteira")
		eq(data.unlockedZones[1], "clareira", "primeira zona")
		eq(data.shelfSlots, config.Showcase.maxSlots, "teto da prateleira")
		eq(#data.shelf, config.Showcase.maxSlots, "slots preenchidos")
		eq(data.shelf[1], "a", "a fica")
		eq(data.shelf[2], "", "repetido sai")
		eq(data.shelf[3], "", "fora do frasco sai")
		eq(data.shelf[4], "", "quarentena sai")
		eq(#data.team, 1, "time só com a")
		local d = data.inventory[3]
		eq(#d.mutations, 1, "mutação desconhecida removida")
		eq(d.level, nil, "sem nível de slime (rodada 7)")
		eq(d.auraId, "", "aura padrão")
		eq(d.inFlask, false, "frasco padrão")
		eq(#ProfileData.sanitize(data, config, 3), 0, "segunda passada não muda nada")
	end)

	test("zona da clareira: dentro, fora e pontos aleatórios", function()
		local bounds = WorldLayout.zones.clareira
		local center = bounds.center
		eq(WorldLayout.contains(bounds, center, 0), true, "centro")
		local edge = bounds.half[1]
		eq(
			WorldLayout.contains(bounds, { center[1] + edge + 6, 3, center[3] }, 8),
			true,
			"na folga"
		)
		eq(
			WorldLayout.contains(bounds, { center[1] + edge + 20, 3, center[3] }, 8),
			false,
			"fora em x"
		)
		eq(WorldLayout.contains(bounds, { 0, 3, 0 }, 8), false, "laboratório não é a clareira")
		eq(WorldLayout.contains(bounds, { center[1], 500, center[3] }, 8), false, "alto demais")
		local rng = RNG.makeStream(9)
		for _ = 1, 200 do
			local point = WorldLayout.randomPoint(bounds, 6, rng)
			if not WorldLayout.contains(bounds, point, -6 + 1e-9) then
				error("ponto fora da área com recuo")
			end
		end
	end)

	test("encontro da clareira tem zona montada no mapa", function()
		for _, encounter in config.Encounters do
			if encounter.kind == "wild" and WorldLayout.zones[encounter.zoneId] == nil then
				error(`{encounter.id} sem área no WorldLayout`)
			end
		end
	end)

	test("constantes da rodada 1", function()
		if Constants.RECEIPT_HISTORY_LIMIT < 10 then
			error("histórico de recibos curto demais")
		end
		local potion = config.devProductsById.pocao_sorte
		if Constants.LUCK_BOOST_CAP_SECONDS < potion.durationSeconds then
			error("teto menor que uma poção")
		end
	end)
end
