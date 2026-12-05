--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Hud = require(script:WaitForChild("Hud")) :: any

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

-- "State" é o último remote criado pelo servidor; depois dele os outros já existem.
local stateRemote = remote("State")
local simulate = remotesFolder:FindFirstChild("SimulatePurchase")

Hud.mount({
	hatch = remote("HatchEgg"),
	requestState = remote("RequestState"),
	state = stateRemote,
	capture = remote("AttemptCapture"),
	buyCharge = remote("BuyCharge"),
	upgradeGun = remote("UpgradeGun"),
	upgradeShelf = remote("UpgradeShelf"),
	setShelf = remote("SetShelf"),
	setTeam = remote("SetTeam"),
	release = remote("ReleaseSlime"),
	battle = remote("Battle"),
	flee = remote("FleeBattle"),
	tutorialHatch = remote("TutorialHatch"),
	buyCosmetic = remote("BuyCosmetic"),
	equipCosmetic = remote("EquipCosmetic"),
	fuse = remote("Fuse"),
	cancelFusion = remote("CancelFusion"),
	setNickname = remote("SetNickname"),
	collectFlasks = remote("CollectFlasks"),
	incubator = remote("Incubator"),
	tradeAction = remote("TradeAction"),
	tradeState = remote("TradeState"),
	-- Só existe no Studio (o servidor não cria em jogo publicado).
	simulate = if simulate ~= nil and simulate:IsA("RemoteEvent") then simulate else nil,
})
