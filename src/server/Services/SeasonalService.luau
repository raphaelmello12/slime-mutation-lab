--!strict

-- Rodada 7: eventos sazonais (Config/Seasonal; regras puras em shared/Seasonal).
-- Liga e desliga SOZINHO pela data UTC (confere a cada `checkSeconds`): fora do
-- período tudo some sem republicar o jogo.
--
-- Ligado:
--   * ReplicatedStorage "EventoSazonal" = id e "EventoSazonalFim" = os.time do fim
--     (o cliente mostra o botão Natal, a neve leve e os enfeites comprados);
--   * monta a Vila Nevada (WorldService.addSeasonalBiome) com chefe;
--   * portal decorado no hub → Vila Nevada, portal de volta, árvore no hub e
--     luzinhas no laboratório;
--   * Flocos por luta/captura (teto diário), missões do evento, insígnia;
--   * remote "EventAction": calendário, loja de Natal e missões.
--
-- Forçar no Studio: Config.Seasonal forceInStudio = true ou o atributo
-- Workspace.ForcarEventoSazonal = "natal" (ignorado fora do Studio). Forçado fora
-- da data, o calendário age como se fosse o primeiro dia do evento.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Analytics = require(script.Parent.Analytics)
local BadgeAwards = require(script.Parent.BadgeAwards)
local BattleService = require(script.Parent.BattleService)
local Build = require(script.Parent.Build)
local DataService = require(script.Parent.DataService)
local EventService = require(script.Parent.EventService)
local Progress = require(script.Parent.Progress)
local RateLimiter = require(script.Parent.RateLimiter)
local WorldService = require(script.Parent.WorldService)
local Remotes = require(script.Parent.Parent.Remotes)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Seasonal = require(Shared:WaitForChild("Seasonal")) :: any
local Passes = require(Shared:WaitForChild("Passes")) :: any
local Potential = require(Shared:WaitForChild("Potential")) :: any
local WorldLayout = require(Shared:WaitForChild("WorldLayout")) :: any

local SeasonalService = {}

local DAY = 86400

local active: any? = nil
local forcedNow = false
local decorFolder: Folder? = nil
local limiter = RateLimiter.new(6, 10)
local random = Random.new()
local lastTeleport: { [Player]: number } = {}

local function rng(): number
	return random:NextNumber()
end

local function activeData(player: Player): any?
	local profile = DataService.getProfile(player)
	if profile == nil or not profile:IsActive() then
		return nil
	end
	return profile.Data
end

local function forcedId(): string?
	if not RunService:IsStudio() then
		return nil
	end
	local value = Workspace:GetAttribute("ForcarEventoSazonal")
	return if type(value) == "string" and value ~= "" then value else nil
end

-- "Agora" para as regras do evento. Forçado no Studio antes da data: finge que é
-- o primeiro dia (mantém a hora do dia) para o calendário e as missões funcionarem.
local function eventNow(event: any): number
	local now = os.time()
	if forcedNow then
		local start = Seasonal.toUnix(event.startUtc)
		if now < start then
			return start + (now % DAY)
		end
	end
	return now
end

local function ownsPass(data: any, event: any): boolean
	return type(event.passId) == "string" and Passes.owns(data, event.passId)
end

-- Cria um slime no inventário (presente, ovo de Natal). Mesmo formato da captura.
local function makeSlime(data: any, slimeId: string, auraId: string)
	table.insert(data.inventory, {
		uid = HttpService:GenerateGUID(false),
		slimeId = slimeId,
		mutations = {},
		obtainedAt = os.time(),
		auraId = auraId,
		inFlask = true,
		stars = 0,
		ivs = Potential.roll(Config, rng),
		tradeLockedUntil = os.time() + (Config.Trading.lockSeconds or 0),
	})
end

-- Teleporte (portais). Mesmo cuidado do TravelService com o streaming.
local function teleport(player: Player, x: number, z: number)
	if BattleService.isFighting(player) then
		Remotes.push(player, "Termine a luta antes de usar o portal.")
		return
	end
	local now = os.clock()
	if (lastTeleport[player] or -math.huge) + 3 > now then
		return
	end
	local character = player.Character
	if character == nil or character.PrimaryPart == nil then
		return
	end
	lastTeleport[player] = now
	local destination = Vector3.new(x, WorldLayout.groundTop + 4, z)
	pcall(function()
		player:RequestStreamAroundAsync(destination, 8)
	end)
	if player.Character == character then
		character:PivotTo(CFrame.new(destination))
	end
end

-- Construções do evento (hub e laboratório) ------------------------------------

local RED = Color3.fromRGB(200, 40, 50)
local GREEN = Color3.fromRGB(40, 140, 70)
local GOLD = Color3.fromRGB(255, 210, 70)
local SNOW = Color3.fromRGB(245, 248, 255)

local function portal(
	parent: Instance,
	x: number,
	z: number,
	title: string,
	action: string,
	onUse: (Player) -> ()
)
	local at = Vector3.new(x, WorldLayout.groundTop, z)
	for side = -1, 1, 2 do
		local post = Build.block(
			parent,
			"PilarPortal",
			Vector3.new(1.4, 11, 1.4),
			CFrame.new(at + Vector3.new(side * 5, 5.5, 0)),
			if side < 0 then RED else GREEN,
			Enum.Material.SmoothPlastic
		)
		post.CanCollide = true
		Build.decor(
			Build.block(
				parent,
				"Faixa",
				Vector3.new(1.5, 0.6, 1.5),
				CFrame.new(at + Vector3.new(side * 5, 7, 0)),
				SNOW,
				Enum.Material.SmoothPlastic
			)
		)
	end
	Build.block(
		parent,
		"TopoPortal",
		Vector3.new(12, 1.2, 1.6),
		CFrame.new(at + Vector3.new(0, 11.6, 0)),
		SNOW,
		Enum.Material.Snow
	)
	-- Guirlanda (anel de bolinhas neon) e o "véu" do portal.
	for index = 1, 10 do
		local angle = index / 10 * math.pi * 2
		Build.decor(
			Build.block(
				parent,
				"Guirlanda",
				Vector3.new(0.8, 0.8, 0.8),
				CFrame.new(at + Vector3.new(math.cos(angle) * 3.2, 6 + math.sin(angle) * 3.2, 0)),
				if index % 2 == 0 then RED else GOLD,
				Enum.Material.Neon
			)
		).Shape =
			Enum.PartType.Ball
	end
	local veil = Build.decor(
		Build.block(
			parent,
			"VeuPortal",
			Vector3.new(8.4, 10, 0.3),
			CFrame.new(at + Vector3.new(0, 5.6, 0)),
			Color3.fromRGB(170, 225, 255),
			Enum.Material.Neon
		)
	)
	veil.Transparency = 0.55
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(170, 225, 255)
	light.Range = 14
	light.Parent = veil
	local text = Build.billboard(
		parent,
		"PlacaPortal",
		at + Vector3.new(0, 14, 0),
		UDim2.fromOffset(260, 40),
		Color3.fromRGB(200, 240, 255),
		140
	)
	text.Text = title
	local prompt = Build.prompt(veil, action, title, nil)
	prompt.MaxActivationDistance = 10
	prompt.Triggered:Connect(onUse)
end

local function hubTree(parent: Instance)
	local spot = WorldLayout.seasonal.hubTree
	local at = Vector3.new(spot[1], WorldLayout.groundTop, spot[2])
	Build.cylinder(
		parent,
		"TroncoNatal",
		1.6,
		3,
		at,
		Color3.fromRGB(100, 70, 50),
		Enum.Material.Wood
	)
	for tier = 0, 3 do
		Build.cylinder(
			parent,
			"ArvoreNatal",
			9 - tier * 2,
			2.6,
			at + Vector3.new(0, 3 + tier * 2.4, 0),
			GREEN,
			Enum.Material.Grass
		)
	end
	local colors = { RED, GOLD, Color3.fromRGB(80, 160, 255) }
	for index = 1, 10 do
		local angle = index / 10 * math.pi * 2
		local height = 4 + (index % 4) * 2.3
		local radius = 4.3 - (index % 4) * 0.9
		local ball = Build.decor(
			Build.block(
				parent,
				"EnfeiteNatal",
				Vector3.new(0.9, 0.9, 0.9),
				CFrame.new(
					at + Vector3.new(math.cos(angle) * radius, height, math.sin(angle) * radius)
				),
				colors[(index % #colors) + 1],
				Enum.Material.Neon
			)
		)
		ball.Shape = Enum.PartType.Ball
	end
	local star = Build.decor(
		Build.block(
			parent,
			"EstrelaNatal",
			Vector3.new(1.8, 1.8, 1.8),
			CFrame.new(at + Vector3.new(0, 13.4, 0)),
			GOLD,
			Enum.Material.Neon
		)
	)
	star.Shape = Enum.PartType.Ball
	local light = Instance.new("PointLight")
	light.Color = GOLD
	light.Range = 18
	light.Parent = star
end

-- Luzinhas na fachada do laboratório (parede da frente, +Z) e neve no topo.
local function labLights(parent: Instance)
	local lab = WorldLayout.lab
	local front = lab.center[3] + lab.size[3] / 2 + 0.4
	local top = WorldLayout.groundTop + lab.size[2]
	local colors = { RED, GREEN, GOLD, Color3.fromRGB(80, 160, 255) }
	local count = 18
	for index = 0, count - 1 do
		local x = -lab.size[1] / 2 + 1 + index * (lab.size[1] - 2) / (count - 1)
		local bulb = Build.decor(
			Build.block(
				parent,
				"Luzinha",
				Vector3.new(0.7, 0.7, 0.7),
				CFrame.new(x, top - 0.6 - (index % 2) * 0.5, front),
				colors[(index % #colors) + 1],
				Enum.Material.Neon
			)
		)
		bulb.Shape = Enum.PartType.Ball
	end
	Build.decor(
		Build.block(
			parent,
			"NeveTelhado",
			Vector3.new(lab.size[1] + 1, 0.5, 2),
			CFrame.new(0, top + 0.25, front - 1),
			SNOW,
			Enum.Material.Snow
		)
	)
end

local function buildDecor(event: any)
	local folder = Instance.new("Folder")
	folder.Name = `Sazonal_{event.id}`
	local seasonal = WorldLayout.seasonal
	local arrival = seasonal.arrival
	local currency = (event.currency or {}).icon or "❄"
	portal(
		folder,
		seasonal.hubPortal[1],
		seasonal.hubPortal[2],
		`{currency} {event.biome.displayName} {currency}`,
		"Entrar",
		function(player: Player)
			teleport(player, arrival[1], arrival[2] - 6)
		end
	)
	portal(
		folder,
		seasonal.returnPortal[1],
		seasonal.returnPortal[2],
		"Voltar ao laboratório",
		"Voltar",
		function(player: Player)
			teleport(player, seasonal.hubPortal[1] + 6, seasonal.hubPortal[2] - 6)
		end
	)
	if (event.decor or {}).hubTree == true then
		hubTree(folder)
	end
	if (event.decor or {}).labLights == true then
		labLights(folder)
	end
	folder.Parent = WorldService.folder() or Workspace
	decorFolder = folder
end

-- Liga / desliga ------------------------------------------------------------------

local function pushAll(message: string?)
	for _, player in Players:GetPlayers() do
		Remotes.push(player, message)
	end
end

local function begin(event: any)
	active = event
	ReplicatedStorage:SetAttribute("EventoSazonal", event.id)
	ReplicatedStorage:SetAttribute("EventoSazonalFim", Seasonal.toUnix(event.endUtc))
	if type(event.biome) == "table" then
		WorldService.addSeasonalBiome(event.biome)
	end
	buildDecor(event)
	print(`[Slime Mutation Lab] evento sazonal ligado: {event.id}`)
	pushAll(`{event.displayName} começou! Entre pelo portal decorado perto da praça.`)
end

local function finish()
	local event = active
	if event == nil then
		return
	end
	active = nil
	ReplicatedStorage:SetAttribute("EventoSazonal", "")
	ReplicatedStorage:SetAttribute("EventoSazonalFim", 0)
	if type(event.biome) == "table" then
		-- Quem está na vila volta para o hub.
		local bounds = WorldLayout.zones[event.biome.id]
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = if character ~= nil
				then character:FindFirstChild("HumanoidRootPart")
				else nil
			if root ~= nil and root:IsA("BasePart") and bounds ~= nil then
				local p = root.Position
				if
					WorldLayout.contains(bounds, { p.X, p.Y, p.Z }, 4)
					and not BattleService.isFighting(player)
				then
					local hub = WorldLayout.seasonal.hubPortal
					teleport(player, hub[1] + 6, hub[2] - 6)
				end
			end
		end
		WorldService.removeSeasonalBiome(event.biome.id)
	end
	if decorFolder ~= nil then
		decorFolder:Destroy()
		decorFolder = nil
	end
	print(`[Slime Mutation Lab] evento sazonal desligado: {event.id}`)
	pushAll(`{event.displayName} terminou. Obrigado por jogar!`)
end

local function check()
	local forced = forcedId()
	local event = Seasonal.active(Config, os.time(), forced, RunService:IsStudio())
	forcedNow = event ~= nil and not Seasonal.inPeriod(event, os.time())
	if event == active then
		return
	end
	if active ~= nil then
		finish()
	end
	if event ~= nil then
		begin(event)
	end
end

-- Evento ativo agora (definição) ou nil.
function SeasonalService.current(): any?
	return active
end

-- Flocos e missões --------------------------------------------------------------

local function onProgress(player: Player, kind: string, info: any)
	local event = active
	if event == nil then
		return
	end
	local data = activeData(player)
	if data == nil then
		return
	end
	local now = eventNow(event)
	local action = Seasonal.flocosAction(event, Config, kind, info)
	if action ~= nil then
		local amount =
			Seasonal.earnAmount(event, action, EventService.flocosMult(), ownsPass(data, event))
		local gained = Seasonal.earn(data, event, amount, now, true)
		if gained > 0 then
			Analytics.count(player, `flocos_{action}`, gained)
		end
	end
	local completed = false
	for _, missionKind in Seasonal.missionKinds(event, Config, kind, info) do
		if Seasonal.progress(data, event, now, missionKind, 1) then
			completed = true
		end
	end
	if kind == "capture" then
		local definition = Config.slimesById[info.slimeId or ""]
		if
			definition ~= nil
			and definition.eventId == event.id
			and type(event.badgeId) == "string"
		then
			BadgeAwards.award(player, data, event.badgeId)
		end
	end
	if completed then
		task.defer(
			Remotes.push,
			player,
			"Missão de Natal completa! Resgate os Flocos no painel Natal."
		)
	end
end

local function denyText(code: string, cost: number, currency: string): string
	if code == "future" then
		return "Esse presente ainda não chegou. Volte no dia certo!"
	elseif code == "claimed" then
		return "Você já abriu esse presente."
	elseif code == "full" then
		return "Laboratório cheio. Libere espaço para receber o slime."
	elseif code == "flocos" then
		return `Faltam {currency}: precisa de {cost}.`
	elseif code == "owned" then
		return "Você já tem esse item."
	elseif code == "incomplete" then
		return "Missão ainda não completa."
	end
	return "Indisponível."
end

local function onAction(player: Player, payload: any)
	if not limiter:allow(player, os.clock()) or type(payload) ~= "table" then
		return
	end
	local event = active
	if event == nil then
		Remotes.push(player, "Nenhum evento acontecendo agora.")
		return
	end
	local data = activeData(player)
	if data == nil or data.tutorialDone ~= true then
		return
	end
	local now = eventNow(event)
	local currency = (event.currency or {}).displayName or "Flocos"
	local function create(slimeId: string, auraId: string)
		makeSlime(data, slimeId, auraId)
	end
	if payload.action == "advent" then
		local day = payload.day
		local code, cost = Seasonal.adventDeny(data, event, day, now)
		if code ~= nil then
			Remotes.push(player, denyText(code, cost, currency))
			return
		end
		local text = Seasonal.claimAdvent(data, Config, event, day, now, rng, create)
		Analytics.event(player, "Advento", day, `Advento - dia {day}`)
		local prefix = if cost > 0
			then `Presente recuperado (-{cost} {currency}): `
			else "Presente: "
		Remotes.push(player, prefix .. text)
	elseif payload.action == "buy" then
		local code = Seasonal.shopDeny(data, Config, event, payload.id)
		if code ~= nil then
			local item = Seasonal.shopItem(event, payload.id)
			Remotes.push(player, denyText(code, if item ~= nil then item.cost else 0, currency))
			return
		end
		local text, hatched = Seasonal.buy(data, Config, event, payload.id, rng, create)
		Analytics.event(player, "LojaNatal", 1, `LojaNatal - {payload.id}`)
		if hatched ~= nil then
			Progress.record(player, "event_egg", { slimeId = hatched })
			local definition = Config.slimesById[hatched]
			Progress.record(player, "hatch", {
				slimeId = hatched,
				rarityId = if definition ~= nil then definition.rarityId else "",
			})
		end
		Remotes.push(player, text)
	elseif payload.action == "mission" then
		local code, gained = Seasonal.claimMission(data, event, now, payload.id)
		if code ~= nil then
			Remotes.push(player, denyText(code, 0, currency))
			return
		end
		Remotes.push(player, `Missão de Natal resgatada: +{gained} {currency}.`)
	end
end

function SeasonalService.start()
	ReplicatedStorage:SetAttribute("EventoSazonal", "")
	ReplicatedStorage:SetAttribute("EventoSazonalFim", 0)
	Remotes.setSeasonalProvider(function(_player: Player, data: any)
		local event = active
		if event == nil then
			return nil, nil
		end
		return Seasonal.view(data, Config, event, eventNow(event), ownsPass(data, event)), event.id
	end)
	Progress.listen(onProgress)
	Remotes.event("EventAction").OnServerEvent:Connect(onAction)
	DataService.onPlayerReleasing(function(player: Player)
		limiter:forget(player)
		lastTeleport[player] = nil
	end)
	check()
	if RunService:IsStudio() then
		Workspace:GetAttributeChangedSignal("ForcarEventoSazonal"):Connect(check)
	end
	task.spawn(function()
		while true do
			task.wait(Config.Seasonal.checkSeconds or 30)
			local ok, err = pcall(check)
			if not ok then
				warn(`[Slime Mutation Lab] evento sazonal: {tostring(err)}`)
			end
		end
	end)
end

return SeasonalService
