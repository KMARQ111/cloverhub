--// CLOVER HUB - Módulo NPC FARM (Luau)
--// Otimizado para zero queda de FPS (sem GetDescendants nem DescendantAdded no workspace)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer or Players.PlayerAdded:Wait()

local NpcFarm = {}

local DefaultTheme = {
	Background = Color3.fromRGB(16, 16, 22),
	Surface = Color3.fromRGB(24, 24, 34),
	SurfaceHover = Color3.fromRGB(32, 32, 46),
	Border = Color3.fromRGB(46, 46, 68),
	Accent = Color3.fromRGB(139, 92, 246),
	AccentLight = Color3.fromRGB(167, 139, 250),
	AccentDark = Color3.fromRGB(109, 40, 217),
	Text = Color3.fromRGB(244, 244, 248),
	TextMuted = Color3.fromRGB(156, 163, 175),
	ToggleOff = Color3.fromRGB(45, 45, 62),
	Danger = Color3.fromRGB(239, 68, 68),
	Font = Enum.Font.GothamMedium,
	FontBold = Enum.Font.GothamBold,
}

--// ==========================================
--// UTILITÁRIOS SEGUROS
--// ==========================================

local function safeCall(fn, ...)
	local ok, result = pcall(fn, ...)
	if not ok then
		return false, nil
	end
	return true, result
end

local function tween(obj, duration, props)
	if not obj or not obj.Parent then
		return nil
	end
	local ok, t = pcall(function()
		local tw = TweenService:Create(
			obj,
			TweenInfo.new(duration or 0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
			props
		)
		tw:Play()
		return tw
	end)
	return ok and t or nil
end

local function addCorner(parent, radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius or 8)
	corner.Parent = parent
	return corner
end

local function addStroke(parent, color, thickness)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness or 1
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = parent
	return stroke
end

--// ==========================================
--// IDENTIFICAÇÃO LEVE DE NPCs, COMBATE E COLETA
--// ==========================================

local function findDefaultNpcContainer()
	return workspace:FindFirstChild("NPCs")
		or workspace:FindFirstChild("Enemies")
		or workspace:FindFirstChild("Mobs")
		or workspace:FindFirstChild("Bots")
		or workspace:FindFirstChild("Live")
		or workspace:FindFirstChild("Entities")
		or workspace:FindFirstChild("Monsters")
		or workspace
end

local function findDefaultRewardContainer()
	return workspace:FindFirstChild("Drops")
		or workspace:FindFirstChild("Rewards")
		or workspace:FindFirstChild("Loot")
		or workspace
end

local function getPlayerCharacterParts()
	if not LocalPlayer then
		return nil, nil, nil
	end
	local character = LocalPlayer.Character
	if not character or not character.Parent then
		return nil, nil, nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return nil, nil, nil
	end
	return character, root, humanoid
end

local function getNpcRoot(model)
	if not model or not model.Parent then
		return nil
	end
	return model:FindFirstChild("HumanoidRootPart")
		or model.PrimaryPart
		or model:FindFirstChild("Torso")
		or model:FindFirstChild("UpperTorso")
end

local function isValidNPC(model)
	if not model or not model.Parent or not model:IsA("Model") then
		return false
	end
	if Players:GetPlayerFromCharacter(model) ~= nil then
		return false
	end

	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return false
	end

	return getNpcRoot(model) ~= nil
end

local function isTargetDefeated(model)
	if not model or not model.Parent then
		return true
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	return (not humanoid) or (humanoid.Health <= 0)
end

-- Busca rasa em pastas (até 3 níveis), evitando GetDescendants() em todo o workspace
local function scanNearestNPC(originPosition, npcContainer, selectedName)
	local container = (npcContainer and npcContainer.Parent) and npcContainer or findDefaultNpcContainer()
	local nearestModel = nil
	local nearestRoot = nil
	local nearestDist = math.huge
	local availableCount = 0

	local function checkModel(model)
		if isValidNPC(model) then
			if selectedName and model.Name ~= selectedName then
				return
			end
			availableCount += 1
			local root = getNpcRoot(model)
			if root then
				local dist = (root.Position - originPosition).Magnitude
				if dist < nearestDist then
					nearestDist = dist
					nearestModel = model
					nearestRoot = root
				end
			end
		end
	end

	local function scanFolder(folder, depth)
		if depth > 3 then
			return
		end
		for _, child in ipairs(folder:GetChildren()) do
			if child:IsA("Model") then
				checkModel(child)
			elseif child:IsA("Folder") then
				scanFolder(child, depth + 1)
			end
		end
	end

	scanFolder(container, 1)

	return nearestModel, nearestRoot, nearestDist, availableCount
end

local function getUniqueNpcNames(npcContainer)
	local container = (npcContainer and npcContainer.Parent) and npcContainer or findDefaultNpcContainer()
	local seen = {}
	local names = {}

	local function scanFolder(folder, depth)
		if depth > 3 then
			return
		end
		for _, child in ipairs(folder:GetChildren()) do
			if child:IsA("Model") and isValidNPC(child) then
				if not seen[child.Name] then
					seen[child.Name] = true
					table.insert(names, child.Name)
				end
			elseif child:IsA("Folder") then
				scanFolder(child, depth + 1)
			end
		end
	end

	scanFolder(container, 1)
	table.sort(names)
	return names
end

local function findEquippedOrBackpackTool(character)
	if not character then
		return nil
	end

	local equipped = character:FindFirstChildOfClass("Tool")
	if equipped then
		return equipped
	end

	local backpack = LocalPlayer and LocalPlayer:FindFirstChildOfClass("Backpack")
	if backpack then
		local tool = backpack:FindFirstChildOfClass("Tool")
		if tool then
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			if humanoid then
				safeCall(function()
					humanoid:EquipTool(tool)
				end)
			end
			return tool
		end
	end

	return nil
end

local function performCombat(character, playerRoot, targetRoot)
	safeCall(function()
		local lookPos = Vector3.new(targetRoot.Position.X, playerRoot.Position.Y, targetRoot.Position.Z)
		if (lookPos - playerRoot.Position).Magnitude > 0.1 then
			playerRoot.CFrame = CFrame.lookAt(playerRoot.Position, lookPos)
		end
	end)

	local tool = findEquippedOrBackpackTool(character)
	if tool and typeof(tool.Activate) == "function" then
		safeCall(function()
			tool:Activate()
		end)
		return true
	end

	return false
end

local function scanNearestReward(originPosition, rewardContainer, maxRadius)
	local container = (rewardContainer and rewardContainer.Parent) and rewardContainer or findDefaultRewardContainer()
	local nearestPart = nil
	local nearestDist = maxRadius or 40

	for _, obj in ipairs(container:GetChildren()) do
		local part = nil
		if obj:IsA("BasePart") then
			local nameLower = string.lower(obj.Name)
			if string.find(nameLower, "drop", 1, true)
				or string.find(nameLower, "coin", 1, true)
				or string.find(nameLower, "reward", 1, true)
				or string.find(nameLower, "loot", 1, true)
			then
				part = obj
			end
		elseif obj:IsA("Model") then
			local nameLower = string.lower(obj.Name)
			if string.find(nameLower, "drop", 1, true)
				or string.find(nameLower, "coin", 1, true)
				or string.find(nameLower, "reward", 1, true)
				or string.find(nameLower, "loot", 1, true)
			then
				part = obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart")
			end
		end

		if part and part.Parent then
			local dist = (part.Position - originPosition).Magnitude
			if dist < nearestDist then
				nearestDist = dist
				nearestPart = part
			end
		end
	end

	return nearestPart, nearestDist
end

--// ==========================================
--// MONTAGEM DO MÓDULO NO CLOVER HUB
--// ==========================================

function NpcFarm.Mount(parent, options)
	options = options or {}
	local theme = options.Theme or DefaultTheme
	local notify = options.Notify or function() end
	local npcContainer = options.NpcFolder
	local rewardContainer = options.RewardFolder
	local attackRange = options.AttackRange or 6
	local scanInterval = options.ScanInterval or 0.45
	local attackCooldown = options.AttackCooldown or 0.35
	local rewardRadius = options.RewardRadius or 40
	local flySpeed = options.FlySpeed or 48

	local CLOSED_HEIGHT = 318
	local OPEN_HEIGHT = 432

	local state = {
		Active = false,
		Destroyed = false,
		FlyEnabled = options.FlyDefault or false,
		SelectedNpcName = nil, -- nil = Todos (Mais próximo)
		DropdownOpen = false,
		CurrentTarget = nil,
		TargetDiedConn = nil,
		HeartbeatConn = nil,
		TargetBox = nil,
		FlyAttachment = nil,
		FlyVelocity = nil,
		FlyGoalPos = nil,
		ScanElapsed = 0,
		AttackElapsed = 0,
		CollectingRewardsUntil = 0,
		LastMoveTargetPos = nil,
		LastAvailableCount = 0,
		DefeatedCount = 0,
	}

	--// Interface do Módulo
	local Container = Instance.new("Frame")
	Container.Name = "NpcFarmModule"
	Container.Size = UDim2.new(1, 0, 0, CLOSED_HEIGHT)
	Container.BackgroundColor3 = theme.Surface
	Container.ClipsDescendants = true
	Container.Parent = parent
	addCorner(Container, 10)
	local ContainerStroke = addStroke(Container, theme.Border, 1)

	local Header = Instance.new("Frame")
	Header.Size = UDim2.new(1, 0, 0, 52)
	Header.BackgroundTransparency = 1
	Header.Parent = Container

	local TitleLbl = Instance.new("TextLabel")
	TitleLbl.Position = UDim2.fromOffset(14, 10)
	TitleLbl.Size = UDim2.new(1, -90, 0, 18)
	TitleLbl.BackgroundTransparency = 1
	TitleLbl.Font = theme.FontBold
	TitleLbl.Text = "NPC FARM"
	TitleLbl.TextColor3 = theme.Text
	TitleLbl.TextSize = 13
	TitleLbl.TextXAlignment = Enum.TextXAlignment.Left
	TitleLbl.Parent = Header

	local SubLbl = Instance.new("TextLabel")
	SubLbl.Position = UDim2.fromOffset(14, 28)
	SubLbl.Size = UDim2.new(1, -90, 0, 15)
	SubLbl.BackgroundTransparency = 1
	SubLbl.Font = theme.Font
	SubLbl.Text = "Combate automático, alvo próximo e coleta"
	SubLbl.TextColor3 = theme.TextMuted
	SubLbl.TextSize = 11
	SubLbl.TextXAlignment = Enum.TextXAlignment.Left
	SubLbl.Parent = Header

	local ToggleBtn = Instance.new("TextButton")
	ToggleBtn.AnchorPoint = Vector2.new(1, 0.5)
	ToggleBtn.Position = UDim2.new(1, -14, 0.5, 0)
	ToggleBtn.Size = UDim2.fromOffset(44, 22)
	ToggleBtn.BackgroundColor3 = theme.ToggleOff
	ToggleBtn.Text = ""
	ToggleBtn.AutoButtonColor = false
	ToggleBtn.Parent = Header
	addCorner(ToggleBtn, 99)

	local ToggleKnob = Instance.new("Frame")
	ToggleKnob.AnchorPoint = Vector2.new(0, 0.5)
	ToggleKnob.Position = UDim2.new(0, 3, 0.5, 0)
	ToggleKnob.Size = UDim2.fromOffset(16, 16)
	ToggleKnob.BackgroundColor3 = theme.Text
	ToggleKnob.Parent = ToggleBtn
	addCorner(ToggleKnob, 99)

	local Divider = Instance.new("Frame")
	Divider.Position = UDim2.fromOffset(14, 54)
	Divider.Size = UDim2.new(1, -28, 0, 1)
	Divider.BackgroundColor3 = theme.Border
	Divider.BorderSizePixel = 0
	Divider.Parent = Container

	-- Opção Fly até NPC
	local FlyRow = Instance.new("TextButton")
	FlyRow.Position = UDim2.fromOffset(14, 62)
	FlyRow.Size = UDim2.new(1, -28, 0, 34)
	FlyRow.BackgroundColor3 = theme.Background
	FlyRow.Text = ""
	FlyRow.AutoButtonColor = false
	FlyRow.Parent = Container
	addCorner(FlyRow, 8)
	addStroke(FlyRow, theme.Border, 1)

	local FlyLabel = Instance.new("TextLabel")
	FlyLabel.Position = UDim2.fromOffset(12, 0)
	FlyLabel.Size = UDim2.new(1, -70, 1, 0)
	FlyLabel.BackgroundTransparency = 1
	FlyLabel.Font = theme.FontBold
	FlyLabel.Text = "Fly até o NPC"
	FlyLabel.TextColor3 = theme.Text
	FlyLabel.TextSize = 12
	FlyLabel.TextXAlignment = Enum.TextXAlignment.Left
	FlyLabel.Parent = FlyRow

	local FlyTrack = Instance.new("Frame")
	FlyTrack.AnchorPoint = Vector2.new(1, 0.5)
	FlyTrack.Position = UDim2.new(1, -10, 0.5, 0)
	FlyTrack.Size = UDim2.fromOffset(38, 18)
	FlyTrack.BackgroundColor3 = state.FlyEnabled and theme.Accent or theme.ToggleOff
	FlyTrack.Parent = FlyRow
	addCorner(FlyTrack, 99)

	local FlyKnob = Instance.new("Frame")
	FlyKnob.AnchorPoint = Vector2.new(0, 0.5)
	FlyKnob.Position = state.FlyEnabled and UDim2.new(0, 21, 0.5, 0) or UDim2.new(0, 3, 0.5, 0)
	FlyKnob.Size = UDim2.fromOffset(14, 14)
	FlyKnob.BackgroundColor3 = theme.Text
	FlyKnob.Parent = FlyTrack
	addCorner(FlyKnob, 99)

	-- Seletor de NPC da Missão
	local SelectorBtn = Instance.new("TextButton")
	SelectorBtn.Position = UDim2.fromOffset(14, 104)
	SelectorBtn.Size = UDim2.new(1, -28, 0, 34)
	SelectorBtn.BackgroundColor3 = theme.Background
	SelectorBtn.Text = ""
	SelectorBtn.AutoButtonColor = false
	SelectorBtn.Parent = Container
	addCorner(SelectorBtn, 8)
	addStroke(SelectorBtn, theme.Border, 1)

	local SelectorLabel = Instance.new("TextLabel")
	SelectorLabel.Position = UDim2.fromOffset(12, 0)
	SelectorLabel.Size = UDim2.new(1, -40, 1, 0)
	SelectorLabel.BackgroundTransparency = 1
	SelectorLabel.Font = theme.FontBold
	SelectorLabel.Text = "NPC: Todos (Mais próximo)"
	SelectorLabel.TextColor3 = theme.Text
	SelectorLabel.TextSize = 12
	SelectorLabel.TextXAlignment = Enum.TextXAlignment.Left
	SelectorLabel.TextTruncate = Enum.TextTruncate.AtEnd
	SelectorLabel.Parent = SelectorBtn

	local SelectorArrow = Instance.new("TextLabel")
	SelectorArrow.AnchorPoint = Vector2.new(1, 0.5)
	SelectorArrow.Position = UDim2.new(1, -10, 0.5, 0)
	SelectorArrow.Size = UDim2.fromOffset(18, 18)
	SelectorArrow.BackgroundTransparency = 1
	SelectorArrow.Font = theme.FontBold
	SelectorArrow.Text = "v"
	SelectorArrow.TextColor3 = theme.AccentLight
	SelectorArrow.TextSize = 12
	SelectorArrow.Parent = SelectorBtn

	local DropdownFrame = Instance.new("ScrollingFrame")
	DropdownFrame.Position = UDim2.fromOffset(14, 142)
	DropdownFrame.Size = UDim2.new(1, -28, 0, 0)
	DropdownFrame.BackgroundColor3 = theme.Background
	DropdownFrame.BorderSizePixel = 0
	DropdownFrame.ScrollBarThickness = 3
	DropdownFrame.ScrollBarImageColor3 = theme.Accent
	DropdownFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	DropdownFrame.CanvasSize = UDim2.fromOffset(0, 0)
	DropdownFrame.ClipsDescendants = true
	DropdownFrame.Visible = false
	DropdownFrame.Parent = Container
	addCorner(DropdownFrame, 8)
	addStroke(DropdownFrame, theme.Border, 1)

	local DropdownPadding = Instance.new("UIPadding")
	DropdownPadding.PaddingTop = UDim.new(0, 4)
	DropdownPadding.PaddingBottom = UDim.new(0, 4)
	DropdownPadding.PaddingLeft = UDim.new(0, 4)
	DropdownPadding.PaddingRight = UDim.new(0, 4)
	DropdownPadding.Parent = DropdownFrame

	local DropdownLayout = Instance.new("UIListLayout")
	DropdownLayout.SortOrder = Enum.SortOrder.LayoutOrder
	DropdownLayout.Padding = UDim.new(0, 4)
	DropdownLayout.Parent = DropdownFrame

	local InfoBox = Instance.new("Frame")
	InfoBox.Position = UDim2.fromOffset(14, 146)
	InfoBox.Size = UDim2.new(1, -28, 0, 118)
	InfoBox.BackgroundColor3 = theme.Background
	InfoBox.Parent = Container
	addCorner(InfoBox, 8)
	addStroke(InfoBox, theme.Border, 1)

	local function createInfoRow(labelText, yOffset)
		local rowLabel = Instance.new("TextLabel")
		rowLabel.Position = UDim2.fromOffset(12, yOffset)
		rowLabel.Size = UDim2.new(0.45, 0, 0, 18)
		rowLabel.BackgroundTransparency = 1
		rowLabel.Font = theme.Font
		rowLabel.Text = labelText
		rowLabel.TextColor3 = theme.TextMuted
		rowLabel.TextSize = 11
		rowLabel.TextXAlignment = Enum.TextXAlignment.Left
		rowLabel.Parent = InfoBox

		local rowValue = Instance.new("TextLabel")
		rowValue.Position = UDim2.new(0.45, 0, 0, yOffset)
		rowValue.Size = UDim2.new(0.55, -12, 0, 18)
		rowValue.BackgroundTransparency = 1
		rowValue.Font = theme.FontBold
		rowValue.Text = "--"
		rowValue.TextColor3 = theme.Text
		rowValue.TextSize = 11
		rowValue.TextXAlignment = Enum.TextXAlignment.Right
		rowValue.Parent = InfoBox

		return rowValue
	end

	local StatusValue = createInfoRow("Status:", 5)
	local AvailableValue = createInfoRow("NPCs disponíveis:", 23)
	local TargetValue = createInfoRow("Alvo:", 41)
	local HealthValue = createInfoRow("Vida do alvo:", 59)
	local DistanceValue = createInfoRow("Distância:", 77)
	local DefeatedValue = createInfoRow("Derrotados:", 95)

	local StopBtn = Instance.new("TextButton")
	StopBtn.AnchorPoint = Vector2.new(0, 1)
	StopBtn.Position = UDim2.new(0, 14, 1, -12)
	StopBtn.Size = UDim2.new(1, -28, 0, 32)
	StopBtn.BackgroundColor3 = theme.Danger
	StopBtn.BackgroundTransparency = 0.15
	StopBtn.Font = theme.FontBold
	StopBtn.Text = "STOP"
	StopBtn.TextColor3 = theme.Text
	StopBtn.TextSize = 12
	StopBtn.AutoButtonColor = false
	StopBtn.Parent = Container
	addCorner(StopBtn, 8)

	StopBtn.MouseEnter:Connect(function()
		tween(StopBtn, 0.15, { BackgroundTransparency = 0 })
	end)
	StopBtn.MouseLeave:Connect(function()
		tween(StopBtn, 0.15, { BackgroundTransparency = 0.15 })
	end)

	--// Controle Visual
	local function setVisualToggle(isOn)
		tween(ToggleBtn, 0.2, { BackgroundColor3 = isOn and theme.Accent or theme.ToggleOff })
		tween(ToggleKnob, 0.2, { Position = isOn and UDim2.new(0, 24, 0.5, 0) or UDim2.new(0, 3, 0.5, 0) })
		tween(ContainerStroke, 0.2, { Color = isOn and theme.AccentDark or theme.Border })
	end

	local function updateInfoUI(statusText, statusColor, availableCount, targetName, healthText, distanceText)
		if StatusValue.Text ~= statusText then
			StatusValue.Text = statusText
		end
		if statusColor and StatusValue.TextColor3 ~= statusColor then
			StatusValue.TextColor3 = statusColor
		end
		local countStr = tostring(availableCount or 0)
		if AvailableValue.Text ~= countStr then
			AvailableValue.Text = countStr
		end
		local targetStr = targetName or "Nenhum"
		if TargetValue.Text ~= targetStr then
			TargetValue.Text = targetStr
		end
		local hpStr = healthText or "--"
		if HealthValue.Text ~= hpStr then
			HealthValue.Text = hpStr
		end
		local distStr = distanceText or "--"
		if DistanceValue.Text ~= distStr then
			DistanceValue.Text = distStr
		end
		local killedStr = tostring(state.DefeatedCount)
		if DefeatedValue.Text ~= killedStr then
			DefeatedValue.Text = killedStr
		end
	end

	local function clearTargetBox()
		if state.TargetBox then
			safeCall(function()
				state.TargetBox:Destroy()
			end)
			state.TargetBox = nil
		end
	end

	local function disconnectTargetDeath()
		if state.TargetDiedConn then
			safeCall(function()
				state.TargetDiedConn:Disconnect()
			end)
			state.TargetDiedConn = nil
		end
	end

	-- SelectionBox tem custo zero de pós-processamento (não derruba FPS como Highlight)
	local function applyTargetBox(targetModel)
		if state.CurrentTarget == targetModel and state.TargetBox and state.TargetBox.Adornee == targetModel then
			return
		end
		clearTargetBox()

		if targetModel and targetModel.Parent then
			safeCall(function()
				local box = Instance.new("SelectionBox")
				box.Name = "CloverNpcTarget"
				box.Color3 = theme.AccentLight
				box.LineThickness = 0.04
				box.SurfaceColor3 = theme.Accent
				box.SurfaceTransparency = 0.85
				box.Adornee = targetModel
				box.Parent = targetModel
				state.TargetBox = box
			end)
		end
	end

	local function stopFly()
		state.FlyGoalPos = nil
		if state.FlyVelocity then
			safeCall(function()
				state.FlyVelocity:Destroy()
			end)
			state.FlyVelocity = nil
		end
		if state.FlyAttachment then
			safeCall(function()
				state.FlyAttachment:Destroy()
			end)
			state.FlyAttachment = nil
		end
		local _, _, humanoid = getPlayerCharacterParts()
		if humanoid and humanoid.PlatformStand then
			safeCall(function()
				humanoid.PlatformStand = false
			end)
		end
	end

	local function ensureFlyPhysics(playerRoot, playerHumanoid)
		if not playerRoot or not playerHumanoid then
			return false
		end
		if state.FlyVelocity and state.FlyVelocity.Parent == playerRoot and state.FlyAttachment and state.FlyAttachment.Parent == playerRoot then
			if not playerHumanoid.PlatformStand then
				playerHumanoid.PlatformStand = true
			end
			return true
		end

		stopFly()

		local ok = safeCall(function()
			local att = Instance.new("Attachment")
			att.Name = "CloverFlyAttachment"
			att.Parent = playerRoot

			local lv = Instance.new("LinearVelocity")
			lv.Name = "CloverFlyVelocity"
			lv.Attachment0 = att
			lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
			lv.RelativeTo = Enum.ActuatorRelativeTo.World
			lv.MaxForce = 100000
			lv.VectorVelocity = Vector3.zero
			lv.Parent = playerRoot

			playerHumanoid.PlatformStand = true
			state.FlyAttachment = att
			state.FlyVelocity = lv
		end)

		return ok
	end

	local function updateFlyStep()
		if not state.FlyEnabled or not state.Active then
			if state.FlyVelocity then
				stopFly()
			end
			return
		end

		local _, playerRoot, playerHumanoid = getPlayerCharacterParts()
		if not playerRoot or not playerHumanoid then
			return
		end

		if not ensureFlyPhysics(playerRoot, playerHumanoid) then
			return
		end

		if not state.FlyGoalPos then
			state.FlyVelocity.VectorVelocity = Vector3.zero
			return
		end

		local offset = state.FlyGoalPos - playerRoot.Position
		local dist = offset.Magnitude
		if dist <= 1.5 then
			state.FlyVelocity.VectorVelocity = Vector3.zero
		else
			state.FlyVelocity.VectorVelocity = (offset / dist) * flySpeed
		end
	end

	local function stopMovement()
		stopFly()
		local _, root, humanoid = getPlayerCharacterParts()
		if root and humanoid then
			safeCall(function()
				humanoid:MoveTo(root.Position)
			end)
		end
	end

	local function onTargetDefeated()
		if not state.Active then
			return
		end
		state.DefeatedCount += 1
		state.CurrentTarget = nil
		state.LastMoveTargetPos = nil
		disconnectTargetDeath()
		clearTargetBox()
		state.CollectingRewardsUntil = os.clock() + 1.5
		notify("NPC FARM", "Alvo derrotado! Buscando próximo...", 2)
	end

	local function bindTarget(targetModel)
		if state.CurrentTarget == targetModel then
			return
		end
		disconnectTargetDeath()
		state.CurrentTarget = targetModel
		applyTargetBox(targetModel)

		local humanoid = targetModel and targetModel:FindFirstChildOfClass("Humanoid")
		if humanoid then
			state.TargetDiedConn = humanoid.Died:Connect(function()
				if state.CurrentTarget == targetModel then
					onTargetDefeated()
				end
			end)
		end
	end

	local function stopFarm(reason)
		state.Active = false
		state.CurrentTarget = nil
		state.ScanElapsed = 0
		state.AttackElapsed = 0
		state.CollectingRewardsUntil = 0
		state.LastMoveTargetPos = nil
		state.FlyGoalPos = nil
		state.LastAvailableCount = 0

		if state.HeartbeatConn then
			safeCall(function()
				state.HeartbeatConn:Disconnect()
			end)
			state.HeartbeatConn = nil
		end

		disconnectTargetDeath()
		clearTargetBox()
		stopMovement()
		setVisualToggle(false)
		updateInfoUI(reason or "Desativado", theme.TextMuted, 0, "Nenhum", "--", "--")
	end

	local function moveCharacterIfNeeded(playerHumanoid, destination)
		if state.FlyEnabled then
			state.FlyGoalPos = destination + Vector3.new(0, 1.5, 0)
			return
		end
		if not state.LastMoveTargetPos or (state.LastMoveTargetPos - destination).Magnitude > 3.5 then
			state.LastMoveTargetPos = destination
			playerHumanoid:MoveTo(destination)
		end
	end

	--// Ciclo Principal O(1) enquanto tem alvo
	local function stepFarm(dt)
		if not state.Active or state.Destroyed then
			return
		end

		-- Atualiza velocidade do Fly suavemente sem custo de varredura
		if state.FlyEnabled then
			updateFlyStep()
		end

		state.ScanElapsed += dt
		state.AttackElapsed += dt

		if state.ScanElapsed < scanInterval then
			return
		end
		state.ScanElapsed = 0

		local ok, err = pcall(function()
			local character, playerRoot, playerHumanoid = getPlayerCharacterParts()
			if not character or not playerRoot or not playerHumanoid then
				updateInfoUI("Aguardando personagem...", theme.TextMuted, 0, "Nenhum", "--", "--")
				return
			end

			-- 1. Coleta rápida apenas logo após derrotar um NPC
			if os.clock() < state.CollectingRewardsUntil then
				local rewardPart, rewardDist = scanNearestReward(playerRoot.Position, rewardContainer, rewardRadius)
				if rewardPart then
					updateInfoUI("Coletando recompensa", theme.AccentLight, state.LastAvailableCount, rewardPart.Name, "--", string.format("%.1f studs", rewardDist))
					moveCharacterIfNeeded(playerHumanoid, rewardPart.Position)
					return
				else
					state.CollectingRewardsUntil = 0
				end
			end

			-- 2. Verifica se o alvo atual foi derrotado
			if state.CurrentTarget and isTargetDefeated(state.CurrentTarget) then
				onTargetDefeated()
				return
			end

			-- 3. Só escaneia o mapa se NÃO houver alvo ativo no momento
			local targetModel = state.CurrentTarget
			local targetRoot = targetModel and getNpcRoot(targetModel)

			if not targetModel or not targetRoot then
				local nearestModel, nearestRoot, _, availableCount = scanNearestNPC(playerRoot.Position, npcContainer, state.SelectedNpcName)
				state.LastAvailableCount = availableCount

				if not nearestModel or not nearestRoot then
					state.CurrentTarget = nil
					state.LastMoveTargetPos = nil
					state.FlyGoalPos = nil
					disconnectTargetDeath()
					clearTargetBox()
					updateInfoUI("Procurando alvo...", theme.AccentLight, availableCount, "Nenhum", "--", "--")
					return
				end

				bindTarget(nearestModel)
				targetModel = nearestModel
				targetRoot = nearestRoot
			end

			-- 4. Atualiza UI e executa movimentação/combate
			local targetHumanoid = targetModel:FindFirstChildOfClass("Humanoid")
			local dist = (targetRoot.Position - playerRoot.Position).Magnitude
			local hpText = targetHumanoid and string.format("%d / %d", math.max(0, math.floor(targetHumanoid.Health)), math.floor(targetHumanoid.MaxHealth)) or "--"
			local distText = string.format("%.1f studs", dist)

			if dist > attackRange then
				updateInfoUI(state.FlyEnabled and "Voando até alvo" or "Movendo até alvo", theme.AccentLight, state.LastAvailableCount, targetModel.Name, hpText, distText)
				moveCharacterIfNeeded(playerHumanoid, targetRoot.Position)
			else
				updateInfoUI("Em combate", theme.AccentLight, state.LastAvailableCount, targetModel.Name, hpText, distText)
				state.FlyGoalPos = nil
				if state.LastMoveTargetPos then
					state.LastMoveTargetPos = nil
					playerHumanoid:MoveTo(playerRoot.Position)
				end

				if state.AttackElapsed >= attackCooldown then
					state.AttackElapsed = 0
					performCombat(character, playerRoot, targetRoot)
				end
			end
		end)

		if not ok then
			warn("[CLOVER HUB - NPC FARM] Erro tratado:", err)
			stopFarm("Erro recuperado")
			notify("NPC FARM", "Execução interrompida por segurança.", 3)
		end
	end

	local function startFarm()
		if state.Active or state.Destroyed then
			return
		end
		state.Active = true
		state.ScanElapsed = scanInterval
		state.AttackElapsed = attackCooldown
		state.LastMoveTargetPos = nil
		setVisualToggle(true)
		updateInfoUI("Procurando alvo...", theme.AccentLight, 0, "Nenhum", "--", "--")

		state.HeartbeatConn = RunService.Heartbeat:Connect(stepFarm)
	end

	local function setDropdownOpen(isOpen)
		state.DropdownOpen = isOpen
		SelectorArrow.Text = isOpen and "^" or "v"

		if isOpen then
			DropdownFrame.Visible = true
			tween(DropdownFrame, 0.2, { Size = UDim2.new(1, -28, 0, 110) })
			tween(InfoBox, 0.2, { Position = UDim2.fromOffset(14, 260) })
			tween(Container, 0.2, { Size = UDim2.new(1, 0, 0, OPEN_HEIGHT) })
		else
			tween(DropdownFrame, 0.2, { Size = UDim2.new(1, -28, 0, 0) })
			tween(InfoBox, 0.2, { Position = UDim2.fromOffset(14, 146) })
			local closeTw = tween(Container, 0.2, { Size = UDim2.new(1, 0, 0, CLOSED_HEIGHT) })
			if closeTw then
				closeTw.Completed:Connect(function()
					if not state.DropdownOpen then
						DropdownFrame.Visible = false
					end
				end)
			else
				DropdownFrame.Visible = false
			end
		end
	end

	local function selectNpcFilter(npcName)
		state.SelectedNpcName = npcName
		SelectorLabel.Text = npcName and ("NPC: " .. npcName) or "NPC: Todos (Mais próximo)"

		-- Se estiver ativo e o alvo atual não for o selecionado, troca imediatamente
		if state.Active and state.CurrentTarget and npcName and state.CurrentTarget.Name ~= npcName then
			state.CurrentTarget = nil
			state.LastMoveTargetPos = nil
			state.FlyGoalPos = nil
			disconnectTargetDeath()
			clearTargetBox()
		end

		setDropdownOpen(false)
		notify("NPC FARM", npcName and ("Alvo definido: " .. npcName) or "Alvo: Todos (Mais próximo)", 2)
	end

	local function populateDropdown()
		for _, child in ipairs(DropdownFrame:GetChildren()) do
			if child:IsA("TextButton") then
				child:Destroy()
			end
		end

		local function addOption(labelText, npcValue, order)
			local opt = Instance.new("TextButton")
			opt.LayoutOrder = order
			opt.Size = UDim2.new(1, 0, 0, 26)
			opt.BackgroundColor3 = (state.SelectedNpcName == npcValue) and theme.AccentDark or theme.Surface
			opt.BackgroundTransparency = (state.SelectedNpcName == npcValue) and 0.35 or 0
			opt.Font = theme.Font
			opt.Text = "  " .. labelText
			opt.TextColor3 = theme.Text
			opt.TextSize = 11
			opt.TextXAlignment = Enum.TextXAlignment.Left
			opt.AutoButtonColor = false
			opt.Parent = DropdownFrame
			addCorner(opt, 6)

			opt.MouseEnter:Connect(function()
				if state.SelectedNpcName ~= npcValue then
					tween(opt, 0.12, { BackgroundColor3 = theme.SurfaceHover })
				end
			end)
			opt.MouseLeave:Connect(function()
				if state.SelectedNpcName ~= npcValue then
					tween(opt, 0.12, { BackgroundColor3 = theme.Surface })
				end
			end)
			opt.MouseButton1Click:Connect(function()
				selectNpcFilter(npcValue)
			end)
		end

		addOption("Todos (Mais próximo)", nil, 0)
		local names = getUniqueNpcNames(npcContainer)
		for i, name in ipairs(names) do
			addOption(name, name, i)
		end
	end

	SelectorBtn.MouseButton1Click:Connect(function()
		if not state.DropdownOpen then
			populateDropdown()
		end
		setDropdownOpen(not state.DropdownOpen)
	end)

	FlyRow.MouseButton1Click:Connect(function()
		state.FlyEnabled = not state.FlyEnabled
		tween(FlyTrack, 0.2, { BackgroundColor3 = state.FlyEnabled and theme.Accent or theme.ToggleOff })
		tween(FlyKnob, 0.2, { Position = state.FlyEnabled and UDim2.new(0, 21, 0.5, 0) or UDim2.new(0, 3, 0.5, 0) })
		if not state.FlyEnabled then
			stopFly()
		end
		notify("NPC FARM", state.FlyEnabled and "Fly até NPC: ON" or "Fly até NPC: OFF", 2)
	end)

	ToggleBtn.MouseButton1Click:Connect(function()
		if state.Active then
			stopFarm("Desativado")
			notify("NPC FARM", "Status: OFF", 2)
		else
			startFarm()
			notify("NPC FARM", "Status: ON", 2)
		end
	end)

	StopBtn.MouseButton1Click:Connect(function()
		stopFarm("Interrompido (STOP)")
		notify("NPC FARM", "Sistema interrompido imediatamente.", 2.5)
	end)

	updateInfoUI("Desativado", theme.TextMuted, 0, "Nenhum", "--", "--")

	return {
		Stop = function()
			stopFarm("Desativado")
		end,
		Destroy = function()
			state.Destroyed = true
			stopFarm("Desativado")
			safeCall(function()
				Container:Destroy()
			end)
		end,
	}
end

return NpcFarm
