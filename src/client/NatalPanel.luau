--!strict

-- Rodada 7: painel do evento de Natal (botão só aparece com o evento ativo).
-- Mostra Flocos, Calendário do Advento, Loja de Natal, missões do evento e o
-- Passe de Natal opcional. O servidor confere tudo (remote "EventAction").

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent:WaitForChild("Ui")) :: any
local Locale = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Locale")) :: any

local NatalPanel = {}

local KIND_ICON = { cosmetic = "🎀", egg = "🥚", decor = "🏠" }

local function header(body: Instance, view: any, state: any)
	local currency = view.currency or {}
	local icon = currency.icon or "❄"
	local name = currency.displayName or "Flocos"
	local left = math.max(0, (tonumber(view.endsAt) or 0) - os.time())
	local card = Ui.card(body, "Resumo", 0)
	local title = Ui.label(
		card,
		`{icon} {Ui.formatCoins(tonumber(view.flocos) or 0)} {name}`,
		20,
		Ui.COLORS.accent
	)
	title.Font = Enum.Font.GothamBold
	Ui.paragraph(
		card,
		Locale.t("natal.summary", {
			earned = tostring(view.earnedToday or 0),
			cap = tostring(view.dailyCap or 0),
			left = Ui.formatDuration(left),
		}),
		12,
		Ui.COLORS.muted
	)
	if ReplicatedStorage:GetAttribute("EventoId") == "nevasca" then
		Ui.paragraph(card, Locale.t("natal.nevasca"), 13, Ui.COLORS.warn)
	end
	if state.seasonal ~= nil then
		Ui.paragraph(card, Locale.t("natal.howto"), 12, Ui.COLORS.muted)
	end
end

local function advent(body: Instance, view: any, actions: any)
	local card = Ui.card(body, "Calendario", 1)
	Ui.label(card, Locale.t("natal.advent"), 16, Ui.COLORS.ink).Font = Enum.Font.GothamBold
	local perRow = 4
	local line: Frame? = nil
	for index, day in view.advent or {} do
		if (index - 1) % perRow == 0 then
			line = Ui.row(card, index, 44)
		end
		local text: string
		local kind = "disabled"
		if day.claimed then
			text = `{day.date}/12 ✓`
		elseif day.late then
			text = `{day.date}/12 · {day.cost}❄`
			kind = "normal"
		elseif day.available then
			text = `{day.date}/12 🎁`
			kind = "primary"
		else
			text = `{day.date}/12 🔒`
		end
		if day.special and not day.claimed then
			text ..= " ⭐"
			if kind == "primary" then
				kind = "premium"
			end
		end
		local button = Ui.button(
			line :: Frame,
			text,
			kind :: any,
			UDim2.new(0.25, -5, 1, 0),
			function()
				if day.available then
					actions.eventAction({ action = "advent", day = day.day })
				elseif not day.claimed then
					actions.toast(Locale.t("natal.adventLocked"))
				end
			end
		)
		button.TextSize = 13
	end
	Ui.paragraph(card, Locale.t("natal.adventHint"), 11, Ui.COLORS.muted).LayoutOrder = 99
end

local function shop(body: Instance, view: any, actions: any)
	local card = Ui.card(body, "Loja", 2)
	Ui.label(card, Locale.t("natal.shop"), 16, Ui.COLORS.ink).Font = Enum.Font.GothamBold
	for index, item in view.shop or {} do
		local line = Ui.row(card, index, 32)
		local label = Ui.label(
			line,
			`{KIND_ICON[item.kind] or "•"} {item.name} · {item.cost}❄`,
			14,
			if item.owned then Ui.COLORS.muted else Ui.COLORS.ink
		)
		label.Size = UDim2.new(1, -112, 1, 0)
		local text = if item.owned then Locale.t("natal.owned") else Locale.t("natal.buy")
		local kind = if item.owned then "disabled" elseif item.canBuy then "primary" else "disabled"
		Ui.button(line, text, kind, UDim2.fromOffset(104, 30), function()
			if not item.owned then
				actions.eventAction({ action = "buy", id = item.id })
			end
		end)
	end
end

local function missions(body: Instance, view: any, actions: any)
	local card = Ui.card(body, "Missoes", 3)
	Ui.label(card, Locale.t("natal.missions"), 16, Ui.COLORS.ink).Font = Enum.Font.GothamBold
	for index, mission in view.missions or {} do
		local line = Ui.row(card, index, 34)
		local done = (tonumber(mission.progress) or 0) >= (tonumber(mission.target) or 1)
		local label = Ui.label(
			line,
			`{mission.text} ({mission.progress}/{mission.target}) · +{mission.flocos}❄`,
			13,
			if mission.claimed then Ui.COLORS.muted else Ui.COLORS.ink
		)
		label.Size = UDim2.new(1, -112, 1, 0)
		local text = if mission.claimed then "✓" else Locale.t("natal.claim")
		local kind = if mission.claimed then "disabled" elseif done then "primary" else "disabled"
		Ui.button(line, text, kind, UDim2.fromOffset(104, 30), function()
			if done and not mission.claimed then
				actions.eventAction({ action = "mission", id = mission.id })
			end
		end)
	end
end

local function pass(body: Instance, view: any, state: any, actions: any)
	local row: any = nil
	for _, candidate in state.passes or {} do
		if candidate.id == view.passId then
			row = candidate
		end
	end
	if row == nil then
		return
	end
	local card = Ui.card(body, "Passe", 4)
	Ui.label(card, `🎄 {row.displayName}`, 16, Ui.COLORS.ink).Font = Enum.Font.GothamBold
	Ui.paragraph(card, row.description, 12, Ui.COLORS.muted)
	Ui.paragraph(card, Locale.t("natal.passFair"), 11, Ui.COLORS.muted)
	if view.ownsPass then
		Ui.label(card, Locale.t("natal.passOwned"), 14, Ui.COLORS.accent)
	else
		local line = Ui.row(card, 10, 34)
		Ui.button(line, `{row.robuxLabel} Robux`, "premium", UDim2.fromOffset(140, 32), function()
			actions.buyPass(row.id, tonumber(row.gamePassId) or 0)
		end)
	end
end

function NatalPanel.render(body: Instance, state: any, actions: any)
	local view = state.seasonal
	if type(view) ~= "table" then
		Ui.paragraph(body, Locale.t("natal.off"), 14, Ui.COLORS.muted)
		return
	end
	header(body, view, state)
	advent(body, view, actions)
	shop(body, view, actions)
	missions(body, view, actions)
	pass(body, view, state, actions)
end

return NatalPanel
