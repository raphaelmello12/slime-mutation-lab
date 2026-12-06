--!strict

-- Rodada 17 (layout no celular, P1/P2/P3 e lista de jogadores no PC): aplica
-- shared/HudLayout nas peças do Hud. Recalcula quando muda o tamanho da área da
-- interface (girar o celular, redimensionar a janela), quando a luta aparece ou
-- muda de altura, quando o HUD da pistola muda de altura e quando um painel
-- abre/fecha.
--
-- Unidades: o ScreenGui tem um UIScale; offsets são "virtuais" (px = virtual ×
-- escala), então tudo aqui usa UDim2.fromOffset com os números do HudLayout.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local HudLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HudLayout")) :: any

local BagMenu = require(script.Parent:WaitForChild("BagMenu")) :: any

local HudLayoutClient = {}

local gui: ScreenGui? = nil
local uiScale: UIScale? = nil
local touch = false
local panelOpen = false
local pending = false
local last: any = nil
local extras: Frame? = nil
local banners: Frame? = nil
local battleScale: UIScale? = nil
local playerListHidden = false
-- Anti-laço: a luta encolhe (UIScale) → a largura muda → a altura muda → o
-- encaixe muda... Durante a luta a altura medida só cresce (volta a zero quando
-- ela some) e só recalculamos quando as entradas (arredondadas) mudam.
local battlePeak = 0
local lastKey = ""

local EXTRAS = { "Bolsa", "Convidar", "MenuToque", "Menu", "NivelJogador", "ProximaArea" }
local BANNERS = { Aviso = 1, Tutorial = 2, EventoGlobal = 3 }

local function child(name: string): GuiObject?
	local root = gui
	if root == nil then
		return nil
	end
	local found = root:FindFirstChild(name, true)
	if found ~= nil and found:IsA("GuiObject") then
		return found
	end
	return nil
end

local function place(object: GuiObject?, rect: any, setSize: boolean?)
	if object == nil or rect == nil then
		return
	end
	object.AnchorPoint = Vector2.zero
	object.Position = UDim2.fromOffset(math.floor(rect.x), math.floor(rect.y))
	if setSize then
		object.Size = UDim2.fromOffset(math.floor(rect.w), math.floor(rect.h))
	end
end

-- Lista de jogadores do Roblox (PC): fica no canto de cima à direita, por cima
-- do painel. Some enquanto um painel está aberto e volta quando ele fecha.
local function setPlayerList(hidden: boolean)
	if hidden == playerListHidden then
		return
	end
	playerListHidden = hidden
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, not hidden)
	end)
end

local function apply()
	pending = false
	local root = gui
	local scaleObject = uiScale
	if root == nil or scaleObject == nil then
		return
	end
	local area = root.AbsoluteSize
	if area.X < 10 or area.Y < 10 then
		return
	end
	local scale = HudLayout.scale(area.X, area.Y, touch)
	scaleObject.Scale = scale

	local battleFrame = child("Luta")
	local battleVisible = battleFrame ~= nil and battleFrame.Visible
	local fit = if battleScale ~= nil then battleScale.Scale else 1
	local battleHeight: number? = nil
	if battleVisible and battleFrame ~= nil and battleFrame.AbsoluteSize.Y > 0 then
		local measured = math.ceil(battleFrame.AbsoluteSize.Y / (scale * fit) / 8) * 8
		battlePeak = math.max(battlePeak, measured)
		battleHeight = battlePeak
	elseif not battleVisible then
		battlePeak = 0
	end
	local pistolFrame = child("HudPistola")
	local pistolHeight = if pistolFrame ~= nil and pistolFrame.AbsoluteSize.Y > 0
		then math.ceil(pistolFrame.AbsoluteSize.Y / scale / 4) * 4
		else nil
	local menuFrame = child("Menu")
	local menuRows = if menuFrame ~= nil and not touch
		then math.max(1, math.floor(menuFrame.Size.Y.Offset / 41 + 0.5))
		else nil
	local key =
		`{area.X}x{area.Y}|{battleVisible}|{panelOpen}|{battleHeight}|{pistolHeight}|{menuRows}`
	if key == lastKey then
		return
	end
	lastKey = key

	local layout = HudLayout.compute({
		width = area.X,
		height = area.Y,
		touch = touch,
		battle = battleVisible,
		panel = panelOpen,
		battleHeight = battleHeight,
		pistolHeight = pistolHeight,
		menuRows = menuRows,
	})
	last = layout

	-- Topo: status, nível e próxima área.
	place(child("Status"), layout.status, true)
	local level = child("NivelJogador")
	if level ~= nil then
		place(level, {
			x = layout.status.x,
			y = layout.status.y + layout.status.h + 2,
			w = layout.status.w,
			h = 16,
		}, true)
	end
	local nextArea = child("ProximaArea")
	if nextArea ~= nil then
		place(nextArea, {
			x = layout.status.x,
			y = layout.status.y + layout.status.h + 20,
			w = layout.status.w,
			h = 16,
		}, true)
	end

	-- Faixas (aviso, tutorial, evento) empilhadas: P3.
	local stack = banners
	if stack ~= nil then
		place(stack, { x = layout.banners.x, y = layout.banners.y, w = layout.banners.w, h = 0 })
		if layout.banners.anchorBottom then
			stack.AnchorPoint = Vector2.new(0, 1)
		end
		stack.Size = UDim2.fromOffset(math.floor(layout.banners.w), 0)
		local toast = child("Aviso")
		if toast ~= nil then
			toast.Size = UDim2.fromOffset(math.floor(layout.banners.toastW), 0)
		end
		local event = child("EventoGlobal")
		if event ~= nil then
			event.Size = UDim2.fromOffset(math.floor(math.min(460, layout.banners.w)), 0)
		end
	end

	-- Coluna da esquerda (some na luta compacta e em pé com painel aberto).
	if extras ~= nil then
		extras.Visible = layout.showExtras
	end
	place(child("Bolsa"), layout.bag)
	BagMenu.setMaxHeight(layout.bagOpenH)
	place(child("Convidar"), layout.invite)
	if touch then
		place(child("MenuToque"), layout.menuToggle)
		if menuFrame ~= nil and layout.menuGrid ~= nil then
			place(menuFrame, layout.menuGrid)
		end
	elseif menuFrame ~= nil and layout.pcMenu ~= nil then
		place(menuFrame, layout.pcMenu)
	end

	-- Painel lateral.
	place(child("Painel"), layout.panel, true)

	-- Pistola e botões.
	if pistolFrame ~= nil then
		pistolFrame.AnchorPoint = Vector2.zero
		pistolFrame.Position =
			UDim2.fromOffset(math.floor(layout.pistol.x), math.floor(layout.pistol.y))
		pistolFrame.Size = UDim2.fromOffset(math.floor(layout.pistol.w), 0)
	end
	place(child("BotaoPistola"), layout.gunButton)
	if layout.aspire ~= nil then
		place(child("Aspirar"), layout.aspire, true)
	end

	-- Luta: largura do vão; se for mais alta que o espaço, encolhe (UIScale).
	if battleFrame ~= nil then
		local b = layout.battle
		local newFit = math.clamp(layout.battleFit, 0.55, 1)
		if battleScale ~= nil and math.abs(battleScale.Scale - newFit) > 0.01 then
			battleScale.Scale = newFit
		end
		local applied = if battleScale ~= nil then battleScale.Scale else 1
		battleFrame.Size = UDim2.fromOffset(math.floor(math.max(b.w, 200) / applied), 0)
		if b.anchorBottom then
			battleFrame.AnchorPoint = Vector2.new(0, 1)
			battleFrame.Position = UDim2.fromOffset(math.floor(b.x), math.floor(b.y + b.h))
		else
			battleFrame.AnchorPoint = Vector2.zero
			battleFrame.Position = UDim2.fromOffset(math.floor(b.x), math.floor(b.y))
		end
	end
	place(child("PopupsLuta"), layout.popups, true)

	-- Lista de jogadores do Roblox: fora do caminho do painel (PC e celular).
	setPlayerList(panelOpen)
end

local function schedule()
	if pending then
		return
	end
	pending = true
	task.defer(function()
		local ok, err = pcall(apply)
		pending = false
		if not ok then
			warn(`[HudLayout] {err}`)
		end
	end)
end

-- Chamado depois de todos os mounts (as peças já existem).
function HudLayoutClient.mount(screen: ScreenGui, scaleObject: UIScale, isTouch: boolean)
	gui = screen
	uiScale = scaleObject
	touch = isTouch
	-- IgnoreGuiInset = false equivale a ScreenInsets = CoreUISafeInsets: área segura
	-- do aparelho (notch/ilha) MAIS o topbar do Roblox. Medido no Studio (A06
	-- deitado): Core = área 705×280 começando em y 58; DeviceSafeInsets começaria
	-- em y −58 (por baixo do topbar), por isso NÃO é usado.
	screen.IgnoreGuiInset = false

	-- Contêiner da coluna da esquerda (esconde tudo junto sem mexer no Visible
	-- de cada peça, que os módulos controlam).
	local holder = Instance.new("Frame")
	holder.Name = "ForaDaLuta"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 1)
	holder.Active = false
	holder.Parent = screen
	-- Acima do HUD da pistola e da luta: a Bolsa aberta e a grade do Menu são
	-- janelas que o jogador abriu.
	holder.ZIndex = 3
	extras = holder
	for _, name in EXTRAS do
		local object = screen:FindFirstChild(name)
		if object ~= nil then
			object.Parent = holder
		end
	end

	-- Faixas do topo empilhadas (P3).
	local stack = Instance.new("Frame")
	stack.Name = "FaixasTopo"
	stack.BackgroundTransparency = 1
	stack.AutomaticSize = Enum.AutomaticSize.Y
	stack.Active = false
	stack.ZIndex = 8
	stack.Parent = screen
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Padding = UDim.new(0, 4)
	list.Parent = stack
	banners = stack
	for name, order in BANNERS do
		local object = screen:FindFirstChild(name, true)
		if object ~= nil and object:IsA("GuiObject") then
			object.LayoutOrder = order
			object.Parent = stack
		end
	end

	local battleFrame = screen:FindFirstChild("Luta")
	if battleFrame ~= nil and battleFrame:IsA("GuiObject") then
		local fitScale = Instance.new("UIScale")
		fitScale.Name = "Encaixe"
		fitScale.Parent = battleFrame
		battleScale = fitScale
		battleFrame:GetPropertyChangedSignal("Visible"):Connect(schedule)
		battleFrame:GetPropertyChangedSignal("AbsoluteSize"):Connect(schedule)
	end
	local pistolFrame = screen:FindFirstChild("HudPistola")
	if pistolFrame ~= nil and pistolFrame:IsA("GuiObject") then
		pistolFrame:GetPropertyChangedSignal("AbsoluteSize"):Connect(schedule)
	end
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(schedule)
	apply()
end

function HudLayoutClient.setPanelOpen(open: boolean)
	if open == panelOpen then
		return
	end
	panelOpen = open
	schedule()
end

function HudLayoutClient.refresh()
	lastKey = ""
	schedule()
end

-- Diagnóstico (Studio via MCP): último layout calculado e problemas encontrados.
function HudLayoutClient.report(): any
	if last == nil then
		return nil
	end
	local battleFrame = gui and gui:FindFirstChild("Luta")
	return {
		layout = last,
		problems = HudLayout.problems(last, {
			pistol = not panelOpen,
			gunButton = not panelOpen,
			aspire = battleFrame ~= nil and (battleFrame :: GuiObject).Visible and not panelOpen,
			battle = battleFrame ~= nil and (battleFrame :: GuiObject).Visible,
			panel = panelOpen,
		}),
	}
end

return HudLayoutClient
