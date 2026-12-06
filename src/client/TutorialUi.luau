--!strict

-- Tutorial do primeiro acesso, lado do cliente:
-- - barreira local na porta do laboratório enquanto `tutorial.done` for false
--   (o servidor também puxa de volta quem sair: a regra vale lá);
-- - faixa de instrução no topo;
-- - quando o primeiro slime nasce: a porta some e uma seta (Beam) guia até a
--   primeira zona de caça por alguns segundos.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent:WaitForChild("Ui")) :: any

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldLayout = require(Shared:WaitForChild("WorldLayout")) :: any

local TutorialUi = {}

local banner: TextLabel? = nil
local barrier: BasePart? = nil
local guide: Folder? = nil
local wasDone: boolean? = nil

local function buildBarrier()
	if barrier ~= nil then
		return
	end
	local lab = WorldLayout.lab
	local part = Instance.new("Part")
	part.Name = "BarreiraTutorial"
	part.Anchored = true
	part.CanCollide = true
	part.Size = Vector3.new(lab.doorWidth, lab.doorHeight, 1)
	part.CFrame = CFrame.new(
		lab.center[1],
		WorldLayout.groundTop + lab.doorHeight / 2,
		lab.center[3] + lab.size[3] / 2
	)
	part.Material = Enum.Material.ForceField
	part.Color = Color3.fromRGB(126, 224, 164)
	part.Transparency = 0.2
	part.Parent = Workspace
	local sign = Instance.new("BillboardGui")
	sign.Size = UDim2.fromOffset(300, 50)
	sign.StudsOffset = Vector3.new(0, lab.doorHeight / 2 + 1.5, 0)
	sign.MaxDistance = 60
	sign.Parent = part
	local text = Ui.label(sign, "Choque seu primeiro ovo para abrir", 18, Ui.COLORS.accent)
	text.Size = UDim2.fromScale(1, 1)
	text.TextXAlignment = Enum.TextXAlignment.Center
	text.TextScaled = true
	barrier = part
end

local function clearGuide()
	if guide ~= nil then
		guide:Destroy()
		guide = nil
	end
end

local function startGuide(zoneId: string, seconds: number)
	clearGuide()
	local entry = WorldLayout.entryOf(zoneId)
	local character = Players.LocalPlayer.Character
	local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
	if entry == nil or root == nil then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "GuiaTutorial"
	folder.Parent = Workspace
	guide = folder
	local goal = Instance.new("Part")
	goal.Name = "Destino"
	goal.Anchored = true
	goal.CanCollide = false
	goal.CanQuery = false
	goal.Transparency = 1
	goal.Size = Vector3.one
	goal.Position = Vector3.new(entry[1], 3, entry[3])
	goal.Parent = folder
	local a1 = Instance.new("Attachment")
	a1.Parent = goal
	local a0 = Instance.new("Attachment")
	a0.Name = "GuiaTutorial"
	a0.Position = Vector3.new(0, -2, 0)
	a0.Parent = root
	local beam = Instance.new("Beam")
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Width0 = 1.2
	beam.Width1 = 1.2
	beam.FaceCamera = true
	beam.LightEmission = 1
	beam.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	beam.TextureMode = Enum.TextureMode.Wrap
	beam.TextureLength = 3
	beam.TextureSpeed = 2
	beam.Color = ColorSequence.new(Color3.fromRGB(126, 255, 170))
	beam.Parent = folder
	local marker = Instance.new("BillboardGui")
	marker.Size = UDim2.fromOffset(220, 50)
	marker.AlwaysOnTop = true
	marker.Parent = goal
	local text = Ui.label(marker, "▼ Primeira caça aqui", 18, Ui.COLORS.accent)
	text.Size = UDim2.fromScale(1, 1)
	text.TextXAlignment = Enum.TextXAlignment.Center
	text.TextScaled = true
	task.delay(seconds, function()
		if guide == folder then
			clearGuide()
			a0:Destroy()
		end
	end)
	-- Some quando o jogador chega na zona.
	task.spawn(function()
		while guide == folder do
			local p = (root :: BasePart).Position
			if WorldLayout.zoneAt({ p.X, p.Y, p.Z }, 0) == zoneId then
				clearGuide()
				a0:Destroy()
				if banner ~= nil then
					banner.Visible = false
				end
				return
			end
			task.wait(0.5)
		end
	end)
end

-- Rodada 12: dicas de uma vez só (shared/Hints): mostradas ~14 s e marcadas
-- como vistas no servidor (remote "DicaVista").
local hintRemote: RemoteEvent? = nil
local hintsShown: { [string]: boolean } = {}
local guiding = false
local HINT_SECONDS = 14

function TutorialUi.mount(gui: ScreenGui, dicaVista: RemoteEvent?)
	hintRemote = dicaVista
	local label = Ui.label(gui, "", 15, Ui.COLORS.ink)
	label.Name = "Tutorial"
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.new(0.5, 0, 0, 104)
	-- Rodada 10 (UI mobile/PC): largura relativa com teto. Antes eram 560 px fixos,
	-- que passavam da tela do celular em pé, e em tela pequena a última palavra
	-- sumia (texto 1 px mais largo que o espaço dentro do padding).
	label.Size = UDim2.fromScale(0.92, 0)
	label.AutomaticSize = Enum.AutomaticSize.Y
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(560, math.huge)
	limit.Parent = label
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.BackgroundColor3 = Ui.COLORS.accentDark
	label.BackgroundTransparency = 0.15
	label.Font = Enum.Font.GothamBold
	label.Visible = false
	Ui.corner(label, 8)
	Ui.textPadding(label, 8)
	banner = label
	-- O aviso (toast) fica logo acima; se ele quebrar em 2+ linhas, a faixa desce.
	local toast = gui:FindFirstChild("Aviso")
	if toast ~= nil and toast:IsA("GuiObject") then
		local baseY = label.Position.Y.Offset
		local function follow()
			local bottom = toast.Position.Y.Offset + toast.Size.Y.Offset + 6
			local y = if toast.Visible then math.max(baseY, bottom) else baseY
			label.Position = UDim2.new(0.5, 0, 0, y)
		end
		toast:GetPropertyChangedSignal("Visible"):Connect(follow)
		toast:GetPropertyChangedSignal("Size"):Connect(follow)
		follow()
	end
end

-- Chamado a cada snapshot completo.
function TutorialUi.render(state: any)
	local tutorial = if type(state) == "table" then state.tutorial else nil
	if type(tutorial) ~= "table" then
		return
	end
	local done = tutorial.done == true
	local label = banner :: TextLabel
	if not done then
		buildBarrier()
		label.Text =
			"TUTORIAL: vá até a Incubadora (aperte E) e escolha o elemento do seu primeiro slime."
		label.Visible = true
	else
		if barrier ~= nil then
			barrier:Destroy()
			barrier = nil
		end
		if wasDone == false then
			label.Text =
				`A porta abriu! Siga a seta verde até a {tostring(tutorial.firstZoneName)}, mire e clique no slime para lutar (ou aperte E). Quando ele cair atordoado, segure o clique nele para aspirar: a 1ª captura é garantida!`
			label.Visible = true
			guiding = true
			startGuide(tostring(tutorial.firstZoneId), tonumber(tutorial.guideSeconds) or 60)
			task.delay(tonumber(tutorial.guideSeconds) or 60, function()
				label.Visible = false
				guiding = false
			end)
		elseif wasDone == nil then
			label.Visible = false
		end
		local hint = tutorial.hint
		if
			not guiding
			and type(hint) == "table"
			and type(hint.id) == "string"
			and not hintsShown[hint.id]
		then
			local id = hint.id
			hintsShown[id] = true
			label.Text = `💡 {tostring(hint.text)}`
			label.Visible = true
			task.delay(HINT_SECONDS, function()
				if label.Text == `💡 {tostring(hint.text)}` then
					label.Visible = false
				end
			end)
			if hintRemote ~= nil then
				hintRemote:FireServer(id)
			end
		end
	end
	wasDone = done
end

return TutorialUi
