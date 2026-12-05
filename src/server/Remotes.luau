--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.Services.DataService)
local Snapshot = require(script.Parent.Snapshot)
local Luck = require(script.Parent.Services.Luck)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any

local Remotes = {}

local stateEvent: RemoteEvent? = nil
local pendingProvider: (Player) -> any = function(_player: Player): any
	return nil
end

function Remotes.setPendingProvider(provider: (Player) -> any)
	pendingProvider = provider
end

local function ensureFolder(): Folder
	local existing = ReplicatedStorage:FindFirstChild("Remotes")
	if existing ~= nil and existing:IsA("Folder") then
		return existing
	end
	if existing ~= nil then
		existing:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Remotes"
	folder.Parent = ReplicatedStorage
	return folder
end

local function ensureEvent(folder: Folder, name: string): RemoteEvent
	local existing = folder:FindFirstChild(name)
	if existing ~= nil and existing:IsA("RemoteEvent") then
		return existing
	end
	if existing ~= nil then
		existing:Destroy()
	end
	local event = Instance.new("RemoteEvent")
	event.Name = name
	event.Parent = folder
	return event
end

function Remotes.hatchEvent(): RemoteEvent
	local folder = ReplicatedStorage:WaitForChild("Remotes")
	local event = folder:WaitForChild("HatchEgg")
	if not event:IsA("RemoteEvent") then
		error("HatchEgg não é RemoteEvent")
	end
	return event
end

function Remotes.event(name: string): RemoteEvent
	local folder = ReplicatedStorage:WaitForChild("Remotes")
	local event = folder:WaitForChild(name)
	if not event:IsA("RemoteEvent") then
		error(`{name} não é RemoteEvent`)
	end
	return event
end

function Remotes.requestStateEvent(): RemoteEvent
	local folder = ReplicatedStorage:WaitForChild("Remotes")
	local event = folder:WaitForChild("RequestState")
	if not event:IsA("RemoteEvent") then
		error("RequestState não é RemoteEvent")
	end
	return event
end

function Remotes.push(player: Player, message: string?)
	local event = stateEvent
	if event == nil or player.Parent == nil then
		return
	end
	local profile = DataService.getProfile(player)
	if profile == nil or not profile:IsActive() then
		return
	end
	event:FireClient(player, {
		message = message or "",
		state = Snapshot.build(
			profile.Data,
			Config,
			Luck.multiplier(player),
			pendingProvider(player)
		),
	})
end

function Remotes.start()
	local folder = ensureFolder()
	ensureEvent(folder, "HatchEgg")
	ensureEvent(folder, "RequestState")
	ensureEvent(folder, "StartEncounter")
	ensureEvent(folder, "AttemptCapture")
	ensureEvent(folder, "BuyCharge")
	ensureEvent(folder, "UpgradeGun")
	ensureEvent(folder, "UpgradeShelf")
	ensureEvent(folder, "SetShelf")
	stateEvent = ensureEvent(folder, "State")
end

return Remotes
