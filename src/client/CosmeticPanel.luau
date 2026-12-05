--!strict

-- Painel Ateliê: cosméticos de slime (chapéus, óculos, capas, asas, rastros...).
-- Só visual: nenhum item muda Poder, renda ou captura.
-- Escolha o slime, clique "Provar" para ver na prévia, compre (moedas ou Robux)
-- e equipe. Itens de chefe não se vendem: só caem nas lutas.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent:WaitForChild("Ui")) :: any
local SlimeVisual = require(script.Parent:WaitForChild("SlimeVisual")) :: any

local CosmeticPanel = {}

local selectedUid: string? = nil
local previewId: string? = nil

local SLOT_ORDER = { "cabeca", "rosto", "costas", "rastro" }

function CosmeticPanel.select(uid: string?)
	selectedUid = uid
	previewId = nil
end

local function findSlime(state: any, uid: string?): any?
	for _, slime in state.inventory or {} do
		if slime.uid == uid then
			return slime
		end
	end
	return nil
end

local function itemCard(
	body: Instance,
	item: any,
	slime: any,
	order: number,
	state: any,
	actions: any
)
	local card = Ui.card(body, tostring(item.id), order)
	local equipped = slime ~= nil
		and type(slime.equipped) == "table"
		and slime.equipped[item.slot] == item.id
	local titleText = tostring(item.displayName)
	if item.owned == true then
		titleText ..= if equipped then "  [EQUIPADO]" else "  [SEU]"
	end
	local title = Ui.label(card, titleText, 15)
	title.Font = Enum.Font.GothamBold
	title.LayoutOrder = 1
	local price = ""
	if item.source == "loja" then
		price = `{Ui.formatCoins(tonumber(item.coins) or 0)} moedas`
	elseif item.source == "robux" then
		price = `Robux (placeholder {tostring(item.robuxLabel)} R$)`
	elseif item.source == "chefe" then
		price = "Só cai de chefe"
	else
		price = "Só cai em luta"
	end
	Ui.paragraph(card, `{tostring(item.description)} · {price}`, 12, Ui.COLORS.muted).LayoutOrder =
		2

	local row = Ui.row(card, 3, 30)
	local third = UDim2.new(0.33, -4, 1, 0)
	local itemId = tostring(item.id)
	Ui.button(
		row,
		if previewId == itemId then "Provando" else "Provar",
		if previewId == itemId then "primary" else "normal",
		third,
		function()
			previewId = if previewId == itemId then nil else itemId
			actions.refreshPanel()
		end
	)
	if item.owned == true then
		if slime == nil then
			Ui.button(row, "Escolha um slime", "disabled", third, function() end)
		elseif equipped then
			Ui.button(row, "Tirar", "normal", third, function()
				actions.equipCosmetic(slime.uid, item.slot, "")
			end)
		else
			Ui.button(row, "Equipar", "primary", third, function()
				previewId = nil
				actions.equipCosmetic(slime.uid, item.slot, itemId)
			end)
		end
	elseif item.source == "loja" then
		local affordable = (tonumber(state.coins) or 0) >= (tonumber(item.coins) or 0)
		Ui.button(
			row,
			`Comprar {Ui.formatCoins(tonumber(item.coins) or 0)}`,
			if affordable then "primary" else "disabled",
			third,
			function()
				if affordable then
					actions.buyCosmetic(itemId)
				else
					actions.toast("Moedas insuficientes.")
				end
			end
		)
	elseif item.source == "robux" then
		local productId = tonumber(item.productId) or 0
		Ui.button(row, "Comprar (Robux)", "premium", third, function()
			actions.buyProduct(productId)
		end)
		if state.isStudio == true then
			local key = tostring(item.productKey)
			Ui.button(row, "Simular (Studio)", "normal", third, function()
				actions.simulate(key)
			end)
		end
	else
		Ui.button(row, "Ganhe lutando", "disabled", third, function() end)
	end
end

function CosmeticPanel.render(body: Instance, state: any, actions: any)
	local config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any
	local inventory = state.inventory or {}
	if selectedUid == nil or findSlime(state, selectedUid) == nil then
		local first = inventory[1]
		for _, slime in inventory do
			if slime.fighting == true then
				first = slime
				break
			end
		end
		selectedUid = if first ~= nil then first.uid else nil
	end
	local slime = findSlime(state, selectedUid)

	local intro = Ui.card(body, "Intro", 0)
	Ui.paragraph(
		intro,
		"Cosméticos são só visuais: zero efeito em Poder, renda ou captura. "
			.. "Aparecem no acompanhante, na luta, no frasco da prateleira e na Bolsa.",
		12,
		Ui.COLORS.muted
	).LayoutOrder =
		1
	if state.isStudio == true then
		Ui.paragraph(
			intro,
			'Studio: os ids de Robux são placeholders (2001+). Use "Simular (Studio)".',
			12,
			Ui.COLORS.warn
		).LayoutOrder =
			2
	end

	-- Escolha do slime e prévia.
	local pick = Ui.card(body, "Slime", 1)
	Ui.label(pick, "Slime:", 13, Ui.COLORS.muted).LayoutOrder = 1
	local grid = Ui.frame(pick, "Grade")
	grid.LayoutOrder = 2
	grid.Size = UDim2.fromScale(1, 0)
	grid.AutomaticSize = Enum.AutomaticSize.Y
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(128, 28)
	layout.CellPadding = UDim2.fromOffset(6, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid
	for index, entry in inventory do
		local uid = tostring(entry.uid)
		local chosen = uid == selectedUid
		local button = Ui.button(
			grid,
			tostring(entry.displayName),
			if chosen then "primary" else "normal",
			UDim2.fromOffset(128, 28),
			function()
				CosmeticPanel.select(uid)
				actions.refreshPanel()
			end
		)
		button.LayoutOrder = index
		button.TextSize = 12
	end
	if slime ~= nil then
		local preview = Ui.frame(pick, "Previa")
		preview.LayoutOrder = 3
		preview.Size = UDim2.new(1, 0, 0, 170)
		local extras = if previewId ~= nil then { previewId :: string } else nil
		local viewport =
			SlimeVisual.portrait(preview, slime.visual, config, UDim2.fromOffset(170, 170), extras)
		viewport.Position = UDim2.fromScale(0.5, 0)
		viewport.AnchorPoint = Vector2.new(0.5, 0)
		local caption = if previewId ~= nil then "Prévia com o item provado" else "Visual atual"
		Ui.label(pick, caption, 12, Ui.COLORS.muted).LayoutOrder = 4
	else
		Ui.paragraph(pick, "Você ainda não tem slimes.", 12, Ui.COLORS.muted).LayoutOrder = 3
	end

	local order = 10
	local items = state.cosmetics or {}
	for _, slot in SLOT_ORDER do
		local slotName = slot
		for _, item in items do
			if item.slot == slot then
				slotName = tostring(item.slotName)
				break
			end
		end
		order += 1
		local header = Ui.label(body, slotName, 15, Ui.COLORS.accent)
		header.Font = Enum.Font.GothamBold
		header.LayoutOrder = order
		for _, item in items do
			if item.slot == slot then
				order += 1
				itemCard(body, item, slime, order, state, actions)
			end
		end
	end

	local bundles = {}
	for _, product in state.products or {} do
		if
			product.kind == "cosmetico"
			and string.find(tostring(product.id), "pacote", 1, true) ~= nil
		then
			table.insert(bundles, product)
		end
	end
	if #bundles > 0 then
		order += 1
		local header = Ui.label(body, "Pacotes (Robux)", 15, Ui.COLORS.premium)
		header.Font = Enum.Font.GothamBold
		header.LayoutOrder = order
		for _, product in bundles do
			order += 1
			local card = Ui.card(body, tostring(product.id), order)
			Ui.label(card, tostring(product.displayName), 15).LayoutOrder = 1
			Ui.paragraph(card, tostring(product.description), 12, Ui.COLORS.muted).LayoutOrder = 2
			local row = Ui.row(card, 3, 30)
			local half = UDim2.new(0.5, -3, 1, 0)
			local productId = tonumber(product.productId) or 0
			Ui.button(row, "Comprar (Robux)", "premium", half, function()
				actions.buyProduct(productId)
			end)
			if state.isStudio == true then
				local key = tostring(product.id)
				Ui.button(row, "Simular (Studio)", "normal", half, function()
					actions.simulate(key)
				end)
			end
		end
	end
end

return CosmeticPanel
