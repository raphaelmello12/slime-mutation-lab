--!strict

-- UI funcional, sem arte. Os números vêm do snapshot do servidor.

local Players = game:GetService("Players")

local Hud = {}

local COLORS = {
	ink = Color3.fromRGB(236, 240, 248),
	muted = Color3.fromRGB(168, 176, 196),
	panel = Color3.fromRGB(22, 24, 34),
	panelAlt = Color3.fromRGB(32, 36, 52),
	header = Color3.fromRGB(14, 16, 24),
	accent = Color3.fromRGB(126, 224, 164),
	locked = Color3.fromRGB(64, 56, 64),
}

local function corner(parent: GuiObject, radius: number)
	local uiCorner = Instance.new("UICorner")
	uiCorner.CornerRadius = UDim.new(0, radius)
	uiCorner.Parent = parent
end

local function padding(parent: Instance, pixels: number)
	local uiPadding = Instance.new("UIPadding")
	uiPadding.PaddingTop = UDim.new(0, pixels)
	uiPadding.PaddingBottom = UDim.new(0, pixels)
	uiPadding.PaddingLeft = UDim.new(0, pixels)
	uiPadding.PaddingRight = UDim.new(0, pixels)
	uiPadding.Parent = parent
end

local function label(
	parent: Instance,
	text: string,
	textSize: number,
	color: Color3,
	alignment: Enum.TextXAlignment
): TextLabel
	local textLabel = Instance.new("TextLabel")
	textLabel.BackgroundTransparency = 1
	textLabel.Font = Enum.Font.GothamMedium
	textLabel.TextSize = textSize
	textLabel.TextColor3 = color
	textLabel.TextXAlignment = alignment
	textLabel.TextYAlignment = Enum.TextYAlignment.Center
	textLabel.Text = text
	textLabel.AutoLocalize = false
	textLabel.Size = UDim2.fromScale(1, 1)
	textLabel.Parent = parent
	return textLabel
end

local function formatCoins(value: number): string
	local rounded = math.floor(value + 1e-6)
	local negative = rounded < 0
	local digits = tostring(math.abs(rounded))
	local withDots = string.reverse(digits):gsub("(%d%d%d)", "%1.")
	withDots = string.reverse(withDots)
	if string.sub(withDots, 1, 1) == "." then
		withDots = string.sub(withDots, 2)
	end
	if negative then
		return "-" .. withDots
	end
	return withDots
end

local function formatRate(value: number): string
	if math.abs(value - math.floor(value + 1e-6)) < 1e-4 then
		return formatCoins(value)
	end
	return (string.format("%.1f", value):gsub("%.", ","))
end

local function colorFrom(channels: any): Color3
	if type(channels) ~= "table" then
		return COLORS.ink
	end
	local red = tonumber(channels[1]) or 255
	local green = tonumber(channels[2]) or 255
	local blue = tonumber(channels[3]) or 255
	return Color3.fromRGB(red, green, blue)
end

local function clearRows(frame: Instance)
	for _, child in frame:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

function Hud.mount(remotes: any)
	local hatchRemote: RemoteEvent = remotes.hatch
	local requestState: RemoteEvent = remotes.requestState
	local stateRemote: RemoteEvent = remotes.state

	local function requireSibling(name: string): any
		local child = script.Parent:WaitForChild(name)
		if not child:IsA("ModuleScript") then
			error(name)
		end
		return require(child)
	end

	local Showcase = requireSibling("Showcase")
	local LabActions = requireSibling("LabActions")
	local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
	local Config = require(Shared:WaitForChild("Config")) :: any

	local selectedCharge = "carga_basica"
	local currentShelf: any = nil
	local function watchGun(container: Instance)
		local function hook(child: Instance)
			if child:IsA("Tool") and child.Name == "Pistola de Vácuo" then
				child.Activated:Connect(function()
					remotes.capture:FireServer(selectedCharge)
				end)
			end
		end
		container.ChildAdded:Connect(hook)
		for _, child in container:GetChildren() do
			hook(child)
		end
	end
	task.spawn(function()
		local player = Players.LocalPlayer
		local backpack = player:WaitForChild("Backpack")
		watchGun(backpack)
	end)

	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")
	if not playerGui:IsA("PlayerGui") then
		error("PlayerGui ausente")
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "SlimeMutationLab"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui

	local root = Instance.new("Frame")
	root.Name = "Root"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = gui
	padding(root, 16)

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.BackgroundColor3 = COLORS.header
	header.BorderSizePixel = 0
	header.Size = UDim2.new(1, 0, 0, 64)
	header.Parent = root
	corner(header, 12)
	padding(header, 14)

	local title = label(header, "Slime Mutation Lab", 22, COLORS.accent, Enum.TextXAlignment.Left)
	title.Size = UDim2.fromScale(0.4, 1)
	title.Font = Enum.Font.GothamBold

	local stats = label(header, "Carregando dados...", 16, COLORS.ink, Enum.TextXAlignment.Right)
	stats.Size = UDim2.fromScale(0.6, 1)
	stats.Position = UDim2.fromScale(0.4, 0)

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Position = UDim2.fromOffset(0, 76)
	body.Size = UDim2.new(1, 0, 1, -120)
	body.Parent = root

	local eggPanel = Instance.new("Frame")
	eggPanel.Name = "Eggs"
	eggPanel.BackgroundColor3 = COLORS.panel
	eggPanel.BorderSizePixel = 0
	eggPanel.Size = UDim2.new(0.34, -8, 1, 0)
	eggPanel.Parent = body
	corner(eggPanel, 12)

	local eggTitle = label(eggPanel, "Ovos", 16, COLORS.muted, Enum.TextXAlignment.Left)
	eggTitle.Position = UDim2.fromOffset(12, 8)
	eggTitle.Size = UDim2.new(1, -24, 0, 24)

	local eggList = Instance.new("ScrollingFrame")
	eggList.Name = "List"
	eggList.BackgroundTransparency = 1
	eggList.BorderSizePixel = 0
	eggList.Position = UDim2.fromOffset(12, 36)
	eggList.Size = UDim2.new(1, -24, 1, -48)
	eggList.CanvasSize = UDim2.fromScale(0, 0)
	eggList.AutomaticCanvasSize = Enum.AutomaticSize.Y
	eggList.ScrollingDirection = Enum.ScrollingDirection.Y
	eggList.ScrollBarThickness = 6
	eggList.Parent = eggPanel

	local eggLayout = Instance.new("UIListLayout")
	eggLayout.Padding = UDim.new(0, 8)
	eggLayout.SortOrder = Enum.SortOrder.LayoutOrder
	eggLayout.Parent = eggList

	local bagPanel = Instance.new("Frame")
	bagPanel.Name = "Inventory"
	bagPanel.BackgroundColor3 = COLORS.panel
	bagPanel.BorderSizePixel = 0
	bagPanel.Position = UDim2.new(0.34, 8, 0, 0)
	bagPanel.Size = UDim2.new(0.66, -8, 1, 0)
	bagPanel.Parent = body
	corner(bagPanel, 12)

	local bagTitle = label(bagPanel, "Laboratório", 16, COLORS.muted, Enum.TextXAlignment.Left)
	bagTitle.Position = UDim2.fromOffset(12, 8)
	bagTitle.Size = UDim2.new(1, -24, 0, 24)

	local bagList = Instance.new("ScrollingFrame")
	bagList.Name = "List"
	bagList.BackgroundTransparency = 1
	bagList.BorderSizePixel = 0
	bagList.Position = UDim2.fromOffset(12, 36)
	bagList.Size = UDim2.new(1, -24, 1, -48)
	bagList.CanvasSize = UDim2.fromScale(0, 0)
	bagList.AutomaticCanvasSize = Enum.AutomaticSize.Y
	bagList.ScrollingDirection = Enum.ScrollingDirection.Y
	bagList.ScrollBarThickness = 6
	bagList.Parent = bagPanel

	local bagLayout = Instance.new("UIListLayout")
	bagLayout.Padding = UDim.new(0, 8)
	bagLayout.SortOrder = Enum.SortOrder.LayoutOrder
	bagLayout.Parent = bagList

	body.Size = UDim2.new(1, 0, 1, -210)

	local actions = Instance.new("ScrollingFrame")
	actions.Name = "Acoes"
	actions.BackgroundTransparency = 1
	actions.BorderSizePixel = 0
	actions.AnchorPoint = Vector2.new(0, 1)
	actions.Position = UDim2.new(0, 0, 1, -36)
	actions.Size = UDim2.new(1, 0, 0, 78)
	actions.CanvasSize = UDim2.fromScale(0, 0)
	actions.AutomaticCanvasSize = Enum.AutomaticSize.X
	actions.ScrollingDirection = Enum.ScrollingDirection.X
	actions.ScrollBarThickness = 4
	actions.Parent = root

	local renderActions = LabActions.bind(actions, remotes, function()
		return selectedCharge
	end, function(chargeId: string)
		selectedCharge = chargeId
	end)

	local message = label(root, "", 16, COLORS.ink, Enum.TextXAlignment.Left)
	message.AnchorPoint = Vector2.new(0, 1)
	message.Position = UDim2.fromScale(0, 1)
	message.Size = UDim2.new(1, 0, 0, 28)

	local lastClick = 0
	local gotState = false

	local function setMessage(text: string)
		message.Text = text
	end

	local function renderEggs(eggs: any)
		clearRows(eggList)
		if type(eggs) ~= "table" then
			return
		end
		for index, egg in eggs do
			if type(egg) == "table" then
				local unlocked = egg.unlocked == true
				local button = Instance.new("TextButton")
				button.Name = tostring(egg.id)
				button.LayoutOrder = index
				button.Size = UDim2.new(1, 0, 0, 72)
				button.BackgroundColor3 = if unlocked then COLORS.panelAlt else COLORS.locked
				button.BorderSizePixel = 0
				button.AutoButtonColor = unlocked
				button.Text = ""
				button.AutoLocalize = false
				button.Parent = eggList
				corner(button, 8)

				local nameLabel = label(
					button,
					tostring(egg.displayName or egg.id),
					16,
					if unlocked then COLORS.ink else COLORS.muted,
					Enum.TextXAlignment.Left
				)
				nameLabel.Position = UDim2.fromOffset(12, 8)
				nameLabel.Size = UDim2.new(1, -24, 0, 28)

				local detail = if unlocked
					then `{formatCoins(tonumber(egg.cost) or 0)} moedas · {tostring(
						egg.zoneName or ""
					)}`
					else `Bloqueado · {tostring(egg.zoneName or egg.zoneId or "")}`
				local detailLabel =
					label(button, detail, 14, COLORS.muted, Enum.TextXAlignment.Left)
				detailLabel.Position = UDim2.fromOffset(12, 36)
				detailLabel.Size = UDim2.new(1, -24, 0, 24)

				local eggId = egg.id
				button.MouseButton1Click:Connect(function()
					if not unlocked then
						setMessage("Essa zona ainda está bloqueada.")
						return
					end
					if type(eggId) ~= "string" then
						return
					end
					local now = os.clock()
					if now - lastClick < 0.2 then
						return
					end
					lastClick = now
					hatchRemote:FireServer(eggId)
				end)
			end
		end
	end

	local function renderInventory(inventory: any)
		clearRows(bagList)
		if type(inventory) ~= "table" then
			return
		end
		-- Mais novo primeiro, sem mudar a ordem salva no perfil.
		for index = #inventory, 1, -1 do
			local slime = inventory[index]
			if type(slime) == "table" then
				local row = Instance.new("Frame")
				row.Name = tostring(slime.uid)
				row.LayoutOrder = #inventory - index
				row.Size = UDim2.new(1, 0, 0, 64)
				row.BackgroundColor3 = COLORS.panelAlt
				row.BorderSizePixel = 0
				row.Parent = bagList
				corner(row, 8)

				local nameLabel = label(
					row,
					tostring(slime.displayName or slime.slimeId),
					16,
					COLORS.ink,
					Enum.TextXAlignment.Left
				)
				nameLabel.Position = UDim2.fromOffset(12, 6)
				nameLabel.Size = UDim2.new(1, -110, 0, 26)

				local mutationNames = slime.mutationNames
				local mutationText = ""
				if type(mutationNames) == "table" and #mutationNames > 0 then
					mutationText = " · " .. table.concat(mutationNames, ", ")
				end
				local auraText = if type(slime.auraName) == "string"
						and slime.auraName ~= ""
					then ` · {slime.auraName}`
					else ""
				local flaskText = if slime.inFlask == true then " · frasco" else ""
				local detail =
					`{tostring(slime.rarityName)} · {tostring(slime.elementName)} · nível {tostring(
						slime.level or 1
					)} · Poder {tostring(slime.power or 0)}{mutationText}{auraText}{flaskText}`
				local detailLabel =
					label(row, detail, 13, colorFrom(slime.rarityColor), Enum.TextXAlignment.Left)
				detailLabel.Position = UDim2.fromOffset(12, 32)
				detailLabel.Size = UDim2.new(1, -24, 0, 22)

				local incomeLabel = label(
					row,
					`{formatRate(tonumber(slime.incomePerSecond) or 0)}/s`,
					14,
					COLORS.accent,
					Enum.TextXAlignment.Right
				)
				incomeLabel.Position = UDim2.new(1, -100, 0, 6)
				incomeLabel.Size = UDim2.fromOffset(88, 26)

				if slime.inFlask == true and type(slime.uid) == "string" then
					local expose = Instance.new("TextButton")
					expose.Size = UDim2.fromOffset(64, 22)
					expose.Position = UDim2.new(1, -76, 0, 36)
					expose.BackgroundTransparency = 1
					expose.Font = Enum.Font.GothamMedium
					expose.TextSize = 13
					expose.TextColor3 = COLORS.accent
					local alreadyShown = false
					if type(currentShelf) == "table" then
						for _, slot in currentShelf do
							if type(slot) == "table" and slot.uid == slime.uid then
								alreadyShown = true
							end
						end
					end
					expose.Text = if alreadyShown then "Guardar" else "Expor"
					expose.AutoLocalize = false
					expose.Parent = row
					local slimeUid = slime.uid
					expose.MouseButton1Click:Connect(function()
						local slotIndex = 1
						if type(currentShelf) == "table" then
							for _, slot in currentShelf do
								if
									type(slot) == "table"
									and slot.uid == slimeUid
									and type(slot.slot) == "number"
								then
									remotes.setShelf:FireServer(slot.slot, "")
									return
								end
							end
							for _, slot in currentShelf do
								if
									type(slot) == "table"
									and slot.empty == true
									and type(slot.slot) == "number"
								then
									slotIndex = slot.slot
									break
								end
							end
						end
						remotes.setShelf:FireServer(slotIndex, slimeUid)
					end)
				end
			end
		end
	end

	local function render(state: any)
		if type(state) ~= "table" then
			return
		end
		gotState = true
		currentShelf = state.shelf
		local coins = tonumber(state.coins) or 0
		local income = tonumber(state.incomePerSecond) or 0
		local used = tonumber(state.usedSlots) or 0
		local maxSlots = tonumber(state.maxSlots) or 0
		local luck = tonumber(state.luck) or 1
		local gunLevel = tonumber(state.gunLevel) or 1
		stats.Text =
			`Moedas {formatCoins(coins)}    +{formatRate(income)}/s    Slots {used}/{maxSlots}    Sorte x{formatRate(
				luck
			)}    Pistola nv {gunLevel}`
		renderEggs(state.eggs)
		renderInventory(state.inventory)
		renderActions(state)
		Showcase.render(state, Config.aurasById)
	end

	stateRemote.OnClientEvent:Connect(function(payload: any)
		if type(payload) ~= "table" or type(payload.state) ~= "table" then
			return
		end
		render(payload.state)
		if type(payload.message) == "string" and payload.message ~= "" then
			setMessage(payload.message)
		end
	end)

	task.spawn(function()
		for _ = 1, 30 do
			if gotState then
				return
			end
			requestState:FireServer()
			task.wait(0.75)
		end
	end)
end

return Hud
