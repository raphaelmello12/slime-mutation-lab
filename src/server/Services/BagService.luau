--!strict

-- Rodada 8 (parte 0.4): ações da nova Bolsa. Regras em shared/BagRules.
-- Remote "BagAction"(ação, ...):
--   "flag"      (uid, "favorite" | "locked")
--   "equipBest" ()
--   "release"   ({uids})   Modo Excluir (nunca favoritos, cadeados, acompanhantes)
--   Rodada 12 (Depósito, shared/Storage):
--   "deposit"   ({uids})   laboratório → Depósito (nunca acompanhantes do time)
--   "withdraw"  ({uids})   Depósito → laboratório (precisa de vaga)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local RateLimiter = require(script.Parent.RateLimiter)
local Fighters = require(script.Parent.Fighters)
local Remotes = require(script.Parent.Parent.Remotes)
local TradeService = require(script.Parent.TradeService)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local BagRules = require(Shared:WaitForChild("BagRules")) :: any
local Passes = require(Shared:WaitForChild("Passes")) :: any
local Storage = require(Shared:WaitForChild("Storage")) :: any
local Breeding = require(Shared:WaitForChild("Breeding")) :: any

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
	-- Rodada 12 (Depósito).
	bad = "Pedido inválido.",
	depot_full = "O Depósito está cheio. Venda ou solte slimes de lá.",
	full = "O laboratório está cheio. Libere uma vaga antes de trazer do Depósito.",
	trading = "Esse slime está numa oferta de troca aberta.",
	incubating = "Esse slime está na incubadora.",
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
	elseif action == "deposit" then
		local list = BagRules.cleanList(a, 100)
		local denial = Storage.depositDeny(data, Config, list, Fighters.uids(data), function(uid)
			if Breeding.isIncubating(data, uid) then
				return "incubating"
			end
			if TradeService.isOffered(player, uid) then
				return "trading"
			end
			return nil
		end)
		if denial ~= nil then
			Remotes.push(
				player,
				if denial == "team"
					then "Esse slime está lutando no seu time (acompanhante). Tire do time antes de guardar no Depósito."
					else DENIAL[denial] or "Não foi possível guardar."
			)
			return
		end
		local moved = Storage.deposit(data, list :: { string })
		Remotes.push(player, `{moved} slime(s) guardado(s) no Depósito.`)
	elseif action == "withdraw" then
		local list = BagRules.cleanList(a, 100)
		local denial = Storage.withdrawDeny(data, list)
		if denial ~= nil then
			Remotes.push(player, DENIAL[denial] or "Não foi possível trazer.")
			return
		end
		local moved = Storage.withdraw(data, list :: { string })
		Remotes.push(player, `{moved} slime(s) de volta ao laboratório.`)
	end
end

function BagService.start()
	DataService.onPlayerReleasing(function(player)
		limiter:forget(player)
	end)
	Remotes.event("BagAction").OnServerEvent:Connect(onAction)
end

return BagService
