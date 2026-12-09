--!strict

-- Rodada 7: pontos de viagem (mapa 5x maior). Um no hub (sempre liberado) e um
-- perto da entrada de cada bioma. O ponto destrava quando o jogador chega perto
-- (o servidor confere a posição) e fica salvo em `data.waypoints`.
-- A viagem sai do painel "Viagem" (de qualquer lugar, fora de luta), com recarga
-- curta, e respeita o nível de entrada da zona.
--
-- Remote "Travel"(waypointId).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BattleService = require(script.Parent.BattleService)
local Build = require(script.Parent.Build)
local ChargeVendor = require(script.Parent.ChargeVendor)
local DataService = require(script.Parent.DataService)
local RateLimiter = require(script.Parent.RateLimiter)
local WorldService = require(script.Parent.WorldService)
local Remotes = require(script.Parent.Parent.Remotes)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local WorldLayout = require(Shared:WaitForChild("WorldLayout")) :: any
local Locale = require(Shared:WaitForChild("Locale")) :: any
local TravelRules = require(Shared:WaitForChild("TravelRules")) :: any
local PlayerLevel = require(Shared:WaitForChild("PlayerLevel")) :: any

local TravelService = {}

-- Distância (studs) para destravar um ponto ao chegar perto.
local DISCOVER_RADIUS = 16
-- Recarga entre viagens (s).
local COOLDOWN = 8

local limiter = RateLimiter.new(4, 10)
local lastTravel: { [Player]: number } = {}

local function activeData(player: Player): any?
	local profile = DataService.getProfile(player)
	if profile == nil or not profile:IsActive() then
		return nil
	end
	return profile.Data
end

local function nameOf(point: any): string
	return TravelRules.nameOf(Config, point)
end

local function discovered(data: any, id: string): boolean
	return TravelRules.discovered(data, id)
end

local function buildPad(parent: Instance, point: any)
	local at = Vector3.new(point.position[1], WorldLayout.groundTop, point.position[3])
	local color = Color3.fromRGB(120, 220, 255)
	Build.cylinder(
		parent,
		"BaseViagem",
		7,
		0.5,
		at,
		Color3.fromRGB(80, 84, 96),
		Enum.Material.Slate
	)
	local ring = Build.decor(
		Build.cylinder(
			parent,
			"AnelViagem",
			5.4,
			0.15,
			at + Vector3.new(0, 0.5, 0),
			color,
			Enum.Material.Neon
		)
	)
	ring.Transparency = 0.2
	local stone = Build.block(
		parent,
		"PedraViagem",
		Vector3.new(1.4, 5, 1.4),
		CFrame.new(at + Vector3.new(0, 3, 0)),
		Color3.fromRGB(70, 74, 86),
		Enum.Material.Slate
	)
	local crystal = Build.decor(
		Build.block(
			parent,
			"CristalViagem",
			Vector3.new(1, 1.6, 1),
			CFrame.new(at + Vector3.new(0, 6.4, 0)) * CFrame.Angles(0, math.rad(45), math.rad(45)),
			color,
			Enum.Material.Neon
		)
	)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 10
	light.Parent = crystal
	local text = Build.billboard(
		parent,
		"PlacaViagem",
		at + Vector3.new(0, 8.6, 0),
		UDim2.fromOffset(220, 34),
		color,
		90
	)
	text.Text = `✈ {nameOf(point)}`
	-- Rodada 12: cadeado com o nível (client/ZoneLocks mostra só para quem não tem).
	local needed = PlayerLevel.zoneLevel(Config, TravelRules.zoneOf(Config, point))
	if needed > 1 then
		local lock = Build.billboard(
			parent,
			"PlacaCadeado",
			at + Vector3.new(0, 11.5, 0),
			UDim2.fromOffset(260, 60),
			Color3.fromRGB(255, 120, 110),
			140
		)
		lock.Text = `🔒 Nível {needed} necessário`
		lock.TextStrokeTransparency = 0
		local post = lock.Parent and lock.Parent.Parent
		if post ~= nil then
			post:SetAttribute("NivelZona", needed)
		end
	end
	local prompt = Build.prompt(stone, Locale.t("travel.go"), nameOf(point), "viagem")
	prompt.MaxActivationDistance = 12
	-- Rodada 13: Vendedor de Cargas (moedas) ao lado de todo ponto de viagem.
	ChargeVendor.build(parent, at + Vector3.new(15, 0, 0), at)
end

local function discover(player: Player, data: any, point: any)
	if discovered(data, point.id) then
		return
	end
	if type(data.waypoints) ~= "table" then
		data.waypoints = {}
	end
	data.waypoints[point.id] = true
	Remotes.push(player, Locale.t("travel.discovered", { name = nameOf(point) }))
end

local function travel(player: Player, id: any)
	if type(id) ~= "string" or not limiter:allow(player, os.clock()) then
		return
	end
	local data = activeData(player)
	if data == nil or data.tutorialDone ~= true then
		return
	end
	local denial, needed = TravelRules.deny(data, Config, id)
	if denial == "locked" then
		Remotes.push(player, Locale.t("travel.locked"))
		return
	elseif denial == "level" then
		Remotes.push(player, Locale.t("level.zoneLocked", { level = needed }))
		return
	elseif denial ~= nil then
		return
	end
	local target = TravelRules.find(id)
	if BattleService.isFighting(player) then
		Remotes.push(player, "Termine a luta antes de viajar.")
		return
	end
	local now = os.clock()
	local wait = (lastTravel[player] or -math.huge) + COOLDOWN - now
	if wait > 0 then
		Remotes.push(player, `Espere {math.ceil(wait)} s para viajar de novo.`)
		return
	end
	local character = player.Character
	if character == nil or character.PrimaryPart == nil then
		return
	end
	lastTravel[player] = now
	local destination =
		Vector3.new(target.position[1] + 4, WorldLayout.groundTop + 4, target.position[3] + 4)
	-- Streaming: carrega o destino antes de mover o personagem.
	pcall(function()
		player:RequestStreamAroundAsync(destination, 8)
	end)
	if player.Character == character then
		character:PivotTo(CFrame.new(destination))
	end
end

function TravelService.start()
	local folder = Instance.new("Model")
	folder.Name = "PontosDeViagem"
	for _, point in WorldLayout.waypoints() do
		buildPad(folder, point)
	end
	folder.Parent = WorldService.folder()

	Remotes.event("Travel").OnServerEvent:Connect(travel)

	-- Destrava ao chegar perto (o servidor lê a posição; o cliente não manda nada).
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				local data = activeData(player)
				local character = player.Character
				local root = if character ~= nil
					then character:FindFirstChild("HumanoidRootPart")
					else nil
				if data ~= nil and root ~= nil and root:IsA("BasePart") then
					for _, point in WorldLayout.waypoints() do
						local dx = root.Position.X - point.position[1]
						local dz = root.Position.Z - point.position[3]
						-- Rodada 9 (auditoria S11): só descobre com o nível da zona
						-- (hack de teleporte não destrava ponto de zona travada).
						local needed =
							PlayerLevel.zoneLevel(Config, TravelRules.zoneOf(Config, point))
						if
							dx * dx + dz * dz <= DISCOVER_RADIUS * DISCOVER_RADIUS
							and PlayerLevel.of(data, Config) >= needed
						then
							discover(player, data, point)
						end
					end
				end
			end
		end
	end)

	DataService.onPlayerReleasing(function(player: Player)
		lastTravel[player] = nil
		limiter:forget(player)
	end)
end

return TravelService
