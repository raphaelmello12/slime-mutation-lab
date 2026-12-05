--!strict

-- Painel Zonas: tudo que é sorte fica visível aqui.
-- Fórmula da captura, chance de cada slime nascer em cada bioma (com os super
-- raros, que nascem em qualquer bioma) e os chefes com chance de cada drop.

local Ui = require(script.Parent:WaitForChild("Ui")) :: any

local ZonesPanel = {}

local function rulesCard(body: Instance, rules: any)
	local card = Ui.card(body, "Captura", 0)
	local title = Ui.label(card, "Como funciona a captura", 15, Ui.COLORS.accent)
	title.Font = Enum.Font.GothamBold
	title.LayoutOrder = 1
	local hpFull = Ui.formatRate(tonumber(rules.hpFactorFull) or 1)
	local hpLow = Ui.formatRate(tonumber(rules.hpFactorLow) or 1)
	local stunned = Ui.formatRate(tonumber(rules.stunnedFactor) or 1)
	Ui.paragraph(
		card,
		"Só dá para capturar lutando. Atire com a Pistola de Vácuo durante a luta ou com o "
			.. "selvagem atordoado (vencido). Chance = base da raridade × fator de HP × carga × "
			.. `pistola × sorte, até {Ui.formatPercent(tonumber(rules.chanceCap) or 1)}. `
			.. `Fator de HP: x{hpFull} com HP cheio até x{hpLow} quase sem HP; atordoado x{stunned}. `
			.. `O atordoado espera {tostring(rules.stunSeconds)} s antes de fugir. `
			.. `{tostring(rules.throwsPerFight or 1)} arremesso(s) por luta: se falhar, o slime rompe `
			.. "o feixe e foge (a carga é gasta). A base abaixo é a chance com a Carga Básica e "
			.. "o selvagem derrotado.",
		12,
		Ui.COLORS.ink
	).LayoutOrder =
		2
	local bases: { string } = {}
	for _, rarity in rules.rarities or {} do
		table.insert(bases, `{rarity.rarityName} {Ui.formatPercent(tonumber(rarity.base) or 0)}`)
	end
	Ui.paragraph(
		card,
		"Base por raridade: " .. table.concat(bases, ", ") .. ".",
		12,
		Ui.COLORS.muted
	).LayoutOrder =
		3
	local premium = if rules.premiumAffectsChance == true
		then "Cargas premium (Robux) multiplicam a chance (Super ~1,9x, Mestra 2,5x) e sempre gravam aura."
		else "Cargas premium (Super/Mestra) só gravam a aura: a chance é igual à da Básica."
	Ui.paragraph(card, premium, 12, Ui.COLORS.warn).LayoutOrder = 4
	Ui.paragraph(
		card,
		`Super raros (Lendário/Mítico de qualquer elemento) nascem em qualquer bioma: `
			.. `{Ui.formatPercent(tonumber(rules.superRareSpawnChance) or 0)} de cada slime que nasce. `
			.. `A captura deles é a base × {Ui.formatRate(
				tonumber(rules.superRareCaptureMultiplier) or 1
			)}.`,
		12,
		Ui.COLORS.premium
	).LayoutOrder =
		5
end

local function biomeCard(body: Instance, biome: any, order: number, playerLevel: number)
	local card = Ui.card(body, tostring(biome.id), order)
	local names = table.concat(biome.elementNames or {}, "/")
	-- Rodada 7: zona libera pelo nível do jogador.
	local needed = tonumber(biome.requiredLevel) or 1
	local lockText = if playerLevel < needed then ` · 🔒 libera no nível {needed}` else ""
	local title = Ui.label(card, `{tostring(biome.displayName)} · {names}{lockText}`, 15)
	title.Font = Enum.Font.GothamBold
	title.LayoutOrder = 1
	local normal: { string } = {}
	local superTotal = 0
	local superNames: { string } = {}
	for _, row in biome.spawns or {} do
		local chance = Ui.formatPercent(tonumber(row.probability) or 0)
		if row.superRare == true then
			superTotal += tonumber(row.probability) or 0
			table.insert(superNames, `{row.displayName} ({row.rarityName}) {chance}`)
		else
			table.insert(normal, `{row.displayName} ({row.rarityName}) {chance}`)
		end
	end
	Ui.paragraph(card, "Nasce: " .. table.concat(normal, ", ") .. ".", 12, Ui.COLORS.ink).LayoutOrder =
		2
	Ui.paragraph(
		card,
		`Super raros: {Ui.formatPercent(superTotal)} no total · `
			.. table.concat(superNames, ", ")
			.. ".",
		11,
		Ui.COLORS.premium
	).LayoutOrder =
		3
	local boss = biome.boss
	if type(boss) == "table" then
		local drops: { string } = {}
		for _, drop in boss.drops or {} do
			table.insert(
				drops,
				`{drop.displayName} {Ui.formatPercent(tonumber(drop.probability) or 0)}`
			)
		end
		local minutes = math.floor((tonumber(boss.respawnSeconds) or 0) / 60)
		local line = Ui.paragraph(
			card,
			`Chefe: {boss.displayName} · não capturável · volta {minutes} min depois de vencido. `
				.. "Drop por vitória: "
				.. table.concat(drops, ", ")
				.. ".",
			12,
			Ui.COLORS.warn
		)
		line.LayoutOrder = 4
	end
end

function ZonesPanel.render(body: Instance, state: any, _actions: any)
	if type(state.captureRules) == "table" then
		rulesCard(body, state.captureRules)
	end
	local biomes = table.clone(state.biomes or {})
	table.sort(biomes, function(a, b)
		return (tonumber(a.order) or 0) < (tonumber(b.order) or 0)
	end)
	for index, biome in biomes do
		biomeCard(body, biome, index, tonumber(state.level and state.level.level) or 1)
	end
	local luck = Ui.formatRate(tonumber(state.luck) or 1)
	Ui.paragraph(body, `Drops dos chefes já com a sua sorte atual (x{luck}).`, 11, Ui.COLORS.muted).LayoutOrder =
		99
end

return ZonesPanel
