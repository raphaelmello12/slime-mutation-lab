--!strict

-- Rodada 8 (0.11): Estação de Reroll de Elemento. O slime vira a espécie
-- equivalente (mesma raridade) do novo elemento e MANTÉM estrelas, IV, aura e
-- apelido. Aleatório com moedas (uniforme entre os OUTROS elementos, custo
-- crescente por uso no mesmo slime, zera toda semana) ou escolher o elemento
-- GARANTIDO com Robux (compra direta, não aleatória). Depois: trava de troca 24 h.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent:WaitForChild("Ui")) :: any
local RarityCard = require(script.Parent:WaitForChild("RarityCard")) :: any
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local ElementIcon = require(Shared:WaitForChild("ElementIcon")) :: any

local RerollPanel = {}

local selectedUid: string? = nil

local function eligible(slime: any): boolean
	return slime.rerollDeny == "" or slime.rerollDeny == "not_enough_coins"
end

function RerollPanel.render(body: Instance, state: any, actions: any)
	local info = Ui.card(body, "Regras", 1)
	local enabled: { string } = {}
	for _, rarity in Config.Rarities do
		if Config.Reroll.rarities[rarity.id] == true then
			table.insert(enabled, rarity.displayName)
		end
	end
	Ui.paragraph(
		info,
		`Troca o elemento de slimes {table.concat(enabled, " e ")}: vira a espécie equivalente do novo elemento, `
			.. "mantendo estrelas, IV, aura e apelido. Depois do reroll o slime fica 24 h sem poder ser trocado.",
		12,
		Ui.COLORS.muted
	).LayoutOrder =
		1
	local list = {}
	for _, slime in state.inventory or {} do
		if eligible(slime) then
			table.insert(list, slime)
		end
	end
	if #list == 0 then
		Ui.paragraph(
			info,
			"Você ainda não tem um slime que possa trocar de elemento.",
			13,
			Ui.COLORS.warn
		).LayoutOrder =
			2
		return
	end
	local grid = RarityCard.grid(body, "Grade", 2, 90)
	local selected = nil
	for index, slime in list do
		local uid = tostring(slime.uid)
		if selectedUid == nil then
			selectedUid = uid
		end
		if uid == selectedUid then
			selected = slime
		end
		local card = RarityCard.create(grid, Config, {
			rarityId = tostring(slime.rarityId),
			size = 90,
			title = tostring(slime.label),
			subtitle = `{slime.starsText or ""}`,
			visual = slime.visual,
			order = index,
			onClick = function()
				selectedUid = uid
				actions.refreshPanel()
			end,
		})
		if uid == selectedUid then
			local stroke = card:FindFirstChildOfClass("UIStroke")
			if stroke ~= nil then
				stroke.Color = Color3.new(1, 1, 1)
				stroke.Thickness = 4
			end
		end
	end
	if selected == nil then
		selectedUid = nil
		return
	end
	local card = Ui.card(body, "Escolhido", 3)
	local title = Ui.label(
		card,
		`{selected.label} ({selected.elementName})`,
		15,
		Ui.colorFrom(selected.rarityColor)
	)
	title.Font = Enum.Font.GothamBold
	title.LayoutOrder = 1
	local odds = selected.rerollOdds or {}
	Ui.label(
		card,
		`Reroll aleatório: chance igual entre os {#odds} outros elementos (nunca o atual).`,
		12,
		Ui.COLORS.muted
	).LayoutOrder =
		2
	local grid2 = Ui.frame(card, "Chances")
	grid2.LayoutOrder = 3
	grid2.Size = UDim2.fromScale(1, 0)
	grid2.AutomaticSize = Enum.AutomaticSize.Y
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.new(0.5, -4, 0, 26)
	layout.CellPadding = UDim2.fromOffset(6, 4)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid2
	for index, row in odds do
		local cell = Ui.frame(grid2, `Linha{index}`)
		cell.LayoutOrder = index
		ElementIcon.create(cell, row.elementId, 20, Config, 3).Position = UDim2.fromOffset(0, 3)
		local def = Config.slimesById[row.slimeId]
		local text = Ui.label(
			cell,
			`{if def ~= nil then def.displayName else row.slimeId} {Ui.formatPercent(
				row.probability
			)}`,
			12
		)
		text.Position = UDim2.fromOffset(26, 0)
		text.Size = UDim2.new(1, -26, 1, 0)
	end
	local cost = tonumber(selected.rerollCost) or 0
	local uid = tostring(selected.uid)
	local afford = (tonumber(state.coins) or 0) >= cost
	Ui.button(
		card,
		`🎲 Reroll aleatório · {Ui.formatCoins(cost)} moedas`,
		if afford then "primary" else "disabled",
		UDim2.new(1, 0, 0, 34),
		function()
			if not afford then
				actions.toast("Moedas insuficientes para o reroll.")
				return
			end
			actions.confirm(
				"Reroll aleatório?",
				`Custa {Ui.formatCoins(cost)} moedas. O próximo reroll deste slime nesta semana custa o dobro.`,
				"Rerrolar",
				function()
					actions.reroll(uid)
				end
			)
		end
	).LayoutOrder =
		4
	local product = nil
	for _, row in state.products or {} do
		if row.id == (state.reroll or {}).productKey then
			product = row
		end
	end
	if product ~= nil and ((state.policy or {}).offers or {})[product.id] ~= false then
		local credits = tonumber((state.reroll or {}).credits) or 0
		local label = if credits > 0
			then `Escolher elemento (crédito guardado: {credits})`
			else `Escolher elemento garantido · {tostring(product.robuxLabel)} Robux (compra direta)`
		Ui.label(card, label, 12, Ui.COLORS.premium).LayoutOrder = 5
		local choices = Ui.frame(card, "Escolher")
		choices.LayoutOrder = 6
		choices.Size = UDim2.fromScale(1, 0)
		choices.AutomaticSize = Enum.AutomaticSize.Y
		local layout2 = Instance.new("UIGridLayout")
		layout2.CellSize = UDim2.new(1 / 3, -4, 0, 30)
		layout2.CellPadding = UDim2.fromOffset(6, 4)
		layout2.SortOrder = Enum.SortOrder.LayoutOrder
		layout2.Parent = choices
		for index, row in odds do
			local element = Config.elementsById[row.elementId]
			local elementId = tostring(row.elementId)
			local button = Ui.button(
				choices,
				if element ~= nil then element.displayName else elementId,
				"premium",
				UDim2.fromOffset(100, 30),
				function()
					actions.requestPurchase(
						tostring(product.id),
						{ uid = uid, elementId = elementId }
					)
				end
			)
			button.LayoutOrder = index
			button.TextSize = 12
		end
	end
end

return RerollPanel
