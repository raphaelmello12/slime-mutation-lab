-- Rodada 10, parte 0: bônus de moedas com teto, farm AFK e agenda de avisos.

local CoinBonus = require("../src/shared/CoinBonus")
local AfkFarm = require("../src/shared/AfkFarm")
local NotifySchedule = require("../src/shared/NotifySchedule")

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
end
