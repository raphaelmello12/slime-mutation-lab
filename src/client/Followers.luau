--!strict

-- Acompanhantes: cada cliente desenha os slimes de TODOS os jogadores a partir do
-- atributo "Acompanhantes" (JSON curto que o servidor grava). Nada de modelo no
-- servidor: leve para a rede e para o servidor.
-- Segue o dono com suavização, pula enquanto anda, respira parado, teleporta se
-- ficar longe e, durante uma luta (atributo "AlvoLuta"), cerca o alvo e dá botes.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local SlimeVisual = require(script.Parent:WaitForChild("SlimeVisual")) :: any

local Followers = {}

local SCALE = 1.5
local TELEPORT_DISTANCE = 45
local FOLLOW_SLOTS = {
	Vector3.new(-3.2, 0, 3.5),
	Vector3.new(3.2, 0, 3.5),
	Vector3.new(0, 0, 6),
}

type Follower = {
	model: Model,
	position: Vector3,
	facing: Vector3,
	phase: number,
	groundY: number,
	nextRay: number,
}

type Owner = {
	followers: { Follower },
	encoded: string,
	connection: RBXScriptConnection?,
}

local owners: { [Player]: Owner } = {}
local folder: Folder? = nil
local config: any = nil

local function ensureFolder(): Folder
	local existing = folder
	if existing ~= nil and existing.Parent ~= nil then
		return existing
	end
	local created = Instance.new("Folder")
	created.Name = "Acompanhantes"
	created.Parent = Workspace
	folder = created
	return created
end

local function clearOwner(owner: Owner)
	for _, follower in owner.followers do
		follower.model:Destroy()
	end
	owner.followers = {}
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
	if root ~= nil and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function rebuild(player: Player, owner: Owner)
	local encoded = player:GetAttribute("Acompanhantes")
	if type(encoded) ~= "string" then
		encoded = "[]"
	end
	if encoded == owner.encoded then
		return
	end
	owner.encoded = encoded :: string
	clearOwner(owner)
	local ok, list = pcall(function()
		return HttpService:JSONDecode(encoded :: string)
	end)
	if not ok or type(list) ~= "table" then
		return
	end
	local root = rootOf(player)
	local start = if root ~= nil then root.Position else Vector3.zero
	for index, entry in list do
		if
			type(entry) == "table"
			and type(entry.s) == "string"
			and config.slimesById[entry.s] ~= nil
		then
			local visual = {
				slimeId = entry.s,
				elementId = config.slimesById[entry.s].elementId,
				rarityId = config.slimesById[entry.s].rarityId,
				auraId = if type(entry.a) == "string" then entry.a else "",
				cosmetics = if type(entry.c) == "table" then entry.c else {},
				stars = if type(entry.t) == "number" then entry.t else 0,
				mutationId = if type(entry.m) == "string" then entry.m else "",
			}
			local model = SlimeVisual.build(visual, config, {
				scale = SCALE,
				name = `{player.Name}_{index}`,
			})
			-- Plaquinha com nome e estrelas em cima do acompanhante.
			local body = model.PrimaryPart
			if body ~= nil then
				local plate = Instance.new("BillboardGui")
				plate.Name = "Plaquinha"
				plate.Size = UDim2.fromOffset(220, 30)
				plate.StudsOffsetWorldSpace = Vector3.new(0, body.Size.Y * 0.5 + 1.4, 0)
				plate.MaxDistance = 60
				plate.Parent = body
				local text = Instance.new("TextLabel")
				text.BackgroundTransparency = 1
				text.Size = UDim2.fromScale(1, 1)
				text.Font = Enum.Font.GothamBold
				text.TextScaled = true
				text.TextStrokeTransparency = 0.4
				text.AutoLocalize = false
				local rarity = config.raritiesById[visual.rarityId]
				text.TextColor3 = if rarity ~= nil
					then Color3.fromRGB(rarity.color[1], rarity.color[2], rarity.color[3])
					else Color3.new(1, 1, 1)
				local stars = if visual.stars > 0
					then " " .. string.rep("★", visual.stars)
					else ""
				-- Apelido (já filtrado no servidor) + espécie, para ninguém ser enganado.
				local species = config.slimesById[entry.s].displayName
				local nickname = if type(entry.n) == "string" and entry.n ~= ""
					then entry.n
					else nil
				text.Text = (if nickname ~= nil then `{nickname} ({species})` else species) .. stars
				text.Parent = plate
			end
			model.Parent = ensureFolder()
			table.insert(owner.followers, {
				model = model,
				position = start,
				facing = Vector3.new(0, 0, -1),
				phase = index * 1.7,
				groundY = start.Y - 3,
				nextRay = 0,
			})
		end
	end
end

local function watch(player: Player)
	if owners[player] ~= nil then
		return
	end
	local owner: Owner = { followers = {}, encoded = "", connection = nil }
	owners[player] = owner
	owner.connection = player:GetAttributeChangedSignal("Acompanhantes"):Connect(function()
		rebuild(player, owner)
	end)
	rebuild(player, owner)
end

local function unwatch(player: Player)
	local owner = owners[player]
	if owner == nil then
		return
	end
	if owner.connection ~= nil then
		owner.connection:Disconnect()
	end
	clearOwner(owner)
	owners[player] = nil
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function groundBelow(position: Vector3, fallback: number): number
	local result =
		Workspace:Raycast(position + Vector3.new(0, 6, 0), Vector3.new(0, -30, 0), rayParams)
	if result ~= nil then
		return result.Position.Y
	end
	return fallback
end

-- Rodada 15 (desempenho): com 30 jogadores, cada frame movia ~90 modelos e
-- refazia a lista de exclusão do raio. Agora a lista é refeita 1×/s e os
-- acompanhantes de quem está longe da câmera andam a 10 Hz.
local FAR_STUDS = 160
local FAR_INTERVAL = 0.1
local lastExclude = -math.huge
local lastStepOf: { [Player]: number } = {}

local function step(_dt: number)
	local now = os.clock()
	if now - lastExclude < 1 then
		return now
	end
	lastExclude = now
	local exclude: { Instance } = { ensureFolder() }
	for _, player in Players:GetPlayers() do
		if player.Character ~= nil then
			table.insert(exclude, player.Character)
		end
	end
	local selvagens = Workspace:FindFirstChild("Mundo")
	if selvagens ~= nil then
		local wild = selvagens:FindFirstChild("Selvagens")
		if wild ~= nil then
			table.insert(exclude, wild)
		end
	end
	rayParams.FilterDescendantsInstances = exclude
	return now
end

local function moveAll(dt: number)
	local now = step(dt)
	local camera = Workspace.CurrentCamera
	local eye = if camera ~= nil then camera.CFrame.Position else nil
	for player, owner in owners do
		local root = rootOf(player)
		if root == nil then
			continue
		end
		local last = lastStepOf[player] or (now - dt)
		if
			player ~= Players.LocalPlayer
			and eye ~= nil
			and (root.Position - eye).Magnitude > FAR_STUDS
			and now - last < FAR_INTERVAL
		then
			continue
		end
		lastStepOf[player] = now
		local alpha = 1 - math.exp(-math.min(now - last, 0.5) * 6)
		local target = player:GetAttribute("AlvoLuta")
		local fighting = typeof(target) == "Vector3"
		local count = #owner.followers
		for index, follower in owner.followers do
			local desired: Vector3
			if fighting then
				-- Cerca o alvo e dá um bote de vez em quando.
				local angle = (index / math.max(count, 1)) * math.pi * 2
				local radius = 6 + math.max(0, math.sin(now * 3 + follower.phase)) * -3.5
				desired = (target :: Vector3)
					+ Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
			else
				local slot = FOLLOW_SLOTS[((index - 1) % #FOLLOW_SLOTS) + 1]
				local flat = CFrame.new(root.Position)
					* CFrame.Angles(0, select(2, root.CFrame:ToOrientation()), 0)
				desired = (flat * CFrame.new(slot)).Position
			end
			local flatGap =
				Vector3.new(desired.X - follower.position.X, 0, desired.Z - follower.position.Z)
			if flatGap.Magnitude > TELEPORT_DISTANCE then
				follower.position = desired
			else
				follower.position = follower.position:Lerp(desired, alpha)
			end
			if now >= follower.nextRay then
				follower.nextRay = now + 0.15
				follower.groundY = groundBelow(follower.position, root.Position.Y - 3)
			end
			local speed = flatGap.Magnitude
			local lookTarget = if fighting then target :: Vector3 else root.Position
			local look = Vector3.new(
				lookTarget.X - follower.position.X,
				0,
				lookTarget.Z - follower.position.Z
			)
			if speed > 0.6 then
				look = flatGap
			end
			if look.Magnitude > 0.05 then
				follower.facing = follower.facing:Lerp(look.Unit, alpha)
			end
			local hop: number
			if speed > 0.6 then
				hop = math.abs(math.sin(now * 9 + follower.phase)) * 0.9
			else
				hop = (math.sin(now * 2 + follower.phase) + 1) * 0.08
			end
			local base =
				Vector3.new(follower.position.X, follower.groundY + hop, follower.position.Z)
			local facing = if follower.facing.Magnitude > 0.01
				then follower.facing.Unit
				else Vector3.new(0, 0, -1)
			follower.model:PivotTo(CFrame.lookAt(base, base + facing))
		end
	end
end

-- Centro do corpo do acompanhante `index` do jogador (para efeitos de luta).
function Followers.positionOf(player: Player, index: number): Vector3?
	local owner = owners[player]
	if owner == nil then
		return nil
	end
	local follower = owner.followers[index]
	if follower == nil or follower.model.PrimaryPart == nil then
		return nil
	end
	return (follower.model.PrimaryPart :: BasePart).Position
end

function Followers.start(sharedConfig: any)
	config = sharedConfig
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(unwatch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		lastStepOf[player] = nil
	end)
	RunService.Heartbeat:Connect(moveAll)
end

return Followers
