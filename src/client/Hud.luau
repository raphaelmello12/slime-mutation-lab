--!strict

-- HUD. Os números vêm do snapshot do servidor; o cliente só pede.
-- Layout: status no topo, Bolsa recolhível no canto esquerdo, menu embaixo à
-- esquerda, painel à direita (fechado por padrão), luta embaixo no centro.
-- A renda chega a cada segundo como "coinsOnly" e só atualiza o topo; a luta
-- chega pelo remote "Battle" e só atualiza o painel da luta.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Ui = require(script.Parent:WaitForChild("Ui")) :: any
local LabPanel = require(script.Parent:WaitForChild("LabPanel")) :: any
local EggPanel = require(script.Parent:WaitForChild("EggPanel")) :: any
local ShopPanel = require(script.Parent:WaitForChild("ShopPanel")) :: any
local CosmeticPanel = require(script.Parent:WaitForChild("CosmeticPanel")) :: any
local ZonesPanel = require(script.Parent:WaitForChild("ZonesPanel")) :: any
local FusionPanel = require(script.Parent:WaitForChild("FusionPanel")) :: any
local Showcase = require(script.Parent:WaitForChild("Showcase")) :: any
local BattleUi = require(script.Parent:WaitForChild("BattleUi")) :: any
local BagMenu = require(script.Parent:WaitForChild("BagMenu")) :: any
local TutorialUi = require(script.Parent:WaitForChild("TutorialUi")) :: any
local Followers = require(script.Parent:WaitForChild("Followers")) :: any
local MutationPanel = require(script.Parent:WaitForChild("MutationPanel")) :: any
local TradePanel = require(script.Parent:WaitForChild("TradePanel")) :: any
local SlimedexPanel = require(script.Parent:WaitForChild("SlimedexPanel")) :: any
local EventFx = require(script.Parent:WaitForChild("EventFx")) :: any
local TrainingPanel = require(script.Parent:WaitForChild("TrainingPanel")) :: any
local MissionsPanel = require(script.Parent:WaitForChild("MissionsPanel")) :: any
local ProfilePanel = require(script.Parent:WaitForChild("ProfilePanel")) :: any
local RankingPanel = require(script.Parent:WaitForChild("RankingPanel")) :: any
local SettingsPanel = require(script.Parent:WaitForChild("SettingsPanel")) :: any
local Nameplates = require(script.Parent:WaitForChild("Nameplates")) :: any
local LevelHud = require(script.Parent:WaitForChild("LevelHud")) :: any
local TravelPanel = require(script.Parent:WaitForChild("TravelPanel")) :: any
local Sprint = require(script.Parent:WaitForChild("Sprint")) :: any
local NatalPanel = require(script.Parent:WaitForChild("NatalPanel")) :: any
local SeasonalFx = require(script.Parent:WaitForChild("SeasonalFx")) :: any
local HatchFx = require(script.Parent:WaitForChild("HatchFx")) :: any
local CaptureFx = require(script.Parent:WaitForChild("CaptureFx")) :: any
local StoragePanel = require(script.Parent:WaitForChild("StoragePanel")) :: any
local SellPanel = require(script.Parent:WaitForChild("SellPanel")) :: any
local RerollPanel = require(script.Parent:WaitForChild("RerollPanel")) :: any
local AnnounceUi = require(script.Parent:WaitForChild("AnnounceUi")) :: any
local FarmPanel = require(script.Parent:WaitForChild("FarmPanel")) :: any
-- Rodada 13: Mercado de Cargas (moedas).
local ChargeShopPanel = require(script.Parent:WaitForChild("ChargeShopPanel")) :: any
local UpgradePanel = require(script.Parent:WaitForChild("UpgradePanel")) :: any
local EngagementClient = require(script.Parent:WaitForChild("EngagementClient")) :: any
local PistolClient = require(script.Parent:WaitForChild("PistolClient")) :: any
local ZoneLocks = require(script.Parent:WaitForChild("ZoneLocks")) :: any
local FullStorage = require(script.Parent:WaitForChild("FullStorage")) :: any
local Locale = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Locale")) :: any
local UiScale = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UiScale")) :: any
local HudLayoutClient = require(script.Parent:WaitForChild("HudLayoutClient")) :: any

local Hud = {}

local TOAST_SECONDS = 6
-- Colunas do menu: 3 no PC; 4 no toque (grade mais baixa, não cobre a Bolsa).

-- Título (chave do Locale) e módulo de cada painel. `menu` = chave do botão.
local PANELS: { [string]: { title: string, menu: string, module: any } } = {
	laboratorio = { title = "panel.lab", menu = "menu.lab", module = LabPanel },
	fusao = { title = "panel.fusion", menu = "menu.fusion", module = FusionPanel },
	ovos = { title = "panel.eggs", menu = "menu.eggs", module = EggPanel },
	loja = { title = "panel.shop", menu = "menu.shop", module = ShopPanel },
	cosmeticos = { title = "panel.atelier", menu = "menu.atelier", module = CosmeticPanel },
	zonas = { title = "panel.zones", menu = "menu.zones", module = ZonesPanel },
	mutacao = { title = "panel.mutation", menu = "menu.mutation", module = MutationPanel },
	trocas = { title = "panel.trade", menu = "menu.trade", module = TradePanel },
	slimedex = { title = "panel.dex", menu = "menu.dex", module = SlimedexPanel },
	-- Rodada 6.
	treino = { title = "panel.training", menu = "menu.training", module = TrainingPanel },
	missoes = { title = "panel.missions", menu = "menu.missions", module = MissionsPanel },
	perfil = { title = "panel.profile", menu = "menu.profile", module = ProfilePanel },
	ranking = { title = "panel.ranking", menu = "menu.ranking", module = RankingPanel },
	opcoes = { title = "panel.settings", menu = "menu.settings", module = SettingsPanel },
	-- Rodada 7.
	viagem = { title = "travel.title", menu = "menu.travel", module = TravelPanel },
	-- Botão só aparece com evento sazonal ativo (state.seasonal).
	natal = { title = "panel.natal", menu = "menu.natal", module = NatalPanel },
	-- Rodada 8: Armazém no menu; Comprador e Reroll abrem pelo prompt no laboratório.
	armazem = { title = "panel.storage", menu = "menu.storage", module = StoragePanel },
	venda = { title = "panel.sell", menu = "panel.sell", module = SellPanel },
	reroll = { title = "panel.reroll", menu = "panel.reroll", module = RerollPanel },
	-- Rodada 10: Estação de Farm (abre pelo prompt no laboratório).
	farm = { title = "panel.farm", menu = "panel.farm", module = FarmPanel },
	melhorias = { title = "panel.upgrades", menu = "menu.upgrades", module = UpgradePanel },
	-- Rodada 13: Mercado de Cargas (moedas), também no NPC e na luta.
	cargas = { title = "panel.charges", menu = "menu.charges", module = ChargeShopPanel },
}
local MENU_ORDER = {
	"natal",
	"missoes",
	"laboratorio",
	"armazem",
	"melhorias",
	"ovos",
	"cargas",
	"loja",
	"mutacao",
	"fusao",
	"treino",
	"trocas",
	"slimedex",
	"perfil",
	"cosmeticos",
	"ranking",
	"zonas",
	"viagem",
	"opcoes",
}

function Hud.mount(remotes: any)
	local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")

	local state: any = nil
	local tradeState: any = nil
	local offlineShown = false
	local openPanel: string? = nil
	local lastHatch = 0
	local toastToken = 0
	local affordKey = ""

	local gui = Instance.new("ScreenGui")
	gui.Name = "SlimeMutationLab"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui

	-- Responsivo: escala e posições vêm de shared/HudLayout, pelo tamanho REAL da
	-- área da interface (sem topbar e sem notch), aplicadas por HudLayoutClient
	-- (Rodada 17). Antes a escala usava o ViewportSize inteiro.
	local touchOnly = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local scale = Instance.new("UIScale")
	scale.Scale = UiScale.compute(1280, 760, UiScale.DESKTOP_MIN)
	scale.Parent = gui
	local touch = touchOnly

	-- Topo: status.
	local top = Ui.frame(gui, "Status", Ui.COLORS.header)
	top.AnchorPoint = Vector2.new(0.5, 0)
	top.Position = UDim2.new(0.5, 0, 0, 6)
	top.Size = UDim2.fromOffset(640, 40)
	top.BackgroundTransparency = 0.15
	Ui.corner(top, 10)
	local stats = Ui.label(top, "Carregando seus dados...", 16)
	stats.Size = UDim2.fromScale(1, 1)
	-- Rodada 12: o contador "Slimes x/y" muda de cor (amarelo perto, vermelho cheio).
	stats.RichText = true
	stats.TextXAlignment = Enum.TextXAlignment.Center
	stats.Font = Enum.Font.GothamBold
	-- Rodada 7: nível do jogador e barra de XP logo abaixo do status.
	LevelHud.mount(gui, top)
	Sprint.mount(Config)

	-- Aviso (mensagens do servidor).
	local toast = Ui.label(gui, "", 15, Ui.COLORS.ink)
	toast.Name = "Aviso"
	toast.AnchorPoint = Vector2.new(0.5, 0)
	toast.Position = UDim2.new(0.5, 0, 0, 68)
	toast.Size = UDim2.fromOffset(640, 0)
	toast.AutomaticSize = Enum.AutomaticSize.Y
	toast.TextXAlignment = Enum.TextXAlignment.Center
	toast.BackgroundColor3 = Ui.COLORS.panel
	toast.BackgroundTransparency = 0.2
	toast.Visible = false
	Ui.corner(toast, 8)
	Ui.textPadding(toast, 8)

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

	-- Menu embaixo à esquerda (grade de 3 colunas no PC).
	local menu = Ui.frame(gui, "Menu")
	menu.AnchorPoint = Vector2.new(0, 1)
	menu.Position = UDim2.new(0, 12, 1, -12)
	-- Rodada 9 (playtest mobile): no toque o canto de baixo à esquerda é do joystick.
	-- O menu vira um botão "📋 Menu" na lateral esquerda (acima do joystick) que abre
	-- a grade ao lado; escolher um painel fecha a grade.
	local menuToggle: TextButton? = nil
	if touch then
		-- Grade aberta logo abaixo do status (não sobe nele) e acima dos avisos.
		menu.AnchorPoint = Vector2.new(0, 0)
		menu.Position = UDim2.fromOffset(104, 72)
		menu.ZIndex = 5
		menu.Visible = false
		local toggle = Ui.button(gui, "📋 Menu", "normal", UDim2.fromOffset(84, 44), function()
			menu.Visible = not menu.Visible
		end)
		toggle.Name = "MenuToque"
		toggle.AnchorPoint = Vector2.new(0, 0.5)
		toggle.Position = UDim2.new(0, 12, 0.42, 0)
		toggle.TextSize = 15
		menuToggle = toggle
	end
	local cellHeight = if touch then 42 else 36
	local columns = if touch then 4 else 3
	menu.Size = UDim2.fromOffset(columns * 88, math.ceil(#MENU_ORDER / columns) * (cellHeight + 5))
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(82, cellHeight)
	grid.CellPadding = UDim2.fromOffset(6, 6)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = menu

	-- Painel à direita.
	local panel = Ui.frame(gui, "Painel", Ui.COLORS.panel)
	panel.AnchorPoint = Vector2.new(1, 0)
	panel.Position = UDim2.new(1, -12, 0, 56)
	panel.Size = UDim2.new(0, 460, 1, -80)
	panel.BackgroundTransparency = 0.05
	panel.Visible = false
	Ui.corner(panel, 12)

	local panelTitle = Ui.label(panel, "", 20, Ui.COLORS.accent)
	panelTitle.Font = Enum.Font.GothamBold
	panelTitle.Position = UDim2.fromOffset(94, 10)
	panelTitle.Size = UDim2.new(1, -106, 0, 28)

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
	local lastRenderedPanel: string? = nil
	local waitingFocus = false

	local function renderPanel()
		local key = openPanel
		-- Rodada 15: não redesenha o painel enquanto o jogador digita numa caixa
		-- dele (moedas da troca, busca do Depósito). Antes o redesenho apagava o
		-- texto no meio da digitação. Redesenha quando a caixa perde o foco.
		local focused = UserInputService:GetFocusedTextBox()
		if
			key ~= nil
			and key == lastRenderedPanel
			and focused ~= nil
			and focused:IsDescendantOf(body)
		then
			if not waitingFocus then
				waitingFocus = true
				focused.FocusLost:Once(function()
					waitingFocus = false
					task.defer(renderPanel)
				end)
			end
			return
		end
		if key == nil or state == nil then
			lastRenderedPanel = nil
			panel.Visible = false
			HudLayoutClient.setPanelOpen(false)
			Sprint.setHidden(false)
			PistolClient.setHidden(false)
			return
		end
		local entry = PANELS[key]
		-- Rodada 10 (parte 2): funil da loja (1 por visita).
		if key == "loja" and lastRenderedPanel ~= "loja" and remotes.telemetria ~= nil then
			remotes.telemetria:FireServer({ kind = "loja" })
		end
		lastRenderedPanel = key
		panel.Visible = true
		HudLayoutClient.setPanelOpen(true)
		Sprint.setHidden(true)
		PistolClient.setHidden(true)
		panelTitle.Text = Locale.t(entry.title)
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

	local closeButton = Ui.button(
		panel,
		Locale.t("common.close"),
		"normal",
		UDim2.fromOffset(72, 32),
		function()
			setPanel(nil)
		end
	)
	-- No canto esquerdo: o canto direito fica sob a lista de jogadores do Roblox.
	closeButton.Position = UDim2.fromOffset(12, 10)

	local menuButtons: { [string]: TextButton } = {}
	for index, key in MENU_ORDER do
		local menuButton = Ui.button(
			menu,
			Locale.t(PANELS[key].menu),
			if key == "cosmeticos" or key == "loja" or key == "natal" then "premium" else "normal",
			UDim2.new(1, 0, 0, 38),
			function()
				setPanel(key)
				if touch then
					menu.Visible = false
				end
			end
		)
		menuButton.LayoutOrder = index
		menuButton.TextSize = if touch then 14 else 13
		menuButton.Name = `Menu_{key}`
		-- Natal só aparece quando o snapshot traz um evento sazonal ativo.
		menuButton.Visible = key ~= "natal"
		menuButtons[key] = menuButton
	end
	local function relabel()
		for key, menuButton in menuButtons do
			menuButton.Text = Locale.t(PANELS[key].menu)
		end
		closeButton.Text = Locale.t("common.close")
	end
	-- Aviso nos botões com algo para resgatar.
	local function markClaimable()
		if state == nil then
			return
		end
		local ready = false
		for _, key in { "daily", "weekly" } do
			local group = (state.missions or {})[key]
			for _, mission in (if type(group) == "table" then group.list else nil) or {} do
				if mission.done and not mission.claimed then
					ready = true
				end
			end
		end
		menuButtons.missoes.Text = Locale.t("menu.missions") .. (if ready then " ❗" else "")
		local dexReady = false
		for _, row in state.dexRewards or {} do
			if row.complete and not row.claimed then
				dexReady = true
			end
		end
		menuButtons.slimedex.Text = Locale.t("menu.dex") .. (if dexReady then " ❗" else "")
		-- Rodada 7: botão do evento sazonal (só com evento ativo) e aviso de presente.
		local seasonal = state.seasonal
		menuButtons.natal.Visible = type(seasonal) == "table"
		if type(seasonal) == "table" then
			local gift = false
			for _, day in seasonal.advent or {} do
				if day.available and not day.late then
					gift = true
				end
			end
			for _, mission in seasonal.missions or {} do
				if not mission.claimed and (mission.progress or 0) >= (mission.target or 1) then
					gift = true
				end
			end
			menuButtons.natal.Text = Locale.t("menu.natal") .. (if gift then " ❗" else "")
		end
		-- Toque: o botão do menu avisa quando algum item tem algo para resgatar.
		if menuToggle ~= nil then
			local any = false
			for _, menuButton in menuButtons do
				any = any
					or (menuButton.Visible and string.find(menuButton.Text, "❗", 1, true) ~= nil)
			end
			menuToggle.Text = if any then "📋 Menu ❗" else "📋 Menu"
		end
	end

	local function renderStats()
		if state == nil then
			return
		end
		FullStorage.watch(state)
		local luck = tonumber(state.luck) or 1
		local boost = tonumber(state.luckBoostSeconds) or 0
		local luckText = `Sorte x{Ui.formatRate(luck)}`
		if boost > 0 then
			luckText ..= ` ({Ui.formatDuration(boost)})`
		end
		local serverLuck = tonumber(state.serverLuckSeconds) or 0
		if serverLuck > 0 then
			luckText ..= " 🍀"
		end
		-- Rodada 10: bônus de moedas ativo (amigos/Premium/passes) e farm da sessão.
		local mult = tonumber(state.coinMultiplier) or 1
		local bonusText = if mult > 1.001
			then ` (x{Ui.formatRate(math.floor(mult * 100 + 0.5) / 100)})`
			else ""
		local farmSession = tonumber(player:GetAttribute("FarmSessao")) or 0
		local farmText = if player:GetAttribute("FarmAtiva") == true
			then `   ·   🧪 Farm +{Ui.formatCoins(farmSession)}`
			else ""
		stats.Text = table.concat({
			`Moedas {Ui.formatCoins(tonumber(state.coins) or 0)}{bonusText}`,
			`+{Ui.formatRate((tonumber(state.incomePerSecond) or 0) * 60)}/min`,
			FullStorage.counterText(state, true),
			luckText,
			`Pistola nv {tostring(state.gunLevel or 1)}`,
		}, "   ·   ") .. (if type(state.seasonal) == "table"
			then `   ·   ❄ {Ui.formatCoins(tonumber(state.seasonal.flocos) or 0)}`
			else "") .. farmText
	end
	player:GetAttributeChangedSignal("FarmSessao"):Connect(function()
		renderStats()
		if openPanel == "farm" then
			renderPanel()
		end
	end)
	player:GetAttributeChangedSignal("FarmAtiva"):Connect(function()
		renderStats()
		if openPanel == "farm" then
			renderPanel()
		end
	end)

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

	-- Rodada 15: quais pacotes de carga cabem no bolso (o Mercado aberto ficava
	-- com o total e os botões parados enquanto as moedas mudavam).
	local function chargeAffordKey(): string
		if state == nil or type(state.charges) ~= "table" then
			return ""
		end
		local coins = tonumber(state.coins) or 0
		local parts: { string } = {}
		for _, charge in state.charges do
			for _, bundle in (if type(charge.bundles) == "table" then charge.bundles else {}) do
				table.insert(parts, if coins >= (tonumber(bundle.price) or 0) then "1" else "0")
			end
		end
		return table.concat(parts)
	end
	local chargeKey = ""

	local function renderAll()
		if state ~= nil then
			state.trade = tradeState
		end
		renderStats()
		if state ~= nil then
			LevelHud.render(state)
			-- Evento sazonal acabou com o painel aberto: fecha.
			if openPanel == "natal" and type(state.seasonal) ~= "table" then
				openPanel = nil
			end
			SeasonalFx.render(state)
		end
		renderPanel()
		markClaimable()
		affordKey = eggAffordKey()
		if state ~= nil then
			Showcase.render(state, Config)
			BagMenu.render(state)
			TutorialUi.render(state)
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
	-- Rodada 7: viagem rápida (o servidor confere tudo).
	actions.travel = function(waypointId: string)
		if remotes.travel ~= nil then
			remotes.travel:FireServer(waypointId)
		end
		openPanel = nil
		renderPanel()
	end
	-- Rodada 7: calendário, loja de Natal e missões do evento.
	actions.eventAction = function(payload: any)
		if remotes.eventAction ~= nil then
			remotes.eventAction:FireServer(payload)
		end
	end
	actions.refreshPanel = renderPanel
	actions.getSelectedCharge = function(): string
		return PistolClient.selectedCharge()
	end
	actions.selectCharge = function(chargeId: string)
		PistolClient.select(chargeId)
		renderPanel()
	end
	actions.hatch = function(eggId: string)
		local now = os.clock()
		if now - lastHatch < 0.25 then
			return
		end
		lastHatch = now
		remotes.hatch:FireServer(eggId)
	end
	actions.tutorialHatch = function(elementId: string)
		remotes.tutorialHatch:FireServer(elementId)
		setPanel(nil)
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
	-- Rodada 13: `amount` = 1, 10 ou 50; chargeId "gratis" = cargas grátis.
	actions.buyCharge = function(chargeId: string, amount: number?)
		remotes.buyCharge:FireServer(chargeId, amount or 1)
	end
	actions.upgradeGun = function(track: string?)
		remotes.upgradeGun:FireServer(track)
	end
	actions.upgradeShelf = function()
		remotes.upgradeShelf:FireServer()
	end
	actions.buyCosmetic = function(cosmeticId: string)
		remotes.buyCosmetic:FireServer(cosmeticId)
	end
	actions.equipCosmetic = function(uid: string, slot: string, cosmeticId: string)
		remotes.equipCosmetic:FireServer(uid, slot, cosmeticId)
	end
	actions.openCosmetics = function(uid: string)
		CosmeticPanel.select(uid)
		openPanel = "cosmeticos"
		renderPanel()
	end
	actions.fuse = function(uidA: string, uidB: string, method: string)
		remotes.fuse:FireServer(uidA, uidB, method)
	end
	actions.cancelFusion = function()
		remotes.cancelFusion:FireServer()
	end
	actions.openFusion = function(uid: string)
		FusionPanel.select(uid)
		openPanel = "fusao"
		renderPanel()
	end
	actions.flee = function()
		remotes.flee:FireServer()
	end
	-- Rodada 12: a captura é segurando o clique com a pistola (client/PistolClient).
	actions.capture = function(chargeId: string)
		PistolClient.select(chargeId)
		if ownedCharge(chargeId) <= 0 then
			showToast(
				"Você não tem essa carga. Compre com moedas no menu 💰 Cargas ou escolha outra."
			)
			return
		end
		showToast(
			"Mire e clique no slime para lutar; quando ele cair atordoado, segure o clique nele para aspirar."
		)
	end
	actions.buyProduct = function(productId: number)
		local ok, err = pcall(function()
			MarketplaceService:PromptProductPurchase(player, productId)
		end)
		if not ok then
			warn(`[Slime Mutation Lab] compra: {tostring(err)}`)
			showToast("Não foi possível abrir a compra agora. Tente de novo em instantes.")
		end
	end
	actions.simulate = function(productKey: string)
		if remotes.simulate == nil then
			showToast("Simulação só existe no Studio.")
			return
		end
		remotes.simulate:FireServer(productKey)
	end
	-- Rodada 8: toda compra Robux passa pelo servidor (política da região e pedido
	-- pendente). No Studio, produto com id 0 é simulado logo depois do pedido.
	actions.requestPurchase = function(productKey: string, extra: any?)
		if remotes.requestPurchase == nil then
			return
		end
		remotes.requestPurchase:FireServer(productKey, extra)
		local productId = 0
		for _, product in (if state ~= nil then state.products else nil) or {} do
			if product.id == productKey then
				productId = tonumber(product.productId) or 0
			end
		end
		if productId <= 0 and remotes.simulate ~= nil then
			remotes.simulate:FireServer(productKey)
		end
	end
	actions.openEggs = function(key: string, count: number)
		if remotes.eggAction ~= nil then
			remotes.eggAction:FireServer("open", key, count)
		end
	end
	actions.eggAction = function(action: string, a: any?, b: any?)
		if remotes.eggAction ~= nil then
			remotes.eggAction:FireServer(action, a, b)
		end
	end
	actions.bagAction = function(action: string, a: any?, b: any?)
		if remotes.bagAction ~= nil then
			remotes.bagAction:FireServer(action, a, b)
		end
	end
	actions.sell = function(uids: { string }, options: any)
		if remotes.sellAction ~= nil then
			remotes.sellAction:FireServer("sell", uids, options)
		end
	end
	actions.reroll = function(uid: string)
		if remotes.rerollAction ~= nil then
			remotes.rerollAction:FireServer("random", uid)
		end
	end
	actions.openPanel = function(key: string)
		openPanel = key
		renderPanel()
	end

	-- Caixa de texto (apelido). onSubmit recebe o texto digitado.
	local function promptText(
		titleText: string,
		hint: string,
		initial: string,
		maxLength: number,
		onSubmit: (string) -> ()
	)
		Ui.clear(dialog)
		local title = Ui.paragraph(dialog, titleText, 18, Ui.COLORS.ink)
		title.Font = Enum.Font.GothamBold
		title.LayoutOrder = 1
		title.ZIndex = 52
		local text = Ui.paragraph(dialog, hint, 13, Ui.COLORS.muted)
		text.LayoutOrder = 2
		text.ZIndex = 52
		local box = Instance.new("TextBox")
		box.Size = UDim2.new(1, 0, 0, 34)
		box.BackgroundColor3 = Ui.COLORS.panelAlt
		box.TextColor3 = Ui.COLORS.ink
		box.Font = Enum.Font.GothamMedium
		box.TextSize = 16
		box.ClearTextOnFocus = false
		box.Text = initial
		box.LayoutOrder = 3
		box.ZIndex = 52
		box.Parent = dialog
		Ui.corner(box, 6)
		box:GetPropertyChangedSignal("Text"):Connect(function()
			if utf8.len(box.Text) ~= nil and (utf8.len(box.Text) :: number) > maxLength then
				box.Text = string.sub(box.Text, 1, utf8.offset(box.Text, maxLength + 1) - 1)
			end
		end)
		local row = Ui.row(dialog, 4, 38)
		local half = UDim2.new(0.5, -3, 1, 0)
		Ui.button(row, Locale.t("common.cancel"), "normal", half, function()
			modal.Visible = false
		end).ZIndex =
			52
		Ui.button(row, Locale.t("rename.save"), "primary", half, function()
			modal.Visible = false
			onSubmit(box.Text)
		end).ZIndex =
			52
		modal.Visible = true
		box:CaptureFocus()
	end

	actions.rename = function(uid: string, nickname: string, speciesName: string)
		local max = tonumber(state and state.nicknameMax) or 20
		promptText(
			Locale.t("rename.title", { species = speciesName }),
			Locale.t("rename.hint", { max = max }),
			nickname,
			max,
			function(text: string)
				remotes.setNickname:FireServer(uid, text)
			end
		)
	end
	actions.collectFlasks = function()
		remotes.collectFlasks:FireServer()
	end
	actions.incubator = function(action: string, a: any?, b: any?)
		remotes.incubator:FireServer(action, a, b)
	end
	actions.trade = function(action: string, a: any?, b: any?)
		remotes.tradeAction:FireServer(action, a, b)
	end
	-- Rodada 6.
	actions.rewards = function(action: string, a: any?, b: any?)
		remotes.rewards:FireServer(action, a, b)
	end
	actions.train = function(action: string, uid: string, stat: string)
		remotes.train:FireServer(action, uid, stat)
	end
	actions.openTraining = function(uid: string)
		TrainingPanel.select(uid)
		openPanel = "treino"
		renderPanel()
	end
	-- Turbo: usa crédito guardado; sem crédito, o servidor guarda o pedido e aqui
	-- abre a compra (no Studio sem id, simula).
	actions.trainTurbo = function(uid: string, stat: string, credits: number)
		remotes.train:FireServer("turbo", uid, stat)
		if credits > 0 or state == nil then
			return
		end
		local productId = tonumber((state.training or {}).turboProductId) or 0
		if productId > 0 then
			actions.buyProduct(productId)
		elseif remotes.simulate ~= nil then
			remotes.simulate:FireServer("treino_turbo")
		else
			showToast("Treino Turbo ainda não está à venda.")
		end
	end
	actions.buyPass = function(passId: string, gamePassId: number)
		if gamePassId > 0 and remotes.telemetria ~= nil then
			remotes.telemetria:FireServer({ kind = "pedido_passe" })
		end
		if gamePassId > 0 then
			local ok, err = pcall(function()
				MarketplaceService:PromptGamePassPurchase(player, gamePassId)
			end)
			if not ok then
				warn(`[Slime Mutation Lab] compra: {tostring(err)}`)
				showToast("Não foi possível abrir a compra agora. Tente de novo em instantes.")
			end
		elseif remotes.simulatePass ~= nil then
			remotes.simulatePass:FireServer(passId)
		else
			showToast("Gamepass ainda não está à venda.")
		end
	end
	actions.simulatePass = function(passId: string)
		if remotes.simulatePass ~= nil then
			remotes.simulatePass:FireServer(passId)
		end
	end
	actions.setLanguage = function(language: string)
		Locale.language = language
		relabel()
		renderAll()
	end
	actions.play = SettingsPanel.play
	-- Rodada 10: farm AFK, convite e avisos fora do jogo.
	actions.farm = function(action: string)
		if remotes.farmAction ~= nil then
			remotes.farmAction:FireServer(action)
		end
	end
	actions.invite = EngagementClient.invite
	actions.labUpgrade = function(action: string, id: string?)
		if remotes.labMelhoria ~= nil then
			remotes.labMelhoria:FireServer(action, id)
		end
	end
	actions.setNotifications = EngagementClient.setNotifications

	-- Moedas dos frascos enquanto estava fora: aviso com "Coletar" (uma vez).
	local function offerOfflineCollect()
		if offlineShown or state == nil then
			return
		end
		local pending = tonumber(state.flaskPending) or 0
		if pending <= 0 then
			return
		end
		offlineShown = true
		Ui.clear(dialog)
		local title = Ui.paragraph(
			dialog,
			Locale.t("flasks.offline", { coins = Ui.formatCoins(pending) }),
			18,
			Ui.COLORS.warn
		)
		title.Font = Enum.Font.GothamBold
		title.LayoutOrder = 1
		title.ZIndex = 52
		local note = Ui.paragraph(
			dialog,
			`Só os frascos expostos na prateleira rendem. Offline rende {math.floor(
				(tonumber(state.flaskOfflineFactor) or 0) * 100
			)}% por até {tostring(state.flaskOfflineHours or 8)}h.`,
			13,
			Ui.COLORS.muted
		)
		note.LayoutOrder = 2
		note.ZIndex = 52
		local row = Ui.row(dialog, 3, 40)
		Ui.button(
			row,
			Locale.t("flasks.collect", { coins = Ui.formatCoins(pending) }),
			"primary",
			UDim2.fromScale(1, 1),
			function()
				modal.Visible = false
				remotes.collectFlasks:FireServer()
			end
		).ZIndex =
			52
		modal.Visible = true
	end

	actions.confirm = confirm
	FusionPanel.setConfig(Config)
	MutationPanel.setConfig(Config)
	RankingPanel.setConfig(Config)
	SettingsPanel.setConfig(Config)
	Nameplates.start()
	EventFx.mount(gui, Config)
	SeasonalFx.start()
	BattleUi.mount(gui, actions)
	BagMenu.mount(gui, Config, actions)
	TutorialUi.mount(gui, remotes.dicaVista)
	Followers.start(Config)

	-- Rodada 12: pistola como centro da caça (mirar/clicar, segurar para aspirar,
	-- seletor de cargas 1-4) em client/PistolClient.
	PistolClient.mount(gui, Config, remotes.pistola, showToast, function()
		return state
	end)
	ZoneLocks.mount(gui, Config, remotes.zonaLiberada, showToast)
	FullStorage.mount(gui, remotes.inventarioCheio, actions)
	remotes.raroNoBioma.OnClientEvent:Connect(function(payload: any)
		if type(payload) ~= "table" then
			return
		end
		SettingsPanel.play("anuncio")
		-- Rodada 14: o raro é de quem o fez nascer (reserva) e depois fica livre.
		local mine = payload.ownerId ~= nil and payload.ownerId == player.UserId
		local seconds = math.floor(tonumber(payload.reserveSeconds) or 0)
		local reserve = if mine
			then ` É seu: fica reservado para você por {seconds} s.`
			elseif
				payload.owner ~= nil
			then ` Reservado para {tostring(payload.owner)} por {seconds} s; depois fica livre.`
			else ""
		local kind = if payload.source == "garantia" and mine then " (anti-azar)" else ""
		showToast(
			`★ Um {tostring(payload.rarityName)}{kind} selvagem apareceu em {tostring(
				payload.biomeName
			)}: {tostring(payload.name)}! Procure a coluna de luz.{reserve}`
		)
	end)

	-- Prompts do mapa (Incubadora, Loja, Terminal, Ateliê) abrem painéis.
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

	remotes.battle.OnClientEvent:Connect(function(payload: any)
		BattleUi.render(payload)
		PistolClient.onBattle(payload)
	end)

	-- Rodada 8: animação de chocagem (resultado já sorteado no servidor) e auto-abrir.
	HatchFx.mount(Config)
	HatchFx.setOnFinished(function()
		if state == nil then
			return
		end
		local key, count = EggPanel.nextAuto(state)
		if key ~= nil then
			task.wait(0.4)
			actions.openEggs(key, count)
		elseif openPanel == "ovos" then
			renderPanel()
		end
	end)
	if remotes.eggOpened ~= nil then
		remotes.eggOpened.OnClientEvent:Connect(function(payload: any)
			if type(payload) ~= "table" then
				return
			end
			local tier = Config.EggTiers.tiers[string.split(tostring(payload.key), ":")[1]]
			payload.tier = tier
			payload.skip = state ~= nil and state.alwaysSkipHatch == true
			HatchFx.play(payload)
		end)
	end
	AnnounceUi.mount(Config)
	-- Rodada 10 (5d): animação de captura (resultado já decidido no servidor).
	CaptureFx.mount(Config)
	if remotes.capturaFx ~= nil then
		remotes.capturaFx.OnClientEvent:Connect(CaptureFx.play)
	end
	EngagementClient.mount(remotes.engajamento, remotes.farmAction, showToast)
	-- Rodada 10: botão "Convidar" fixo (o bônus aparece no status: x1,1 por amigo).
	local inviteButton = Ui.button(
		gui,
		"👥 Convidar",
		"primary",
		UDim2.fromOffset(110, 34),
		function()
			EngagementClient.invite()
		end
	)
	inviteButton.Name = "Convidar"
	inviteButton.AnchorPoint = Vector2.new(0, 0)
	inviteButton.Position = if touch then UDim2.new(0, 12, 0.42, 30) else UDim2.fromOffset(12, 6)
	inviteButton.TextSize = 14
	local function relabelInvite()
		local friends = if state ~= nil then tonumber(state.friendsInServer) or 0 else 0
		inviteButton.Text = if friends > 0
			then `👥 Convidar ({friends} +{friends * 10}%)`
			else "👥 Convidar"
	end
	player:GetAttributeChangedSignal("AmigosNoServidor"):Connect(relabelInvite)
	-- Rodada 17: posições de tudo pelo tamanho da tela (celular em pé/deitado,
	-- notch, tablet, PC), luta × painel × pistola sem sobreposição.
	HudLayoutClient.mount(gui, scale, touch)
	if remotes.anuncio ~= nil then
		remotes.anuncio.OnClientEvent:Connect(AnnounceUi.show)
	end

	if remotes.levelUp ~= nil then
		remotes.levelUp.OnClientEvent:Connect(LevelHud.levelUp)
	end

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
				local key = eggAffordKey()
				if key ~= affordKey then
					affordKey = key
					if openPanel == "ovos" then
						renderPanel()
					end
				end
				local charges = chargeAffordKey()
				if charges ~= chargeKey then
					chargeKey = charges
					if openPanel == "cargas" then
						renderPanel()
					end
				elseif openPanel == "cargas" then
					-- Rodada 17 (P8): o total do topo do Mercado anda a cada moeda.
					local total = body:FindFirstChild("MoedasMercado", true)
					if total ~= nil and total:IsA("TextLabel") then
						total.Text = ChargeShopPanel.coinsText(tonumber(state.coins) or 0)
					end
				end
			end
			return
		end
		if type(payload.state) ~= "table" then
			return
		end
		local first = state == nil
		state = payload.state
		if first then
			-- Tela de carregamento (ReplicatedFirst) espera por isto.
			player:SetAttribute("DadosProntos", true)
			SettingsPanel.apply(state.settings)
			if touch then
				BagMenu.setExpanded(false)
			end
		end
		renderAll()
		PistolClient.refresh()
		ZoneLocks.render(state)
		relabelInvite()
		offerOfflineCollect()
		if type(payload.message) == "string" then
			showToast(payload.message)
		end
	end)

	-- Trocas: estado só deste jogador.
	remotes.tradeState.OnClientEvent:Connect(function(payload: any)
		if type(payload) ~= "table" then
			return
		end
		local wasActive = tradeState ~= nil and tradeState.active == true
		tradeState = payload
		if state ~= nil then
			state.trade = payload
		end
		if payload.openPanel == true or (payload.active == true and not wasActive) then
			openPanel = "trocas"
		end
		if openPanel == "trocas" then
			renderPanel()
		end
		if type(payload.message) == "string" and payload.message ~= "" then
			showToast(payload.message)
		end
	end)
	remotes.tradeAction:FireServer("state")

	-- A prateleira pode chegar antes do mapa replicar: refaz quando a âncora aparecer.
	task.spawn(function()
		local world = Workspace:WaitForChild("Mundo", 60)
		local lab = if world ~= nil then world:WaitForChild("Laboratorio", 30) else nil
		if lab ~= nil then
			lab:WaitForChild("AncoraPrateleira", 30)
			if state ~= nil then
				Showcase.render(state, Config)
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
