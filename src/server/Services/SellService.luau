--!strict

-- Rodada 8 (parte 0.8): venda de slimes ao NPC Comprador. Regras em
-- shared/SellRules (o cliente calcula a cotação com a mesma fórmula).
-- Remote "SellAction"("sell", {uids}, {confirmLast = bool, confirmWarn = bool}).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local RateLimiter = require(script.Parent.RateLimiter)
local Economy = require(script.Parent.Economy)
local Fighters = require(script.Parent.Fighters)
local LabProps = require(script.Parent.LabProps)
local Remotes = require(script.Parent.Parent.Remotes)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local CosmeticRules = require(Shared:WaitForChild("CosmeticRules")) :: any
local SellRules = require(Shared:WaitForChild("SellRules")) :: any

local SellService = {}

local limiter = RateLimiter.new(3, 2)

local DENIAL: { [string]: string } = {
	empty = "Escolha slimes para vender.",
	too_many = "Venda no máximo 200 de uma vez.",
	duplicate = "Pedido inválido.",
	missing = "Esse slime não é seu.",
	favorite = "Favoritos nunca são vendidos.",
	locked = "Slime com cadeado nunca é vendido.",
	team = "Acompanhantes equipados não podem ser vendidos.",
	trade_lock = "Slime comprado com Robux só pode ser vendido 24 h depois da compra.",
	last_slime = "Você precisa ficar com pelo menos 1 slime.",
	confirm_last = "Confirme: isso vende o último exemplar de uma espécie.",
	confirm_warn = "Confirme: há slimes valiosos (Épico+, aura ou IV alto) na venda.",
}

local function sell(player: Player, uids: any, options: any)
	if not limiter:allow(player, os.clock()) then
		return
	end
	local profile = DataService.getProfile(player)
	if profile == nil or not profile:IsActive() then
		return
	end
	if type(uids) ~= "table" or #uids > Config.Selling.maxBulk then
		Remotes.push(player, DENIAL.too_many)
		return
	end
	local clean = {}
	for _, uid in uids do
		if type(uid) ~= "string" or #uid > 80 then
			return
		end
		table.insert(clean, uid)
	end
	local flags = if type(options) == "table" then options else {}
	local data = profile.Data
	local denial, total = SellRules.sell(data, Config, clean, os.time(), {
		confirmLast = flags.confirmLast == true,
		confirmWarn = flags.confirmWarn == true,
		fighters = Fighters.uids(data),
	})
	if denial ~= nil then
		Remotes.push(player, DENIAL[denial] or "Não foi possível vender.")
		return
	end
	Economy.earned(player, data, total, "venda_slime", "Gameplay")
	-- Rodada 11: tira do save os cosméticos equipados em slimes que saíram.
	CosmeticRules.prune(data, Config)
	Remotes.push(player, `Vendido: {#clean} slime(s) por {total} moedas.`)
end

function SellService.start()
	LabProps.buildBuyer()
	-- Rodada 13: Vendedor de Cargas (moedas) perto do spawn.
	LabProps.buildChargeVendor()
	DataService.onPlayerReleasing(function(player)
		limiter:forget(player)
	end)
	Remotes.event("SellAction").OnServerEvent
		:Connect(function(player: Player, action: any, uids: any, options: any)
			if action == "sell" then
				sell(player, uids, options)
			end
		end)
end

return SellService
