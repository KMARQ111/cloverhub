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

local function isQuestNPC(model)
	if not model or not model.Parent then
		return false
	end

	if model:FindFirstChildOfClass("ForceField") then
		return true
	end

	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid and (humanoid.MaxHealth == math.huge or humanoid.MaxHealth >= 1e7) then
		return true
	end

	if model:FindFirstChildWhichIsA("ProximityPrompt", true)
		or model:FindFirstChildWhichIsA("ClickDetector", true)
		or model:FindFirstChildWhichIsA("Dialog", true)
	then
		return true
	end

	local nameLower = string.lower(model.Name)
	if string.find(nameLower, "quest", 1, true)
		or string.find(nameLower, "mission", 1, true)
		or string.find(nameLower, "missao", 1, true)
		or string.find(nameLower, "giver", 1, true)
		or string.find(nameLower, "shop", 1, true)
		or string.find(nameLower, "vendor", 1, true)
		or string.find(nameLower, "guide", 1, true)
	then
		return true
	end

	if model.Parent then
		local parentLower = string.lower(model.Parent.Name)
		if string.find(parentLower, "quest", 1, true)
			or string.find(parentLower, "shop", 1, true)
			or string.find(parentLower, "safe", 1, true)
		then
			return true
		end
	end

	return false
end

-- Busca rasa em pastas (até 3 níveis), separando inimigos de NPCs de missão
local function scanNearestNPC(originPosition, npcContainer, selectedName, wantQuestOnly)
	local container = (npcContainer and npcContainer.Parent) and npcContainer or findDefaultNpcContainer()
	local nearestModel = nil
	local nearestRoot = nil
	local nearestDist = math.huge
	local availableCount = 0

	local function checkModel(model)
		if isValidNPC(model) then
			local isQuest = isQuestNPC(model)
			if wantQuestOnly then
				if not isQuest then
					return
				end
			else
				if isQuest then
					return
				end
			end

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

local function getUniqueNpcNames(npcContainer, wantQuestOnly)
	local container = (npcContainer and npcContainer.Parent) and npcContainer or findDefaultNpcContainer()
	local seen = {}
	local names = {}

	local function scanFolder(folder, depth)
		if depth > 3 then
			return
		end
		for _, child in ipairs(folder:GetChildren()) do
			if child:IsA("Model") and isValidNPC(child) then
				local isQuest = isQuestNPC(child)
				local matchesRole = wantQuestOnly and isQuest or (not wantQuestOnly and not isQuest)
				if matchesRole and not seen[child.Name] then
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
		QuestFlying = false,
		Destroyed = false,
		SelectedNpcName = nil, -- nil = Todos os inimigos
		SelectedQuestName = nil, -- Nome do NPC de missão
		QuestTargetModel = nil,
		DropdownMode = nil, -- "enemy" | "quest" | nil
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
	SubLbl.Text = "Fly obrigatório, combate e coleta"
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

	-- Seletor de Inimigo (Farm)
	local SelectorBtn = Instance.new("TextButton")
	SelectorBtn.Position = UDim2.fromOffset(14, 62)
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
	SelectorLabel.Text = "Inimigo: Todos (Mais próximo)"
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

	-- Seletor de NPC de Missão + Botão Ir
	local QuestSelectorBtn = Instance.new("TextButton")
	QuestSelectorBtn.Position = UDim2.fromOffset(14, 104)
	QuestSelectorBtn.Size = UDim2.new(1, -92, 0, 34)
	QuestSelectorBtn.BackgroundColor3 = theme.Background
	QuestSelectorBtn.Text = ""
	QuestSelectorBtn.AutoButtonColor = false
	QuestSelectorBtn.Parent = Container
	addCorner(QuestSelectorBtn, 8)
	addStroke(QuestSelectorBtn, theme.Border, 1)

	local QuestSelectorLabel = Instance.new("TextLabel")
	QuestSelectorLabel.Position = UDim2.fromOffset(12, 0)
	QuestSelectorLabel.Size = UDim2.new(1, -36, 1, 0)
	QuestSelectorLabel.BackgroundTransparency = 1
	QuestSelectorLabel.Font = theme.FontBold
	QuestSelectorLabel.Text = "Missão: Selecionar NPC"
	QuestSelectorLabel.TextColor3 = theme.Text
	QuestSelectorLabel.TextSize = 12
	QuestSelectorLabel.TextXAlignment = Enum.TextXAlignment.Left
	QuestSelectorLabel.TextTruncate = Enum.TextTruncate.AtEnd
	QuestSelectorLabel.Parent = QuestSelectorBtn

	local QuestSelectorArrow = Instance.new("TextLabel")
	QuestSelectorArrow.AnchorPoint = Vector2.new(1, 0.5)
	QuestSelectorArrow.Position = UDim2.new(1, -10, 0.5, 0)
	QuestSelectorArrow.Size = UDim2.fromOffset(18, 18)
	QuestSelectorArrow.BackgroundTransparency = 1
	QuestSelectorArrow.Font = theme.FontBold
	QuestSelectorArrow.Text = "v"
	QuestSelectorArrow.TextColor3 = theme.AccentLight
	QuestSelectorArrow.TextSize = 12
	QuestSelectorArrow.Parent = QuestSelectorBtn

	local GoQuestBtn = Instance.new("TextButton")
	GoQuestBtn.AnchorPoint = Vector2.new(1, 0)
	GoQuestBtn.Position = UDim2.new(1, -14, 0, 104)
	GoQuestBtn.Size = UDim2.fromOffset(58, 34)
	GoQuestBtn.BackgroundColor3 = theme.AccentDark
	GoQuestBtn.Font = theme.FontBold
	GoQuestBtn.Text = "Ir"
	GoQuestBtn.TextColor3 = theme.Text
	GoQuestBtn.TextSize = 12
	GoQuestBtn.AutoButtonColor = false
	GoQuestBtn.Parent = Container
	addCorner(GoQuestBtn, 8)

	GoQuestBtn.MouseEnter:Connect(function()
		tween(GoQuestBtn, 0.15, { BackgroundColor3 = theme.Accent })
	end)
	GoQuestBtn.MouseLeave:Connect(function()
		tween(GoQuestBtn, 0.15, { BackgroundColor3 = theme.AccentDark })
	end)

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
		if not state.Active and not state.QuestFlying then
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
		state.FlyGoalPos = nil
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
		state.QuestFlying = false
		state.QuestTargetModel = nil
		state.CurrentTarget = nil
		state.ScanElapsed = 0
		state.AttackElapsed = 0
		state.CollectingRewardsUntil = 0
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

	local function flyTowardWithObstacleAvoidance(character, playerRoot, destination, targetModel)
		local toDest = destination - playerRoot.Position
		local dist = toDest.Magnitude
		if dist <= 0.5 then
			state.FlyGoalPos = destination
			return
		end

		-- Verifica se há montanha/parede na frente para subir por cima
		local okHit, hitResult = pcall(function()
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			local exclude = { character }
			if targetModel then
				table.insert(exclude, targetModel)
			end
			params.FilterDescendantsInstances = exclude
			local checkDir = toDest.Unit * math.min(20, dist)
			return workspace:Raycast(playerRoot.Position, checkDir, params)
		end)

		if okHit and hitResult then
			local horizontal = Vector3.new(toDest.X, 0, toDest.Z)
			local stepHoriz = horizontal.Magnitude > 0.1 and (horizontal.Unit * 14) or Vector3.zero
			state.FlyGoalPos = playerRoot.Position + stepHoriz + Vector3.new(0, 28, 0)
		else
			-- Mantém leve elevação enquanto está longe para passar livremente por relevos
			local altitudeOffset = (dist > 18) and math.max(2, destination.Y - playerRoot.Position.Y + 6) or 2
			state.FlyGoalPos = Vector3.new(destination.X, destination.Y + ((dist > 18) and 6 or 2), destination.Z)
		end
	end

	--// Ciclo Principal (Fly obrigatório + Quest Fly + O(1) enquanto tem alvo)
	local function stepFarm(dt)
		if (not state.Active and not state.QuestFlying) or state.Destroyed then
			return
		end

		-- Atualiza velocidade do Fly suavemente em todo frame
		updateFlyStep()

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

			-- Modo 0: Voando até o NPC de missão selecionado
			if state.QuestFlying then
				local questModel = state.QuestTargetModel
				local questRoot = questModel and getNpcRoot(questModel)
				if not questModel or not questRoot then
					stopFarm("NPC de missão perdido")
					return
				end

				local dist = (questRoot.Position - playerRoot.Position).Magnitude
				local distText = string.format("%.1f studs", dist)

				if dist > 6 then
					updateInfoUI("Indo até missão", theme.AccentLight, 1, questModel.Name, "Missão", distText)
					flyTowardWithObstacleAvoidance(character, playerRoot, questRoot.Position, questModel)
				else
					stopFarm("Chegou na missão")
					notify("NPC MISSÃO", "Chegou até " .. questModel.Name .. "!", 2.5)
				end
				return
			end

			-- 1. Coleta rápida apenas logo após derrotar um NPC
			if os.clock() < state.CollectingRewardsUntil then
				local rewardPart, rewardDist = scanNearestReward(playerRoot.Position, rewardContainer, rewardRadius)
				if rewardPart then
					updateInfoUI("Coletando recompensa", theme.AccentLight, state.LastAvailableCount, rewardPart.Name, "--", string.format("%.1f studs", rewardDist))
					flyTowardWithObstacleAvoidance(character, playerRoot, rewardPart.Position, nil)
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

			-- 3. Só escaneia o mapa se NÃO houver alvo ativo no momento (apenas inimigos)
			local targetModel = state.CurrentTarget
			local targetRoot = targetModel and getNpcRoot(targetModel)

			if not targetModel or not targetRoot then
				local nearestModel, nearestRoot, _, availableCount = scanNearestNPC(playerRoot.Position, npcContainer, state.SelectedNpcName, false)
				state.LastAvailableCount = availableCount

				if not nearestModel or not nearestRoot then
					state.CurrentTarget = nil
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

			-- 4. Atualiza UI e executa Fly/combate
			local targetHumanoid = targetModel:FindFirstChildOfClass("Humanoid")
			local dist = (targetRoot.Position - playerRoot.Position).Magnitude
			local hpText = targetHumanoid and string.format("%d / %d", math.max(0, math.floor(targetHumanoid.Health)), math.floor(targetHumanoid.MaxHealth)) or "--"
			local distText = string.format("%.1f studs", dist)

			if dist > attackRange then
				updateInfoUI("Voando até alvo", theme.AccentLight, state.LastAvailableCount, targetModel.Name, hpText, distText)
				flyTowardWithObstacleAvoidance(character, playerRoot, targetRoot.Position, targetModel)
			else
				updateInfoUI("Em combate", theme.AccentLight, state.LastAvailableCount, targetModel.Name, hpText, distText)
				state.FlyGoalPos = nil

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
		if state.QuestFlying then
			stopFarm("Desativado")
		end
		state.Active = true
		state.ScanElapsed = scanInterval
		state.AttackElapsed = attackCooldown
		setVisualToggle(true)
		updateInfoUI("Procurando alvo...", theme.AccentLight, 0, "Nenhum", "--", "--")

		state.HeartbeatConn = RunService.Heartbeat:Connect(stepFarm)
	end

	local function startQuestFly()
		if state.Destroyed then
			return
		end
		if not state.SelectedQuestName then
			notify("NPC MISSÃO", "Selecione um NPC de missão primeiro.", 2.5)
			return
		end

		local _, playerRoot = getPlayerCharacterParts()
		if not playerRoot then
			notify("NPC MISSÃO", "Personagem não encontrado.", 2.5)
			return
		end

		local questModel = scanNearestNPC(playerRoot.Position, npcContainer, state.SelectedQuestName, true)
		if not questModel then
			notify("NPC MISSÃO", "NPC de missão não encontrado no mapa.", 2.5)
			return
		end

		stopFarm("Indo até missão")
		state.QuestFlying = true
		state.QuestTargetModel = questModel
		state.ScanElapsed = scanInterval
		applyTargetBox(questModel)
		updateInfoUI("Indo até missão", theme.AccentLight, 1, questModel.Name, "Missão", "--")
		state.HeartbeatConn = RunService.Heartbeat:Connect(stepFarm)
		notify("NPC MISSÃO", "Voando até " .. questModel.Name, 2)
	end

	local function setDropdownMode(mode)
		state.DropdownMode = mode
		SelectorArrow.Text = (mode == "enemy") and "^" or "v"
		QuestSelectorArrow.Text = (mode == "quest") and "^" or "v"

		if mode ~= nil then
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
					if state.DropdownMode == nil then
						DropdownFrame.Visible = false
					end
				end)
			else
				DropdownFrame.Visible = false
			end
		end
	end

	local function selectEnemyFilter(npcName)
		state.SelectedNpcName = npcName
		SelectorLabel.Text = npcName and ("Inimigo: " .. npcName) or "Inimigo: Todos (Mais próximo)"

		if state.Active and state.CurrentTarget and npcName and state.CurrentTarget.Name ~= npcName then
			state.CurrentTarget = nil
			state.FlyGoalPos = nil
			disconnectTargetDeath()
			clearTargetBox()
		end

		setDropdownMode(nil)
		notify("NPC FARM", npcName and ("Inimigo: " .. npcName) or "Inimigos: Todos", 2)
	end

	local function selectQuestNpc(npcName)
		state.SelectedQuestName = npcName
		QuestSelectorLabel.Text = npcName and ("Missão: " .. npcName) or "Missão: Selecionar NPC"
		setDropdownMode(nil)
		if npcName then
			notify("NPC MISSÃO", "Selecionado: " .. npcName, 2)
		end
	end

	local function populateDropdown(mode)
		for _, child in ipairs(DropdownFrame:GetChildren()) do
			if child:IsA("TextButton") then
				child:Destroy()
			end
		end

		local isQuestMode = (mode == "quest")
		local currentVal = isQuestMode and state.SelectedQuestName or state.SelectedNpcName

		local function addOption(labelText, npcValue, order)
			local opt = Instance.new("TextButton")
			opt.LayoutOrder = order
			opt.Size = UDim2.new(1, 0, 0, 26)
			opt.BackgroundColor3 = (currentVal == npcValue) and theme.AccentDark or theme.Surface
			opt.BackgroundTransparency = (currentVal == npcValue) and 0.35 or 0
			opt.Font = theme.Font
			opt.Text = "  " .. labelText
			opt.TextColor3 = theme.Text
			opt.TextSize = 11
			opt.TextXAlignment = Enum.TextXAlignment.Left
			opt.AutoButtonColor = false
			opt.Parent = DropdownFrame
			addCorner(opt, 6)

			opt.MouseEnter:Connect(function()
				if currentVal ~= npcValue then
					tween(opt, 0.12, { BackgroundColor3 = theme.SurfaceHover })
				end
			end)
			opt.MouseLeave:Connect(function()
				if currentVal ~= npcValue then
					tween(opt, 0.12, { BackgroundColor3 = theme.Surface })
				end
			end)
			opt.MouseButton1Click:Connect(function()
				if isQuestMode then
					selectQuestNpc(npcValue)
				else
					selectEnemyFilter(npcValue)
				end
			end)
		end

		if not isQuestMode then
			addOption("Todos (Mais próximo)", nil, 0)
		end

		local names = getUniqueNpcNames(npcContainer, isQuestMode)
		if isQuestMode and #names == 0 then
			addOption("Nenhum NPC de missão encontrado", nil, 0)
			return
		end

		for i, name in ipairs(names) do
			addOption(name, name, i)
		end
	end

	SelectorBtn.MouseButton1Click:Connect(function()
		if state.DropdownMode == "enemy" then
			setDropdownMode(nil)
		else
			populateDropdown("enemy")
			setDropdownMode("enemy")
		end
	end)

	QuestSelectorBtn.MouseButton1Click:Connect(function()
		if state.DropdownMode == "quest" then
			setDropdownMode(nil)
		else
			populateDropdown("quest")
			setDropdownMode("quest")
		end
	end)

	GoQuestBtn.MouseButton1Click:Connect(startQuestFly)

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
