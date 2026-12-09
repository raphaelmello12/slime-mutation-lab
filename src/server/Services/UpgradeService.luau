--!strict

-- Rodada 10 (5c): melhorias do laboratório e Tônico de Sorte (sumidouros de
-- moedas úteis e repetíveis). Regras puras em shared/LabUpgrades.
-- Remote "LabMelhoria"(ação, id): "upgrade" (id da melhoria) | "tonic".

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local Economy = require(script.Parent.Economy)
local RateLimiter = require(script.Parent.RateLimiter)
local Remotes = require(script.Parent.Parent.Remotes)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local LabUpgrades = require(Shared:WaitForChild("LabUpgrades")) :: any
local PlayerLevel = require(Shared:WaitForChild("PlayerLevel")) :: any

local UpgradeService = {}

local limiter = RateLimiter.new(6, 3)

local DENIAL = {
	unknown = "Melhoria desconhecida.",
	max = "Essa melhoria já está no nível máximo.",
	level = "Você ainda não tem o nível de jogador para isso.",
	not_enough_coins = "Moedas insuficientes.",
	cap = "O Tônico já está no máximo de 1 h. Espere acabar um pouco.",
}

local function onAction(player: Player, action: any, id: any)
	if not limiter:allow(player, os.clock()) or type(action) ~= "string" then
		return
	end
	local profile = DataService.getProfile(player)
	if profile == nil or not profile:IsActive() then
		return
	end
	local data = profile.Data
	local level = PlayerLevel.of(data, Config)
	local now = os.time()
	if action == "upgrade" then
		if type(id) ~= "string" then
			return
		end
		local denial = LabUpgrades.deny(data, Config, id, level)
		if denial ~= nil then
			Remotes.push(player, DENIAL[denial] or "Não foi possível melhorar.")
			return
		end
		local newLevel, cost = LabUpgrades.buy(data, Config, id)
		Economy.spent(player, data, cost, `melhoria_{id}`, "Shop")
		local def = LabUpgrades.def(Config, id)
		Remotes.push(player, `🔧 {def.displayName} nível {newLevel}! (-{cost} moedas)`)
	elseif action == "tonic" then
		local denial = LabUpgrades.tonicDeny(data, Config, level, now)
		if denial ~= nil then
			Remotes.push(player, DENIAL[denial] or "Não foi possível comprar.")
			return
		end
		local cost = LabUpgrades.buyTonic(data, Config, level, now)
		Economy.spent(player, data, cost, "tonico_sorte", "Shop")
		Remotes.push(
			player,
			`🍀 Tônico de Sorte ativo por {math.floor(LabUpgrades.tonicSeconds(data, now) / 60)} min (-{cost} moedas).`
		)
	end
end

function UpgradeService.start()
	Remotes.event("LabMelhoria").OnServerEvent:Connect(onAction)
	DataService.onPlayerReleasing(function(player)
		limiter:forget(player)
	end)
end

return UpgradeService
