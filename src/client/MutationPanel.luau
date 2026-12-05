--!strict

-- Painel Laboratório de Mutação. Rodada 8 (0.10, decisão final): 2 ou 3 slimes,
-- TODOS CONSUMIDOS com qualquer resultado. Mostra antes de confirmar o custo, o
-- timer e as chances (mesma fórmula do servidor, shared/Breeding); confirmação
-- extra para Épico+, aura ou IV alto; favoritos e cadeados não entram.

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
				label.Text = "Mutação pronta! Clique em Coletar."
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

-- Chances por raridade e por espécie (todas, somando 100%).
local function oddsLines(parent: Instance, odds: any, order: number): number
	local next = order
	for _, rarity in odds.rarities do
		local def = config.raritiesById[rarity.rarityId]
		local line = Ui.label(
			parent,
			`{if def ~= nil then def.displayName else rarity.rarityId}: {Ui.formatPercent(
				rarity.probability
			)}`,
			14,
			Ui.colorFrom(if def ~= nil then def.color else nil)
		)
		line.Font = Enum.Font.GothamBold
		line.LayoutOrder = next
		next += 1
		local names: { string } = {}
		for _, row in odds.species do
			local species = config.slimesById[row.slimeId]
			if species ~= nil and species.rarityId == rarity.rarityId then
				local prefix = if species.mutant == true then "MUTANTE " else ""
				table.insert(
					names,
					`{prefix}{species.displayName} {Ui.formatPercent(row.probability)}`
				)
			end
		end
		Ui.paragraph(parent, table.concat(names, " · "), 12, Ui.COLORS.ink).LayoutOrder = next
		next += 1
	end
	local auraTotal = 0
	for _, chance in odds.auras do
		auraTotal += chance
	end
	Ui.label(parent, `Chance de aura: {Ui.formatPercent(auraTotal)}`, 12, Ui.COLORS.muted).LayoutOrder =
		next
	return next + 1
end

local function renderBusy(body: Instance, state: any, info: any, actions: any)
	local card = Ui.card(body, "Mistura", 1)
	local names = info.parentNames or {}
	Ui.paragraph(card, `Misturados (consumidos): {table.concat(names, " + ")}`, 14).LayoutOrder = 1
	if info.ready == true then
		local ready = Ui.label(card, "Mutação pronta!", 18, Ui.COLORS.accent)
		ready.Font = Enum.Font.GothamBold
		ready.LayoutOrder = 2
	else
		countdown(card, tonumber(info.secondsLeft) or 0, "Pronta em ", 2)
	end
	Ui.paragraph(
		card,
		"O resultado já foi sorteado quando a mistura começou: pular o timer não muda nada.",
		12,
		Ui.COLORS.muted
	).LayoutOrder =
		3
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
					actions.requestPurchase(tostring(info.skipProductKey), nil)
				end
			)
		end
	end
	local _ = state
end

local function inputsOf(rows: { any }): { any }
	local inputs = {}
	for _, row in rows do
		table.insert(inputs, row.breedInput)
	end
	return inputs
end

local function renderPick(body: Instance, state: any, info: any, actions: any)
	for index = #selected, 1, -1 do
		local row = findRow(state, selected[index])
		if row == nil or row.favorite or row.locked then
			table.remove(selected, index)
		end
	end
	local minInputs = tonumber(info.minInputs) or 2
	local maxInputs = tonumber(info.maxInputs) or 3
	local plan = Ui.card(body, "Plano", 1)
	local rows = {}
	for _, uid in selected do
		table.insert(rows, findRow(state, uid))
	end
	local names: { string } = {}
	for _, row in rows do
		table.insert(names, `{row.label} {row.starsText or ""}`)
	end
	Ui.paragraph(
		plan,
		`Escolhidos ({#rows}/{maxInputs}): {if #names > 0
			then table.concat(names, " + ")
			else "toque nos slimes abaixo"}`,
		14
	).LayoutOrder =
		1
	if #rows >= minInputs and config ~= nil then
		local inputs = inputsOf(rows)
		local p = Breeding.planFor(config, inputs)
		local odds = Breeding.oddsFor(config, inputs, info.mods)
		Ui.label(
			plan,
			`Timer {formatLong(p.seconds)} · custo {Ui.formatCoins(p.cost)} moedas`,
			14,
			Ui.COLORS.warn
		).LayoutOrder =
			2
		if #rows < 3 then
			Ui.paragraph(
				plan,
				"Com 2 slimes as chances de Lendário/Mítico ficam em 60% das de 3.",
				12,
				Ui.COLORS.muted
			).LayoutOrder =
				3
		end
		local next = oddsLines(plan, odds, 4)
		local warn = Breeding.needsWarning(config, inputs)
		local lost = Ui.paragraph(
			plan,
			`⚠ OS {#rows} SLIMES ESCOLHIDOS SERÃO PERDIDOS, com qualquer resultado.`,
			14,
			Ui.COLORS.danger
		)
		lost.Font = Enum.Font.GothamBold
		lost.LayoutOrder = next
		local row = Ui.row(plan, next + 1, 34)
		local canPay = (tonumber(state.coins) or 0) >= p.cost
		Ui.button(
			row,
			Locale.t("mutation.start", { cost = Ui.formatCoins(p.cost) }),
			if canPay then "primary" else "disabled",
			UDim2.fromScale(1, 1),
			function()
				if not canPay then
					actions.toast("Moedas insuficientes para a mistura.")
					return
				end
				local uids = table.clone(selected)
				local function send()
					actions.incubator("start", uids, true)
					table.clear(selected)
				end
				actions.confirm(
					`Misturar {#uids} slimes?`,
					`{table.concat(names, " + ")} serão CONSUMIDOS. Custa {Ui.formatCoins(p.cost)} moedas.`,
					"Misturar",
					function()
						if not warn then
							send()
							return
						end
						task.defer(function()
							actions.confirm(
								"Atenção: slimes valiosos!",
								"Há slime Épico ou melhor, com aura ou com IV alto na mistura. Eles também serão perdidos.",
								"Sim, misturar",
								send
							)
						end)
					end
				)
			end
		)
	end

	local listCard = Ui.card(body, "Entrada", 2)
	Ui.label(
		listCard,
		`Escolha de {minInputs} a {maxInputs} slimes (toque de novo para tirar):`,
		13,
		Ui.COLORS.muted
	).LayoutOrder =
		0
	local inventory = table.clone(state.inventory or {})
	table.sort(inventory, function(x, y)
		if (x.rarityOrder or 0) ~= (y.rarityOrder or 0) then
			return (x.rarityOrder or 0) > (y.rarityOrder or 0)
		end
		if x.elementName ~= y.elementName then
			return tostring(x.elementName) < tostring(y.elementName)
		end
		return tostring(x.uid) < tostring(y.uid)
	end)
	for index, slime in inventory do
		local resting = (tonumber(slime.breedCooldownLeft) or 0) > 0
		local protected = slime.favorite == true or slime.locked == true
		local chosen = table.find(selected, slime.uid) ~= nil
		local text = `{slime.label} {slime.starsText or ""} · {slime.rarityName} · IV {math.floor(
			(slime.ivAverage or 0) + 0.5
		)}%`
		if protected then
			text ..= if slime.favorite then " · ★ favorito" else " · 🔒"
		elseif resting then
			text ..= ` · recarga {formatLong(slime.breedCooldownLeft)}`
		end
		local kind = if chosen
			then "primary"
			elseif resting or protected then "disabled"
			else "normal"
		local button = Ui.button(listCard, text, kind, UDim2.new(1, 0, 0, 30), function()
			if protected then
				actions.toast(
					"Favoritos e slimes com cadeado não entram na mutação. Tire a marca no Armazém."
				)
				return
			end
			if resting then
				actions.toast("Esse slime acabou de sair do laboratório (recarga).")
				return
			end
			local at = table.find(selected, slime.uid)
			if at ~= nil then
				table.remove(selected, at)
			elseif #selected < maxInputs then
				table.insert(selected, slime.uid)
			else
				selected[maxInputs] = slime.uid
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
	if config == nil then
		config = SharedConfig
	end
	local info = state.incubator or {}
	local intro = Ui.card(body, "Intro", 0)
	Ui.paragraph(
		intro,
		"Misture 2 ou 3 slimes: todos são consumidos e sai 1 slime novo, de um dos elementos usados (ou um MUTANTE "
			.. "híbrido), nunca de raridade pior que a menor usada. Mais estrelas, raridade e IV = mais chance de "
			.. "Lendário e Mítico (teto de 10% para Mítico).",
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
	Ui.paragraph(
		intro,
		"Timer/custo pela maior raridade: " .. table.concat(rules, " · "),
		12,
		Ui.COLORS.muted
	).LayoutOrder =
		2
	if info.busy == true then
		renderBusy(body, state, info, actions)
	else
		renderPick(body, state, info, actions)
	end
end

return MutationPanel
