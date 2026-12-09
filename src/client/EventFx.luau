--!strict

-- Eventos globais no cliente (rodada 5): faixa de aviso no topo e céu do evento.
-- Lê os atributos que o EventService publica no ReplicatedStorage. Só visual:
-- os multiplicadores valem no servidor.
--   sky.ambient / fogColor / fogEnd / clockTime → Lighting (volta ao normal no fim)
--   sky.meteors → estrelas cadentes · sky.lightning → relâmpagos · sky.moon → lua
--   grande · sky.eclipse → sol escuro · sky.snow → neve em volta da câmera

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Ui = require(script.Parent:WaitForChild("Ui")) :: any

local Locale = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Locale")) :: any

local EventFx = {}

local config: any = nil
local banner: TextLabel? = nil
local saved: any = nil
local fxFolder: Folder? = nil
local token = 0

local function eventById(id: string): any?
	for _, event in config.WorldEvents.events do
		if event.id == id then
			return event
		end
	end
	return nil
end

local function color(list: any, fallback: Color3): Color3
	return if type(list) == "table" then Color3.fromRGB(list[1], list[2], list[3]) else fallback
end

local function restoreSky()
	if fxFolder ~= nil then
		fxFolder:Destroy()
		fxFolder = nil
	end
	if saved ~= nil then
		local info = TweenInfo.new(3)
		TweenService:Create(Lighting, info, {
			Ambient = saved.Ambient,
			OutdoorAmbient = saved.OutdoorAmbient,
			FogColor = saved.FogColor,
			FogEnd = saved.FogEnd,
			ClockTime = saved.ClockTime,
		}):Play()
		saved = nil
	end
end

local function part(
	parent: Instance,
	size: Vector3,
	at: CFrame,
	tint: Color3,
	material: Enum.Material
): Part
	local piece = Instance.new("Part")
	piece.Anchored = true
	piece.CanCollide = false
	piece.CanQuery = false
	piece.CanTouch = false
	piece.CastShadow = false
	piece.Size = size
	piece.CFrame = at
	piece.Color = tint
	piece.Material = material
	piece.Parent = parent
	return piece
end

local function cameraPosition(): Vector3
	local camera = Workspace.CurrentCamera
	return if camera ~= nil then camera.CFrame.Position else Vector3.zero
end

-- Estrela cadente: bola neon com rastro, caindo na diagonal.
local function meteorLoop(folder: Folder, tint: Color3, myToken: number)
	local random = Random.new()
	while token == myToken and folder.Parent ~= nil do
		local origin = cameraPosition()
			+ Vector3.new(random:NextNumber(-160, 160), 140, random:NextNumber(-160, 160))
		local rock = part(folder, Vector3.one * 2.5, CFrame.new(origin), tint, Enum.Material.Neon)
		rock.Shape = Enum.PartType.Ball
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, 1, 0)
		a0.Parent = rock
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, -1, 0)
		a1.Parent = rock
		local trail = Instance.new("Trail")
		trail.Attachment0 = a0
		trail.Attachment1 = a1
		trail.Lifetime = 0.8
		trail.Color = ColorSequence.new(tint, Color3.new(1, 1, 1))
		trail.LightEmission = 1
		trail.Parent = rock
		local goal = origin
			+ Vector3.new(random:NextNumber(-80, 80), -150, random:NextNumber(-80, 80))
		local tween = TweenService:Create(
			rock,
			TweenInfo.new(1.6, Enum.EasingStyle.Linear),
			{ Position = goal }
		)
		tween:Play()
		task.delay(1.8, function()
			rock:Destroy()
		end)
		task.wait(random:NextNumber(0.3, 0.9))
	end
end

local function lightningLoop(tint: Color3, myToken: number)
	local random = Random.new()
	while token == myToken do
		task.wait(random:NextNumber(3, 8))
		if token ~= myToken then
			return
		end
		local before = Lighting.Brightness
		local beforeAmbient = Lighting.OutdoorAmbient
		Lighting.Brightness = before + 4
		Lighting.OutdoorAmbient = tint
		task.wait(0.08)
		Lighting.Brightness = before
		Lighting.OutdoorAmbient = beforeAmbient
	end
end

local function skyBody(folder: Folder, tint: Color3, size: number, transparency: number)
	local body = part(folder, Vector3.one * size, CFrame.new(), tint, Enum.Material.Neon)
	body.Shape = Enum.PartType.Ball
	body.Transparency = transparency
	task.spawn(function()
		while body.Parent ~= nil do
			body.CFrame = CFrame.new(cameraPosition() + Vector3.new(120, 160, -260))
			task.wait()
		end
	end)
end

local function snow(folder: Folder)
	local holder =
		part(folder, Vector3.new(120, 1, 120), CFrame.new(), Color3.new(1, 1, 1), Enum.Material.Air)
	holder.Transparency = 1
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Rate = 120
	emitter.Lifetime = NumberRange.new(6, 9)
	emitter.Speed = NumberRange.new(6, 10)
	emitter.EmissionDirection = Enum.NormalId.Bottom
	emitter.Size = NumberSequence.new(0.4)
	emitter.Parent = holder
	task.spawn(function()
		while holder.Parent ~= nil do
			holder.CFrame = CFrame.new(cameraPosition() + Vector3.new(0, 40, 0))
			task.wait(0.2)
		end
	end)
end

local function applySky(event: any)
	restoreSky()
	token += 1
	local myToken = token
	local sky = event.sky or {}
	saved = {
		Ambient = Lighting.Ambient,
		OutdoorAmbient = Lighting.OutdoorAmbient,
		FogColor = Lighting.FogColor,
		FogEnd = Lighting.FogEnd,
		ClockTime = Lighting.ClockTime,
	}
	local goal: { [string]: any } = {}
	if sky.ambient ~= nil then
		goal.Ambient = color(sky.ambient, Lighting.Ambient)
		goal.OutdoorAmbient = color(sky.ambient, Lighting.OutdoorAmbient)
	end
	if sky.fogColor ~= nil then
		goal.FogColor = color(sky.fogColor, Lighting.FogColor)
		goal.FogEnd = sky.fogEnd or math.min(Lighting.FogEnd, 600)
	end
	if type(sky.clockTime) == "number" then
		goal.ClockTime = sky.clockTime
	end
	TweenService:Create(Lighting, TweenInfo.new(3), goal):Play()

	local folder = Instance.new("Folder")
	folder.Name = "EventoCeu"
	folder.Parent = Workspace
	fxFolder = folder
	local tint = color(sky.color, Color3.new(1, 1, 1))
	if sky.meteors then
		task.spawn(meteorLoop, folder, tint, myToken)
	end
	if sky.lightning then
		task.spawn(lightningLoop, tint, myToken)
	end
	if sky.moon then
		skyBody(folder, tint, 60, 0.1)
	end
	if sky.eclipse then
		skyBody(folder, Color3.fromRGB(10, 10, 14), 50, 0)
		skyBody(folder, tint, 58, 0.7)
	end
	if sky.snow then
		snow(folder)
	end
end

local function refresh()
	local label = banner
	if label == nil then
		return
	end
	local id = ReplicatedStorage:GetAttribute("EventoId")
	local event = if type(id) == "string" and id ~= "" then eventById(id) else nil
	if event ~= nil then
		applySky(event)
		label.BackgroundColor3 =
			color(event.sky and event.sky.color, Ui.COLORS.premium):Lerp(Color3.new(0, 0, 0), 0.55)
	else
		token += 1
		restoreSky()
		label.BackgroundColor3 = Ui.COLORS.panel
	end
end

local function tick()
	local label = banner
	if label == nil then
		return
	end
	local now = Workspace:GetServerTimeNow()
	local id = ReplicatedStorage:GetAttribute("EventoId")
	local event = if type(id) == "string" and id ~= "" then eventById(id) else nil
	if event ~= nil then
		local left = (tonumber(ReplicatedStorage:GetAttribute("EventoFim")) or now) - now
		label.Text = Locale.t(
			"event.now",
			{ name = event.displayName, time = Ui.formatDuration(left) }
		) .. "\n" .. event.description
		label.Visible = true
		return
	end
	local nextId = ReplicatedStorage:GetAttribute("EventoProximoId")
	local nextEvent = if type(nextId) == "string" and nextId ~= "" then eventById(nextId) else nil
	local startsIn = (tonumber(ReplicatedStorage:GetAttribute("EventoProximo")) or 0) - now
	if
		nextEvent ~= nil
		and startsIn > 0
		and startsIn <= (config.WorldEvents.warningSeconds or 30)
	then
		label.Text = Locale.t(
			"event.next",
			{ name = nextEvent.displayName, time = Ui.formatDuration(startsIn) }
		)
		label.Visible = true
		return
	end
	label.Visible = false
end

function EventFx.mount(gui: ScreenGui, sharedConfig: any)
	config = sharedConfig
	local label = Ui.label(gui, "", 14, Ui.COLORS.ink)
	label.Name = "EventoGlobal"
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.new(0.5, 0, 0, 100)
	label.Size = UDim2.fromOffset(460, 0)
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.Font = Enum.Font.GothamBold
	label.BackgroundTransparency = 0.15
	label.BackgroundColor3 = Ui.COLORS.panel
	label.Visible = false
	Ui.corner(label, 8)
	Ui.textPadding(label, 6)
	banner = label
	ReplicatedStorage:GetAttributeChangedSignal("EventoId"):Connect(refresh)
	refresh()
	task.spawn(function()
		while true do
			tick()
			task.wait(0.5)
		end
	end)
end

return EventFx
