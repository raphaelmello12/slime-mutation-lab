--!strict

-- Painel Zonas: tudo que é sorte fica visível aqui.
-- Fórmula da captura, chance de cada slime nascer em cada bioma (com os
-- Lendários/Míticos do bioma, rodada 12) e os chefes com chance de cada drop.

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
		"Só dá para capturar lutando. Mire e clique no slime com a Pistola de Vácuo para lutar; "
			.. "quando ele cair atordoado, segure o clique nele para aspirar. Chance = base da raridade × fator de HP × carga × "
			.. `pistola × sorte, até {Ui.formatPercent(tonumber(rules.chanceCap) or 1)}. `
			.. `Fator de HP: x{hpFull} com HP cheio até x{hpLow} quase sem HP; atordoado x{stunned}. `
			.. `O atordoado espera {tostring(rules.stunSeconds)} s antes de fugir. `
			.. `{tostring(rules.throwsPerFight or 1)} arremesso(s) por luta: se falhar, o slime rompe `
			.. "o feixe e foge (a carga é gasta). Lendário e Mítico selvagens não fogem: dá "
			.. "para tentar até capturar. A base abaixo é a chance com a Carga Básica e "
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
	local rare = if type(rules.wildRare) == "table" then rules.wildRare else {}
	local function oneIn(value: any): string
		local number = tonumber(value) or 0
		return if number > 0 then `1 em {math.floor(1 / number + 0.5)}` else "—"
	end
	Ui.paragraph(
		card,
		`Lendário e Mítico selvagens são POR JOGADOR. Cada slime que você derrota renasce e `
			.. `pode voltar como Lendário ({oneIn(rare.legendary)}) ou Mítico ({oneIn(rare.mythic)}) `
			.. `perto de você. Anti-azar: a cada {tostring(rare.legendaryEvery or 0)} derrotas suas `
			.. `sem Lendário nasce um garantido (Mítico: {tostring(rare.mythicEvery or 0)}). O raro `
			.. `que nasce para você fica reservado por {tostring(rare.reserveSeconds or 0)} s e não `
			.. `foge ao falhar a captura. Captura no atordoado com a Básica: Lendário `
			.. `{Ui.formatPercent(tonumber(rare.legendaryCapture) or 0)} (garantida na `
			.. `{tostring(rare.legendaryPity or 0)}ª tentativa sua), Mítico `
			.. `{Ui.formatPercent(tonumber(rare.mythicCapture) or 0)} (na {tostring(
				rare.mythicPity or 0
			)}ª). As tentativas ficam salvas no seu perfil, mesmo se o raro sumir.`,
		12,
		Ui.COLORS.premium
	).LayoutOrder =
		5
end

-- Rodada 14: progresso individual (anti-azar e garantia de captura).
local function rareHuntCard(body: Instance, rows: { any })
	local card = Ui.card(body, "seu_progresso_raros", -1)
	Ui.paragraph(card, "★ Seus raros", 16, Ui.COLORS.premium).LayoutOrder = 1
	for index, row in rows do
		-- Rodada 17: ou por tempo de caça ativa, o que vier primeiro.
		local minutes = tonumber(row.minutesLeft)
		local timeText = if minutes ~= nil then ` ou ~{minutes} min caçando` else ""
		Ui.paragraph(
			card,
			`{tostring(row.rarityName)}: próximo garantido em até {tostring(row.spawnLeft)} derrotas{timeText} · `
				.. `captura garantida em {tostring(row.captureLeft)} tentativa(s).`,
			13,
			Ui.COLORS.ink
		).LayoutOrder = index
			+ 1
	end
end

local function biomeCard(body: Instance, biome: any, order: number, playerLevel: number)
	local card = Ui.card(body, tostring(biome.id), order)
	local names = table.concat(biome.elementNames or {}, "/")
	-- Rodada 7: zona libera pelo nível do jogador.
	local needed = tonumber(biome.requiredLevel) or 1
	-- Rodada 12: cadeado com o nível e o nível atual (playtest: parecia bug).
	local lockText = if playerLevel < needed
		then ` · 🔒 Nível {needed} necessário (você é nível {playerLevel})`
		else " · ✔ liberado"
	local title = Ui.label(
		card,
		`{tostring(biome.displayName)} · {names}{lockText}`,
		15,
		if playerLevel < needed then Color3.fromRGB(255, 130, 120) else nil
	)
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
		`Lendário/Mítico deste bioma (por derrota sua): {Ui.formatPercent(superTotal)} no total · `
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
	if type(state.rareHunt) == "table" and #state.rareHunt > 0 then
		rareHuntCard(body, state.rareHunt)
	end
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
