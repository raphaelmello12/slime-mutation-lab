--!strict

-- Rodada 6: Missões diárias e semanais (com reroll), bônus de login de 7 dias,
-- códigos promocionais e bônus do grupo. Reset 00:00 UTC (semana: segunda).

local Ui = require(script.Parent:WaitForChild("Ui")) :: any
local Locale = require(
	game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Locale")
) :: any

local MissionsPanel = {}

-- Rodada 9 (auditoria B13): o painel é redesenhado a cada estado novo; o texto do
-- código (e o foco) sobrevivem ao redesenho.
local codeText = ""
local codeFocused = false
local codeLostAt = 0

local function group(body: Instance, state: any, actions: any, key: string, order: number)
	local data = (state.missions or {})[key]
	if type(data) ~= "table" then
		return
	end
	local card = Ui.card(body, key, order)
	local title = Ui.label(
		card,
		Locale.t(if key == "daily" then "missions.daily" else "missions.weekly", {
			time = Ui.formatDuration(tonumber(data.secondsLeft) or 0),
		}),
		15,
		Ui.COLORS.accent
	)
	title.Font = Enum.Font.GothamBold
	title.LayoutOrder = 0
	for index, mission in data.list or {} do
		local box = Ui.card(card, mission.id, index)
		box.BackgroundColor3 = Ui.COLORS.header
		local text = Ui.paragraph(
			box,
			`{mission.text} ({mission.progress}/{mission.goal})`,
			13,
			if mission.done then Ui.COLORS.ink else Ui.COLORS.muted
		)
		text.Font = Enum.Font.GothamBold
		text.LayoutOrder = 0
		Ui.paragraph(
			box,
			Locale.t("missions.reward", { reward = mission.rewardText }),
			12,
			Ui.COLORS.warn
		).LayoutOrder =
			1
		local track = Ui.frame(box, "Barra", Ui.COLORS.panelAlt)
		track.LayoutOrder = 2
		track.Size = UDim2.new(1, 0, 0, 8)
		Ui.corner(track, 4)
		local fill = Ui.frame(track, "Valor", Ui.COLORS.accent)
		fill.Size = UDim2.fromScale(
			math.clamp(
				(tonumber(mission.progress) or 0) / math.max(1, tonumber(mission.goal) or 1),
				0,
				1
			),
			1
		)
		Ui.corner(fill, 4)
		local row = Ui.row(box, 3, 36)
		local half = UDim2.new(0.5, -3, 1, 0)
		if mission.claimed then
			Ui.button(
				row,
				Locale.t("missions.claimed"),
				"disabled",
				UDim2.fromScale(1, 1),
				function() end
			)
		elseif mission.done then
			Ui.button(row, Locale.t("missions.claim"), "primary", UDim2.fromScale(1, 1), function()
				actions.rewards("claimMission", key, mission.id)
			end)
		else
			local cost = tonumber(data.rerollCost) or 0
			Ui.button(
				row,
				if cost > 0
					then Locale.t("missions.reroll", { cost = Ui.formatCoins(cost) })
					else Locale.t("missions.rerollFree"),
				"normal",
				half,
				function()
					actions.rewards("reroll", key, mission.id)
				end
			)
		end
	end
end

function MissionsPanel.render(body: Instance, state: any, actions: any)
	local missions = state.missions or {}
	-- Login de 7 dias.
	local login = missions.login or {}
	local loginCard = Ui.card(body, "Login", 0)
	local title = Ui.label(
		loginCard,
		Locale.t("login.title", { day = login.streak or 0 }),
		15,
		Ui.COLORS.accent
	)
	title.Font = Enum.Font.GothamBold
	title.LayoutOrder = 0
	local strip = Ui.frame(loginCard, "Dias")
	strip.LayoutOrder = 1
	strip.Size = UDim2.fromScale(1, 0)
	strip.AutomaticSize = Enum.AutomaticSize.Y
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(1 / 4, -5, 0, 64)
	grid.CellPadding = UDim2.fromOffset(6, 6)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = strip
	local streak = tonumber(login.streak) or 0
	for _, day in login.days or {} do
		local reached = day.day <= streak
		local cell = Ui.frame(
			strip,
			`Dia{day.day}`,
			if reached then Ui.COLORS.accentDark else Ui.COLORS.header
		)
		cell.LayoutOrder = day.day
		Ui.corner(cell, 6)
		Ui.padding(cell, 4)
		local label = Ui.label(
			cell,
			`{Locale.t("login.day", { n = day.day })}\n{day.rewardText}`,
			10,
			Ui.COLORS.ink
		)
		label.Size = UDim2.fromScale(1, 1)
		label.TextYAlignment = Enum.TextYAlignment.Top
		label.TextXAlignment = Enum.TextXAlignment.Center
	end
	Ui.paragraph(loginCard, Locale.t("login.note"), 11, Ui.COLORS.muted).LayoutOrder = 2

	group(body, state, actions, "daily", 1)
	group(body, state, actions, "weekly", 2)

	-- Código promocional.
	local codeCard = Ui.card(body, "Codigos", 3)
	Ui.label(codeCard, Locale.t("codes.title"), 15, Ui.COLORS.accent).LayoutOrder = 0
	local row = Ui.row(codeCard, 1, 36)
	local box = Instance.new("TextBox")
	box.Size = UDim2.fromScale(0.62, 1)
	box.BackgroundColor3 = Ui.COLORS.header
	box.TextColor3 = Ui.COLORS.ink
	box.PlaceholderText = Locale.t("codes.placeholder")
	box.PlaceholderColor3 = Ui.COLORS.muted
	box.Font = Enum.Font.GothamBold
	box.TextSize = 15
	box.Text = codeText
	box.ClearTextOnFocus = false
	box.AutoLocalize = false
	box.Parent = row
	Ui.corner(box, 6)
	box:GetPropertyChangedSignal("Text"):Connect(function()
		codeText = box.Text
	end)
	box.Focused:Connect(function()
		codeFocused = true
	end)
	box.FocusLost:Connect(function()
		-- Perde o foco também quando o painel é redesenhado (a caixa é destruída).
		task.defer(function()
			if box.Parent ~= nil then
				codeFocused = false
			else
				codeLostAt = os.clock()
			end
		end)
	end)
	-- Só devolve o foco se a caixa sumiu agora há pouco (redesenho), não ao reabrir.
	if codeFocused and os.clock() - codeLostAt < 1 then
		task.defer(function()
			if box.Parent ~= nil then
				box:CaptureFocus()
				box.CursorPosition = #box.Text + 1
			end
		end)
	end
	Ui.button(row, Locale.t("codes.redeem"), "primary", UDim2.new(0.38, -6, 1, 0), function()
		if box.Text ~= "" then
			actions.rewards("redeemCode", box.Text)
			box.Text = ""
			codeText = ""
			codeFocused = false
		end
	end)

	-- Grupo.
	local info = state.group or {}
	if info.active == true then
		local groupCard = Ui.card(body, "Grupo", 4)
		Ui.label(groupCard, Locale.t("group.title"), 15, Ui.COLORS.accent).LayoutOrder = 0
		Ui.paragraph(
			groupCard,
			Locale.t("group.body", {
				reward = info.rewardText or "",
				luck = math.floor((tonumber(info.luckBonus) or 0) * 100),
			}),
			12,
			Ui.COLORS.muted
		).LayoutOrder =
			1
		Ui.button(
			groupCard,
			if info.claimed then Locale.t("missions.claimed") else Locale.t("group.claim"),
			if info.claimed then "disabled" else "primary",
			UDim2.new(1, 0, 0, 36),
			function()
				if info.claimed ~= true then
					actions.rewards("claimGroup")
				end
			end
		).LayoutOrder =
			2
	end
end

return MissionsPanel
