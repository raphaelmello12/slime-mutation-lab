--!strict

-- Painel Loja: cargas (moeda), pacotes (Robux, ids placeholder), pistola e prateleira.

local Ui = require(script.Parent:WaitForChild("Ui")) :: any
local Locale = require(
	game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Locale")
) :: any

local ShopPanel = {}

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
	if levelLocked then
		titleText ..= ` · {Locale.t("level.locked", { level = needed })}`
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
	elseif (tonumber(charge.devProductId) or 0) > 0 then
		table.insert(lines, "Premium (Robux): aura garantida na captura.")
	end
	if chargeId == "carga_super" or chargeId == "carga_mestra" then
		table.insert(
			lines,
			"Também cai dos chefes (Rei Magma, Matriarca do Lodo, Guardião da Caverna)."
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
		Ui.button(row, `Comprar 1 por {Ui.formatCoins(softCost)}`, "normal", half, function()
			actions.buyCharge(chargeId)
		end)
	end
end

local function productCard(body: Instance, product: any, order: number, state: any, actions: any)
	local card = Ui.card(body, tostring(product.id), order)
	local title = Ui.label(card, tostring(product.displayName), 15)
	title.Font = Enum.Font.GothamBold
	title.LayoutOrder = 1
	Ui.paragraph(card, tostring(product.description), 13, Ui.COLORS.muted).LayoutOrder = 2

	local row = Ui.row(card, 3, 36)
	local half = UDim2.new(0.5, -3, 1, 0)
	local productId = tonumber(product.productId) or 0
	local robux = tonumber(product.robuxLabel) or 0
	if product.onceOwned == true then
		Ui.button(row, Locale.t("shop.owned"), "disabled", half, function() end)
		return
	end
	Ui.button(
		row,
		if robux > 0 then Locale.t("shop.buy", { robux = robux }) else "Comprar (Robux)",
		if productId > 0 then "premium" else "disabled",
		half,
		function()
			if productId > 0 then
				actions.requestPurchase(tostring(product.id), nil)
			else
				actions.toast("Produto ainda não criado no Creator Hub (id 0).")
			end
		end
	)
	if state.isStudio == true then
		local productKey = tostring(product.id)
		Ui.button(row, "Simular (Studio)", "normal", half, function()
			actions.simulate(productKey)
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
					"Comprar",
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

function ShopPanel.render(body: Instance, state: any, actions: any)
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end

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
	local gunLine = `Pistola nível {gunLevel}/{gunMax}: +{bonus}% na chance de captura.`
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

	-- Rodada 6: gamepasses permanentes.
	section(body, Locale.t("shop.passes"), nextOrder())
	for _, pass in state.passes or {} do
		local card = Ui.card(body, pass.id, nextOrder())
		local title = Ui.label(card, tostring(pass.displayName), 15, Ui.COLORS.warn)
		title.Font = Enum.Font.GothamBold
		title.LayoutOrder = 1
		Ui.paragraph(card, tostring(pass.description), 13, Ui.COLORS.muted).LayoutOrder = 2
		local row = Ui.row(card, 3, 36)
		local half = UDim2.new(0.5, -3, 1, 0)
		if pass.owned == true then
			Ui.button(row, Locale.t("shop.owned"), "disabled", half, function() end)
		else
			local gamePassId = tonumber(pass.gamePassId) or 0
			Ui.button(
				row,
				Locale.t("shop.buy", { robux = pass.robuxLabel or 0 }),
				"premium",
				half,
				function()
					actions.buyPass(pass.id, gamePassId)
				end
			)
			if state.isStudio == true then
				Ui.button(row, Locale.t("shop.simulate"), "normal", half, function()
					actions.simulatePass(pass.id)
				end)
			end
		end
	end

	section(body, "Pacotes (Robux)", nextOrder())
	local note = Ui.card(body, "Aviso", nextOrder())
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
	Ui.paragraph(
		note,
		"Pacotes só aceleram: tudo também se consegue jogando, e a aura é só visual. "
			.. "A sorte aumenta Épico ou melhor, mutações, drops e captura; as chances "
			.. "mostradas nos Ovos e na luta já incluem a sorte ativa. Cosméticos ficam no Ateliê.",
		12,
		Ui.COLORS.muted
	).LayoutOrder =
		2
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
	if type(state.products) == "table" then
		for _, product in state.products do
			-- Rodada 8: some o que a política da região não permite; reroll fica na
			-- estação de Reroll e o Ovo Premium no painel Ovos (com "Chances").
			local offers = (state.policy or {}).offers or {}
			local allowed = type(product) == "table" and offers[product.id] ~= false
			if allowed and product.category == "direto" then
				directCard(body, product, nextOrder(), state, actions)
			elseif
				allowed
				and product.kind ~= "cosmetico"
				and product.category ~= "reroll"
				and product.category ~= "ovos"
			then
				productCard(body, product, nextOrder(), state, actions)
			end
		end
	end
end

return ShopPanel
