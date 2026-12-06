--!strict

-- SÓ NO STUDIO: BindableFunction ServerStorage.StudioDebug para testes via
-- barra de comando/MCP (o command bar tem cópias próprias dos módulos e não vê
-- o perfil da sessão). Em servidor publicado não é criada.
--   StudioDebug:Invoke("seed", { coins = n, slimes = { { id, stars, aura, mutation, _, nickname } } })
--   StudioDebug:Invoke("summary")
--   StudioDebug:Invoke("event", { id = "chuva_meteoros", seconds = 120 })  (id "" encerra)
--   StudioDebug:Invoke("offline", { seconds = 3600 })  (simula 1 h fora: frascos pendentes)
--   StudioDebug:Invoke("incubatorReady")  (ovo da incubadora fica pronto)
--   StudioDebug:Invoke("json", { keys = { "missions", "login" } })  (lê campos do perfil)
--   StudioDebug:Invoke("patch", { fields = { coins = 5000 } })  (troca campos de topo)
--   Rodada 9 (teste de carga, não precisa de jogador):
--   StudioDebug:Invoke("simulatePlayers", { count = 30, mode = "espalhados" | "clareira" })
--     (posições falsas que andam pelos biomas e contam como jogadores; count 0 desliga)
--   Rodada 16 (rankings):
--   StudioDebug:Invoke("rankingState")  (semana, contadores, prêmio, atributo)
--   StudioDebug:Invoke("rankingNextWeek", { extra = 1 })  (relógio dos rankings
--     vai para a próxima segunda 00:00 UTC + extra s; testa virada e prêmio)
--   StudioDebug:Invoke("rankingClock", { seconds = 0 })  (volta o relógio)
--   StudioDebug:Invoke("wildStats")  (selvagens vivos, desejados, custo da rodada,
--     instâncias no Workspace e memória)

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local EventService = require(script.Parent.EventService)
local LeaderboardService = require(script.Parent.LeaderboardService)
local WorldService = require(script.Parent.WorldService)
local Remotes = require(script.Parent.Parent.Remotes)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Income = require(Shared:WaitForChild("Income")) :: any
local Potential = require(Shared:WaitForChild("Potential")) :: any

local StudioDebug = {}

local function dataOf(): (Player?, any?)
	local player = Players:GetPlayers()[1]
	if player == nil then
		return nil, nil
	end
	local profile = DataService.getProfile(player)
	return player, if profile ~= nil then profile.Data else nil
end

-- Rodada 9: jogadores simulados para o teste de carga no Studio.
local simulation = 0

local function simulatePlayers(args: any): string
	simulation += 1
	local run = simulation
	local count = math.clamp(tonumber(args.count) or 0, 0, 60)
	local mode = if args.mode == "clareira" then "clareira" else "espalhados"
	if count == 0 then
		WorldService.setSimulatedSpots({})
		return "simulação desligada"
	end
	local WorldLayout = require(Shared:WaitForChild("WorldLayout")) :: any
	local biomes = Config.Hunting.biomes
	local random = Random.new(9)
	local spots = {}
	local homes = {}
	for index = 1, count do
		local biome = if mode == "clareira" then biomes[1] else biomes[(index - 1) % #biomes + 1]
		local bounds = WorldLayout.zones[biome.id]
		local p = WorldLayout.randomPoint(bounds, 12, function()
			return random:NextNumber()
		end)
		spots[index] = Vector3.new(p[1], 3, p[3])
		homes[index] = biome.id
	end
	WorldService.setSimulatedSpots(spots)
	-- Andam 16 studs/s em direção a pontos aleatórios do próprio bioma.
	task.spawn(function()
		local goals = {}
		while simulation == run do
			local dt = task.wait(0.5)
			if simulation ~= run then
				break -- desligada/trocada enquanto esperava: não regrava as posições
			end
			for index, spot in spots do
				local goal = goals[index]
				if goal == nil or (goal - spot).Magnitude < 4 then
					local p = WorldLayout.randomPoint(
						WorldLayout.zones[homes[index]],
						12,
						function()
							return random:NextNumber()
						end
					)
					goal = Vector3.new(p[1], 3, p[3])
					goals[index] = goal
				end
				local step = math.min(16 * dt, (goal - spot).Magnitude)
				spots[index] = spot + (goal - spot).Unit * step
			end
			WorldService.setSimulatedSpots(spots)
		end
	end)
	return `{count} jogadores simulados ({mode})`
end

local function wildStats(): string
	local stats = WorldService.wildStats()
	local folder = WorldService.folder()
	local wildFolder = if folder ~= nil then folder:FindFirstChild("Selvagens") else nil
	local wildInstances = if wildFolder ~= nil then #wildFolder:GetDescendants() else 0
	local models = if wildFolder ~= nil then #wildFolder:GetChildren() else 0
	return HttpService:JSONEncode({
		wilds = stats.wilds,
		wildModels = models,
		desired = stats.desired,
		tickMs = math.floor(stats.seconds * 100000) / 100,
		wildInstances = wildInstances,
		workspaceInstances = #workspace:GetDescendants(),
		memoryMb = math.floor(game:GetService("Stats"):GetTotalMemoryUsageMb()),
	})
end

local function handle(command: string, args: any): any
	if command == "simulatePlayers" then
		return simulatePlayers(args or {})
	elseif command == "wildStats" then
		return wildStats()
	end
	local player, data = dataOf()
	if player == nil or data == nil then
		return "sem perfil"
	end
	if command == "seed" then
		if type(args.coins) == "number" then
			data.coins = args.coins
		end
		for _, entry in args.slimes or {} do
			table.insert(data.inventory, {
				uid = HttpService:GenerateGUID(false),
				slimeId = entry[1],
				stars = entry[2] or 0,
				auraId = entry[3] or "",
				mutations = if entry[4] ~= nil and entry[4] ~= "" then { entry[4] } else {},
				obtainedAt = os.time(),
				inFlask = true,
				nickname = entry[6],
				-- 7º campo: IV único para os 6 atributos (padrão: sorteado).
				ivs = if type(entry[7]) == "number"
					then {
						hp = entry[7],
						atk = entry[7],
						def = entry[7],
						spAtk = entry[7],
						spDef = entry[7],
						spd = entry[7],
					}
					else Potential.roll(Config, function()
						return math.random()
					end),
			})
		end
		if type(args.team) == "table" then
			data.team = {}
			for _, index in args.team do
				local slime = data.inventory[index]
				if slime ~= nil then
					table.insert(data.team, slime.uid)
				end
			end
		end
		if type(args.shelf) == "table" then
			for slot, index in args.shelf do
				local slime = data.inventory[index]
				data.shelf[slot] = if slime ~= nil then slime.uid else ""
			end
		end
		Remotes.push(player, "[Studio] perfil de teste preparado")
	elseif command == "event" then
		local ok = EventService.force(tostring(args.id or ""), tonumber(args.seconds))
		return if ok then `evento {tostring(args.id)}` else "evento desconhecido"
	elseif command == "offline" then
		local whole = Income.offlineFlasks(data, Config, tonumber(args.seconds) or 3600)
		data.flaskPending = (data.flaskPending or 0) + whole
		Remotes.push(player, `[Studio] frascos renderam {whole} offline`)
	elseif command == "incubatorReady" then
		if type(data.incubator) == "table" then
			data.incubator.readyAt = os.time()
		end
		Remotes.push(player, nil)
	elseif command == "json" then
		-- Rodada 6: devolve campos do perfil em JSON ({ keys = { "missions", ... } }).
		local subset = {}
		for _, key in args.keys or {} do
			subset[key] = data[key]
		end
		return HttpService:JSONEncode(subset)
	elseif command == "rankingState" then
		return HttpService:JSONEncode(LeaderboardService.debugState(player))
	elseif command == "rankingNextWeek" then
		local extra = if type(args) == "table" and type(args.extra) == "number"
			then args.extra
			else 1
		LeaderboardService.jumpToNextWeek(extra)
		return HttpService:JSONEncode(LeaderboardService.debugState(player))
	elseif command == "rankingClock" then
		local seconds = if type(args) == "table" and type(args.seconds) == "number"
			then args.seconds
			else 0
		LeaderboardService.setClockOffset(seconds)
		return HttpService:JSONEncode(LeaderboardService.debugState(player))
	elseif command == "patch" then
		-- Rodada 6: troca campos de topo do perfil ({ fields = { coins = 10, training = {...} } }).
		for key, value in args.fields or {} do
			data[key] = value
		end
		Remotes.push(player, nil)
		return "ok"
	end
	local lines = { `moedas {data.coins}` }
	for index, slime in data.inventory do
		table.insert(
			lines,
			`{index}:{slime.slimeId}:{slime.nickname or "-"}:{slime.stars or 0}★:{slime.auraId}:{table.concat(
				slime.mutations,
				","
			)}:{string.sub(slime.uid, 1, 8)}`
		)
	end
	local credits = {}
	for id, amount in data.fusionCredits or {} do
		table.insert(credits, `{id}={amount}`)
	end
	table.insert(lines, `créditos {table.concat(credits, ",")}`)
	table.insert(lines, `pendente {tostring(data.pendingFusion ~= nil)}`)
	table.insert(
		lines,
		`frascos pendentes {tostring(data.flaskPending)} · renda/min {string.format(
			"%.2f",
			Income.shelfPerSecond(data, Config) * 60
		)}`
	)
	local incubator = data.incubator
	table.insert(
		lines,
		if type(incubator) == "table"
			then `incubadora pronta em {incubator.readyAt - os.time()}s`
			else "incubadora vazia"
	)
	local current = EventService.current()
	table.insert(lines, `evento {if current ~= nil then current.id else "-"}`)
	return table.concat(lines, "\n")
end

function StudioDebug.start()
	if not RunService:IsStudio() then
		return
	end
	local existing = ServerStorage:FindFirstChild("StudioDebug")
	if existing ~= nil then
		existing:Destroy()
	end
	local bindable = Instance.new("BindableFunction")
	bindable.Name = "StudioDebug"
	bindable.OnInvoke = handle
	bindable.Parent = ServerStorage
end

return StudioDebug
