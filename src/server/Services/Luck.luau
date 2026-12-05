--!strict

-- Único lugar que define a sorte do jogador.
-- Gamepass de 2x luck entra aqui (multiplicar), nunca num valor mandado pelo cliente.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants")) :: any

local Luck = {}

function Luck.multiplier(_player: Player): number
	return Constants.BASE_LUCK
end

return Luck
