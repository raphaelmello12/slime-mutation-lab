--!strict

-- SÓ NO STUDIO: BindableFunction ServerStorage.StudioDebug para testes via
-- barra de comando/MCP (o command bar tem cópias próprias dos módulos e não vê
-- o perfil da sessão). Em servidor publicado não é criada.
--   StudioDebug:Invoke("seed", { coins = n, slimes = { { id, stars, aura, mutation, level } } })
--   StudioDebug:Invoke("summary")
--   StudioDebug:Invoke("event", { id = "chuva_meteoros", seconds = 120 })  (id "" encerra)
--   StudioDebug:Invoke("offline", { seconds = 3600 })  (simula 1 h fora: frascos pendentes)
--   StudioDebug:Invoke("incubatorReady")  (ovo da incubadora fica pronto)
--   StudioDebug:Invoke("json", { keys = { "missions", "login" } })  (lê campos do perfil)
--   StudioDebug:Invoke("patch", { fields = { coins = 5000 } })  (troca campos de topo)

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local EventService = require(script.Parent.EventService)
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

local function handle(command: string, args: any): any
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
				level = entry[5] or 5,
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
			)}:nv{slime.level}:{string.sub(slime.uid, 1, 8)}`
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
