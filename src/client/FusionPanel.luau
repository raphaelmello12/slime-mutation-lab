--!strict

-- Painel "Fusão" (máquina de fusão no laboratório ou botão do menu).
-- 1. Escolha um slime. 2. Escolha um parceiro igual (mesma espécie e estrelas).
-- 3. Veja custo, antes/depois e confirme: pagar com moedas OU com Robux.
-- Robux só troca o custo em moedas; os dois slimes continuam obrigatórios.
-- Tudo aqui é pedido: o servidor (FusionService) valida e cobra.

local Ui = require(script.Parent:WaitForChild("Ui")) :: any
local PotentialView = require(script.Parent:WaitForChild("PotentialView")) :: any
local ElementIcon = require(
	game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("ElementIcon")
) :: any
local SharedConfig = require(
	game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config")
) :: any
local Locale = require(
	game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Locale")
) :: any
local SlimeVisual = require(script.Parent:WaitForChild("SlimeVisual")) :: any

local FusionPanel = {}

local selectedUid: string? = nil
local partnerUid: string? = nil
local config: any = nil

function FusionPanel.setConfig(shared: any)
	config = shared
end

local function byUid(state: any, uid: string?): any?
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

local function percent(value: number): string
	return `{math.floor(value * 100 + 0.5)}%`
end

local function rules(body: Instance, state: any)
	local fusion = state.fusion or {}
	local card = Ui.card(body, "Regras", 1)
	local lines = {
		`Funda 2 slimes da MESMA espécie com as MESMAS estrelas: sai 1 com +1★ (máximo {fusion.maxStars or 5}★, ou seja 32 cópias para um 5★). Sempre 100% de sucesso.`,
		"Fica o slime escolhido primeiro, com a melhor aura, a melhor mutação e o maior nível dos dois. Cosméticos do outro voltam para o seu inventário.",
	}
	local bonus: { string } = {}
	for _, rarity in fusion.rarities or {} do
		table.insert(
			bonus,
			`{rarity.rarityName} +{percent(rarity.statPerStar)} (base {Ui.formatCoins(
				rarity.baseCost
			)})`
		)
	end
	table.insert(
		lines,
		`Bônus por estrela em ATK e HP: {table.concat(bonus, ", ")}. Custo = base × estrela de destino.`
	)
	for index, text in lines do
		Ui.paragraph(card, text, 12, if index == 1 then Ui.COLORS.ink else Ui.COLORS.muted).LayoutOrder =
			index
	end
	local credits: { string } = {}
	for _, bracket in fusion.brackets or {} do
		if (bracket.credits or 0) > 0 then
			table.insert(credits, `{bracket.displayName} x{bracket.credits}`)
		end
	end
	if #credits > 0 then
		Ui.paragraph(
			card,
			`Créditos de fusão (Robux): {table.concat(credits, ", ")}`,
			12,
			Ui.COLORS.warn
		).LayoutOrder =
			10
	end
end

local function slimeLine(slime: any): string
	return `{slime.displayName} {slime.starsText} · Poder {slime.power}`
end

local function chooser(body: Instance, state: any, actions: any)
	local card = Ui.card(body, "Escolher", 3)
	Ui.paragraph(card, "1. Escolha o slime que vai receber a estrela:", 14, Ui.COLORS.accent).LayoutOrder =
		0
	local list = table.clone(state.inventory or {})
	table.sort(list, function(a, b)
		local ap = if a.fusion ~= nil then #(a.fusion.partners or {}) else 0
		local bp = if b.fusion ~= nil then #(b.fusion.partners or {}) else 0
		if (ap > 0) ~= (bp > 0) then
			return ap > 0
		end
		if a.displayName ~= b.displayName then
			return a.displayName < b.displayName
		end
		return (a.stars or 0) > (b.stars or 0)
	end)
	for index, slime in list do
		local info = slime.fusion or {}
		local partners = #(info.partners or {})
		local suffix = if info.maxed == true
			then " · máximo"
			elseif partners > 0 then ` · {partners} parceiro(s)`
			else " · sem par"
		local kind = if slime.uid == selectedUid
			then "primary"
			elseif partners > 0 then "normal"
			else "disabled"
		local button = Ui.button(
			card,
			slimeLine(slime) .. suffix,
			kind,
			UDim2.new(1, 0, 0, 30),
			function()
				selectedUid = slime.uid
				partnerUid = nil
				actions.refreshPanel()
			end
		)
		button.LayoutOrder = index
		ElementIcon.attach(
			button,
			tostring(slime.elementId),
			slime.secondaryElementId,
			16,
			SharedConfig
		)
		button.TextSize = 12
		button.TextXAlignment = Enum.TextXAlignment.Left
		button.TextColor3 = Ui.colorFrom(slime.rarityColor)
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 8)
		pad.Parent = button
	end
end

local function statLine(label: string, before: number, after: number): string
	return `{label}: {before} → {after}`
end

local function details(body: Instance, state: any, actions: any)
	local slime = byUid(state, selectedUid)
	if slime == nil then
		return
	end
	local info = slime.fusion or {}
	local card = Ui.card(body, "Detalhes", 2)
	local head = Ui.paragraph(card, slimeLine(slime), 15, Ui.colorFrom(slime.rarityColor))
	head.Font = Enum.Font.GothamBold
	head.LayoutOrder = 1
	if config ~= nil and type(slime.visual) == "table" then
		local holder = Ui.frame(card, "Retratos")
		holder.LayoutOrder = 2
		holder.Size = UDim2.new(1, 0, 0, 96)
		SlimeVisual.portrait(holder, slime.visual, config, UDim2.fromOffset(96, 96))
		local nextVisual = table.clone(slime.visual)
		nextVisual.stars = math.min((slime.stars or 0) + 1, state.fusion.maxStars or 5)
		local after = SlimeVisual.portrait(holder, nextVisual, config, UDim2.fromOffset(96, 96))
		after.Position = UDim2.fromOffset(150, 0)
		local arrow = Ui.label(holder, "→", 28, Ui.COLORS.warn)
		arrow.Position = UDim2.fromOffset(104, 30)
		arrow.Size = UDim2.fromOffset(40, 36)
		arrow.TextXAlignment = Enum.TextXAlignment.Center
	end
	if info.maxed == true then
		Ui.paragraph(card, "Este slime já está no máximo de estrelas.", 13, Ui.COLORS.warn).LayoutOrder =
			3
		return
	end
	local partners = info.partners or {}
	if #partners == 0 then
		Ui.paragraph(
			card,
			`Sem parceiro: precisa de outro {slime.displayName} com {slime.stars or 0}★. Capture ou choque mais um.`,
			13,
			Ui.COLORS.muted
		).LayoutOrder =
			3
		return
	end
	Ui.paragraph(card, "2. Escolha o parceiro (ele será CONSUMIDO):", 14, Ui.COLORS.accent).LayoutOrder =
		4
	for index, uid in partners do
		local partner = byUid(state, uid)
		if partner ~= nil then
			local extras: { string } = {}
			if partner.auraName ~= "" then
				table.insert(extras, `aura {partner.auraName}`)
			end
			if #(partner.mutationNames or {}) > 0 then
				table.insert(extras, table.concat(partner.mutationNames, ", "))
			end
			if partner.inTeam == true then
				table.insert(extras, "no time")
			end
			if partner.onShelf == true then
				table.insert(extras, "na prateleira")
			end
			local text = `[{partner.grade or "?"}] ` .. slimeLine(partner)
			if #extras > 0 then
				text ..= ` · {table.concat(extras, " · ")}`
			end
			local button = Ui.button(
				card,
				text,
				if uid == partnerUid then "primary" else "normal",
				UDim2.new(1, 0, 0, 30),
				function()
					partnerUid = uid
					actions.refreshPanel()
				end
			)
			button.LayoutOrder = 4 + index
			button.TextSize = 12
			ElementIcon.attach(
				button,
				tostring(partner.elementId),
				partner.secondaryElementId,
				14,
				SharedConfig
			)
		end
	end
	if partnerUid == nil or table.find(partners, partnerUid) == nil then
		return
	end
	local partner = byUid(state, partnerUid) :: any
	local preview = info.preview or {}
	local before = preview.before or {}
	local after = preview.after or {}
	local lines = {
		`3. Resultado: {slime.displayName} {string.rep("★", after.stars or 0)} (+{percent(
			preview.bonusPerStar or 0
		)} ATK e HP por estrela)`,
		statLine("HP", before.hp or 0, after.hp or 0),
		statLine("ATQ", before.atk or 0, after.atk or 0),
		statLine("PEL", before.spAtk or 0, after.spAtk or 0),
		statLine("Poder", before.power or 0, after.power or 0),
		Locale.t("iv.fusionKeeps"),
	}
	-- Golpe que destrava com a nova estrela.
	for _, skill in slime.skills or {} do
		if skill.learned ~= true and skill.starsMissing == 1 then
			table.insert(lines, `Aprende o golpe {skill.kindName}: {skill.name}!`)
		end
	end
	if partner.auraName ~= "" or slime.auraName ~= "" or #(partner.mutationNames or {}) > 0 then
		table.insert(lines, "Fica com a melhor aura e a melhor mutação dos dois.")
	end
	for index, text in lines do
		local line =
			Ui.paragraph(card, text, 13, if index == 1 then Ui.COLORS.ink else Ui.COLORS.muted)
		line.LayoutOrder = 20 + index
	end
	-- Rodada 6: IVs resultantes (o maior de cada atributo; "→" marca o que sobe).
	PotentialView.block(
		card,
		slime.potential,
		35,
		if type(partner.potential) == "table" then partner.potential.ivs else nil
	)
	local cost = tonumber(info.cost) or 0
	local row = Ui.row(card, 40, 40)
	local half = UDim2.new(0.5, -4, 1, 0)
	local coinsKind = if info.affordable == true then "primary" else "disabled"
	local uidA = slime.uid
	local uidB = partnerUid :: string
	local confirmText =
		`Fundir consome {partner.displayName} {partner.starsText}. Não dá para desfazer.`
	Ui.button(row, `Pagar com moedas ({Ui.formatCoins(cost)})`, coinsKind, half, function()
		if info.affordable ~= true then
			actions.toast(`Faltam moedas: a fusão custa {Ui.formatCoins(cost)}.`)
			return
		end
		actions.confirm("Confirmar fusão", confirmText, "Fundir", function()
			actions.fuse(uidA, uidB, "coins")
		end)
	end)
	local robuxText = if info.hasCredit == true
		then "Pagar com crédito Robux"
		else `Pagar com Robux ({info.bracketName} · {info.robuxLabel})`
	Ui.button(row, robuxText, "premium", half, function()
		actions.confirm("Confirmar fusão (Robux)", confirmText, "Fundir", function()
			actions.fuse(uidA, uidB, "robux")
		end)
	end)
	local note = Ui.paragraph(
		card,
		"Robux só troca as moedas desta fusão: estrela não se compra, os dois slimes continuam necessários. A fusão roda depois que a compra é confirmada.",
		11,
		Ui.COLORS.muted
	)
	note.LayoutOrder = 41
	if state.isStudio == true and info.hasCredit ~= true then
		local simulate = Ui.button(
			card,
			`Simular Robux (Studio): {info.bracketName}`,
			"normal",
			UDim2.new(1, 0, 0, 30),
			function()
				actions.fuse(uidA, uidB, "robux")
				local key = tostring(info.productKey)
				task.delay(0.6, function()
					actions.simulate(key)
				end)
			end
		)
		simulate.LayoutOrder = 42
	end
	local pending = state.fusion ~= nil and state.fusion.pending or nil
	if pending ~= nil then
		local wait = Ui.row(card, 43, 30)
		Ui.label(wait, "Fusão reservada esperando o Robux…", 12, Ui.COLORS.warn).Size =
			UDim2.new(1, -110, 1, 0)
		Ui.button(wait, "Cancelar", "danger", UDim2.fromOffset(100, 28), function()
			actions.cancelFusion()
		end)
	end
end

function FusionPanel.select(uid: string)
	selectedUid = uid
	partnerUid = nil
end

function FusionPanel.render(body: Instance, state: any, actions: any)
	if byUid(state, selectedUid) == nil then
		selectedUid = nil
		partnerUid = nil
	end
	rules(body, state)
	details(body, state, actions)
	chooser(body, state, actions)
end

return FusionPanel
