--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Constants = require(Shared:WaitForChild("Constants")) :: any
local ValidateConfig = require(Shared:WaitForChild("ValidateConfig")) :: any

local problems = ValidateConfig.collect(Config)
if #problems > 0 then
	error("[Slime Mutation Lab] Config inválida:\n- " .. table.concat(problems, "\n- "))
end

local DataService = require(script.Services.DataService)
local IncomeService = require(script.Services.IncomeService)
local HatchService = require(script.Services.HatchService)
local BattleService = require(script.Services.BattleService)
local LabService = require(script.Services.LabService)
local ReceiptService = require(script.Services.ReceiptService)
local WorldService = require(script.Services.WorldService)
local RateLimiter = require(script.Services.RateLimiter)
local Remotes = require(script.Remotes)

Remotes.start()
-- ProcessReceipt primeiro: o Roblox pode reenviar recibos assim que o servidor sobe.
ReceiptService.start()
WorldService.start()
Remotes.setPendingProvider(function(player)
	return BattleService.getPending(player)
end)
BattleService.start()
LabService.start()

DataService.onPlayerReady(function(player)
	Remotes.push(player, "Bem-vindo ao laboratório.")
end)

local stateLimiter =
	RateLimiter.new(Constants.STATE_RATE_LIMIT, Constants.STATE_RATE_WINDOW_SECONDS)
Remotes.requestStateEvent().OnServerEvent:Connect(function(player: Player)
	if stateLimiter:allow(player, os.clock()) then
		Remotes.push(player, nil)
	end
end)
DataService.onPlayerReleasing(function(player)
	stateLimiter:forget(player)
end)

IncomeService.start()
HatchService.start()

-- Pode ceder a thread enquanto o ProfileStore descobre se o DataStore responde.
DataService.prepareStore()
DataService.bindPlayers()

print("[Slime Mutation Lab] Servidor pronto.")
