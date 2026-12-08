--// CLOVER HUB
--// Minimalist Dark & Purple UI for Roblox (Luau)
--// No external libraries required

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")

local LocalPlayer = Players.LocalPlayer

--// Theme Configuration
local Theme = {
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

--// State & Cleanup Registry
local HubState = {
	Minimized = false,
	Visible = true,
	Closed = false,
	NotificationsEnabled = true,
	CurrentTab = nil,
	Connections = {},
	FeatureStates = {
		ESP = false,
		Fullbright = false,
		FOVBoost = false,
		AntiAFK = false,
		SpeedBoost = false,
		AutoJump = false,
		RainbowAccent = false,
	},
}

local function trackConnection(conn)
	table.insert(HubState.Connections, conn)
	return conn
end

local function tween(obj, duration, props, style, direction)
	local info = TweenInfo.new(
		duration or 0.22,
		style or Enum.EasingStyle.Quint,
		direction or Enum.EasingDirection.Out
	)
	local t = TweenService:Create(obj, info, props)
	t:Play()
	return t
end

local function addCorner(parent, radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius or 8)
	corner.Parent = parent
	return corner
end

local function addStroke(parent, color, thickness, transparency)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color or Theme.Border
	stroke.Thickness = thickness or 1
	stroke.Transparency = transparency or 0
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = parent
	return stroke
end

local function getGuiParent()
	if LocalPlayer then
		local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui", 5)
		if playerGui then
			return playerGui
		end
	end
	local ok, coreGui = pcall(function()
		return game:GetService("CoreGui")
	end)
	if ok and coreGui then
		return coreGui
	end
	return nil
end

local GuiParent = getGuiParent()
if not GuiParent then
	warn("[CLOVER HUB] Could not find PlayerGui or CoreGui.")
	return
end

-- Remove previous instance if re-executed
local existing = GuiParent:FindFirstChild("CloverHubUI")
if existing then
	existing:Destroy()
end

--// Root ScreenGui
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "CloverHubUI"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = GuiParent

--// Notification Container
local NotifyContainer = Instance.new("Frame")
NotifyContainer.Name = "Notifications"
NotifyContainer.AnchorPoint = Vector2.new(1, 1)
NotifyContainer.Position = UDim2.new(1, -20, 1, -20)
NotifyContainer.Size = UDim2.fromOffset(290, 400)
NotifyContainer.BackgroundTransparency = 1
NotifyContainer.Parent = ScreenGui

local NotifyLayout = Instance.new("UIListLayout")
NotifyLayout.SortOrder = Enum.SortOrder.LayoutOrder
NotifyLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
NotifyLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
NotifyLayout.Padding = UDim.new(0, 8)
NotifyLayout.Parent = NotifyContainer

local function notify(title, message, duration)
	if not HubState.NotificationsEnabled or HubState.Closed then
		return
	end
	duration = duration or 3

	local card = Instance.new("Frame")
	card.Size = UDim2.fromOffset(280, 66)
	card.BackgroundColor3 = Theme.Surface
	card.BackgroundTransparency = 1
	card.ClipsDescendants = true
	card.Parent = NotifyContainer
	addCorner(card, 10)

	local stroke = addStroke(card, Theme.Border, 1, 1)

	local accentBar = Instance.new("Frame")
	accentBar.Size = UDim2.new(0, 4, 1, 0)
	accentBar.BackgroundColor3 = Theme.Accent
	accentBar.BorderSizePixel = 0
	accentBar.Parent = card

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Position = UDim2.fromOffset(14, 8)
	titleLabel.Size = UDim2.new(1, -22, 0, 18)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Font = Theme.FontBold
	titleLabel.Text = title
	titleLabel.TextColor3 = Theme.Text
	titleLabel.TextSize = 13
	titleLabel.TextXAlignment = Enum.TextXAlignment.Left
	titleLabel.TextTransparency = 1
	titleLabel.Parent = card

	local msgLabel = Instance.new("TextLabel")
	msgLabel.Position = UDim2.fromOffset(14, 28)
	msgLabel.Size = UDim2.new(1, -22, 0, 28)
	msgLabel.BackgroundTransparency = 1
	msgLabel.Font = Theme.Font
	msgLabel.Text = message
	msgLabel.TextColor3 = Theme.TextMuted
	msgLabel.TextSize = 12
	msgLabel.TextWrapped = true
	msgLabel.TextXAlignment = Enum.TextXAlignment.Left
	msgLabel.TextYAlignment = Enum.TextYAlignment.Top
	msgLabel.TextTransparency = 1
	msgLabel.Parent = card

	local progressBg = Instance.new("Frame")
	progressBg.AnchorPoint = Vector2.new(0, 1)
	progressBg.Position = UDim2.new(0, 4, 1, 0)
	progressBg.Size = UDim2.new(1, -4, 0, 2)
	progressBg.BackgroundColor3 = Theme.Accent
	progressBg.BorderSizePixel = 0
	progressBg.Parent = card

	-- Animate in
	tween(card, 0.25, { BackgroundTransparency = 0.05 })
	tween(stroke, 0.25, { Transparency = 0 })
	tween(titleLabel, 0.25, { TextTransparency = 0 })
	tween(msgLabel, 0.25, { TextTransparency = 0 })
	tween(progressBg, duration, { Size = UDim2.new(0, 0, 0, 2) }, Enum.EasingStyle.Linear)

	task.delay(duration, function()
		if not card.Parent then
			return
		end
		tween(card, 0.25, { BackgroundTransparency = 1, Size = UDim2.fromOffset(280, 0) })
		tween(stroke, 0.2, { Transparency = 1 })
		tween(titleLabel, 0.2, { TextTransparency = 1 })
		tween(msgLabel, 0.2, { TextTransparency = 1 })
		task.wait(0.26)
		if card then
			card:Destroy()
		end
	end)
end

--// Main Window
local FULL_SIZE = UDim2.fromOffset(540, 360)
local MIN_SIZE = UDim2.fromOffset(540, 46)

local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.AnchorPoint = Vector2.new(0.5, 0.5)
MainFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
MainFrame.Size = UDim2.fromOffset(540, 0) -- Starts collapsed for intro animation
MainFrame.BackgroundColor3 = Theme.Background
MainFrame.ClipsDescendants = true
MainFrame.Parent = ScreenGui
addCorner(MainFrame, 12)
local MainStroke = addStroke(MainFrame, Theme.Border, 1.2)

--// Top Bar (Draggable)
local TopBar = Instance.new("Frame")
TopBar.Name = "TopBar"
TopBar.Size = UDim2.new(1, 0, 0, 46)
TopBar.BackgroundColor3 = Theme.Surface
TopBar.BorderSizePixel = 0
TopBar.Parent = MainFrame

local TopBarDivider = Instance.new("Frame")
TopBarDivider.AnchorPoint = Vector2.new(0, 1)
TopBarDivider.Position = UDim2.new(0, 0, 1, 0)
TopBarDivider.Size = UDim2.new(1, 0, 0, 1)
TopBarDivider.BackgroundColor3 = Theme.Border
TopBarDivider.BorderSizePixel = 0
TopBarDivider.Parent = TopBar

local AccentDot = Instance.new("Frame")
AccentDot.AnchorPoint = Vector2.new(0, 0.5)
AccentDot.Position = UDim2.new(0, 16, 0.5, 0)
AccentDot.Size = UDim2.fromOffset(10, 10)
AccentDot.BackgroundColor3 = Theme.Accent
AccentDot.Parent = TopBar
addCorner(AccentDot, 99)

local TitleLabel = Instance.new("TextLabel")
TitleLabel.Position = UDim2.fromOffset(34, 0)
TitleLabel.Size = UDim2.new(0, 180, 1, 0)
TitleLabel.BackgroundTransparency = 1
TitleLabel.Font = Theme.FontBold
TitleLabel.Text = "CLOVER HUB"
TitleLabel.TextColor3 = Theme.Text
TitleLabel.TextSize = 15
TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
TitleLabel.Parent = TopBar

local VersionBadge = Instance.new("TextLabel")
VersionBadge.AnchorPoint = Vector2.new(0, 0.5)
VersionBadge.Position = UDim2.new(0, 140, 0.5, 0)
VersionBadge.Size = UDim2.fromOffset(42, 18)
VersionBadge.BackgroundColor3 = Theme.AccentDark
VersionBadge.BackgroundTransparency = 0.65
VersionBadge.Font = Theme.FontBold
VersionBadge.Text = "v1.0"
VersionBadge.TextColor3 = Theme.AccentLight
VersionBadge.TextSize = 10
VersionBadge.Parent = TopBar
addCorner(VersionBadge, 6)

--// Window Control Buttons
local function createControlBtn(text, offsetX, hoverColor)
	local btn = Instance.new("TextButton")
	btn.AnchorPoint = Vector2.new(1, 0.5)
	btn.Position = UDim2.new(1, offsetX, 0.5, 0)
	btn.Size = UDim2.fromOffset(28, 28)
	btn.BackgroundColor3 = Theme.SurfaceHover
	btn.BackgroundTransparency = 0.3
	btn.Font = Theme.FontBold
	btn.Text = text
	btn.TextColor3 = Theme.TextMuted
	btn.TextSize = 14
	btn.AutoButtonColor = false
	btn.Parent = TopBar
	addCorner(btn, 7)

	btn.MouseEnter:Connect(function()
		tween(btn, 0.15, { BackgroundColor3 = hoverColor, BackgroundTransparency = 0, TextColor3 = Theme.Text })
	end)
	btn.MouseLeave:Connect(function()
		tween(btn, 0.15, { BackgroundColor3 = Theme.SurfaceHover, BackgroundTransparency = 0.3, TextColor3 = Theme.TextMuted })
	end)

	return btn
end

local MinimizeBtn = createControlBtn("-", -46, Theme.Accent)
local CloseBtn = createControlBtn("×", -12, Theme.Danger)

--// Draggable Window Logic
do
	local dragging = false
	local dragStart
	local startPos

	trackConnection(TopBar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = MainFrame.Position

			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
				end
			end)
		end
	end))

	trackConnection(UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - dragStart
			MainFrame.Position = UDim2.new(
				startPos.X.Scale,
				startPos.X.Offset + delta.X,
				startPos.Y.Scale,
				startPos.Y.Offset + delta.Y
			)
		end
	end))
end

--// Body Container
local Body = Instance.new("Frame")
Body.Name = "Body"
Body.Position = UDim2.fromOffset(0, 46)
Body.Size = UDim2.new(1, 0, 1, -46)
Body.BackgroundTransparency = 1
Body.Parent = MainFrame

--// Sidebar
local Sidebar = Instance.new("Frame")
Sidebar.Name = "Sidebar"
Sidebar.Size = UDim2.new(0, 145, 1, 0)
Sidebar.BackgroundColor3 = Theme.Surface
Sidebar.BackgroundTransparency = 0.35
Sidebar.BorderSizePixel = 0
Sidebar.Parent = Body

local SidebarDivider = Instance.new("Frame")
SidebarDivider.AnchorPoint = Vector2.new(1, 0)
SidebarDivider.Position = UDim2.new(1, 0, 0, 0)
SidebarDivider.Size = UDim2.new(0, 1, 1, 0)
SidebarDivider.BackgroundColor3 = Theme.Border
SidebarDivider.BorderSizePixel = 0
SidebarDivider.Parent = Sidebar

local SidebarList = Instance.new("Frame")
SidebarList.Position = UDim2.fromOffset(10, 12)
SidebarList.Size = UDim2.new(1, -20, 1, -50)
SidebarList.BackgroundTransparency = 1
SidebarList.Parent = Sidebar

local TabLayout = Instance.new("UIListLayout")
TabLayout.SortOrder = Enum.SortOrder.LayoutOrder
TabLayout.Padding = UDim.new(0, 6)
TabLayout.Parent = SidebarList

local KeybindHint = Instance.new("TextLabel")
KeybindHint.AnchorPoint = Vector2.new(0, 1)
KeybindHint.Position = UDim2.new(0, 12, 1, -10)
KeybindHint.Size = UDim2.new(1, -24, 0, 18)
KeybindHint.BackgroundTransparency = 1
KeybindHint.Font = Theme.Font
KeybindHint.Text = "RightCtrl: Ocultar"
KeybindHint.TextColor3 = Theme.TextMuted
KeybindHint.TextSize = 11
KeybindHint.TextXAlignment = Enum.TextXAlignment.Left
KeybindHint.Parent = Sidebar

--// Pages Container
local PagesContainer = Instance.new("Frame")
PagesContainer.Name = "Pages"
PagesContainer.Position = UDim2.fromOffset(145, 0)
PagesContainer.Size = UDim2.new(1, -145, 1, 0)
PagesContainer.BackgroundTransparency = 1
PagesContainer.Parent = Body

--// Tab & Component Builders
local Tabs = {}

local function selectTab(tabName)
	if HubState.CurrentTab == tabName then
		return
	end
	HubState.CurrentTab = tabName

	for name, tab in pairs(Tabs) do
		local isSelected = (name == tabName)
		tab.Page.Visible = isSelected
		if isSelected then
			tab.Page.CanvasPosition = Vector2.new(0, 0)
			tween(tab.Button, 0.2, { BackgroundColor3 = Theme.SurfaceHover, BackgroundTransparency = 0 })
			tween(tab.Label, 0.2, { TextColor3 = Theme.Text })
			tween(tab.Indicator, 0.2, { Size = UDim2.new(0, 3, 0, 20), BackgroundTransparency = 0 })
		else
			tween(tab.Button, 0.2, { BackgroundColor3 = Theme.Surface, BackgroundTransparency = 1 })
			tween(tab.Label, 0.2, { TextColor3 = Theme.TextMuted })
			tween(tab.Indicator, 0.2, { Size = UDim2.new(0, 3, 0, 0), BackgroundTransparency = 1 })
		end
	end
end

local function createTab(name, order)
	local btn = Instance.new("TextButton")
	btn.Name = name .. "Tab"
	btn.LayoutOrder = order
	btn.Size = UDim2.new(1, 0, 0, 36)
	btn.BackgroundColor3 = Theme.Surface
	btn.BackgroundTransparency = 1
	btn.Text = ""
	btn.AutoButtonColor = false
	btn.Parent = SidebarList
	addCorner(btn, 8)

	local indicator = Instance.new("Frame")
	indicator.AnchorPoint = Vector2.new(0, 0.5)
	indicator.Position = UDim2.new(0, 4, 0.5, 0)
	indicator.Size = UDim2.new(0, 3, 0, 0)
	indicator.BackgroundColor3 = Theme.Accent
	indicator.BackgroundTransparency = 1
	indicator.BorderSizePixel = 0
	indicator.Parent = btn
	addCorner(indicator, 99)

	local label = Instance.new("TextLabel")
	label.Position = UDim2.fromOffset(16, 0)
	label.Size = UDim2.new(1, -20, 1, 0)
	label.BackgroundTransparency = 1
	label.Font = Theme.Font
	label.Text = name
	label.TextColor3 = Theme.TextMuted
	label.TextSize = 13
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = btn

	local page = Instance.new("ScrollingFrame")
	page.Name = name .. "Page"
	page.Size = UDim2.new(1, 0, 1, 0)
	page.BackgroundTransparency = 1
	page.BorderSizePixel = 0
	page.ScrollBarThickness = 3
	page.ScrollBarImageColor3 = Theme.Accent
	page.AutomaticCanvasSize = Enum.AutomaticSize.Y
	page.CanvasSize = UDim2.fromOffset(0, 0)
	page.Visible = false
	page.Parent = PagesContainer

	local pagePadding = Instance.new("UIPadding")
	pagePadding.PaddingTop = UDim.new(0, 14)
	pagePadding.PaddingBottom = UDim.new(0, 14)
	pagePadding.PaddingLeft = UDim.new(0, 14)
	pagePadding.PaddingRight = UDim.new(0, 14)
	pagePadding.Parent = page

	local pageLayout = Instance.new("UIListLayout")
	pageLayout.SortOrder = Enum.SortOrder.LayoutOrder
	pageLayout.Padding = UDim.new(0, 10)
	pageLayout.Parent = page

	btn.MouseEnter:Connect(function()
		if HubState.CurrentTab ~= name then
			tween(btn, 0.15, { BackgroundColor3 = Theme.SurfaceHover, BackgroundTransparency = 0.5 })
		end
	end)
	btn.MouseLeave:Connect(function()
		if HubState.CurrentTab ~= name then
			tween(btn, 0.15, { BackgroundColor3 = Theme.Surface, BackgroundTransparency = 1 })
		end
	end)
	btn.MouseButton1Click:Connect(function()
		selectTab(name)
	end)

	Tabs[name] = {
		Button = btn,
		Label = label,
		Indicator = indicator,
		Page = page,
	}

	return page
end

local function createSectionTitle(parent, text)
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 0, 18)
	label.BackgroundTransparency = 1
	label.Font = Theme.FontBold
	label.Text = string.upper(text)
	label.TextColor3 = Theme.AccentLight
	label.TextSize = 11
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = parent
end

local function createToggle(parent, title, description, defaultState, callback)
	local enabled = defaultState or false

	local card = Instance.new("TextButton")
	card.Size = UDim2.new(1, 0, 0, 56)
	card.BackgroundColor3 = Theme.Surface
	card.Text = ""
	card.AutoButtonColor = false
	card.Parent = parent
	addCorner(card, 10)
	local stroke = addStroke(card, Theme.Border, 1)

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Position = UDim2.fromOffset(14, 10)
	titleLbl.Size = UDim2.new(1, -80, 0, 18)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Theme.FontBold
	titleLbl.Text = title
	titleLbl.TextColor3 = Theme.Text
	titleLbl.TextSize = 13
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.Parent = card

	local descLbl = Instance.new("TextLabel")
	descLbl.Position = UDim2.fromOffset(14, 29)
	descLbl.Size = UDim2.new(1, -80, 0, 16)
	descLbl.BackgroundTransparency = 1
	descLbl.Font = Theme.Font
	descLbl.Text = description
	descLbl.TextColor3 = Theme.TextMuted
	descLbl.TextSize = 11
	descLbl.TextXAlignment = Enum.TextXAlignment.Left
	descLbl.Parent = card

	local switchTrack = Instance.new("Frame")
	switchTrack.AnchorPoint = Vector2.new(1, 0.5)
	switchTrack.Position = UDim2.new(1, -14, 0.5, 0)
	switchTrack.Size = UDim2.fromOffset(44, 22)
	switchTrack.BackgroundColor3 = enabled and Theme.Accent or Theme.ToggleOff
	switchTrack.Parent = card
	addCorner(switchTrack, 99)

	local switchKnob = Instance.new("Frame")
	switchKnob.AnchorPoint = Vector2.new(0, 0.5)
	switchKnob.Position = enabled and UDim2.new(0, 24, 0.5, 0) or UDim2.new(0, 3, 0.5, 0)
	switchKnob.Size = UDim2.fromOffset(16, 16)
	switchKnob.BackgroundColor3 = Theme.Text
	switchKnob.Parent = switchTrack
	addCorner(switchKnob, 99)

	local function refreshVisual()
		tween(switchTrack, 0.2, { BackgroundColor3 = enabled and Theme.Accent or Theme.ToggleOff })
		tween(switchKnob, 0.2, { Position = enabled and UDim2.new(0, 24, 0.5, 0) or UDim2.new(0, 3, 0.5, 0) })
		tween(stroke, 0.2, { Color = enabled and Theme.AccentDark or Theme.Border })
	end

	card.MouseEnter:Connect(function()
		tween(card, 0.15, { BackgroundColor3 = Theme.SurfaceHover })
	end)
	card.MouseLeave:Connect(function()
		tween(card, 0.15, { BackgroundColor3 = Theme.Surface })
	end)

	card.MouseButton1Click:Connect(function()
		enabled = not enabled
		refreshVisual()
		if callback then
			callback(enabled)
		end
		notify(title, enabled and "Status: ON" or "Status: OFF", 2.2)
	end)

	return {
		SetState = function(newState)
			enabled = newState
			refreshVisual()
		end,
		GetState = function()
			return enabled
		end,
	}
end

--// Create Tabs
local VisualsPage = createTab("Visuals", 1)
local FarmingPage = createTab("Farming", 2)
local SettingsPage = createTab("Settings", 3)

--// ==========================================
--// FEATURE IMPLEMENTATIONS
--// ==========================================

-- 1. ESP Players
local espHighlights = {}

local function removeESP(player)
	if espHighlights[player] then
		espHighlights[player]:Destroy()
		espHighlights[player] = nil
	end
end

local function applyESPToCharacter(player, character)
	if not HubState.FeatureStates.ESP or player == LocalPlayer then
		return
	end
	removeESP(player)
	local highlight = Instance.new("Highlight")
	highlight.Name = "CloverESP"
	highlight.FillColor = Theme.Accent
	highlight.FillTransparency = 0.65
	highlight.OutlineColor = Theme.AccentLight
	highlight.OutlineTransparency = 0
	highlight.Adornee = character
	highlight.Parent = character
	espHighlights[player] = highlight
end

local function setESPEnabled(state)
	HubState.FeatureStates.ESP = state
	if state then
		for _, player in ipairs(Players:GetPlayers()) do
			if player ~= LocalPlayer and player.Character then
				applyESPToCharacter(player, player.Character)
			end
		end
	else
		for player in pairs(espHighlights) do
			removeESP(player)
		end
	end
end

trackConnection(Players.PlayerAdded:Connect(function(player)
	trackConnection(player.CharacterAdded:Connect(function(char)
		task.wait(0.2)
		applyESPToCharacter(player, char)
	end))
end))

for _, player in ipairs(Players:GetPlayers()) do
	if player ~= LocalPlayer then
		trackConnection(player.CharacterAdded:Connect(function(char)
			task.wait(0.2)
			applyESPToCharacter(player, char)
		end))
	end
end

trackConnection(Players.PlayerRemoving:Connect(removeESP))

-- 2. Fullbright
local savedLighting = {
	Brightness = Lighting.Brightness,
	ClockTime = Lighting.ClockTime,
	FogEnd = Lighting.FogEnd,
	GlobalShadows = Lighting.GlobalShadows,
}

local function setFullbright(state)
	HubState.FeatureStates.Fullbright = state
	if state then
		savedLighting.Brightness = Lighting.Brightness
		savedLighting.ClockTime = Lighting.ClockTime
		savedLighting.FogEnd = Lighting.FogEnd
		savedLighting.GlobalShadows = Lighting.GlobalShadows

		Lighting.Brightness = 2
		Lighting.ClockTime = 14
		Lighting.FogEnd = 100000
		Lighting.GlobalShadows = false
	else
		Lighting.Brightness = savedLighting.Brightness
		Lighting.ClockTime = savedLighting.ClockTime
		Lighting.FogEnd = savedLighting.FogEnd
		Lighting.GlobalShadows = savedLighting.GlobalShadows
	end
end

-- 3. FOV Boost
local function setFOVBoost(state)
	HubState.FeatureStates.FOVBoost = state
	local cam = workspace.CurrentCamera
	if cam then
		tween(cam, 0.3, { FieldOfView = state and 92 or 70 })
	end
end

-- 4. Anti-AFK
if LocalPlayer then
	trackConnection(LocalPlayer.Idled:Connect(function()
		if HubState.FeatureStates.AntiAFK then
			local cam = workspace.CurrentCamera
			if cam then
				cam.CFrame = cam.CFrame * CFrame.Angles(0, math.rad(0.1), 0)
			end
		end
	end))
end

-- 5. Speed Boost
local function applySpeed()
	local char = LocalPlayer and LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = HubState.FeatureStates.SpeedBoost and 32 or 16
	end
end

if LocalPlayer then
	trackConnection(LocalPlayer.CharacterAdded:Connect(function()
		task.wait(0.3)
		if HubState.FeatureStates.SpeedBoost then
			applySpeed()
		end
	end))
end

-- 6. Auto Jump Loop
task.spawn(function()
	while not HubState.Closed do
		if HubState.FeatureStates.AutoJump and LocalPlayer and LocalPlayer.Character then
			local hum = LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
			if hum and hum.FloorMaterial ~= Enum.Material.Air then
				hum:ChangeState(Enum.HumanoidStateType.Jumping)
			end
		end
		task.wait(0.8)
	end
end)

--// ==========================================
--// POPULATE TABS
--// ==========================================

-- Visuals Tab
createSectionTitle(VisualsPage, "Visual Enhancements")
createToggle(VisualsPage, "Player ESP", "Destaca jogadores com contorno roxo", false, setESPEnabled)
createToggle(VisualsPage, "Fullbright", "Remove sombras e ilumina o mapa", false, setFullbright)
createToggle(VisualsPage, "FOV Boost", "Aumenta o campo de visão para 92", false, setFOVBoost)

-- Farming Tab
createSectionTitle(FarmingPage, "Utility & Movement")
createToggle(FarmingPage, "Anti-AFK", "Evita desconexão por inatividade", false, function(state)
	HubState.FeatureStates.AntiAFK = state
end)
createToggle(FarmingPage, "Speed Boost", "Aumenta a velocidade para 32", false, function(state)
	HubState.FeatureStates.SpeedBoost = state
	applySpeed()
end)
createToggle(FarmingPage, "Auto Jump", "Pula automaticamente em intervalos", false, function(state)
	HubState.FeatureStates.AutoJump = state
end)

-- Settings Tab
createSectionTitle(SettingsPage, "Interface Settings")
createToggle(SettingsPage, "Notifications", "Exibe alertas personalizados na tela", true, function(state)
	HubState.NotificationsEnabled = state
end)
createToggle(SettingsPage, "Purple Pulse", "Efeito suave de pulso no detalhe roxo", false, function(state)
	HubState.FeatureStates.RainbowAccent = state
end)

task.spawn(function()
	local t = 0
	while not HubState.Closed do
		if HubState.FeatureStates.RainbowAccent then
			t += 0.05
			local pulse = (math.sin(t * 2) + 1) / 2
			AccentDot.BackgroundColor3 = Theme.Accent:Lerp(Theme.AccentLight, pulse)
		else
			AccentDot.BackgroundColor3 = Theme.Accent
		end
		task.wait(0.05)
	end
end)

--// ==========================================
--// MINIMIZE, CLOSE & KEYBIND LOGIC
--// ==========================================

MinimizeBtn.MouseButton1Click:Connect(function()
	HubState.Minimized = not HubState.Minimized
	MinimizeBtn.Text = HubState.Minimized and "+" or "-"
	tween(MainFrame, 0.28, { Size = HubState.Minimized and MIN_SIZE or FULL_SIZE })
end)

local function closeHub()
	if HubState.Closed then
		return
	end
	HubState.Closed = true

	-- Clean up active features
	setESPEnabled(false)
	if HubState.FeatureStates.Fullbright then
		setFullbright(false)
	end
	if HubState.FeatureStates.FOVBoost then
		setFOVBoost(false)
	end
	if HubState.FeatureStates.SpeedBoost then
		HubState.FeatureStates.SpeedBoost = false
		applySpeed()
	end

	for _, conn in ipairs(HubState.Connections) do
		if conn.Connected then
			conn:Disconnect()
		end
	end

	local closeTween = tween(MainFrame, 0.25, { Size = UDim2.fromOffset(540, 0), BackgroundTransparency = 1 })
	tween(MainStroke, 0.2, { Transparency = 1 })
	closeTween.Completed:Connect(function()
		ScreenGui:Destroy()
	end)
end

CloseBtn.MouseButton1Click:Connect(closeHub)

trackConnection(UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed or HubState.Closed then
		return
	end
	if input.KeyCode == Enum.KeyCode.RightControl then
		HubState.Visible = not HubState.Visible
		MainFrame.Visible = HubState.Visible
	end
end))

--// ==========================================
--// STARTUP
--// ==========================================
selectTab("Visuals")
tween(MainFrame, 0.35, { Size = FULL_SIZE })
notify("CLOVER HUB", "Carregado com sucesso! (RightCtrl para ocultar)", 3.5)
