--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Hud = require(script:WaitForChild("Hud")) :: any
local Locale = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Locale")) :: any

-- Rodada 6: idioma pelo Roblox (pt-BR → pt; outros → en). Dá para trocar em Opções.
Locale.language = Locale.fromLocaleId(Players.LocalPlayer.LocaleId)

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
local simulatePass = remotesFolder:FindFirstChild("SimulatePass")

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
	-- Rodada 6.
	rewards = remote("Rewards"),
	train = remote("Train"),
	-- Rodada 7.
	levelUp = remote("NivelSubiu"),
	travel = remote("Travel"),
	eventAction = remote("EventAction"),
	-- Rodada 8.
	eggAction = remote("EggAction"),
	eggOpened = remote("EggOpened"),
	bagAction = remote("BagAction"),
	sellAction = remote("SellAction"),
	rerollAction = remote("RerollAction"),
	requestPurchase = remote("RequestPurchase"),
	anuncio = remote("Anuncio"),
	-- Rodada 10.
	engajamento = remote("Engajamento"),
	farmAction = remote("FarmAction"),
	capturaFx = remote("CapturaFx"),
	labMelhoria = remote("LabMelhoria"),
	-- Só existe no Studio (o servidor não cria em jogo publicado).
	simulate = if simulate ~= nil and simulate:IsA("RemoteEvent") then simulate else nil,
	simulatePass = if simulatePass ~= nil and simulatePass:IsA("RemoteEvent")
		then simulatePass
		else nil,
})

-- Rodada 8: trajes do personagem de todos os jogadores (atributo "Traje").
require(script:WaitForChild("OutfitVisual")).start()
