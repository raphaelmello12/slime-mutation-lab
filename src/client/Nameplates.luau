--!strict

-- Rodada 6: título (Slimedex) e coroa VIP sobre a cabeça de cada jogador.
-- O servidor só define os atributos "Titulo" e "VIP" no Player; aqui é visual.
-- Sem loop por frame: atualiza quando o atributo ou o personagem muda.
-- Rodada 16: prêmio semanal ("PremioSemanal" = "capturas_semana:1,...") vira
-- uma placa a mais, acima, com borda na cor da posição (ouro, prata, bronze).
-- Só visual: o servidor decide quem ganhou (LeaderboardService).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Locale = require(Shared:WaitForChild("Locale")) :: any
local Rankings = require(Shared:WaitForChild("Rankings")) :: any

local Nameplates = {}

local TAG = "PlacaTitulo"
local PRIZE_TAG = "PlacaPremioSemanal"

local function prizeColor(place: number): Color3
	local channels = (((Config.Leaderboards or {}).weeklyPrize or {}).colors or {})[place]
	return if channels ~= nil
		then Color3.fromRGB(channels[1], channels[2], channels[3])
		else Color3.fromRGB(255, 210, 80)
end

-- Placa do prêmio semanal: fundo escuro, borda e texto na cor da posição.
local function refreshPrize(player: Player, head: BasePart)
	local awards = Rankings.decodeAwards(player:GetAttribute("PremioSemanal"))
	local existing = head:FindFirstChild(PRIZE_TAG)
	if #awards == 0 then
		if existing ~= nil then
			existing:Destroy()
		end
		return
	end
	if existing ~= nil then
		existing:Destroy()
	end
	local best = awards[1]
	local color = prizeColor(best.p)
	local text = Locale.t(`ranking.prize.{best.b}`)
	if #awards > 1 then
		text ..= ` +{#awards - 1}`
	end
	local billboard = Instance.new("BillboardGui")
	billboard.Name = PRIZE_TAG
	billboard.Size = UDim2.fromOffset(230, 28)
	-- Rodada 17: mesma altura da placa do título, subida pela PRÓPRIA altura
	-- (SizeOffset). Antes ficava 0,9 stud acima: placas de 26-28 px se
	-- encavalavam a partir de ~10 studs. A "placa preta" da rodada 16 era a
	-- captura do MCP (a camada 3D inteira sai preta quando o Studio não está
	-- desenhando a cena; conferido também sem a placa).
	billboard.StudsOffset = Vector3.new(0, 2.6, 0)
	billboard.SizeOffset = Vector2.new(0, 1.15)
	billboard.MaxDistance = 80
	billboard.AlwaysOnTop = false
	-- Explícito (não depende do padrão): a luz do mundo não escurece a placa.
	billboard.LightInfluence = 0
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.fromRGB(20, 22, 34)
	frame.BackgroundTransparency = 0.25
	frame.Parent = billboard
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = 2
	stroke.Parent = frame
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1, -10, 1, -4)
	label.Position = UDim2.fromOffset(5, 2)
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.5
	label.AutoLocalize = false
	label.Text = text
	label.Parent = frame
	billboard.Parent = head
end

local function refresh(player: Player)
	local character = player.Character
	local head = if character ~= nil then character:FindFirstChild("Head") else nil
	if head == nil or not head:IsA("BasePart") then
		return
	end
	refreshPrize(player, head)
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
		billboard.LightInfluence = 0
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
	player:GetAttributeChangedSignal("PremioSemanal"):Connect(function()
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
