--!strict

-- Slimedex (rodada 5): todas as espécies (72 + mutantes) por elemento, com nome,
-- raridade e se você já teve uma. Mutantes mostram de quais elementos nascem.

local Ui = require(script.Parent:WaitForChild("Ui")) :: any
local ElementIcon = require(
	game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("ElementIcon")
) :: any
local SharedConfig = require(
	game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config")
) :: any
local Locale = require(
	game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Locale")
) :: any

local SlimedexPanel = {}

function SlimedexPanel.render(body: Instance, state: any, actions: any)
	local dex = state.dex or { rows = {}, seen = 0, total = 0 }
	local head = Ui.card(body, "Resumo", 0)
	local title = Ui.label(head, `Descobertos: {dex.seen}/{dex.total}`, 16, Ui.COLORS.accent)
	title.Font = Enum.Font.GothamBold
	title.LayoutOrder = 1
	Ui.paragraph(
		head,
		"Espécies que você ainda não teve aparecem como ???. Mutantes só nascem no Laboratório de Mutação.",
		12,
		Ui.COLORS.muted
	).LayoutOrder =
		2

	-- Rodada 6: recompensas por elemento completo e pela Slimedex inteira.
	local rewards = Ui.card(body, "Recompensas", 1)
	local rewardsTitle = Ui.label(rewards, Locale.t("dex.rewards"), 15, Ui.COLORS.accent)
	rewardsTitle.Font = Enum.Font.GothamBold
	rewardsTitle.LayoutOrder = 0
	for index, row in state.dexRewards or {} do
		local line = Ui.frame(rewards, row.key)
		line.LayoutOrder = index
		line.Size = UDim2.new(1, 0, 0, 40)
		local text = Ui.label(
			line,
			`{row.name} {row.have}/{row.total} · {row.rewardText}`,
			11,
			if row.claimed
				then Ui.COLORS.muted
				elseif row.complete then Ui.COLORS.warn
				else Ui.COLORS.ink
		)
		text.Size = UDim2.new(1, -96, 1, 0)
		local button = Ui.button(
			line,
			if row.claimed then "✓" else Locale.t("dex.claim"),
			if row.complete and not row.claimed then "primary" else "disabled",
			UDim2.fromOffset(88, 34),
			function()
				if row.complete and not row.claimed then
					actions.rewards("claimDex", row.key)
				end
			end
		)
		button.AnchorPoint = Vector2.new(1, 0.5)
		button.Position = UDim2.fromScale(1, 0.5)
	end

	local groups: { [string]: { any } } = {}
	local order: { string } = {}
	for _, row in dex.rows do
		-- Rodada 7: espécies de evento sazonal ficam na categoria "Eventos".
		local key = if row.eventId ~= nil and row.eventId ~= ""
			then "Eventos"
			elseif row.mutant then "Mutantes"
			else tostring(row.elementName)
		if groups[key] == nil then
			groups[key] = {}
			table.insert(order, key)
		end
		table.insert(groups[key], row)
	end
	for index, key in order do
		local card = Ui.card(body, key, index + 1)
		local header = Ui.label(card, key, 15, Ui.COLORS.warn)
		header.Font = Enum.Font.GothamBold
		header.LayoutOrder = 0
		for position, row in groups[key] do
			local name = if row.seen then row.displayName else "???"
			local text = `{name} · {row.rarityName}`
			if row.bestGrade ~= nil and row.bestGrade ~= "" then
				text ..= ` · {Locale.t("dex.bestGrade", { grade = row.bestGrade })}`
			end
			if row.mutant then
				text ..= ` · {row.elementName} + {row.secondaryName}`
				if row.seen and row.description ~= "" then
					text ..= ` · {row.description}`
				end
			end
			local line = Ui.paragraph(
				card,
				text,
				13,
				if row.seen then Ui.colorFrom(row.rarityColor) else Ui.COLORS.muted
			)
			line.LayoutOrder = position
			-- Rodada 7: ícone(s) do elemento (só de espécie já vista).
			if row.seen then
				ElementIcon.attach(
					line,
					tostring(row.elementId),
					row.secondaryElementId,
					14,
					SharedConfig
				)
			end
		end
	end
end

return SlimedexPanel
