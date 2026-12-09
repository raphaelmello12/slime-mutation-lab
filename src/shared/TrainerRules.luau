--!strict

-- Rodada 6: regras dos Treinadores de Elemento. Puro (roda no Lune).
-- data.trainers[id] = { wins = n, firstWinAt = t, lastFightAt = t, rewardDay = dia UTC }
-- Rodada 7: a revanche só dá prêmio (moedas e XP) 1x por dia UTC por treinador.
-- data.badges[id]   = t (a insígnia do treinador fica junto das outras)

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

local TrainerRules = {}

local function record(data: any, trainerId: string): any
	if type(data.trainers) ~= "table" then
		data.trainers = {}
	end
	local entry = data.trainers[trainerId]
	if type(entry) ~= "table" then
		entry = { wins = 0 }
		data.trainers[trainerId] = entry
	end
	return entry
end

function TrainerRules.beaten(data: any, trainerId: string): boolean
	return type(data.trainers) == "table"
		and type(data.trainers[trainerId]) == "table"
		and (data.trainers[trainerId].wins or 0) > 0
end

-- Pode desafiar? Códigos: "unknown", "locked" (falta a insígnia anterior), "cooldown".
function TrainerRules.deny(data: any, config: any, trainerId: any, now: number): (string?, number)
	local trainer = if type(trainerId) == "string" then config.trainersById[trainerId] else nil
	if trainer == nil then
		return "unknown", 0
	end
	if trainer.requires ~= nil and not TrainerRules.beaten(data, trainer.requires) then
		return "locked", 0
	end
	if TrainerRules.beaten(data, trainer.id) then
		local entry = record(data, trainer.id)
		local wait = (entry.lastFightAt or 0) + (trainer.rematchCooldown or 0) - now
		if wait > 0 then
			return "cooldown", wait
		end
	end
	return nil, 0
end

-- Marca o início da luta (a recarga de revanche conta daqui).
function TrainerRules.started(data: any, trainerId: string, now: number)
	record(data, trainerId).lastFightAt = now
end

-- Dia UTC (00:00 UTC vira o dia).
function TrainerRules.day(now: number): number
	return math.floor(now / 86400)
end

-- A revanche de hoje já foi premiada?
function TrainerRules.rematchRewardedToday(data: any, trainerId: string, now: number): boolean
	local entry = if type(data.trainers) == "table" then data.trainers[trainerId] else nil
	return type(entry) == "table" and entry.rewardDay == TrainerRules.day(now)
end

-- Vitória. Devolve (primeira vitória?, texto da recompensa, moedas, premiou?).
-- 1ª vitória: 1x por conta. Revanche: prêmio 1x por dia UTC por treinador.
function TrainerRules.win(
	data: any,
	config: any,
	trainer: any,
	now: number
): (boolean, string, number, boolean)
	local entry = record(data, trainer.id)
	local first = (entry.wins or 0) == 0
	entry.wins = (entry.wins or 0) + 1
	if first then
		entry.firstWinAt = now
	elseif entry.rewardDay == TrainerRules.day(now) then
		return false, "", 0, false
	end
	entry.rewardDay = TrainerRules.day(now)
	local reward = if first then trainer.firstReward else trainer.rematchReward
	local text, coins = Rewards.grant(data, config, reward, 0)
	return first, text, coins, true
end

-- Linhas para a UI (painel Perfil / Treinadores).
function TrainerRules.rows(data: any, config: any, now: number): { any }
	local rows = {}
	for _, trainer in config.Trainers do
		local denial, wait = TrainerRules.deny(data, config, trainer.id, now)
		local biome = config.biomesById[trainer.biomeId]
		local team = {}
		for _, member in trainer.team do
			local definition = config.slimesById[member[1]]
			table.insert(team, {
				name = if definition ~= nil then definition.displayName else member[1],
				stars = member[3],
				elementId = if definition ~= nil then definition.elementId else "",
			})
		end
		table.insert(rows, {
			id = trainer.id,
			name = trainer.displayName,
			title = trainer.title,
			biomeName = if biome ~= nil then biome.displayName else trainer.biomeId,
			badgeName = trainer.badgeName,
			order = trainer.order,
			beaten = TrainerRules.beaten(data, trainer.id),
			locked = denial == "locked",
			cooldown = if denial == "cooldown" then wait else 0,
			team = team,
			firstRewardText = Rewards.describe(config, trainer.firstReward),
			rematchRewardText = Rewards.describe(config, trainer.rematchReward),
		})
	end
	table.sort(rows, function(a, b)
		return a.order < b.order
	end)
	return rows
end

return TrainerRules
