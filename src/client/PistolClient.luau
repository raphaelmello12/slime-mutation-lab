--!strict

-- Rodada 12: a Pistola de Vácuo é o centro da caça (playtest: "a pistola não
-- serve para nada"). Tudo aqui é pedido; o servidor confere e decide
-- (BattleService, remote "Pistola", regras em shared/GunRules).
--
--   * Mirar e clicar/tocar num slime selvagem com a pistola começa a luta de
--     longe (alcance da pistola). Mira com ajuda: sem acerto direto, pega o
--     selvagem mais perto do cursor na tela.
--   * Quando o selvagem cai atordoado, a pistola equipa sozinha. Segurar o
--     clique/toque no slime aspira: feixe na cor da carga (com o brilho da skin),
--     barra de progresso. Soltar antes cancela sem gastar a carga.
--   * Seletor de carga compacto na HUD da pistola: teclas 1-4 no PC, botões
--     pequenos no celular, cada um com a chance de captura AGORA. No celular há
--     também o botão grande "Aspirar" (segurar), sem precisar mirar.
--   * Tecla Q (ou o botão 🔫) guarda/equipa a pistola. A barra de ferramentas do
--     Roblox fica escondida (as teclas 1-4 são das cargas).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Ui = require(script.Parent:WaitForChild("Ui")) :: any
local SettingsPanel = require(script.Parent:WaitForChild("SettingsPanel")) :: any

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GunRules = require(Shared:WaitForChild("GunRules")) :: any

local PistolClient = {}

local GUN_NAME = "Pistola de Vácuo"
local AIM_ASSIST_PIXELS = 80
local SHORT_NAMES: { [string]: string } = {
	carga_basica = "Básica",
	carga_boa = "Boa",
	carga_super = "Super",
	carga_mestra = "Mestra",
}

local player = Players.LocalPlayer
local config: any = nil
local remote: RemoteEvent? = nil
local toast: (string) -> () = function(_text: string) end
local getState: () -> any = function()
	return nil
end

local battle: any = nil -- último payload da luta (remote "Battle")
local selectedCharge = "carga_basica"
local holder: Frame? = nil
local chargeButtons: { [string]: TextButton } = {}
local hint: TextLabel? = nil
local progressBack: Frame? = nil
local progressFill: Frame? = nil
local progressText: TextLabel? = nil
local aspireButton: TextButton? = nil
local gunButton: TextButton? = nil
local touchOnly = false

-- Aspiração em andamento (relógio do cliente só para a barra; o servidor mede o dele).
local aspiring: { sessionId: number, startedAt: number, seconds: number, sent: boolean }? = nil
local beamPart: BasePart? = nil
local glowPart: BasePart? = nil
local lastFightRequest = 0

local function wildFolder(): Instance?
	local world = Workspace:FindFirstChild("Mundo")
	return if world ~= nil then world:FindFirstChild("Selvagens") else nil
end

local function character(): Model?
	return player.Character
end

local function humanoid(): Humanoid?
	local model = character()
	return if model ~= nil then model:FindFirstChildOfClass("Humanoid") else nil
end

local function rootPart(): BasePart?
	local model = character()
	local root = if model ~= nil then model:FindFirstChild("HumanoidRootPart") else nil
	return if root ~= nil and root:IsA("BasePart") then root else nil
end

local function findGun(): Tool?
	for _, container in { character(), player:FindFirstChild("Backpack") } do
		local found = if container ~= nil then container:FindFirstChild(GUN_NAME) else nil
		if found ~= nil and found:IsA("Tool") then
			return found
		end
	end
	return nil
end

local function gunEquipped(): boolean
	local model = character()
	local tool = if model ~= nil then model:FindFirstChild(GUN_NAME) else nil
	return tool ~= nil and tool:IsA("Tool")
end

local function equipGun()
	local tool = findGun()
	local hum = humanoid()
	if tool ~= nil and hum ~= nil and tool.Parent ~= character() then
		hum:EquipTool(tool)
	end
end

local function toggleGun()
	local hum = humanoid()
	if hum == nil then
		return
	end
	if gunEquipped() then
		hum:UnequipTools()
	else
		equipGun()
	end
end

local function range(): number
	local state = getState()
	local gun = if state ~= nil then state.gun else nil
	return tonumber(if battle ~= nil then battle.gunRange else nil)
		or tonumber(if type(gun) == "table" then gun.range else nil)
		or 30
end

local function aspireSeconds(): number
	local state = getState()
	local gun = if state ~= nil then state.gun else nil
	return tonumber(if battle ~= nil then battle.aspireSeconds else nil)
		or tonumber(if type(gun) == "table" then gun.aspireSeconds else nil)
		or 2
end

-- Modelo do selvagem a partir de uma peça atingida.
local function wildModelOf(part: Instance?): Model?
	local folder = wildFolder()
	local current = part
	while current ~= nil and current ~= folder do
		if current:IsA("Model") and current:GetAttribute("Chave") ~= nil then
			return current
		end
		current = current.Parent
	end
	return nil
end

-- Selvagem sob o cursor/toque (com ajuda de mira).
local function wildUnderPointer(): Model?
	local camera = Workspace.CurrentCamera
	local folder = wildFolder()
	if camera == nil or folder == nil then
		return nil
	end
	local mouse = UserInputService:GetMouseLocation()
	local ray = camera:ViewportPointToRay(mouse.X, mouse.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { folder }
	local hit = Workspace:Raycast(ray.Origin, ray.Direction * 600, params)
	local model = if hit ~= nil then wildModelOf(hit.Instance) else nil
	if model ~= nil then
		return model
	end
	-- Ajuda de mira: o selvagem mais perto do cursor na tela.
	local best, bestDistance = nil, AIM_ASSIST_PIXELS
	for _, child in folder:GetChildren() do
		if child:IsA("Model") and child.PrimaryPart ~= nil then
			local screen, visible = camera:WorldToViewportPoint(child.PrimaryPart.Position)
			if visible then
				local distance = (Vector2.new(screen.X, screen.Y) - mouse).Magnitude
				if distance < bestDistance then
					best, bestDistance = child, distance
				end
			end
		end
	end
	return best
end

local function fightModel(): Model?
	local key = if battle ~= nil then battle.wildKey else nil
	local folder = wildFolder()
	if type(key) ~= "string" or key == "" or folder == nil then
		return nil
	end
	for _, child in folder:GetChildren() do
		if child:GetAttribute("Chave") == key then
			return child :: Model
		end
	end
	return nil
end

local function inWildFight(): boolean
	return battle ~= nil and battle.active == true and battle.kind == "wild"
end

local function stunned(): boolean
	return inWildFight() and battle.status == "stunned"
end

local function rowFor(chargeId: string): any?
	for _, row in (if battle ~= nil then battle.captureRows else nil) or {} do
		if row.chargeId == chargeId then
			return row
		end
	end
	return nil
end

local function ownedOf(chargeId: string): number
	local row = rowFor(chargeId)
	if row ~= nil then
		return tonumber(row.owned) or 0
	end
	local state = getState()
	for _, charge in (if state ~= nil then state.charges else nil) or {} do
		if charge.id == chargeId then
			return tonumber(charge.owned) or 0
		end
	end
	return 0
end

-- Feixe ------------------------------------------------------------------------

local function nozzle(): BasePart?
	local model = character()
	local tool = if model ~= nil then model:FindFirstChild(GUN_NAME) else nil
	local part = if tool ~= nil
		then (tool:FindFirstChild("Bico") or tool:FindFirstChild("Handle"))
		else nil
	return if part ~= nil and part:IsA("BasePart") then part else nil
end

-- Cor do brilho da skin (o aro da pistola é pintado pela skin: shared/GunSkin).
local function skinGlow(): Color3
	local model = character()
	local tool = if model ~= nil then model:FindFirstChild(GUN_NAME) else nil
	local ring = if tool ~= nil then tool:FindFirstChild("AroBrilho") else nil
	return if ring ~= nil and ring:IsA("BasePart") then ring.Color else Ui.COLORS.accent
end

local function clearBeam()
	if beamPart ~= nil then
		beamPart:Destroy()
		beamPart = nil
	end
	if glowPart ~= nil then
		glowPart:Destroy()
		glowPart = nil
	end
end

local function makeBeamPart(name: string, color: Color3, transparency: number): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Transparency = transparency
	part.Parent = Workspace
	return part
end

local function updateBeam()
	local from = nozzle()
	local target = fightModel()
	if from == nil or target == nil or target.PrimaryPart == nil then
		clearBeam()
		return
	end
	local rgb = GunRules.chargeColor(selectedCharge)
	local color = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	if beamPart == nil then
		beamPart = makeBeamPart("FeixeVacuo", color, 0.15)
		glowPart = makeBeamPart("FeixeBrilhoSkin", skinGlow(), 0.7)
	end
	local a = from.Position
	local b = (target.PrimaryPart :: BasePart).Position
	local offset = b - a
	local length = math.max(0.1, offset.Magnitude)
	local pulse = 0.22 + 0.06 * math.sin(os.clock() * 18)
	local core = beamPart :: BasePart
	core.Color = color
	core.Size = Vector3.new(pulse, pulse, length)
	core.CFrame = CFrame.lookAt(a + offset / 2, b)
	local glow = glowPart :: BasePart
	glow.Size = Vector3.new(pulse * 3, pulse * 3, length)
	glow.CFrame = core.CFrame
end

-- Barra de progresso ----------------------------------------------------------

local function setProgress(fraction: number?, text: string?)
	local back = progressBack
	if back == nil then
		return
	end
	if fraction == nil then
		back.Visible = false
		return
	end
	back.Visible = true
	(progressFill :: Frame).Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1);
	(progressText :: TextLabel).Text = text or ""
end

local function stopAspire(send: boolean)
	local current = aspiring
	aspiring = nil
	clearBeam()
	setProgress(nil)
	if send and current ~= nil and not current.sent and remote ~= nil then
		(remote :: RemoteEvent):FireServer("soltar")
	end
end

local function startAspire()
	if aspiring ~= nil or not stunned() or remote == nil then
		return
	end
	if ownedOf(selectedCharge) <= 0 then
		toast(
			"Você não tem essa carga. Escolha outra (teclas 1-4) ou compre com moedas: menu 💰 Cargas ou Vendedor de Cargas."
		)
		return
	end
	equipGun()
	local seconds = aspireSeconds()
	aspiring = {
		sessionId = battle.id,
		startedAt = os.clock(),
		seconds = seconds,
		sent = false,
	}
	SettingsPanel.play("captura_feixe");
	(remote :: RemoteEvent):FireServer("aspirar", battle.id, battle.wildKey, selectedCharge)
end

-- Rodada 15: o clique caiu em cima da interface do jogo (painel da luta, Bolsa,
-- HUD)? Então não atira (GunRules.pointerBlocked).
local function pointerOverUi(): boolean
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local hud = if playerGui ~= nil then playerGui:FindFirstChild("SlimeMutationLab") else nil
	if playerGui == nil or hud == nil then
		return false
	end
	local location = UserInputService:GetMouseLocation()
	local inset = GuiService:GetGuiInset()
	local entries = {}
	for _, object in playerGui:GetGuiObjectsAtPosition(location.X, location.Y - inset.Y) do
		if object:IsDescendantOf(hud) then
			local passThrough = progressBack ~= nil
				and (object == progressBack or object:IsDescendantOf(progressBack))
			table.insert(entries, {
				visible = object.Visible,
				transparency = object.BackgroundTransparency,
				interactive = object:IsA("GuiButton") or object:IsA("TextBox"),
				passThrough = passThrough,
			})
		end
	end
	return GunRules.pointerBlocked(entries)
end

-- Clique/toque com a pistola: lutar ou começar a aspirar.
local function onPress()
	if pointerOverUi() then
		return
	end
	if stunned() then
		local target = wildUnderPointer()
		local mine = fightModel()
		if target ~= nil and mine ~= nil and target ~= mine then
			toast("Mire no slime da SUA luta para aspirar.")
			return
		end
		startAspire()
		return
	end
	if inWildFight() then
		toast("Vença a luta primeiro: aspire quando ele cair atordoado.")
		return
	end
	if battle ~= nil and battle.active == true then
		return
	end
	local target = wildUnderPointer()
	if target == nil then
		toast("Mire e clique num slime selvagem para lutar.")
		return
	end
	if target:GetAttribute("Estado") ~= "livre" then
		toast("Esse slime já está em luta com outro jogador.")
		return
	end
	local root = rootPart()
	if root ~= nil and target.PrimaryPart ~= nil then
		local distance = (root.Position - target.PrimaryPart.Position).Magnitude
		if distance > range() + 4 then
			toast(
				`Longe demais ({math.floor(distance)} studs; alcance {math.floor(range())}). Chegue mais perto ou melhore o alcance da pistola.`
			)
			return
		end
	end
	local now = os.clock()
	if now - lastFightRequest < 0.5 then
		return
	end
	lastFightRequest = now
	if remote ~= nil then
		(remote :: RemoteEvent):FireServer("lutar", target:GetAttribute("Chave"))
	end
end

local function onRelease()
	if aspiring ~= nil then
		stopAspire(true)
		toast("Você soltou: a carga não foi gasta.")
	end
end

-- HUD da pistola --------------------------------------------------------------

local function selectCharge(chargeId: string)
	selectedCharge = chargeId
	PistolClient.refresh()
end

-- Escolha vinda de outra tela (luta/loja).
function PistolClient.select(chargeId: string)
	selectCharge(chargeId)
end

function PistolClient.selectedCharge(): string
	return selectedCharge
end

-- Painel aberto (Armazém, Loja...): a HUD da pistola sai da frente.
local panelOpen = false
function PistolClient.setHidden(hidden: boolean)
	if panelOpen ~= hidden then
		panelOpen = hidden
		PistolClient.refresh()
	end
end

function PistolClient.refresh()
	local frame = holder
	if frame == nil or config == nil then
		return
	end
	local visible = (gunEquipped() or inWildFight()) and not panelOpen
	frame.Visible = visible
	for index, charge in config.Charges do
		local button = chargeButtons[charge.id]
		if button ~= nil then
			local owned = ownedOf(charge.id)
			local row = rowFor(charge.id)
			local chanceText = if row ~= nil
				then " " .. Ui.formatPercent(tonumber(row.chance) or 0)
				else ""
			local key = if touchOnly then "" else `[{index}] `
			button.Text =
				`{key}{SHORT_NAMES[charge.id] or charge.displayName}{chanceText} ×{owned}`
			local rgb = GunRules.chargeColor(charge.id)
			local color = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
			button.BackgroundColor3 = if owned <= 0
				then Ui.COLORS.disabled
				elseif charge.id == selectedCharge then color:Lerp(Color3.new(0, 0, 0), 0.35)
				else Ui.COLORS.panelAlt
			local stroke = button:FindFirstChildOfClass("UIStroke")
			if stroke ~= nil then
				stroke.Color = color
				stroke.Thickness = if charge.id == selectedCharge then 3 else 1
			end
		end
	end
	local text = ""
	if stunned() then
		local left = math.ceil(tonumber(battle.stunnedLeft) or 0)
		text = if touchOnly
			then `ATORDOADO! Segure "Aspirar" ou segure o toque no slime ({left} s).`
			else `ATORDOADO! Segure o clique no slime para aspirar ({left} s).`
	elseif inWildFight() then
		text = "Lutando... quando ele cair atordoado, segure para aspirar."
	else
		text = `Mire e clique no slime para lutar (alcance {math.floor(range())} studs).`
	end
	if hint ~= nil then
		hint.Text = text
	end
	if aspireButton ~= nil then
		aspireButton.Visible = touchOnly and stunned() and not panelOpen
	end
	if gunButton ~= nil then
		-- Rodada 17: com um painel aberto o botão some (o painel cobre a coluna
		-- da direita em pé e no PC; a tecla Q continua valendo).
		gunButton.Visible = not panelOpen
		gunButton.Text = if gunEquipped() then "🔫 Guardar (Q)" else "🔫 Pistola (Q)"
		if touchOnly then
			gunButton.Text = if gunEquipped() then "🔫 Guardar" else "🔫 Pistola"
		end
	end
end

-- Chamado a cada payload da luta.
function PistolClient.onBattle(payload: any)
	if type(payload) ~= "table" then
		return
	end
	local wasStunned = stunned()
	if payload.active ~= true then
		if battle == nil or payload.id == nil or payload.id == battle.id then
			battle = nil
			stopAspire(false)
		end
		PistolClient.refresh()
		return
	end
	battle = payload
	if aspiring ~= nil and aspiring.sessionId ~= payload.id then
		stopAspire(false)
	end
	-- Selvagem atordoado: a pistola equipa sozinha.
	if not wasStunned and stunned() then
		equipGun()
	end
	if not stunned() and aspiring ~= nil then
		stopAspire(false)
	end
	PistolClient.refresh()
end

local function hookTool(tool: Instance)
	if not tool:IsA("Tool") or tool.Name ~= GUN_NAME or tool:GetAttribute("GanchoPistola") then
		return
	end
	tool:SetAttribute("GanchoPistola", true)
	tool.Activated:Connect(onPress)
	tool.Deactivated:Connect(onRelease)
	tool.Equipped:Connect(PistolClient.refresh)
	tool.Unequipped:Connect(function()
		if aspiring ~= nil then
			stopAspire(true)
		end
		PistolClient.refresh()
	end)
end

local function watch(container: Instance)
	container.ChildAdded:Connect(hookTool)
	for _, child in container:GetChildren() do
		hookTool(child)
	end
end

function PistolClient.mount(
	gui: ScreenGui,
	cfg: any,
	pistolRemote: RemoteEvent,
	showToast: (string) -> (),
	stateGetter: () -> any
)
	config = cfg
	remote = pistolRemote
	toast = showToast
	getState = stateGetter
	touchOnly = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

	-- As teclas 1-4 viram as cargas; a pistola tem botão próprio (Q).
	task.spawn(function()
		for _ = 1, 10 do
			local ok = pcall(function()
				StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
			end)
			if ok then
				return
			end
			task.wait(1)
		end
	end)

	local frame = Ui.frame(gui, "HudPistola", Ui.COLORS.panel)
	-- PC: canto de baixo à direita (acima do botão da pistola). Toque: canto de
	-- cima à direita (embaixo fica o pulo e o Correr).
	frame.AnchorPoint = if touchOnly then Vector2.new(1, 0) else Vector2.new(1, 1)
	frame.Position = if touchOnly then UDim2.new(1, -12, 0, 112) else UDim2.new(1, -12, 1, -58)
	frame.Size = UDim2.fromOffset(if touchOnly then 300 else 330, 0)
	frame.AutomaticSize = Enum.AutomaticSize.Y
	frame.BackgroundTransparency = 0.15
	frame.Visible = false
	Ui.corner(frame, 10)
	Ui.padding(frame, 8)
	Ui.list(frame, 6)
	holder = frame

	local tip = Ui.paragraph(frame, "", 12, Ui.COLORS.ink)
	tip.LayoutOrder = 1
	hint = tip

	local grid = Instance.new("Frame")
	grid.Name = "Cargas"
	grid.BackgroundTransparency = 1
	grid.LayoutOrder = 2
	grid.Size = UDim2.new(1, 0, 0, if touchOnly then 76 else 64)
	grid.Parent = frame
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.new(0.5, -4, 0, if touchOnly then 36 else 30)
	layout.CellPadding = UDim2.fromOffset(6, 4)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid
	for index, charge in cfg.Charges do
		local chargeId = charge.id
		local button = Ui.button(grid, "", "normal", UDim2.fromScale(1, 1), function()
			selectCharge(chargeId)
		end)
		button.LayoutOrder = index
		button.TextSize = if touchOnly then 13 else 12
		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = button
		chargeButtons[chargeId] = button
	end

	-- Barra de progresso da aspiração (no meio da tela, acima da luta).
	local back = Ui.frame(gui, "ProgressoAspirar", Color3.fromRGB(20, 22, 30))
	back.AnchorPoint = Vector2.new(0.5, 0.5)
	back.Position = UDim2.fromScale(0.5, 0.58)
	back.Size = UDim2.fromOffset(320, 26)
	back.Visible = false
	back.ZIndex = 30
	Ui.corner(back, 8)
	local fill = Ui.frame(back, "Preenchido", Color3.fromRGB(126, 255, 170))
	fill.Size = UDim2.fromScale(0, 1)
	fill.ZIndex = 31
	Ui.corner(fill, 8)
	local label = Ui.label(back, "", 14)
	label.Size = UDim2.fromScale(1, 1)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.Font = Enum.Font.GothamBold
	label.ZIndex = 32
	progressBack, progressFill, progressText = back, fill, label

	-- Celular: botão grande "Aspirar" (segurar) como alternativa acessível.
	local big = Instance.new("TextButton")
	big.Name = "Aspirar"
	big.AnchorPoint = Vector2.new(1, 1)
	big.Position = UDim2.new(1, -24, 1, -210)
	big.Size = UDim2.fromOffset(150, 70)
	big.BackgroundColor3 = Color3.fromRGB(60, 170, 110)
	big.TextColor3 = Color3.new(1, 1, 1)
	big.Font = Enum.Font.GothamBlack
	big.TextSize = 22
	big.Text = "🌀 Aspirar"
	big.AutoButtonColor = true
	big.Visible = false
	big.ZIndex = 20
	big.Parent = gui
	Ui.corner(big, 14)
	big.InputBegan:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			startAspire()
		end
	end)
	big.InputEnded:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			onRelease()
		end
	end)
	aspireButton = big

	-- Botão da pistola (substitui a barra de ferramentas do Roblox).
	local toggle =
		Ui.button(gui, "🔫 Pistola (Q)", "primary", UDim2.fromOffset(140, 40), toggleGun)
	toggle.Name = "BotaoPistola"
	toggle.AnchorPoint = if touchOnly then Vector2.new(1, 0.5) else Vector2.new(1, 1)
	toggle.Position = if touchOnly then UDim2.new(1, -12, 0.42, 0) else UDim2.new(1, -12, 1, -12)
	toggle.TextSize = 15
	gunButton = toggle

	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.Q then
			toggleGun()
			return
		end
		local index = ({
			[Enum.KeyCode.One] = 1,
			[Enum.KeyCode.Two] = 2,
			[Enum.KeyCode.Three] = 3,
			[Enum.KeyCode.Four] = 4,
		})[input.KeyCode]
		if index ~= nil then
			local chargeId = GunRules.chargeForKey(cfg, index)
			if chargeId ~= nil then
				selectCharge(chargeId)
			end
		end
	end)

	RunService.RenderStepped:Connect(function()
		local current = aspiring
		if current == nil then
			return
		end
		if not stunned() then
			stopAspire(false)
			return
		end
		updateBeam()
		local held = os.clock() - current.startedAt
		local fraction = held / current.seconds
		setProgress(fraction, `Aspirando... {math.floor(math.clamp(fraction, 0, 1) * 100)}%`)
		if held >= current.seconds and not current.sent and remote ~= nil then
			current.sent = true
			(remote :: RemoteEvent):FireServer("concluir", current.sessionId)
			task.delay(0.6, function()
				if aspiring == current then
					stopAspire(false)
				end
			end)
		end
	end)

	local function onCharacter(model: Model)
		watch(model)
		local backpack = player:WaitForChild("Backpack", 10)
		if backpack ~= nil then
			watch(backpack)
		end
		PistolClient.refresh()
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character ~= nil then
		task.spawn(onCharacter, player.Character)
	end
end

return PistolClient
