--!strict

-- Rodada 6: progresso e recompensas da Slimedex. Puro (roda no Lune).
-- data.dex[slimeId] = true (visto/obtido). data.dexRewards[chave] = true (resgatado),
-- chave = id do elemento ou "complete".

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

local Dex = {}

function Dex.count(data: any): number
	local total = 0
	if type(data.dex) == "table" then
		for _, flag in data.dex do
			if flag == true then
				total += 1
			end
		end
	end
	return total
end

-- { have, total } das espécies BASE do elemento.
function Dex.elementProgress(data: any, config: any, elementId: string): (number, number)
	local have, total = 0, 0
	local seen = if type(data.dex) == "table" then data.dex else {}
	for _, slime in config.Slimes do
		if slime.elementId == elementId then
			total += 1
			if seen[slime.id] == true then
				have += 1
			end
		end
	end
	return have, total
end

function Dex.completeProgress(data: any, config: any): (number, number)
	local have, total = 0, 0
	local seen = if type(data.dex) == "table" then data.dex else {}
	for _, slime in config.AllSlimes do
		-- Rodada 7: espécies de evento sazonal não contam para a Slimedex completa
		-- (quem entrou depois do evento não pode ficar travado sem elas).
		if slime.eventId == nil then
			total += 1
			if seen[slime.id] == true then
				have += 1
			end
		end
	end
	return have, total
end

-- Recompensa de uma chave (id de elemento ou "complete").
function Dex.rewardFor(config: any, key: string): any?
	local rules = config.DexRewards or {}
	if key == "complete" then
		return rules.complete
	end
	if config.elementsById[key] == nil then
		return nil
	end
	return {
		title = (rules.titles or {})[key],
		cosmeticId = (rules.cosmeticPrefix or "rastro_dex_") .. string.lower(key),
		slots = rules.slotsPerElement or 1,
		coins = rules.elementCoins or 0,
	}
end

function Dex.isComplete(data: any, config: any, key: string): boolean
	local have, total
	if key == "complete" then
		have, total = Dex.completeProgress(data, config)
	else
		have, total = Dex.elementProgress(data, config, key)
	end
	return total > 0 and have >= total
end

function Dex.claimed(data: any, key: string): boolean
	return type(data.dexRewards) == "table" and data.dexRewards[key] == true
end

-- Resgata. Devolve (código de recusa ou nil, texto, moedas).
-- Códigos: "unknown", "claimed", "incomplete".
function Dex.claim(data: any, config: any, key: any): (string?, string, number)
	if type(key) ~= "string" then
		return "unknown", "", 0
	end
	local reward = Dex.rewardFor(config, key)
	if reward == nil then
		return "unknown", "", 0
	end
	if Dex.claimed(data, key) then
		return "claimed", "", 0
	end
	if not Dex.isComplete(data, config, key) then
		return "incomplete", "", 0
	end
	if type(data.dexRewards) ~= "table" then
		data.dexRewards = {}
	end
	data.dexRewards[key] = true
	local text, coins = Rewards.grant(data, config, reward, 0)
	return nil, text, coins
end

-- Linhas para a UI: uma por elemento + a da Slimedex completa.
function Dex.rows(data: any, config: any): { any }
	local rows = {}
	for _, element in config.Elements do
		local have, total = Dex.elementProgress(data, config, element.id)
		table.insert(rows, {
			key = element.id,
			name = element.displayName,
			have = have,
			total = total,
			complete = total > 0 and have >= total,
			claimed = Dex.claimed(data, element.id),
			rewardText = Rewards.describe(config, Dex.rewardFor(config, element.id)),
		})
	end
	local have, total = Dex.completeProgress(data, config)
	table.insert(rows, {
		key = "complete",
		name = "Slimedex completa",
		have = have,
		total = total,
		complete = have >= total,
		claimed = Dex.claimed(data, "complete"),
		rewardText = Rewards.describe(config, Dex.rewardFor(config, "complete")),
	})
	return rows
end

return Dex
