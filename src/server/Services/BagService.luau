--!strict

-- Rodada 8 (parte 0.4): ações da nova Bolsa. Regras em shared/BagRules.
-- Remote "BagAction"(ação, ...):
--   "flag"      (uid, "favorite" | "locked")
--   "equipBest" ()
--   "release"   ({uids})   Modo Excluir (nunca favoritos, cadeados, acompanhantes)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local RateLimiter = require(script.Parent.RateLimiter)
local Fighters = require(script.Parent.Fighters)
local Remotes = require(script.Parent.Parent.Remotes)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local BagRules = require(Shared:WaitForChild("BagRules")) :: any
local Passes = require(Shared:WaitForChild("Passes")) :: any

local BagService = {}

local limiter = RateLimiter.new(8, 2)
local MAX_RELEASE = 100

local DENIAL: { [string]: string } = {
	empty = "Selecione slimes para excluir.",
	too_many = "Exclua no máximo 100 de uma vez.",
	missing = "Esse slime não é seu.",
	favorite = "Favoritos nunca são excluídos.",
	locked = "Slimes com cadeado nunca são excluídos.",
	team = "Acompanhantes equipados não podem ser excluídos.",
	last_slime = "Você precisa ficar com pelo menos 1 slime.",
	duplicate = "Pedido inválido.",
	bad_flag = "Pedido inválido.",
}

local function onAction(player: Player, action: any, a: any, b: any)
	if type(action) ~= "string" or not limiter:allow(player, os.clock()) then
		return
	end
	local profile = DataService.getProfile(player)
	if profile == nil or not profile:IsActive() then
		return
	end
	local data = profile.Data
	if action == "flag" then
		local denial = BagRules.toggleFlag(data, a, b)
		Remotes.push(player, if denial ~= nil then DENIAL[denial] else nil)
	elseif action == "equipBest" then
		local uids = BagRules.equipBest(data, Config, Passes.teamSize(data, Config))
		Remotes.push(player, `Equipados os {#uids} mais fortes que você pode levar.`)
	elseif action == "release" then
		-- Rodada 9 (auditoria S8): só lista limpa (tabela com buracos burlava as travas).
		local list = BagRules.cleanList(a, MAX_RELEASE)
		if list == nil then
			Remotes.push(player, DENIAL.too_many)
			return
		end
		local denial = BagRules.releaseDeny(data, list, Fighters.uids(data), MAX_RELEASE)
		if denial ~= nil then
			Remotes.push(player, DENIAL[denial] or "Não foi possível excluir.")
			return
		end
		local removed = BagRules.releaseMany(data, list)
		Remotes.push(player, `{removed} slime(s) liberado(s).`)
	end
end

function BagService.start()
	DataService.onPlayerReleasing(function(player)
		limiter:forget(player)
	end)
	Remotes.event("BagAction").OnServerEvent:Connect(onAction)
end

return BagService
