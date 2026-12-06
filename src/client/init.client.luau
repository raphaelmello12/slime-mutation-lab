--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Hud = require(script:WaitForChild("Hud")) :: any
local Locale = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Locale")) :: any

-- Rodada 6: idioma pelo Roblox (pt-BR → pt; outros → en). Dá para trocar em Opções.
Locale.language = Locale.fromLocaleId(Players.LocalPlayer.LocaleId)

-- Rodada 10 (UI mobile): o layout é de tela deitada. Com "Sensor" o celular em pé
-- virava retrato e a barra de cima (640 px) passava da tela.
local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
playerGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor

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

-- Rodada 10 (parte 2): erros dos scripts do cliente vão para o Analytics (o
-- servidor agrupa e limita; no Studio não envia nada).
do
	local telemetry = remotesFolder:WaitForChild("Telemetria", 30)
	local sent = 0
	if telemetry ~= nil and telemetry:IsA("RemoteEvent") then
		game:GetService("ScriptContext").Error:Connect(function(message: string)
			sent += 1
			if sent <= 10 then
				telemetry:FireServer({ kind = "erro", message = string.sub(message, 1, 300) })
			end
		end)
	end
end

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
	telemetria = remote("Telemetria"),
	labMelhoria = remote("LabMelhoria"),
	-- Rodada 12.
	pistola = remote("Pistola"),
	inventarioCheio = remote("InventarioCheio"),
	dicaVista = remote("DicaVista"),
	zonaLiberada = remote("ZonaLiberada"),
	raroNoBioma = remote("RaroNoBioma"),
	-- Só existe no Studio (o servidor não cria em jogo publicado).
	simulate = if simulate ~= nil and simulate:IsA("RemoteEvent") then simulate else nil,
	simulatePass = if simulatePass ~= nil and simulatePass:IsA("RemoteEvent")
		then simulatePass
		else nil,
})

-- Rodada 8: trajes do personagem de todos os jogadores (atributo "Traje").
require(script:WaitForChild("OutfitVisual")).start()
