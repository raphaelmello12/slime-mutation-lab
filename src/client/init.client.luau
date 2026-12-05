--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local function requireChild(parent: Instance, name: string): any
	local child = parent:WaitForChild(name)
	if not child:IsA("ModuleScript") then
		error(`"{name}" não é um ModuleScript`, 2)
	end
	return require(child)
end

local Hud = requireChild(script, "Hud")

local remotesFolder = ReplicatedStorage:WaitForChild("Remotes", 30)
if remotesFolder == nil or not remotesFolder:IsA("Folder") then
	error("Pasta Remotes não apareceu. O servidor subiu?")
end

local function remote(name: string): RemoteEvent
	local event = remotesFolder:WaitForChild(name, 30)
	if event == nil or not event:IsA("RemoteEvent") then
		error(`Remote "{name}" não apareceu`)
	end
	return event
end

Hud.mount({
	hatch = remote("HatchEgg"),
	requestState = remote("RequestState"),
	state = remote("State"),
	battle = remote("StartEncounter"),
	capture = remote("AttemptCapture"),
	buyCharge = remote("BuyCharge"),
	upgradeGun = remote("UpgradeGun"),
	upgradeShelf = remote("UpgradeShelf"),
	setShelf = remote("SetShelf"),
})
