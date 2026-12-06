-- Rodada 10, parte 0: bônus de moedas com teto, farm AFK e agenda de avisos.

local CoinBonus = require("../src/shared/CoinBonus")
local AfkFarm = require("../src/shared/AfkFarm")
local NotifySchedule = require("../src/shared/NotifySchedule")
local LabUpgrades = require("../src/shared/LabUpgrades")
local Income = require("../src/shared/Income")
local CaptureFxRules = require("../src/shared/CaptureFxRules")
local RarityStyle = require("../src/shared/RarityStyle")
local Compliance = require("../src/shared/Compliance")
local Receipts = require("../src/shared/Receipts")
local ShopLayout = require("../src/shared/ShopLayout")
local AuraRules = require("../src/shared/AuraRules")
local TelemetryRules = require("../src/shared/TelemetryRules")

return function(test, eq, close, config)
	local function withPasses(list: { string }): any
		local passes = {}
		for _, id in list do
			passes[id] = true
		end
		return { passes = passes }
	end

	test("r10 bônus: amigos +10% cada até 3, Premium +10%", function()
		local data = withPasses({})
		close(CoinBonus.multiplier(data, config, { friends = 0 }), 1, 1e-9, "sem nada")
		close(CoinBonus.multiplier(data, config, { friends = 1 }), 1.1, 1e-9, "1 amigo")
		close(CoinBonus.multiplier(data, config, { friends = 3 }), 1.3, 1e-9, "3 amigos")
		close(CoinBonus.multiplier(data, config, { friends = 9 }), 1.3, 1e-9, "teto de 3 amigos")
		close(CoinBonus.multiplier(data, config, { premium = true }), 1.1, 1e-9, "Premium")
		close(
			CoinBonus.multiplier(data, config, { friends = 3, premium = true }),
			1.4,
			1e-9,
			"amigos + Premium = teto social 40%"
		)
		close(CoinBonus.multiplier(data, config, { friends = -2 }), 1, 1e-9, "negativo vira 0")
		close(CoinBonus.multiplier(data, config, { friends = 0 / 0 }), 1, 1e-9, "NaN vira 0")
	end)

	test("r10 bônus: passes multiplicam e o total tem teto", function()
		local cap = config.Engagement.coinBonus.totalCap
		local x2 = withPasses({ "moedas_x2" })
		close(CoinBonus.multiplier(x2, config, {}), 2, 1e-9, "Moedas x2")
		close(CoinBonus.multiplier(x2, config, { friends = 1 }), 2.2, 1e-9, "x2 com 1 amigo")
		local all = withPasses({ "moedas_x2", "vip" })
		local full = CoinBonus.multiplier(all, config, { friends = 3, premium = true })
		eq(full <= cap + 1e-9, true, "nunca passa do teto")
		close(full, math.min(2 * 1.1 * 1.4, cap), 1e-9, "x2 × VIP × social, com teto")
	end)

	test("r10 bônus: coleta offline só leva os passes", function()
		local x2 = withPasses({ "moedas_x2" })
		close(
			CoinBonus.multiplier(x2, config, { friends = 3, premium = true, offline = true }),
			2,
			1e-9,
			"offline ignora amigos/Premium"
		)
		eq(CoinBonus.social(config, { friends = 3, offline = true }), 0, "social offline")
	end)

	test("r10 farm: degraus 15/30/60 e taxa cresce com o nível", function()
		close(AfkFarm.tierMult(config, 0), 1, 1e-9, "0 min")
		close(AfkFarm.tierMult(config, 14.9), 1, 1e-9, "antes de 15")
		close(AfkFarm.tierMult(config, 15), 1.25, 1e-9, "15 min")
		close(AfkFarm.tierMult(config, 30), 1.5, 1e-9, "30 min")
		close(AfkFarm.tierMult(config, 60), 2, 1e-9, "60 min")
		close(AfkFarm.tierMult(config, 600), 2, 1e-9, "teto do degrau")
		local tier, nextIn = AfkFarm.tierInfo(config, 20)
		eq(tier, 2, "degrau 2")
		close(nextIn :: number, 10, 1e-9, "faltam 10 min")
		local _, last = AfkFarm.tierInfo(config, 90)
		eq(last, nil, "último degrau sem próximo")
		if AfkFarm.basePerMinute(config, 50) <= AfkFarm.basePerMinute(config, 10) then
			error("a taxa deveria subir com o nível")
		end
	end)

	test("r10 farm: ligar, render, zerar ao sair e retomar na reconexão", function()
		local data: any = {}
		local t0 = 10 * 86400 + 3600
		eq(AfkFarm.start(data, config, t0), false, "primeira vez não é retomada")
		local total = 0
		for step = 1, 6 * 60 do
			total += AfkFarm.step(data, config, t0 + step * 10, 10, 20, 1)
		end
		-- 60 min a nível 20: 15 min x1 + 15 x1,25 + 30 x1,5 (até o minuto 60).
		local base = AfkFarm.basePerMinute(config, 20)
		local expected = base * (15 * 1 + 15 * 1.25 + 30 * 1.5)
		close(total, expected, 2, "moedas da 1ª hora")
		-- Reconexão em 60 s: tempo contínuo segue.
		local back = t0 + 3600 + 60
		eq(AfkFarm.start(data, config, back), true, "retomou")
		close(AfkFarm.minutesActive(data, back), 61, 0.01, "contínuo intacto")
		-- Saiu da estação: zera.
		AfkFarm.stop(data)
		eq(AfkFarm.minutesActive(data, back), 0, "zerou")
		-- Voltou depois do prazo: começa do zero.
		eq(AfkFarm.start(data, config, back + 3600), false, "fora do prazo")
		close(AfkFarm.minutesActive(data, back + 3600), 0, 1e-9, "do zero")
	end)

	test("r10 farm: teto diário e dia novo", function()
		local data: any = {}
		local maxSeconds = config.Engagement.afk.maxHoursPerDay * 3600
		local day = 20 * 86400
		AfkFarm.start(data, config, day)
		local now = day
		local earnedAfterCap = 0
		while now < day + maxSeconds + 1800 do
			now += 60
			local got = AfkFarm.step(data, config, now, 60, 30, 1)
			if now > day + maxSeconds + 60 then
				earnedAfterCap += got
			end
		end
		eq(earnedAfterCap, 0, "nada depois do teto")
		eq(AfkFarm.secondsLeftToday(data, config, now), 0, "sem segundos hoje")
		eq(AfkFarm.secondsLeftToday(data, config, day + 86400 + 10), maxSeconds, "dia novo")
		-- Desligada não rende; dt inválido não rende.
		AfkFarm.stop(data)
		eq(AfkFarm.step(data, config, day + 86400 + 20, 60, 30, 1), 0, "desligada")
		AfkFarm.start(data, config, day + 86400 + 30)
		eq(AfkFarm.step(data, config, day + 86400 + 40, 0 / 0, 30, 1), 0, "dt NaN")
		eq(AfkFarm.step(data, config, day + 86400 + 40, -5, 30, 1), 0, "dt negativo")
	end)

	test("r10 farm: perfil estragado é consertado", function()
		local data: any = {
			afkFarm = { active = "sim", startedAt = 0 / 0, remainder = 9, secondsToday = -3 },
		}
		local farm = AfkFarm.ensure(data)
		eq(farm.active, false, "active vira bool")
		eq(farm.startedAt, 0, "NaN vira 0")
		eq(farm.remainder, 1, "resto no máximo 1")
		eq(farm.secondsToday, 0, "negativo vira 0")
		data.afkFarm = "lixo"
		eq(type(AfkFarm.ensure(data)), "table", "recria")
	end)

	test("r10 avisos: mutação e ovo de chefe só com string configurada", function()
		local now = 100 * 86400 + 5000
		local data: any = {
			incubator = { readyAt = now + 3600 },
			bossEggDay = { boss_vulcao = 100 },
		}
		-- Strings vazias (padrão): nada é agendado.
		eq(#NotifySchedule.plan(data, config, now), 0, "desligado sem string")
		local saved = table.clone(config.Engagement.notifications)
		config.Engagement.notifications.mutationReadyMessageId = "abc"
		config.Engagement.notifications.bossEggMessageId = "def"
		local plan = NotifySchedule.plan(data, config, now)
		eq(#plan, 2, "dois avisos")
		eq(plan[1].kind, "mutacao", "mutação")
		eq(plan[1].at, now + 3600, "hora da mutação")
		eq(plan[2].kind, "ovo_chefe", "ovo")
		eq(plan[2].at, 101 * 86400 + saved.bossEggOffsetSeconds, "meia-noite UTC + atraso")
		-- Mutação quase pronta não avisa (já estará pronta antes de valer a pena).
		data.incubator.readyAt = now + 60
		eq(NotifySchedule.mutationDue(data, config, now), nil, "perto demais")
		-- Ovo pego ontem: já voltou, sem aviso.
		data.bossEggDay = { boss_vulcao = 99 }
		eq(NotifySchedule.bossEggDue(data, config, now), nil, "ovo de ontem")
		-- Opção desligada em Opções.
		data.incubator.readyAt = now + 7200
		data.settings = { notifications = false }
		eq(#NotifySchedule.plan(data, config, now), 0, "jogador desligou")
		config.Engagement.notifications.mutationReadyMessageId = saved.mutationReadyMessageId
		config.Engagement.notifications.bossEggMessageId = saved.bossEggMessageId
	end)

	test("r10 favorito: Raro é a raridade do pedido", function()
		local order = config.Engagement.favorite.afterRarityOrder
		eq(config.raritiesById.Raro.order, order, "Raro dispara o pedido")
		if config.raritiesById.Incomum.order >= order then
			error("Incomum não pode disparar")
		end
	end)

	test("r10 melhorias: custo cresce, nível de jogador e máximo", function()
		for _, upgrade in config.LabUpgrades.upgrades do
			local previous = 0
			for level = 0, upgrade.maxLevel - 1 do
				local cost = LabUpgrades.cost(config, upgrade.id, level) :: number
				if cost <= previous then
					error(`{upgrade.id}: custo do nível {level + 1} não cresceu`)
				end
				previous = cost
			end
			eq(
				LabUpgrades.cost(config, upgrade.id, upgrade.maxLevel),
				nil,
				`{upgrade.id} sem custo no máximo`
			)
			eq(
				LabUpgrades.requiredLevel(config, upgrade.id, 1),
				upgrade.minLevel,
				`{upgrade.id} nível mínimo`
			)
		end
		local data: any = { coins = 10 ^ 12, maxSlots = 25 }
		eq(LabUpgrades.deny(data, config, "nada", 100), "unknown", "desconhecida")
		eq(LabUpgrades.deny(data, config, "destilador", 1), "level", "nível baixo")
		eq(LabUpgrades.deny({ coins = 0 }, config, "destilador", 100), "not_enough_coins", "pobre")
		local before = data.coins
		local level, cost = LabUpgrades.buy(data, config, "destilador")
		eq(level, 1, "nível 1")
		eq(data.coins, before - cost, "desconta")
		-- Armazém soma espaços.
		LabUpgrades.buy(data, config, "armazem")
		eq(data.maxSlots, 30, "+5 espaços")
		-- Até o máximo e não passa.
		for _ = 1, 100 do
			if LabUpgrades.deny(data, config, "destilador", 100) ~= nil then
				break
			end
			LabUpgrades.buy(data, config, "destilador")
		end
		local maxLevel = LabUpgrades.def(config, "destilador").maxLevel
		eq(LabUpgrades.level(data, "destilador"), maxLevel, "parou no máximo")
		eq(LabUpgrades.deny(data, config, "destilador", 100), "max", "máximo")
		close(
			LabUpgrades.flaskMult(data, config),
			1 + 0.015 * maxLevel,
			1e-9,
			"destilador no máximo"
		)
	end)

	test(
		"r10 melhorias: efeitos (frascos, incubadora com piso, farm) e perfil estragado",
		function()
			local data: any =
				{ labUpgrades = { incubadora = 10, estacao_farm = 3, destilador = -4 } }
			close(LabUpgrades.incubatorMult(data, config), 1 - 0.4, 1e-9, "incubadora -40%")
			close(LabUpgrades.farmMult(data, config), 1 + 0.24, 1e-9, "farm +24%")
			close(LabUpgrades.flaskMult(data, config), 1, 1e-9, "nível negativo vira 0")
			data.labUpgrades.incubadora = 999
			eq(LabUpgrades.incubatorMult(data, config) >= 0.1, true, "piso de 10% do tempo")
			data.labUpgrades = "lixo"
			eq(LabUpgrades.level(data, "destilador"), 0, "tabela inválida")
			-- O Destilador entra na renda da prateleira.
			local shelfData: any = {
				inventory = {
					{ uid = "a", slimeId = "slime_normal_01", stars = 0, mutations = {} },
				},
				shelf = { "a" },
				labUpgrades = {},
			}
			local base = Income.shelfPerSecond(shelfData, config)
			shelfData.labUpgrades.destilador = 10
			close(Income.shelfPerSecond(shelfData, config), base * 1.15, 1e-9, "+15% nos frascos")
		end
	)

	test("r10 tônico: preço sobe com o nível, soma tempo até 1 h, sorte com teto", function()
		local tonic = config.LabUpgrades.tonic
		eq(LabUpgrades.tonicCost(config, 1), tonic.minCost, "preço mínimo")
		eq(LabUpgrades.tonicCost(config, 20), 150 * 20 + 8 * 400, "nv 20")
		eq(LabUpgrades.tonicCost(config, 100), 150 * 100 + 8 * 10000, "nv 100")
		if LabUpgrades.tonicCost(config, 60) <= LabUpgrades.tonicCost(config, 40) then
			error("preço deveria subir")
		end
		local data: any = { coins = 10 ^ 9 }
		local now = 1000
		eq(LabUpgrades.tonicDeny(data, config, 1, now), "level", "nível mínimo")
		for _ = 1, 6 do
			eq(LabUpgrades.tonicDeny(data, config, 30, now), nil, "pode")
			LabUpgrades.buyTonic(data, config, 30, now)
		end
		eq(LabUpgrades.tonicSeconds(data, now), 3600, "1 h")
		eq(LabUpgrades.tonicDeny(data, config, 30, now), "cap", "teto de 1 h")
		eq(LabUpgrades.tonicBonus(data, config, now), tonic.luckBonus, "bônus ativo")
		eq(LabUpgrades.tonicBonus(data, config, now + 3601), 0, "acabou")
		eq(LabUpgrades.tonicDeny({ coins = 0 }, config, 30, now), "not_enough_coins", "pobre")
		-- Teto combinado: x2 passe × x2 servidor × (1 + poção 1 + grupo 0,1 + tônico 0,5).
		local luck = (1 + 1 + 0.1 + 0.5) * 2 * 2
		eq(LabUpgrades.capLuck(config, luck), config.LabUpgrades.luckCap, "sorte com teto")
		eq(LabUpgrades.capLuck(config, 2), 2, "abaixo do teto")
	end)

	test("r10 regra de ouro: Super e Mestra também por moedas, nível certo", function()
		local super = config.chargesById.carga_super
		local mestra = config.chargesById.carga_mestra
		if super.softCost <= config.chargesById.carga_boa.softCost then
			error("Super deve custar mais que a Boa")
		end
		if mestra.softCost <= super.softCost then
			error("Mestra deve custar mais que a Super")
		end
		local PlayerLevel = require("../src/shared/PlayerLevel")
		eq(PlayerLevel.chargeLevel(config, "carga_super"), 12, "Super no nv 12")
		eq(PlayerLevel.chargeLevel(config, "carga_mestra"), 25, "Mestra no nv 25")
	end)

	test("r10 frascos: farm ligada rende 25%, desligada 100%, valores do ajuste", function()
		eq(AfkFarm.flaskFactor({}, config), 1, "sem farm")
		eq(AfkFarm.flaskFactor({ afkFarm = { active = false } }, config), 1, "desligada")
		eq(
			AfkFarm.flaskFactor({ afkFarm = { active = true } }, config),
			config.Engagement.afk.flaskFactor,
			"ligada (rodada 13: 0,12)"
		)
		-- Rodada 15 (A3): 55/140 → 35/85 (raros por jogador inflavam a renda).
		eq(config.Flasks.perMinute.Lendario, 35, "Lendário")
		eq(config.Flasks.perMinute.Mitico, 85, "Mítico")
	end)

	test("r10 farm AFK rende bem menos por hora que caçar (nv 20/50/80)", function()
		-- Caça: derrotas (média do drop de moedas do bioma) + frascos cheios.
		-- Farm: degrau máximo + frascos a 25%. Mesma prateleira nos dois.
		for _, level in { 20, 50, 80 } do
			local shelfPerHour = 10 * config.Flasks.perMinute.Epico * 60
			local farmPerHour = AfkFarm.perMinute(config, level, 90) * 60
			local afk = farmPerHour + shelfPerHour * config.Engagement.afk.flaskFactor
			local active = shelfPerHour + 1500
			if afk > active * 0.5 then
				error(`nv {level}: AFK {afk}/h não é bem menor que ativo {active}/h`)
			end
		end
	end)
	test("r10 captura: nível da animação por raridade e promoção do especial", function()
		local tiers = {
			Comum = "quick",
			Incomum = "quick",
			Raro = "glow",
			Epico = "glow",
			Lendario = "epic",
			Mitico = "epic",
		}
		for rarityId, tier in tiers do
			eq(CaptureFxRules.tier(config, rarityId, false), tier, rarityId)
			eq(CaptureFxRules.tier(config, rarityId, true), "epic", rarityId .. " especial")
		end
		eq(CaptureFxRules.tier(config, "naoexiste", false), "quick", "id desconhecido")
	end)

	test("r10 captura: balanços sobem com a raridade (1 a 3)", function()
		local last = 0
		for _, rarity in config.Rarities do
			local plan =
				CaptureFxRules.plan(config, { result = "success", rarityId = rarity.id }, false)
			if plan.shakes < 1 or plan.shakes > 3 then
				error(`{rarity.id}: {plan.shakes} balanços`)
			end
			if plan.shakes < last then
				error(`{rarity.id}: balanços caíram`)
			end
			last = plan.shakes
		end
		eq(
			CaptureFxRules.plan(
				config,
				{ result = "success", rarityId = "Comum", superRare = true },
				false
			).shakes,
			3,
			"super raro"
		)
	end)

	test("r10 captura: Comum/Incomum em menos de 1,5 s e pulável a qualquer hora", function()
		for _, rarityId in { "Comum", "Incomum" } do
			local plan =
				CaptureFxRules.plan(config, { result = "success", rarityId = rarityId }, false)
			if CaptureFxRules.totalSeconds(plan) >= 1.5 + 1e-9 then
				error(`{rarityId}: {CaptureFxRules.totalSeconds(plan)} s`)
			end
			eq(plan.skipAfter, 0, rarityId .. " pula já")
			eq(plan.zoom, false, rarityId .. " sem zoom")
		end
	end)

	test(
		"r10 captura: Raro/Épico brilham; Lendário+ zoom, raios, confete, pular após 1 s",
		function()
			local raro =
				CaptureFxRules.plan(config, { result = "success", rarityId = "Raro" }, false)
			eq(raro.glow and raro.flash, true, "Raro brilha")
			eq(raro.zoom, false, "Raro sem zoom")
			local mitico =
				CaptureFxRules.plan(config, { result = "success", rarityId = "Mitico" }, false)
			eq(
				mitico.zoom and mitico.rays and mitico.confetti and mitico.darken,
				true,
				"Mítico épico"
			)
			eq(mitico.skipAfter, 1, "pular após 1 s")
			eq(mitico.soundKey, "captura_epica", "som próprio")
			local escondido = CaptureFxRules.plan(
				config,
				{ result = "success", rarityId = "Comum", hidden = true },
				false
			)
			eq(escondido.tier, "epic", "canto escondido")
			eq(escondido.special, true, "especial")
			if escondido.cardSeconds < config.RarityStyle.capture.specialSeconds then
				error("especial com cartão curto")
			end
		end
	)

	test("r10 captura: efeitos reduzidos cortam partículas, zoom e raios", function()
		local full = CaptureFxRules.plan(config, { result = "success", rarityId = "Mitico" }, false)
		local reduced =
			CaptureFxRules.plan(config, { result = "success", rarityId = "Mitico" }, true)
		if reduced.particles >= full.particles then
			error("partículas não caíram")
		end
		eq(reduced.zoom, false, "sem zoom")
		eq(reduced.rays, false, "sem raios")
		eq(reduced.confetti, true, "confete continua (leve)")
		if full.particles > config.RarityStyle.capture.poolSize then
			error("passou do pool")
		end
	end)

	test("r10 captura: escape e fuga são curtos, sem cartão nem épico", function()
		for _, result in { "escape", "fled" } do
			local plan =
				CaptureFxRules.plan(config, { result = result, rarityId = "Mitico" }, false)
			eq(plan.result, result, result)
			eq(plan.shakes, 1, result .. " 1 balanço")
			eq(plan.zoom or plan.confetti or plan.flash, false, result .. " sem festa")
			eq(plan.soundKey, "captura_escape", result .. " som")
			if CaptureFxRules.totalSeconds(plan) > 2 then
				error(`{result} longo demais`)
			end
		end
		eq(
			CaptureFxRules.plan(config, { result = "??", rarityId = "Raro" }, false).result,
			"escape",
			"resultado inválido vira escape"
		)
	end)

	test("r10 captura: super raro/escondido vão para o banner; sons existem no Audio", function()
		eq(RarityStyle.announceLevel(config, "Comum", true), "banner", "Comum super raro")
		eq(RarityStyle.announceLevel(config, "Comum", false), nil, "Comum normal")
		eq(RarityStyle.announceLevel(config, "Lendario", false), "banner", "Lendário")
		for _, key in
			{
				"captura_feixe",
				"captura_balanco",
				"captura_ok",
				"captura_brilho",
				"captura_epica",
				"captura_escape",
			}
		do
			if config.Audio.effects[key] == nil then
				error(`falta som {key} em Config/Audio`)
			end
		end
	end)
	test(
		"r10 S12: cargas e Pacote Inicial fora dos aleatórios pagos; Ovo Premium continua",
		function()
			local brazil = Compliance.fromPolicyInfo(config, {
				ArePaidRandomItemsRestricted = true,
				IsPaidItemTradingAllowed = false,
			})
			for _, id in { "pacote_cargas_super", "pacote_cargas_mestras", "pacote_inicial" } do
				eq(Compliance.isPaidRandom(config, id), false, id)
				eq(Compliance.canOffer(config, brazil, id), true, id .. " no Brasil")
			end
			for _, id in { "ovo_premium_1", "ovo_premium_3", "ovo_premium_10" } do
				eq(Compliance.isPaidRandom(config, id), true, id)
				eq(Compliance.canOffer(config, brazil, id), false, id .. " some no Brasil")
			end
			-- Nada na lista entrega carga (a lista é só de sorteio no recibo).
			for _, id in config.Policy.paidRandomProducts do
				eq(#config.devProductsById[id].grants, 0, id .. " sem cargas")
			end
		end
	)

	test("r10 Pacote Inicial Direto: só itens fixos, 1x por conta, tudo sai jogando", function()
		local product = config.devProductsById.pacote_inicial_direto
		assert(product ~= nil, "existe")
		eq(product.onceOnly, true, "oferta única")
		eq(#product.grants, 0, "sem cargas")
		eq(product.premiumEggs, nil, "sem ovo")
		eq(product.coins, nil, "sem moedas")
		eq(Compliance.isPaidRandom(config, product.id), false, "não é aleatório")
		local brazil = Compliance.fromPolicyInfo(config, { ArePaidRandomItemsRestricted = true })
		eq(Compliance.canOffer(config, brazil, product.id), true, "aparece no Brasil")
		-- Regra de ouro: o cosmético também se compra com moedas.
		for _, id in product.cosmeticIds do
			local item = config.cosmeticsById[id]
			assert(item ~= nil and item.coins > 0, `{id} sai por moedas`)
			eq(item.atk == nil and item.luck == nil, true, `{id} só visual`)
		end
		assert(
			config.LabUpgrades.upgrades ~= nil or config.LabUpgrades.armazem ~= nil,
			"espaço sai do Armazém"
		)
		local data: any =
			{ coins = 0, charges = {}, maxSlots = 25, purchaseHistory = {}, cosmetics = {} }
		eq(
			Receipts.applyProduct(
				data,
				"d1",
				product,
				0,
				{ historyLimit = 50, boostCapSeconds = 3600 }
			),
			"granted",
			"entrega"
		)
		eq(data.maxSlots, 30, "+5 espaços")
		eq(data.trainingCredits, 1, "Treino Turbo")
		eq(data.fusionCredits.fusao_m, 1, "crédito de fusão M")
		assert(table.find(data.cosmetics, "mochila_frascos") ~= nil, "mochila")
		eq(data.onceProducts.pacote_inicial_direto, true, "marcado")
		eq(
			Receipts.applyProduct(
				data,
				"d1",
				product,
				0,
				{ historyLimit = 50, boostCapSeconds = 3600 }
			),
			"duplicate",
			"idempotente"
		)
		eq(data.maxSlots, 30, "não duplica")
		local text = Receipts.describe(product, config.chargesById, config.cosmeticsById)
		assert(string.find(text, "+5 espaços", 1, true), "descrição cita os espaços")
	end)
	local function snapshotRows(): any
		local rows = {}
		for _, product in config.DevProducts do
			if product.catalog ~= true then
				table.insert(rows, {
					id = product.id,
					category = product.category or "",
					kind = if type(product.cosmeticIds) == "table"
							and #product.cosmeticIds > 0
						then "cosmetico"
						else "geral",
					robuxLabel = product.robuxLabel or 0,
					onceOwned = false,
				})
			end
		end
		local passes = {}
		for _, pass in config.Monetization.gamePasses do
			table.insert(passes, { id = pass.id, robuxLabel = pass.robuxLabel, owned = false })
		end
		return { products = rows, passes = passes, policy = { offers = {} } }
	end

	test(
		"r10 loja: abas Destaques/Ovos/Passes/Cosméticos/Aceleradores/moedas e todo produto em alguma",
		function()
			local ids = {}
			for _, tab in config.Shop.tabs do
				table.insert(ids, tab.id)
			end
			eq(
				table.concat(ids, ","),
				"destaques,ovos,passes,cosmeticos,aceleradores,moedas",
				"ordem"
			)
			local state = snapshotRows()
			local tabs = ShopLayout.build(config, state)
			local seen = {}
			for _, list in tabs do
				for _, entry in list do
					seen[entry.row.id] = true
				end
			end
			for _, row in state.products do
				-- Rodada 11: o reroll garantido só se compra na Estação (escolhe o slime).
				if config.devProductsById[row.id].rerollCredit == true then
					assert(not seen[row.id], `{row.id} não deveria aparecer na loja`)
				else
					assert(seen[row.id], `{row.id} sem aba`)
				end
			end
			eq(ShopLayout.tabOf(config, config.devProductsById.ovo_premium_3), "ovos", "ovo")
			eq(
				ShopLayout.tabOf(config, config.devProductsById.cosm_coroa_dourada),
				"cosmeticos",
				"cosmético"
			)
			eq(
				ShopLayout.tabOf(config, config.devProductsById.fusao_robux_g),
				"aceleradores",
				"fusão"
			)
			eq(
				ShopLayout.tabOf(config, config.devProductsById.pacote_inicial_direto),
				"destaques",
				"oferta"
			)
			-- Linha do snapshot marca "cosmetico" quem entrega cosmético; a oferta vence.
			eq(
				ShopLayout.tabOf(
					config,
					{ id = "pacote_inicial_direto", category = "oferta", kind = "cosmetico" }
				),
				"destaques",
				"oferta com cosmético fica nos Destaques"
			)
			eq(#tabs.passes, #config.Monetization.gamePasses, "passes")
		end
	)

	test("r10 loja: entrada barata (25–49 R$) nos Destaques e Melhor valor calculado", function()
		local tabs, entryId = ShopLayout.build(config, snapshotRows())
		assert(entryId ~= nil, "tem produto de entrada")
		local robux = config.devProductsById[entryId].robuxLabel
		assert(robux >= 25 and robux <= 49, `entrada {robux}`)
		local best = ShopLayout.bestValueIds(config, nil)
		eq(best.ovo_premium_10, true, "10 ovos é o melhor valor")
		eq(best.ovo_premium_1, nil, "1 ovo não")
		-- Preço por ovo cai com a quantidade.
		local p1 = config.devProductsById.ovo_premium_1.robuxLabel
		local p3 = config.devProductsById.ovo_premium_3.robuxLabel / 3
		local p10 = config.devProductsById.ovo_premium_10.robuxLabel / 10
		assert(p1 > p3 and p3 > p10, "desconto por volume")
		local unit, unitName = ShopLayout.unitPrice(config, "ovo_premium_10")
		eq(unit, math.floor(p10 * 10 + 0.5) / 10, "preço por ovo")
		eq(unitName, "ovo", "unidade")
		eq(ShopLayout.unitPrice(config, "treino_turbo"), nil, "fora de grupo")
		-- Região restrita: sem ovo nenhum, sem selo.
		local none = ShopLayout.bestValueIds(
			config,
			{ ovo_premium_1 = false, ovo_premium_3 = false, ovo_premium_10 = false }
		)
		eq(next(none), nil, "sem selo onde não vende")
		assert(#tabs.destaques >= 4, "destaques cheios")
	end)

	test("r10 loja: pacotes iniciais valem bem mais que o preço (desconto real)", function()
		for _, id in { "pacote_inicial", "pacote_inicial_direto" } do
			local product = config.devProductsById[id]
			local cut = ShopLayout.discount(config, product)
			if cut < 0.3 then
				error(
					`{id}: desconto {cut} (valor {ShopLayout.bundleValue(config, product)} R$, preço {product.robuxLabel})`
				)
			end
			local badges = ShopLayout.badges(config, product, {})
			local texts = {}
			for _, badge in badges do
				table.insert(texts, badge.text)
			end
			assert(table.find(texts, "1x por conta"), id .. " oferta única")
		end
		-- Produto simples não ganha selo de desconto.
		eq(ShopLayout.discount(config, config.devProductsById.treino_turbo), 0, "avulso")
		-- Pacote Realeza: 3 cosméticos por menos que a soma.
		local realeza = config.devProductsById.pacote_realeza
		assert(ShopLayout.discount(config, realeza) > 0, "realeza com desconto")
	end)

	test(
		"r10 loja: preços coerentes (pacote maior nunca custa mais por unidade; nada vende moedas)",
		function()
			local super = ShopLayout.chargeUnitPrice(config, "carga_super")
			local mestra = ShopLayout.chargeUnitPrice(config, "carga_mestra")
			assert(super ~= nil and mestra ~= nil and mestra > super, "Mestra vale mais que Super")
			local last = 0
			for _, id in
				{
					"fusao_robux_p",
					"fusao_robux_m",
					"fusao_robux_g",
					"fusao_robux_xg",
					"fusao_robux_xxg",
				}
			do
				local robux = config.devProductsById[id].robuxLabel
				assert(robux > last, `{id} sobe de preço`)
				last = robux
			end
			for _, product in config.DevProducts do
				assert((product.coins or 0) == 0, `{product.id} não pode dar moedas`)
				assert((product.robuxLabel or 0) > 0, `{product.id} sem preço`)
			end
			eq(config.Policy.sellsCoinsForRobux, false, "sem moedas por Robux")
		end
	)
	test("r10 auras: orçamento de Highlights abaixo do limite do Roblox (31)", function()
		local budget = config.RarityStyle.auras.highlightBudget
		assert(budget > 0 and budget <= 25, `orçamento {budget} deixa folga para o resto do jogo`)
		eq(AuraRules.canHighlight(config, 0), true, "vazio")
		eq(AuraRules.canHighlight(config, budget - 1), true, "último")
		eq(AuraRules.canHighlight(config, budget), false, "cheio vira luz")
	end)

	test("r10 auras: efeitos reduzidos cortam partículas e estrelas, sem zerar", function()
		eq(AuraRules.rate(config, 30, false), 30, "normal")
		local low = AuraRules.rate(config, 30, true)
		assert(low < 30 and low >= 1, `reduzido {low}`)
		eq(AuraRules.rate(config, 1, true), 1, "nunca 0")
		eq(AuraRules.rate(config, 0, true), 0, "sem aura")
		assert(
			AuraRules.orbiters(config, true) < AuraRules.orbiters(config, false),
			"menos estrelas"
		)
	end)

	test("r10 auras: cor da partícula mistura aura e elemento; toda aura tem cor", function()
		local first, last = AuraRules.particleColors(config, { 200, 200, 200 }, { 0, 0, 0 })
		eq(first[1], 200, "começa na aura")
		assert(last[1] < 200 and last[1] > 0, "termina misturada")
		local same1, same2 = AuraRules.particleColors(config, { 10, 20, 30 }, nil)
		eq(same1, same2, "sem elemento = cor única")
		for _, aura in config.Auras do
			eq(#aura.highlightColor, 3, aura.id .. " highlight")
			eq(#aura.particleColor, 3, aura.id .. " partícula")
			assert(aura.particleRate > 0 and aura.particleRate <= 20, aura.id .. " taxa leve")
		end
		for _, aura in config.RarityAuras do
			assert(aura.style == "raios" or aura.style == "redemoinho", aura.id .. " estilo")
		end
		for _, element in config.Elements do
			eq(#element.color, 3, element.id .. " tem cor")
		end
	end)
	test(
		"r10 captura especial: carga com aura sai de graça (moedas + chefe) e o efeito é limitado",
		function()
			local Potential = require("../src/shared/Potential")
			local function dropsFromBoss(chargeId: string): boolean
				for _, encounter in config.Encounters do
					for _, entry in encounter.drops or encounter.loot or {} do
						if type(entry) == "table" and entry.chargeId == chargeId then
							return true
						end
					end
				end
				return false
			end
			for _, charge in config.Charges do
				if charge.auraId ~= "" then
					assert(charge.softCost > 0, `{charge.id} por moedas`)
					assert(dropsFromBoss(charge.id), `{charge.id} cai de chefe`)
					assert(config.aurasById[charge.auraId] ~= nil, `{charge.id} aura existe`)
					local floor = Potential.chargeFloor(config, charge.id)
					assert(floor > 0 and floor < 50, `{charge.id} piso de IV leve ({floor})`)
					assert(charge.multiplier <= 3, `{charge.id} multiplicador limitado`)
				end
			end
			-- Chance de captura nunca passa do teto, nem com a melhor carga.
			assert(config.Combat.capture.chanceCap < 1, "teto de captura < 100%")
			-- Evento Lua Prisma: aura extra só quando a carga não deu nenhuma, chance pequena.
			local WorldEvents = require("../src/shared/WorldEvents")
			for _, event in config.WorldEvents.events or config.WorldEvents do
				local bonus = type(event) == "table" and WorldEvents.bonusAura(event) or nil
				if bonus ~= nil then
					assert(
						bonus.chance > 0 and bonus.chance <= 0.1,
						`{event.id} chance de aura extra baixa`
					)
					eq(
						WorldEvents.rollBonusAura(event, "Brilho", function()
							return 0
						end),
						"Brilho",
						"não troca aura que já veio"
					)
				end
			end
		end
	)
	test("r10 telemetria: erros agrupados, sem repetir e com teto por minuto", function()
		local a = TelemetryRules.errorKey("Hud", "Players.X.Client.Hud:120: attempt to index nil")
		local b = TelemetryRules.errorKey("Hud", "Players.X.Client.Hud:999: attempt to index nil")
		eq(a, b, "mesma mensagem em linhas diferentes agrupa")
		assert(#a <= TelemetryRules.KEY_LENGTH, "texto curto")
		-- Nome de jogador nunca vai para o Analytics.
		local named = TelemetryRules.errorKey(
			"Servidor",
			"Humanoid is not a valid member of Workspace.Fulano_99 (Players.Fulano_99)",
			{ "Fulano_99", "Fu" }
		)
		assert(string.find(named, "Fulano", 1, true) == nil, `nome vazou: {named}`)
		local mid = TelemetryRules.errorKey("Hud", "erro em Players.Beltrano.PlayerGui.Painel")
		assert(string.find(mid, "Beltrano", 1, true) == nil, `nome vazou: {mid}`)
		local window = TelemetryRules.newWindow()
		eq(TelemetryRules.allowError(window, "x", 0), true, "1º")
		eq(TelemetryRules.allowError(window, "x", 10), false, "repetido logo depois")
		eq(
			TelemetryRules.allowError(window, "x", 10 + TelemetryRules.REPEAT_SECONDS),
			true,
			"volta depois"
		)
		local fresh = TelemetryRules.newWindow()
		for index = 1, TelemetryRules.MAX_PER_MINUTE do
			eq(TelemetryRules.allowError(fresh, `e{index}`, 1), true, `erro {index}`)
		end
		eq(TelemetryRules.allowError(fresh, "extra", 2), false, "teto por minuto")
		eq(TelemetryRules.allowError(fresh, "extra", 70), true, "novo minuto")
	end)
	test("r10 sons: toda chave tocada pelo jogo tem id (exceto música opcional)", function()
		local effects = config.Audio.effects
		local keys = { "click", "victory", "levelUp", "racha", "anuncio" }
		for _, style in config.RarityStyle.byRarity do
			table.insert(keys, style.hatch.soundKey)
		end
		for _, rarity in config.Rarities do
			for _, result in { "success", "escape" } do
				table.insert(
					keys,
					CaptureFxRules.plan(config, { result = result, rarityId = rarity.id }, false).soundKey
				)
			end
		end
		for _, key in { "captura_feixe", "captura_balanco" } do
			table.insert(keys, key)
		end
		for _, key in keys do
			local id = effects[key]
			assert(type(id) == "number" and id > 0 and id == math.floor(id), `som {key} sem id`)
		end
		assert(effects.volume > 0 and effects.volume <= 1, "volume")
	end)
	test("r10 1ª captura: garantida no Comum/Incomum atordoado, só uma vez", function()
		local Capture = require("../src/shared/Capture")
		eq(Capture.firstGuaranteed(config, "Comum", true, 0), true, "Comum atordoado")
		eq(Capture.firstGuaranteed(config, "Incomum", true, 0), true, "Incomum atordoado")
		eq(Capture.firstGuaranteed(config, "Raro", true, 0), false, "Raro não")
		eq(Capture.firstGuaranteed(config, "Comum", false, 0), false, "precisa atordoar")
		eq(Capture.firstGuaranteed(config, "Comum", true, 1), false, "só a primeira")
		local rows = Capture.rows(config, {
			rarityId = "Comum",
			superRare = false,
			hpFraction = 0,
			stunned = true,
			guaranteed = true,
		}, 1, 1, 0, {})
		for _, row in rows do
			eq(row.chance, 1, row.chargeId .. " mostra 100%")
		end
		local success = Capture.attempt(1, function()
			return 0.999999
		end, 0, 30)
		eq(success, true, "100% sempre acerta")
	end)

	test("r10 1ª captura em menos de 60 s (andar + chocar + luta + aspirar)", function()
		local Battle = require("../src/shared/Battle")
		local WorldLayout = require("../src/shared/WorldLayout")
		local lab = WorldLayout.lab
		local function dist(a: { number }, b: { number }): number
			return math.sqrt((a[1] - b[1]) ^ 2 + (a[3] - b[3]) ^ 2)
		end
		local speed = config.Hunting.walkSpeed or 16
		local walkToIncubator = dist(lab.spawn, lab.incubator) / speed
		local hatch = 0.4 + 6 * 0.3 + config.RarityStyle.byRarity.Comum.hatch.seconds
		-- Da incubadora até a borda mais próxima da Clareira (selvagens nascem perto do jogador).
		local clareira = WorldLayout.zones and WorldLayout.zones.clareira
			or { center = { 0, 0, 190 }, half = { 116, 40, 110 } }
		local edge = { clareira.center[1], 0, clareira.center[3] - clareira.half[3] }
		local walkToWild = dist(lab.incubator, edge) / speed
		local worst = 0
		local encounter = config.encountersById.selvagem_clareira
		local Capture = require("../src/shared/Capture")
		local Spawning = require("../src/shared/Spawning")
		-- Playtest da rodada 10: a versão antiga só olhava as lutas VENCIDAS e
		-- escondia que o inicial perdia 33–86% delas. Agora toda derrota falha o
		-- teste: todo inicial, com a ajuda de iniciante, vence todo Comum/Incomum
		-- da Clareira em 10 sementes.
		for _, choice in config.Tutorial.choices do
			for _, row in Spawning.odds(encounter, config) do
				local rarityId = config.slimesById[row.slimeId].rarityId
				local assist = Capture.beginnerAssist(config, rarityId, 0)
				if assist ~= nil then
					for seed = 1, 10 do
						local starter = {
							uid = "s",
							slimeId = choice.slimeId,
							mutations = {},
							stars = 0,
							auraId = "",
						}
						local team = Battle.teamFromInventory({ starter }, config)
						local enemy = Battle.wildFighter(
							row.slimeId,
							Spawning.difficulty(encounter, row.superRare, config),
							config
						)
						enemy.hpScale = assist.hpScale
						enemy.damageScale = assist.damageScale
						local sim = Battle.newSim(team, { enemy }, seed * 7, config)
						while Battle.outcome(sim) == "ongoing" and sim.rounds < 200 do
							Battle.stepRound(sim)
						end
						if Battle.outcome(sim) ~= "player" then
							error(
								`{choice.slimeId} perde de {row.slimeId} ({rarityId}) na 1ª luta (semente {seed})`
							)
						end
						worst = math.max(worst, sim.rounds * config.Hunting.battleRoundSeconds)
					end
				end
			end
		end
		assert(Capture.beginnerAssist(config, "Comum", 0) ~= nil, "ajuda no Comum")
		assert(Capture.beginnerAssist(config, "Incomum", 0) ~= nil, "ajuda no Incomum")
		-- A ajuda some depois da 1ª captura e não vale para Raro ou melhor.
		-- Rodada 15 (A2): continua (mais leve) até a 3ª captura e então some.
		local until_ = config.Tutorial.firstCapture.assistUntilCaptures
		assert(Capture.beginnerAssist(config, "Comum", until_) == nil, "some depois da 3ª captura")
		assert(Capture.beginnerAssist(config, "Raro", 0) == nil, "Raro sem ajuda")
		local capture = 1.5
		local total = walkToIncubator + hatch + walkToWild + worst + capture
		if total >= 60 then
			error(
				`1ª captura levaria {math.floor(total)} s (luta {worst} s, caminhada {math.floor(
					walkToWild
				)} s)`
			)
		end
		print(`     1ª captura estimada: {math.floor(total + 0.5)} s (luta mais longa {worst} s)`)
	end)

	test("r10 idioma: loja e captura têm pt-BR e inglês; telas sem texto fixo", function()
		local Locale = require("../src/shared/Locale")
		local keys = Locale.keys()
		local needed =
			{ "shop.confirm", "shop.odds", "shop.preview", "shop.empty", "shop.notForSale" }
		for _, tab in config.Shop.tabs do
			table.insert(needed, `shop.tab.{tab.id}`)
		end
		for _, id in { "valor", "entrada", "unico", "permanente" } do
			table.insert(needed, `shop.badge.{id}`)
		end
		for _, key in { "success", "superRare", "escaped", "fled", "skip", "iv" } do
			table.insert(needed, `capture.{key}`)
		end
		for _, key in needed do
			local entry = keys[key]
			assert(entry ~= nil, `falta a chave {key}`)
			assert(entry.pt ~= "" and entry.en ~= "", `chave {key} vazia`)
		end
		-- Inglês sem acentos do português (sinal de tradução esquecida).
		for key, entry in keys do
			assert(
				string.find(entry.en, "[ãõçÃÕÇ]") == nil,
				`inglês de {key} parece português: {entry.en}`
			)
		end
		-- Os textos traduzidos não podem voltar fixos nas telas.
		local fs = require("@lune/fs")
		local shop = fs.readFile("src/client/ShopPanel.luau")
		for _, fixed in
			{ 'row, "Chances"', 'row, "Prévia"', '"Nada por aqui agora."', "tab.label" }
		do
			assert(string.find(shop, fixed, 1, true) == nil, `ShopPanel ainda tem {fixed} fixo`)
		end
		local fx = fs.readFile("src/client/CaptureFx.luau")
		for _, fixed in { 'then "Capturado!"', 'else "Capturado!"', '"Escapou!",', 'then "Fugiu!"' } do
			assert(string.find(fx, fixed, 1, true) == nil, `CaptureFx ainda tem {fixed} fixo`)
		end
		-- A tabela de localização leva tudo (fonte pt-BR, en).
		local rows = Locale.entries()
		local count = 0
		for _ in keys do
			count += 1
		end
		eq(#rows, count, "uma linha por chave")
		eq(Locale.t("shop.confirmProduct", { name = "Ovo" }), "Comprar Ovo?", "pt com variável")
	end)

	test("r10 balanço: nenhuma forma de conseguir slime com moedas dá lucro na venda", function()
		local SellRules = require("../src/shared/SellRules")
		local function ivs(value: number): any
			return {
				hp = value,
				atk = value,
				def = value,
				spAtk = value,
				spDef = value,
				spd = value,
			}
		end
		local function firstOf(rarityId: string, mutant: boolean): any?
			for _, def in config.AllSlimes do
				if def.rarityId == rarityId and (def.mutant == true) == mutant then
					return def
				end
			end
			return nil
		end
		-- wild = true: captura (selvagem nunca é mutante nem tem cor; BattleService
		-- grava mutations = {}). Senão, o teto de tudo (mutante + cor).
		local function maxPrice(
			rarityId: string,
			stars: number,
			auraId: string,
			wild: boolean?
		): number
			local best = 0
			for _, mutant in if wild then { false } else { false, true } do
				local def = firstOf(rarityId, mutant)
				if def ~= nil then
					best = math.max(
						best,
						SellRules.price(config, {
							slimeId = def.id,
							stars = stars,
							ivs = ivs(100),
							auraId = auraId,
							mutations = if wild then {} else { "x" },
						})
					)
				end
			end
			return best
		end
		-- 1) Captura: toda carga vendida por moedas, pistola no máximo, com pity.
		local gunMax = 1 + (config.Gun.maxLevel - 1) * config.Gun.bonusPerLevel
		for _, charge in config.Charges do
			if charge.softCost > 0 then
				for _, rarity in config.Rarities do
					local chance = rarity.captureBase * charge.multiplier * gunMax
					if rarity.id == "Lendario" or rarity.id == "Mitico" then
						chance *= config.Hunting.superRare.captureMultiplier
					end
					chance = math.min(1, chance)
					local pity = rarity.capturePity or 0
					local throws = if pity > 0
						then (1 - (1 - chance) ^ pity) / chance
						else 1 / chance
					local cost = charge.softCost * throws
					local sale = maxPrice(rarity.id, 0, charge.auraId, true)
					assert(
						sale < cost,
						`{charge.id} em {rarity.id}: vende {sale}, custa {math.floor(cost)}`
					)
				end
			end
		end
		-- 2) Mutação: consome as entradas. O valor esperado do resultado (no teto de
		-- tudo: IV 100, mutante, cor) fica abaixo do custo + venda das entradas.
		local rules = config.Breeding
		local orderOf, byOrder = {}, {}
		for _, rarity in config.Rarities do
			orderOf[rarity.id] = rarity.order
			byOrder[rarity.order] = rarity.id
		end
		for _, rarity in config.Rarities do
			local apex = rules.apexChances[rarity.id]
			local tier = rules.byRarity[rarity.id]
			if apex ~= nil and tier ~= nil then
				for stars = 0, 5 do
					local mult = rules.starMult.base + rules.starMult.perStar * stars
					local boost = 1 + rules.maxBonus
					local mythic = math.min(rules.caps.Mitico, apex.mitico * mult * boost)
					local legend = math.min(rules.caps.Lendario, apex.lendario * mult * boost)
					if rarity.id == "Mitico" then
						mythic, legend = 1, 0
					end
					local rest = math.max(0, 1 - mythic - legend)
					local up = byOrder[(orderOf[rarity.id] or 1) + 1] or rarity.id
					local expected = mythic * maxPrice("Mitico", 0, "")
						+ legend * maxPrice("Lendario", 0, "")
						+ rest * maxPrice(up, 0, "")
					local def = firstOf(rarity.id, false)
					local inputs = 3
						* SellRules.price(config, { slimeId = def.id, stars = stars, ivs = ivs(0) })
					assert(
						expected < tier.cost + inputs,
						`mutação {rarity.id} {stars}★: resultado vale {math.floor(expected)}, custa {tier.cost} + {inputs}`
					)
				end
			end
		end
	end)

	test("r10 balanço: todo chefe é vencível com o time que o nível deixa usar", function()
		local Battle = require("../src/shared/Battle")
		local levels = config.PlayerLevel
		-- Melhor (raridade, estrelas) que pode lutar no nível.
		local function bestAllowed(level: number): (string, number)
			local bestId, bestOrder, bestStars = "Comum", 0, 0
			for _, rarity in config.Rarities do
				local row = levels.teamLevels[rarity.id]
				if row ~= nil then
					for stars = 5, 0, -1 do
						if row[stars + 1] <= level then
							if rarity.order > bestOrder then
								bestId, bestOrder, bestStars = rarity.id, rarity.order, stars
							end
							break
						end
					end
				end
			end
			return bestId, bestStars
		end
		local function winRate(team: { any }, encounter: any): (number, number)
			local wins, rounds = 0, 0
			for seed = 1, 10 do
				local result = Battle.resolve(
					Battle.teamFromInventory(team, config),
					{ Battle.bossFighter(encounter) },
					seed * 131,
					config
				)
				rounds += result.rounds
				if result.winner == "player" then
					wins += 1
				end
			end
			return wins / 10, rounds / 10
		end
		for _, encounter in config.Encounters do
			if encounter.kind == "boss" then
				local biome = config.biomesById[encounter.zoneId]
				local order = if biome ~= nil then biome.order else 1
				-- Alguns níveis depois de entrar na zona (o jogador caça antes do chefe).
				local level = (levels.zoneLevels[order] or 1) + 4
				local rarityId, stars = bestAllowed(level)
				local winners = 0
				for _, def in config.Slimes do
					if def.rarityId == rarityId and def.mutant ~= true then
						local team = {}
						for index = 1, 3 do
							table.insert(team, {
								uid = tostring(index),
								slimeId = def.id,
								stars = stars,
								mutations = {},
								auraId = "",
							})
						end
						if winRate(team, encounter) >= 0.7 then
							winners += 1
						end
					end
				end
				assert(
					winners >= 3,
					`{encounter.id} (nv {level}, {rarityId} {stars}★): só {winners} times vencem`
				)
				-- Time de quem já caça super raros vence sempre e sem luta infinita.
				local late = {}
				for index, entry in config.Pacing.lateTeam do
					table.insert(late, {
						uid = `l{index}`,
						slimeId = entry.slimeId,
						stars = entry.stars,
						mutations = {},
						auraId = "",
					})
				end
				local rate, rounds = winRate(late, encounter)
				assert(rate >= 0.9, `{encounter.id}: time avançado vence só {rate}`)
				assert(rounds <= 120, `{encounter.id}: luta longa demais ({rounds} rodadas)`)
			end
		end
	end)

	test("r10 erros amigáveis: todo código de recusa da troca tem texto", function()
		local fs = require("@lune/fs")
		local service = fs.readFile("src/server/Services/TradeService.luau")
		local block = string.match(service, "local DENIAL[^\n]*\n(.-)\n}")
		assert(block ~= nil, "tabela DENIAL da troca")
		local known = {}
		for key in string.gmatch(block, '%s*([%w_]+) = "') do
			known[key] = true
		end
		for _, file in { "src/shared/Trade.luau", "src/shared/Compliance.luau" } do
			for code in string.gmatch(fs.readFile(file), 'return "([%w_]+)"') do
				if code ~= "a_" and code ~= "b_" and #code > 2 then
					if file == "src/shared/Trade.luau" or code == "paid_trade_blocked" then
						assert(known[code], `código de troca sem texto: {code} ({file})`)
					end
				end
			end
		end
		-- Nada de cair no código cru.
		assert(string.find(service, "] or denial}", 1, true) == nil, "fallback cru (denial)")
		assert(string.find(service, "] or reason}", 1, true) == nil, "fallback cru (reason)")
		-- Erro técnico (err do pcall) nunca vai para o aviso do jogador; só para o Output.
		for _, entry in fs.readDir("src/client") do
			if string.sub(entry, -5) == ".luau" then
				for line in string.gmatch(fs.readFile(`src/client/{entry}`), "[^\n]+") do
					if
						string.find(line, "oast(", 1, true)
						and string.find(line, "tostring(err", 1, true)
					then
						error(`{entry}: aviso mostra erro técnico: {line}`)
					end
				end
			end
		end
	end)

	test("r10 UI: escala cabe em celular, PC e TV; painel de 700 px nunca passa da tela", function()
		local UiScale = require("../src/shared/UiScale")
		local screens = {
			{ "PC 1080p", 1920, 1080, UiScale.DESKTOP_MIN },
			{ "notebook", 1366, 768, UiScale.DESKTOP_MIN },
			{ "Studio baixo", 1914, 540, UiScale.DESKTOP_MIN },
			{ "celular deitado", 844, 390, UiScale.TOUCH_MIN },
			{ "celular pequeno", 568, 320, UiScale.TOUCH_MIN },
			{ "celular em pé", 390, 844, UiScale.TOUCH_MIN },
			{ "tablet", 1024, 768, UiScale.TOUCH_MIN },
			{ "TV 4K", 3840, 2160, UiScale.DESKTOP_MIN },
		}
		for _, screen in screens do
			local name, width, height, minimum = screen[1], screen[2], screen[3], screen[4]
			local scale = UiScale.compute(width, height, minimum)
			assert(
				700 * scale <= width,
				`{name}: painel de 700 px passa da tela ({700 * scale} > {width})`
			)
			assert(scale > 0 and scale <= UiScale.MAX, `{name}: escala {scale}`)
		end
		close(
			UiScale.compute(844, 390, UiScale.TOUCH_MIN),
			UiScale.TOUCH_MIN,
			1e-9,
			"toque com mínimo"
		)
		close(UiScale.compute(1600, 900, UiScale.DESKTOP_MIN), 900 / 760, 1e-9, "PC pela altura")
		eq(UiScale.compute(3840, 2160, UiScale.DESKTOP_MIN), UiScale.MAX, "teto na TV")
		-- Toda tela usa a regra única (nada de math.clamp(viewport.Y / 760) solto).
		local fs = require("@lune/fs")
		for _, file in { "src/client/Hud.luau", "src/client/Ui.luau" } do
			local source = fs.readFile(file)
			assert(string.find(source, "UiScale.compute", 1, true) ~= nil, `{file} sem UiScale`)
			assert(
				string.find(source, "viewport.Y / 760", 1, true) == nil,
				`{file} com regra antiga`
			)
		end
		local init = fs.readFile("src/client/init.client.luau")
		assert(string.find(init, "LandscapeSensor", 1, true) ~= nil, "tela deitada")
	end)
end
