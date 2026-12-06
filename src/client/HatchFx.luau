--!strict

-- Rodada 8 (0.2/0.7): animação de chocagem. O sorteio já aconteceu no servidor
-- (remote "EggOpened"); aqui só se mostra. Pular nunca muda o resultado.
--
-- 1 ovo: tela escurece, o ovo balança e racha aos poucos (som e tremor
-- crescentes), clarão e revelação do slime girando com nome, elemento(s),
-- raridade, IV, aura e "NOVO!". Cada raridade tem cor, partículas, duração e
-- raios próprios (Config/RarityStyle.hatch). Mítico: tela arco-íris, estrelas,
-- raios, explosão de brilho e música própria.
-- 3 ou 8 ovos: grade; os cartões abrem um a um e o efeito de fundo segue a
-- melhor raridade. Botão "Pular" sempre visível.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Ui = require(script.Parent:WaitForChild("Ui")) :: any
local SlimeVisual = require(script.Parent:WaitForChild("SlimeVisual")) :: any
local SettingsPanel = require(script.Parent:WaitForChild("SettingsPanel")) :: any
local RarityCard = require(script.Parent:WaitForChild("RarityCard")) :: any
local Shared = ReplicatedStorage:WaitForChild("Shared")
local RarityStyle = require(Shared:WaitForChild("RarityStyle")) :: any
local ElementIcon = require(Shared:WaitForChild("ElementIcon")) :: any

local HatchFx = {}

local config: any = nil
local gui: ScreenGui? = nil
local playing = false
local skipFlag = false
local queue: { any } = {}
local onFinished: (() -> ())? = nil

local function rgb(list: any): Color3
	return Color3.fromRGB(list[1], list[2], list[3])
end

local function tween(
	object: Instance,
	seconds: number,
	goal: { [string]: any },
	style: Enum.EasingStyle?
)
	local info = TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local handle = TweenService:Create(object, info, goal)
	handle:Play()
	return handle
end

-- Espera `seconds`, mas sai na hora se o jogador pular.
local function wait(seconds: number)
	local deadline = os.clock() + seconds
	while os.clock() < deadline and not skipFlag do
		task.wait()
	end
end

local function layer(parent: Instance, name: string, z: number): Frame
	local frame = Ui.frame(parent, name)
	frame.Size = UDim2.fromScale(1, 1)
	frame.ZIndex = z
	return frame
end

-- Ovo desenhado com peças de UI: oval com pintas e rachaduras escondidas.
local function drawEgg(
	parent: Instance,
	tierColor: any,
	spots: any,
	size: number
): (Frame, { Frame })
	local egg = Ui.frame(parent, "Ovo", rgb(tierColor or { 240, 230, 210 }))
	egg.AnchorPoint = Vector2.new(0.5, 0.5)
	egg.Position = UDim2.fromScale(0.5, 0.48)
	egg.Size = UDim2.fromOffset(size * 0.78, size)
	egg.ZIndex = 120
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = egg
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.fromRGB(60, 50, 40)
	stroke.Parent = egg
	local shine = Instance.new("UIGradient")
	shine.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(200, 200, 200))
	shine.Rotation = 60
	shine.Parent = egg
	for index = 1, 5 do
		local spot = Ui.frame(egg, "Pinta", rgb(spots or { 200, 180, 150 }))
		local s = 0.12 + (index % 3) * 0.05
		spot.Size = UDim2.fromScale(s, s * 0.78)
		spot.Position =
			UDim2.fromScale(0.15 + ((index * 37) % 60) / 100, 0.12 + ((index * 53) % 70) / 100)
		spot.ZIndex = 121
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = spot
	end
	local cracks = {}
	for index = 1, 6 do
		local crack = Ui.frame(egg, "Rachadura", Color3.fromRGB(40, 30, 25))
		crack.AnchorPoint = Vector2.new(0.5, 0.5)
		crack.Size = UDim2.new(0.42, 0, 0, 3)
		crack.Position = UDim2.fromScale(0.5 + (((index * 29) % 40) - 20) / 100, 0.3 + index * 0.07)
		crack.Rotation = ((index * 47) % 90) - 45
		crack.ZIndex = 122
		crack.Visible = false
		table.insert(cracks, crack)
	end
	return egg, cracks
end

-- Raios girando atrás do slime.
local function rays(parent: Instance, count: number, color: Color3): () -> ()
	if count <= 0 then
		return function() end
	end
	local holder = Ui.frame(parent, "Raios")
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.45)
	holder.Size = UDim2.fromOffset(900, 900)
	holder.ZIndex = 105
	for index = 1, count do
		local ray = Ui.frame(holder, "Raio", color)
		ray.AnchorPoint = Vector2.new(0.5, 0.5)
		ray.Position = UDim2.fromScale(0.5, 0.5)
		ray.Size = UDim2.new(0, 34, 1, 0)
		ray.Rotation = index * 180 / count
		ray.BackgroundTransparency = 0.72
		ray.ZIndex = 105
		local fade = Instance.new("UIGradient")
		fade.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0.1),
			NumberSequenceKeypoint.new(1, 1),
		})
		fade.Rotation = 90
		fade.Parent = ray
	end
	local connection = RunService.RenderStepped:Connect(function(dt)
		holder.Rotation += dt * 25
	end)
	return function()
		connection:Disconnect()
		holder:Destroy()
	end
end

-- Fundo arco-íris girando (Mítico).
local function rainbow(parent: Instance): () -> ()
	local frame = layer(parent, "ArcoIris", 101)
	frame.BackgroundColor3 = Color3.new(1, 1, 1)
	frame.BackgroundTransparency = 0.35
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 80, 80)),
		ColorSequenceKeypoint.new(0.2, Color3.fromRGB(255, 200, 60)),
		ColorSequenceKeypoint.new(0.4, Color3.fromRGB(90, 230, 110)),
		ColorSequenceKeypoint.new(0.6, Color3.fromRGB(70, 180, 255)),
		ColorSequenceKeypoint.new(0.8, Color3.fromRGB(170, 100, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 90, 200)),
	})
	gradient.Parent = frame
	local connection = RunService.RenderStepped:Connect(function(dt)
		gradient.Rotation = (gradient.Rotation + dt * 60) % 360
	end)
	return function()
		connection:Disconnect()
		frame:Destroy()
	end
end

-- Estrelas caindo.
local function stars(parent: Instance, amount: number)
	for _ = 1, amount do
		local star = Ui.label(parent, "★", math.random(14, 30), Color3.fromRGB(255, 240, 160))
		star.Size = UDim2.fromOffset(30, 30)
		star.TextXAlignment = Enum.TextXAlignment.Center
		star.Position = UDim2.fromScale(math.random(), -0.05)
		star.ZIndex = 130
		tween(star, 1.5 + math.random() * 1.5, {
			Position = UDim2.fromScale(star.Position.X.Scale + (math.random() - 0.5) * 0.2, 1.05),
			Rotation = math.random(-180, 180),
			TextTransparency = 0.6,
		}, Enum.EasingStyle.Linear)
	end
end

-- Explosão de partículas a partir do centro.
local function burst(parent: Instance, amount: number, color: Color3)
	for _ = 1, amount do
		local dot =
			Ui.frame(parent, "Particula", color:Lerp(Color3.new(1, 1, 1), math.random() * 0.5))
		local s = math.random(6, 14)
		dot.Size = UDim2.fromOffset(s, s)
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.Position = UDim2.fromScale(0.5, 0.48)
		dot.ZIndex = 125
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = dot
		local angle = math.random() * math.pi * 2
		local distance = 0.15 + math.random() * 0.35
		tween(dot, 0.6 + math.random() * 0.7, {
			Position = UDim2.fromScale(
				0.5 + math.cos(angle) * distance,
				0.48 + math.sin(angle) * distance
			),
			BackgroundTransparency = 1,
		})
		task.delay(1.4, function()
			dot:Destroy()
		end)
	end
end

local function flash(parent: Instance, color: Color3)
	local frame = layer(parent, "Clarao", 140)
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = 0
	tween(frame, 0.5, { BackgroundTransparency = 1 })
	task.delay(0.6, function()
		frame:Destroy()
	end)
end

-- Retrato girando (modelo dentro do ViewportFrame).
local function spinningPortrait(
	parent: GuiObject,
	row: any,
	size: number
): (ViewportFrame, () -> ())
	local visual = { slimeId = row.slimeId, auraId = row.auraId or "", cosmetics = {}, stars = 0 }
	local viewport = SlimeVisual.portrait(parent, visual, config, UDim2.fromOffset(size, size))
	viewport.BackgroundTransparency = 1
	local model = viewport:FindFirstChildWhichIsA("Model")
	local angle = 0
	local connection = RunService.RenderStepped:Connect(function(dt)
		angle += dt * 1.6
		if model ~= nil then
			model:PivotTo(CFrame.Angles(0, angle, 0))
		end
	end)
	return viewport, function()
		connection:Disconnect()
	end
end

local function infoBlock(parent: Instance, row: any, z: number, compact: boolean)
	local def = config.slimesById[row.slimeId]
	local style = RarityStyle.get(config, row.rarityId)
	local holder = Ui.frame(parent, "Info")
	holder.Size = UDim2.new(1, 0, 0, if compact then 46 else 120)
	holder.ZIndex = z
	Ui.list(holder, 2).HorizontalAlignment = Enum.HorizontalAlignment.Center
	local name = Ui.label(
		holder,
		if def ~= nil then def.displayName else row.slimeId,
		if compact then 12 else 30
	)
	name.Font = Enum.Font.GothamBlack
	name.TextXAlignment = Enum.TextXAlignment.Center
	name.TextStrokeTransparency = 0.3
	name.ZIndex = z
	name.LayoutOrder = 1
	if not compact and def ~= nil then
		local icons =
			ElementIcon.row(holder, def.elementId, def.secondaryElementId or "", 26, config, z)
		icons.LayoutOrder = 2
	end
	local parts = { style.displayName }
	local aura = config.aurasById[row.auraId or ""]
	if aura ~= nil then
		table.insert(parts, `aura {aura.displayName}`)
	end
	table.insert(parts, `IV {math.floor((tonumber(row.ivAverage) or 0) + 0.5)}%`)
	local detail = Ui.label(
		holder,
		table.concat(parts, " · "),
		if compact then 10 else 20,
		rgb(style.gradient[1])
	)
	detail.Font = Enum.Font.GothamBold
	detail.TextXAlignment = Enum.TextXAlignment.Center
	detail.TextStrokeTransparency = 0.2
	detail.ZIndex = z
	detail.LayoutOrder = 3
	if row.isNew == true then
		local new =
			Ui.label(holder, "NOVO!", if compact then 11 else 24, Color3.fromRGB(255, 230, 80))
		new.Font = Enum.Font.GothamBlack
		new.TextXAlignment = Enum.TextXAlignment.Center
		new.TextStrokeTransparency = 0
		new.ZIndex = z
		new.LayoutOrder = 4
	end
end

local function bestRarity(results: { any }): string
	local best = results[1].rarityId
	for _, row in results do
		if RarityStyle.order(config, row.rarityId) > RarityStyle.order(config, best) then
			best = row.rarityId
		end
	end
	return best
end

-- Balança e racha o ovo; tremor e som crescem a cada balanço.
local function crackSequence(root: Frame, payload: any, style: any, size: number): Frame
	local tier = payload.tier or {}
	local egg, cracks = drawEgg(root, tier.color, tier.spots, size)
	egg.Size = UDim2.fromOffset(0, 0)
	tween(egg, 0.35, { Size = UDim2.fromOffset(size * 0.78, size) }, Enum.EasingStyle.Back)
	wait(0.4)
	local shakes = style.hatch.shakes
	local shown = 0
	for index = 1, shakes do
		if skipFlag then
			break
		end
		local strength = 6 + index * 3
		tween(egg, 0.08, { Rotation = strength })
		wait(0.09)
		tween(egg, 0.08, { Rotation = -strength })
		wait(0.09)
		tween(egg, 0.06, { Rotation = 0 })
		local target = math.floor(index / shakes * style.hatch.cracks + 0.5)
		while shown < target and shown < #cracks do
			shown += 1
			cracks[shown].Visible = true
			SettingsPanel.play("racha")
		end
		wait(math.max(0.08, 0.35 - index * 0.03))
	end
	return egg
end

local function playSingle(root: Frame, payload: any, row: any)
	local style = RarityStyle.get(config, row.rarityId)
	local seconds = style.hatch.seconds
	local egg = crackSequence(root, payload, style, 220)
	if style.hatch.music then
		SettingsPanel.play("musica_mitico")
	end
	SettingsPanel.play(style.hatch.soundKey)
	egg:Destroy()
	flash(root, rgb(style.hatch.flash))
	local cleanups = {}
	if style.hatch.rainbow then
		table.insert(cleanups, rainbow(root))
	end
	table.insert(cleanups, rays(root, style.hatch.rays, rgb(style.gradient[1])))
	burst(root, style.hatch.particles, rgb(style.gradient[1]))
	if style.hatch.stars then
		stars(root, if style.hatch.rainbow then 40 else 18)
	end
	local stage = Ui.frame(root, "Palco")
	stage.AnchorPoint = Vector2.new(0.5, 0.5)
	stage.Position = UDim2.fromScale(0.5, 0.5)
	stage.Size = UDim2.fromOffset(420, 420)
	stage.ZIndex = 128
	local viewport, stop = spinningPortrait(stage, row, 260)
	viewport.AnchorPoint = Vector2.new(0.5, 0)
	viewport.Position = UDim2.fromScale(0.5, 0)
	viewport.ZIndex = 128
	viewport.Size = UDim2.fromOffset(0, 0)
	tween(viewport, 0.4, { Size = UDim2.fromOffset(260, 260) }, Enum.EasingStyle.Back)
	table.insert(cleanups, stop)
	local info = Ui.frame(stage, "Texto")
	info.Position = UDim2.fromOffset(0, 262)
	info.Size = UDim2.new(1, 0, 0, 150)
	info.ZIndex = 128
	infoBlock(info, row, 129, false)
	wait(seconds)
	for _, cleanup in cleanups do
		cleanup()
	end
	stage:Destroy()
end

local function playMany(root: Frame, payload: any)
	local results = payload.results
	local best = bestRarity(results)
	local style = RarityStyle.get(config, best)
	-- Um ovo só racha por todos; a grade revela um a um.
	local egg = crackSequence(root, payload, style, 160)
	egg:Destroy()
	SettingsPanel.play(style.hatch.soundKey)
	flash(root, rgb(style.hatch.flash))
	local cleanups = {}
	if style.hatch.rainbow then
		table.insert(cleanups, rainbow(root))
	end
	table.insert(cleanups, rays(root, style.hatch.rays, rgb(style.gradient[1])))
	if style.hatch.stars then
		stars(root, 24)
	end
	local columns = if #results <= 3 then #results else 4
	local cell = if #results <= 3 then 170 else 130
	local grid = Ui.frame(root, "Grade")
	grid.AnchorPoint = Vector2.new(0.5, 0.5)
	grid.Position = UDim2.fromScale(0.5, 0.47)
	local rowsCount = math.ceil(#results / columns)
	grid.Size = UDim2.fromOffset(columns * (cell + 8), rowsCount * (cell + 56))
	grid.ZIndex = 128
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(cell, cell + 48)
	layout.CellPadding = UDim2.fromOffset(8, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = grid
	for index, row in results do
		local slot = Ui.frame(grid, `Slot{index}`)
		slot.LayoutOrder = index
		slot.ZIndex = 128
		local card =
			RarityCard.create(slot, config, { rarityId = row.rarityId, size = cell, order = 1 })
		card.ZIndex = 128
		card.AutoButtonColor = false
		local _, stop = spinningPortrait(card, row, cell - 16)
		table.insert(cleanups, stop)
		for _, child in card:GetChildren() do
			if child:IsA("GuiObject") then
				child.ZIndex = 129
				child.Position = UDim2.fromOffset(8, 4)
			end
		end
		local text = Ui.frame(slot, "Texto")
		text.Position = UDim2.fromOffset(0, cell + 2)
		text.Size = UDim2.new(1, 0, 0, 46)
		infoBlock(text, row, 129, true)
		burst(
			root,
			math.floor(RarityStyle.get(config, row.rarityId).hatch.particles / 3),
			rgb(RarityStyle.get(config, row.rarityId).gradient[1])
		)
		wait(0.25)
	end
	wait(math.max(1.5, style.hatch.seconds * 0.6))
	for _, cleanup in cleanups do
		cleanup()
	end
	grid:Destroy()
end

local function runOne(payload: any)
	local screen = gui :: ScreenGui
	skipFlag = payload.skip == true
	local root = layer(screen, "Chocagem", 100)
	root.BackgroundColor3 = Color3.new(0, 0, 0)
	root.BackgroundTransparency = 1
	root.Active = true
	tween(root, 0.3, { BackgroundTransparency = 0.25 })
	local skip = Ui.button(root, "Pular ⏭", "normal", UDim2.fromOffset(120, 40), function()
		skipFlag = true
	end)
	skip.AnchorPoint = Vector2.new(1, 1)
	skip.Position = UDim2.new(1, -20, 1, -20)
	skip.ZIndex = 150
	local ok, err = pcall(function()
		if #payload.results == 1 then
			playSingle(root, payload, payload.results[1])
		else
			playMany(root, payload)
		end
	end)
	if not ok then
		warn(`[Slime Mutation Lab] animação de chocagem: {tostring(err)}`)
	end
	root:Destroy()
end

function HatchFx.mount(gameConfig: any)
	config = gameConfig
	local screen = Instance.new("ScreenGui")
	screen.Name = "Chocagem"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.DisplayOrder = 20
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	Ui.autoScale(screen)
	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = screen
end

function HatchFx.isPlaying(): boolean
	return playing
end

-- Chamado quando a fila esvazia (o painel usa para o auto-abrir).
function HatchFx.setOnFinished(callback: () -> ())
	onFinished = callback
end

-- payload = { key, results, tier = {color, spots}, skip = bool }
function HatchFx.play(payload: any)
	if
		gui == nil
		or type(payload) ~= "table"
		or type(payload.results) ~= "table"
		or #payload.results == 0
	then
		return
	end
	table.insert(queue, payload)
	if playing then
		return
	end
	playing = true
	task.spawn(function()
		while #queue > 0 do
			runOne(table.remove(queue, 1))
		end
		playing = false
		local callback = onFinished
		if callback ~= nil then
			callback()
		end
	end)
end

return HatchFx
