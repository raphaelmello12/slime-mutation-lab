--!strict

-- Rodada 8: trajes do personagem (Config/CatalogOutfits). Cada cliente desenha os
-- trajes de TODOS os jogadores a partir do atributo "Traje" (ids separados por
-- vírgula, gravado pelo CosmeticShopService), como os acompanhantes. São peças
-- soldadas por cima do avatar (nada do catálogo do Roblox). Só visual.
-- Também monta as prévias do Ateliê (personagem e pistola) num ViewportFrame.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CosmeticShop = require(Shared:WaitForChild("CosmeticShop")) :: any
local CosmeticAnchors = require(Shared:WaitForChild("CosmeticAnchors")) :: any
local GunSkin = require(Shared:WaitForChild("GunSkin")) :: any

local OutfitVisual = {}

local FOLDER_NAME = "TrajeCosmetico"
local GUN_NAME = "Pistola de Vácuo"

local config: any = nil
local function getConfig(): any
	if config == nil then
		config = require(Shared:WaitForChild("Config")) :: any
	end
	return config
end

local function rgb(list: any): Color3
	if type(list) ~= "table" then
		return Color3.new(1, 1, 1)
	end
	return Color3.fromRGB(list[1] or 255, list[2] or 255, list[3] or 255)
end

local function material(name: any): Enum.Material
	if type(name) == "string" then
		local ok, value = pcall(function()
			return (Enum.Material :: any)[name]
		end)
		if ok and value ~= nil then
			return value
		end
	end
	return Enum.Material.SmoothPlastic
end

local function newPart(className: string, parent: Instance): BasePart
	local piece = Instance.new(className) :: BasePart
	piece.Anchored = false
	piece.CanCollide = false
	piece.CanQuery = false
	piece.CanTouch = false
	piece.Massless = true
	piece.CastShadow = false
	piece.TopSurface = Enum.SurfaceType.Smooth
	piece.BottomSurface = Enum.SurfaceType.Smooth
	piece.Parent = parent
	return piece
end

-- Uma peça de traje soldada na parte do corpo.
local function addPiece(folder: Instance, bodyPart: BasePart, spec: any, placed: any)
	local size = placed.size
	local offset = placed.offset
	local rot = spec.rot or { 0, 0, 0 }
	local at = bodyPart.CFrame
		* CFrame.new(offset[1], offset[2], offset[3])
		* CFrame.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3]))
	local piece: BasePart
	local shape = spec.shape
	if shape == "Wedge" then
		piece = newPart("WedgePart", folder)
		piece.Size = Vector3.new(size[1], size[2], size[3])
		piece.CFrame = at
	else
		local part = newPart("Part", folder) :: Part
		if shape == "Ball" and #size == 1 then
			part.Shape = Enum.PartType.Ball
			part.Size = Vector3.one * size[1]
			part.CFrame = at
		elseif shape == "VCylinder" then
			part.Shape = Enum.PartType.Cylinder
			part.Size = Vector3.new(size[2], size[1], size[3])
			part.CFrame = at * CFrame.Angles(0, 0, math.rad(90))
		elseif shape == "ZCylinder" then
			part.Shape = Enum.PartType.Cylinder
			part.Size = Vector3.new(size[3], size[1], size[2])
			part.CFrame = at * CFrame.Angles(0, math.rad(90), 0)
		elseif shape == "Ellipsoid" or shape == "Ball" then
			part.Size = Vector3.new(size[1], size[2] or size[1], size[3] or size[1])
			part.CFrame = at
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = part
		else
			part.Size = Vector3.new(size[1], size[2], size[3])
			part.CFrame = at
		end
		piece = part
	end
	piece.Name = "PecaTraje"
	piece.Color = rgb(spec.color)
	piece.Material = material(spec.material)
	piece.Transparency = if type(spec.transparency) == "number" then spec.transparency else 0
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = bodyPart
	weld.Part1 = piece
	weld.Parent = piece
end

-- Veste `ids` no personagem (tira o traje anterior). Pistola não entra aqui.
function OutfitVisual.dress(character: Model, ids: { string })
	local old = character:FindFirstChild(FOLDER_NAME)
	if old ~= nil then
		old:Destroy()
	end
	if #ids == 0 then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local rig = if humanoid ~= nil and humanoid.RigType == Enum.HumanoidRigType.R6
		then "R6"
		else "R15"
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	local cfg = getConfig()
	for _, id in ids do
		local item = cfg.cosmeticsById[id]
		if item ~= nil and item.kind == "traje" and item.slot ~= "pistola" then
			for _, spec in item.parts or {} do
				local region = CosmeticAnchors.REGIONS[spec.at]
				local partName = if region == nil
					then nil
					elseif rig == "R6" then region.R6
					else region.R15
				local bodyPart = if partName ~= nil then character:FindFirstChild(partName) else nil
				if bodyPart ~= nil and bodyPart:IsA("BasePart") then
					local size = bodyPart.Size
					local placed =
						CosmeticAnchors.outfitPlace(spec, rig, { size.X, size.Y, size.Z })
					if placed ~= nil then
						addPiece(folder, bodyPart, spec, placed)
					end
				end
			end
		end
	end
	folder.Parent = character
end

-- Jogadores ------------------------------------------------------------------------

local watched: { [Player]: { RBXScriptConnection } } = {}

local function redress(player: Player)
	local character = player.Character
	if character == nil then
		return
	end
	local ids = CosmeticShop.parseOutfit(getConfig(), player:GetAttribute("Traje"))
	-- Espera o corpo existir (R15 monta as partes aos poucos).
	if character:FindFirstChild("Head") == nil then
		character:WaitForChild("Head", 5)
	end
	if player.Character ~= character then
		return
	end
	OutfitVisual.dress(character, ids)
end

local function watch(player: Player)
	if watched[player] ~= nil then
		return
	end
	local list: { RBXScriptConnection } = {}
	watched[player] = list
	table.insert(
		list,
		player:GetAttributeChangedSignal("Traje"):Connect(function()
			task.spawn(redress, player)
		end)
	)
	table.insert(
		list,
		player.CharacterAdded:Connect(function()
			task.delay(0.5, redress, player)
		end)
	)
	-- A aparência do avatar muda o tamanho das partes: veste de novo.
	table.insert(
		list,
		player.CharacterAppearanceLoaded:Connect(function()
			task.spawn(redress, player)
		end)
	)
	task.spawn(redress, player)
end

function OutfitVisual.start()
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(player)
		for _, connection in watched[player] or {} do
			connection:Disconnect()
		end
		watched[player] = nil
	end)
end

-- Prévias do Ateliê ------------------------------------------------------------------

local function viewport(parent: GuiObject, size: UDim2): (ViewportFrame, WorldModel)
	local frame = Instance.new("ViewportFrame")
	frame.Name = "PreviaTraje"
	frame.Size = size
	frame.BackgroundColor3 = Color3.fromRGB(40, 44, 62)
	frame.BorderSizePixel = 0
	frame.Ambient = Color3.fromRGB(200, 200, 210)
	frame.LightColor = Color3.fromRGB(255, 255, 255)
	frame.LightDirection = Vector3.new(-0.4, -1, -0.6)
	frame.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = frame
	local world = Instance.new("WorldModel")
	world.Parent = frame
	return frame, world
end

-- Cópia do personagem local vestindo `ids` (prova antes de comprar).
function OutfitVisual.portrait(parent: GuiObject, ids: { string }, size: UDim2): ViewportFrame
	local frame, world = viewport(parent, size)
	local character = Players.LocalPlayer.Character
	if character == nil then
		return frame
	end
	local archivable = character.Archivable
	character.Archivable = true
	local clone = character:Clone()
	character.Archivable = archivable
	if clone == nil then
		return frame
	end
	for _, child in clone:GetDescendants() do
		if child:IsA("BaseScript") or child:IsA("Sound") or child:IsA("Tool") then
			child:Destroy()
		elseif child:IsA("BasePart") then
			child.Anchored = child.Name == "HumanoidRootPart"
		end
	end
	local root = clone:FindFirstChild("HumanoidRootPart")
	clone:PivotTo(CFrame.new())
	clone.Parent = world
	OutfitVisual.dress(clone, ids)
	local height = if root ~= nil and root:IsA("BasePart") then root.Size.Y else 2
	local camera = Instance.new("Camera")
	camera.FieldOfView = 40
	camera.CFrame = CFrame.lookAt(Vector3.new(3, 1.2, -8.5), Vector3.new(0, height * 0.15, 0))
	camera.Parent = frame
	frame.CurrentCamera = camera
	return frame
end

-- Pistola de Vácuo com a skin `skinId` (cópia local da Tool da mochila).
function OutfitVisual.gunPortrait(parent: GuiObject, skinId: string?, size: UDim2): ViewportFrame
	local frame, world = viewport(parent, size)
	local player = Players.LocalPlayer
	local source: Instance? = nil
	for _, container in { player:FindFirstChild("Backpack"), player.Character } do
		local found = if container ~= nil then container:FindFirstChild(GUN_NAME) else nil
		if found ~= nil then
			source = found
			break
		end
	end
	if source == nil then
		return frame
	end
	local archivable = source.Archivable
	source.Archivable = true
	local tool = source:Clone()
	source.Archivable = archivable
	local model = Instance.new("Model")
	for _, child in tool:GetChildren() do
		if child:IsA("BasePart") then
			child.Anchored = true
		end
		child.Parent = model
	end
	-- GunSkin pinta pelos nomes; o Model faz o papel da Tool.
	local cfg = getConfig()
	local item = if skinId ~= nil then cfg.cosmeticsById[skinId] else nil
	model:SetAttribute("SkinPistola", "?")
	GunSkin.apply(model, if item ~= nil then item.skin else nil, skinId or "")
	local handle = model:FindFirstChild("Handle")
	if handle ~= nil and handle:IsA("BasePart") then
		model.PrimaryPart = handle
		model:PivotTo(CFrame.new())
	end
	model.Parent = world
	local camera = Instance.new("Camera")
	camera.FieldOfView = 40
	camera.CFrame = CFrame.lookAt(Vector3.new(3.2, 1.6, 1.2), Vector3.new(0, 0.1, -0.2))
	camera.Parent = frame
	frame.CurrentCamera = camera
	return frame
end

return OutfitVisual
