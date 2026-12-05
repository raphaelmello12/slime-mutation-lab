--!strict

-- Painel Ovos. Toda chance mostrada vem do servidor, já com a sorte atual.

local Ui = require(script.Parent:WaitForChild("Ui")) :: any

local EggPanel = {}

local function oddsBlock(card: Instance, egg: any, startOrder: number): number
	local order = startOrder
	if type(egg.odds) ~= "table" then
		return order
	end
	for _, rarity in egg.odds do
		order += 1
		local names: { string } = {}
		if type(rarity.slimes) == "table" then
			for _, slime in rarity.slimes do
				local chance = Ui.formatPercent(tonumber(slime.probability) or 0)
				table.insert(names, `{tostring(slime.displayName)} {chance}`)
			end
		end
		local chance = Ui.formatPercent(tonumber(rarity.probability) or 0)
		local line = Ui.paragraph(
			card,
			`{tostring(rarity.rarityName)} {chance}: {table.concat(names, ", ")}`,
			13,
			Ui.colorFrom(rarity.rarityColor)
		)
		line.LayoutOrder = order
	end
	return order
end

local function eggCard(body: Instance, egg: any, order: number, state: any, actions: any)
	local card = Ui.card(body, tostring(egg.id), order)
	local title = Ui.label(card, tostring(egg.displayName), 17)
	title.Font = Enum.Font.GothamBold
	title.LayoutOrder = 1

	if egg.unlocked ~= true then
		local text = `Bloqueado. Desbloqueie a {tostring(egg.zoneName)} para chocar.`
		Ui.label(card, text, 13, Ui.COLORS.muted).LayoutOrder = 2
		return
	end

	local tokens = tonumber(egg.tokens) or 0
	local cost = tonumber(egg.cost) or 0
	local costLine = `{Ui.formatCoins(cost)} moedas · {tostring(egg.zoneName)}`
	if tokens > 0 then
		costLine ..= ` · {tokens} grátis (ganhos em luta)`
	end
	Ui.label(card, costLine, 14, Ui.COLORS.warn).LayoutOrder = 2

	local luck = tonumber(state.luck) or 1
	local header = `Chances por choca (sorte x{Ui.formatRate(luck)}):`
	Ui.label(card, header, 13, Ui.COLORS.muted).LayoutOrder = 3
	local order2 = oddsBlock(card, egg, 3)

	local row = Ui.row(card, order2 + 1, 36)
	local text: string
	local kind = "primary"
	if tokens > 0 then
		text = "Chocar (grátis)"
	elseif (tonumber(state.coins) or 0) >= cost then
		text = `Chocar por {Ui.formatCoins(cost)}`
	else
		text = "Moedas insuficientes"
		kind = "disabled"
	end
	local eggId = tostring(egg.id)
	Ui.button(row, text, kind, UDim2.fromScale(0.5, 1), function()
		if kind ~= "disabled" then
			actions.hatch(eggId)
		end
	end)
end

-- Primeiro ovo (tutorial): o jogador escolhe o elemento; nasce um Comum dele.
local function tutorialChoices(body: Instance, tutorial: any, actions: any)
	local card = Ui.card(body, "PrimeiroOvo", 0)
	local title = Ui.label(card, "Seu primeiro ovo", 18, Ui.COLORS.accent)
	title.Font = Enum.Font.GothamBold
	title.LayoutOrder = 1
	Ui.paragraph(
		card,
		"Escolha o elemento. O primeiro slime é 100% Comum desse elemento "
			.. "(sem mutação, sem aura, sem sorte). Ele vai te acompanhar e lutar com você.",
		13,
		Ui.COLORS.muted
	).LayoutOrder =
		2
	local grid = Ui.frame(card, "Elementos")
	grid.LayoutOrder = 3
	grid.Size = UDim2.fromScale(1, 0)
	grid.AutomaticSize = Enum.AutomaticSize.Y
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.new(0.5, -6, 0, 46)
	layout.CellPadding = UDim2.fromOffset(6, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid
	for index, choice in tutorial.choices or {} do
		local elementId = tostring(choice.elementId)
		local button = Ui.button(
			grid,
			`{tostring(choice.elementName)}`,
			"normal",
			UDim2.fromOffset(100, 46),
			function()
				actions.tutorialHatch(elementId)
			end
		)
		button.LayoutOrder = index
		button.TextSize = 17
		button.BackgroundColor3 = Ui.colorFrom(choice.elementColor):Lerp(Color3.new(0, 0, 0), 0.35)
	end
end

function EggPanel.render(body: Instance, state: any, actions: any)
	if type(state.tutorial) == "table" and state.tutorial.done ~= true then
		tutorialChoices(body, state.tutorial, actions)
		return
	end
	local info = Ui.card(body, "Regras", 0)
	local pityTexts: { string } = {}
	if type(state.hatchPity) == "table" then
		for _, pity in state.hatchPity do
			table.insert(
				pityTexts,
				`{tostring(pity.rarityName)} ou melhor em até {tostring(pity.left)} chocas`
			)
		end
	end
	if #pityTexts > 0 then
		local text = "Garantia (pity): " .. table.concat(pityTexts, "; ") .. "."
		Ui.paragraph(info, text, 13, Ui.COLORS.accent).LayoutOrder = 1
	end
	local mutationTexts: { string } = {}
	if type(state.mutationOdds) == "table" then
		for _, mutation in state.mutationOdds do
			local chance = Ui.formatPercent(tonumber(mutation.probability) or 0)
			local multiplier = Ui.formatRate(tonumber(mutation.multiplier) or 1)
			local name = tostring(mutation.displayName)
			table.insert(mutationTexts, `{name} {chance} (renda x{multiplier})`)
		end
	end
	if #mutationTexts > 0 then
		local text = "Mutação em cada choca: " .. table.concat(mutationTexts, ", ") .. "."
		Ui.paragraph(info, text, 13, Ui.COLORS.muted).LayoutOrder = 2
	end
	Ui.paragraph(
		info,
		"Ovos custam moedas do jogo. O slime chocado nasce num frasco do laboratório.",
		12,
		Ui.COLORS.muted
	).LayoutOrder =
		3

	if type(state.eggs) == "table" then
		for index, egg in state.eggs do
			if type(egg) == "table" then
				eggCard(body, egg, index, state, actions)
			end
		end
	end
end

return EggPanel
