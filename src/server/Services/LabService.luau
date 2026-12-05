--!strict

-- Pistola de Vácuo (Tool), prateleira de frascos, time e liberar.
-- O cliente só manda slot e uid; nível, custo e regras ficam aqui.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local RateLimiter = require(script.Parent.RateLimiter)
local Remotes = require(script.Parent.Parent.Remotes)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Constants = require(Shared:WaitForChild("Constants")) :: any
local Shelf = require(Shared:WaitForChild("Shelf")) :: any
local Team = require(Shared:WaitForChild("Team")) :: any
local Inventory = require(Shared:WaitForChild("Inventory")) :: any

local GUN_NAME = "Pistola de Vácuo"
local MAX_UID_LENGTH = 80

local LabService = {}

local labLimiter = RateLimiter.new(Constants.LAB_RATE_LIMIT, Constants.LAB_RATE_WINDOW_SECONDS)

local function buildGun(): Tool
	local tool = Instance.new("Tool")
	tool.Name = GUN_NAME
	tool.ToolTip = "Aspira um slime enfraquecido para um frasco. Gasta uma Carga de Contenção."
	tool.CanBeDropped = false
	tool.RequiresHandle = true

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.35, 0.45, 1.8)
	handle.Color = Color3.fromRGB(46, 56, 72)
	handle.Material = Enum.Material.Metal
	handle.Parent = tool

	local nozzle = Instance.new("Part")
	nozzle.Name = "Bico"
	nozzle.Size = Vector3.new(0.55, 0.55, 0.35)
	nozzle.Color = Color3.fromRGB(126, 224, 164)
	nozzle.Material = Enum.Material.Neon
	nozzle.CanCollide = false
	nozzle.Massless = true
	nozzle.Parent = tool

	local weld = Instance.new("Weld")
	weld.Part0 = handle
	weld.Part1 = nozzle
	weld.C0 = CFrame.new(0, 0, -1)
	weld.Parent = handle
	return tool
end

-- StarterGear devolve a pistola a cada respawn. A mochila só recebe agora
-- se o personagem já existe; antes do spawn o Roblox copia da StarterGear sozinho.
local function giveGun(player: Player)
	local gear = player:FindFirstChild("StarterGear")
	if gear ~= nil and gear:FindFirstChild(GUN_NAME) == nil then
		buildGun().Parent = gear
	end
	local character = player.Character
	local backpack = player:FindFirstChild("Backpack")
	if character == nil or backpack == nil then
		return
	end
	if backpack:FindFirstChild(GUN_NAME) == nil and character:FindFirstChild(GUN_NAME) == nil then
		buildGun().Parent = backpack
	end
end

local function activeData(player: Player): any?
	if not labLimiter:allow(player, os.clock()) then
		Remotes.push(player, "Calma! Espere um instante.")
		return nil
	end
	local profile = DataService.getProfile(player)
	if profile == nil or not profile:IsActive() then
		return nil
	end
	return profile.Data
end

local function displayName(slime: any): string
	local definition = if slime ~= nil then Config.slimesById[slime.slimeId] else nil
	return if definition ~= nil then definition.displayName else "Slime"
end

local function upgradeGun(player: Player)
	local data = activeData(player)
	if data == nil then
		return
	end
	local level = if type(data.gunLevel) == "number" then data.gunLevel else Config.Gun.startLevel
	if level >= Config.Gun.maxLevel then
		Remotes.push(player, "A pistola já está no nível máximo.")
		return
	end
	local cost = Shelf.gunUpgradeCost(level, Config.Gun)
	if data.coins < cost then
		Remotes.push(player, "Moedas insuficientes para melhorar a pistola.")
		return
	end
	data.coins -= cost
	data.gunLevel = level + 1
	Remotes.push(player, `Pistola de Vácuo nível {data.gunLevel}.`)
end

local function upgradeShelf(player: Player)
	local data = activeData(player)
	if data == nil then
		return
	end
	if data.shelfSlots >= Config.Showcase.maxSlots then
		Remotes.push(player, "A prateleira já está no máximo.")
		return
	end
	local cost = Shelf.upgradeCost(data.shelfSlots, Config.Showcase)
	if data.coins < cost then
		Remotes.push(player, "Moedas insuficientes para ampliar a prateleira.")
		return
	end
	data.coins -= cost
	data.shelfSlots += 1
	table.insert(data.shelf, "")
	Remotes.push(player, `Prateleira com {data.shelfSlots} frascos.`)
end

local SHELF_DENIAL: { [string]: string } = {
	bad_slot = "Esse lugar da prateleira não existe.",
	missing = "Esse slime não está no laboratório.",
	not_in_flask = "Só slimes num frasco podem ir para a prateleira.",
	duplicate = "Esse frasco já está exposto.",
}

local function setShelf(player: Player, slotIndex: any, uid: any)
	if type(slotIndex) ~= "number" or type(uid) ~= "string" or #uid > MAX_UID_LENGTH then
		return
	end
	local data = activeData(player)
	if data == nil then
		return
	end
	local denial = Shelf.deny(data, slotIndex, uid)
	if denial ~= nil then
		Remotes.push(player, SHELF_DENIAL[denial] or "Não foi possível mexer na prateleira.")
		return
	end
	data.shelf[slotIndex] = uid
	Remotes.push(player, if uid == "" then "Frasco guardado." else "Frasco exposto na prateleira.")
end

local function setTeam(player: Player, uid: any)
	if type(uid) ~= "string" or #uid > MAX_UID_LENGTH then
		return
	end
	local data = activeData(player)
	if data == nil then
		return
	end
	local size = Config.Combat.teamSize
	local denial, added = Team.toggle(data, uid, size)
	if denial == "full" then
		Remotes.push(player, `O time já tem {size} slimes. Tire um antes.`)
		return
	end
	if denial ~= nil then
		Remotes.push(player, "Esse slime não está no laboratório.")
		return
	end
	local slime = data.inventory[Inventory.indexOf(data.inventory, uid) or 0]
	local name = displayName(slime)
	Remotes.push(player, if added then `{name} entrou no time.` else `{name} saiu do time.`)
end

local function releaseSlime(player: Player, uid: any)
	if type(uid) ~= "string" or #uid > MAX_UID_LENGTH then
		return
	end
	local data = activeData(player)
	if data == nil then
		return
	end
	local denial, removed = Inventory.release(data, uid)
	if denial == "last_slime" then
		Remotes.push(player, "Você precisa manter pelo menos um slime.")
		return
	end
	if denial ~= nil then
		Remotes.push(player, "Esse slime não está no laboratório.")
		return
	end
	Remotes.push(player, `{displayName(removed)} foi liberado na natureza.`)
end

function LabService.start()
	DataService.onPlayerReady(function(player)
		giveGun(player)
	end)
	DataService.onPlayerReleasing(function(player)
		labLimiter:forget(player)
	end)

	Remotes.event("UpgradeGun").OnServerEvent:Connect(upgradeGun)
	Remotes.event("UpgradeShelf").OnServerEvent:Connect(upgradeShelf)
	Remotes.event("SetShelf").OnServerEvent:Connect(setShelf)
	Remotes.event("SetTeam").OnServerEvent:Connect(setTeam)
	Remotes.event("ReleaseSlime").OnServerEvent:Connect(releaseSlime)
end

return LabService
