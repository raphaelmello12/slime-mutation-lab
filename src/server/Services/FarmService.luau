--!strict

-- Rodada 10 (parte 0, itens 5/5b): Modo Laboratório / farm de moedas AFK.
--
-- O jogador liga a Estação de Farm no laboratório. Enquanto fica perto dela
-- (Config/Engagement.afk.radius) e fora de luta, ganha moedas por minuto além dos
-- frascos. A taxa sobe com o tempo CONTÍNUO na estação (degraus 15/30/60 min) e
-- zera ao sair da estação ou do jogo. Teto de horas por dia.
--
-- Kick de inatividade: o Roblox desconecta quem fica 20 min parado e isso não dá
-- para desligar. Com a farm ligada, o cliente (Player.Idled) pede "reconectar"
-- perto dos 17 min; o servidor teleporta o jogador para o mesmo jogo, e na volta
-- (até resumeGraceSeconds) a farm religa sozinha com o tempo contínuo intacto.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local BattleService = require(script.Parent.BattleService)
local DataService = require(script.Parent.DataService)
local Economy = require(script.Parent.Economy)
local LabProps = require(script.Parent.LabProps)
local RateLimiter = require(script.Parent.RateLimiter)
local Remotes = require(script.Parent.Parent.Remotes)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local AfkFarm = require(Shared:WaitForChild("AfkFarm")) :: any
local PlayerLevel = require(Shared:WaitForChild("PlayerLevel")) :: any

local FarmService = {}

local rules = Config.Engagement.afk
local limiter = RateLimiter.new(4, 4)
local stationPart: BasePart? = nil
-- Moedas da sessão (só nesta conexão; zera ao sair).
local sessionCoins: { [Player]: number } = {}

local function stationPosition(): Vector3?
	local part = stationPart
	return if part ~= nil and part.Parent ~= nil then part.Position else nil
end

local function nearStation(player: Player): boolean
	local at = stationPosition()
	local character = player.Character
	local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
	if at == nil or root == nil or not root:IsA("BasePart") then
		return false
	end
	local offset = root.Position - at
	return Vector3.new(offset.X, 0, offset.Z).Magnitude <= rules.radius
end

local function publish(player: Player, data: any)
	local farm = AfkFarm.ensure(data)
	player:SetAttribute("FarmAtiva", farm.active)
	player:SetAttribute("FarmSessao", sessionCoins[player] or 0)
	player:SetAttribute("FarmReconectar", rules.rejoinAfterIdleSeconds)
	player:SetAttribute("AvisoInatividade", rules.warnIdleSeconds)
end

-- Parte do snapshot (painel "farm" e contador do HUD).
local function view(player: Player, data: any): any
	local now = os.time()
	local farm = AfkFarm.ensure(data)
	local minutes = AfkFarm.minutesActive(data, now)
	local level = PlayerLevel.of(data, Config)
	local tier, nextIn = AfkFarm.tierInfo(Config, minutes)
	local tiers = {}
	for _, row in rules.tiers do
		table.insert(tiers, { minutes = row.minutes, mult = row.mult })
	end
	return {
		active = farm.active,
		minutes = minutes,
		tier = tier,
		nextTierIn = nextIn,
		tiers = tiers,
		perMinute = AfkFarm.perMinute(Config, level, minutes) * Economy.multiplier(player, data),
		basePerMinute = AfkFarm.basePerMinute(Config, level),
		session = sessionCoins[player] or 0,
		secondsLeftToday = AfkFarm.secondsLeftToday(data, Config, now),
		maxHoursPerDay = rules.maxHoursPerDay,
		radius = rules.radius,
		flaskFactor = rules.flaskFactor or 1,
		rejoinAfterIdleSeconds = rules.rejoinAfterIdleSeconds,
		warnIdleSeconds = rules.warnIdleSeconds,
	}
end

local function stop(player: Player, data: any, message: string?)
	AfkFarm.stop(data)
	publish(player, data)
	Remotes.push(player, message)
end

local function startFarm(player: Player, data: any)
	if BattleService.isFighting(player) then
		Remotes.push(player, "Termine a luta antes de ligar a farm.")
		return
	end
	if not nearStation(player) then
		Remotes.push(player, "Chegue perto da Estação de Farm no laboratório para ligar.")
		return
	end
	if AfkFarm.secondsLeftToday(data, Config, os.time()) <= 0 then
		Remotes.push(
			player,
			`A farm já rendeu as {rules.maxHoursPerDay} h de hoje. Volta amanhã (meia-noite UTC).`
		)
		return
	end
	local resumed = AfkFarm.start(data, Config, os.time())
	publish(player, data)
	Remotes.push(
		player,
		if resumed
			then "Farm religada: o tempo contínuo continua contando."
			else "Modo Laboratório ligado! Fique perto da estação: a taxa sobe aos 15, 30 e 60 min."
	)
end

-- Anti-kick: reconecta no mesmo jogo antes dos 20 min de inatividade.
local function rejoin(player: Player, data: any)
	local farm = AfkFarm.ensure(data)
	if not farm.active then
		return
	end
	if RunService:IsStudio() then
		Remotes.push(player, "(Studio) Reconexão anti-kick: só funciona no jogo publicado.")
		return
	end
	farm.lastTick = os.time()
	local options = Instance.new("TeleportOptions")
	options:SetTeleportData({ farm = true })
	local ok, err = pcall(function()
		TeleportService:TeleportAsync(game.PlaceId, { player }, options)
	end)
	if not ok then
		warn(`[Slime Mutation Lab] reconexão da farm: {tostring(err)}`)
	end
end

local function onAction(player: Player, action: any)
	if not limiter:allow(player, os.clock()) or type(action) ~= "string" then
		return
	end
	local profile = DataService.getProfile(player)
	if profile == nil or not profile:IsActive() then
		return
	end
	local data = profile.Data
	if action == "start" then
		startFarm(player, data)
	elseif action == "stop" then
		stop(player, data, `Farm desligada. Nesta sessão: {sessionCoins[player] or 0} moedas.`)
	elseif action == "rejoin" then
		rejoin(player, data)
	end
end

local function tick(player: Player, profile: any)
	local data = profile.Data
	local farm = AfkFarm.ensure(data)
	if not farm.active then
		return
	end
	local now = os.time()
	if BattleService.isFighting(player) or not nearStation(player) then
		stop(
			player,
			data,
			"Você saiu da Estação de Farm: a farm desligou e o tempo contínuo zerou."
		)
		return
	end
	local dt = math.clamp(now - farm.lastTick, 0, rules.tickSeconds * 3)
	local level = PlayerLevel.of(data, Config)
	local whole = AfkFarm.step(data, Config, now, dt, level, Economy.multiplier(player, data))
	if whole > 0 then
		-- Já multiplicado em AfkFarm.step (CoinBonus): credita sem boost de novo.
		Economy.earn(player, data, whole, "farm_afk", false, "TimedReward")
		sessionCoins[player] = (sessionCoins[player] or 0) + whole
		publish(player, data)
		Remotes.pushCoins(player)
	end
	if AfkFarm.secondsLeftToday(data, Config, now) <= 0 then
		stop(player, data, `A farm rendeu as {rules.maxHoursPerDay} h de hoje e desligou.`)
	end
end

function FarmService.start()
	local _, base = LabProps.buildFarmStation()
	stationPart = base
	Remotes.setFarmProvider(view)
	Remotes.event("FarmAction").OnServerEvent:Connect(onAction)

	DataService.onPlayerReady(function(player)
		local profile = DataService.getProfile(player)
		if profile == nil then
			return
		end
		local data = profile.Data
		local farm = AfkFarm.ensure(data)
		local now = os.time()
		-- Voltou da reconexão anti-kick: põe na estação e religa (tempo contínuo segue).
		if farm.active and now - farm.lastTick <= rules.resumeGraceSeconds then
			task.spawn(function()
				-- Rodada 15: espera o personagem com prazo (se o jogador sair antes
				-- de nascer, a thread não fica presa para sempre).
				local character = player.Character
				local deadline = os.clock() + 20
				while character == nil and player.Parent ~= nil and os.clock() < deadline do
					task.wait(0.25)
					character = player.Character
				end
				if character == nil then
					return
				end
				local root = character:WaitForChild("HumanoidRootPart", 10)
				local at = stationPosition()
				if root ~= nil and root:IsA("BasePart") and at ~= nil and player.Parent ~= nil then
					character:PivotTo(CFrame.new(at + Vector3.new(-3, 3, 0)))
					task.wait(0.5)
					-- Rodada 15: o perfil pode ter sido encerrado durante a espera.
					local current = DataService.getProfile(player)
					if current == nil or not current:IsActive() or current.Data ~= data then
						return
					end
					AfkFarm.start(data, Config, os.time())
					publish(player, data)
					Remotes.push(player, "Farm religada depois da reconexão. Continue rendendo!")
				end
			end)
		else
			AfkFarm.stop(data)
			publish(player, data)
		end
	end)
	DataService.onPlayerReleasing(function(player)
		sessionCoins[player] = nil
		limiter:forget(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		sessionCoins[player] = nil
	end)

	task.spawn(function()
		while true do
			task.wait(rules.tickSeconds)
			for _, entry in DataService.activeProfiles() do
				if entry.player.Parent ~= nil and entry.profile:IsActive() then
					local ok, err = pcall(tick, entry.player, entry.profile)
					if not ok then
						warn(`[Slime Mutation Lab] farm falhou para {entry.player.UserId}: {err}`)
					end
				end
			end
		end
	end)
end

return FarmService
