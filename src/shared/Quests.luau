--!strict

-- Rodada 6: missões diárias/semanais e bônus de login. Puro (roda no Lune).
-- Números em Config/Missions. Reset por UTC.
--
-- data.missions = {
--   daily  = { period = dia UTC, rerolls = n, list = { { id, progress, claimed } } },
--   weekly = { period = semana UTC, rerolls = n, list = { ... } },
-- }
-- data.login = { lastDay = dia UTC, streak = 1..7, total = dias logados }

local function loadSibling(name: string): any
	local ok, className = pcall(function()
		return script.ClassName
	end)
	if ok and className == "ModuleScript" then
		return require(script.Parent[name])
	end
	return (require :: any)("./" .. name)
end

local Rewards = loadSibling("Rewards")

local Quests = {}

Quests.GROUPS = { "daily", "weekly" }

function Quests.dayOf(now: number): number
	return math.floor(now / 86400)
end

-- Semana UTC começando na segunda-feira (o dia 0 de 1970 foi uma quinta).
function Quests.weekOf(now: number): number
	return math.floor((math.floor(now / 86400) + 3) / 7)
end

function Quests.periodOf(group: string, now: number): number
	return if group == "weekly" then Quests.weekOf(now) else Quests.dayOf(now)
end

-- Segundos até o próximo reset do grupo.
function Quests.secondsLeft(group: string, now: number): number
	if group == "weekly" then
		local nextWeekDay = (Quests.weekOf(now) + 1) * 7 - 3
		return nextWeekDay * 86400 - now
	end
	return (Quests.dayOf(now) + 1) * 86400 - now
end

local function pool(config: any, group: string): { any }
	return config.Missions[group] or {}
end

local function countOf(config: any, group: string): number
	local key = if group == "weekly" then "weeklyCount" else "dailyCount"
	return config.Missions[key] or 3
end

function Quests.definition(config: any, group: string, id: string): any?
	for _, mission in pool(config, group) do
		if mission.id == id then
			return mission
		end
	end
	return nil
end

-- Sorteia uma missão do grupo que não esteja em `taken`.
local function pick(config: any, group: string, taken: { string }, rng: () -> number): any?
	local options = {}
	for _, mission in pool(config, group) do
		if table.find(taken, mission.id) == nil then
			table.insert(options, mission)
		end
	end
	if #options == 0 then
		return nil
	end
	return options[math.min(#options, math.floor(rng() * #options) + 1)]
end

-- Garante as missões do período atual (sorteia de novo quando o período virou).
-- Devolve true quando trocou de período.
function Quests.ensure(data: any, config: any, now: number, rng: () -> number): boolean
	if type(data.missions) ~= "table" then
		data.missions = {}
	end
	local changed = false
	for _, group in Quests.GROUPS do
		local period = Quests.periodOf(group, now)
		local state = data.missions[group]
		local valid = type(state) == "table"
			and state.period == period
			and type(state.list) == "table"
		if valid then
			-- Missão que saiu da config some; completa a lista.
			local kept = {}
			for _, entry in state.list do
				if type(entry) == "table" and Quests.definition(config, group, entry.id) ~= nil then
					table.insert(kept, entry)
				end
			end
			state.list = kept
		else
			state = { period = period, rerolls = 0, list = {} }
			data.missions[group] = state
			changed = true
		end
		while #state.list < countOf(config, group) do
			local taken = {}
			for _, entry in state.list do
				table.insert(taken, entry.id)
			end
			local mission = pick(config, group, taken, rng)
			if mission == nil then
				break
			end
			table.insert(state.list, { id = mission.id, progress = 0, claimed = false })
		end
	end
	return changed
end

-- Soma progresso nas missões que acompanham `track`. Devolve as que acabaram de
-- ficar completas (para avisar o jogador).
function Quests.track(data: any, config: any, track: string, amount: number?): { any }
	local done = {}
	if type(data.missions) ~= "table" then
		return done
	end
	local add = if type(amount) == "number" then amount else 1
	if add <= 0 then
		return done
	end
	for _, group in Quests.GROUPS do
		local state = data.missions[group]
		if type(state) == "table" and type(state.list) == "table" then
			for _, entry in state.list do
				local mission = Quests.definition(config, group, entry.id)
				if mission ~= nil and mission.track == track and not entry.claimed then
					local before = entry.progress or 0
					entry.progress = math.min(mission.goal, before + add)
					if before < mission.goal and entry.progress >= mission.goal then
						table.insert(done, mission)
					end
				end
			end
		end
	end
	return done
end

local function findEntry(data: any, group: string, id: any): any?
	if type(data.missions) ~= "table" or type(data.missions[group]) ~= "table" then
		return nil
	end
	for index, entry in data.missions[group].list or {} do
		if entry.id == id then
			return entry, index
		end
	end
	return nil
end

-- Resgata a recompensa. Devolve (código de recusa ou nil, texto, moedas).
-- Códigos: "bad_group", "missing", "not_done", "claimed".
function Quests.claim(data: any, config: any, group: any, id: any): (string?, string, number)
	if group ~= "daily" and group ~= "weekly" then
		return "bad_group", "", 0
	end
	local entry = findEntry(data, group, id)
	local mission = if entry ~= nil then Quests.definition(config, group, entry.id) else nil
	if entry == nil or mission == nil then
		return "missing", "", 0
	end
	if entry.claimed then
		return "claimed", "", 0
	end
	if (entry.progress or 0) < mission.goal then
		return "not_done", "", 0
	end
	entry.claimed = true
	local text, coins =
		Rewards.grant(data, config, mission.reward, config.Missions.cosmeticFallbackCoins)
	return nil, text, coins
end

function Quests.rerollCost(data: any, config: any, group: string): number
	local state = if type(data.missions) == "table" then data.missions[group] else nil
	local used = if type(state) == "table" then state.rerolls or 0 else 0
	local rules = config.Missions.reroll or {}
	local free = (rules.freePerPeriod or {})[group] or 0
	if used < free then
		return 0
	end
	return (rules.cost or {})[group] or 0
end

-- Troca uma missão não concluída. Devolve (código de recusa ou nil, custo pago).
-- Códigos: "bad_group", "missing", "done", "coins", "no_options".
function Quests.reroll(
	data: any,
	config: any,
	group: any,
	id: any,
	rng: () -> number
): (string?, number)
	if group ~= "daily" and group ~= "weekly" then
		return "bad_group", 0
	end
	local entry, index = findEntry(data, group, id)
	if entry == nil then
		return "missing", 0
	end
	local mission = Quests.definition(config, group, entry.id)
	if entry.claimed or (mission ~= nil and (entry.progress or 0) >= mission.goal) then
		return "done", 0
	end
	local cost = Quests.rerollCost(data, config, group)
	if (data.coins or 0) < cost then
		return "coins", cost
	end
	local state = data.missions[group]
	local taken = {}
	for _, other in state.list do
		table.insert(taken, other.id)
	end
	local replacement = pick(config, group, taken, rng)
	if replacement == nil then
		return "no_options", 0
	end
	data.coins -= cost
	state.rerolls = (state.rerolls or 0) + 1
	state.list[index :: number] = { id = replacement.id, progress = 0, claimed = false }
	return nil, cost
end

-- Login do dia. Devolve (dia da sequência 1..7, recompensa entregue, texto, moedas)
-- ou (nil) se o bônus de hoje já foi dado.
function Quests.login(data: any, config: any, now: number): (number?, any, string, number)
	if type(data.login) ~= "table" then
		data.login = {}
	end
	local state = data.login
	local today = Quests.dayOf(now)
	if state.lastDay == today then
		return nil, nil, "", 0
	end
	local rewards = config.Missions.login or {}
	local streak = state.streak or 0
	if state.lastDay == today - 1 and streak < #rewards then
		streak += 1
	else
		streak = 1
	end
	state.lastDay = today
	state.streak = streak
	state.total = (state.total or 0) + 1
	local reward = rewards[streak]
	local text, coins = Rewards.grant(data, config, reward, config.Missions.cosmeticFallbackCoins)
	return streak, reward, text, coins
end

-- Linhas para o painel Missões: grupos com progresso e a trilha de login.
function Quests.rows(data: any, config: any, now: number): any
	local groups = {}
	for _, group in Quests.GROUPS do
		local state = if type(data.missions) == "table" then data.missions[group] else nil
		local list = {}
		if type(state) == "table" and state.period == Quests.periodOf(group, now) then
			for _, entry in state.list or {} do
				local mission = Quests.definition(config, group, entry.id)
				if mission ~= nil then
					table.insert(list, {
						id = entry.id,
						text = mission.text,
						progress = math.min(entry.progress or 0, mission.goal),
						goal = mission.goal,
						done = (entry.progress or 0) >= mission.goal,
						claimed = entry.claimed == true,
						rewardText = Rewards.describe(config, mission.reward),
					})
				end
			end
		end
		groups[group] = {
			list = list,
			secondsLeft = Quests.secondsLeft(group, now),
			rerollCost = Quests.rerollCost(data, config, group),
		}
	end
	local login = if type(data.login) == "table" then data.login else {}
	local days = {}
	for index, reward in config.Missions.login or {} do
		table.insert(days, { day = index, rewardText = Rewards.describe(config, reward) })
	end
	return {
		daily = groups.daily,
		weekly = groups.weekly,
		login = {
			streak = login.streak or 0,
			claimedToday = login.lastDay == Quests.dayOf(now),
			days = days,
		},
	}
end

return Quests
