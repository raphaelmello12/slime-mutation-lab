--!strict

-- Painel Laboratório: inventário, time, prateleira (Expor/Guardar) e Liberar.

local Ui = require(script.Parent:WaitForChild("Ui")) :: any

local LabPanel = {}

local function shelfSlotOf(state: any, uid: string): number?
	if type(state.shelf) ~= "table" then
		return nil
	end
	for _, slot in state.shelf do
		if type(slot) == "table" and slot.uid == uid and type(slot.slot) == "number" then
			return slot.slot
		end
	end
	return nil
end

local function firstEmptySlot(state: any): number?
	if type(state.shelf) ~= "table" then
		return nil
	end
	for _, slot in state.shelf do
		if type(slot) == "table" and slot.empty == true and type(slot.slot) == "number" then
			return slot.slot
		end
	end
	return nil
end

local function sorted(inventory: { any }): { any }
	local list = table.clone(inventory)
	table.sort(list, function(a, b)
		if (a.fighting == true) ~= (b.fighting == true) then
			return a.fighting == true
		end
		local aOrder = tonumber(a.rarityOrder) or 0
		local bOrder = tonumber(b.rarityOrder) or 0
		if aOrder ~= bOrder then
			return aOrder > bOrder
		end
		local aPower = tonumber(a.power) or 0
		local bPower = tonumber(b.power) or 0
		if aPower ~= bPower then
			return aPower > bPower
		end
		return tostring(a.uid) < tostring(b.uid)
	end)
	return list
end

local function slimeCard(body: Instance, slime: any, order: number, state: any, actions: any)
	local card = Ui.card(body, tostring(slime.uid), order)
	local uid = tostring(slime.uid)
	local name = tostring(slime.label or slime.displayName or slime.slimeId)

	local tags: { string } = {}
	if slime.fighting == true then
		table.insert(tags, if slime.inTeam == true then "ACOMPANHA" else "ACOMPANHA (auto)")
	end
	if slime.onShelf == true then
		table.insert(tags, "PRATELEIRA")
	end
	if slime.incubating == true then
		table.insert(tags, "INCUBADORA")
	end
	if slime.mutant == true then
		table.insert(tags, "MUTANTE")
	end
	local tagText = if #tags > 0 then "   [" .. table.concat(tags, " · ") .. "]" else ""
	local starText = if type(slime.starsText) == "string" then ` {slime.starsText}` else ""
	local title = Ui.label(card, `{name}{starText} · {tostring(slime.rarityName)}{tagText}`, 16)
	title.Font = Enum.Font.GothamBold
	title.TextColor3 = Ui.colorFrom(slime.rarityColor)
	title.LayoutOrder = 1

	local details: { string } = {
		tostring(slime.elementName),
		`Poder {tostring(slime.power or 0)}`,
		if slime.onShelf == true
			then `rende +{Ui.formatRate(tonumber(slime.flaskPerMinute) or 0)}/min na prateleira`
			else `renderia +{Ui.formatRate(tonumber(slime.flaskPerMinute) or 0)}/min exposto`,
	}
	if (tonumber(slime.tradeLockLeft) or 0) > 0 then
		table.insert(details, `troca liberada em {math.ceil(slime.tradeLockLeft / 3600)}h`)
	end
	if (tonumber(slime.breedCooldownLeft) or 0) > 0 then
		table.insert(details, `descansando {math.ceil(slime.breedCooldownLeft / 60)} min`)
	end
	if type(slime.mutationNames) == "table" and #slime.mutationNames > 0 then
		table.insert(details, "Mutação " .. table.concat(slime.mutationNames, ", "))
	end
	if type(slime.auraName) == "string" and slime.auraName ~= "" then
		table.insert(details, `Aura {slime.auraName}`)
	end
	local detail = Ui.label(card, table.concat(details, " · "), 13, Ui.COLORS.muted)
	detail.LayoutOrder = 2

	-- Golpes: os 3 do elemento; os trancados dizem quantas estrelas faltam.
	local skillParts: { string } = {}
	for _, skill in slime.skills or {} do
		if skill.learned == true then
			table.insert(skillParts, `{skill.kindName}: {skill.name}`)
		else
			table.insert(skillParts, `{skill.name} (trancado: +{skill.starsMissing}★)`)
		end
	end
	if #skillParts > 0 then
		local skillLine =
			Ui.paragraph(card, "Golpes: " .. table.concat(skillParts, " · "), 12, Ui.COLORS.muted)
		skillLine.LayoutOrder = 2
	end
	local partners = if type(slime.fusion) == "table" then #(slime.fusion.partners or {}) else 0
	if partners > 0 then
		local fuseRow = Ui.row(card, 4, 28)
		local fuseButton = Ui.button(
			fuseRow,
			`★ Fundir (tem {partners} igual)`,
			"premium",
			UDim2.fromOffset(180, 26),
			function()
				actions.openFusion(uid)
			end
		)
		fuseButton.TextSize = 12
	end

	local buttons = Ui.row(card, 3, 32)
	local size = UDim2.new(0.24, -4, 1, 0)
	local inTeam = slime.inTeam == true
	local teamText = if inTeam then "Guardar" else "Acompanhar"
	local teamKind = if inTeam then "primary" else "normal"
	Ui.button(buttons, teamText, teamKind, size, function()
		actions.setTeam(uid)
	end)

	local slot = shelfSlotOf(state, uid)
	if slot ~= nil then
		Ui.button(buttons, "Guardar", "primary", size, function()
			actions.setShelf(slot, "")
		end)
	elseif slime.inFlask == true then
		Ui.button(buttons, "Expor", "normal", size, function()
			local empty = firstEmptySlot(state)
			if empty == nil then
				actions.toast("Prateleira cheia. Guarde um frasco ou amplie na Loja.")
				return
			end
			actions.setShelf(empty, uid)
		end)
	else
		Ui.button(buttons, "Sem frasco", "disabled", size, function() end)
	end

	Ui.button(buttons, "Nome", "normal", size, function()
		actions.rename(uid, tostring(slime.nickname or ""), tostring(slime.displayName))
	end)

	Ui.button(buttons, "Liberar", "danger", size, function()
		actions.confirm(
			`Liberar {name}?`,
			"Ele volta para a natureza e sai do laboratório, do time e da prateleira. "
				.. "Não dá para desfazer.",
			"Liberar",
			function()
				actions.release(uid)
			end
		)
	end)
end

function LabPanel.render(body: Instance, state: any, actions: any)
	local inventory = if type(state.inventory) == "table" then state.inventory else {}
	local summary = Ui.card(body, "Resumo", 0)
	local teamNames: { string } = {}
	for _, slime in inventory do
		if slime.fighting == true then
			table.insert(teamNames, tostring(slime.displayName))
		end
	end
	local teamSize = tonumber(state.teamSize) or 3
	local teamLine =
		`Acompanhantes e time de luta ({#teamNames}/{teamSize}): {table.concat(teamNames, ", ")}`
	Ui.label(summary, `Slots {#inventory}/{tostring(state.maxSlots or 0)}`, 14).LayoutOrder = 1
	Ui.paragraph(summary, teamLine, 14, Ui.COLORS.accent).LayoutOrder = 2
	if state.teamExplicit ~= true then
		Ui.paragraph(
			summary,
			`Automático: os primeiros do laboratório. Use "Acompanhar" para escolher.`,
			12,
			Ui.COLORS.muted
		).LayoutOrder =
			3
	end
	local used = 0
	if type(state.shelf) == "table" then
		for _, slot in state.shelf do
			if type(slot) == "table" and slot.empty ~= true then
				used += 1
			end
		end
	end
	local shelfLine = `Prateleira {used}/{tostring(state.shelfSlots or 0)} frascos expostos · `
		.. `+{Ui.formatRate((tonumber(state.incomePerSecond) or 0) * 60)}/min`
	Ui.label(summary, shelfLine, 14).LayoutOrder = 4
	Ui.paragraph(
		summary,
		"Só os slimes EXPOSTOS na prateleira rendem moedas (por raridade e estrelas), inclusive offline.",
		12,
		Ui.COLORS.muted
	).LayoutOrder =
		5
	local pending = tonumber(state.flaskPending) or 0
	if pending > 0 then
		local collectRow = Ui.row(summary, 6, 32)
		Ui.button(
			collectRow,
			`Coletar {Ui.formatCoins(pending)} moedas dos frascos`,
			"primary",
			UDim2.fromScale(1, 1),
			function()
				actions.collectFlasks()
			end
		)
	end
	if (tonumber(state.shelfSlots) or 0) < (tonumber(state.shelfMax) or 0) then
		local upgradeRow = Ui.row(summary, 7, 32)
		Ui.button(
			upgradeRow,
			if (tonumber(state.level and state.level.level) or 1)
					< (tonumber(state.shelfNextLevel) or 1)
				then `Mais um frasco na prateleira (libera no nível {tostring(state.shelfNextLevel)})`
				else `Mais um frasco na prateleira ({Ui.formatCoins(
					tonumber(state.shelfUpgradeCost) or 0
				)} moedas)`,
			"normal",
			UDim2.fromScale(1, 1),
			function()
				actions.upgradeShelf()
			end
		)
	end

	for index, slime in sorted(inventory) do
		slimeCard(body, slime, index + 1, state, actions)
	end

	local items = table.clone(if type(state.items) == "table" then state.items else {})
	for _, material in state.materials or {} do
		table.insert(items, material)
	end
	if #items > 0 then
		local itemsCard = Ui.card(body, "Itens", #inventory + 10)
		Ui.label(itemsCard, "Itens guardados", 14, Ui.COLORS.muted).LayoutOrder = 0
		for index, item in items do
			local text = `{tostring(item.displayName)} x{tostring(item.amount or 1)}`
			Ui.label(itemsCard, text, 13).LayoutOrder = index
		end
		Ui.paragraph(
			itemsCard,
			"Catalisador e materiais de chefe ainda não têm uso (fusão/forja vem depois).",
			12,
			Ui.COLORS.muted
		).LayoutOrder =
			99
	end
end

return LabPanel
