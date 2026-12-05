--!strict

-- Pistola de Vácuo (Tool) e prateleira de frascos. O cliente não escolhe o nível.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local Remotes = require(script.Parent.Parent.Remotes)
local Shelf = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Shelf"))
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any

local GUN_NAME = "Pistola de Vácuo"

local LabService = {}

local function buildGun(): Tool
	local tool = Instance.new("Tool")
	tool.Name = GUN_NAME
	tool.ToolTip = "Aspira um slime enfraquecido para um frasco. Use uma Carga de Contenção."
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

local function giveGun(player: Player)
	local function place(container: Instance?)
		if container == nil or container:FindFirstChild(GUN_NAME) ~= nil then
			return
		end
		buildGun().Parent = container
	end
	place(player:FindFirstChild("Backpack"))
	place(player:FindFirstChild("StarterGear"))
end

local function ensureShelf(data: any)
	if type(data.shelf) ~= "table" then
		data.shelf = {}
	end
	local slots = data.shelfSlots
	if type(slots) ~= "number" then
		slots = Config.Showcase.baseSlots
		data.shelfSlots = slots
	end
	while #data.shelf < slots do
		table.insert(data.shelf, "")
	end
end

local function onCharacter(player: Player)
	local backpack = player:WaitForChild("Backpack", 10)
	if backpack == nil then
		return
	end
	giveGun(player)
end

function LabService.start()
	local function arm(player: Player)
		player.CharacterAdded:Connect(function()
			onCharacter(player)
		end)
		if player.Character ~= nil then
			task.spawn(onCharacter, player)
		end
	end

	Players.PlayerAdded:Connect(arm)
	for _, player in Players:GetPlayers() do
		arm(player)
	end

	DataService.onPlayerReady(function(player)
		local profile = DataService.getProfile(player)
		if profile ~= nil then
			ensureShelf(profile.Data)
		end
		giveGun(player)
	end)

	Remotes.event("UpgradeGun").OnServerEvent:Connect(function(player: Player)
		local profile = DataService.getProfile(player)
		if profile == nil or not profile:IsActive() then
			return
		end
		local data = profile.Data
		local level = if type(data.gunLevel) == "number"
			then data.gunLevel
			else Config.Gun.startLevel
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
	end)

	Remotes.event("UpgradeShelf").OnServerEvent:Connect(function(player: Player)
		local profile = DataService.getProfile(player)
		if profile == nil or not profile:IsActive() then
			return
		end
		local data = profile.Data
		ensureShelf(data)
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
	end)

	Remotes.event("SetShelf").OnServerEvent
		:Connect(function(player: Player, slotIndex: any, uid: any)
			if type(slotIndex) ~= "number" or type(uid) ~= "string" or #uid > 80 then
				return
			end
			local profile = DataService.getProfile(player)
			if profile == nil or not profile:IsActive() then
				return
			end
			local data = profile.Data
			ensureShelf(data)
			local denial = Shelf.deny(data, slotIndex, uid)
			if denial == "bad_slot" then
				Remotes.push(player, "Esse lugar da prateleira não existe.")
				return
			end
			if denial == "missing" then
				Remotes.push(player, "Esse slime não está no laboratório.")
				return
			end
			if denial == "not_in_flask" then
				Remotes.push(player, "Só slimes num frasco podem ir para a prateleira.")
				return
			end
			if denial == "duplicate" then
				Remotes.push(player, "Esse frasco já está exposto.")
				return
			end
			data.shelf[slotIndex] = uid
			Remotes.push(
				player,
				if uid == ""
					then "Frasco retirado da prateleira."
					else "Frasco colocado na prateleira."
			)
		end)
end

return LabService
