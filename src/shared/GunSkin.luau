--!strict

-- Rodada 8: skin da Pistola de Vácuo (Config/CatalogOutfits, slot "pistola").
-- Recolore as peças da pistola feita pelo LabService (pelo nome de cada peça) e
-- solda as peças de decoração no Handle. Usado no servidor (a Tool replica para
-- todos) e no cliente (prévia do Ateliê numa cópia local). Só visual.

local GunSkin = {}

-- Papel de cada peça da pistola (nomes do LabService.buildGun).
local ROLES: { [string]: string } = {
	Handle = "metal",
	Funil1 = "metal",
	Funil2 = "metal",
	Cabo = "dark",
	Aleta = "dark",
	TampaTanque = "dark",
	Mangueira = "dark",
	Gatilho = "accent",
	Tanque = "accent",
	AroBrilho = "glow",
	FrascoGosma = "glow",
}

local DECOR_NAME = "SkinDecor"

local function rgb(list: any, fallback: Color3): Color3
	if type(list) ~= "table" then
		return fallback
	end
	return Color3.fromRGB(list[1] or 255, list[2] or 255, list[3] or 255)
end

local function material(name: any, fallback: Enum.Material): Enum.Material
	if type(name) == "string" then
		local ok, value = pcall(function()
			return (Enum.Material :: any)[name]
		end)
		if ok and value ~= nil then
			return value
		end
	end
	return fallback
end

-- Guarda a cor/material original na 1ª vez (para voltar ao padrão sem skin).
local function remember(piece: BasePart)
	if piece:GetAttribute("CorOriginal") == nil then
		piece:SetAttribute("CorOriginal", piece.Color)
		piece:SetAttribute("MaterialOriginal", piece.Material.Name)
	end
end

local function restore(piece: BasePart)
	local color = piece:GetAttribute("CorOriginal")
	if typeof(color) == "Color3" then
		piece.Color = color
	end
	local name = piece:GetAttribute("MaterialOriginal")
	if type(name) == "string" then
		piece.Material = material(name, piece.Material)
	end
end

local function addDecor(handle: BasePart, parent: Instance, spec: any)
	local piece: BasePart
	local size = spec.size or { 0.2, 0.2, 0.2 }
	if spec.shape == "Wedge" then
		piece = Instance.new("WedgePart")
		piece.Size = Vector3.new(size[1], size[2], size[3])
	else
		local part = Instance.new("Part")
		if spec.shape == "Ball" then
			part.Shape = Enum.PartType.Ball
			part.Size = Vector3.one * size[1]
		elseif spec.shape == "VCylinder" then
			part.Shape = Enum.PartType.Cylinder
			part.Size = Vector3.new(size[2], size[1], size[3])
		else
			part.Size = Vector3.new(size[1], size[2], size[3] or size[1])
			if spec.shape == "Ellipsoid" then
				local mesh = Instance.new("SpecialMesh")
				mesh.MeshType = Enum.MeshType.Sphere
				mesh.Parent = part
			end
		end
		piece = part
	end
	local offset = spec.offset or { 0, 0, 0 }
	local rot = spec.rot or { 0, 0, 0 }
	local placed = handle.CFrame
		* CFrame.new(offset[1], offset[2], offset[3])
		* CFrame.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3]))
	if spec.shape == "VCylinder" then
		placed *= CFrame.Angles(0, 0, math.rad(90))
	end
	piece.Name = DECOR_NAME
	piece.CFrame = placed
	piece.Color = rgb(spec.color, Color3.new(1, 1, 1))
	piece.Material = material(spec.material, Enum.Material.SmoothPlastic)
	piece.CanCollide = false
	piece.CanQuery = false
	piece.CanTouch = false
	piece.Massless = true
	piece.CastShadow = false
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = piece
	weld.Parent = piece
	piece.Parent = parent
end

-- Aplica a skin (nil = volta ao visual padrão). `skinId` evita refazer a mesma.
function GunSkin.apply(tool: Instance, skin: any?, skinId: string?)
	local wanted = skinId or ""
	if tool:GetAttribute("SkinPistola") == wanted then
		return
	end
	tool:SetAttribute("SkinPistola", wanted)
	for _, child in tool:GetChildren() do
		if child.Name == DECOR_NAME then
			child:Destroy()
		end
	end
	for _, child in tool:GetChildren() do
		local role = ROLES[child.Name]
		if role ~= nil and child:IsA("BasePart") then
			remember(child)
			if skin == nil then
				restore(child)
			else
				child.Color = rgb(skin[role], child.Color)
				if role == "metal" then
					child.Material = material(skin.metalMaterial, Enum.Material.Metal)
				elseif role == "glow" then
					child.Material = Enum.Material.Neon
				end
			end
			local light = child:FindFirstChildWhichIsA("PointLight")
			if light ~= nil then
				light.Color = child.Color
			end
		end
	end
	local handle = tool:FindFirstChild("Handle")
	if skin ~= nil and handle ~= nil and handle:IsA("BasePart") then
		for _, spec in skin.decor or {} do
			addDecor(handle, tool, spec)
		end
	end
end

return GunSkin
