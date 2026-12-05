--!strict

-- Painel Laboratório de Mutação (rodada 5): escolhe 2 pais, mostra timer, custo e
-- chances (mesma fórmula do servidor, shared/Breeding), acompanha o ovo e coleta.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent:WaitForChild("Ui")) :: any

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Breeding = require(Shared:WaitForChild("Breeding")) :: any
local Locale = require(Shared:WaitForChild("Locale")) :: any
local ElementIcon = require(Shared:WaitForChild("ElementIcon")) :: any
local SharedConfig = require(Shared:WaitForChild("Config")) :: any

local MutationPanel = {}

local config: any = nil
local selected: { string } = {}

function MutationPanel.setConfig(shared: any)
	config = shared
end

local function formatLong(seconds: number): string
	local total = math.max(0, math.floor(seconds))
	local hours = math.floor(total / 3600)
	local minutes = math.floor((total % 3600) / 60)
	local rest = total % 60
	if hours > 0 then
		return string.format("%dh%02dm%02ds", hours, minutes, rest)
	end
	return string.format("%d:%02d", minutes, rest)
end

-- Label que conta sozinho até zero enquanto existir.
local function countdown(
	parent: Instance,
	seconds: number,
	prefix: string,
	order: number
): TextLabel
	local label = Ui.label(parent, "", 16, Ui.COLORS.warn)
	label.Font = Enum.Font.GothamBold
	label.LayoutOrder = order
	local endsAt = os.clock() + seconds
	task.spawn(function()
		while label.Parent ~= nil do
			local left = endsAt - os.clock()
			if left <= 0 then
				label.Text = "Ovo pronto! Clique em Coletar."
				label.TextColor3 = Ui.COLORS.accent
				return
			end
			label.Text = prefix .. formatLong(left)
			task.wait(0.5)
		end
	end)
	return label
end

local function findRow(state: any, uid: string): any?
	for _, slime in state.inventory or {} do
		if slime.uid == uid then
			return slime
		end
	end
	return nil
end

local function oddsLines(parent: Instance, rows: { any }, order: number)
	for index, row in rows do
		local text = `{row.displayName}: {Ui.formatPercent(row.probability)}`
		if row.mutant == true then
			text = `MUTANTE {text}`
		end
		local line = Ui.label(
			parent,
			text,
			13,
			if row.mutant == true then Ui.COLORS.premium else Ui.COLORS.ink
		)
		line.LayoutOrder = order + index
	end
end

local function renderBusy(body: Instance, state: any, info: any, actions: any)
	local card = Ui.card(body, "Ovo", 1)
	local names = info.parentNames or { "?", "?" }
	Ui.label(card, `Pais: {names[1]} + {names[2]}`, 15).LayoutOrder = 1
	if info.ready == true then
		local ready = Ui.label(card, "Ovo pronto!", 18, Ui.COLORS.accent)
		ready.Font = Enum.Font.GothamBold
		ready.LayoutOrder = 2
	else
		countdown(card, tonumber(info.secondsLeft) or 0, "Pronto em ", 2)
	end
	Ui.label(card, "Chances do ovo:", 13, Ui.COLORS.muted).LayoutOrder = 3
	oddsLines(card, info.odds or {}, 3)

	local row = Ui.row(card, 20, 34)
	Ui.button(
		row,
		Locale.t("mutation.collect"),
		if info.ready then "primary" else "disabled",
		UDim2.new(0.5, -3, 1, 0),
		function()
			actions.incubator("collect")
		end
	)
	if info.ready ~= true then
		if (tonumber(info.skips) or 0) > 0 then
			Ui.button(
				row,
				Locale.t("mutation.useSkip", { n = info.skips }),
				"premium",
				UDim2.new(0.5, -3, 1, 0),
				function()
					actions.incubator("useSkip")
				end
			)
		else
			Ui.button(
				row,
				Locale.t("mutation.skip"),
				"premium",
				UDim2.new(0.5, -3, 1, 0),
				function()
					actions.buyProduct(tonumber(info.skipProductId) or 0)
				end
			)
		end
		if state.isStudio == true then
			local studio = Ui.row(card, 21, 28)
			Ui.button(
				studio,
				"Simular pulo Robux (Studio)",
				"normal",
				UDim2.fromScale(1, 1),
				function()
					actions.simulate(tostring(info.skipProductKey))
				end
			)
		end
	end
	Ui.paragraph(
		card,
		"Os pais não são consumidos: ficam presos na incubadora até a coleta e depois descansam (recarga).",
		12,
		Ui.COLORS.muted
	).LayoutOrder =
		30
end

local function renderPick(body: Instance, state: any, actions: any)
	-- Remove escolhas que não existem mais.
	for index = #selected, 1, -1 do
		if findRow(state, selected[index]) == nil then
			table.remove(selected, index)
		end
	end
	local plan = Ui.card(body, "Plano", 1)
	local a = if selected[1] ~= nil then findRow(state, selected[1]) else nil
	local b = if selected[2] ~= nil then findRow(state, selected[2]) else nil
	Ui.label(plan, `Pai 1: {if a ~= nil then a.label else "escolha abaixo"}`, 14).LayoutOrder = 1
	Ui.label(plan, `Pai 2: {if b ~= nil then b.label else "escolha abaixo"}`, 14).LayoutOrder = 2
	if a ~= nil and b ~= nil and config ~= nil then
		local defA = config.slimesById[a.slimeId]
		local defB = config.slimesById[b.slimeId]
		local p = Breeding.plan(config, defA, defB)
		local odds = Breeding.odds(config, defA, defB)
		Ui.label(
			plan,
			`Timer {formatLong(p.seconds)} · custo {Ui.formatCoins(p.cost)} moedas`,
			14,
			Ui.COLORS.warn
		).LayoutOrder =
			3
		local rows = {}
		for _, row in odds.species do
			local definition = config.slimesById[row.slimeId]
			table.insert(rows, {
				displayName = definition.displayName,
				probability = row.probability,
				mutant = definition.mutant == true,
			})
		end
		oddsLines(plan, rows, 4)
		local auraTotal = 0
		for _, chance in odds.auras do
			auraTotal += chance
		end
		Ui.label(plan, `Chance de aura: {Ui.formatPercent(auraTotal)}`, 13, Ui.COLORS.muted).LayoutOrder =
			10
		if p.mutantId == nil then
			Ui.paragraph(
				plan,
				"Dica: pais de elementos diferentes podem gerar uma espécie MUTANTE (veja a Slimedex).",
				12,
				Ui.COLORS.muted
			).LayoutOrder =
				11
		end
		local row = Ui.row(plan, 12, 34)
		local canPay = (tonumber(state.coins) or 0) >= p.cost
		Ui.button(
			row,
			Locale.t("mutation.start", { cost = Ui.formatCoins(p.cost) }),
			if canPay then "primary" else "disabled",
			UDim2.fromScale(1, 1),
			function()
				if not canPay then
					actions.toast("Moedas insuficientes para a incubação.")
					return
				end
				actions.incubator("start", selected[1], selected[2])
				table.clear(selected)
			end
		)
	end

	local listCard = Ui.card(body, "Pais", 2)
	Ui.label(listCard, "Escolha 2 slimes (toque de novo para tirar):", 13, Ui.COLORS.muted).LayoutOrder =
		0
	local inventory = table.clone(state.inventory or {})
	table.sort(inventory, function(x, y)
		if x.elementName ~= y.elementName then
			return tostring(x.elementName) < tostring(y.elementName)
		end
		return tostring(x.uid) < tostring(y.uid)
	end)
	for index, slime in inventory do
		local resting = (tonumber(slime.breedCooldownLeft) or 0) > 0
		local chosen = table.find(selected, slime.uid) ~= nil
		local text =
			`{slime.label} {slime.starsText or ""} · {slime.elementName} · {slime.rarityName}`
		if resting then
			text ..= ` · descansando {formatLong(slime.breedCooldownLeft)}`
		end
		local kind = if chosen then "primary" elseif resting then "disabled" else "normal"
		local button = Ui.button(listCard, text, kind, UDim2.new(1, 0, 0, 30), function()
			if resting then
				actions.toast("Esse slime ainda está descansando da última incubação.")
				return
			end
			local at = table.find(selected, slime.uid)
			if at ~= nil then
				table.remove(selected, at)
			elseif #selected < 2 then
				table.insert(selected, slime.uid)
			else
				selected[2] = slime.uid
			end
			actions.refreshPanel()
		end)
		ElementIcon.attach(
			button,
			tostring(slime.elementId),
			slime.secondaryElementId,
			16,
			SharedConfig
		)
		button.LayoutOrder = index
		button.TextSize = 12
		button.TextXAlignment = Enum.TextXAlignment.Left
	end
end

function MutationPanel.render(body: Instance, state: any, actions: any)
	local info = state.incubator or {}
	local intro = Ui.card(body, "Intro", 0)
	Ui.paragraph(
		intro,
		"Coloque 2 slimes na incubadora. Quando o timer acabar, sai um ovo: a espécie de um dos pais, "
			.. "uma espécie MUTANTE (se o par de elementos tiver uma) ou com aura. Raridade maior = timer maior.",
		13,
		Ui.COLORS.muted
	).LayoutOrder =
		1
	local rules = {}
	for _, rule in info.rules or {} do
		table.insert(
			rules,
			`{rule.rarityName} {formatLong(rule.seconds)} ({Ui.formatCoins(rule.cost)})`
		)
	end
	Ui.paragraph(intro, "Timer/custo: " .. table.concat(rules, " · "), 12, Ui.COLORS.muted).LayoutOrder =
		2
	if info.busy == true then
		renderBusy(body, state, info, actions)
	else
		renderPick(body, state, actions)
	end
end

return MutationPanel
