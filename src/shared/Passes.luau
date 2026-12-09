--!strict

-- Rodada 6: efeitos dos gamepasses. Puro (roda no Lune). Config/Monetization.
-- data.passes[id] = true quando o servidor confirmou a posse (UserOwnsGamePassAsync
-- ou compra concluída). Gamepass é permanente, então o cache no perfil é seguro.
-- data.passPerks = { team = n, shelf = n } guarda os bônus já aplicados uma vez.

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

local Passes = {}

local function owned(data: any): { [string]: boolean }
	return if type(data.passes) == "table" then data.passes else {}
end

local function perks(data: any): any
	if type(data.passPerks) ~= "table" then
		data.passPerks = {}
	end
	return data.passPerks
end

function Passes.owns(data: any, passId: string): boolean
	return owned(data)[passId] == true
end

function Passes.list(config: any): { any }
	return (config.Monetization or {}).gamePasses or {}
end

-- Sorte dos passes (multiplica a sorte base).
function Passes.luckMultiplier(data: any, config: any): number
	local mult = 1
	for _, pass in Passes.list(config) do
		if Passes.owns(data, pass.id) and type(pass.luckMultiplier) == "number" then
			mult *= pass.luckMultiplier
		end
	end
	return mult
end

-- Multiplicador de moedas ganhas (frascos, lutas, coletas). Moedas x2 e VIP +10%.
function Passes.coinMultiplier(data: any, config: any): number
	local mult = 1
	for _, pass in Passes.list(config) do
		if Passes.owns(data, pass.id) then
			if type(pass.coinMultiplier) == "number" then
				mult *= pass.coinMultiplier
			end
			if type(pass.coinBonus) == "number" then
				mult *= 1 + pass.coinBonus
			end
		end
	end
	return mult
end

function Passes.isVip(data: any, config: any): boolean
	for _, pass in Passes.list(config) do
		if pass.vip == true and Passes.owns(data, pass.id) then
			return true
		end
	end
	return false
end

function Passes.teamSize(data: any, config: any): number
	local bonus = if type(data.passPerks) == "table" then data.passPerks.team or 0 else 0
	return config.Combat.teamSize + bonus
end

function Passes.shelfMax(data: any, config: any): number
	local bonus = if type(data.passPerks) == "table" then data.passPerks.shelf or 0 else 0
	return config.Showcase.maxSlots + bonus
end

-- Marca o passe como possuído e aplica os bônus de uma vez só.
-- Devolve true quando o passe é novo neste perfil.
function Passes.grant(data: any, config: any, passId: string): boolean
	local pass = config.gamePassesById[passId]
	if pass == nil then
		return false
	end
	if type(data.passes) ~= "table" then
		data.passes = {}
	end
	if data.passes[passId] == true then
		return false
	end
	data.passes[passId] = true
	local bag = perks(data)
	if type(pass.extraSlots) == "number" and pass.extraSlots > 0 then
		data.maxSlots = (data.maxSlots or 0) + pass.extraSlots
	end
	if type(pass.extraShelf) == "number" and pass.extraShelf > 0 then
		bag.shelf = (bag.shelf or 0) + pass.extraShelf
		data.shelfSlots = (data.shelfSlots or config.Showcase.baseSlots) + pass.extraShelf
		if type(data.shelf) == "table" then
			while #data.shelf < data.shelfSlots do
				table.insert(data.shelf, "")
			end
		end
	end
	if type(pass.extraTeamSlots) == "number" and pass.extraTeamSlots > 0 then
		bag.team = (bag.team or 0) + pass.extraTeamSlots
	end
	if type(pass.cosmeticId) == "string" then
		CosmeticRules.grant(data, { pass.cosmeticId })
	end
	return true
end

return Passes
