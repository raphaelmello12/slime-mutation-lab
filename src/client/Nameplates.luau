--!strict

-- Rodada 6: título (Slimedex) e coroa VIP sobre a cabeça de cada jogador.
-- O servidor só define os atributos "Titulo" e "VIP" no Player; aqui é visual.
-- Sem loop por frame: atualiza quando o atributo ou o personagem muda.

local Players = game:GetService("Players")

local Nameplates = {}

local TAG = "PlacaTitulo"

local function refresh(player: Player)
	local character = player.Character
	local head = if character ~= nil then character:FindFirstChild("Head") else nil
	if head == nil or not head:IsA("BasePart") then
		return
	end
	local title = player:GetAttribute("Titulo")
	local vip = player:GetAttribute("VIP") == true
	local text = if type(title) == "string" then title else ""
	if vip then
		text = if text ~= "" then `👑 VIP · {text}` else "👑 VIP"
	end
	local existing = head:FindFirstChild(TAG)
	if text == "" then
		if existing ~= nil then
			existing:Destroy()
		end
		return
	end
	local billboard: BillboardGui
	if existing ~= nil and existing:IsA("BillboardGui") then
		billboard = existing
	else
		billboard = Instance.new("BillboardGui")
		billboard.Name = TAG
		billboard.Size = UDim2.fromOffset(220, 26)
		billboard.StudsOffset = Vector3.new(0, 2.6, 0)
		billboard.MaxDistance = 70
		billboard.AlwaysOnTop = false
		local label = Instance.new("TextLabel")
		label.Name = "Texto"
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = Enum.Font.GothamBold
		label.TextScaled = true
		label.TextStrokeTransparency = 0.4
		label.AutoLocalize = false
		label.Parent = billboard
		billboard.Parent = head
	end
	local label = billboard:FindFirstChild("Texto") :: TextLabel?
	if label ~= nil then
		label.Text = text
		label.TextColor3 = if vip
			then Color3.fromRGB(255, 214, 102)
			else Color3.fromRGB(170, 240, 200)
	end
end

local function watch(player: Player)
	player:GetAttributeChangedSignal("Titulo"):Connect(function()
		refresh(player)
	end)
	player:GetAttributeChangedSignal("VIP"):Connect(function()
		refresh(player)
	end)
	player.CharacterAdded:Connect(function(character: Model)
		character:WaitForChild("Head", 10)
		refresh(player)
	end)
	if player.Character ~= nil then
		task.spawn(refresh, player)
	end
end

function Nameplates.start()
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
end

return Nameplates
