--!strict

-- Único lugar que define a sorte do jogador.
-- Gamepass de 2x luck entra aqui (multiplicar), nunca num valor mandado pelo cliente.
-- A poção de sorte (Developer Product) soma enquanto `luckBoostUntil` não passou.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants")) :: any
local Boosts = require(Shared:WaitForChild("Boosts")) :: any

local Luck = {}

function Luck.boostSeconds(player: Player): number
	local profile = DataService.getProfile(player)
	if profile == nil then
		return 0
	end
	return Boosts.remaining(profile.Data.luckBoostUntil, os.time())
end

function Luck.multiplier(player: Player): number
	local profile = DataService.getProfile(player)
	if profile == nil then
		return Constants.BASE_LUCK
	end
	local data = profile.Data
	return Boosts.luckMultiplier(
		Constants.BASE_LUCK,
		data.luckBoostUntil,
		data.luckBoostBonus,
		os.time()
	)
end

return Luck
