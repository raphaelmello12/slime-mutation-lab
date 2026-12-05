--!strict

-- Rodada 8: uids do time de luta atual (os acompanhantes equipados), com as
-- travas de nível do jogador. Usado por venda e Modo Excluir.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Team = require(Shared:WaitForChild("Team")) :: any
local Passes = require(Shared:WaitForChild("Passes")) :: any
local PlayerLevel = require(Shared:WaitForChild("PlayerLevel")) :: any

local Fighters = {}

function Fighters.uids(data: any): { string }
	local eligible = {}
	for _, slime in data.inventory do
		if PlayerLevel.canBattle(data, Config, slime) then
			table.insert(eligible, slime)
		end
	end
	local uids = {}
	for _, slime in Team.resolve(eligible, data.team, Passes.teamSize(data, Config)) do
		table.insert(uids, slime.uid)
	end
	return uids
end

return Fighters
