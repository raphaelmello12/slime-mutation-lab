--!strict

-- Rodada 13: NPC "Vendedor de Cargas" (cargas com MOEDAS). Fica no laboratório,
-- perto do spawn, e ao lado de cada ponto de viagem. O prompt abre o painel
-- "cargas" no cliente (atributo "Painel", como os outros NPCs). A compra é
-- validada no servidor (BattleService, remote BuyCharge).

local Build = require(script.Parent.Build)

local ChargeVendor = {}

local COAT = Color3.fromRGB(60, 140, 200)
local SIGN = Color3.fromRGB(255, 220, 110)

local function ball(parent: Instance, name: string, size: number, at: Vector3, color: Color3): Part
	local part = Build.decor(
		Build.block(
			parent,
			name,
			Vector3.new(size, size, size),
			CFrame.new(at),
			color,
			Enum.Material.SmoothPlastic
		)
	) :: Part
	part.Shape = Enum.PartType.Ball
	return part
end

-- Monta o vendedor em `at` (chão), de frente (balcão e rosto) para `faceTo`.
-- Devolve o modelo.
function ChargeVendor.build(parent: Instance, at: Vector3, faceTo: Vector3?): Model
	local model = Instance.new("Model")
	model.Name = "VendedorDeCargas"
	model:SetAttribute("Painel", "cargas")
	local counter = Build.block(
		model,
		"Balcao",
		Vector3.new(5, 2.4, 2),
		CFrame.new(at + Vector3.new(0, 1.2, -1.6)),
		Color3.fromRGB(70, 90, 130),
		Enum.Material.SmoothPlastic
	)
	Build.decor(
		Build.block(
			model,
			"Corpo",
			Vector3.new(2, 2.6, 1.4),
			CFrame.new(at + Vector3.new(0, 2.6, 0.4)),
			COAT,
			Enum.Material.SmoothPlastic
		)
	)
	ball(model, "Cabeca", 1.7, at + Vector3.new(0, 4.6, 0.4), Color3.fromRGB(255, 214, 170))
	for _, side in { -0.35, 0.35 } do
		ball(model, "Olho", 0.25, at + Vector3.new(side, 4.75, -0.4), Color3.fromRGB(30, 30, 40))
	end
	-- Cargas em cima do balcão: azul (Básica), verde (Boa).
	for index, color in { Color3.fromRGB(110, 220, 255), Color3.fromRGB(120, 230, 140) } do
		local can = Build.decor(
			Build.block(
				model,
				"Carga",
				Vector3.new(0.7, 1.1, 0.7),
				CFrame.new(at + Vector3.new(-1.6 + index * 0.9, 3, -1.6)),
				color,
				Enum.Material.Neon
			)
		)
		can.Transparency = 0.15
	end
	local sign = Build.billboard(
		model,
		"PlacaCargas",
		at + Vector3.new(0, 7.2, 0),
		UDim2.fromOffset(240, 52),
		SIGN,
		120
	)
	sign.Text = "💰 Cargas (moedas)"
	local sub = Build.billboard(
		model,
		"PlacaCargasPreco",
		at + Vector3.new(0, 6, 0),
		UDim2.fromOffset(240, 26),
		Color3.fromRGB(235, 240, 255),
		60
	)
	sub.Text = "x1 · x10 · x50 com desconto"
	local prompt = Build.prompt(counter, "Comprar cargas", "Vendedor de Cargas", "cargas")
	prompt.MaxActivationDistance = 8
	-- Frente do modelo = −Z; gira para olhar `faceTo` (só no plano).
	if faceTo ~= nil then
		local target = Vector3.new(faceTo.X, at.Y, faceTo.Z)
		if (target - at).Magnitude > 0.1 then
			model.WorldPivot = CFrame.new(at)
			model:PivotTo(CFrame.lookAt(at, target))
		end
	end
	model.Parent = parent
	return model
end

return ChargeVendor
