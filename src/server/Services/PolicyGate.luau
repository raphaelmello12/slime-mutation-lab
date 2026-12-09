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
-- Rodada 11: true só quando o PolicyService respondeu. Até lá a loja trata como
-- restrito, mas o recibo de item aleatório pago espera (antes um recibo reenviado
-- logo na entrada virava crédito de compra direta para quem não é restrito).
local known: { [Player]: boolean } = {}
local loadedHandler: ((Player) -> ())? = nil
local RETRY_SECONDS = 30
local MAX_ROUNDS = 5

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

function PolicyGate.isKnown(player: Player): boolean
	if
		RunService:IsStudio()
		and type(workspace:GetAttribute("ForcarPoliticaRestrita")) == "boolean"
	then
		return true
	end
	return known[player] == true
end

-- Espera a resposta do PolicyService até `timeout` segundos.
function PolicyGate.waitKnown(player: Player, timeout: number): boolean
	local deadline = os.clock() + timeout
	while not PolicyGate.isKnown(player) and player.Parent == Players and os.clock() < deadline do
		task.wait(0.25)
	end
	return PolicyGate.isKnown(player)
end

function PolicyGate.canOffer(player: Player, productKey: string): boolean
	return Compliance.canOffer(Config, PolicyGate.get(player), productKey)
end

local function load(player: Player)
	local info = nil
	for round = 1, MAX_ROUNDS do
		info = fetch(player)
		if info ~= nil or player.Parent ~= Players then
			break
		end
		if round < MAX_ROUNDS then
			task.wait(RETRY_SECONDS)
		end
	end
	if player.Parent ~= Players then
		return
	end
	byPlayer[player] = Compliance.fromPolicyInfo(Config, info)
	known[player] = info ~= nil
	local policy = PolicyGate.get(player)
	player:SetAttribute("AleatorioPagoRestrito", policy.paidRandomRestricted)
	player:SetAttribute("TrocaItemPagoPermitida", policy.paidTradingAllowed)
	local handler = loadedHandler
	if handler ~= nil then
		task.spawn(handler, player)
	end
end

-- Chamado quando a política do jogador chega (o init manda um snapshot novo).
function PolicyGate.setLoadedHandler(handler: (Player) -> ())
	loadedHandler = handler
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
		known[player] = nil
	end)
end

return PolicyGate
