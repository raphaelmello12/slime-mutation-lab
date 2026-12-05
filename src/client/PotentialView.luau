--!strict

-- Rodada 6: exibição do Potencial (IV). Nota geral (F…S+) e os 6 atributos com
-- valor efetivo e barra de IV. Usado na Bolsa, Estação de Treino, Fusão, Trocas
-- e Slimedex. Os números vêm prontos do snapshot do servidor.

local Ui = require(script.Parent:WaitForChild("Ui")) :: any
local Locale = require(
	game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Locale")
) :: any

local PotentialView = {}

local SHORT: { [string]: string } = {
	hp = "VID",
	atk = "ATQ",
	def = "DEF",
	spAtk = "PEL",
	spDef = "REL",
	spd = "VEL",
}
local ORDER = { "hp", "atk", "def", "spAtk", "spDef", "spd" }

local function ivColor(iv: number): Color3
	if iv >= 100 then
		return Color3.fromRGB(255, 96, 160)
	elseif iv > 90 then
		return Color3.fromRGB(255, 196, 60)
	elseif iv >= 70 then
		return Color3.fromRGB(176, 112, 232)
	elseif iv >= 45 then
		return Color3.fromRGB(80, 160, 240)
	end
	return Color3.fromRGB(150, 160, 176)
end
PotentialView.ivColor = ivColor

-- Selo da nota (ex.: "A"). Devolve o TextLabel.
function PotentialView.badge(parent: Instance, grade: string?, color: any, size: UDim2?): TextLabel
	local label = Ui.label(parent, tostring(grade or "?"), 13, Color3.new(0.08, 0.08, 0.1))
	label.Name = "Nota"
	label.Font = Enum.Font.GothamBlack
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.BackgroundTransparency = 0
	label.BackgroundColor3 = Ui.colorFrom(color, Color3.fromRGB(200, 200, 200))
	label.Size = size or UDim2.fromOffset(28, 20)
	Ui.corner(label, 6)
	return label
end

-- Texto curto: "A · VID 62 ATQ 48 ..." (para linhas compactas).
function PotentialView.short(ivs: any, grade: string?): string
	if type(ivs) ~= "table" then
		return ""
	end
	local parts = { `{Locale.t("iv.grade")} {tostring(grade or "?")}` }
	for _, stat in ORDER do
		table.insert(parts, `{SHORT[stat]} {tostring(ivs[stat] or 0)}%`)
	end
	return table.concat(parts, " · ")
end

-- Bloco completo. `compare` (opcional): IVs de outro slime para marcar o que muda.
function PotentialView.block(parent: Instance, potential: any, order: number, compare: any?): Frame?
	if type(potential) ~= "table" then
		return nil
	end
	local card = Ui.card(parent, "Potencial", order)
	local head = Ui.frame(card, "Cabecalho")
	head.LayoutOrder = 0
	head.Size = UDim2.new(1, 0, 0, 26)
	local badge =
		PotentialView.badge(head, potential.grade, potential.gradeColor, UDim2.fromOffset(40, 26))
	badge.TextSize = 16
	local title = Ui.label(
		head,
		Locale.t("iv.title", { avg = tostring(potential.average or 0) }),
		14,
		Ui.COLORS.ink
	)
	title.Font = Enum.Font.GothamBold
	title.Position = UDim2.fromOffset(48, 0)
	title.Size = UDim2.new(1, -48, 1, 0)

	for index, row in potential.stats or {} do
		local line = Ui.frame(card, row.id)
		line.LayoutOrder = index
		line.Size = UDim2.new(1, 0, 0, 22)
		local name = Ui.label(line, `{row.name}`, 12, Ui.COLORS.muted)
		name.Size = UDim2.fromScale(0.42, 1)
		name.TextTruncate = Enum.TextTruncate.AtEnd
		local value = Ui.label(line, tostring(row.value), 13, Ui.COLORS.ink)
		value.Font = Enum.Font.GothamBold
		value.Position = UDim2.fromScale(0.42, 0)
		value.Size = UDim2.fromScale(0.14, 1)
		local track = Ui.frame(line, "Barra", Ui.COLORS.header)
		track.Position = UDim2.new(0.57, 0, 0.5, -5)
		track.Size = UDim2.new(0.28, 0, 0, 10)
		Ui.corner(track, 5)
		local iv = tonumber(row.iv) or 0
		local fill = Ui.frame(track, "Valor", ivColor(iv))
		fill.Size = UDim2.fromScale(math.clamp(iv / 100, 0.02, 1), 1)
		Ui.corner(fill, 5)
		local text = `{iv}%`
		if
			type(compare) == "table"
			and type(compare[row.id]) == "number"
			and compare[row.id] > iv
		then
			text ..= ` → {compare[row.id]}%`
		end
		local percent = Ui.label(line, text, 12, ivColor(iv))
		percent.Font = Enum.Font.GothamBold
		percent.TextXAlignment = Enum.TextXAlignment.Right
		percent.Position = UDim2.fromScale(0.85, 0)
		percent.Size = UDim2.fromScale(0.15, 1)
	end
	return card
end

return PotentialView
