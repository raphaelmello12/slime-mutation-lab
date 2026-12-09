--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Constants = require(Shared:WaitForChild("Constants")) :: any
local ValidateConfig = require(Shared:WaitForChild("ValidateConfig")) :: any

local Locale = require(Shared:WaitForChild("Locale")) :: any

-- Rodada 6: LocalizationTable pt-BR → en com todas as chaves do Locale (a mesma
-- lista sai em CSV por `lune run tools/export_localization` para o Creator Hub).
do
	local LocalizationService = game:GetService("LocalizationService")
	local existing = LocalizationService:FindFirstChild("SlimeLabTextos")
	local localizationTable = if existing ~= nil and existing:IsA("LocalizationTable")
		then existing
		else Instance.new("LocalizationTable")
	localizationTable.Name = "SlimeLabTextos"
	localizationTable.SourceLocaleId = "pt-br"
	local ok, err = pcall(function()
		localizationTable:SetEntries(Locale.entries())
	end)
	if not ok then
		warn(`[Slime Mutation Lab] LocalizationTable: {tostring(err)}`)
	end
	localizationTable.Parent = LocalizationService
end

-- Rodada 9 (auditoria S6): códigos promocionais só existem na cópia do servidor.
Config.Monetization.codes = require(script.CodesList)

local problems = ValidateConfig.collect(Config)
if #problems > 0 then
	error("[Slime Mutation Lab] Config inválida:\n- " .. table.concat(problems, "\n- "))
end

local DataService = require(script.Services.DataService)
local IncomeService = require(script.Services.IncomeService)
local HatchService = require(script.Services.HatchService)
local BattleService = require(script.Services.BattleService)
local LabService = require(script.Services.LabService)
local ReceiptService = require(script.Services.ReceiptService)
local WorldService = require(script.Services.WorldService)
local TutorialService = require(script.Services.TutorialService)
local CosmeticService = require(script.Services.CosmeticService)
local CosmeticShopService = require(script.Services.CosmeticShopService)
local FusionService = require(script.Services.FusionService)
local StudioDebug = require(script.Services.StudioDebug)
local EventService = require(script.Services.EventService)
local NicknameService = require(script.Services.NicknameService)
local BreedingService = require(script.Services.BreedingService)
local TradeService = require(script.Services.TradeService)
local RateLimiter = require(script.Services.RateLimiter)
local Analytics = require(script.Services.Analytics)
local RewardService = require(script.Services.RewardService)
local TrainingService = require(script.Services.TrainingService)
local TrainerService = require(script.Services.TrainerService)
local PassService = require(script.Services.PassService)
local LeaderboardService = require(script.Services.LeaderboardService)
local LevelService = require(script.Services.LevelService)
local TravelService = require(script.Services.TravelService)
local SeasonalService = require(script.Services.SeasonalService)
local PolicyGate = require(script.Services.PolicyGate)
local EggService = require(script.Services.EggService)
local BagService = require(script.Services.BagService)
local SellService = require(script.Services.SellService)
local RerollService = require(script.Services.RerollService)
local PurchaseGate = require(script.Services.PurchaseGate)
local AnnounceService = require(script.Services.AnnounceService)
local ZoneGuard = require(script.Services.ZoneGuard)
local EngagementService = require(script.Services.EngagementService)
local FarmService = require(script.Services.FarmService)
local UpgradeService = require(script.Services.UpgradeService)
local Remotes = require(script.Remotes)

Remotes.start()
-- ProcessReceipt primeiro: o Roblox pode reenviar recibos assim que o servidor sobe.
ReceiptService.start()
ReceiptService.setTrainingHandler(TrainingService.onCreditGranted)
Analytics.start()
EventService.start()
WorldService.start()
WorldService.startWildManager()
BattleService.start()
LabService.start()
TutorialService.start()
CosmeticService.start()
CosmeticShopService.start()
FusionService.start()
ReceiptService.setFusionHandler(FusionService.onCreditGranted)
NicknameService.start()
BreedingService.start()
TradeService.start()
-- Rodada 6.
RewardService.start()
TrainingService.start()
TrainerService.start()
PassService.start()
LeaderboardService.start()
-- Rodada 7.
LevelService.start()
TravelService.start()
SeasonalService.start()
-- Rodada 8.
PolicyGate.setLoadedHandler(function(player)
	Remotes.push(player)
end)
PolicyGate.start()
AnnounceService.start()
EggService.setAnnounceHandler(AnnounceService.announce)
BreedingService.setAnnounceHandler(AnnounceService.announce)
EggService.start()
BagService.start()
SellService.start()
RerollService.start()
PurchaseGate.start()
ReceiptService.setRerollHandler(RerollService.onCreditGranted)
ReceiptService.setDirectSlimeHandler(PurchaseGate.onDirectSlimeCredit)
-- Rodada 9: barreira física das zonas travadas + conferência de posição.
ZoneGuard.start()
-- Rodada 10: convite/Premium/favorito/notificações e Modo Laboratório (farm AFK).
EngagementService.start()
FarmService.start()
UpgradeService.start()
StudioDebug.start()

DataService.onPlayerReady(function(player)
	local profile = DataService.getProfile(player)
	if profile ~= nil and profile.Data.tutorialDone ~= true then
		Remotes.push(
			player,
			"Bem-vindo, cientista! Vá até a incubadora e escolha o elemento do seu primeiro slime."
		)
	else
		local pending = if profile ~= nil then profile.Data.flaskPending or 0 else 0
		if pending > 0 then
			Remotes.push(
				player,
				`Bem-vindo de volta! Seus frascos renderam {pending} moedas enquanto você estava fora. Clique em Coletar.`
			)
		else
			Remotes.push(player, "Bem-vindo de volta ao laboratório.")
		end
	end
end)

local stateLimiter =
	RateLimiter.new(Constants.STATE_RATE_LIMIT, Constants.STATE_RATE_WINDOW_SECONDS)
Remotes.requestStateEvent().OnServerEvent:Connect(function(player: Player)
	if stateLimiter:allow(player, os.clock()) then
		Remotes.push(player, nil)
	end
end)
DataService.onPlayerReleasing(function(player)
	stateLimiter:forget(player)
end)
-- Rodada 9 (auditoria B7): esquece o jogador em todos os limitadores, mesmo se o
-- perfil nunca carregou (o onPlayerReleasing só dispara com sessão aberta).
game:GetService("Players").PlayerRemoving:Connect(function(player)
	task.delay(5, RateLimiter.forgetAll, player)
end)

IncomeService.start()
HatchService.start()

-- Pode ceder a thread enquanto o ProfileStore descobre se o DataStore responde.
DataService.prepareStore()
DataService.bindPlayers()

print("[Slime Mutation Lab] Servidor pronto.")
