-- Rodada 17: pity de choca por ovo, anti-azar por tempo de caça ativa,
-- expansões do laboratório e o que mais a rodada pedir.

local HatchRoll = require("../src/shared/HatchRoll")
local ProfileData = require("../src/shared/ProfileData")
local Migrations = require("../src/shared/Migrations")
local RNG = require("../src/shared/RNG")
local RareHunt = require("../src/shared/RareHunt")

local T0 = 1796601600

local function eggById(config: any, id: string): any
	for _, egg in config.Eggs do
		if egg.id == id then
			return egg
		end
	end
	error(`sem ovo {id}`)
end

-- Choca `count` vezes o ovo (como o HatchService) e devolve as raridades.
local function hatchMany(
	config: any,
	data: any,
	eggId: string,
	count: number,
	seed: number
): { string }
	local egg = eggById(config, eggId)
	local prepared = HatchRoll.prepareCoinEgg(config, egg)
	local floors = HatchRoll.coinFloors(config)
	local stream = RNG.makeStream(seed)
	local results = {}
	for _ = 1, count do
		local counters = HatchRoll.eggCounters(data, eggId)
		local result = HatchRoll.roll(prepared, {}, 1, function()
			return stream()
		end, counters, floors)
		data.hatchPityByEgg[eggId] = result.pity
		table.insert(results, result.rarityId)
	end
	return results
end

return function(test, eq, _close, config)
	test(
		"r17 pity por ovo: 249 Clareira não garantem Lendário na Caverna (exploit P6)",
		function()
			local data = { hatchPityByEgg = {} }
			hatchMany(config, data, "ovo_clareira", 249, 1)
			-- A Clareira não sorteia Épico nem Lendário: nenhum piso dela anda.
			eq(
				data.hatchPityByEgg.ovo_clareira.Lendario,
				nil,
				"Clareira não tem contador de Lendário"
			)
			eq(data.hatchPityByEgg.ovo_clareira.Epico, nil, "nem de Épico")
			local caverna = data.hatchPityByEgg.ovo_caverna
			eq(caverna, nil, "Caverna intocada")
			-- 1º ovo da Caverna em muitas sementes: Lendário só pela chance natural (5,6%).
			local legendaries = 0
			for seed = 1, 400 do
				local fresh = { hatchPityByEgg = {} }
				hatchMany(config, fresh, "ovo_clareira", 249, seed)
				local first = hatchMany(config, fresh, "ovo_caverna", 1, seed + 1000)[1]
				if first == "Lendario" then
					legendaries += 1
				end
			end
			assert(
				legendaries < 60,
				`Lendário no 1º ovo da Caverna em {legendaries}/400 (esperado ~22)`
			)
		end
	)

	test("r17 pity por ovo: Abismo não enche a garantia da Caverna nem das Ruínas", function()
		local data = { hatchPityByEgg = {} }
		hatchMany(config, data, "ovo_abismo", 120, 7)
		eq(data.hatchPityByEgg.ovo_caverna, nil, "Caverna intocada")
		eq(data.hatchPityByEgg.ovo_ruinas, nil, "Ruínas intocadas")
		assert((data.hatchPityByEgg.ovo_abismo.Lendario or 0) > 0, "o próprio Abismo conta")
	end)

	test("r17 pity por ovo: a garantia do próprio ovo continua valendo", function()
		local lendario = config.raritiesById.Lendario.hatchPity
		local data = { hatchPityByEgg = { ovo_caverna = { Lendario = lendario - 1 } } }
		local first = hatchMany(config, data, "ovo_caverna", 1, 3)[1]
		eq(first, "Lendario", "na vez da garantia sai Lendário")
		eq(data.hatchPityByEgg.ovo_caverna.Lendario, 0, "zera depois")
		-- Mítico só nas Ruínas.
		local mitico = config.raritiesById.Mitico.hatchPity
		local ruinas = { hatchPityByEgg = { ovo_ruinas = { Mitico = mitico - 1 } } }
		eq(
			hatchMany(config, ruinas, "ovo_ruinas", 1, 4)[1],
			"Mitico",
			"Mítico garantido nas Ruínas"
		)
	end)

	test("r17 pity por ovo: 'Garantido em N' só lista o que o ovo sorteia", function()
		local floors = HatchRoll.coinFloors(config)
		local function rows(eggId: string, counters: any?): { [string]: number }
			local prepared = HatchRoll.prepareCoinEgg(config, eggById(config, eggId))
			local out = {}
			for _, row in HatchRoll.pityRowsFor(prepared, floors, counters) do
				out[row.rarityId] = row.left
			end
			return out
		end
		local clareira = rows("ovo_clareira")
		eq(next(clareira), nil, "Clareira sem garantia (não tem Épico+)")
		local caverna = rows("ovo_caverna", { Lendario = 10 })
		eq(caverna.Lendario, config.raritiesById.Lendario.hatchPity - 10, "Lendário em N")
		eq(caverna.Mitico, nil, "Caverna não mostra Mítico")
		eq(
			rows("ovo_ruinas").Mitico,
			config.raritiesById.Mitico.hatchPity,
			"Ruínas mostram Mítico"
		)
	end)

	test(
		"r17 migração v7: contador antigo vai inteiro para o ovo mais barato, sem duplicar",
		function()
			local data = {
				dataVersion = 6,
				hatchPity = { Epico = 12, Lendario = 249, Mitico = 900 },
			}
			local applied = Migrations.run(data, config, 0)
			eq(applied[#applied], "v7: pity de choca por ovo", "passo v7")
			eq(data.dataVersion, 7, "versão 7")
			eq(data.hatchPity.Lendario, 0, "antigo zerado")
			eq(data.hatchPity.Mitico, 0, "antigo zerado (Mítico)")
			-- Ovo mais barato com Épico/Lendário = Abismo (500); com Mítico = Ruínas (600).
			eq(data.hatchPityByEgg.ovo_abismo.Lendario, 249, "Lendário no Abismo")
			eq(data.hatchPityByEgg.ovo_abismo.Epico, 12, "Épico no Abismo")
			eq(data.hatchPityByEgg.ovo_ruinas.Mitico, 900, "Mítico nas Ruínas")
			eq(data.hatchPityByEgg.ovo_caverna, nil, "Caverna (a mais cara) não herda nada")
			local total = 0
			for _, counters in data.hatchPityByEgg do
				total += counters.Lendario or 0
			end
			eq(total, 249, "o progresso não é duplicado")
			-- Idempotente.
			data.dataVersion = 6
			Migrations.run(data, config, 0)
			eq(data.hatchPityByEgg.ovo_abismo.Lendario, 249, "rodar 2 vezes não soma")
		end
	)

	test("r17 migração v7: teto em pity − 1 e valores estragados", function()
		local data =
			{ dataVersion = 6, hatchPity = { Lendario = 99999, Epico = 0 / 0, Mitico = -5 } }
		Migrations.run(data, config, 0)
		eq(
			data.hatchPityByEgg.ovo_abismo.Lendario,
			config.raritiesById.Lendario.hatchPity - 1,
			"teto"
		)
		eq(data.hatchPityByEgg.ovo_abismo.Epico, nil, "NaN ignorado")
		eq(data.hatchPityByEgg.ovo_ruinas, nil, "negativo ignorado")
	end)

	test("r17 sanitize: hatchPityByEgg estragado ou de ovo desconhecido", function()
		local data = {
			inventory = {},
			hatchPityByEgg = {
				ovo_caverna = { Lendario = "12", Mitico = -3, Epico = 0 / 0 },
				ovo_falso = { Lendario = 249 },
				ovo_ruinas = "x",
			},
		}
		ProfileData.sanitize(data, config, 3, 0)
		eq(data.hatchPityByEgg.ovo_caverna.Lendario, 12, "texto vira número")
		eq(data.hatchPityByEgg.ovo_caverna.Mitico, 0, "negativo vira 0")
		eq(data.hatchPityByEgg.ovo_caverna.Epico, 0, "NaN vira 0")
		eq(data.hatchPityByEgg.ovo_falso, nil, "ovo desconhecido sai")
		eq(type(data.hatchPityByEgg.ovo_ruinas), "table", "não-tabela vira tabela vazia")
		local bad = { inventory = {}, hatchPityByEgg = 5 }
		ProfileData.sanitize(bad, config, 3, 0)
		eq(type(bad.hatchPityByEgg), "table", "não-tabela inteira")
	end)

	-- Item 5: garantido por tempo de caça ativa ---------------------------------
	local active = config.Hunting.wildRare.activeTime
	local LSEC = active.seconds.Lendario
	local MSEC = active.seconds.Mitico

	-- Derrota a cada `gap` s até sair um garantido; devolve (raridade, motivo, derrotas, segundos).
	local function huntUntil(
		data: any,
		gap: number,
		maxDefeats: number
	): (string?, string?, number, number)
		local t = T0
		for defeats = 1, maxDefeats do
			t += gap
			local due, reason = RareHunt.onDefeat(data, config, t)
			if due ~= nil then
				return due, reason, defeats, t - T0
			end
		end
		return nil, nil, maxDefeats, t - T0
	end

	test("r17 tempo ativo: jogador lento (40/h) recebe o Lendário pelo tempo", function()
		local data = { rareHunt = {} }
		local due, reason, defeats, seconds = huntUntil(data, 90, 200)
		eq(due, "Lendario", "Lendário primeiro")
		eq(reason, "tempo", "pelo tempo")
		assert(defeats < config.Hunting.wildRare.antiAzar.Lendario, "antes do contador de derrotas")
		-- A 1ª derrota só marca o relógio (soma 0).
		assert(seconds >= LSEC and seconds <= LSEC + 2 * 90, `na hora certa ({seconds} s)`)
		-- Zera junto com o contador.
		RareHunt.reset(data, "Lendario")
		eq(data.rareHunt.LendarioSec, 0, "segundos zerados")
		eq(data.rareHunt.Lendario, 0, "derrotas zeradas")
	end)

	test("r17 tempo ativo: jogador rápido (95/h) não ganha nada a mais", function()
		local data = { rareHunt = {} }
		local due, reason = huntUntil(data, 3600 / 95, 500)
		eq(due, "Lendario", "Lendário")
		eq(reason, "derrotas", "pelo contador de derrotas, como antes")
	end)

	test("r17 tempo ativo: AFK, pausas e macro lento não contam", function()
		-- AFK na estação: nada anda, nem a marca da derrota.
		local afk = { rareHunt = {}, afkFarm = { active = true } }
		for i = 1, 500 do
			eq(RareHunt.onDefeat(afk, config, T0 + i * 60), nil, "AFK não garante")
		end
		eq(afk.rareHunt.LendarioSec or 0, 0, "AFK sem tempo")
		-- 1 derrota a cada 6 min (acima de breakSeconds): o tempo não anda.
		local slow = { rareHunt = {} }
		huntUntil(slow, active.breakSeconds + 60, 60)
		eq(slow.rareHunt.LendarioSec, 0, "pausa longa soma 0")
		-- Macro: 1 derrota a cada 4 min soma no máximo creditCapSeconds cada.
		local macro = { rareHunt = {} }
		local due, reason, defeats = huntUntil(macro, 240, 200)
		eq(due, "Lendario", "acaba saindo")
		assert(
			defeats >= math.ceil(LSEC / active.creditCapSeconds),
			`precisa de >= {math.ceil(LSEC / active.creditCapSeconds)} derrotas reais ({defeats})`
		)
		assert(reason == "tempo" or reason == "derrotas", "motivo válido")
		-- Sair e voltar no dia seguinte: o 1º intervalo é pausa (0).
		local back = { rareHunt = { LendarioSec = LSEC - 10, Lendario = 40, lastDefeatAt = T0 } }
		eq(RareHunt.onDefeat(back, config, T0 + 86400), nil, "volta sem crédito")
		eq(back.rareHunt.LendarioSec, LSEC - 10, "nada somado")
	end)

	test("r17 tempo ativo: exige o mínimo de derrotas reais", function()
		-- Tempo cheio, mas poucas derrotas: não garante pelo tempo.
		local data = { rareHunt = { LendarioSec = LSEC, Lendario = 0, lastDefeatAt = T0 } }
		eq(RareHunt.onDefeat(data, config, T0 + 30), nil, "1 derrota não basta")
		data.rareHunt.Lendario = active.minDefeats.Lendario - 1
		eq(RareHunt.onDefeat(data, config, T0 + 60), "Lendario", "no mínimo de derrotas sai")
	end)

	test("r17 tempo ativo: o tempo creditado nunca passa do tempo real", function()
		local data = { rareHunt = {} }
		local t = T0
		local credited = 0
		local stream = RNG.makeStream(5)
		for _ = 1, 3000 do
			local gap = math.floor(stream() * 600)
			t += gap
			local before = RareHunt.state(data).MiticoSec
			RareHunt.onDefeat(data, config, t)
			local after = RareHunt.state(data).MiticoSec
			credited += math.max(0, after - before)
			if after >= MSEC then
				RareHunt.reset(data, "Mitico")
			end
			if RareHunt.state(data).LendarioSec >= LSEC then
				RareHunt.reset(data, "Lendario")
			end
		end
		assert(credited <= t - T0, "crédito <= tempo real")
	end)

	test("r17 tempo ativo: sair sem capturar devolve os segundos (BUG-07)", function()
		local data = { rareHunt = { Lendario = 30, LendarioSec = LSEC - 5, lastDefeatAt = T0 } }
		local due = RareHunt.onDefeat(data, config, T0 + 60)
		eq(due, "Lendario", "sai pelo tempo")
		local count, seconds = RareHunt.reset(data, "Lendario")
		eq(seconds, LSEC, "segundos de antes")
		RareHunt.restore(data, "Lendario", count, seconds)
		eq(data.rareHunt.LendarioSec, LSEC, "devolvidos")
		eq(data.rareHunt.Lendario, 31, "contador devolvido")
		eq(RareHunt.minutesLeft(data, config, "Lendario"), 0, "faltam 0 min")
	end)

	test("r17 tempo ativo: sanitize mantém os campos novos como números", function()
		local data = {
			inventory = {},
			rareHunt = { Lendario = 3, LendarioSec = "120", MiticoSec = 0 / 0, lastDefeatAt = -4 },
		}
		ProfileData.sanitize(data, config, 3, 0)
		eq(data.rareHunt.LendarioSec, 120, "texto vira número")
		eq(data.rareHunt.MiticoSec, 0, "NaN vira 0")
		eq(data.rareHunt.lastDefeatAt, 0, "negativo vira 0")
	end)

	-- Item 6: laboratório enchendo cedo ---------------------------------------
	test("r17 laboratório: vagas por nível e Armazém mais cedo e mais barato", function()
		local Storage = require("../src/shared/Storage")
		local LabUpgrades = require("../src/shared/LabUpgrades")
		eq(Storage.levelSlots(config, 20), 20, "nv 20: +20 (antes +10)")
		eq(Storage.levelSlots(config, 40), 40, "nv 40: teto +40 (antes só no nv 80)")
		eq(Storage.levelSlots(config, 100), 40, "teto")
		-- Armazém: 10º nível pede nv 39 (antes 48) e custa 120 mil (antes ~300 mil).
		local data = { labUpgrades = { armazem = 9 }, coins = 1e9 }
		local cost = LabUpgrades.cost(config, "armazem", 9)
		assert(cost ~= nil and cost <= 120000, `custo do 10º nível {cost}`)
		eq(LabUpgrades.deny(data, config, "armazem", 38) ~= nil, true, "nv 38 ainda não")
		eq(LabUpgrades.deny(data, config, "armazem", 39), nil, "nv 39 libera o 10º")
		-- Capacidade no nv 40 com o Armazém no máximo: 25 + 40 + 50 = 115 (igual ao teto antigo).
		eq(25 + Storage.levelSlots(config, 40) + 10 * 5, 115, "teto final igual")
	end)
end
