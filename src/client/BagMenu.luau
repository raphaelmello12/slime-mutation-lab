--!strict

-- Bolsa lateral (canto esquerdo), sempre disponível e recolhível.
-- Lista os slimes com retrato (cosméticos + moldura de aura), elemento, raridade
-- e aura. "Acompanhar" põe até 3 slimes seguindo o jogador; os mesmos 3 lutam
-- (acompanhante = time de luta, um conceito só). "Visual" abre o Ateliê no slime.

local Ui = require(script.Parent:WaitForChild("Ui")) :: any
local SlimeVisual = require(script.Parent:WaitForChild("SlimeVisual")) :: any
local PotentialView = require(script.Parent:WaitForChild("PotentialView")) :: any
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local ElementIcon = require(Shared:WaitForChild("ElementIcon")) :: any
local Locale = require(Shared:WaitForChild("Locale")) :: any

local BagMenu = {}

local frame: Frame? = nil
local list: ScrollingFrame? = nil
local toggle: TextButton? = nil
local header: TextLabel? = nil
local expanded = true
local lastSignature = ""
local config: any = nil
local actionsRef: any = nil

local function signature(state: any): string
	local parts: { string } = {}
	for _, slime in state.inventory or {} do
		local visual = slime.visual or {}
		table.insert(
			parts,
			`{slime.uid}:{tostring(slime.fighting)}:{tostring(slime.inTeam)}:{table.concat(
				visual.cosmetics or {},
				","
			)}:{tostring(slime.auraId)}:{tostring(slime.stars)}:{tostring(visual.mutationId)}:{tostring(
				slime.label
			)}:{tostring(slime.incubating)}:{tostring(slime.canBattle)}:{tostring(slime.grade)}:{tostring(
				slime.potential and slime.potential.average
			)}`
		)
	end
	return `{tostring(state.teamSize)}#` .. table.concat(parts, "|")
end

local function sorted(inventory: { any }): { any }
	local copy = table.clone(inventory)
	table.sort(copy, function(a, b)
		if (a.fighting == true) ~= (b.fighting == true) then
			return a.fighting == true
		end
		local ao = tonumber(a.rarityOrder) or 0
		local bo = tonumber(b.rarityOrder) or 0
		if ao ~= bo then
			return ao > bo
		end
		return tostring(a.uid) < tostring(b.uid)
	end)
	return copy
end

local function row(parent: Instance, slime: any, order: number, teamSize: number, teamCount: number)
	local card = Ui.frame(parent, tostring(slime.uid), Ui.COLORS.panelAlt)
	card.LayoutOrder = order
	card.Size = UDim2.new(1, 0, 0, 74)
	Ui.corner(card, 8)
	if slime.fighting == true then
		local stroke = Instance.new("UIStroke")
		stroke.Color = Ui.COLORS.accent
		stroke.Thickness = 1.5
		stroke.Parent = card
	end

	SlimeVisual.portrait(card, slime.visual, config, UDim2.fromOffset(62, 62)).Position =
		UDim2.fromOffset(6, 6)
	-- Rodada 6: nota do Potencial (IV) no canto do retrato; toque abre o detalhe.
	local grade = PotentialView.badge(card, slime.grade, slime.gradeColor, UDim2.fromOffset(28, 18))
	grade.Position = UDim2.fromOffset(42, 50)
	grade.ZIndex = 3

	-- Rodada 7: ícone(s) do elemento à esquerda do nome.
	local secondary = tostring(slime.secondaryElementId or "")
	local icons = ElementIcon.row(card, tostring(slime.elementId), secondary, 16, config, 3)
	icons.Position = UDim2.fromOffset(76, 5)
	local iconWidth = if secondary ~= "" then 38 else 20
	local name = Ui.label(
		card,
		`{tostring(slime.label or slime.displayName)} {tostring(slime.starsText or "")}`,
		14,
		Ui.colorFrom(slime.rarityColor)
	)
	name.Font = Enum.Font.GothamBold
	name.Position = UDim2.fromOffset(76 + iconWidth, 4)
	name.Size = UDim2.new(1, -82 - iconWidth, 0, 18)
	name.TextTruncate = Enum.TextTruncate.AtEnd

	local auras: { string } = {}
	if type(slime.auraName) == "string" and slime.auraName ~= "" then
		table.insert(auras, slime.auraName)
	end
	if type(slime.rarityAuraName) == "string" and slime.rarityAuraName ~= "" then
		table.insert(auras, slime.rarityAuraName)
	end
	local detail = `{tostring(slime.elementName)} · {tostring(slime.rarityName)}`
	if #auras > 0 then
		detail ..= ` · aura {table.concat(auras, " + ")}`
	end
	-- Rodada 7: cadeado com o nível do JOGADOR para lutar (acompanha, mas não luta).
	local locked = slime.canBattle == false
	if locked then
		detail = `{Locale.t("level.locked", { level = slime.teamLevel })} · {detail}`
	end
	local info = Ui.label(
		card,
		detail,
		11,
		if locked then Color3.fromRGB(255, 170, 110) else Ui.COLORS.muted
	)
	info.Position = UDim2.fromOffset(76, 22)
	info.Size = UDim2.new(1, -82, 0, 16)
	info.TextTruncate = Enum.TextTruncate.AtEnd

	local uid = tostring(slime.uid)
	local follow = slime.inTeam == true
	local followText = if follow then "Guardar" else "Acompanhar"
	local kind = if follow then "primary" else "normal"
	if not follow and teamCount >= teamSize then
		kind = "disabled"
	end
	local followButton = Ui.button(card, followText, kind, UDim2.fromOffset(84, 26), function()
		if not follow and teamCount >= teamSize then
			actionsRef.toast(`Até {teamSize} acompanhantes. Guarde um antes.`)
			return
		end
		actionsRef.setTeam(uid)
		if locked and not follow then
			actionsRef.toast(Locale.t("level.lockedHint", { level = slime.teamLevel }))
		end
	end)
	followButton.Position = UDim2.fromOffset(76, 42)
	followButton.TextSize = 12
	local styleButton = Ui.button(card, "Visual", "normal", UDim2.fromOffset(60, 26), function()
		actionsRef.openCosmetics(uid)
	end)
	styleButton.Position = UDim2.fromOffset(166, 42)
	styleButton.TextSize = 12
	-- Rodada 5: apelido (filtrado no servidor).
	local renameButton = Ui.button(card, "Nome", "normal", UDim2.fromOffset(44, 26), function()
		actionsRef.rename(uid, tostring(slime.nickname or ""), tostring(slime.displayName))
	end)
	renameButton.Position = UDim2.fromOffset(230, 42)
	renameButton.TextSize = 12
	-- Rodada 6: Potencial (IV) e treino.
	local ivButton = Ui.button(card, "IV", "normal", UDim2.fromOffset(30, 26), function()
		actionsRef.openTraining(uid)
	end)
	ivButton.Position = UDim2.fromOffset(278, 42)
	ivButton.TextSize = 12
end

local maxHeight: number? = nil

local function applyExpanded()
	local main = frame
	if main == nil then
		return
	end
	(list :: ScrollingFrame).Visible = expanded;
	(header :: TextLabel).Visible = expanded
	-- Rodada 17: altura aberta vem do HudLayout (no PC ela passava por cima do
	-- menu em telas de 720 px).
	main.Size = if expanded
		then (if maxHeight ~= nil
			then UDim2.fromOffset(330, maxHeight)
			else UDim2.new(0, 330, 1, -340))
		else UDim2.fromOffset(96, 44)
	main.BackgroundTransparency = if expanded then 0.1 else 1
	(toggle :: TextButton).Text = if expanded then "<" else "Bolsa >"
	(toggle :: TextButton).Size = if expanded
		then UDim2.fromOffset(32, 28)
		else UDim2.fromOffset(84, 36)
end

-- Altura máxima (virtual) da Bolsa aberta, calculada pelo HudLayout.
function BagMenu.setMaxHeight(height: number?)
	local rounded = if height ~= nil then math.floor(height) else nil
	if rounded == maxHeight then
		return
	end
	maxHeight = rounded
	applyExpanded()
end

function BagMenu.mount(gui: ScreenGui, sharedConfig: any, actions: any)
	config = sharedConfig
	actionsRef = actions
	local main = Ui.frame(gui, "Bolsa", Ui.COLORS.panel)
	main.Position = UDim2.fromOffset(12, 56)
	Ui.corner(main, 10)
	frame = main

	local title = Ui.label(main, "Bolsa", 15, Ui.COLORS.accent)
	title.Font = Enum.Font.GothamBold
	title.Position = UDim2.fromOffset(10, 6)
	title.Size = UDim2.new(1, -50, 0, 22)
	header = title

	local button = Ui.button(main, "<", "normal", UDim2.fromOffset(32, 28), function()
		expanded = not expanded
		applyExpanded()
	end)
	button.AnchorPoint = Vector2.new(1, 0)
	button.Position = UDim2.new(1, -6, 0, 4)
	toggle = button

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Lista"
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.Position = UDim2.fromOffset(8, 36)
	scroll.Size = UDim2.new(1, -12, 1, -42)
	scroll.CanvasSize = UDim2.fromScale(0, 0)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ScrollBarThickness = 5
	scroll.Parent = main
	Ui.list(scroll, 6)
	local padding = Instance.new("UIPadding")
	padding.PaddingRight = UDim.new(0, 8)
	padding.Parent = scroll
	list = scroll
	applyExpanded()
end

function BagMenu.setExpanded(value: boolean)
	expanded = value
	applyExpanded()
end

function BagMenu.render(state: any)
	if list == nil or type(state) ~= "table" then
		return
	end
	local current = signature(state)
	if current == lastSignature then
		return
	end
	lastSignature = current
	local scroll = list :: ScrollingFrame
	Ui.clear(scroll)
	local inventory = state.inventory or {}
	local teamSize = tonumber(state.teamSize) or 3
	local teamCount = 0
	for _, slime in inventory do
		if slime.inTeam == true then
			teamCount += 1
		end
	end
	(header :: TextLabel).Text =
		`Bolsa · {#inventory} slimes · {teamCount}/{teamSize} acompanhando`
	if #inventory == 0 then
		Ui.paragraph(scroll, "Vazia. Choque seu primeiro ovo na incubadora.", 12, Ui.COLORS.muted)
		return
	end
	for index, slime in sorted(inventory) do
		row(scroll, slime, index, teamSize, teamCount)
	end
	if state.teamExplicit ~= true then
		local tip = Ui.paragraph(
			scroll,
			`Sem escolha: os primeiros slimes acompanham e lutam. Use Acompanhar para escolher até {teamSize}.`,
			11,
			Ui.COLORS.muted
		)
		tip.LayoutOrder = 999
	end
end

return BagMenu
