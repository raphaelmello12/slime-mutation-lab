--!strict

-- Painel Loja: cargas (moeda), pacotes (Robux, ids placeholder), pistola e prateleira.
-- Rodada 10 (parte 1): abas Destaques / Ovos / Passes / Cosméticos / Aceleradores /
-- Cargas (moedas), selos calculados (Melhor valor, Entrada, -N%, 1x por conta),
-- prévia dos cosméticos, "Chances" nos ovos e confirmação antes de toda compra.
-- Regras em shared/ShopLayout e Config/Shop.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Ui = require(script.Parent:WaitForChild("Ui")) :: any
local SlimeVisual = require(script.Parent:WaitForChild("SlimeVisual")) :: any
local EggPanel = require(script.Parent:WaitForChild("EggPanel")) :: any
local Locale = require(Shared:WaitForChild("Locale")) :: any
local Config = require(Shared:WaitForChild("Config")) :: any
local ShopLayout = require(Shared:WaitForChild("ShopLayout")) :: any

local ShopPanel = {}

local currentTab = "destaques"

local BADGE_COLORS: { [string]: Color3 } = {
	valor = Color3.fromRGB(60, 170, 90),
	desconto = Color3.fromRGB(220, 80, 80),
	entrada = Color3.fromRGB(60, 130, 220),
	unico = Color3.fromRGB(150, 110, 230),
}

local function badgeRow(card: Instance, badges: { any }, order: number)
	if #badges == 0 then
		return
	end
	local row = Ui.frame(card, "Selos")
	row.LayoutOrder = order
	row.Size = UDim2.new(1, 0, 0, 22)
	Ui.list(row, 6, true)
	for index, badge in badges do
		local text = if badge.id == "desconto"
			then badge.text
			else Locale.t(`shop.badge.{badge.id}`)
		local label = Ui.label(row, ` {text} `, 12, Color3.new(1, 1, 1))
		label.Font = Enum.Font.GothamBold
		label.AutomaticSize = Enum.AutomaticSize.X
		label.Size = UDim2.fromOffset(0, 22)
		label.BackgroundTransparency = 0
		label.BackgroundColor3 = BADGE_COLORS[badge.id] or Ui.COLORS.panelAlt
		label.LayoutOrder = index
		Ui.corner(label, 6)
	end
end

-- Mensagem quando o id ainda é 0 (produto/passe não criado no Creator Hub).
local function notConfigured(actions: any, state: any, kind: string)
	if state.isStudio == true then
		actions.toast(
			`{kind} com id 0 (placeholder). No Studio use "Simular". Crie no Creator Hub e coloque o id no Config.`
		)
	else
		actions.toast(Locale.t("shop.notForSale"))
	end
end

local function section(body: Instance, title: string, order: number)
	local label = Ui.label(body, title, 15, Ui.COLORS.muted)
	label.Font = Enum.Font.GothamBold
	label.LayoutOrder = order
end

local function chargeCard(
	body: Instance,
	charge: any,
	order: number,
	actions: any,
	playerLevel: number
)
	local card = Ui.card(body, tostring(charge.id), order)
	local chargeId = tostring(charge.id)
	local selected = actions.getSelectedCharge() == chargeId
	local titleText = `{tostring(charge.displayName)} · você tem {charge.owned or 0}`
	-- Rodada 7: carga melhor libera pelo nível do jogador.
	local needed = tonumber(charge.requiredLevel) or 1
	local levelLocked = playerLevel < needed
	-- Rodada 13: o nível trava só a COMPRA com moedas (as que você tem funcionam).
	titleText = (if charge.coinBase == true then "💰 " else "💎 ") .. titleText
	if levelLocked then
		titleText ..= ` · compra com moedas no nv {needed}`
	end
	local title = Ui.label(card, titleText, 15)
	title.Font = Enum.Font.GothamBold
	title.LayoutOrder = 1

	local multiplier = Ui.formatRate(tonumber(charge.multiplier) or 1)
	local lines = if charge.premium == true then {} else { `Chance de captura x{multiplier}.` }
	if type(charge.auraName) == "string" and charge.auraName ~= "" then
		local auraName = charge.auraName
		table.insert(lines, `Grava a aura {auraName} no slime capturado.`)
		table.insert(lines, "A aura é só visual: não muda Poder nem renda.")
	end
	if charge.premium == true then
		table.insert(lines, "Premium: a chance de captura é igual à da Básica; só muda a aura.")
	end
	if charge.coinBase == true then
		table.insert(lines, "Carga de MOEDAS: pacotes x10 e x50 mais baratos no Mercado de Cargas.")
	end
	local ivFloor = tonumber(charge.ivFloor) or 0
	if ivFloor > 0 then
		table.insert(
			lines,
			`IV de cada atributo nunca abaixo de {ivFloor} (a chance de 91–100 é a mesma).`
		)
	end
	if chargeId == "carga_super" or chargeId == "carga_mestra" then
		table.insert(
			lines,
			`Grátis: compra com moedas a partir do nível {needed}, cai dos chefes (Rei Magma, Matriarca do Lodo, Guardião da Caverna) e vem em missões, Slimedex e treinadores. Robux só adianta.`
		)
	end
	Ui.paragraph(card, table.concat(lines, " "), 13, Ui.COLORS.muted).LayoutOrder = 2

	local row = Ui.row(card, 3, 32)
	local half = UDim2.new(0.5, -3, 1, 0)
	local selectText = if selected then "Na pistola" else "Usar na pistola"
	local selectKind = if selected then "primary" else "normal"
	Ui.button(row, selectText, selectKind, half, function()
		actions.selectCharge(chargeId)
	end)
	local softCost = tonumber(charge.softCost) or 0
	if softCost > 0 and levelLocked then
		Ui.button(
			row,
			Locale.t("level.chargeLocked", { level = needed }),
			"disabled",
			half,
			function() end
		)
	elseif softCost > 0 then
		-- Rodada 13: compra em quantidade (x1/x10/x50) no Mercado de Cargas.
		Ui.button(row, `💰 Comprar (de {Ui.formatCoins(softCost)})`, "normal", half, function()
			actions.openPanel("cargas")
		end)
	end
end

local function contentsText(product: any): string
	local text = tostring(product.description or "")
	local unit, unitName = ShopLayout.unitPrice(Config, tostring(product.id))
	if unit ~= nil then
		text ..= ` · {unit} Robux por {unitName}`
	end
	return text
end

local function productCard(
	body: Instance,
	product: any,
	order: number,
	state: any,
	actions: any,
	context: any
)
	local card = Ui.card(body, tostring(product.id), order)
	local title = Ui.label(card, tostring(product.displayName), 15)
	title.Font = Enum.Font.GothamBold
	title.LayoutOrder = 1
	badgeRow(card, ShopLayout.badges(Config, product, context), 2)
	Ui.paragraph(card, contentsText(product), 13, Ui.COLORS.muted).LayoutOrder = 3

	local definition = Config.devProductsById[tostring(product.id)] or {}
	local preview = false
	local row = Ui.row(card, 5, 36)
	local productId = tonumber(product.productId) or 0
	local robux = tonumber(product.robuxLabel) or 0
	local isEgg = product.category == "ovos"
	local count = 1 + (if isEgg then 1 else 0) + (if state.isStudio == true then 1 else 0)
	if type(definition.cosmeticIds) == "table" and #definition.cosmeticIds > 0 then
		preview = true
		count += 1
	end
	local width = UDim2.new(1 / count, -4, 1, 0)
	if product.onceOwned == true or product.owned == true then
		-- Rodada 11: o botão ocupa a linha toda (antes 1/3 com um buraco do lado).
		Ui.button(row, Locale.t("shop.owned"), "disabled", UDim2.fromScale(1, 1), function() end)
		return
	end
	local productKey = tostring(product.id)
	Ui.button(
		row,
		if robux > 0 then Locale.t("shop.buy", { robux = robux }) else "Comprar (Robux)",
		if productId > 0 then "premium" else "disabled",
		width,
		function()
			if productId <= 0 then
				notConfigured(actions, state, "Produto")
				return
			end
			local extra = if isEgg then " Item aleatório: veja as Chances antes." else ""
			actions.confirm(
				Locale.t("shop.confirmProduct", { name = tostring(product.displayName) }),
				`{robux} Robux. Você recebe: {contentsText(product)}.{extra}`,
				Locale.t("shop.confirm"),
				function()
					actions.requestPurchase(productKey, nil)
				end
			)
		end
	)
	if isEgg then
		Ui.button(row, Locale.t("shop.odds"), "normal", width, function()
			EggPanel.showOdds((state.eggTiers or {}).premiumKey or "premium")
			actions.openPanel("ovos")
		end)
	end
	if preview then
		local shown = false
		local holder: Frame? = nil
		Ui.button(row, Locale.t("shop.preview"), "normal", width, function()
			shown = not shown
			if holder ~= nil then
				holder.Visible = shown
				return
			end
			local frame = Ui.frame(card, "Previa")
			frame.LayoutOrder = 4
			frame.Size = UDim2.new(1, 0, 0, 130)
			local slimeId = ((Config.Tutorial or {}).choices or {})[1]
			local visual = {
				slimeId = if slimeId ~= nil then slimeId.slimeId else Config.Slimes[1].id,
				auraId = "",
				cosmetics = table.clone(definition.cosmeticIds),
				stars = 0,
			}
			local viewport = SlimeVisual.portrait(frame, visual, Config, UDim2.fromOffset(130, 130))
			viewport.BackgroundTransparency = 1
			holder = frame
		end)
	end
	if state.isStudio == true then
		Ui.button(row, Locale.t("shop.simulate"), "normal", width, function()
			actions.simulate(productKey)
		end)
	end
end

local function passCard(body: Instance, pass: any, order: number, state: any, actions: any)
	local card = Ui.card(body, tostring(pass.id), order)
	local title = Ui.label(card, `🎟️ {tostring(pass.displayName)}`, 15, Ui.COLORS.warn)
	title.Font = Enum.Font.GothamBold
	title.LayoutOrder = 1
	badgeRow(card, { { id = "permanente", text = "Permanente" } }, 2)
	Ui.paragraph(card, tostring(pass.description), 13, Ui.COLORS.muted).LayoutOrder = 3
	local row = Ui.row(card, 4, 36)
	local half = UDim2.new(0.5, -3, 1, 0)
	if pass.owned == true then
		Ui.button(row, Locale.t("shop.owned"), "disabled", half, function() end)
		return
	end
	local gamePassId = tonumber(pass.gamePassId) or 0
	local passKey = tostring(pass.id)
	Ui.button(
		row,
		Locale.t("shop.buy", { robux = pass.robuxLabel or 0 }),
		"premium",
		half,
		function()
			if gamePassId <= 0 and state.isStudio ~= true then
				notConfigured(actions, state, "Passe")
				return
			end
			actions.confirm(
				Locale.t("shop.confirmPass", { name = tostring(pass.displayName) }),
				`{tostring(pass.robuxLabel or 0)} Robux, para sempre nesta conta. {tostring(
					pass.description
				)}`,
				Locale.t("shop.confirm"),
				function()
					actions.buyPass(passKey, gamePassId)
				end
			)
		end
	)
	if state.isStudio == true then
		Ui.button(row, Locale.t("shop.simulate"), "normal", half, function()
			actions.simulatePass(passKey)
		end)
	end
end

-- Rodada 8 (0.6): compra DIRETA de um slime à escolha (onde o aleatório pago é
-- restrito). Nada sorteado: escolhe a espécie, IV fixo.
local function directCard(body: Instance, product: any, order: number, state: any, actions: any)
	local card = Ui.card(body, tostring(product.id), order)
	local title = Ui.label(card, tostring(product.displayName), 15, Ui.COLORS.premium)
	title.Font = Enum.Font.GothamBold
	title.LayoutOrder = 1
	Ui.paragraph(
		card,
		`Compra direta e garantida ({tostring(product.robuxLabel)} Robux): você escolhe a espécie abaixo. Todas também `
			.. "saem de graça no Ovo de Chefe. Crédito guardado: "
			.. tostring(state.directSlimeCredits or 0)
			.. ".",
		12,
		Ui.COLORS.muted
	).LayoutOrder =
		2
	local grid = Ui.frame(card, "Escolhas")
	grid.LayoutOrder = 3
	grid.Size = UDim2.fromScale(1, 0)
	grid.AutomaticSize = Enum.AutomaticSize.Y
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.new(0.5, -4, 0, 30)
	layout.CellPadding = UDim2.fromOffset(6, 4)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid
	local productKey = tostring(product.id)
	for index, choice in (state.policy or {}).directChoices or {} do
		local slimeId = tostring(choice.slimeId)
		local button = Ui.button(
			grid,
			tostring(choice.displayName),
			"premium",
			UDim2.fromOffset(100, 30),
			function()
				actions.confirm(
					`Comprar {choice.displayName}?`,
					`Compra direta por {tostring(product.robuxLabel)} Robux. Sem sorteio.`,
					Locale.t("shop.confirm"),
					function()
						actions.requestPurchase(productKey, { slimeId = slimeId })
					end
				)
			end
		)
		button.LayoutOrder = index
		button.TextSize = 12
	end
end

local function coinsTab(body: Instance, state: any, actions: any, nextOrder: () -> number)
	section(body, "Cargas de Contenção", nextOrder())
	if type(state.charges) == "table" then
		for _, charge in state.charges do
			if type(charge) == "table" then
				chargeCard(
					body,
					charge,
					nextOrder(),
					actions,
					tonumber(state.level and state.level.level) or 1
				)
			end
		end
	end

	section(body, "Pistola de Vácuo e prateleira", nextOrder())
	local tools = Ui.card(body, "Ferramentas", nextOrder())
	local gunLevel = tonumber(state.gunLevel) or 1
	local gunMax = tonumber(state.gunMaxLevel) or gunLevel
	local bonus = math.floor(((tonumber(state.gunBonus) or 1) - 1) * 100 + 0.5)
	local gunLine =
		`Pistola nível {gunLevel}/{gunMax}: +{bonus}% na chance de captura. Alcance e Aspiração rápida ficam em Melhorias.`
	Ui.paragraph(tools, gunLine, 14).LayoutOrder = 1
	local gunCost = tonumber(state.gunUpgradeCost) or 0
	local gunRow = Ui.row(tools, 2, 32)
	if gunCost > 0 then
		local nextBonus = math.floor(((tonumber(state.gunNextBonus) or 1) - 1) * 100 + 0.5)
		local text = `Melhorar (+{nextBonus}%) por {Ui.formatCoins(gunCost)}`
		Ui.button(gunRow, text, "normal", UDim2.fromScale(1, 1), function()
			actions.upgradeGun()
		end)
	else
		Ui.button(gunRow, "Pistola no máximo", "disabled", UDim2.fromScale(1, 1), function() end)
	end

	local shelfLine = `Prateleira: {tostring(state.shelfSlots)}/{tostring(state.shelfMax)} frascos.`
	Ui.paragraph(tools, shelfLine, 14).LayoutOrder = 3
	local shelfCost = tonumber(state.shelfUpgradeCost) or 0
	local shelfRow = Ui.row(tools, 4, 32)
	local shelfLevel = tonumber(state.shelfNextLevel) or 1
	local myLevel = tonumber(state.level and state.level.level) or 1
	if shelfCost > 0 and myLevel < shelfLevel then
		Ui.button(
			shelfRow,
			Locale.t("level.zoneLocked", { level = shelfLevel }),
			"disabled",
			UDim2.fromScale(1, 1),
			function() end
		)
	elseif shelfCost > 0 then
		local text = `Ampliar prateleira por {Ui.formatCoins(shelfCost)}`
		Ui.button(shelfRow, text, "normal", UDim2.fromScale(1, 1), function()
			actions.upgradeShelf()
		end)
	else
		Ui.button(
			shelfRow,
			"Prateleira no máximo",
			"disabled",
			UDim2.fromScale(1, 1),
			function() end
		)
	end
end

local function noticeCard(body: Instance, state: any, order: number)
	local note = Ui.card(body, "Aviso", order)
	local serverLuck = tonumber(state.serverLuckSeconds) or 0
	if serverLuck > 0 then
		Ui.paragraph(
			note,
			Locale.t(
				"shop.serverLuck",
				{ time = Ui.formatDuration(serverLuck), name = state.serverLuckBy or "?" }
			),
			14,
			Ui.COLORS.accent
		).LayoutOrder =
			0
	end
	local boost = tonumber(state.luckBoostSeconds) or 0
	if boost > 0 then
		local luck = Ui.formatRate(tonumber(state.luck) or 1)
		local text = `Sorte ativa: x{luck} por mais {Ui.formatDuration(boost)}.`
		Ui.paragraph(note, text, 14, Ui.COLORS.accent).LayoutOrder = 1
	end
	Ui.paragraph(note, Locale.t("shop.fair"), 12, Ui.COLORS.muted).LayoutOrder = 2
	if state.isStudio == true then
		Ui.paragraph(
			note,
			'Studio: productId/gamePassId 0 são placeholders (criar no Creator Hub), então "Comprar" não abre '
				.. 'uma compra real. Use "Simular" para testar o mesmo crédito do servidor.',
			12,
			Ui.COLORS.warn
		).LayoutOrder =
			3
	end
end

local function tabBar(body: Instance, actions: any, order: number)
	local bar = Ui.frame(body, "Abas")
	bar.LayoutOrder = order
	bar.Size = UDim2.fromScale(1, 0)
	bar.AutomaticSize = Enum.AutomaticSize.Y
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(1 / 3, -4, 0, 30)
	grid.CellPadding = UDim2.fromOffset(4, 4)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = bar
	for index, tab in (Config.Shop or {}).tabs or {} do
		local tabId = tab.id
		local button = Ui.button(
			bar,
			Locale.t(`shop.tab.{tabId}`),
			if currentTab == tabId then "primary" else "normal",
			UDim2.fromOffset(100, 30),
			function()
				currentTab = tabId
				actions.refreshPanel()
			end
		)
		button.Name = `Aba_{tabId}`
		button.LayoutOrder = index
		button.TextSize = 13
	end
end

-- Abre a loja já numa aba (ex.: "passes").
function ShopPanel.setTab(tabId: string)
	currentTab = tabId
end

function ShopPanel.render(body: Instance, state: any, actions: any)
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	tabBar(body, actions, nextOrder())
	if currentTab == "moedas" then
		coinsTab(body, state, actions, nextOrder)
		return
	end
	local tabs, entryId = ShopLayout.build(Config, state)
	local offers = (state.policy or {}).offers or {}
	local context = { bestValue = ShopLayout.bestValueIds(Config, offers), entryId = entryId }
	if currentTab == "destaques" then
		noticeCard(body, state, nextOrder())
	end
	if currentTab == "ovos" and (state.policy or {}).paidRandomRestricted == true then
		Ui.paragraph(
			body,
			"Na sua região, itens aleatórios pagos não são vendidos. Os ovos grátis têm os mesmos slimes; "
				.. "abaixo, a compra direta de um slime à escolha.",
			13,
			Ui.COLORS.muted
		).LayoutOrder =
			nextOrder()
	end
	if currentTab == "cosmeticos" then
		local row = Ui.row(body, nextOrder(), 34)
		Ui.button(
			row,
			"Abrir o Ateliê (catálogo completo, por moedas ou Robux)",
			"normal",
			UDim2.fromScale(1, 1),
			function()
				actions.openPanel("cosmeticos")
			end
		)
	end
	local list = tabs[currentTab] or {}
	if #list == 0 then
		Ui.paragraph(body, Locale.t("shop.empty"), 14, Ui.COLORS.muted).LayoutOrder = nextOrder()
	end
	for _, entry in list do
		if entry.kind == "pass" then
			passCard(body, entry.row, nextOrder(), state, actions)
		elseif entry.row.category == "direto" then
			directCard(body, entry.row, nextOrder(), state, actions)
		else
			productCard(body, entry.row, nextOrder(), state, actions, context)
		end
	end
	if currentTab == "aceleradores" then
		Ui.paragraph(
			body,
			"Reroll garantido de elemento: na estação de Reroll do laboratório.",
			12,
			Ui.COLORS.muted
		).LayoutOrder =
			nextOrder()
	end
end

return ShopPanel
