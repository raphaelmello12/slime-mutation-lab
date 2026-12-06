--!strict

-- Rodada 6: Estação de Treino no laboratório. Sobe o IV de 1 atributo por vez.
--   Moedas: +3 por sessão, custo crescente, recarga e limite diário (UTC), até 90%.
--   Robux:  produto "treino_turbo" (+10, sem espera), também só até 90%.
-- Remote "Train"(ação, uid, atributo):
--   "coins"  treina com moedas
--   "turbo"  usa um crédito Treino Turbo já comprado; sem crédito, guarda o pedido
--            (pendingTraining) e o cliente abre a compra. O ReceiptService chama
--            `onCreditGranted` depois do recibo salvo e o treino pendente roda.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Build = require(script.Parent.Build)
local DataService = require(script.Parent.DataService)
local Economy = require(script.Parent.Economy)
local Progress = require(script.Parent.Progress)
local RateLimiter = require(script.Parent.RateLimiter)
local TradeService = require(script.Parent.TradeService)
local WorldService = require(script.Parent.WorldService)
local Remotes = require(script.Parent.Parent.Remotes)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Constants = require(Shared:WaitForChild("Constants")) :: any
local Inventory = require(Shared:WaitForChild("Inventory")) :: any
local Potential = require(Shared:WaitForChild("Potential")) :: any
local WorldLayout = require(Shared:WaitForChild("WorldLayout")) :: any

local TrainingService = {}

local limiter = RateLimiter.new(Constants.LAB_RATE_LIMIT, Constants.LAB_RATE_WINDOW_SECONDS)
local PENDING_SECONDS = 10 * 60
-- Anti-exploit: só treina perto da estação (o painel abre de qualquer lugar para ver os IVs).
local STATION_RANGE = 18

local function stationPosition(): Vector3
	local spot = WorldLayout.lab.trainingStation or { -7, 0, -13 }
	return Vector3.new(spot[1], WorldLayout.groundTop or 0.1, spot[3])
end

local function nearStation(player: Player): boolean
	local character = player.Character
	local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
	if root == nil or not root:IsA("BasePart") then
		return false
	end
	local offset = root.Position - stationPosition()
	return Vector3.new(offset.X, 0, offset.Z).Magnitude <= STATION_RANGE
end

local DENIAL: { [string]: string } = {
	bad_stat = "Escolha um atributo.",
	capped = "Esse atributo já está em 90% ou mais. Acima disso, só captura ou Incubadora de Mutação.",
	cooldown = "A estação está esfriando. Espere a recarga para treinar com moedas.",
	daily_limit = "Limite de treinos com moedas de hoje atingido. Volta à 00:00 UTC (ou use Treino Turbo).",
	coins = "Moedas insuficientes para treinar.",
	missing = "Escolha um slime seu.",
	incubating = "Esse slime está na incubadora.",
}

local function activeData(player: Player): any?
	local profile = DataService.getProfile(player)
	if profile == nil or not profile:IsActive() then
		return nil
	end
	return profile.Data
end

local function findSlime(data: any, uid: any): any?
	if type(uid) ~= "string" or #uid > 80 then
		return nil
	end
	local index = Inventory.indexOf(data.inventory, uid)
	return if index ~= nil then data.inventory[index] else nil
end

local function statName(stat: string): string
	return Config.Potential.names[stat] or stat
end

local function trainWith(player: Player, data: any, slime: any, stat: string, mode: string): boolean
	local definition = Config.slimesById[slime.slimeId]
	local coinsBefore = data.coins
	local denial, gained =
		Potential.train(Config, data, slime, definition.rarityId, stat, os.time(), mode)
	if denial ~= nil then
		Remotes.push(player, DENIAL[denial] or "Não foi possível treinar.")
		return false
	end
	if mode == "coins" then
		Economy.spent(player, data, coinsBefore - data.coins, `treino_{stat}`, "Gameplay")
	end
	Progress.record(player, "train", { stat = stat, gained = gained, mode = mode })
	local ivs = Potential.of(slime)
	Remotes.push(
		player,
		`Treino concluído: {definition.displayName} +{gained}% em {statName(stat)} (agora {ivs[stat]}%).`
	)
	TradeService.touch(player, slime.uid)
	return true
end

local function useTurbo(player: Player, data: any, slime: any, stat: string): boolean
	local credits = if type(data.trainingCredits) == "number" then data.trainingCredits else 0
	if credits <= 0 then
		return false
	end
	if trainWith(player, data, slime, stat, "robux") then
		data.trainingCredits = credits - 1
	end
	return true
end

local function onAction(player: Player, action: any, uid: any, stat: any)
	if not limiter:allow(player, os.clock()) then
		return
	end
	local data = activeData(player)
	if data == nil or type(action) ~= "string" then
		return
	end
	local slime = findSlime(data, uid)
	if slime == nil then
		Remotes.push(player, DENIAL.missing)
		return
	end
	if not Potential.isStat(stat) then
		Remotes.push(player, DENIAL.bad_stat)
		return
	end
	if not nearStation(player) then
		Remotes.push(player, "Vá até a Estação de Treino no laboratório para treinar.")
		return
	end
	if action == "coins" then
		trainWith(player, data, slime, stat, "coins")
	elseif action == "turbo" then
		if not useTurbo(player, data, slime, stat) then
			if Potential.of(slime)[stat] >= Potential.trainCap(Config) then
				Remotes.push(player, DENIAL.capped)
				return
			end
			-- Sem crédito: guarda o pedido e o cliente abre a compra do produto.
			data.pendingTraining = { uid = slime.uid, stat = stat, at = os.time() }
			Remotes.push(player, "Abrindo a compra do Treino Turbo...")
		end
	else
		return
	end
	Remotes.push(player, nil)
end

-- Depois do recibo do Treino Turbo salvo: roda o treino pendente (se ainda vale).
function TrainingService.onCreditGranted(player: Player)
	local data = activeData(player)
	if data == nil then
		return
	end
	local pending = data.pendingTraining
	data.pendingTraining = nil
	if type(pending) ~= "table" or os.time() - (pending.at or 0) > PENDING_SECONDS then
		Remotes.push(player, "Treino Turbo guardado. Use na Estação de Treino.")
		return
	end
	local slime = findSlime(data, pending.uid)
	if slime == nil or not useTurbo(player, data, slime, pending.stat) then
		Remotes.push(player, "Treino Turbo guardado. Use na Estação de Treino.")
	end
	Remotes.push(player, nil)
end

local function buildStation()
	local folder = WorldService.folder()
	local lab = if folder ~= nil then folder:FindFirstChild("Laboratorio") else nil
	if lab == nil then
		return
	end
	local at = stationPosition()
	local base = Build.block(
		lab,
		"EstacaoTreino",
		Vector3.new(5, 1.2, 4),
		CFrame.new(at + Vector3.new(0, 0.6, 0)),
		Color3.fromRGB(70, 80, 110),
		Enum.Material.Metal
	)
	-- Esteira e um haltere de gelatina.
	Build.decor(
		Build.block(
			lab,
			"Esteira",
			Vector3.new(4, 0.2, 2.4),
			CFrame.new(at + Vector3.new(0, 1.3, 0)),
			Color3.fromRGB(40, 40, 50),
			Enum.Material.Fabric
		)
	)
	for _, x in { -1.2, 1.2 } do
		local weight = Build.block(
			lab,
			"Peso",
			Vector3.new(1, 1, 1),
			CFrame.new(at + Vector3.new(x, 2.6, 1.4)),
			Color3.fromRGB(126, 224, 164),
			Enum.Material.Glass
		)
		weight.Shape = Enum.PartType.Ball
		Build.decor(weight)
	end
	Build.decor(
		Build.block(
			lab,
			"Barra",
			Vector3.new(2.4, 0.2, 0.2),
			CFrame.new(at + Vector3.new(0, 2.6, 1.4)),
			Color3.fromRGB(200, 200, 210),
			Enum.Material.Metal
		)
	)
	Build.prompt(base, "Treinar slimes", "Estação de Treino (IV)", "treino")
	local label = Build.billboard(
		lab,
		"PlacaTreino",
		at + Vector3.new(0, 6, 0),
		UDim2.fromOffset(300, 56),
		Color3.fromRGB(160, 255, 190),
		60
	)
	label.Text = "Estação de Treino · Potencial"
end

function TrainingService.start()
	Remotes.event("Train").OnServerEvent:Connect(onAction)
	DataService.onPlayerReleasing(function(player)
		limiter:forget(player)
	end)
	task.spawn(function()
		local deadline = os.clock() + 30
		while WorldService.folder() == nil and os.clock() < deadline do
			task.wait(0.5)
		end
		buildStation()
	end)
end

return TrainingService
