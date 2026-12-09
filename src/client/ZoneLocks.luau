--!strict

-- Rodada 12: nível das áreas claro no cliente (playtest: com nível 2 as outras
-- áreas pareciam "fechadas ou bugadas").
--   * placas "🔒 Nível X necessário" (portais, barreiras, pontos de viagem):
--     somem para quem já tem o nível (atributo NivelZona na peça);
--   * paredes vermelhas da barreira: ficam invisíveis para quem já liberou;
--   * linha "Próxima área: <Zona> no nível X" com barra, embaixo do nível;
--   * remote "ZonaLiberada": faixa "Nova área liberada!", som e uma seta
--     (Beam) do personagem até a entrada da área por um minuto.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Ui = require(script.Parent:WaitForChild("Ui")) :: any
local SettingsPanel = require(script.Parent:WaitForChild("SettingsPanel")) :: any
local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldLayout = require(Shared:WaitForChild("WorldLayout")) :: any

local ZoneLocks = {}

local ARROW_SECONDS = 60
local GREEN = Color3.fromRGB(120, 255, 140)

local nextLine: TextLabel? = nil
local nextFill: Frame? = nil
local nextHolder: Frame? = nil
local banner: TextLabel? = nil
local arrowToken = 0
local lastLevel = -1

local function myLevel(state: any): number
	local level = if type(state) == "table" and type(state.level) == "table"
		then state.level.level
		else nil
	return tonumber(level) or tonumber(Players.LocalPlayer:GetAttribute("Nivel")) or 1
end

-- Esconde placas e paredes das áreas que o jogador já liberou.
local function applyLocks(level: number)
	local world = Workspace:FindFirstChild("Mundo")
	local roots = { world or Workspace }
	for _, root in roots do
		for _, item in root:GetDescendants() do
			local needed = item:GetAttribute("NivelZona")
			if type(needed) == "number" and not item:IsA("Model") then
				local open = level >= needed
				if item:IsA("BasePart") then
					if string.sub(item.Name, 1, 9) == "Barreira_" then
						item.LocalTransparencyModifier = if open then 1 else 0
					end
					for _, child in item:GetChildren() do
						if child:IsA("BillboardGui") and child.Name == "PlacaCadeado" then
							child.Enabled = not open
						end
					end
				end
			end
		end
	end
end

local function mountNextLine(gui: ScreenGui)
	local anchor = gui:FindFirstChild("NivelJogador") :: Frame?
	local holder = Instance.new("Frame")
	holder.Name = "ProximaArea"
	holder.AnchorPoint = Vector2.new(0.5, 0)
	if anchor ~= nil then
		holder.Position = anchor.Position + UDim2.fromOffset(0, anchor.Size.Y.Offset + 2)
		holder.Size = UDim2.fromOffset(anchor.Size.X.Offset, 16)
	else
		holder.Position = UDim2.new(0.5, 0, 0, 96)
		holder.Size = UDim2.fromOffset(360, 16)
	end
	holder.BackgroundColor3 = Color3.fromRGB(30, 30, 44)
	holder.BackgroundTransparency = 0.35
	holder.BorderSizePixel = 0
	holder.Visible = false
	holder.Parent = gui
	Ui.corner(holder, 5)
	local bar = Instance.new("Frame")
	bar.Name = "Preenchimento"
	bar.Size = UDim2.fromScale(0, 1)
	bar.BackgroundColor3 = Color3.fromRGB(110, 200, 255)
	bar.BackgroundTransparency = 0.25
	bar.BorderSizePixel = 0
	bar.Parent = holder
	Ui.corner(bar, 5)
	local text = Ui.label(holder, "", 11, Color3.new(1, 1, 1))
	text.Size = UDim2.fromScale(1, 1)
	text.TextXAlignment = Enum.TextXAlignment.Center
	text.Font = Enum.Font.GothamBold
	text.TextStrokeTransparency = 0.3
	text.ZIndex = 3
	nextHolder = holder
	nextFill = bar
	nextLine = text
end

local function showBanner(text: string)
	local label = banner
	if label == nil then
		return
	end
	label.Text = text
	label.Visible = true
	local token = arrowToken
	task.delay(6, function()
		if arrowToken == token then
			label.Visible = false
		end
	end)
end

-- Seta do personagem até a entrada da área recém-liberada.
local function pointTo(biomeId: string)
	local entry = WorldLayout.entryOf(biomeId)
	local character = Players.LocalPlayer.Character
	local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
	if entry == nil or root == nil then
		return
	end
	arrowToken += 1
	local token = arrowToken
	local target = Instance.new("Part")
	target.Name = "SetaNovaArea"
	target.Anchored = true
	target.CanCollide = false
	target.CanQuery = false
	target.CanTouch = false
	target.Transparency = 1
	target.Size = Vector3.new(1, 1, 1)
	target.Position = Vector3.new(entry[1], (WorldLayout.groundTop or 0) + 4, entry[3])
	target.Parent = Workspace
	local a0 = Instance.new("Attachment")
	a0.Parent = root
	local a1 = Instance.new("Attachment")
	a1.Parent = target
	local beam = Instance.new("Beam")
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Color = ColorSequence.new(GREEN)
	beam.LightEmission = 1
	beam.FaceCamera = true
	beam.Width0 = 1.2
	beam.Width1 = 0.4
	beam.Texture = "rbxassetid://446111271"
	beam.TextureMode = Enum.TextureMode.Static
	beam.TextureLength = 4
	beam.TextureSpeed = 1.5
	beam.Transparency = NumberSequence.new(0.2)
	beam.Parent = target
	local mark = Instance.new("BillboardGui")
	mark.Size = UDim2.fromOffset(220, 50)
	mark.AlwaysOnTop = true
	mark.StudsOffset = Vector3.new(0, 4, 0)
	mark.Parent = target
	local label = Ui.label(mark, "⬇ Nova área", 22, GREEN)
	label.Size = UDim2.fromScale(1, 1)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.Font = Enum.Font.GothamBlack
	label.TextStrokeTransparency = 0
	task.delay(ARROW_SECONDS, function()
		target:Destroy()
		a0:Destroy()
		local _ = token
	end)
end

function ZoneLocks.mount(
	gui: ScreenGui,
	_config: any,
	remote: RemoteEvent?,
	showToast: (string) -> ()
)
	mountNextLine(gui)
	local big = Ui.label(gui, "", 34, GREEN)
	big.Name = "NovaArea"
	big.AnchorPoint = Vector2.new(0.5, 0.5)
	big.Position = UDim2.fromScale(0.5, 0.4)
	big.Size = UDim2.fromOffset(700, 56)
	big.TextXAlignment = Enum.TextXAlignment.Center
	big.Font = Enum.Font.GothamBlack
	big.TextStrokeTransparency = 0
	big.TextStrokeColor3 = Color3.fromRGB(10, 60, 20)
	big.Visible = false
	big.ZIndex = 41
	banner = big
	if remote ~= nil then
		remote.OnClientEvent:Connect(function(payload: any)
			if type(payload) ~= "table" then
				return
			end
			local name = tostring(payload.name or "")
			-- Depois da faixa de "Subiu de nível" (LevelHud), para não sobrepor.
			task.delay(2.5, function()
				SettingsPanel.play("levelUp")
				pointTo(tostring(payload.biomeId or ""))
				showBanner(`🔓 Nova área liberada: {name}!`)
				showToast(`Nova área liberada: {name}! Siga a seta verde até a entrada.`)
			end)
		end)
	end
	-- Placas e paredes que chegam depois (streaming) também respeitam o nível.
	local world = Workspace:FindFirstChild("Mundo") or Workspace
	world.DescendantAdded:Connect(function(item)
		if lastLevel >= 0 and item:IsA("BillboardGui") and item.Name == "PlacaCadeado" then
			local part = item.Parent
			local needed = if part ~= nil then part:GetAttribute("NivelZona") else nil
			if type(needed) == "number" then
				item.Enabled = lastLevel < needed
			end
		elseif
			lastLevel >= 0
			and item:IsA("BasePart")
			and string.sub(item.Name, 1, 9) == "Barreira_"
		then
			local needed = item:GetAttribute("NivelZona")
			if type(needed) == "number" and lastLevel >= needed then
				item.LocalTransparencyModifier = 1
			end
		end
	end)
end

function ZoneLocks.render(state: any)
	local level = myLevel(state)
	if level ~= lastLevel then
		lastLevel = level
		applyLocks(level)
	end
	local holder, text, fill = nextHolder, nextLine, nextFill
	if holder == nil or text == nil or fill == nil then
		return
	end
	local area = if type(state) == "table" then state.nextArea else nil
	if type(area) ~= "table" then
		holder.Visible = false
		return
	end
	holder.Visible = true
	text.Text =
		`Próxima área: {tostring(area.name)} no nível {tostring(area.level)} · faltam {tostring(
			area.xpMissing or 0
		)} XP`
	fill.Size = UDim2.fromScale(math.clamp(tonumber(area.fraction) or 0, 0, 1), 1)
end

return ZoneLocks
