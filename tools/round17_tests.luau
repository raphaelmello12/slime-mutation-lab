-- Rodada 17: pity de choca por ovo, anti-azar por tempo de caça ativa,
-- expansões do laboratório e o que mais a rodada pedir.

local HatchRoll = require("../src/shared/HatchRoll")
local ProfileData = require("../src/shared/ProfileData")
local Migrations = require("../src/shared/Migrations")
local RNG = require("../src/shared/RNG")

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
end
