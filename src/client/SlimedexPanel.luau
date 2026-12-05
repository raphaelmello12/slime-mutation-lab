--!strict

-- Slimedex (rodada 5): todas as espécies (72 + mutantes) por elemento, com nome,
-- raridade e se você já teve uma. Mutantes mostram de quais elementos nascem.

local Ui = require(script.Parent:WaitForChild("Ui")) :: any

local SlimedexPanel = {}

function SlimedexPanel.render(body: Instance, state: any, _actions: any)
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

	local groups: { [string]: { any } } = {}
	local order: { string } = {}
	for _, row in dex.rows do
		local key = if row.mutant then "Mutantes" else tostring(row.elementName)
		if groups[key] == nil then
			groups[key] = {}
			table.insert(order, key)
		end
		table.insert(groups[key], row)
	end
	for index, key in order do
		local card = Ui.card(body, key, index)
		local header = Ui.label(card, key, 15, Ui.COLORS.warn)
		header.Font = Enum.Font.GothamBold
		header.LayoutOrder = 0
		for position, row in groups[key] do
			local name = if row.seen then row.displayName else "???"
			local text = `{name} · {row.rarityName}`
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
		end
	end
end

return SlimedexPanel
