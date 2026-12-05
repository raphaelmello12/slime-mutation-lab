--!strict

-- Rodada 8 (parte 0.6): PolicyService do Roblox por jogador.
-- ArePaidRandomItemsRestricted (Brasil, Reino Unido, Austrália, Bélgica, Holanda
-- etc.) esconde o Ovo Premium e as cargas Robux e mostra a compra direta.
-- IsPaidItemTradingAllowed = false bloqueia trocar slime de compra aleatória paga.
--
-- Teste no Studio: atributo `ForcarPoliticaRestrita` (true/false) no Workspace
-- ou o Player Emulator (região Brasil). Se a consulta falhar, trata como restrito.

local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Compliance = require(Shared:WaitForChild("Compliance")) :: any

local PolicyGate = {}

local byPlayer: { [Player]: any } = {}

local function fetch(player: Player): any?
	for attempt = 1, 3 do
		local ok, info = pcall(function()
			return PolicyService:GetPolicyInfoForPlayerAsync(player)
		end)
		if ok then
			return info
		end
		task.wait(attempt)
	end
	return nil
end

local function studioOverride(policy: any): any
	if not RunService:IsStudio() then
		return policy
	end
	local forced = workspace:GetAttribute("ForcarPoliticaRestrita")
	if type(forced) == "boolean" then
		return { paidRandomRestricted = forced, paidTradingAllowed = not forced }
	end
	return policy
end

-- Política do jogador (consulta na primeira vez; restrito até responder).
function PolicyGate.get(player: Player): any
	local policy = byPlayer[player]
	if policy == nil then
		policy = Compliance.fromPolicyInfo(Config, nil)
	end
	return studioOverride(policy)
end

function PolicyGate.canOffer(player: Player, productKey: string): boolean
	return Compliance.canOffer(Config, PolicyGate.get(player), productKey)
end

local function load(player: Player)
	local info = fetch(player)
	if player.Parent ~= Players then
		return
	end
	byPlayer[player] = Compliance.fromPolicyInfo(Config, info)
	local policy = PolicyGate.get(player)
	player:SetAttribute("AleatorioPagoRestrito", policy.paidRandomRestricted)
	player:SetAttribute("TrocaItemPagoPermitida", policy.paidTradingAllowed)
end

function PolicyGate.start()
	Players.PlayerAdded:Connect(function(player)
		task.spawn(load, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		byPlayer[player] = nil
	end)
end

return PolicyGate
