--!strict

-- Rodada 6: Perfil. Treinadores de Elemento (insígnias), conquistas (Badges) e
-- títulos desbloqueados (o título ativo aparece acima do personagem).

local Ui = require(script.Parent:WaitForChild("Ui")) :: any
local Locale = require(
	game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Locale")
) :: any

local ProfilePanel = {}

function ProfilePanel.render(body: Instance, state: any, actions: any)
	-- Títulos.
	local titles = state.titles or {}
	local titleCard = Ui.card(body, "Titulos", 0)
	local head = Ui.label(
		titleCard,
		Locale.t(
			"profile.titles",
			{ title = if state.activeTitle ~= "" then state.activeTitle else "—" }
		),
		15,
		Ui.COLORS.accent
	)
	head.Font = Enum.Font.GothamBold
	head.LayoutOrder = 0
	if #titles == 0 then
		Ui.paragraph(titleCard, Locale.t("profile.noTitles"), 12, Ui.COLORS.muted).LayoutOrder = 1
	else
		for index, title in titles do
			local active = title == state.activeTitle
			Ui.button(
				titleCard,
				if active then `✓ {title}` else title,
				if active then "primary" else "normal",
				UDim2.new(1, 0, 0, 34),
				function()
					actions.rewards("setTitle", if active then "" else title)
				end
			).LayoutOrder =
				index
		end
	end

	-- Treinadores.
	local trainerCard = Ui.card(body, "Treinadores", 1)
	local trainerHead = Ui.label(trainerCard, Locale.t("profile.trainers"), 15, Ui.COLORS.accent)
	trainerHead.Font = Enum.Font.GothamBold
	trainerHead.LayoutOrder = 0
	Ui.paragraph(trainerCard, Locale.t("profile.trainersHint"), 11, Ui.COLORS.muted).LayoutOrder = 1
	for index, trainer in state.trainers or {} do
		local box = Ui.card(trainerCard, trainer.id, 1 + index)
		box.BackgroundColor3 = Ui.COLORS.header
		local status = if trainer.beaten
			then "✓ " .. Locale.t("profile.badgeWon", { badge = trainer.badgeName })
			elseif trainer.locked then "🔒 " .. Locale.t("profile.locked")
			else Locale.t("profile.open")
		local name = Ui.paragraph(
			box,
			`{trainer.name} · {trainer.title} ({trainer.biomeName})`,
			13,
			if trainer.beaten then Ui.COLORS.accent else Ui.COLORS.ink
		)
		name.Font = Enum.Font.GothamBold
		name.LayoutOrder = 0
		Ui.paragraph(box, status, 12, if trainer.beaten then Ui.COLORS.warn else Ui.COLORS.muted).LayoutOrder =
			1
		local team = {}
		for _, member in trainer.team or {} do
			table.insert(team, `{member.name} {string.rep("★", tonumber(member.stars) or 0)}`)
		end
		Ui.paragraph(
			box,
			Locale.t("profile.team", { team = table.concat(team, ", ") }),
			11,
			Ui.COLORS.muted
		).LayoutOrder =
			2
		Ui.paragraph(
			box,
			Locale.t("profile.prize", {
				reward = if trainer.beaten
					then trainer.rematchRewardText
					else trainer.firstRewardText,
			}),
			11,
			Ui.COLORS.warn
		).LayoutOrder =
			3
		if (tonumber(trainer.cooldown) or 0) > 0 then
			Ui.paragraph(
				box,
				Locale.t("profile.rematch", { time = Ui.formatDuration(trainer.cooldown) }),
				11,
				Ui.COLORS.muted
			).LayoutOrder =
				4
		end
	end

	-- Conquistas.
	local badgeCard = Ui.card(body, "Conquistas", 2)
	local earned = 0
	for _, badge in state.badges or {} do
		if (tonumber(badge.earnedAt) or 0) > 0 then
			earned += 1
		end
	end
	local badgeHead = Ui.label(
		badgeCard,
		Locale.t("profile.badges", { n = earned, total = #(state.badges or {}) }),
		15,
		Ui.COLORS.accent
	)
	badgeHead.Font = Enum.Font.GothamBold
	badgeHead.LayoutOrder = 0
	for index, badge in state.badges or {} do
		local got = (tonumber(badge.earnedAt) or 0) > 0
		local line = Ui.paragraph(
			badgeCard,
			`{if got then "🏅" else "▫️"} {badge.name}{if badge.description ~= ""
				then " — " .. badge.description
				else ""}`,
			12,
			if got then Ui.COLORS.ink else Ui.COLORS.muted
		)
		line.LayoutOrder = index
	end
end

return ProfilePanel
