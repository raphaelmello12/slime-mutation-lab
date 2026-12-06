--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local Remotes = require(script.Parent.Parent.Remotes)
local EventService = require(script.Parent.EventService)
local Economy = require(script.Parent.Economy)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Constants = require(Shared:WaitForChild("Constants")) :: any
local Income = require(Shared:WaitForChild("Income")) :: any
local AfkFarm = require(Shared:WaitForChild("AfkFarm")) :: any

local IncomeService = {}

local function tick(player: Player, profile: any)
	local data = profile.Data
	-- Rodada 5: só os frascos expostos na prateleira rendem (Config/Flasks).
	-- Rodada 6: Moedas x2 e VIP multiplicam a renda.
	local rate = Income.shelfPerSecond(data, Config, EventService.flaskMult())
		* Economy.multiplier(player, data)
		-- Rodada 10: farm ligada = parado, frascos a 25%.
		* AfkFarm.flaskFactor(data, Config)
	local whole, remainder =
		Income.grant(data.coinRemainder or 0, rate, Constants.INCOME_TICK_SECONDS)
	data.coinRemainder = remainder
	data.lastSeen = os.time()
	if whole > 0 then
		data.coins += whole
		Economy.earned(player, data, whole, "renda_frascos")
		Remotes.pushCoins(player)
	end
end

function IncomeService.start()
	task.spawn(function()
		while true do
			task.wait(Constants.INCOME_TICK_SECONDS)
			for _, entry in DataService.activeProfiles() do
				local player = entry.player
				local profile = entry.profile
				if player.Parent ~= nil and profile:IsActive() then
					-- Um perfil estranho não pode parar a renda do servidor inteiro.
					local ok, err = pcall(tick, player, profile)
					if not ok then
						warn(`[Slime Mutation Lab] Renda falhou para {player.UserId}: {err}`)
					end
				end
			end
		end
	end)
end

return IncomeService
