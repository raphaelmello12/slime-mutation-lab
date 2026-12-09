--!strict

-- Rodada 7: painel Viagem (mapa 5x maior). Lista os pontos de viagem: os já
-- descobertos viajam na hora; os outros mostram como destravar. O servidor
-- confere tudo (descoberta, nível da zona, luta e recarga).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent:WaitForChild("Ui")) :: any
local Locale = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Locale")) :: any

local TravelPanel = {}

function TravelPanel.render(body: Instance, state: any, actions: any)
	Ui.paragraph(
		body,
		"Chegue perto da pedra de viagem de cada bioma para destravar o ponto. Depois é só viajar daqui, de qualquer lugar (fora de luta). Segure Shift (ou toque em Correr) para correr.",
		12,
		Ui.COLORS.muted
	).LayoutOrder =
		0
	local card = Ui.card(body, "Pontos", 1)
	for index, row in state.travel or {} do
		local line = Ui.row(card, index, 32)
		local text = `✈ {tostring(row.name)}`
		-- Rodada 12: o nível vem primeiro (cadeado), depois a descoberta.
		if row.levelOk ~= true then
			text = `🔒 {tostring(row.name)} · Nível {tostring(row.requiredLevel)} necessário`
		elseif row.discovered ~= true then
			text ..= ` · {Locale.t("travel.locked")}`
		end
		local label = Ui.label(
			line,
			text,
			14,
			if row.levelOk ~= true
				then Color3.fromRGB(255, 130, 120)
				elseif row.discovered == true then Ui.COLORS.ink
				else Ui.COLORS.muted
		)
		label.Size = UDim2.new(1, -110, 1, 0)
		local ready = row.discovered == true and row.levelOk == true
		local button = Ui.button(
			line,
			Locale.t("travel.go"),
			if ready then "primary" else "disabled",
			UDim2.fromOffset(100, 30),
			function()
				if ready then
					actions.travel(tostring(row.id))
				end
			end
		)
		button.AnchorPoint = Vector2.new(1, 0.5)
		button.Position = UDim2.fromScale(1, 0.5)
	end
end

return TravelPanel
