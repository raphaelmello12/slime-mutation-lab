--!strict

-- Rodada 12: limite de slimes claro (playtest: com ~20 slimes não dava para
-- capturar nem abrir ovos e não ficava claro o que fazer).
--   * contador "Slimes x/y" (HUD e Armazém): normal, amarelo perto do limite,
--     vermelho cheio (Config/Storage.nearFree);
--   * aviso com atalhos quando o servidor diz que está cheio (remote
--     "InventarioCheio"): Vender ao NPC, Soltar, Guardar no Depósito e
--     Aumentar espaço.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent:WaitForChild("Ui")) :: any
local StoragePanel = require(script.Parent:WaitForChild("StoragePanel")) :: any

local FullStorage = {}

local COLORS = {
	ok = "#FFFFFF",
	near = "#FFD84D",
	full = "#FF5A5A",
}

local modal: Frame? = nil
local dialog: Frame? = nil
local depotNoticeShown = false
-- Rodada 17: lembrete único (por sessão) quando o laboratório fica QUASE cheio.
local nearNoticeShown = false
local savedActions: any = nil

local function storageOf(state: any): any
	local info = if type(state) == "table" then state.storage else nil
	if type(info) == "table" then
		return info
	end
	local used = tonumber(if type(state) == "table" then state.usedSlots else 0) or 0
	local max = tonumber(if type(state) == "table" then state.maxSlots else 0) or 0
	return { used = used, max = max, state = if used >= max then "full" else "ok" }
end

-- Cor do estado ("ok" | "near" | "full").
function FullStorage.color(fill: string): Color3
	if fill == "full" then
		return Color3.fromRGB(255, 90, 90)
	elseif fill == "near" then
		return Color3.fromRGB(255, 216, 77)
	end
	return Color3.new(1, 1, 1)
end

-- "Slimes 20/25" (com cor em RichText quando `rich`).
function FullStorage.counterText(state: any, rich: boolean): string
	local info = storageOf(state)
	local text = `Slimes {tostring(info.used or 0)}/{tostring(info.max or 0)}`
	if info.state == "full" then
		text ..= " CHEIO"
	end
	if not rich then
		return text
	end
	local color = COLORS[tostring(info.state)] or COLORS.ok
	return `<font color="{color}">{text}</font>`
end

local function close()
	if modal ~= nil then
		modal.Visible = false
	end
end

local function show(payload: any, actions: any)
	local frame = dialog
	if frame == nil or modal == nil then
		return
	end
	Ui.clear(frame)
	local used = tonumber(payload.used) or 0
	local max = tonumber(payload.max) or 0
	local depotUsed = tonumber(payload.depotUsed) or 0
	local depotMax = tonumber(payload.depotMax) or 0
	local source = tostring(payload.source)
	local titleText, bodyText
	if source == "egg" then
		titleText = `Laboratório cheio ({used}/{max})`
		bodyText =
			"Não dá para chocar com o laboratório cheio. Libere espaço com um dos atalhos abaixo."
	elseif source == "near" then
		titleText = `Laboratório quase cheio ({used}/{max})`
		bodyText = "Antes de encher: funda os repetidos (sobem estrelas), venda os que não usa "
			.. "ou guarde no Depósito. Com o laboratório cheio, as capturas vão para o Depósito."
	elseif source == "capture_depot" then
		titleText = "O slime foi para o Depósito"
		bodyText = `Seu laboratório está cheio ({used}/{max}), então a captura foi guardada no Depósito ({depotUsed}/{depotMax}). `
			.. "Do Depósito dá para trazer de volta, vender ou soltar."
	else
		titleText = "Laboratório e Depósito cheios"
		bodyText =
			`Laboratório {used}/{max} · Depósito {depotUsed}/{depotMax}. Libere espaço para continuar capturando.`
	end
	local title = Ui.paragraph(frame, titleText, 18, Color3.fromRGB(255, 120, 110))
	title.Font = Enum.Font.GothamBold
	title.LayoutOrder = 1
	title.ZIndex = 62
	local text = Ui.paragraph(frame, bodyText, 14, Ui.COLORS.muted)
	text.LayoutOrder = 2
	text.ZIndex = 62
	local half = UDim2.new(0.5, -3, 1, 0)
	local rowA = Ui.row(frame, 3, 40)
	Ui.button(rowA, "💰 Vender ao NPC", "primary", half, function()
		close()
		actions.openPanel("venda")
	end).ZIndex =
		62
	Ui.button(rowA, "🗑 Soltar", "danger", half, function()
		close()
		StoragePanel.setMode("excluir")
		actions.openPanel("armazem")
	end).ZIndex =
		62
	local rowB = Ui.row(frame, 4, 40)
	Ui.button(rowB, "📦 Guardar no Depósito", "normal", half, function()
		close()
		StoragePanel.setMode("guardar")
		actions.openPanel("armazem")
	end).ZIndex =
		62
	Ui.button(rowB, "➕ Aumentar espaço", "premium", half, function()
		close()
		actions.openPanel("melhorias")
	end).ZIndex =
		62
	-- Rodada 17: atalho para fundir repetidos (libera vaga e sobe estrela).
	local rowF = Ui.row(frame, 5, 40)
	Ui.button(rowF, "⭐ Fundir repetidos", "normal", UDim2.fromScale(1, 1), function()
		close()
		actions.openPanel("fusao")
	end).ZIndex =
		62
	local note = Ui.paragraph(
		frame,
		"Mais espaço: cada nível dá +1 vaga (até +40), e a melhoria Armazém Ampliado (moedas) dá +5 por nível. "
			.. "Favoritos, cadeados e o time nunca são vendidos nem soltos.",
		12,
		Ui.COLORS.muted
	)
	note.LayoutOrder = 6
	note.ZIndex = 62
	local rowC = Ui.row(frame, 7, 34)
	Ui.button(rowC, "Fechar", "normal", UDim2.fromScale(1, 1), close).ZIndex = 62
	modal.Visible = true
end

-- Rodada 17: chamado a cada estado novo. Mostra o lembrete "quase cheio" uma
-- vez por sessão (o contador do HUD já fica amarelo; isto explica o que fazer).
function FullStorage.watch(state: any)
	if nearNoticeShown or savedActions == nil or modal == nil or modal.Visible then
		return
	end
	local info = storageOf(state)
	if info.state ~= "near" then
		return
	end
	nearNoticeShown = true
	show({
		source = "near",
		used = info.used,
		max = info.max,
	}, savedActions)
end

function FullStorage.mount(gui: ScreenGui, remote: RemoteEvent, actions: any)
	savedActions = actions
	local back = Ui.frame(gui, "LaboratorioCheio", Color3.new(0, 0, 0))
	back.BackgroundTransparency = 0.45
	back.Size = UDim2.fromScale(1, 1)
	back.ZIndex = 60
	back.Visible = false
	back.Active = true
	modal = back
	local box = Ui.frame(back, "Dialogo", Ui.COLORS.panel)
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.fromScale(0.5, 0.5)
	box.Size = UDim2.fromOffset(420, 0)
	box.AutomaticSize = Enum.AutomaticSize.Y
	box.ZIndex = 61
	Ui.corner(box, 12)
	Ui.padding(box, 16)
	Ui.list(box, 10)
	dialog = box
	remote.OnClientEvent:Connect(function(payload: any)
		if type(payload) ~= "table" then
			return
		end
		-- Captura que foi para o Depósito: a janela só na 1ª vez da sessão.
		if payload.source == "capture_depot" then
			if depotNoticeShown then
				return
			end
			depotNoticeShown = true
		end
		show(payload, actions)
	end)
	local _ = ReplicatedStorage
end

return FullStorage
