--!strict

-- Painel Ovos. Toda chance mostrada vem do servidor, já com a sorte atual.
-- Rodada 8: inventário de ovos por tier (Básico, Bioma, Chefe, Premium) em
-- cartões, contador de pity, abrir 1/3/8, auto-abrir, tela "Chances" (por slime,
-- somando 100%) e a loja do Ovo Premium (some onde o aleatório pago é restrito).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent:WaitForChild("Ui")) :: any
local RarityCard = require(script.Parent:WaitForChild("RarityCard")) :: any
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any

local EggPanel = {}

-- Cor do cartão de cada tier (raridade do estilo genérico).
local TIER_RARITY = { basico = "Comum", bioma = "Raro", chefe = "Epico", premium = "Lendario" }

local selectedKey: string? = nil
local oddsKey: string? = nil
local autoOpen = false

function EggPanel.isAuto(): boolean
	return autoOpen
end

function EggPanel.stopAuto()
	autoOpen = false
end

-- Próximo pedido do auto-abrir (chave e quantidade) ou nil se acabou.
function EggPanel.nextAuto(state: any): (string?, number)
	if not autoOpen or selectedKey == nil or type(state.eggTiers) ~= "table" then
		return nil, 0
	end
	for _, row in state.eggTiers.rows or {} do
		if row.key == selectedKey and (tonumber(row.amount) or 0) > 0 then
			local amount = tonumber(row.amount) or 0
			local count = if amount >= 8 then 8 elseif amount >= 3 then 3 else 1
			return row.key, count
		end
	end
	autoOpen = false
	return nil, 0
end

local function rarityName(rarityId: string): string
	local rarity = Config.raritiesById[rarityId]
	return if rarity ~= nil then rarity.displayName else rarityId
end

local function rarityColor(rarityId: string): Color3
	local rarity = Config.raritiesById[rarityId]
	return Ui.colorFrom(if rarity ~= nil then rarity.color else nil)
end

-- Tela "Chances": todas as chances por slime (somam 100%), por raridade, aura e pity.
local function oddsView(body: Instance, odds: any, tiers: any, actions: any)
	local card = Ui.card(body, "Chances", 1)
	local title = Ui.label(card, "Chances (por abertura)", 17, Ui.COLORS.accent)
	title.Font = Enum.Font.GothamBold
	title.LayoutOrder = 1
	Ui.button(card, "Voltar", "normal", UDim2.fromOffset(90, 28), function()
		oddsKey = nil
		actions.refreshPanel()
	end).LayoutOrder =
		2
	local luck = tonumber(odds.luck) or 1
	local head = `Sorte atual x{Ui.formatRate(luck)} (já aplicada). Soma: {Ui.formatPercent(
		tonumber(odds.total) or 0
	)}.`
	Ui.paragraph(card, head, 12, Ui.COLORS.muted).LayoutOrder = 3
	local order = 4
	for _, rarity in odds.rarities or {} do
		local line = Ui.paragraph(
			card,
			`{rarityName(rarity.rarityId)}: {Ui.formatPercent(tonumber(rarity.probability) or 0)}`,
			14,
			rarityColor(rarity.rarityId)
		)
		line.Font = Enum.Font.GothamBold
		line.LayoutOrder = order
		order += 1
		local names: { string } = {}
		for _, slime in odds.slimes or {} do
			if slime.rarityId == rarity.rarityId then
				table.insert(
					names,
					`{slime.displayName} {Ui.formatPercent(tonumber(slime.probability) or 0)}`
				)
			end
		end
		Ui.paragraph(card, table.concat(names, " · "), 12, Ui.COLORS.ink).LayoutOrder = order
		order += 1
	end
	local auras: { string } = {}
	for _, aura in odds.auras or {} do
		local def = Config.aurasById[aura.auraId]
		table.insert(
			auras,
			`{if def ~= nil then def.displayName else aura.auraId} {Ui.formatPercent(
				tonumber(aura.probability) or 0
			)}`
		)
	end
	if #auras > 0 then
		Ui.paragraph(
			card,
			"Aura (sorteio à parte): " .. table.concat(auras, " · "),
			12,
			Ui.COLORS.muted
		).LayoutOrder =
			order
		order += 1
	end
	if odds.pity == true then
		local parts: { string } = {}
		for _, row in tiers.pity or {} do
			table.insert(
				parts,
				`{rarityName(row.rarityId)}+ garantido em {row.at} (faltam {row.left})`
			)
		end
		Ui.paragraph(
			card,
			"Pity (contador compartilhado Ovo de Chefe + Ovo Premium): "
				.. table.concat(parts, "; ")
				.. ".",
			12,
			Ui.COLORS.accent
		).LayoutOrder =
			order
		order += 1
	end
	if (tonumber(odds.ivFloor) or 0) > 0 then
		Ui.paragraph(card, `Piso de IV um pouco maior (+{odds.ivFloor}).`, 12, Ui.COLORS.muted).LayoutOrder =
			order
	end
end

-- Rodada 10: a Loja (aba Ovos) abre a tela "Chances" do Ovo Premium.
function EggPanel.showOdds(key: string)
	oddsKey = key
end

local function premiumShop(body: Instance, state: any, actions: any, order: number)
	local policy = state.policy or {}
	local card = Ui.card(body, "OvoPremium", order)
	local title = Ui.label(card, "Ovo Premium (Robux)", 16, Ui.COLORS.premium)
	title.Font = Enum.Font.GothamBold
	title.LayoutOrder = 1
	if policy.paidRandomRestricted == true then
		Ui.paragraph(
			card,
			"Na sua região, itens aleatórios pagos não são vendidos. Os ovos grátis (Básico, Bioma e Chefe) "
				.. "têm os mesmos slimes, e a Loja oferece compra direta de um slime à escolha.",
			12,
			Ui.COLORS.muted
		).LayoutOrder =
			2
		return
	end
	Ui.paragraph(
		card,
		"Mesmos slimes e chances do Ovo de Chefe (grátis, 1 por chefe por dia), com pity e piso de IV um pouco maior. "
			.. "Nada exclusivo: só economiza tempo.",
		12,
		Ui.COLORS.muted
	).LayoutOrder =
		2
	local row = Ui.row(card, 3, 34)
	Ui.button(row, "Chances", "normal", UDim2.new(0.25, -4, 1, 0), function()
		oddsKey = (state.eggTiers or {}).premiumKey or "premium"
		actions.refreshPanel()
	end)
	for _, product in state.products or {} do
		if product.category == "ovos" and (policy.offers or {})[product.id] ~= false then
			local id = tostring(product.id)
			Ui.button(
				row,
				`{product.displayName} · {tostring(product.robuxLabel)} Robux`,
				"premium",
				UDim2.new(0.25, -4, 1, 0),
				function()
					actions.requestPurchase(id, nil)
				end
			).TextSize =
				11
		end
	end
end

local function tierSection(body: Instance, state: any, actions: any)
	local tiers = state.eggTiers
	if type(tiers) ~= "table" then
		return
	end
	if oddsKey ~= nil then
		local odds = (tiers.odds or {})[oddsKey]
		if odds ~= nil then
			oddsView(body, odds, tiers, actions)
			return
		end
		oddsKey = nil
	end
	local head = Ui.card(body, "OvosGuardados", -10)
	local title =
		Ui.label(head, `Seus ovos · espaço {tiers.used}/{tiers.max}`, 16, Ui.COLORS.accent)
	title.Font = Enum.Font.GothamBold
	title.LayoutOrder = 1
	local pityParts: { string } = {}
	for _, row in tiers.pity or {} do
		table.insert(pityParts, `{rarityName(row.rarityId)}+ em {row.left}`)
	end
	if #pityParts > 0 then
		Ui.paragraph(
			head,
			"Pity (Chefe + Premium): " .. table.concat(pityParts, " · "),
			12,
			Ui.COLORS.warn
		).LayoutOrder =
			2
	end
	local rows = tiers.rows or {}
	if #rows == 0 then
		Ui.paragraph(
			head,
			"Nenhum ovo guardado. Selvagens derrotados às vezes deixam Ovo Básico ou de Bioma; cada chefe dá 1 Ovo de Chefe por dia.",
			12,
			Ui.COLORS.muted
		).LayoutOrder =
			3
	end
	local grid = RarityCard.grid(head, "Grade", 4, 92)
	local selected = nil
	for index, row in rows do
		if selectedKey == nil then
			selectedKey = row.key
		end
		if row.key == selectedKey then
			selected = row
		end
		local key = tostring(row.key)
		local card = RarityCard.create(grid, Config, {
			rarityId = TIER_RARITY[row.tierId] or "Comum",
			size = 92,
			title = tostring(row.displayName),
			count = tonumber(row.amount) or 0,
			icon = "🥚",
			order = index,
			onClick = function()
				selectedKey = key
				actions.refreshPanel()
			end,
		})
		if row.key == selectedKey then
			local stroke = card:FindFirstChildOfClass("UIStroke")
			if stroke ~= nil then
				stroke.Color = Color3.new(1, 1, 1)
				stroke.Thickness = 3
			end
		end
	end
	if selected == nil and #rows > 0 then
		selectedKey = rows[1].key
		selected = rows[1]
	end
	if selected ~= nil then
		local amount = tonumber(selected.amount) or 0
		local label =
			Ui.label(head, `{selected.displayName}: {amount} guardado(s)`, 14, Ui.COLORS.ink)
		label.Font = Enum.Font.GothamBold
		label.LayoutOrder = 5
		local buttons = Ui.row(head, 6, 34)
		local key = tostring(selected.key)
		for _, count in tiers.counts or { 1, 3, 8 } do
			local enabled = amount >= count
			Ui.button(
				buttons,
				`Abrir x{count}`,
				if enabled then "primary" else "disabled",
				UDim2.new(0.2, -4, 1, 0),
				function()
					if enabled then
						actions.openEggs(key, count)
					end
				end
			)
		end
		Ui.button(
			buttons,
			if autoOpen then "Auto: ON" else "Auto",
			if autoOpen then "premium" else "normal",
			UDim2.new(0.2, -4, 1, 0),
			function()
				autoOpen = not autoOpen
				if autoOpen then
					actions.openEggs(key, if amount >= 8 then 8 elseif amount >= 3 then 3 else 1)
				end
				actions.refreshPanel()
			end
		)
		Ui.button(buttons, "Chances", "normal", UDim2.new(0.2, -4, 1, 0), function()
			oddsKey = key
			actions.refreshPanel()
		end)
	end
	local options = Ui.row(head, 7, 30)
	local skip = state.alwaysSkipHatch == true
	Ui.button(
		options,
		if skip then "Sempre pular: ON" else "Sempre pular: OFF",
		"normal",
		UDim2.new(0.5, -3, 1, 0),
		function()
			local settings = table.clone(state.settings or {})
			settings.skipHatch = not skip
			state.settings = settings
			state.alwaysSkipHatch = not skip
			actions.rewards("settings", settings)
			actions.refreshPanel()
		end
	).TextSize =
		12
	local cost = tonumber(tiers.expandCost) or 0
	Ui.button(
		options,
		if cost > 0 then `+10 espaços ({Ui.formatCoins(cost)})` else "Espaço no máximo",
		if cost > 0 and (tonumber(state.coins) or 0) >= cost then "normal" else "disabled",
		UDim2.new(0.5, -3, 1, 0),
		function()
			if cost > 0 then
				actions.eggAction("expand")
			end
		end
	).TextSize =
		12
	-- Ovo de Chefe do dia.
	local bosses: { string } = {}
	for _, boss in tiers.bosses or {} do
		table.insert(
			bosses,
			`{boss.displayName} {if boss.ready then "✅ disponível" else "✔ pego hoje"}`
		)
	end
	if #bosses > 0 then
		Ui.paragraph(
			head,
			`Ovo de Chefe de hoje (reset em {Ui.formatDuration(tonumber(tiers.nextResetIn) or 0)}): `
				.. table.concat(bosses, " · "),
			12,
			Ui.COLORS.muted
		).LayoutOrder =
			8
	end
	premiumShop(body, state, actions, -9)
end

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

	-- Rodada 17: "Garantido em N" deste ovo.
	local pityTexts: { string } = {}
	if type(egg.pity) == "table" then
		for _, pity in egg.pity do
			table.insert(pityTexts, `{tostring(pity.rarityName)}+ em {tostring(pity.left)}`)
		end
	end
	if #pityTexts > 0 then
		order2 += 1
		Ui.label(card, "Garantido: " .. table.concat(pityTexts, " · "), 13, Ui.COLORS.accent).LayoutOrder =
			order2
	end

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
	tierSection(body, state, actions)
	if oddsKey ~= nil then
		return
	end
	local shopTitle = Ui.label(body, "Ovos da loja (moedas)", 16, Ui.COLORS.accent)
	shopTitle.Font = Enum.Font.GothamBold
	shopTitle.LayoutOrder = -1
	local info = Ui.card(body, "Regras", 0)
	Ui.paragraph(
		info,
		"Garantia (pity): cada ovo tem o seu contador. Só as chocas DESTE ovo contam.",
		13,
		Ui.COLORS.accent
	).LayoutOrder =
		1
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
