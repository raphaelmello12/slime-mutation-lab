--!strict

-- Frascos de vidro na prateleira do laboratório, só no cliente de cada jogador.
-- O slime fica dentro do frasco; a aura (Brilho/Prisma), se houver, fica no slime.
-- Só reconstrói quando a prateleira muda, para não piscar a cada segundo de renda.

local Workspace = game:GetService("Workspace")

local Ui = require(script.Parent:WaitForChild("Ui")) :: any
local SlimeVisual = require(script.Parent:WaitForChild("SlimeVisual")) :: any

local Showcase = {}

local FALLBACK_ANCHOR = CFrame.new(0, 4.4, -19.5)
local FLASK_HEIGHT = 2.2
local FLASK_WIDTH = 1.5
local MAX_SPACING = 2.6

local lastSignature = ""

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

-- Devolve a âncora, o comprimento da prateleira e se veio do mapa (false = posição padrão).
local function anchor(): (CFrame, number, boolean)
	local world = Workspace:FindFirstChild("Mundo")
	local lab = if world ~= nil then world:FindFirstChild("Laboratorio") else nil
	local part = if lab ~= nil then lab:FindFirstChild("AncoraPrateleira") else nil
	if part ~= nil and part:IsA("BasePart") then
		local attribute = part:GetAttribute("Comprimento")
		local length: number = if type(attribute) == "number" then attribute else 20
		return part.CFrame, length, true
	end
	return FALLBACK_ANCHOR, 20, false
end

function Showcase.hasAnchor(): boolean
	local _, _, found = anchor()
	return found
end

local function signature(shelf: { any }): string
	local _, _, found = anchor()
	local parts: { string } = { if found then "mapa" else "padrao" }
	for _, slot in shelf do
		if type(slot) == "table" then
			local visual = if type(slot.visual) == "table" then slot.visual else {}
			local cosmetics = if type(visual.cosmetics) == "table" then visual.cosmetics else {}
			table.insert(
				parts,
				`{tostring(slot.uid)}:{tostring(slot.auraId)}:{table.concat(cosmetics, ",")}:{tostring(
					slot.stars
				)}:{tostring(visual.mutationId)}:{tostring(slot.label or slot.displayName)}:{tostring(
					slot.flaskPerMinute
				)}:{tostring(slot.empty)}`
			)
		end
	end
	return table.concat(parts, "|")
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame): Part
	local piece = Instance.new("Part")
	piece.Name = name
	piece.Size = size
	piece.CFrame = cf
	piece.Anchored = true
	piece.CanCollide = false
	piece.CanQuery = false
	piece.CastShadow = false
	piece.TopSurface = Enum.SurfaceType.Smooth
	piece.BottomSurface = Enum.SurfaceType.Smooth
	piece.Parent = parent
	return piece
end

local function flask(parent: Instance, cf: CFrame, slot: any, config: any)
	local model = Instance.new("Model")
	model.Name = `Frasco_{slot.slot or 0}`
	local empty = slot.empty == true

	local glass = part(
		model,
		"Vidro",
		Vector3.new(FLASK_HEIGHT, FLASK_WIDTH, FLASK_WIDTH),
		cf * CFrame.Angles(0, 0, math.rad(90))
	)
	glass.Shape = Enum.PartType.Cylinder
	glass.Material = Enum.Material.Glass
	glass.Color = Color3.fromRGB(206, 236, 244)
	glass.Transparency = if empty then 0.75 else 0.55

	local cork = part(
		model,
		"Rolha",
		Vector3.new(0.3, 0.8, 0.8),
		cf * CFrame.new(0, FLASK_HEIGHT / 2 + 0.12, 0) * CFrame.Angles(0, 0, math.rad(90))
	)
	cork.Shape = Enum.PartType.Cylinder
	cork.Color = Color3.fromRGB(122, 78, 46)
	cork.Material = Enum.Material.Wood

	local title = if empty then "Vazio" else tostring(slot.label or slot.displayName or "Slime")
	if not empty and type(slot.stars) == "number" and slot.stars > 0 then
		title ..= " " .. string.rep("★", slot.stars)
	end
	if type(slot.auraName) == "string" and slot.auraName ~= "" then
		title ..= ` · {slot.auraName}`
	end
	-- Rodada 5: quanto este frasco rende.
	if not empty and type(slot.flaskPerMinute) == "number" then
		title ..= "\n+" .. Ui.formatRate(slot.flaskPerMinute) .. " moedas/min"
	end
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(150, 44)
	billboard.StudsOffset = Vector3.new(0, FLASK_HEIGHT / 2 + 0.8, 0)
	billboard.MaxDistance = 40
	billboard.Parent = glass
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.Font = Enum.Font.GothamBold
	text.TextScaled = true
	text.TextStrokeTransparency = 0.4
	text.TextColor3 = if empty then Ui.COLORS.muted else Ui.colorFrom(slot.rarityColor)
	text.Text = title
	text.AutoLocalize = false
	text.Parent = billboard

	if not empty and type(slot.visual) == "table" then
		-- Slime com cosméticos e auras dentro do frasco, de frente para o laboratório.
		local slime = SlimeVisual.build(slot.visual, config, { scale = 0.85, skipTrail = true })
		slime:PivotTo(
			cf * CFrame.new(0, -FLASK_HEIGHT / 2 + 0.05, 0) * CFrame.Angles(0, math.pi, 0)
		)
		slime.Parent = model
	end
	if type(slot.rarityAuraName) == "string" and slot.rarityAuraName ~= "" then
		text.Text = title .. ` · {slot.rarityAuraName}`
	end

	model.Parent = parent
end

function Showcase.render(state: any, config: any)
	local shelf = if type(state) == "table" then state.shelf else nil
	if type(shelf) ~= "table" then
		return
	end
	local currentSignature = signature(shelf)
	local folder = ensureFolder()
	if currentSignature == lastSignature and #folder:GetChildren() > 0 then
		return
	end
	lastSignature = currentSignature
	folder:ClearAllChildren()

	local base, length = anchor()
	local count = #shelf
	local spacing = math.min(MAX_SPACING, (length - 1) / math.max(count, 1))
	for index, slot in shelf do
		if type(slot) == "table" then
			local x = (index - (count + 1) / 2) * spacing
			flask(folder, base * CFrame.new(x, 0, 0), slot, config)
		end
	end
end

return Showcase
