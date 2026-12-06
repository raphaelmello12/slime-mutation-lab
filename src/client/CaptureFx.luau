--!strict

-- Rodada 10 (5d): animação de captura. O servidor já decidiu e salvou o
-- resultado (remote "CapturaFx"); aqui só se mostra. Pular nunca muda nada.
--
-- Sequência (regras em shared/CaptureFxRules, valores em Config/RarityStyle.capture):
--   1. puxão: um "fantasma" do slime estica (stretch/squash) e voa até a
--      pistola, soltando partículas na cor do elemento;
--   2. o frasco balança 1–3 vezes (mais para raridades altas);
--   3. sucesso: estouro de partículas, som e cartão "Capturado!" com nome,
--      raridade, estrelas, IV e aura;
--      - quick (Comum/Incomum): tudo em menos de 1,5 s; toque para pular;
--      - glow  (Raro/Épico): brilho e clarão na cor da raridade;
--      - epic  (Lendário/Mítico/super raro/canto escondido): zoom da câmera,
--        raios, tela escurecida, confete e som próprio; Pular após 1 s. O banner
--        "Fulano capturou um Mítico!" vem do AnnounceService (todos veem);
--   4. escape/fuga: o frasco balança, abre e o slime pula para fora.
-- Desempenho: partículas de UI vêm de um pool fixo; "efeitos reduzidos"
-- (Configurações) corta partículas, zoom e raios.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Ui = require(script.Parent:WaitForChild("Ui")) :: any
local SettingsPanel = require(script.Parent:WaitForChild("SettingsPanel")) :: any
local RarityCard = require(script.Parent:WaitForChild("RarityCard")) :: any
local SlimeVisual = require(script.Parent:WaitForChild("SlimeVisual")) :: any
local Shared = ReplicatedStorage:WaitForChild("Shared")
local RarityStyle = require(Shared:WaitForChild("RarityStyle")) :: any
local CaptureFxRules = require(Shared:WaitForChild("CaptureFxRules")) :: any
local Locale = require(Shared:WaitForChild("Locale")) :: any

local CaptureFx = {}

local config: any = nil
local gui: ScreenGui? = nil
local playing = false
local skipFlag = false
local queue: { any } = {}
local pool: { Frame } = {}
local poolIndex = 0

local function rgb(list: any, fallback: Color3?): Color3
	if type(list) ~= "table" then
		return fallback or Color3.new(1, 1, 1)
	end
	return Color3.fromRGB(
		tonumber(list[1]) or 255,
		tonumber(list[2]) or 255,
		tonumber(list[3]) or 255
	)
end

local function tween(
	object: Instance,
	seconds: number,
	goal: { [string]: any },
	style: Enum.EasingStyle?,
	direction: Enum.EasingDirection?
)
	local handle = TweenService:Create(
		object,
		TweenInfo.new(
			seconds,
			style or Enum.EasingStyle.Quad,
			direction or Enum.EasingDirection.Out
		),
		goal
	)
	handle:Play()
	return handle
end

-- Espera, mas sai na hora se o jogador pular.
local function wait(seconds: number)
	local deadline = os.clock() + seconds
	while os.clock() < deadline and not skipFlag do
		task.wait()
	end
end

local function elementColor(slimeId: string): Color3
	local def = config.slimesById[slimeId]
	local element = if def ~= nil then config.elementsById[def.elementId] else nil
	return rgb(if element ~= nil then element.color else nil, Color3.fromRGB(120, 255, 160))
end

-- Pool de partículas de UI: no máximo poolSize quadradinhos vivos, reaproveitados.
local function particle(parent: Instance): Frame
	local size = math.max(1, #pool)
	poolIndex = poolIndex % size + 1
	local dot = pool[poolIndex]
	dot.Parent = parent
	dot.Visible = true
	dot.BackgroundTransparency = 0
	dot.Rotation = 0
	return dot
end

local function burst(parent: Instance, amount: number, color: Color3, center: UDim2)
	for _ = 1, amount do
		local dot = particle(parent)
		local s = math.random(6, 14)
		dot.Size = UDim2.fromOffset(s, s)
		dot.Position = center
		dot.BackgroundColor3 = color:Lerp(Color3.new(1, 1, 1), math.random() * 0.5)
		local angle = math.random() * math.pi * 2
		local distance = 0.12 + math.random() * 0.3
		tween(dot, 0.5 + math.random() * 0.5, {
			Position = UDim2.new(
				center.X.Scale + math.cos(angle) * distance,
				center.X.Offset,
				center.Y.Scale + math.sin(angle) * distance,
				center.Y.Offset
			),
			BackgroundTransparency = 1,
			Rotation = math.random(-90, 90),
		})
	end
end

local CONFETTI = {
	Color3.fromRGB(255, 90, 90),
	Color3.fromRGB(255, 210, 70),
	Color3.fromRGB(90, 230, 120),
	Color3.fromRGB(80, 180, 255),
	Color3.fromRGB(190, 110, 255),
}

local function confetti(parent: Instance, amount: number)
	for index = 1, amount do
		local dot = particle(parent)
		dot.Size = UDim2.fromOffset(math.random(6, 10), math.random(10, 16))
		dot.BackgroundColor3 = CONFETTI[index % #CONFETTI + 1]
		dot.Position = UDim2.fromScale(math.random(), -0.03)
		tween(dot, 1.4 + math.random() * 1.4, {
			Position = UDim2.fromScale(dot.Position.X.Scale + (math.random() - 0.5) * 0.25, 1.05),
			Rotation = math.random(-360, 360),
		}, Enum.EasingStyle.Linear)
	end
end

local function layer(parent: Instance, name: string, z: number): Frame
	local frame = Ui.frame(parent, name)
	frame.Size = UDim2.fromScale(1, 1)
	frame.ZIndex = z
	return frame
end

local function flash(parent: Instance, color: Color3)
	local frame = layer(parent, "Clarao", 60)
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = 0.15
	tween(frame, 0.45, { BackgroundTransparency = 1 })
	task.delay(0.5, function()
		frame:Destroy()
	end)
end

local function rays(parent: Instance, color: Color3): () -> ()
	local holder = Ui.frame(parent, "Raios")
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.45)
	holder.Size = UDim2.fromOffset(820, 820)
	holder.ZIndex = 52
	for index = 1, 8 do
		local ray = Ui.frame(holder, "Raio", color)
		ray.AnchorPoint = Vector2.new(0.5, 0.5)
		ray.Position = UDim2.fromScale(0.5, 0.5)
		ray.Size = UDim2.new(0, 30, 1, 0)
		ray.Rotation = index * 180 / 8
		ray.BackgroundTransparency = 0.7
		ray.ZIndex = 52
		local fade = Instance.new("UIGradient")
		fade.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0.15),
			NumberSequenceKeypoint.new(1, 1),
		})
		fade.Rotation = 90
		fade.Parent = ray
	end
	local connection = RunService.RenderStepped:Connect(function(dt)
		holder.Rotation += dt * 30
	end)
	return function()
		connection:Disconnect()
		holder:Destroy()
	end
end

-- Zoom da câmera (FOV) e volta. Sempre devolve o FOV original.
local function zoom(): () -> ()
	local camera = workspace.CurrentCamera
	if camera == nil then
		return function() end
	end
	local original = camera.FieldOfView
	tween(camera, 0.35, { FieldOfView = math.max(40, original - 22) }, Enum.EasingStyle.Back)
	return function()
		tween(camera, 0.3, { FieldOfView = original })
	end
end

-- 3D: fantasma do slime esticando até a pistola, com partículas do elemento.
local function pull3d(payload: any, color: Color3, seconds: number, reduced: boolean)
	local at = payload.position
	local character = Players.LocalPlayer.Character
	local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
	if typeof(at) ~= "Vector3" or root == nil or not root:IsA("BasePart") then
		return
	end
	local ghost = Instance.new("Part")
	ghost.Name = "CapturaFantasma"
	ghost.Shape = Enum.PartType.Ball
	ghost.Material = Enum.Material.Neon
	ghost.Color = color
	ghost.Transparency = 0.25
	ghost.Anchored = true
	ghost.CanCollide = false
	ghost.CanQuery = false
	ghost.CanTouch = false
	ghost.CastShadow = false
	ghost.Size = Vector3.new(3, 3, 3)
	ghost.CFrame = CFrame.new(at)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	emitter.LightEmission = 0.8
	emitter.Rate = if reduced then 15 else 45
	emitter.Lifetime = NumberRange.new(0.3, 0.6)
	emitter.Speed = NumberRange.new(2, 5)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Size = NumberSequence.new(0.5, 0)
	emitter.Parent = ghost
	ghost.Parent = workspace
	local target = root.Position + root.CFrame.LookVector * 1.5 + Vector3.new(0, 0.5, 0)
	local direction = target - at
	local look = if direction.Magnitude > 0.1 then CFrame.lookAt(at, target) else CFrame.new(at)
	ghost.CFrame = look
	-- Estica no sentido do feixe (stretch), depois encolhe ao entrar (squash).
	tween(ghost, seconds * 0.4, { Size = Vector3.new(2, 2, 5) })
	task.delay(seconds * 0.35, function()
		tween(ghost, seconds * 0.65, {
			CFrame = CFrame.new(target) * look.Rotation,
			Size = Vector3.new(0.4, 0.4, 0.4),
			Transparency = 0.7,
		}, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end)
	task.delay(seconds + 0.1, function()
		emitter.Enabled = false
		ghost.Transparency = 1
	end)
	task.delay(seconds + 0.8, function()
		ghost:Destroy()
	end)
end

-- Frasco desenhado em UI (corpo, líquido do elemento, tampa).
local function drawFlask(parent: Instance, color: Color3, size: number): (Frame, UIStroke)
	local flask = Ui.frame(parent, "Frasco", Color3.fromRGB(220, 240, 255))
	flask.AnchorPoint = Vector2.new(0.5, 0.5)
	flask.Position = UDim2.fromScale(0.5, 0.42)
	flask.Size = UDim2.fromOffset(size * 0.7, size)
	flask.BackgroundTransparency = 0.35
	flask.ZIndex = 55
	Ui.corner(flask, math.floor(size * 0.2))
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.fromRGB(40, 60, 80)
	stroke.Parent = flask
	local liquid = Ui.frame(flask, "Liquido", color)
	liquid.AnchorPoint = Vector2.new(0.5, 1)
	liquid.Position = UDim2.fromScale(0.5, 0.95)
	liquid.Size = UDim2.fromScale(0.86, 0)
	liquid.ZIndex = 56
	Ui.corner(liquid, math.floor(size * 0.16))
	local cap = Ui.frame(flask, "Tampa", Color3.fromRGB(70, 80, 100))
	cap.AnchorPoint = Vector2.new(0.5, 1)
	cap.Position = UDim2.fromScale(0.5, 0.02)
	cap.Size = UDim2.fromScale(0.6, 0.14)
	cap.ZIndex = 57
	Ui.corner(cap, 4)
	tween(liquid, 0.3, { Size = UDim2.fromScale(0.86, 0.7) })
	return flask, stroke
end

local function shakeFlask(flask: Frame, plan: any, index: number)
	local strength = 8 + index * 5
	local step = plan.shakeSeconds / 4
	SettingsPanel.play("captura_balanco")
	tween(flask, step, { Rotation = strength })
	wait(step)
	tween(flask, step, { Rotation = -strength })
	wait(step)
	tween(flask, step, { Rotation = 0 })
	wait(step * 2)
end

local function stars(count: number, max: number): string
	local text = ""
	for index = 1, max do
		text ..= if index <= count then "★" else "☆"
	end
	return text
end

-- Cartão "Capturado!".
local function card(parent: Instance, payload: any, plan: any): Frame
	local def = config.slimesById[payload.slimeId]
	local style = RarityStyle.get(config, tostring(payload.rarityId))
	local width = if plan.tier == "quick" then 360 else 430
	local frame = Ui.frame(parent, "Cartao")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.45)
	frame.Size = UDim2.fromOffset(width, 250)
	frame.ZIndex = 70
	Ui.corner(frame, 14)
	RarityCard.paint(frame, config, tostring(payload.rarityId))
	local title = Ui.label(
		frame,
		if plan.special and payload.superRare
			then Locale.t("capture.superRare")
			else Locale.t("capture.success"),
		32,
		Color3.new(1, 1, 1)
	)
	title.Font = Enum.Font.GothamBlack
	title.TextXAlignment = Enum.TextXAlignment.Center
	title.TextStrokeTransparency = 0.2
	title.Size = UDim2.new(1, 0, 0, 40)
	title.Position = UDim2.fromOffset(0, 6)
	title.ZIndex = 72
	local portrait = SlimeVisual.portrait(frame, {
		slimeId = payload.slimeId,
		auraId = payload.auraId or "",
		cosmetics = {},
		stars = payload.stars or 0,
	}, config, UDim2.fromOffset(140, 140))
	portrait.BackgroundTransparency = 1
	portrait.Position = UDim2.fromOffset(12, 54)
	portrait.ZIndex = 71
	local info = Ui.frame(frame, "Info")
	info.Position = UDim2.fromOffset(160, 54)
	info.Size = UDim2.new(1, -170, 0, 190)
	info.ZIndex = 71
	Ui.list(info, 2)
	local lines = {
		{
			if def ~= nil then def.displayName else tostring(payload.slimeId),
			26,
			Enum.Font.GothamBlack,
		},
		{ style.displayName, 21, Enum.Font.GothamBold },
		{
			stars(tonumber(payload.stars) or 0, (config.Fusion or {}).maxStars or 5),
			24,
			Enum.Font.GothamBold,
		},
		{
			Locale.t(
				"capture.iv",
				{ avg = tostring(payload.ivAverage or 0), grade = tostring(payload.ivGrade or "-") }
			),
			20,
			Enum.Font.GothamBold,
		},
	}
	local aura = config.aurasById[payload.auraId or ""]
	if aura ~= nil then
		table.insert(lines, { `✨ aura {aura.displayName}`, 19, Enum.Font.GothamBold })
	end
	if payload.hidden == true then
		table.insert(lines, { "🔎 canto escondido", 18, Enum.Font.GothamBold })
	end
	for index, line in lines do
		local label = Ui.label(info, line[1], line[2], Color3.new(1, 1, 1))
		label.Font = line[3]
		label.TextStrokeTransparency = 0.25
		label.LayoutOrder = index
		label.ZIndex = 72
		label.Size = UDim2.new(1, 0, 0, line[2] + 6)
	end
	frame.Size = UDim2.fromOffset(width * 0.6, 150)
	tween(frame, 0.25, { Size = UDim2.fromOffset(width, 250) }, Enum.EasingStyle.Back)
	if plan.glow then
		local glow = Instance.new("UIStroke")
		glow.Thickness = 4
		glow.Color = rgb(style.gradient[1])
		glow.Transparency = 0
		glow.Parent = frame
		tween(glow, 0.6, { Thickness = 10, Transparency = 0.6 }, Enum.EasingStyle.Sine)
	end
	return frame
end

local function runOne(payload: any)
	local screen = gui :: ScreenGui
	local reduced = SettingsPanel.reduceFx() == true
	local plan = CaptureFxRules.plan(config, payload, reduced)
	local success = plan.result == "success"
	local style = RarityStyle.get(config, tostring(payload.rarityId))
	local rarityColor = rgb(style.gradient[1])
	local color = elementColor(tostring(payload.slimeId))
	skipFlag = false
	local cleanups: { () -> () } = {}

	local root = layer(screen, "Captura", 50)
	root.BackgroundColor3 = Color3.new(0, 0, 0)
	root.BackgroundTransparency = 1
	if plan.darken then
		tween(root, 0.3, { BackgroundTransparency = 0.35 })
	end
	-- Toque/clique em qualquer lugar pula (quick/glow); épico só pelo botão.
	local skipButton: GuiObject? = nil
	local function addSkip()
		if skipButton ~= nil then
			return
		end
		local button = Ui.button(
			root,
			Locale.t("capture.skip"),
			"normal",
			UDim2.fromOffset(110, 38),
			function()
				skipFlag = true
			end
		)
		button.AnchorPoint = Vector2.new(1, 1)
		button.Position = UDim2.new(1, -20, 1, -90)
		button.ZIndex = 90
		skipButton = button
	end
	if plan.skipAfter <= 0 then
		root.Active = true
		local catcher = Instance.new("TextButton")
		catcher.Name = "TocarParaPular"
		catcher.Text = ""
		catcher.BackgroundTransparency = 1
		catcher.Size = UDim2.fromScale(1, 1)
		catcher.ZIndex = 51
		catcher.Parent = root
		catcher.Activated:Connect(function()
			skipFlag = true
		end)
		if plan.tier ~= "quick" then
			addSkip()
		end
	else
		task.delay(plan.skipAfter, function()
			if root.Parent ~= nil then
				addSkip()
			end
		end)
	end
	if plan.zoom then
		table.insert(cleanups, zoom())
	end

	-- 1. Puxão do feixe (3D) e frasco aparecendo.
	SettingsPanel.play("captura_feixe")
	pull3d(payload, color, plan.pullSeconds, reduced)
	local flaskSize = if plan.tier == "quick" then 110 else 140
	local flask, flaskStroke = drawFlask(root, color, flaskSize)
	flask.Size = UDim2.fromOffset(0, 0)
	tween(
		flask,
		plan.pullSeconds,
		{ Size = UDim2.fromOffset(flaskSize * 0.7, flaskSize) },
		Enum.EasingStyle.Back
	)
	if plan.glow then
		flaskStroke.Color = rarityColor
		tween(flaskStroke, 0.4, { Thickness = 7 }, Enum.EasingStyle.Sine)
	end
	wait(plan.pullSeconds)

	-- 2. Balanços.
	for index = 1, plan.shakes do
		if skipFlag then
			break
		end
		shakeFlask(flask, plan, index)
	end

	local center = UDim2.fromScale(0.5, 0.42)
	if success then
		-- 3. Sucesso.
		SettingsPanel.play(plan.soundKey)
		if plan.flash then
			flash(root, rarityColor)
		end
		if plan.rays then
			table.insert(cleanups, rays(root, rarityColor))
		end
		burst(root, plan.particles, color, center)
		if plan.confetti then
			confetti(root, math.floor(plan.particles / 2))
		end
		flask:Destroy()
		card(root, payload, plan)
		wait(plan.cardSeconds)
	else
		-- 4. Escape: o frasco abre e o slime pula para fora.
		SettingsPanel.play("captura_escape")
		local cap = flask:FindFirstChild("Tampa")
		if cap ~= nil and cap:IsA("GuiObject") then
			tween(cap, 0.2, { Position = UDim2.fromScale(0.9, -0.4), Rotation = 50 })
		end
		local blob = Ui.frame(root, "Fujao", color)
		blob.AnchorPoint = Vector2.new(0.5, 0.5)
		blob.Position = UDim2.fromScale(0.5, 0.4)
		blob.Size = UDim2.fromOffset(40, 32)
		blob.ZIndex = 58
		Ui.corner(blob, 16)
		tween(
			blob,
			0.25,
			{ Position = UDim2.fromScale(0.58, 0.26), Size = UDim2.fromOffset(34, 44) },
			Enum.EasingStyle.Quad
		)
		task.delay(0.25, function()
			tween(blob, 0.35, {
				Position = UDim2.fromScale(0.68, 0.6),
				Size = UDim2.fromOffset(48, 26),
				BackgroundTransparency = 1,
			}, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end)
		burst(root, plan.particles, color, center)
		local label = Ui.label(
			root,
			if plan.result == "fled" then Locale.t("capture.fled") else Locale.t("capture.escaped"),
			30,
			Color3.fromRGB(255, 120, 110)
		)
		label.Font = Enum.Font.GothamBlack
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.TextStrokeTransparency = 0.2
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5, 0.62)
		label.Size = UDim2.fromOffset(300, 40)
		label.ZIndex = 72
		local liquid = flask:FindFirstChild("Liquido")
		if liquid ~= nil and liquid:IsA("GuiObject") then
			tween(liquid, 0.3, { Size = UDim2.fromScale(0.86, 0) })
		end
		wait(plan.cardSeconds)
	end

	for _, cleanup in cleanups do
		cleanup()
	end
	for _, dot in pool do
		dot.Visible = false
		dot.Parent = screen
	end
	root:Destroy()
end

function CaptureFx.mount(gameConfig: any)
	config = gameConfig
	local screen = Instance.new("ScreenGui")
	screen.Name = "Captura"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.DisplayOrder = 18
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	Ui.autoScale(screen)
	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = screen
	local size = ((config.RarityStyle or {}).capture or {}).poolSize or 80
	for index = 1, size do
		local dot = Instance.new("Frame")
		dot.Name = `P{index}`
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.BorderSizePixel = 0
		dot.Visible = false
		dot.ZIndex = 65
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.3, 0)
		corner.Parent = dot
		dot.Parent = screen
		table.insert(pool, dot)
	end
end

function CaptureFx.isPlaying(): boolean
	return playing
end

-- payload: ver BattleService.captureFx.
function CaptureFx.play(payload: any)
	if gui == nil or type(payload) ~= "table" or type(payload.slimeId) ~= "string" then
		return
	end
	-- Fila curta: no máximo 2 esperando (tiros seguidos não empilham animações).
	if #queue >= 2 then
		table.remove(queue, 1)
	end
	table.insert(queue, payload)
	if playing then
		return
	end
	playing = true
	task.spawn(function()
		while #queue > 0 do
			local ok, err = pcall(runOne, table.remove(queue, 1))
			if not ok then
				warn(`[Slime Mutation Lab] animação de captura: {tostring(err)}`)
				local root = (gui :: ScreenGui):FindFirstChild("Captura")
				if root ~= nil then
					root:Destroy()
				end
			end
		end
		playing = false
	end)
end

return CaptureFx
