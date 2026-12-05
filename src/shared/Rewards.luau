--!strict

-- Rodada 6: entrega de recompensa padrão (missões, login, Slimedex, treinadores,
-- códigos, grupo, pacote inicial). Puro (roda no Lune).
-- Formato: { coins, charges = { id = n }, eggTokens = { id = n }, cosmeticId,
--            cosmeticIds = { ... }, slots, title, incubatorSkips, trainingCredits }

local function loadSibling(name: string): any
	local ok, className = pcall(function()
		return script.ClassName
	end)
	if ok and className == "ModuleScript" then
		return require(script.Parent[name])
	end
	return (require :: any)("./" .. name)
end

local CosmeticRules = loadSibling("CosmeticRules")

local Rewards = {}

local function addCount(bag: any, key: string, amount: number): any
	local map = if type(bag) == "table" then bag else {}
	local owned = map[key]
	map[key] = (if type(owned) == "number" then owned else 0) + amount
	return map
end

-- Credita no perfil. Devolve (texto curto, moedas creditadas).
-- `fallbackCoins`: cosmético repetido vira moedas.
function Rewards.grant(
	data: any,
	config: any,
	reward: any,
	fallbackCoins: number?
): (string, number)
	if type(reward) ~= "table" then
		return "", 0
	end
	local parts: { string } = {}
	local coins = if type(reward.coins) == "number"
		then math.max(0, math.floor(reward.coins))
		else 0
	for chargeId, amount in reward.charges or {} do
		data.charges = addCount(data.charges, chargeId, amount)
		local charge = config.chargesById[chargeId]
		table.insert(parts, `{amount}x {if charge ~= nil then charge.displayName else chargeId}`)
	end
	for eggId, amount in reward.eggTokens or {} do
		data.eggTokens = addCount(data.eggTokens, eggId, amount)
		local egg = config.eggsById[eggId]
		table.insert(parts, `{amount}x {if egg ~= nil then egg.displayName else eggId}`)
	end
	local cosmetics: { string } = {}
	if type(reward.cosmeticId) == "string" then
		table.insert(cosmetics, reward.cosmeticId)
	end
	for _, id in reward.cosmeticIds or {} do
		table.insert(cosmetics, id)
	end
	for _, id in cosmetics do
		local item = config.cosmeticsById[id]
		if CosmeticRules.grant(data, { id }) > 0 then
			table.insert(parts, `Cosmético {if item ~= nil then item.displayName else id}`)
		elseif type(fallbackCoins) == "number" and fallbackCoins > 0 then
			coins += fallbackCoins
		end
	end
	if type(reward.slots) == "number" and reward.slots > 0 then
		data.maxSlots = (data.maxSlots or 0) + reward.slots
		table.insert(parts, `+{reward.slots} espaço(s) na bolsa`)
	end
	if type(reward.title) == "string" and reward.title ~= "" then
		if type(data.titles) ~= "table" then
			data.titles = {}
		end
		if table.find(data.titles, reward.title) == nil then
			table.insert(data.titles, reward.title)
		end
		table.insert(parts, `Título "{reward.title}"`)
	end
	if type(reward.incubatorSkips) == "number" and reward.incubatorSkips > 0 then
		data.incubatorSkips = (data.incubatorSkips or 0) + reward.incubatorSkips
		table.insert(parts, `{reward.incubatorSkips} pulo(s) da incubadora`)
	end
	if type(reward.trainingCredits) == "number" and reward.trainingCredits > 0 then
		data.trainingCredits = (data.trainingCredits or 0) + reward.trainingCredits
		table.insert(parts, `{reward.trainingCredits} Treino Turbo`)
	end
	if coins > 0 then
		data.coins = (data.coins or 0) + coins
		table.insert(parts, 1, `{coins} moedas`)
	end
	return table.concat(parts, " + "), coins
end

-- Texto da recompensa sem entregar (para a UI).
function Rewards.describe(config: any, reward: any): string
	local copy = {
		charges = {},
		eggTokens = {},
		coins = 0,
		maxSlots = 0,
		cosmetics = {},
		titles = {},
	}
	local text = Rewards.grant(copy, config, reward)
	return text
end

return Rewards
