--!strict

-- Botões da pistola, das cargas e da prateleira. A chance exibida vem do servidor.

local LabActions = {}

local function button(parent: Instance, text: string, order: number, onClick: () -> ()): TextButton
	local widget = Instance.new("TextButton")
	widget.Size = UDim2.fromOffset(168, 36)
	widget.BackgroundColor3 = Color3.fromRGB(32, 36, 52)
	widget.BorderSizePixel = 0
	widget.Font = Enum.Font.GothamMedium
	widget.TextSize = 13
	widget.TextColor3 = Color3.fromRGB(236, 240, 248)
	widget.TextWrapped = true
	widget.Text = text
	widget.AutoLocalize = false
	widget.LayoutOrder = order
	widget.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = widget
	widget.MouseButton1Click:Connect(onClick)
	return widget
end

function LabActions.bind(
	frame: ScrollingFrame,
	remotes: any,
	getCharge: () -> string,
	setCharge: (string) -> ()
): (any) -> ()
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = frame

	return function(state: any)
		for _, child in frame:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		if type(state) ~= "table" then
			return
		end

		local order = 0
		local function nextOrder(): number
			order += 1
			return order
		end

		if type(state.encounters) == "table" then
			for _, encounter in state.encounters do
				if type(encounter) == "table" and encounter.unlocked == true then
					local label = tostring(encounter.displayName)
					if encounter.coopPlayers ~= nil and encounter.coopPlayers > 1 then
						label ..= " (solo)"
					end
					local encounterId = encounter.id
					button(frame, label, nextOrder(), function()
						if type(encounterId) == "string" then
							remotes.battle:FireServer(encounterId)
						end
					end)
				end
			end
		end

		if type(state.charges) == "table" then
			for _, charge in state.charges do
				if type(charge) == "table" then
					local chargeId = tostring(charge.id)
					local selected = getCharge() == chargeId
					local prefix = if selected then "● " else ""
					button(
						frame,
						`{prefix}{charge.displayName} ({charge.owned or 0})`,
						nextOrder(),
						function()
							setCharge(chargeId)
						end
					)
					if type(charge.softCost) == "number" and charge.softCost > 0 then
						button(frame, `Comprar {charge.softCost}`, nextOrder(), function()
							remotes.buyCharge:FireServer(chargeId)
						end)
					end
				end
			end
		end

		local pending = state.pendingCapture
		if type(pending) == "table" and type(pending.chances) == "table" then
			for _, chance in pending.chances do
				if type(chance) == "table" then
					local percent = math.floor((tonumber(chance.chance) or 0) * 1000 + 0.5) / 10
					local chargeId = chance.chargeId
					button(frame, `Aspirar {percent}%`, nextOrder(), function()
						if type(chargeId) == "string" then
							setCharge(chargeId)
							remotes.capture:FireServer(chargeId)
						end
					end)
				end
			end
		end

		if type(state.gunUpgradeCost) == "number" and state.gunUpgradeCost > 0 then
			button(
				frame,
				`Pistola nv {state.gunLevel} → {state.gunUpgradeCost}`,
				nextOrder(),
				function()
					remotes.upgradeGun:FireServer()
				end
			)
		end
		if type(state.shelfUpgradeCost) == "number" and state.shelfUpgradeCost > 0 then
			button(frame, `Prateleira {state.shelfSlots}/{state.shelfMax}`, nextOrder(), function()
				remotes.upgradeShelf:FireServer()
			end)
		end
	end
end

return LabActions
