--// CLOVER HUB - Módulo NPC FARM (Luau)
--// Compatível com Xeno Executor e Roblox Studio (experiência própria de testes)
--// Não modifica o arquivo principal Cloverhub.txt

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
--// PROTEÇÃO DE API & UTILITÁRIOS SEGUROS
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
--// FUNÇÕES DE IDENTIFICAÇÃO, COMBATE E COLETA
--// ==========================================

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
	return model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart or model:FindFirstChild("Torso") or model:FindFirstChild("UpperTorso")
end

local function isValidNPC(model)
	if not model or not model.Parent or not model:IsA("Model") then
		return false
	end
	-- Ignora o personagem do próprio jogador e de outros players
	if Players:GetPlayerFromCharacter(model) ~= nil then
		return false
	end

	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = getNpcRoot(model)
	if not humanoid or not root then
		return false
	end

	return humanoid.Health > 0
end

local function getAvailableNPCs(npcContainer)
	local npcs = {}
	local container = (npcContainer and npcContainer.Parent) and npcContainer or workspace

	local ok, descendants = pcall(function()
		return container:GetDescendants()
	end)
	if not ok or type(descendants) ~= "table" then
		return npcs
	end

	for _, obj in ipairs(descendants) do
		if obj:IsA("Model") and isValidNPC(obj) then
			table.insert(npcs, obj)
		end
	end

	return npcs
end

local function findNearestNPC(originPosition, npcs)
	local nearestModel = nil
	local nearestRoot = nil
	local nearestDistance = math.huge

	for _, npc in ipairs(npcs) do
		local root = getNpcRoot(npc)
		if root then
			local dist = (root.Position - originPosition).Magnitude
			if dist < nearestDistance then
				nearestDistance = dist
				nearestModel = npc
				nearestRoot = root
			end
		end
	end

	return nearestModel, nearestRoot, nearestDistance
end

local function isTargetDefeated(model)
	if not model or not model.Parent then
		return true
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return true
	end
	return false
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
	-- Orienta o personagem na direção horizontal do alvo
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

local function findNearestReward(originPosition, rewardContainer, maxRadius)
	local container = (rewardContainer and rewardContainer.Parent) and rewardContainer or workspace
	local nearestPart = nil
	local nearestDist = maxRadius or 45

	local ok, children = pcall(function()
		return container:GetDescendants()
	end)
	if not ok or type(children) ~= "table" then
		return nil, math.huge
	end

	for _, obj in ipairs(children) do
		local part = nil
		if obj:IsA("BasePart") and obj.Parent ~= LocalPlayer.Character then
			local nameLower = string.lower(obj.Name)
			if string.find(nameLower, "drop") or string.find(nameLower, "coin") or string.find(nameLower, "reward") or string.find(nameLower, "loot") or obj:FindFirstChildOfClass("TouchTransmitter") then
				-- Evita pegar partes de NPCs vivos ou do mapa
				if not obj.Parent:FindFirstChildOfClass("Humanoid") then
					part = obj
				end
			end
		end

		if part then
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
	local npcContainer = options.NpcFolder or workspace:FindFirstChild("NPCs") or workspace
	local rewardContainer = options.RewardFolder or workspace:FindFirstChild("Drops") or workspace:FindFirstChild("Rewards") or workspace
	local attackRange = options.AttackRange or 6
	local scanInterval = options.ScanInterval or 0.2
	local attackCooldown = options.AttackCooldown or 0.35
	local rewardRadius = options.RewardRadius or 45

	local state = {
		Active = false,
		Destroyed = false,
		CurrentTarget = nil,
		TargetDiedConn = nil,
		HeartbeatConn = nil,
		TargetHighlight = nil,
		ScanElapsed = 0,
		AttackElapsed = 0,
		CollectingRewardsUntil = 0,
		DefeatedCount = 0,
	}

	--// Interface do Módulo (compatível com FarmingPage)
	local Container = Instance.new("Frame")
	Container.Name = "NpcFarmModule"
	Container.Size = UDim2.new(1, 0, 0, 236)
	Container.BackgroundColor3 = theme.Surface
	Container.Parent = parent
	addCorner(Container, 10)
	local ContainerStroke = addStroke(Container, theme.Border, 1)

	-- Cabeçalho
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

	-- Divisor
	local Divider = Instance.new("Frame")
	Divider.Position = UDim2.fromOffset(14, 54)
	Divider.Size = UDim2.new(1, -28, 0, 1)
	Divider.BackgroundColor3 = theme.Border
	Divider.BorderSizePixel = 0
	Divider.Parent = Container

	-- Painel de Informações
	local InfoBox = Instance.new("Frame")
	InfoBox.Position = UDim2.fromOffset(14, 64)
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

	-- Botão STOP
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

	--// Controle Visual e Limpeza
	local function setVisualToggle(isOn)
		tween(ToggleBtn, 0.2, { BackgroundColor3 = isOn and theme.Accent or theme.ToggleOff })
		tween(ToggleKnob, 0.2, { Position = isOn and UDim2.new(0, 24, 0.5, 0) or UDim2.new(0, 3, 0.5, 0) })
		tween(ContainerStroke, 0.2, { Color = isOn and theme.AccentDark or theme.Border })
	end

	local function updateInfoUI(statusText, statusColor, availableCount, targetName, healthText, distanceText)
		StatusValue.Text = statusText
		StatusValue.TextColor3 = statusColor or theme.Text
		AvailableValue.Text = tostring(availableCount or 0)
		TargetValue.Text = targetName or "Nenhum"
		HealthValue.Text = healthText or "--"
		DistanceValue.Text = distanceText or "--"
		DefeatedValue.Text = tostring(state.DefeatedCount)
	end

	local function clearTargetHighlight()
		if state.TargetHighlight then
			safeCall(function()
				state.TargetHighlight:Destroy()
			end)
			state.TargetHighlight = nil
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

	local function applyTargetHighlight(targetModel)
		if state.CurrentTarget == targetModel and state.TargetHighlight and state.TargetHighlight.Adornee == targetModel then
			return
		end
		clearTargetHighlight()

		if targetModel and targetModel.Parent then
			safeCall(function()
				local highlight = Instance.new("Highlight")
				highlight.Name = "CloverNpcTarget"
				highlight.FillColor = theme.Accent
				highlight.FillTransparency = 0.6
				highlight.OutlineColor = theme.AccentLight
				highlight.OutlineTransparency = 0
				highlight.Adornee = targetModel
				highlight.Parent = targetModel
				state.TargetHighlight = highlight
			end)
		end
	end

	local function stopMovement()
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
		disconnectTargetDeath()
		clearTargetHighlight()
		-- Abre uma janela curta para coletar recompensas próximas antes de buscar novo alvo
		state.CollectingRewardsUntil = os.clock() + 1.5
		notify("NPC FARM", "Alvo derrotado! Coletando recompensas...", 2)
	end

	local function bindTarget(targetModel)
		if state.CurrentTarget == targetModel then
			return
		end
		disconnectTargetDeath()
		state.CurrentTarget = targetModel
		applyTargetHighlight(targetModel)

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

		if state.HeartbeatConn then
			safeCall(function()
				state.HeartbeatConn:Disconnect()
			end)
			state.HeartbeatConn = nil
		end

		disconnectTargetDeath()
		clearTargetHighlight()
		stopMovement()
		setVisualToggle(false)
		updateInfoUI(reason or "Desativado", theme.TextMuted, 0, "Nenhum", "--", "--")
	end

	--// Ciclo Principal (Heartbeat com proteção de erros)
	local function stepFarm(dt)
		if not state.Active or state.Destroyed then
			return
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

			-- 1. Coleta de recompensas após derrotar um NPC
			if os.clock() < state.CollectingRewardsUntil then
				local rewardPart, rewardDist = findNearestReward(playerRoot.Position, rewardContainer, rewardRadius)
				if rewardPart then
					updateInfoUI("Coletando recompensa", theme.AccentLight, 0, rewardPart.Name, "--", string.format("%.1f studs", rewardDist))
					playerHumanoid:MoveTo(rewardPart.Position)
					return
				else
					state.CollectingRewardsUntil = 0
				end
			end

			-- 2. Verifica se o alvo atual foi derrotado ou removido
			if state.CurrentTarget and isTargetDefeated(state.CurrentTarget) then
				onTargetDefeated()
				return
			end

			-- 3. Identifica NPCs disponíveis e seleciona o mais próximo
			local availableNPCs = getAvailableNPCs(npcContainer)
			local targetModel = state.CurrentTarget
			local targetRoot = targetModel and getNpcRoot(targetModel)

			if not targetModel or not targetRoot or isTargetDefeated(targetModel) then
				local nearestModel, nearestRoot = findNearestNPC(playerRoot.Position, availableNPCs)
				if not nearestModel or not nearestRoot then
					state.CurrentTarget = nil
					disconnectTargetDeath()
					clearTargetHighlight()
					updateInfoUI("Procurando alvo...", theme.AccentLight, #availableNPCs, "Nenhum", "--", "--")
					return
				end
				bindTarget(nearestModel)
				targetModel = nearestModel
				targetRoot = nearestRoot
			end

			-- 4. Atualiza dados do alvo na interface
			local targetHumanoid = targetModel:FindFirstChildOfClass("Humanoid")
			local dist = (targetRoot.Position - playerRoot.Position).Magnitude
			local hpText = targetHumanoid and string.format("%d / %d", math.max(0, math.floor(targetHumanoid.Health)), math.floor(targetHumanoid.MaxHealth)) or "--"
			local distText = string.format("%.1f studs", dist)

			-- 5. Movimentação até o alvo ou Combate dentro do alcance
			if dist > attackRange then
				updateInfoUI("Movendo até alvo", theme.AccentLight, #availableNPCs, targetModel.Name, hpText, distText)
				playerHumanoid:MoveTo(targetRoot.Position)
			else
				updateInfoUI("Em combate", theme.AccentLight, #availableNPCs, targetModel.Name, hpText, distText)
				playerHumanoid:MoveTo(playerRoot.Position)

				if state.AttackElapsed >= attackCooldown then
					state.AttackElapsed = 0
					performCombat(character, playerRoot, targetRoot)
				end
			end
		end)

		if not ok then
			-- Proteção contra travamentos: registra aviso sem derrubar o Hub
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
		setVisualToggle(true)
		updateInfoUI("Procurando alvo...", theme.AccentLight, 0, "Nenhum", "--", "--")

		state.HeartbeatConn = RunService.Heartbeat:Connect(stepFarm)
	end

	--// Eventos da Interface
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
