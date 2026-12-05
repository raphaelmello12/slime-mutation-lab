--!strict

-- Frascos de vidro na prateleira. O slime capturado fica dentro.
-- A aura, se houver, é pendurada no corpo do slime.

local Workspace = game:GetService("Workspace")

local function requireSibling(name: string): any
	local child = script.Parent:WaitForChild(name)
	if not child:IsA("ModuleScript") then
		error(name)
	end
	return require(child)
end

local AuraVisual = requireSibling("AuraVisual")

local Showcase = {}

local function colorFrom(channels: any): Color3
	if type(channels) ~= "table" then
		return Color3.fromRGB(126, 224, 164)
	end
	return Color3.fromRGB(
		tonumber(channels[1]) or 126,
		tonumber(channels[2]) or 224,
		tonumber(channels[3]) or 164
	)
end

local function ensureFolder(): Folder
	local existing = Workspace:FindFirstChild("LabShowcase")
	if existing ~= nil and existing:IsA("Folder") then
		return existing
	end
	if existing ~= nil then
		existing:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "LabShowcase"
	folder.Parent = Workspace
	return folder
end

local function flask(parent: Instance, cf: CFrame, slot: any, aurasById: any)
	local model = Instance.new("Model")
	model.Name = `Frasco_{slot.slot or 0}`

	local glass = Instance.new("Part")
	glass.Name = "Vidro"
	glass.Size = Vector3.new(1.35, 2.15, 1.35)
	glass.Material = Enum.Material.Glass
	glass.Transparency = if slot.empty == true then 0.72 else 0.4
	glass.Color = Color3.fromRGB(206, 228, 236)
	glass.Anchored = true
	glass.CanCollide = false
	glass.CFrame = cf
	glass.Parent = model

	local cork = Instance.new("Part")
	cork.Name = "Rolha"
	cork.Size = Vector3.new(0.72, 0.22, 0.72)
	cork.Color = Color3.fromRGB(122, 78, 46)
	cork.Material = Enum.Material.Wood
	cork.Anchored = true
	cork.CanCollide = false
	cork.CFrame = cf * CFrame.new(0, 1.15, 0)
	cork.Parent = model

	local title = if slot.empty == true then "Vazio" else tostring(slot.displayName or "Slime")
	if type(slot.auraName) == "string" and slot.auraName ~= "" then
		title ..= ` · {slot.auraName}`
	end

	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(140, 36)
	billboard.StudsOffset = Vector3.new(0, 1.7, 0)
	billboard.AlwaysOnTop = true
	billboard.Parent = glass

	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.Font = Enum.Font.GothamMedium
	text.TextSize = 14
	text.TextColor3 = Color3.fromRGB(236, 240, 248)
	text.Text = title
	text.Parent = billboard

	if slot.empty ~= true then
		local blob = Instance.new("Part")
		blob.Name = "Slime"
		blob.Shape = Enum.PartType.Ball
		blob.Size = Vector3.new(0.85, 0.85, 0.85)
		blob.Color = colorFrom(slot.rarityColor)
		blob.Material = Enum.Material.SmoothPlastic
		blob.Anchored = true
		blob.CanCollide = false
		blob.CFrame = cf * CFrame.new(0, -0.35, 0)
		blob.Parent = model
		local auraId = slot.auraId
		if type(auraId) == "string" then
			AuraVisual.attach(blob, auraId, aurasById)
		end
	end

	model.Parent = parent
end

function Showcase.render(state: any, aurasById: any)
	local folder = ensureFolder()
	folder:ClearAllChildren()

	local bench = Instance.new("Part")
	bench.Name = "Bancada"
	bench.Anchored = true
	bench.CanCollide = true
	bench.Size = Vector3.new(16, 0.4, 3)
	bench.Color = Color3.fromRGB(36, 40, 52)
	bench.CFrame = CFrame.new(0, 0.7, -14)
	bench.Parent = folder

	local shelf = if type(state) == "table" then state.shelf else nil
	if type(shelf) ~= "table" then
		return
	end
	local count = #shelf
	for index, slot in shelf do
		if type(slot) == "table" then
			local x = (index - (count + 1) / 2) * 2.3
			flask(folder, CFrame.new(x, 1.9, -14), slot, aurasById)
		end
	end
end

return Showcase
