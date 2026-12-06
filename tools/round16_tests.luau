-- Rodada 16: rankings novos (semanais, nível, capturas, raros, slime mais
-- poderoso) e prêmio cosmético semanal. Regras em src/shared/Rankings.luau.

local Rankings = require("../src/shared/Rankings")
local ProfileData = require("../src/shared/ProfileData")
local Migrations = require("../src/shared/Migrations")
local Passes = require("../src/shared/Passes")
local BagRules = require("../src/shared/BagRules")
local PlayerLevel = require("../src/shared/PlayerLevel")
local Locale = require("../src/shared/Locale")
local ValidateConfig = require("../src/shared/ValidateConfig")
local MemoryOrderedStore = require("../src/server/Services/MemoryOrderedStore")

local DAY = 86400
-- Segunda-feira 2026-12-07 00:00:00 UTC.
local MONDAY = 1796601600

local function slime(uid: string, slimeId: string, extra: any?): any
	local result = {
		uid = uid,
		slimeId = slimeId,
		mutations = {},
		obtainedAt = 1,
		inFlask = true,
		stars = 0,
		auraId = "",
	}
	for key, value in extra or {} do
		result[key] = value
	end
	return result
end

local function firstOf(config: any, rarityId: string): string
	for _, definition in config.Slimes do
		if definition.rarityId == rarityId then
			return definition.id
		end
	end
	error(`sem slime {rarityId}`)
end

return function(test, eq, _close, config)
	local LENDARIO = firstOf(config, "Lendario")
	local MITICO = firstOf(config, "Mitico")
	local COMUM = "slime_normal_01"

	test("r16 semana: segunda 00:00 UTC, chave ISO e contagem regressiva", function()
		local date = os.date("!*t", MONDAY) :: any
		eq(date.wday, 2, "MONDAY é segunda")
		eq(date.hour, 0, "meia-noite")
		local week = Rankings.weekIndex(MONDAY)
		eq(Rankings.weekStart(week), MONDAY, "semana começa na segunda")
		eq(Rankings.weekIndex(MONDAY - 1), week - 1, "domingo 23:59:59 é a semana anterior")
		eq(Rankings.weekIndex(MONDAY + 7 * DAY - 1), week, "até domingo seguinte")
		eq(Rankings.secondsToReset(MONDAY - 1), 1, "1 s para virar")
		eq(Rankings.secondsToReset(MONDAY), 7 * DAY, "acabou de virar")
		eq(Rankings.weekKey(week), "202650", "07/12/2026 = semana ISO 50")
		-- Viradas de ano ISO.
		eq(Rankings.weekKey(Rankings.weekIndex(1767225600)), "202601", "01/01/2026 (quinta)")
		eq(Rankings.weekKey(Rankings.weekIndex(1798761600)), "202653", "01/01/2027 = 2026-W53")
		eq(Rankings.weekKey(Rankings.weekIndex(1735516800)), "202501", "30/12/2024 = 2025-W01")
		eq(Rankings.formatCountdown(2 * DAY + 5 * 3600 + 59), "2d 05h", "dias")
		eq(Rankings.formatCountdown(5 * 3600 + 7 * 60), "5h 07m", "horas")
		eq(Rankings.formatCountdown(12 * 60 + 30), "12m", "minutos")
		eq(Rankings.formatCountdown(-3), "0s", "negativo")
		local board = config.Leaderboards.weekly[1]
		eq(
			Rankings.weeklyStoreName(board, week),
			`{board.storePrefix}_W202650`,
			"nome do store da semana"
		)
		eq(
			Rankings.weeklyStoreName(board, week) ~= Rankings.weeklyStoreName(board, week + 1),
			true,
			"semana nova = store nova (nada para apagar)"
		)
	end)

	test("r16 virada de semana zera os contadores e devolve a semana fechada", function()
		local data: any = {}
		eq(Rankings.addWeekly(data, MONDAY + DAY, "captures", 3), nil, "mesma semana")
		Rankings.addWeekly(data, MONDAY + DAY, "xp", 250)
		Rankings.addWeekly(data, MONDAY + 2 * DAY, "rares", 1)
		eq(data.weekly.captures, 3, "capturas")
		eq(data.weekly.xp, 250, "xp")
		eq(Rankings.valueOf("capturas_semana", data, config, MONDAY + 3 * DAY), 3, "valor")
		-- Domingo seguinte 23:59: ainda conta.
		eq(Rankings.valueOf("xp_semana", data, config, MONDAY + 7 * DAY - 1), 250, "domingo")
		-- Segunda 00:00: o valor da semana nova é 0 mesmo sem nenhuma ação.
		eq(Rankings.valueOf("xp_semana", data, config, MONDAY + 7 * DAY), 0, "segunda zera")
		local closed = Rankings.addWeekly(data, MONDAY + 7 * DAY + 5, "captures", 1)
		eq(closed ~= nil, true, "devolveu a semana fechada")
		eq(closed.week, Rankings.weekIndex(MONDAY), "semana fechada certa")
		eq(closed.captures, 3, "valor final da semana fechada")
		eq(closed.rares, 1, "raros da semana fechada")
		eq(data.weekly.week, Rankings.weekIndex(MONDAY) + 1, "semana nova")
		eq(data.weekly.captures, 1, "recomeça do zero")
		eq(data.weekly.xp, 0, "xp zerou")
		eq(Rankings.rollWeek(data, MONDAY + 7 * DAY + 60), nil, "virar de novo não faz nada")
		-- Pular semanas inteiras (jogador offline por um mês).
		local later = Rankings.rollWeek(data, MONDAY + 30 * DAY)
		eq(later ~= nil and later.captures == 1, true, "fecha a última semana jogada")
		eq(data.weekly.week, Rankings.weekIndex(MONDAY + 30 * DAY), "vai direto para a atual")
	end)

	test("r16 valor de cada ranking a partir do perfil", function()
		local now = MONDAY + DAY
		local data: any = {
			xp = PlayerLevel.totalFor(config, 12),
			dex = { [COMUM] = true, [LENDARIO] = true, fake = false },
			inventory = {
				slime("a", COMUM, { stars = 2 }),
				slime("b", LENDARIO, { stars = 1, nickname = "Fofo" }),
			},
			depot = { slime("c", COMUM, { stars = 4 }) },
			lifetime = { captures = 40, auraCaptures = 5, rareCaptures = 2 },
		}
		Rankings.addWeekly(data, now, "captures", 7)
		Rankings.addWeekly(data, now, "xp", 900)
		Rankings.addWeekly(data, now, "rares", 2)
		eq(Rankings.valueOf("colecao", data, config, now), 2, "coleção")
		eq(Rankings.valueOf("estrelas", data, config, now), 3, "estrelas (só a bolsa)")
		eq(Rankings.valueOf("auras", data, config, now), 5, "auras")
		eq(Rankings.valueOf("nivel", data, config, now), 12, "nível")
		eq(Rankings.valueOf("capturas", data, config, now), 40, "capturas")
		eq(Rankings.valueOf("raros", data, config, now), 2, "raros")
		eq(Rankings.valueOf("capturas_semana", data, config, now), 7, "capturas da semana")
		eq(Rankings.valueOf("xp_semana", data, config, now), 900, "xp da semana")
		eq(Rankings.valueOf("raros_semana", data, config, now), 2, "raros da semana")
		local best = Rankings.bestSlime(data, config)
		eq(best.uid, "b", "o Lendário é o melhor")
		eq(best.nickname, "Fofo", "apelido (já filtrado) vai junto")
		eq(best.slimeId, LENDARIO, "espécie")
		eq(
			Rankings.valueOf("poder", data, config, now),
			BagRules.powerOf(config, data.inventory[2]),
			"poder = o mesmo Poder da Bolsa"
		)
		eq(Rankings.valueOf("nao_existe", data, config, now), 0, "ranking desconhecido = 0")
		for _, board in config.Leaderboards.boards do
			eq(
				string.find(board.id, "moeda") == nil and string.find(board.id, "robux") == nil,
				true,
				"sem ranking de moedas/Robux"
			)
		end
	end)

	test("r16 poder: atributos da luta, Depósito conta e aura não muda nada", function()
		local data: any = { inventory = { slime("a", COMUM) }, depot = {} }
		local base = Rankings.valueOf("poder", data, config)
		data.inventory[1].auraId = next(config.aurasById) or ""
		eq(Rankings.valueOf("poder", data, config), base, "aura não entra")
		data.inventory[1].stars = 3
		eq(Rankings.valueOf("poder", data, config) > base, true, "estrela (usada na luta) sobe")
		data.depot = { slime("d", MITICO) }
		eq(Rankings.bestSlime(data, config).uid, "d", "melhor slime pode estar no Depósito")
		eq(Rankings.bestSlime({ inventory = {}, depot = {} }, config), nil, "sem slime")
		eq(
			Rankings.bestSlime({ inventory = { slime("x", "id_que_saiu") } }, config),
			nil,
			"id fora da config é ignorado"
		)
	end)

	test("r16 sanidade: valores absurdos nunca vão para o store", function()
		eq(Rankings.sane(0 / 0), 0, "NaN")
		eq(Rankings.sane(math.huge), 0, "infinito")
		eq(Rankings.sane(-5), 0, "negativo")
		eq(Rankings.sane("12"), 12, "texto numérico")
		eq(Rankings.sane("abc"), 0, "texto")
		eq(Rankings.sane(7.9), 7, "inteiro")
		eq(Rankings.sane(500, 100), 100, "teto")
		local data: any = { lifetime = { captures = 1e15 } }
		local board = Rankings.boardById(config, "capturas")
		eq(Rankings.valueOf("capturas", data, config), board.maxValue, "capturas no teto")
		local weekly: any = {}
		Rankings.addWeekly(weekly, MONDAY, "xp", 1e12)
		eq(weekly.weekly.xp <= 1000000, true, "um evento só soma até o limite")
		Rankings.addWeekly(weekly, MONDAY, "xp", 0 / 0)
		Rankings.addWeekly(weekly, MONDAY, "xp", -50)
		eq(weekly.weekly.xp <= 1000000, true, "NaN/negativo não somam")
		Rankings.addWeekly(weekly, MONDAY, "moedas", 10)
		eq(weekly.weekly.moedas, nil, "contador desconhecido ignorado")
		eq(
			Rankings.valueOf("xp_semana", weekly, config, MONDAY)
				<= Rankings.boardById(config, "xp_semana").maxValue,
			true,
			"semanal respeita maxValue"
		)
	end)

	test("r16 captura de Lendário/Mítico conta no global e no semanal de raros", function()
		local data: any = {}
		Rankings.onCapture(data, config, MONDAY, "Comum")
		Rankings.onCapture(data, config, MONDAY, "Lendario")
		Rankings.onCapture(data, config, MONDAY, "Mitico")
		Rankings.onCapture(data, config, MONDAY, "Epico")
		eq(data.weekly.captures, 4, "toda captura conta")
		eq(data.weekly.rares, 2, "Lendário + Mítico")
		eq(data.lifetime.rareCaptures, 2, "raros da vida inteira")
		eq(Rankings.isRare(config, "Epico"), false, "Épico não é raro aqui")
		eq(Rankings.isRare(config, nil), false, "sem raridade")
	end)

	test("r16 empates: posição de competição e pódio dividido", function()
		local rows = {
			{ u = 1, v = 10 },
			{ u = 2, v = 10 },
			{ u = 3, v = 8 },
			{ u = 4, v = 7 },
		}
		local positions = Rankings.positions(rows)
		eq(table.concat(positions, ","), "1,1,3,4", "1, 1, 3, 4")
		local winners = Rankings.winners({ capturas_semana = rows }, config)
		eq(winners[1][1].p, 1, "empate no 1º: os dois são 1º")
		eq(winners[2][1].p, 1, "empate no 1º: os dois são 1º (2)")
		eq(winners[3][1].p, 3, "o próximo é 3º")
		eq(winners[4], nil, "4º não ganha")
		-- Empate no 3º lugar: todos os empatados ganham.
		local tie = Rankings.winners({
			xp_semana = {
				{ u = 1, v = 50 },
				{ u = 2, v = 40 },
				{ u = 3, v = 30 },
				{ u = 4, v = 30 },
				{ u = 5, v = 20 },
			},
		}, config)
		eq(tie[3][1].p == 3 and tie[4][1].p == 3, true, "empate no 3º: os dois ganham")
		eq(tie[5], nil, "5º fica de fora")
		-- Zero não é pódio; id repetido conta uma vez.
		local zero = Rankings.winners({
			raros_semana = { { u = 9, v = 0 }, { u = 8, v = 1 }, { u = 8, v = 1 } },
		}, config)
		eq(zero[9], nil, "0 raros não ganha")
		eq(#zero[8], 1, "repetido conta uma vez")
		-- Ordem de exibição estável no empate.
		local display =
			{ { n = "Bia", v = 5, u = 2 }, { n = "Ana", v = 5, u = 1 }, { n = "Caio", v = 9 } }
		Rankings.sortRows(display)
		eq(
			display[1].n .. display[2].n .. display[3].n,
			"CaioAnaBia",
			"maior primeiro, empate pelo nome"
		)
	end)

	test("r16 prêmio semanal concedido uma vez só (idempotente)", function()
		local week = Rankings.weekIndex(MONDAY)
		local winners = Rankings.winners({
			capturas_semana = { { u = 7, v = 99 } },
			raros_semana = { { u = 6, v = 5 }, { u = 7, v = 3 } },
		}, config)
		local data: any = {}
		eq(Rankings.grantPrize(data, config, week, winners[7]), true, "1ª entrega")
		eq(data.weeklyPrize.podiums, 2, "dois pódios")
		eq(data.weeklyPrize.awards[1].b, "capturas_semana", "melhor posição primeiro")
		eq(Rankings.grantPrize(data, config, week, winners[7]), false, "2ª entrega não dá nada")
		eq(
			Rankings.grantPrize(data, config, week - 1, winners[7]),
			false,
			"semana antiga também não"
		)
		eq(data.weeklyPrize.podiums, 2, "não somou de novo")
		-- Vale só na semana seguinte à premiada.
		eq(#Rankings.activePrize(data, config, MONDAY + DAY), 0, "na própria semana não")
		eq(#Rankings.activePrize(data, config, MONDAY + 8 * DAY), 2, "na semana seguinte sim")
		eq(#Rankings.activePrize(data, config, MONDAY + 15 * DAY), 0, "depois some")
		-- Sem pódio: marca como conferida e não ganha nada.
		local other: any = {}
		eq(Rankings.grantPrize(other, config, week, winners[999]), false, "sem pódio")
		eq(other.weeklyPrize.checkedWeek, week, "conferida mesmo assim")
		eq(#Rankings.activePrize(other, config, MONDAY + 8 * DAY), 0, "nada ativo")
		-- Prêmio antigo não volta quando a semana seguinte não tem pódio.
		Rankings.grantPrize(data, config, week + 1, nil)
		eq(#Rankings.activePrize(data, config, MONDAY + 15 * DAY), 0, "sem prêmio novo")
		-- Atributo do nameplate.
		local text = Rankings.encodeAwards(data.weeklyPrize.awards)
		eq(text, "capturas_semana:1,raros_semana:2", "texto do atributo")
		local decoded = Rankings.decodeAwards(text)
		eq(#decoded == 2 and decoded[2].p == 2, true, "lê de volta")
		eq(#Rankings.decodeAwards(string.rep("x", 500)), 0, "texto gigante ignorado")
		eq(#Rankings.decodeAwards(nil), 0, "nil")
	end)

	test("r16 offline no reset: o prêmio sai do store da semana fechada", function()
		MemoryOrderedStore.reset()
		local week = Rankings.weekIndex(MONDAY)
		local function storeOf(boardId: string, index: number): any
			local board = Rankings.boardById(config, boardId)
			return MemoryOrderedStore.get(Rankings.weeklyStoreName(board, index))
		end
		-- Três jogadores gravam e SAEM antes do reset (última escrita no sair).
		local profiles: any = { [101] = {}, [102] = {}, [103] = {}, [104] = {} }
		local counts = { [101] = 12, [102] = 30, [103] = 12, [104] = 2 }
		for userId, data in profiles do
			for _ = 1, counts[userId] do
				Rankings.onCapture(data, config, MONDAY + DAY, "Comum")
			end
			storeOf("capturas_semana", week):SetAsync(
				tostring(userId),
				Rankings.valueOf("capturas_semana", data, config, MONDAY + DAY)
			)
		end
		-- Uma semana depois, alguém escreve na semana nova (store separado).
		storeOf("capturas_semana", week + 1):SetAsync("104", 500)
		-- Ao entrar (na semana seguinte), o servidor lê o top da semana fechada.
		local page = storeOf("capturas_semana", week):GetSortedAsync(false, 25):GetCurrentPage()
		local rows = {}
		for _, item in page do
			table.insert(rows, { u = tonumber(item.key), v = item.value })
		end
		local winners = Rankings.winners({ capturas_semana = rows }, config)
		local now = MONDAY + 7 * DAY + 3600
		for userId, data in profiles do
			Rankings.rollWeek(data, now)
			Rankings.grantPrize(data, config, week, winners[userId])
		end
		eq(Rankings.activePrize(profiles[102], config, now)[1].p, 1, "30 capturas = 1º")
		eq(Rankings.activePrize(profiles[101], config, now)[1].p, 2, "empate no 2º")
		eq(Rankings.activePrize(profiles[103], config, now)[1].p, 2, "empate no 2º (2)")
		eq(#Rankings.activePrize(profiles[104], config, now), 0, "4º não ganha")
		eq(profiles[104].weekly.captures, 0, "contador da semana nova zerado")
		MemoryOrderedStore.reset()
	end)

	test("r16 jogador sem dados (perfil vazio ou estragado) não quebra", function()
		for _, data in { {}, { inventory = "x", lifetime = 5, weekly = "?", weeklyPrize = 3 } } do
			for _, list in { config.Leaderboards.boards, config.Leaderboards.weekly } do
				for _, board in list do
					local value = Rankings.valueOf(board.id, data, config, MONDAY)
					eq(type(value) == "number" and value >= 0, true, `valor de {board.id}`)
				end
			end
			eq(#Rankings.activePrize(data, config, MONDAY), 0, "sem prêmio")
		end
		eq(Rankings.valueOf("nivel", {}, config), 1, "nível mínimo 1")
		local store = MemoryOrderedStore.new()
		eq(#store:GetSortedAsync(false, 10):GetCurrentPage(), 0, "store vazio")
		eq(Rankings.winners({}, config)[1], nil, "semana sem ninguém")
	end)

	test("r16 migração v6: contadores semanais, prêmio e raros estimados", function()
		eq(Migrations.CURRENT >= 6, true, "versão 6")
		local now = MONDAY + 2 * DAY
		local old: any = {
			dataVersion = 5,
			inventory = {
				slime("a", LENDARIO),
				slime("b", MITICO, { paid = true }),
				slime("c", COMUM),
			},
			depot = { slime("d", MITICO) },
			lifetime = { captures = 80 },
		}
		local notes = Migrations.run(old, config, now)
		eq(#notes, Migrations.CURRENT - 5, "passos v6 em diante")
		eq(notes[1], "v6: rankings semanais", "primeiro é o v6")
		eq(old.dataVersion, Migrations.CURRENT, "versão salva")
		eq(old.weekly.week, Rankings.weekIndex(now), "semana atual")
		eq(old.weekly.captures, 0, "semanal começa em 0")
		eq(old.weeklyPrize.checkedWeek, 0, "nada conferido")
		eq(old.lifetime.rareCaptures, 2, "raros estimados (o comprado não conta)")
		eq(old.lifetime.captures, 80, "capturas mantidas")
		-- Rodar de novo não muda nada.
		old.weekly.captures = 9
		eq(#Migrations.run(old, config, now), 0, "idempotente")
		eq(old.weekly.captures, 9, "não zerou de novo")
		-- Quem já tem o contador não é estimado de novo.
		local has: any = { dataVersion = 5, lifetime = { rareCaptures = 11 } }
		Migrations.run(has, config, now)
		eq(has.lifetime.rareCaptures, 11, "mantém o contador real")
		-- Save v1 (sem nada) passa por tudo.
		local ancient: any = {}
		Migrations.run(ancient, config, now)
		ProfileData.sanitize(ancient, config, Passes.teamSize(ancient, config), now)
		eq(ancient.weekly.week, Rankings.weekIndex(now), "v1 chega com semanal")
		eq(ancient.lifetime.rareCaptures, 0, "v1 sem raros")
	end)

	test("r16 sanitize conserta semanal e prêmio estragados", function()
		local now = MONDAY + DAY
		local data: any = {
			dataVersion = Migrations.CURRENT,
			weekly = { week = Rankings.weekIndex(now) + 40, captures = 999 },
			weeklyPrize = {
				checkedWeek = "x",
				validWeek = 0 / 0,
				awards = {
					{ b = "colecao", p = 1 },
					{ b = "xp_semana", p = 9 },
					{ b = "raros_semana", p = 2 },
					"?",
				},
				podiums = -3,
			},
			lifetime = { captures = 0 / 0, rareCaptures = "4" },
		}
		ProfileData.sanitize(data, config, Passes.teamSize(data, config), now)
		eq(data.weekly.week, Rankings.weekIndex(now), "semana do futuro volta para a atual")
		eq(data.weekly.captures, 0, "e zera")
		eq(data.weeklyPrize.checkedWeek, 0, "checkedWeek inválido = 0")
		eq(#data.weeklyPrize.awards, 1, "só prêmio semanal válido fica")
		eq(data.weeklyPrize.awards[1].b, "raros_semana", "o válido")
		eq(data.weeklyPrize.podiums, 0, "pódios negativos = 0")
		eq(data.lifetime.captures, 0, "NaN = 0")
		eq(data.lifetime.rareCaptures, 4, "texto numérico")
		local again = table.clone(data.weekly)
		ProfileData.sanitize(data, config, Passes.teamSize(data, config), now)
		eq(data.weekly.captures, again.captures, "segunda passada igual")
	end)

	test("r16 config: semanais, prêmio só cosmético e textos pt/EN", function()
		local problems = {}
		ValidateConfig.round16(config, problems)
		eq(#problems, 0, table.concat(problems, "; "))
		local rules = config.Leaderboards
		eq(#rules.weekly, 3, "3 semanais")
		local keys = Locale.keys()
		for _, list in { rules.boards, rules.weekly } do
			for _, board in list do
				for _, prefix in { "ranking.board.", "ranking.unit." } do
					local entry = keys[prefix .. board.id]
					assert(entry ~= nil, `falta {prefix}{board.id}`)
					assert(entry.pt ~= "" and entry.en ~= "", `vazio {prefix}{board.id}`)
				end
			end
		end
		for _, board in rules.weekly do
			assert(keys[`ranking.prize.{board.id}`] ~= nil, `falta título en de {board.id}`)
			assert(
				type(rules.weeklyPrize.titles[board.id]) == "string",
				`falta título de {board.id}`
			)
		end
		for _, key in
			{ "ranking.tab.weekly", "ranking.tab.global", "ranking.resetIn", "ranking.weeklyHint" }
		do
			assert(keys[key] ~= nil, `falta {key}`)
		end
		-- Regra de ouro: nenhum título de ranking aparece em loja/catálogo.
		local fs = require("@lune/fs")
		for _, path in
			{
				"src/shared/Config/Shop.luau",
				"src/shared/Config/Cosmetics.luau",
				"src/shared/Config/CosmeticCatalog.luau",
				"src/shared/Config/DevProducts.luau",
				"src/shared/Config/Monetization.luau",
			}
		do
			local source = fs.readFile(path)
			for _, title in rules.weeklyPrize.titles do
				assert(string.find(source, title, 1, true) == nil, `{title} à venda em {path}`)
			end
		end
	end)
end
