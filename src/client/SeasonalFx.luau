--!strict

-- Rodada 7: efeitos do evento sazonal no cliente.
--   * Neve leve em volta da câmera enquanto ReplicatedStorage.EventoSazonal ~= ""
--     (a Nevasca, evento global, põe a neve forte por cima pelo EventFx).
--   * Enfeites comprados na Loja de Natal, só no laboratório DESTE jogador
--     (cada um vê os seus; são do perfil: state.seasonal.decor).
-- Respeita "gráficos leves" (sem neve leve).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local SettingsPanel = require(script.Parent:WaitForChild("SettingsPanel")) :: any

local SeasonalFx = {}

local snowFolder: Folder? = nil
local decorFolder: Folder? = nil
local decorKey = ""

local RED = Color3.fromRGB(200, 40, 50)
local GREEN = Color3.fromRGB(40, 140, 70)
local GOLD = Color3.fromRGB(255, 210, 70)
local SNOW = Color3.fromRGB(245, 248, 255)

local function cameraPosition(): Vector3
	local camera = Workspace.CurrentCamera
	return if camera ~= nil then camera.CFrame.Position else Vector3.zero
end

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material,
	shape: Enum.PartType?
): Part
	local item = Instance.new("Part")
	item.Name = name
	item.Anchored = true
	item.CanCollide = false
	item.CanQuery = false
	item.CanTouch = false
	item.Size = size
	item.CFrame = cframe
	item.Color = color
	item.Material = material
	if shape ~= nil then
		item.Shape = shape
	end
	item.Parent = parent
	return item
end

local function setSnow(on: boolean)
	if on and snowFolder == nil then
		local folder = Instance.new("Folder")
		folder.Name = "NeveSazonal"
		local holder =
			part(folder, "Neve", Vector3.new(100, 1, 100), CFrame.new(), SNOW, Enum.Material.Air)
		holder.Transparency = 1
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		emitter.Rate = 35
		emitter.Lifetime = NumberRange.new(6, 9)
		emitter.Speed = NumberRange.new(3, 5)
		emitter.EmissionDirection = Enum.NormalId.Bottom
		emitter.Size = NumberSequence.new(0.3)
		emitter.Parent = holder
		folder.Parent = Workspace
		snowFolder = folder
		task.spawn(function()
			while holder.Parent ~= nil do
				holder.CFrame = CFrame.new(cameraPosition() + Vector3.new(0, 35, 0))
				task.wait(0.25)
			end
		end)
	elseif not on and snowFolder ~= nil then
		(snowFolder :: Folder):Destroy()
		snowFolder = nil
	end
end

-- Enfeites do laboratório (posições livres do lab: cantos da frente e parede do fundo).
local BUILDERS: { [string]: (Folder) -> () } = {
	arvore_lab = function(folder: Folder)
		local at = Vector3.new(-18, 0.1, 17)
		part(
			folder,
			"Tronco",
			Vector3.new(0.8, 1.2, 0.8),
			CFrame.new(at + Vector3.new(0, 0.6, 0)),
			Color3.fromRGB(100, 70, 50),
			Enum.Material.Wood
		)
		for tier = 0, 2 do
			part(
				folder,
				"Arvore",
				Vector3.new(1.4, 3.6 - tier, 3.6 - tier),
				CFrame.new(at + Vector3.new(0, 1.8 + tier * 1.2, 0))
					* CFrame.Angles(0, 0, math.rad(90)),
				GREEN,
				Enum.Material.Grass,
				Enum.PartType.Cylinder
			)
		end
		local star = part(
			folder,
			"Estrela",
			Vector3.new(0.7, 0.7, 0.7),
			CFrame.new(at + Vector3.new(0, 5, 0)),
			GOLD,
			Enum.Material.Neon,
			Enum.PartType.Ball
		)
		local light = Instance.new("PointLight")
		light.Color = GOLD
		light.Range = 8
		light.Parent = star
	end,
	boneco_neve_lab = function(folder: Folder)
		local at = Vector3.new(18, 0.1, 17)
		part(
			folder,
			"Corpo",
			Vector3.new(2.4, 2.4, 2.4),
			CFrame.new(at + Vector3.new(0, 1.2, 0)),
			SNOW,
			Enum.Material.Snow,
			Enum.PartType.Ball
		)
		part(
			folder,
			"Cabeca",
			Vector3.new(1.6, 1.6, 1.6),
			CFrame.new(at + Vector3.new(0, 3, 0)),
			SNOW,
			Enum.Material.Snow,
			Enum.PartType.Ball
		)
		part(
			folder,
			"Nariz",
			Vector3.new(0.2, 0.2, 0.6),
			CFrame.new(at + Vector3.new(0, 3, -0.85)),
			Color3.fromRGB(255, 140, 40),
			Enum.Material.SmoothPlastic
		)
		part(
			folder,
			"Chapeu",
			Vector3.new(1.1, 0.9, 1.1),
			CFrame.new(at + Vector3.new(0, 4.1, 0)),
			Color3.fromRGB(30, 30, 36),
			Enum.Material.Fabric
		)
	end,
	presentes_lab = function(folder: Folder)
		local colors = { RED, GREEN, GOLD }
		for index = 1, 4 do
			local size = 0.9 + (index % 2) * 0.4
			part(
				folder,
				"Presente",
				Vector3.new(size, size, size),
				CFrame.new(-15 + index * 0.9, 0.1 + size / 2, 19 - (index % 2) * 1.1)
					* CFrame.Angles(0, index, 0),
				colors[(index % #colors) + 1],
				Enum.Material.SmoothPlastic
			)
		end
	end,
	guirlanda_lab = function(folder: Folder)
		for index = 1, 12 do
			local angle = index / 12 * math.pi * 2
			part(
				folder,
				"Guirlanda",
				Vector3.new(0.6, 0.6, 0.6),
				CFrame.new(math.cos(angle) * 1.6, 9 + math.sin(angle) * 1.6, -21.4),
				if index % 3 == 0 then RED else GREEN,
				if index % 3 == 0 then Enum.Material.Neon else Enum.Material.Grass,
				Enum.PartType.Ball
			)
		end
	end,
	luzes_lab = function(folder: Folder)
		local colors = { RED, GREEN, GOLD, Color3.fromRGB(80, 160, 255) }
		for index = 0, 15 do
			part(
				folder,
				"Luzinha",
				Vector3.new(0.5, 0.5, 0.5),
				CFrame.new(-20 + index * (40 / 15), 10.6 - (index % 2) * 0.4, -21.3),
				colors[(index % #colors) + 1],
				Enum.Material.Neon,
				Enum.PartType.Ball
			)
		end
	end,
}

local function setDecor(decor: { [string]: boolean }?)
	local ids: { string } = {}
	for id, owned in decor or {} do
		if owned == true and BUILDERS[id] ~= nil then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	local key = table.concat(ids, ",")
	if key == decorKey then
		return
	end
	decorKey = key
	if decorFolder ~= nil then
		(decorFolder :: Folder):Destroy()
		decorFolder = nil
	end
	if #ids == 0 then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "EnfeitesNatal"
	for _, id in ids do
		BUILDERS[id](folder)
	end
	folder.Parent = Workspace
	decorFolder = folder
end

local function activeId(): string
	local value = ReplicatedStorage:GetAttribute("EventoSazonal")
	return if type(value) == "string" then value else ""
end

-- Chamado a cada snapshot.
function SeasonalFx.render(state: any)
	local on = activeId() ~= ""
	setSnow(on and not SettingsPanel.isLow())
	local view = if on and type(state) == "table" then state.seasonal else nil
	setDecor(if type(view) == "table" then view.decor else nil)
end

function SeasonalFx.start()
	ReplicatedStorage:GetAttributeChangedSignal("EventoSazonal"):Connect(function()
		SeasonalFx.render(nil)
	end)
end

return SeasonalFx
