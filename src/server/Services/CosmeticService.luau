--!strict

-- Ateliê de cosméticos: comprar com moedas e equipar por slot.
-- Itens de Robux chegam pelo ReceiptService (Receipts.apply → cosmeticIds).
-- Cosmético é só visual: nada aqui toca em atributo, renda ou captura.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local RateLimiter = require(script.Parent.RateLimiter)
local Remotes = require(script.Parent.Parent.Remotes)
local Economy = require(script.Parent.Economy)
local CosmeticShopService = require(script.Parent.CosmeticShopService)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Constants = require(Shared:WaitForChild("Constants")) :: any
local CosmeticRules = require(Shared:WaitForChild("CosmeticRules")) :: any
local CosmeticShop = require(Shared:WaitForChild("CosmeticShop")) :: any

local CosmeticService = {}

local limiter = RateLimiter.new(Constants.LAB_RATE_LIMIT, Constants.LAB_RATE_WINDOW_SECONDS)

local BUY_DENIAL: { [string]: string } = {
	unknown = "Esse item não existe.",
	owned = "Você já tem esse item.",
	not_for_coins = "Esse item não se compra com moedas.",
	not_enough_coins = "Moedas insuficientes.",
	off_season = "Fora de temporada: esse item volta no próximo evento.",
}

local EQUIP_DENIAL: { [string]: string } = {
	missing_slime = "Esse slime não está no laboratório.",
	bad_slot = "Lugar inválido.",
	unknown = "Esse item não existe.",
	not_owned = "Você ainda não tem esse item.",
	wrong_slot = "Esse item não vai nesse lugar.",
}

local function dataOf(player: Player): any?
	if not limiter:allow(player, os.clock()) then
		Remotes.push(player, "Calma! Espere um instante.")
		return nil
	end
	local profile = DataService.getProfile(player)
	if profile == nil or not profile:IsActive() then
		return nil
	end
	return profile.Data
end

local function buy(player: Player, cosmeticId: any)
	if type(cosmeticId) ~= "string" or #cosmeticId > 64 then
		return
	end
	local data = dataOf(player)
	if data == nil then
		return
	end
	-- Rodada 8: mesma regra do Ateliê 2.0 (temporada e desconto da loja do dia).
	local now = os.time()
	local denial = CosmeticShop.buyDeny(data, Config, cosmeticId, now, CosmeticShopService.forced())
	if denial ~= nil then
		Remotes.push(player, BUY_DENIAL[denial] or "Não foi possível comprar.")
		return
	end
	local price = CosmeticShop.buy(data, Config, cosmeticId, now)
	local item = Config.cosmeticsById[cosmeticId]
	Economy.spent(player, data, price, cosmeticId, "Shop")
	Remotes.push(
		player,
		`Comprado: {item.displayName}. Equipe num slime pela Bolsa ou pelo Ateliê.`
	)
	-- Rodada 11: o Ateliê aberto continuava mostrando "Comprar" no item.
	CosmeticShopService.sendState(player)
end

local function equip(player: Player, uid: any, slot: any, cosmeticId: any)
	if type(uid) ~= "string" or #uid > 80 or type(cosmeticId) ~= "string" or #cosmeticId > 64 then
		return
	end
	local data = dataOf(player)
	if data == nil then
		return
	end
	local denial = CosmeticRules.equipDeny(data, Config, uid, slot, cosmeticId)
	if denial ~= nil then
		Remotes.push(player, EQUIP_DENIAL[denial] or "Não foi possível equipar.")
		return
	end
	CosmeticRules.equip(data, uid, slot, cosmeticId)
	CosmeticShopService.sendState(player)
	if cosmeticId == "" then
		Remotes.push(player, "Item guardado.")
	else
		Remotes.push(player, `{Config.cosmeticsById[cosmeticId].displayName} equipado.`)
	end
end

function CosmeticService.start()
	DataService.onPlayerReleasing(function(player)
		limiter:forget(player)
	end)
	Remotes.event("BuyCosmetic").OnServerEvent:Connect(buy)
	Remotes.event("EquipCosmetic").OnServerEvent:Connect(equip)
end

return CosmeticService
