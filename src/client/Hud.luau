--!strict

-- HUD da fatia jogável. Os números vêm do snapshot do servidor; o cliente só pede.
-- Layout: barra de status no topo, menu à esquerda, painel à direita (fechado por
-- padrão para não tapar o mundo), barra de captura embaixo e avisos no topo.
-- A renda chega a cada segundo como "coinsOnly" e só atualiza o topo: os painéis
-- só são refeitos quando algo muda de verdade, para nenhum botão sumir no clique.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Ui = require(script.Parent:WaitForChild("Ui")) :: any
local LabPanel = require(script.Parent:WaitForChild("LabPanel")) :: any
local EggPanel = require(script.Parent:WaitForChild("EggPanel")) :: any
local ShopPanel = require(script.Parent:WaitForChild("ShopPanel")) :: any
local Showcase = require(script.Parent:WaitForChild("Showcase")) :: any
local WildFx = require(script.Parent:WaitForChild("WildFx")) :: any

local Hud = {}

local GUN_NAME = "Pistola de Vácuo"
local CHARGE_PREFIX = "Carga de Contenção "
local TOAST_SECONDS = 6

local PANELS: { [string]: { title: string, module: any } } = {
	laboratorio = { title = "Laboratório", module = LabPanel },
	ovos = { title = "Ovos", module = EggPanel },
	loja = { title = "Loja", module = ShopPanel },
}
local MENU_ORDER = { "laboratorio", "ovos", "loja" }

local function shortCharge(name: string): string
	if string.sub(name, 1, #CHARGE_PREFIX) == CHARGE_PREFIX then
		return string.sub(name, #CHARGE_PREFIX + 1)
	end
	return name
end

function Hud.mount(remotes: any)
	local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")

	local state: any = nil
	local openPanel: string? = nil
	local selectedCharge = "carga_basica"
	local lastHatch = 0
	local toastToken = 0
	local affordKey = ""

	local gui = Instance.new("ScreenGui")
	gui.Name = "SlimeMutationLab"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui

	-- Topo: status.
	local top = Ui.frame(gui, "Status", Ui.COLORS.header)
	top.AnchorPoint = Vector2.new(0.5, 0)
	top.Position = UDim2.new(0.5, 0, 0, 6)
	top.Size = UDim2.fromOffset(640, 40)
	top.BackgroundTransparency = 0.15
	Ui.corner(top, 10)
	local stats = Ui.label(top, "Carregando seus dados...", 16)
	stats.Size = UDim2.fromScale(1, 1)
	stats.TextXAlignment = Enum.TextXAlignment.Center
	stats.Font = Enum.Font.GothamBold

	-- Aviso (mensagens do servidor).
	local toast = Ui.label(gui, "", 15, Ui.COLORS.ink)
	toast.Name = "Aviso"
	toast.AnchorPoint = Vector2.new(0.5, 0)
	toast.Position = UDim2.new(0.5, 0, 0, 52)
	toast.Size = UDim2.fromOffset(640, 0)
	toast.AutomaticSize = Enum.AutomaticSize.Y
	toast.TextXAlignment = Enum.TextXAlignment.Center
	toast.BackgroundColor3 = Ui.COLORS.panel
	toast.BackgroundTransparency = 0.2
	toast.Visible = false
	Ui.corner(toast, 8)
	Ui.padding(toast, 8)

	local function showToast(text: string)
		if text == "" then
			return
		end
		toastToken += 1
		local token = toastToken
		toast.Text = text
		toast.Visible = true
		task.delay(TOAST_SECONDS, function()
			if toastToken == token then
				toast.Visible = false
			end
		end)
	end

	-- Dica fixa, canto inferior esquerdo.
	local hint = Ui.paragraph(
		gui,
		"Siga a trilha até a Clareira e aperte E num slime selvagem para lutar. "
			.. "Incubadora e Loja ficam no laboratório.",
		13,
		Ui.COLORS.muted
	)
	hint.AnchorPoint = Vector2.new(0, 1)
	hint.Position = UDim2.new(0, 12, 1, -12)
	hint.Size = UDim2.fromOffset(300, 0)

	-- Menu à esquerda.
	local menu = Ui.frame(gui, "Menu")
	menu.AnchorPoint = Vector2.new(0, 0.5)
	menu.Position = UDim2.new(0, 12, 0.5, 0)
	menu.Size = UDim2.fromOffset(150, 3 * 52)
	Ui.list(menu, 8)

	-- Painel à direita.
	local panel = Ui.frame(gui, "Painel", Ui.COLORS.panel)
	panel.AnchorPoint = Vector2.new(1, 0)
	panel.Position = UDim2.new(1, -12, 0, 56)
	panel.Size = UDim2.new(0, 460, 1, -180)
	panel.BackgroundTransparency = 0.05
	panel.Visible = false
	Ui.corner(panel, 12)

	local panelTitle = Ui.label(panel, "", 20, Ui.COLORS.accent)
	panelTitle.Font = Enum.Font.GothamBold
	panelTitle.Position = UDim2.fromOffset(14, 10)
	panelTitle.Size = UDim2.new(1, -80, 0, 28)

	local body = Instance.new("ScrollingFrame")
	body.Name = "Conteudo"
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.Position = UDim2.fromOffset(12, 46)
	body.Size = UDim2.new(1, -24, 1, -58)
	body.CanvasSize = UDim2.fromScale(0, 0)
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.ScrollingDirection = Enum.ScrollingDirection.Y
	body.ScrollBarThickness = 6
	body.Parent = panel
	Ui.list(body, 8)
	local bodyPadding = Instance.new("UIPadding")
	bodyPadding.PaddingRight = UDim.new(0, 10)
	bodyPadding.Parent = body

	-- Barra de captura (só aparece com slime fraco esperando).
	local captureBar = Ui.frame(gui, "Captura", Ui.COLORS.panel)
	captureBar.AnchorPoint = Vector2.new(0.5, 1)
	captureBar.Position = UDim2.new(0.5, 0, 1, -84)
	captureBar.Size = UDim2.fromOffset(680, 0)
	captureBar.AutomaticSize = Enum.AutomaticSize.Y
	captureBar.BackgroundTransparency = 0.1
	captureBar.Visible = false
	Ui.corner(captureBar, 12)
	Ui.padding(captureBar, 10)
	Ui.list(captureBar, 6)

	-- Confirmação (Liberar).
	local modal = Ui.frame(gui, "Confirmacao", Color3.new(0, 0, 0))
	modal.BackgroundTransparency = 0.45
	modal.Size = UDim2.fromScale(1, 1)
	modal.ZIndex = 50
	modal.Visible = false
	modal.Active = true
	local dialog = Ui.frame(modal, "Dialogo", Ui.COLORS.panel)
	dialog.AnchorPoint = Vector2.new(0.5, 0.5)
	dialog.Position = UDim2.fromScale(0.5, 0.5)
	dialog.Size = UDim2.fromOffset(400, 0)
	dialog.AutomaticSize = Enum.AutomaticSize.Y
	dialog.ZIndex = 51
	Ui.corner(dialog, 12)
	Ui.padding(dialog, 16)
	Ui.list(dialog, 10)

	local actions: any = {}
	local renderAll: () -> ()

	local function renderPanel()
		local key = openPanel
		if key == nil or state == nil then
			panel.Visible = false
			return
		end
		local entry = PANELS[key]
		panel.Visible = true
		panelTitle.Text = entry.title
		local scroll = body.CanvasPosition
		Ui.clear(body)
		entry.module.render(body, state, actions)
		task.defer(function()
			body.CanvasPosition = scroll
		end)
	end

	local function setPanel(key: string?)
		openPanel = if key ~= nil and key == openPanel then nil else key
		renderPanel()
	end

	local closeButton = Ui.button(panel, "Fechar", "normal", UDim2.fromOffset(64, 28), function()
		setPanel(nil)
	end)
	closeButton.AnchorPoint = Vector2.new(1, 0)
	closeButton.Position = UDim2.new(1, -12, 0, 10)

	for index, key in MENU_ORDER do
		local menuButton = Ui.button(
			menu,
			PANELS[key].title,
			"normal",
			UDim2.new(1, 0, 0, 44),
			function()
				setPanel(key)
			end
		)
		menuButton.LayoutOrder = index
		menuButton.TextSize = 16
	end

	local function renderStats()
		if state == nil then
			return
		end
		local luck = tonumber(state.luck) or 1
		local boost = tonumber(state.luckBoostSeconds) or 0
		local luckText = `Sorte x{Ui.formatRate(luck)}`
		if boost > 0 then
			luckText ..= ` ({Ui.formatDuration(boost)})`
		end
		stats.Text = table.concat({
			`Moedas {Ui.formatCoins(tonumber(state.coins) or 0)}`,
			`+{Ui.formatRate(tonumber(state.incomePerSecond) or 0)}/s`,
			`Slimes {tostring(state.usedSlots or 0)}/{tostring(state.maxSlots or 0)}`,
			luckText,
			`Pistola nv {tostring(state.gunLevel or 1)}`,
		}, "   ·   ")
	end

	local function ownedCharge(chargeId: string): number
		if state == nil or type(state.charges) ~= "table" then
			return 0
		end
		for _, charge in state.charges do
			if charge.id == chargeId then
				return tonumber(charge.owned) or 0
			end
		end
		return 0
	end

	local function renderCapture()
		Ui.clear(captureBar)
		local pending = if state ~= nil then state.pendingCapture else nil
		if type(pending) ~= "table" then
			captureBar.Visible = false
			return
		end
		captureBar.Visible = true
		local hp = math.floor((tonumber(pending.hpFraction) or 0) * 100 + 0.5)
		local about = table.concat({
			tostring(pending.rarityName),
			tostring(pending.elementName),
			`nv {tostring(pending.level or 1)}`,
		}, " · ")
		local titleText = `{tostring(pending.displayName)} ({about}) está fraco · HP {hp}%`
		local title = Ui.label(captureBar, titleText, 16, Ui.colorFrom(pending.rarityColor))
		title.Font = Enum.Font.GothamBold
		title.LayoutOrder = 1
		local pity = tonumber(pending.pityLeft) or 0
		local help = "Equipe a Pistola de Vácuo e clique, ou toque numa carga abaixo."
		if pity > 0 then
			help ..= ` Captura garantida em até {pity} tentativas.`
		end
		Ui.paragraph(captureBar, help, 13, Ui.COLORS.muted).LayoutOrder = 2

		local row = Ui.row(captureBar, 3, 44)
		local count = if type(pending.chances) == "table" then #pending.chances else 0
		local width = UDim2.new(1 / math.max(count, 1), -6, 1, 0)
		if type(pending.chances) == "table" then
			for _, chance in pending.chances do
				local chargeId = tostring(chance.chargeId)
				local owned = tonumber(chance.owned) or 0
				local percent = Ui.formatPercent(tonumber(chance.chance) or 0)
				local text = `{shortCharge(tostring(chance.displayName))} {percent} (x{owned})`
				if type(chance.auraName) == "string" and chance.auraName ~= "" then
					text ..= ` + aura {chance.auraName}`
				end
				local kind = "normal"
				if owned <= 0 then
					kind = "disabled"
				elseif chargeId == selectedCharge then
					kind = "primary"
				end
				local widget = Ui.button(row, text, kind, width, function()
					actions.capture(chargeId)
				end)
				widget.TextSize = 13
			end
		end
	end

	local function eggAffordKey(): string
		if state == nil or type(state.eggs) ~= "table" then
			return ""
		end
		local coins = tonumber(state.coins) or 0
		local parts: { string } = {}
		for _, egg in state.eggs do
			table.insert(parts, if coins >= (tonumber(egg.cost) or 0) then "1" else "0")
		end
		return table.concat(parts)
	end

	renderAll = function()
		renderStats()
		renderPanel()
		renderCapture()
		affordKey = eggAffordKey()
		if state ~= nil then
			Showcase.render(state, Config.aurasById)
			WildFx.render(state.pendingCapture)
		end
	end

	local function confirm(titleText: string, bodyText: string, yesText: string, onYes: () -> ())
		Ui.clear(dialog)
		local title = Ui.paragraph(dialog, titleText, 18, Ui.COLORS.ink)
		title.Font = Enum.Font.GothamBold
		title.LayoutOrder = 1
		title.ZIndex = 52
		local text = Ui.paragraph(dialog, bodyText, 14, Ui.COLORS.muted)
		text.LayoutOrder = 2
		text.ZIndex = 52
		local row = Ui.row(dialog, 3, 38)
		local half = UDim2.new(0.5, -3, 1, 0)
		Ui.button(row, "Cancelar", "normal", half, function()
			modal.Visible = false
		end).ZIndex =
			52
		Ui.button(row, yesText, "danger", half, function()
			modal.Visible = false
			onYes()
		end).ZIndex =
			52
		modal.Visible = true
	end

	actions.toast = showToast
	actions.confirm = confirm
	actions.getSelectedCharge = function(): string
		return selectedCharge
	end
	actions.selectCharge = function(chargeId: string)
		selectedCharge = chargeId
		renderPanel()
		renderCapture()
	end
	actions.hatch = function(eggId: string)
		local now = os.clock()
		if now - lastHatch < 0.25 then
			return
		end
		lastHatch = now
		remotes.hatch:FireServer(eggId)
	end
	actions.setShelf = function(slot: number, uid: string)
		remotes.setShelf:FireServer(slot, uid)
	end
	actions.setTeam = function(uid: string)
		remotes.setTeam:FireServer(uid)
	end
	actions.release = function(uid: string)
		remotes.release:FireServer(uid)
	end
	actions.buyCharge = function(chargeId: string)
		remotes.buyCharge:FireServer(chargeId)
	end
	actions.upgradeGun = function()
		remotes.upgradeGun:FireServer()
	end
	actions.upgradeShelf = function()
		remotes.upgradeShelf:FireServer()
	end
	actions.capture = function(chargeId: string)
		selectedCharge = chargeId
		if state == nil or type(state.pendingCapture) ~= "table" then
			showToast("Nenhum slime fraco. Vença um selvagem na Clareira primeiro.")
			return
		end
		if ownedCharge(chargeId) <= 0 then
			showToast("Você não tem essa carga. Compre na Loja ou escolha outra.")
			renderCapture()
			return
		end
		remotes.capture:FireServer(chargeId)
	end
	actions.buyProduct = function(productId: number)
		local ok, err = pcall(function()
			MarketplaceService:PromptProductPurchase(player, productId)
		end)
		if not ok then
			showToast(`Não foi possível abrir a compra: {tostring(err)}`)
		end
	end
	actions.simulate = function(productKey: string)
		if remotes.simulate == nil then
			showToast("Simulação só existe no Studio.")
			return
		end
		remotes.simulate:FireServer(productKey)
	end

	-- Pistola: cada mochila nova (respawn) precisa ser observada de novo.
	local hookedTools: { [Tool]: boolean } = setmetatable({}, { __mode = "k" }) :: any
	local function hookTool(child: Instance)
		if not child:IsA("Tool") or child.Name ~= GUN_NAME or hookedTools[child] then
			return
		end
		hookedTools[child] = true
		child.Activated:Connect(function()
			WildFx.beam(child)
			actions.capture(selectedCharge)
		end)
	end
	local function watch(container: Instance)
		container.ChildAdded:Connect(hookTool)
		for _, child in container:GetChildren() do
			hookTool(child)
		end
	end
	local function onCharacter(character: Model)
		watch(character)
		local backpack = player:WaitForChild("Backpack", 10)
		if backpack ~= nil then
			watch(backpack)
		end
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character ~= nil then
		task.spawn(onCharacter, player.Character)
	end

	-- Prompts do mapa (Incubadora, Loja, Terminal) abrem painéis.
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, who: Player)
		if who ~= player then
			return
		end
		local key = prompt:GetAttribute("Painel")
		if type(key) == "string" and PANELS[key] ~= nil then
			openPanel = key
			renderPanel()
		end
	end)

	remotes.state.OnClientEvent:Connect(function(payload: any)
		if type(payload) ~= "table" then
			return
		end
		if payload.coinsOnly == true then
			if state ~= nil then
				state.coins = payload.coins
				state.incomePerSecond = payload.incomePerSecond
				state.luckBoostSeconds = payload.luckBoostSeconds
				renderStats()
				-- Ovo que ficou acessível (ou não) com a renda: refaz o painel de ovos.
				local key = eggAffordKey()
				if key ~= affordKey then
					affordKey = key
					if openPanel == "ovos" then
						renderPanel()
					end
				end
			end
			return
		end
		if type(payload.state) ~= "table" then
			return
		end
		state = payload.state
		renderAll()
		if type(payload.message) == "string" then
			showToast(payload.message)
		end
	end)

	-- A prateleira pode chegar antes do mapa replicar: refaz quando a âncora aparecer.
	task.spawn(function()
		local world = Workspace:WaitForChild("Mundo", 60)
		local lab = if world ~= nil then world:WaitForChild("Laboratorio", 30) else nil
		if lab ~= nil then
			lab:WaitForChild("AncoraPrateleira", 30)
			if state ~= nil then
				Showcase.render(state, Config.aurasById)
			end
		end
	end)

	task.spawn(function()
		for _ = 1, 30 do
			if state ~= nil then
				return
			end
			remotes.requestState:FireServer()
			task.wait(1)
		end
		if state == nil then
			stats.Text = "Não foi possível carregar seus dados. Saia e entre de novo."
		end
	end)
end

return Hud
