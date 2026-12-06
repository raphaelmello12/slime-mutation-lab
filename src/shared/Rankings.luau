--!strict

-- Rodada 16: regras puras dos rankings (roda no Lune). O LeaderboardService só
-- faz a parte de DataStore/placar; tudo que decide valor, semana, empate e
-- prêmio fica aqui e é testado em tools/round16_tests.luau.
--
-- Perfil:
--   data.weekly      = { week = índice da semana, captures, xp, rares }
--                      (contadores da semana `week`; zera ao virar a semana)
--   data.weeklyPrize = { checkedWeek, validWeek, awards = { { b = id, p = 1..3 } },
--                        podiums = total de pódios da vida }
--   data.lifetime.rareCaptures = Lendários+Míticos capturados (vida inteira)
--
-- Semana: começa na segunda 00:00 UTC. Índice 0 = semana de 1970-01-05.
--
-- PODER (ranking "Slime Mais Poderoso") = o mesmo "Poder" da Bolsa:
--   piso( Σ atributo efetivo × peso ), pesos em Config/Combat.weights
--   (HP 0,5 · ATK 1 · DEF 0,75 · Poder Elem. 1 · Resist. Elem. 0,75 · VEL 1).
--   Atributo efetivo = o que a luta usa (Battle.makeUnit → Power.effectiveStats):
--   base da espécie × raridade × melhor mutação × estrelas (HP/ATK/P.Elem) × IV.
--   Aura não entra (é visual). Vale o melhor slime do Laboratório ou do Depósito.

local function loadSibling(name: string): any
	local ok, className = pcall(function()
		return script.ClassName
	end)
	if ok and className == "ModuleScript" then
		return require(script.Parent[name])
	end
	return (require :: any)("./" .. name)
end

local Dex = loadSibling("Dex")
local Power = loadSibling("Power")
local Potential = loadSibling("Potential")
local PlayerLevel = loadSibling("PlayerLevel")

local Rankings = {}

Rankings.WEEK_SECONDS = 7 * 86400
-- 1970-01-05 00:00:00 UTC foi uma segunda-feira.
Rankings.EPOCH_MONDAY = 4 * 86400

Rankings.COUNTERS = { "captures", "xp", "rares" }

-- Maior quantidade aceita num único evento (defesa contra valor absurdo).
local MAX_PER_EVENT = 1000000

local function finite(value: any): number
	local number = tonumber(value)
	if number == nil or number ~= number or number == math.huge or number == -math.huge then
		return 0
	end
	return number
end

-- Inteiro em [0, max]. NaN, texto, negativo e infinito viram 0 (infinito
-- positivo vira 0 também: um contador infinito é perfil estragado).
function Rankings.sane(value: any, max: number?): number
	local number = math.floor(math.max(0, finite(value)))
	if type(max) == "number" and number > max then
		return math.floor(max)
	end
	return number
end

-- Semana ---------------------------------------------------------------------

function Rankings.weekIndex(now: number): number
	return math.floor((finite(now) - Rankings.EPOCH_MONDAY) / Rankings.WEEK_SECONDS)
end

function Rankings.weekStart(index: number): number
	return Rankings.EPOCH_MONDAY + index * Rankings.WEEK_SECONDS
end

-- Segundos até a próxima segunda 00:00 UTC.
function Rankings.secondsToReset(now: number): number
	return Rankings.weekStart(Rankings.weekIndex(now) + 1) - math.floor(finite(now))
end

-- "2d 05h", "5h 07m", "12m", "45s": contagem regressiva curta (placar e painel).
function Rankings.formatCountdown(seconds: number): string
	local total = math.max(0, math.floor(finite(seconds)))
	local days = total // 86400
	local hours = (total % 86400) // 3600
	local minutes = (total % 3600) // 60
	if days > 0 then
		return string.format("%dd %02dh", days, hours)
	elseif hours > 0 then
		return string.format("%dh %02dm", hours, minutes)
	elseif minutes > 0 then
		return string.format("%dm", minutes)
	end
	return string.format("%ds", total)
end

-- "202649": ano e semana ISO 8601 (a semana pertence ao ano da sua quinta-feira).
function Rankings.weekKey(index: number): string
	local thursday = Rankings.weekStart(index) + 3 * 86400
	local date = os.date("!*t", thursday) :: any
	local week = math.floor((date.yday - 1) / 7) + 1
	return string.format("%04d%02d", date.year, week)
end

function Rankings.weeklyStoreName(board: any, index: number): string
	return `{board.storePrefix}_W{Rankings.weekKey(index)}`
end

-- Contadores semanais ----------------------------------------------------------

local function emptyWeek(index: number): any
	return { week = index, captures = 0, xp = 0, rares = 0 }
end

-- Conserta `data.weekly` (migração/sanitize). Não vira a semana.
function Rankings.cleanWeekly(data: any, now: number)
	local weekly = data.weekly
	if type(weekly) ~= "table" or tonumber(weekly.week) == nil then
		data.weekly = emptyWeek(Rankings.weekIndex(now))
		return
	end
	local week = math.floor(finite(weekly.week))
	-- Semana do futuro (relógio adiantado de outro servidor) não pode travar o
	-- contador: volta para a semana atual zerada.
	if week > Rankings.weekIndex(now) then
		data.weekly = emptyWeek(Rankings.weekIndex(now))
		return
	end
	local clean = emptyWeek(week)
	for _, key in Rankings.COUNTERS do
		clean[key] = Rankings.sane(weekly[key])
	end
	data.weekly = clean
end

-- Vira a semana se preciso. Devolve a cópia dos contadores da semana que fechou
-- (para a última escrita no store dela) ou nil se continua a mesma semana.
function Rankings.rollWeek(data: any, now: number): any?
	Rankings.cleanWeekly(data, now)
	local current = Rankings.weekIndex(now)
	if data.weekly.week == current then
		return nil
	end
	local closed = table.clone(data.weekly)
	data.weekly = emptyWeek(current)
	return closed
end

-- Soma num contador semanal (captures/xp/rares). Devolve a semana fechada se a
-- soma virou a semana (ver rollWeek).
function Rankings.addWeekly(data: any, now: number, counter: string, amount: any): any?
	local closed = Rankings.rollWeek(data, now)
	if table.find(Rankings.COUNTERS, counter) == nil then
		return closed
	end
	local gain = Rankings.sane(amount, MAX_PER_EVENT)
	data.weekly[counter] = Rankings.sane(data.weekly[counter] + gain, 2 ^ 31 - 1)
	return closed
end

function Rankings.isRare(config: any, rarityId: any): boolean
	local list = (config.Leaderboards or {}).rareRarities or { "Lendario", "Mitico" }
	return type(rarityId) == "string" and table.find(list, rarityId) ~= nil
end

-- Contadores de uma captura: lifetime.rareCaptures e os 3 semanais.
-- (lifetime.captures continua no RewardService, como desde a rodada 6.)
function Rankings.onCapture(data: any, config: any, now: number, rarityId: any): any?
	local rare = Rankings.isRare(config, rarityId)
	if rare then
		if type(data.lifetime) ~= "table" then
			data.lifetime = {}
		end
		data.lifetime.rareCaptures = Rankings.sane(data.lifetime.rareCaptures) + 1
	end
	local closed = Rankings.addWeekly(data, now, "captures", 1)
	if rare then
		Rankings.addWeekly(data, now, "rares", 1)
	end
	return closed
end

-- Valores ----------------------------------------------------------------------

-- Melhor slime (Laboratório + Depósito) pelo Poder. nil = sem slime.
function Rankings.bestSlime(data: any, config: any): any?
	local best = nil
	for _, list in { data.inventory, data.depot } do
		if type(list) == "table" then
			for _, slime in list do
				local definition = if type(slime) == "table"
					then config.slimesById[slime.slimeId or ""]
					else nil
				if definition ~= nil then
					local power = Power.of(
						definition.baseStats,
						0,
						definition.rarityId,
						if type(slime.mutations) == "table" then slime.mutations else {},
						config,
						if type(slime.stars) == "number" then slime.stars else 0,
						Potential.of(slime)
					)
					if best == nil or power > best.power then
						best = {
							power = power,
							uid = slime.uid,
							slimeId = slime.slimeId,
							-- Só a versão já filtrada fica no perfil (NicknameService).
							nickname = if type(slime.nickname) == "string"
									and slime.nickname ~= ""
								then slime.nickname
								else nil,
						}
					end
				end
			end
		end
	end
	return best
end

local function boardById(config: any, boardId: string): any?
	local rules = config.Leaderboards or {}
	for _, list in { rules.boards or {}, rules.weekly or {} } do
		for _, board in list do
			if board.id == boardId then
				return board
			end
		end
	end
	return nil
end

Rankings.boardById = boardById

-- Valor bruto de um ranking a partir do perfil (antes da sanidade).
local function rawValue(boardId: string, data: any, config: any, now: number): number
	local stats = if type(data.lifetime) == "table" then data.lifetime else {}
	if boardId == "colecao" then
		return Dex.count(data)
	elseif boardId == "estrelas" then
		local total = 0
		for _, slime in (if type(data.inventory) == "table" then data.inventory else {}) do
			total += if type(slime) == "table" then finite(slime.stars) else 0
		end
		return total
	elseif boardId == "auras" then
		return finite(stats.auraCaptures)
	elseif boardId == "nivel" then
		return if config.PlayerLevel ~= nil then PlayerLevel.of(data, config) else 1
	elseif boardId == "capturas" then
		return finite(stats.captures)
	elseif boardId == "raros" then
		return finite(stats.rareCaptures)
	elseif boardId == "poder" then
		local best = Rankings.bestSlime(data, config)
		return if best ~= nil then best.power else 0
	end
	local board = boardById(config, boardId)
	if board ~= nil and type(board.counter) == "string" then
		local weekly = data.weekly
		-- Contador de outra semana (o jogador não fez nada desde a virada) = 0.
		if type(weekly) ~= "table" or weekly.week ~= Rankings.weekIndex(now) then
			return 0
		end
		return finite(weekly[board.counter])
	end
	return 0
end

-- Valor final (inteiro, com sanidade) que vai para o store.
function Rankings.valueOf(boardId: string, data: any, config: any, now: number?): number
	local board = boardById(config, boardId)
	local max = if board ~= nil then board.maxValue else nil
	return Rankings.sane(rawValue(boardId, data, config, now or 0), max)
end

-- Posições e empates ------------------------------------------------------------

-- Posição "de competição" (1, 1, 3): 1 + quantos têm valor MAIOR. A lista não
-- precisa estar ordenada. Linha = { v = valor }.
function Rankings.positions(rows: { any }): { number }
	local result = {}
	for index, row in rows do
		local value = finite(row.v)
		local above = 0
		for _, other in rows do
			if finite(other.v) > value then
				above += 1
			end
		end
		result[index] = above + 1
	end
	return result
end

-- Ordena (maior valor primeiro; empate pelo nome e depois pelo id) para o
-- ranking local do Studio e para a exibição ser estável.
function Rankings.sortRows(rows: { any })
	table.sort(rows, function(a, b)
		local av, bv = finite(a.v), finite(b.v)
		if av ~= bv then
			return av > bv
		end
		local an, bn = tostring(a.n or ""), tostring(b.n or "")
		if an ~= bn then
			return an < bn
		end
		return finite(a.u) < finite(b.u)
	end)
end

-- Prêmio semanal ------------------------------------------------------------------

-- Vencedores de uma semana fechada. `rowsByBoard[boardId]` = { { u = userId, v } }
-- (o top lido do store daquela semana). Devolve userId → { { b, p } } com a
-- melhor posição primeiro. Empate divide a posição (dois 1º lugares = os dois
-- ganham o 1º; o próximo é 3º). Valor abaixo de `minValue` nunca ganha.
function Rankings.winners(rowsByBoard: { [string]: { any } }, config: any): { [number]: { any } }
	local prize = (config.Leaderboards or {}).weeklyPrize or {}
	local places = prize.places or 3
	local minValue = prize.minValue or 1
	local result: { [number]: { any } } = {}
	for _, board in (config.Leaderboards or {}).weekly or {} do
		local rows = rowsByBoard[board.id]
		if type(rows) == "table" then
			local positions = Rankings.positions(rows)
			local seen: { [number]: boolean } = {}
			for index, row in rows do
				local userId = tonumber(row.u)
				local place = positions[index]
				if
					userId ~= nil
					and not seen[userId]
					and place <= places
					and finite(row.v) >= minValue
				then
					seen[userId] = true
					local list = result[userId] or {}
					table.insert(list, { b = board.id, p = place })
					result[userId] = list
				end
			end
		end
	end
	for _, list in result do
		table.sort(list, function(a, b)
			if a.p ~= b.p then
				return a.p < b.p
			end
			return a.b < b.b
		end)
	end
	return result
end

local function cleanAwards(list: any, config: any): { any }
	local clean = {}
	if type(list) ~= "table" then
		return clean
	end
	local places = ((config.Leaderboards or {}).weeklyPrize or {}).places or 3
	for _, award in list do
		if type(award) == "table" and type(award.b) == "string" then
			local board = boardById(config, award.b)
			local place = tonumber(award.p)
			if
				board ~= nil
				and type(board.counter) == "string"
				and place ~= nil
				and place >= 1
				and place <= places
			then
				table.insert(clean, { b = award.b, p = math.floor(place) })
			end
		end
	end
	return clean
end

-- Conserta `data.weeklyPrize` (migração/sanitize).
function Rankings.cleanPrize(data: any, config: any)
	local prize = data.weeklyPrize
	if type(prize) ~= "table" then
		prize = {}
	end
	data.weeklyPrize = {
		checkedWeek = math.floor(finite(prize.checkedWeek)),
		validWeek = math.floor(finite(prize.validWeek)),
		awards = cleanAwards(prize.awards, config),
		podiums = Rankings.sane(prize.podiums),
	}
end

-- Entrega IDEMPOTENTE do resultado fechado da semana `closedWeek`. Só concede se
-- essa semana ainda não foi conferida para este perfil (checkedWeek < closedWeek).
-- `awards` = lista de Rankings.winners para este jogador (nil/vazia = sem pódio:
-- marca como conferida mesmo assim). Devolve true se concedeu algo agora.
function Rankings.grantPrize(data: any, config: any, closedWeek: number, awards: { any }?): boolean
	Rankings.cleanPrize(data, config)
	local prize = data.weeklyPrize
	if prize.checkedWeek >= closedWeek then
		return false
	end
	local clean = cleanAwards(awards, config)
	prize.checkedWeek = closedWeek
	if #clean == 0 then
		return false
	end
	prize.validWeek = closedWeek + 1
	prize.awards = clean
	prize.podiums += #clean
	return true
end

-- Prêmios valendo agora (semana seguinte à premiada). Vazio fora dela.
function Rankings.activePrize(data: any, config: any, now: number): { any }
	local prize = data.weeklyPrize
	if type(prize) ~= "table" or tonumber(prize.validWeek) ~= Rankings.weekIndex(now) then
		return {}
	end
	return cleanAwards(prize.awards, config)
end

-- Texto do atributo "PremioSemanal" ("capturas_semana:1,raros_semana:3").
function Rankings.encodeAwards(awards: { any }): string
	local parts = {}
	for _, award in awards do
		table.insert(parts, `{award.b}:{award.p}`)
	end
	return table.concat(parts, ",")
end

function Rankings.decodeAwards(text: any): { any }
	local result = {}
	if type(text) ~= "string" or #text > 200 then
		return result
	end
	for boardId, place in string.gmatch(text, "([%w_]+):(%d)") do
		table.insert(result, { b = boardId, p = tonumber(place) })
	end
	return result
end

-- Migração ------------------------------------------------------------------------

-- Estimativa honesta para `lifetime.rareCaptures` em saves antigos: Lendários e
-- Míticos que o jogador TEM (Laboratório + Depósito), menos os comprados com
-- Robux. Quem já vendeu ou fundiu raros começa um pouco abaixo do real.
function Rankings.estimateRareCaptures(data: any, config: any): number
	local total = 0
	for _, list in { data.inventory, data.depot } do
		if type(list) == "table" then
			for _, slime in list do
				local definition = if type(slime) == "table"
					then config.slimesById[slime.slimeId or ""]
					else nil
				if
					definition ~= nil
					and Rankings.isRare(config, definition.rarityId)
					and slime.paid ~= true
					and slime.paidRandom ~= true
				then
					total += 1
				end
			end
		end
	end
	return total
end

return Rankings
