--!strict

-- Único lugar que define a sorte do jogador.
-- Gamepass de 2x luck entra aqui (multiplicar), nunca num valor mandado pelo cliente.
-- A poção de sorte (Developer Product) soma enquanto `luckBoostUntil` não passou.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants")) :: any
local Boosts = require(Shared:WaitForChild("Boosts")) :: any
local Config = require(Shared:WaitForChild("Config")) :: any
local Passes = require(Shared:WaitForChild("Passes")) :: any
local LabUpgrades = require(Shared:WaitForChild("LabUpgrades")) :: any

local Luck = {}

-- Rodada 6: Sorte do Servidor (dev product): vale para todos até `serverUntil`.
-- Publicado em ReplicatedStorage (atributos SorteServidorFim / SorteServidorDe).
local serverUntil = 0

function Luck.serverSeconds(): number
	return math.max(0, serverUntil - os.time())
end

function Luck.serverMultiplier(): number
	if Luck.serverSeconds() <= 0 then
		return 1
	end
	return Config.Monetization.serverLuck.multiplier or 2
end

-- Liga/estende a Sorte do Servidor. Devolve os segundos restantes.
function Luck.startServerBoost(buyerName: string): number
	local rules = Config.Monetization.serverLuck
	local now = os.time()
	local base = math.max(serverUntil, now)
	serverUntil = math.min(base + rules.durationSeconds, now + rules.capSeconds)
	ReplicatedStorage:SetAttribute("SorteServidorFim", serverUntil)
	ReplicatedStorage:SetAttribute("SorteServidorDe", buyerName)
	return serverUntil - now
end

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
	local base = Boosts.luckMultiplier(
		Constants.BASE_LUCK,
		data.luckBoostUntil,
		data.luckBoostBonus,
		os.time()
	)
	-- Rodada 6: bônus do grupo soma; gamepass e Sorte do Servidor multiplicam.
	local group = Config.Monetization.group
	if data.groupMember == true and group ~= nil and (group.luckBonus or 0) > 0 then
		base += group.luckBonus
	end
	-- Rodada 10: Tônico de Sorte (moedas) soma; teto combinado de todas as fontes.
	base += LabUpgrades.tonicBonus(data, Config, os.time())
	return LabUpgrades.capLuck(
		Config,
		base * Passes.luckMultiplier(data, Config) * Luck.serverMultiplier()
	)
end

return Luck
