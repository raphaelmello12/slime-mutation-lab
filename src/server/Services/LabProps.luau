--!strict

-- Rodada 8: construções simples do laboratório (NPC Comprador e Estação de
-- Reroll). Mesmo estilo de peças do Build/WorldService; o prompt abre o painel
-- no cliente pelo atributo "Painel".

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Build = require(script.Parent.Build)
local WorldService = require(script.Parent.WorldService)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldLayout = require(Shared:WaitForChild("WorldLayout")) :: any

local LabProps = {}

local function labFolder(): Instance?
	local folder = WorldService.folder()
	return if folder ~= nil then folder:FindFirstChild("Laboratorio") else nil
end

local function spotOf(key: string): Vector3
	local spot = WorldLayout.lab[key]
	return Vector3.new(spot[1], WorldLayout.groundTop, spot[3])
end

local function ball(
	parent: Instance,
	name: string,
	size: Vector3,
	at: Vector3,
	color: Color3,
	material: Enum.Material
): Part
	local part =
		Build.decor(Build.block(parent, name, size, CFrame.new(at), color, material)) :: Part
	part.Shape = Enum.PartType.Ball
	return part
end

-- NPC "Comprador": boneco de peças com balcão e saco de moedas.
function LabProps.buildBuyer(): Model?
	local lab = labFolder()
	if lab == nil then
		return nil
	end
	local at = spotOf("buyer")
	local model = Instance.new("Model")
	model.Name = "NpcComprador"
	model.Parent = lab
	local counter = Build.block(
		model,
		"Balcao",
		Vector3.new(6, 2.4, 2),
		CFrame.new(at + Vector3.new(0, 1.2, 1.6)),
		Color3.fromRGB(150, 100, 60),
		Enum.Material.Wood
	)
	Build.decor(
		Build.block(
			model,
			"Corpo",
			Vector3.new(2, 2.6, 1.4),
			CFrame.new(at + Vector3.new(0, 2.6, -0.4)),
			Color3.fromRGB(60, 120, 90),
			Enum.Material.SmoothPlastic
		)
	)
	ball(
		model,
		"Cabeca",
		Vector3.new(1.7, 1.7, 1.7),
		at + Vector3.new(0, 4.6, -0.4),
		Color3.fromRGB(255, 214, 170),
		Enum.Material.SmoothPlastic
	)
	Build.decor(
		Build.cylinder(
			model,
			"Chapeu",
			2.2,
			0.8,
			at + Vector3.new(0, 5.3, -0.4),
			Color3.fromRGB(90, 60, 40),
			Enum.Material.SmoothPlastic
		)
	)
	for _, side in { -0.35, 0.35 } do
		ball(
			model,
			"Olho",
			Vector3.new(0.25, 0.25, 0.25),
			at + Vector3.new(side, 4.75, -1.2),
			Color3.fromRGB(30, 30, 40),
			Enum.Material.SmoothPlastic
		)
	end
	ball(
		model,
		"SacoMoedas",
		Vector3.new(1.3, 1.3, 1.3),
		at + Vector3.new(2, 3.1, 1.6),
		Color3.fromRGB(255, 205, 70),
		Enum.Material.Foil
	)
	Build.billboard(
		model,
		"Placa",
		at + Vector3.new(0, 7, 0),
		UDim2.fromOffset(220, 46),
		Color3.fromRGB(255, 220, 120),
		60
	).Text =
		"Comprador de Slimes"
	Build.prompt(counter, "Vender slimes", "Comprador", "venda")
	return model
end

-- Estação de Reroll: pedestal com 3 orbes coloridos.
function LabProps.buildRerollStation(): Model?
	local lab = labFolder()
	if lab == nil then
		return nil
	end
	local at = spotOf("rerollStation")
	local model = Instance.new("Model")
	model.Name = "EstacaoReroll"
	model.Parent = lab
	local base = Build.cylinder(
		model,
		"Pedestal",
		4,
		1.6,
		at,
		Color3.fromRGB(60, 60, 90),
		Enum.Material.Metal
	)
	local colors = {
		Color3.fromRGB(255, 120, 70),
		Color3.fromRGB(80, 160, 255),
		Color3.fromRGB(110, 210, 100),
	}
	for index, color in colors do
		local angle = (index - 1) / #colors * math.pi * 2
		local orb = ball(
			model,
			"Orbe",
			Vector3.new(1, 1, 1),
			at + Vector3.new(math.cos(angle) * 1.2, 2.6, math.sin(angle) * 1.2),
			color,
			Enum.Material.Neon
		)
		orb.Transparency = 0.1
	end
	Build.billboard(
		model,
		"Placa",
		at + Vector3.new(0, 5, 0),
		UDim2.fromOffset(220, 46),
		Color3.fromRGB(200, 180, 255),
		60
	).Text =
		"Reroll de Elemento"
	Build.prompt(base, "Trocar elemento", "Estação de Reroll", "reroll")
	return model
end

return LabProps
