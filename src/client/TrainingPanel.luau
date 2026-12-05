--!strict

-- Rodada 6: Estação de Treino (painel "treino"). Escolha um slime e treine 1
-- atributo por vez. Moedas: +3, custo crescente, recarga e limite diário.
-- Treino Turbo (Robux): +10 na hora. Os dois só até 90%; acima disso, só
-- captura ou herança na Incubadora de Mutação.

local Ui = require(script.Parent:WaitForChild("Ui")) :: any
local PotentialView = require(script.Parent:WaitForChild("PotentialView")) :: any
local Locale = require(
	game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Locale")
) :: any

local TrainingPanel = {}

local selected: string? = nil

function TrainingPanel.select(uid: string)
	selected = uid
end

local function findSlime(state: any, uid: string?): any?
	if uid == nil then
		return nil
	end
	for _, slime in state.inventory or {} do
		if slime.uid == uid then
			return slime
		end
	end
	return nil
end

local function sorted(inventory: { any }): { any }
	local copy = table.clone(inventory)
	table.sort(copy, function(a, b)
		if (a.fighting == true) ~= (b.fighting == true) then
			return a.fighting == true
		end
		local ap = tonumber(a.power) or 0
		local bp = tonumber(b.power) or 0
		if ap ~= bp then
			return ap > bp
		end
		return tostring(a.uid) < tostring(b.uid)
	end)
	return copy
end

function TrainingPanel.render(body: Instance, state: any, actions: any)
	local training = state.training or {}
	local cap = tonumber(training.cap) or 90

	local info = Ui.card(body, "Regras", 0)
	Ui.paragraph(
		info,
		Locale.t("training.rules", {
			gain = training.coinGain or 3,
			turbo = training.robuxGain or 10,
			cap = cap,
			bonus = math.floor((tonumber(training.bonusAtMax) or 0.2) * 100),
		}),
		12,
		Ui.COLORS.muted
	).LayoutOrder =
		1
	local status = Locale.t("training.status", {
		left = training.sessionsLeft or 0,
		total = training.dailySessions or 0,
		credits = training.credits or 0,
	})
	local cooldown = tonumber(training.cooldownLeft) or 0
	if cooldown > 0 then
		status ..= " · " .. Locale.t("training.cooldown", { time = Ui.formatDuration(cooldown) })
	end
	local statusLabel = Ui.paragraph(info, status, 13, Ui.COLORS.warn)
	statusLabel.Font = Enum.Font.GothamBold
	statusLabel.LayoutOrder = 2

	local inventory = sorted(state.inventory or {})
	if #inventory == 0 then
		Ui.paragraph(body, Locale.t("training.empty"), 13, Ui.COLORS.muted).LayoutOrder = 1
		return
	end
	local slime = findSlime(state, selected) or inventory[1]
	selected = slime.uid

	-- Seletor: fileiras de botões com nome + nota.
	local picker = Ui.card(body, "Escolha", 1)
	Ui.label(picker, Locale.t("training.pick"), 13, Ui.COLORS.accent).LayoutOrder = 0
	local grid = Ui.frame(picker, "Grade")
	grid.LayoutOrder = 1
	grid.Size = UDim2.fromScale(1, 0)
	grid.AutomaticSize = Enum.AutomaticSize.Y
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.new(0.5, -4, 0, 34)
	layout.CellPadding = UDim2.fromOffset(6, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid
	for index, entry in inventory do
		local uid = entry.uid
		local button = Ui.button(
			grid,
			`{entry.grade or "?"} · {entry.label or entry.displayName} {entry.starsText or ""}`,
			if uid == selected then "primary" else "normal",
			UDim2.fromScale(1, 1),
			function()
				selected = uid
				actions.refreshPanel()
			end
		)
		button.LayoutOrder = index
		button.TextSize = 12
		button.TextTruncate = Enum.TextTruncate.AtEnd
	end

	local name = Ui.label(
		body,
		`{slime.label or slime.displayName} · {slime.rarityName}`,
		16,
		Ui.colorFrom(slime.rarityColor)
	)
	name.Font = Enum.Font.GothamBold
	name.LayoutOrder = 2
	PotentialView.block(body, slime.potential, 3)

	-- Um cartão por atributo: Treinar (moedas) e Turbo (Robux / crédito).
	local potential = slime.potential or {}
	for index, row in potential.stats or {} do
		local card = Ui.card(body, `Treino_{row.id}`, 10 + index)
		local iv = tonumber(row.iv) or 0
		Ui.label(card, `{row.name}: {iv}%`, 13, PotentialView.ivColor(iv)).LayoutOrder = 0
		local line = Ui.row(card, 1, 40)
		local half = UDim2.new(0.5, -3, 1, 0)
		if iv >= cap then
			Ui.paragraph(card, Locale.t("training.capped", { cap = cap }), 12, Ui.COLORS.muted).LayoutOrder =
				2
			line:Destroy()
		else
			local cost = tonumber(row.trainCost) or 0
			local canCoins = (tonumber(training.sessionsLeft) or 0) > 0
				and cooldown <= 0
				and (tonumber(state.coins) or 0) >= cost
			Ui.button(
				line,
				Locale.t(
					"training.coins",
					{ gain = training.coinGain or 3, cost = Ui.formatCoins(cost) }
				),
				if canCoins then "primary" else "disabled",
				half,
				function()
					actions.train("coins", slime.uid, row.id)
				end
			)
			local credits = tonumber(training.credits) or 0
			local turboText = if credits > 0
				then Locale.t(
					"training.turboCredit",
					{ gain = training.robuxGain or 10, n = credits }
				)
				else Locale.t(
					"training.turbo",
					{ gain = training.robuxGain or 10, robux = training.turboRobux or 0 }
				)
			Ui.button(line, turboText, "premium", half, function()
				actions.trainTurbo(slime.uid, row.id, credits)
			end)
		end
	end
end

return TrainingPanel
