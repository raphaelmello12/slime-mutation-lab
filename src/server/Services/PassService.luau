--!strict

-- Rodada 6: gamepasses (Config/Monetization.gamePasses).
-- - Ao entrar: UserOwnsGamePassAsync para cada passe com id > 0; o resultado fica
--   no perfil (data.passes) e os bônus permanentes são aplicados uma vez (Passes.grant).
-- - PromptGamePassPurchaseFinished: compra concluída → aplica na hora.
-- - VIP: atributo "VIP" no jogador (placa de nome), +10% de moedas e a Sala VIP,
--   cuja porta só teleporta quem o servidor confirmou como VIP.
-- - No Studio: remote SimulatePass credita um passe sem Robux.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Analytics = require(script.Parent.Analytics)
local Build = require(script.Parent.Build)
local DataService = require(script.Parent.DataService)
local RateLimiter = require(script.Parent.RateLimiter)
local WorldService = require(script.Parent.WorldService)
local Remotes = require(script.Parent.Parent.Remotes)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Passes = require(Shared:WaitForChild("Passes")) :: any
local WorldLayout = require(Shared:WaitForChild("WorldLayout")) :: any

local PassService = {}

local limiter = RateLimiter.new(3, 3)
local GROUND = WorldLayout.groundTop or 0.1
local ROOM_SIZE = Vector3.new(16, 12, 14)

local function activeData(player: Player): any?
	local profile = DataService.getProfile(player)
	if profile == nil or not profile:IsActive() then
		return nil
	end
	return profile.Data
end

local function passByGameId(gamePassId: number): any?
	if gamePassId <= 0 then
		return nil
	end
	for _, pass in Passes.list(Config) do
		if pass.gamePassId == gamePassId then
			return pass
		end
	end
	return nil
end

local function refreshTags(player: Player, data: any)
	player:SetAttribute("VIP", Passes.isVip(data, Config))
end

-- Aplica o passe no perfil. `announce` mostra a mensagem de boas-vindas ao passe.
local function grant(player: Player, passId: string, announce: boolean)
	local data = activeData(player)
	if data == nil then
		return
	end
	local isNew = Passes.grant(data, Config, passId)
	refreshTags(player, data)
	if isNew then
		local pass = Config.gamePassesById[passId]
		if announce then
			Remotes.push(player, `Gamepass ativado: {pass.displayName}! {pass.description}`)
		else
			Remotes.push(player, nil)
		end
		Analytics.event(player, "gamepass", pass.robuxLabel or 0, passId)
		if announce then
			Analytics.purchase(player, data, passId, pass.robuxLabel or 0)
		end
	end
end

local function checkOwnership(player: Player)
	for _, pass in Passes.list(Config) do
		if (pass.gamePassId or 0) > 0 then
			local data = activeData(player)
			if data ~= nil and not Passes.owns(data, pass.id) then
				local ok, owns = pcall(function()
					return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.gamePassId)
				end)
				if ok and owns == true then
					grant(player, pass.id, false)
				end
			end
		end
	end
	local data = activeData(player)
	if data ~= nil then
		refreshTags(player, data)
	end
end

local function onPurchaseFinished(player: Player, gamePassId: number, purchased: boolean)
	if not purchased then
		return
	end
	local pass = passByGameId(gamePassId)
	if pass == nil then
		return
	end
	-- Confirma a posse no Roblox. Rodada 11: tenta 3 vezes (a resposta pode vir
	-- do cache logo depois da compra); se a consulta só falhar, confia no evento.
	local answered = false
	for attempt = 1, 3 do
		local ok, owns = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, gamePassId)
		end)
		if ok and owns == true then
			answered = false
			break
		end
		answered = answered or ok
		if attempt < 3 then
			task.wait(2 * attempt)
		end
		if player.Parent == nil then
			return
		end
	end
	if answered then
		-- Respondeu "não tem" nas 3 tentativas: o restauro na entrada pega depois.
		warn(
			`[Slime Mutation Lab] passe {pass.id} comprado mas não confirmado; confere de novo ao entrar.`
		)
		return
	end
	grant(player, pass.id, true)
end

local function simulatePass(player: Player, passId: any)
	if not RunService:IsStudio() or not limiter:allow(player, os.clock()) then
		return
	end
	if type(passId) ~= "string" or Config.gamePassesById[passId] == nil then
		return
	end
	local data = activeData(player)
	if data ~= nil and Passes.owns(data, passId) then
		Remotes.push(player, "[Studio] Você já tem esse gamepass.")
		return
	end
	grant(player, passId, true)
end

-- Sala VIP: caixa fechada com teto. A porta é um ProximityPrompt no servidor.
local function buildVipRoom()
	local world = WorldService.folder()
	if world == nil then
		return
	end
	local spot = WorldLayout.lab.vipRoom
	local at = Vector3.new(spot[1], GROUND, spot[3])
	local folder = Instance.new("Folder")
	folder.Name = "SalaVIP"
	folder.Parent = world
	local gold = Color3.fromRGB(255, 205, 90)
	local wall = Color3.fromRGB(60, 40, 90)
	local half = ROOM_SIZE / 2
	Build.block(
		folder,
		"Piso",
		Vector3.new(ROOM_SIZE.X, 0.4, ROOM_SIZE.Z),
		CFrame.new(at + Vector3.new(0, 0.2, 0)),
		Color3.fromRGB(90, 60, 130),
		Enum.Material.Marble
	)
	Build.block(
		folder,
		"Teto",
		Vector3.new(ROOM_SIZE.X + 1, 0.6, ROOM_SIZE.Z + 1),
		CFrame.new(at + Vector3.new(0, ROOM_SIZE.Y, 0)),
		gold,
		Enum.Material.Metal
	)
	Build.block(
		folder,
		"ParedeFundo",
		Vector3.new(ROOM_SIZE.X, ROOM_SIZE.Y, 1),
		CFrame.new(at + Vector3.new(0, half.Y, -half.Z)),
		wall,
		Enum.Material.SmoothPlastic
	)
	Build.block(
		folder,
		"ParedeE",
		Vector3.new(1, ROOM_SIZE.Y, ROOM_SIZE.Z),
		CFrame.new(at + Vector3.new(-half.X, half.Y, 0)),
		wall,
		Enum.Material.SmoothPlastic
	)
	Build.block(
		folder,
		"ParedeD",
		Vector3.new(1, ROOM_SIZE.Y, ROOM_SIZE.Z),
		CFrame.new(at + Vector3.new(half.X, half.Y, 0)),
		wall,
		Enum.Material.SmoothPlastic
	)
	-- Frente (+Z, voltada para a praça) com vão de porta fechado por uma cortina sólida.
	local side = (ROOM_SIZE.X - 6) / 2
	for _, sign in { -1, 1 } do
		Build.block(
			folder,
			"ParedeFrente",
			Vector3.new(side, ROOM_SIZE.Y, 1),
			CFrame.new(at + Vector3.new(sign * (3 + side / 2), half.Y, half.Z)),
			wall,
			Enum.Material.SmoothPlastic
		)
	end
	local door = Build.block(
		folder,
		"PortaVIP",
		Vector3.new(6, ROOM_SIZE.Y, 1),
		CFrame.new(at + Vector3.new(0, half.Y, half.Z)),
		gold,
		Enum.Material.ForceField
	)
	door.Transparency = 0.3
	-- Decoração: tapete, pedestal com slime dourado e luz.
	Build.decor(
		Build.block(
			folder,
			"Tapete",
			Vector3.new(4, 0.1, ROOM_SIZE.Z - 3),
			CFrame.new(at + Vector3.new(0, 0.45, 0)),
			Color3.fromRGB(190, 40, 60),
			Enum.Material.Fabric
		)
	)
	Build.cylinder(
		folder,
		"Pedestal",
		3,
		2,
		at + Vector3.new(0, 0.4, -3),
		gold,
		Enum.Material.Marble
	)
	local trophy = Build.decor(
		Build.block(
			folder,
			"SlimeDourado",
			Vector3.new(2.2, 1.8, 2.2),
			CFrame.new(at + Vector3.new(0, 3.4, -3)),
			gold,
			Enum.Material.Glass
		)
	)
	trophy.Shape = Enum.PartType.Ball
	local light = Instance.new("PointLight")
	light.Color = gold
	light.Range = 16
	light.Brightness = 1.5
	light.Parent = trophy
	local sign = Build.billboard(
		folder,
		"PlacaVIP",
		at + Vector3.new(0, ROOM_SIZE.Y + 2.5, half.Z),
		UDim2.fromOffset(260, 60),
		gold,
		90
	)
	sign.Text = "👑 Sala VIP"

	local enter = Build.prompt(door, "Entrar", "Sala VIP", nil)
	enter.Triggered:Connect(function(player: Player)
		if not limiter:allow(player, os.clock()) then
			return
		end
		local data = activeData(player)
		local character = player.Character
		if data == nil or character == nil then
			return
		end
		if not Passes.isVip(data, Config) then
			local pass = Config.gamePassesById.vip
			if pass ~= nil and (pass.gamePassId or 0) > 0 then
				MarketplaceService:PromptGamePassPurchase(player, pass.gamePassId)
			else
				Remotes.push(player, "Sala exclusiva para quem tem o gamepass VIP.")
			end
			return
		end
		character:PivotTo(CFrame.new(at + Vector3.new(0, 3, half.Z - 4)))
	end)
	local exitPad = Build.block(
		folder,
		"SaidaVIP",
		Vector3.new(3, 0.3, 1.5),
		CFrame.new(at + Vector3.new(0, 0.55, half.Z - 1.5)),
		gold,
		Enum.Material.Neon
	)
	exitPad.CanCollide = false
	local leave = Build.prompt(exitPad, "Sair", "Sala VIP", nil)
	leave.Triggered:Connect(function(player: Player)
		local character = player.Character
		if character ~= nil then
			character:PivotTo(CFrame.new(at + Vector3.new(0, 3, half.Z + 4)))
		end
	end)
end

function PassService.start()
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(onPurchaseFinished)
	DataService.onPlayerReady(function(player)
		task.spawn(checkOwnership, player)
	end)
	DataService.onPlayerReleasing(function(player)
		limiter:forget(player)
	end)
	if RunService:IsStudio() then
		Remotes.event("SimulatePass").OnServerEvent:Connect(simulatePass)
	end
	task.spawn(function()
		local deadline = os.clock() + 30
		while WorldService.folder() == nil and os.clock() < deadline do
			task.wait(0.5)
		end
		buildVipRoom()
	end)
	-- Quem entrar e ainda não tiver perfil pronto recebe as tags no onPlayerReady.
	for _, player in Players:GetPlayers() do
		task.spawn(checkOwnership, player)
	end
end

return PassService
