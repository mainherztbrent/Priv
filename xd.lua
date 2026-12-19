
--// Services
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local LocalPlayer = player
local playerGui = player:WaitForChild("PlayerGui")

if playerGui:FindFirstChild("CompactHub") then
	playerGui.CompactHub:Destroy()
end

--// Configurables HitboxV2
local COLLISION_WIDTH = 1
local GRAB_ATTRS = { "Grabbed", "GrabAttack", "CalmGrab" }

--// Configurables Aimlook
local AIM_DISTANCE = 200
local AIM_LOCK_DISTANCE = 15
local MIN_QUERY_LENGTH = 3
local GRAB_DISTANCE = 0.7
local PREDICTION_TIME = 0.3
local MIN_SPEED_FOR_LEAD = 1
local GRAB_COOLDOWN_TIME = 0.5

--// Configurables Speed (TPWalk + AntiSlow)
getgenv().TPSpeed = 1
getgenv().TPWalk = false
getgenv().AntiSlow = true

local MIN_WALKSPEED = 16
local AUTO_ADOPT_DELAY = 0.5
local autoAdoptTimer = 0
local restoring = false

local function getSpeedMultiplier(tpSpeed)
	local speedTable = {
		[1]=1.2,[2]=1.5,[3]=2.0,[4]=2.8,[5]=4.0,
		[6]=5.5,[7]=7.5,[8]=10.0,[9]=13.0,[10]=17.0,
		[11]=22.0,[12]=28.0,[13]=35.0,[14]=43.0,[15]=52.0,
		[16]=62.0,[17]=73.0,[18]=85.0,[19]=98.0,[20]=112.0,
		[21]=127.0,[22]=143.0,[23]=160.0,[24]=178.0,[25]=197.0,
		[26]=217.0,[27]=238.0,[28]=260.0,[29]=283.0,[30]=307.0,
		[31]=332.0,[32]=358.0,[33]=385.0,[34]=413.0,[35]=442.0,
		[36]=472.0,[37]=500.0,[38]=525.0,[39]=548.0,[40]=570.0,
		[41]=592.0,[42]=614.0,[43]=636.0,[44]=658.0,[45]=680.0,
		[46]=702.0,[47]=724.0,[48]=746.0,[49]=768.0,[50]=790.0
	}
	return speedTable[tpSpeed] or 1.2 + (tpSpeed * 2)
end

--// Character (compartido por Aimlook y Speed)
local character, humanoid, rootPart
local hookHumanoidSpeed
local function loadCharacter(char)
	character = char
	humanoid = char:WaitForChild("Humanoid")
	rootPart = char:WaitForChild("HumanoidRootPart")
	if hookHumanoidSpeed then
		hookHumanoidSpeed(humanoid)
	end
end

--// Palette CompactHub
local C = {
	Bg = Color3.fromRGB(16, 16, 18),
	Sidebar = Color3.fromRGB(22, 22, 26),
	BtnBg = Color3.fromRGB(28, 28, 34),
	BtnActive = Color3.fromRGB(40, 40, 48),
	Border = Color3.fromRGB(48, 48, 56),
	Accent = Color3.fromRGB(255, 255, 255),
	AccentDim = Color3.fromRGB(48, 48, 56),
	Text = Color3.fromRGB(240, 240, 240),
	SubText = Color3.fromRGB(150, 150, 160),
	ControlBg = Color3.fromRGB(24, 24, 30),
	InputBg = Color3.fromRGB(32, 32, 40),
	Danger = Color3.fromRGB(220, 75, 75),
	DangerDim = Color3.fromRGB(48, 22, 22),
}

local function addCorner(parent, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
	return c
end

local function addStroke(parent, color, thickness)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness or 1
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

--// ScreenGui & Main Frame
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "CompactHub"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = playerGui

local main = Instance.new("Frame")
main.Name = "Main"
main.AnchorPoint = Vector2.new(0.5, 0.5)
main.Size = UDim2.new(0, 360, 0, 260)
main.Position = UDim2.new(0.5, 0, 0.5, 0)
main.BackgroundColor3 = C.Bg
main.BorderSizePixel = 0
main.Active = true
main.Draggable = false
main.Parent = screenGui
addCorner(main, 8)
addStroke(main, C.Border, 1.5)


--// Arrastre multi-touch seguro (solo sigue al dedo que inició el toque)
--// Arrastre multi-touch y mouse (cursor + táctil)
local dragging = false
local activeInput = nil
local dragStart = nil
local startPos = nil

local function beginDrag(input)
	if (input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch)
		and not activeInput then
		dragging = true
		activeInput = input
		dragStart = input.Position
		startPos = main.Position
	end
end

main.InputBegan:Connect(beginDrag)

UserInputService.InputChanged:Connect(function(input)
	if not dragging or not activeInput then return end

	if input == activeInput or (
		activeInput.UserInputType == Enum.UserInputType.MouseButton1
		and input.UserInputType == Enum.UserInputType.MouseMovement
	) then
		local delta = input.Position - dragStart
		main.Position = UDim2.new(
			startPos.X.Scale,
			startPos.X.Offset + delta.X,
			startPos.Y.Scale,
			startPos.Y.Offset + delta.Y
		)
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input == activeInput then
		dragging = false
		activeInput = nil
	end
end)


-- Ocultar/mostrar con INSERT
UserInputService.InputBegan:Connect(function(input, gp)

	if not gp and input.KeyCode == Enum.KeyCode.Insert then
		main.Visible = not main.Visible
	end
end)
--// Barra flotante: UI + 5 botones horizontales (mismas 7 variables local que te funcionaron)
do
	local toggleUI = Instance.new("TextButton")
	toggleUI.Name = "ToggleUIButton"
	toggleUI.AnchorPoint = Vector2.new(0, 0.5)
	toggleUI.Size = UDim2.new(0, 42, 0, 42)
	toggleUI.Position = UDim2.new(0, 14, 0.5, 0)
	toggleUI.BackgroundColor3 = C.BtnBg
	toggleUI.BorderSizePixel = 0
	toggleUI.Text = "UI"
	toggleUI.TextColor3 = C.Accent
	toggleUI.Font = Enum.Font.GothamBold
	toggleUI.TextSize = 13
	toggleUI.AutoButtonColor = false
	toggleUI.ZIndex = 100
	toggleUI.Parent = screenGui
	addCorner(toggleUI, 8)
	local toggleStroke = addStroke(toggleUI, C.Accent, 1.5)

	-- Los 5 botones en horizontal pegados a la derecha de UI (solo móvil, 0 locals extra)
	_G.CompactHubQuickBtns = {}
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		for i, info in ipairs({
			{ name = "QB_Hitbox", text = "HB" },
			{ name = "QB_Aim",    text = "AIM" },
			{ name = "QB_Speed",  text = "SPD" },
			{ name = "QB_Bot",    text = "BOT" },
			{ name = "QB_Grab",   text = "GRAB" },
		}) do
			local b = Instance.new("TextButton")
			b.Name = info.name
			b.Size = UDim2.new(0, 42, 0, 42)
			b.Position = UDim2.new(0, (42 + 6) * i, 0, 0)
			b.BackgroundColor3 = C.BtnBg
			b.BorderSizePixel = 0
			b.Text = info.text
			b.TextColor3 = C.SubText
			b.Font = Enum.Font.GothamBold
			b.TextSize = 11
			b.AutoButtonColor = false
			b.ZIndex = 100
			b.Parent = toggleUI
			addCorner(b, 8)
			local s = addStroke(b, C.Border, 1.5)
			local st = false
			_G.CompactHubQuickBtns[info.name] = {
				btn = b,
				stroke = s,
				set = function(on)
					st = on
					b.TextColor3 = on and C.Accent or C.SubText
					s.Color = on and C.Accent or C.Border
				end,
				get = function() return st end,
			}
		end
	end


	local tDragging, tMoved, tInput, tDragStart, tStartPos = false, false, nil, nil, nil

	toggleUI.InputBegan:Connect(function(input)
		if (input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch)
			and not tInput then
			tDragging, tMoved, tInput = true, false, input
			tDragStart, tStartPos = input.Position, toggleUI.Position
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if not tDragging or not tInput then return end
		if input == tInput or (
			tInput.UserInputType == Enum.UserInputType.MouseButton1
			and input.UserInputType == Enum.UserInputType.MouseMovement
		) then
			local delta = input.Position - tDragStart
			if delta.Magnitude > 5 then tMoved = true end
			toggleUI.Position = UDim2.new(
				tStartPos.X.Scale, tStartPos.X.Offset + delta.X,
				tStartPos.Y.Scale, tStartPos.Y.Offset + delta.Y
			)
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if input == tInput then
			if not tMoved then
				main.Visible = not main.Visible
				toggleUI.TextColor3 = main.Visible and C.Accent or C.SubText
				toggleStroke.Color = main.Visible and C.Accent or C.Border
			end
			tDragging, tInput = false, nil
		end
	end)
end


--// Sidebar Izquierdo (solo los 5 botones)
local sidebar = Instance.new("Frame")
sidebar.Name = "Sidebar"
sidebar.Size = UDim2.new(0, 95, 1, -2)
sidebar.Position = UDim2.new(0, 1, 0, 1)
sidebar.BackgroundColor3 = C.Sidebar
sidebar.BorderSizePixel = 0
sidebar.Parent = main
addCorner(sidebar, 7)




local sidePad = Instance.new("UIPadding")
sidePad.PaddingTop = UDim.new(0, 8)
sidePad.PaddingBottom = UDim.new(0, 8)
sidePad.PaddingLeft = UDim.new(0, 8)
sidePad.PaddingRight = UDim.new(0, 8)
sidePad.Parent = sidebar

local sideLayout = Instance.new("UIListLayout")
sideLayout.Padding = UDim.new(0, 6)
sideLayout.SortOrder = Enum.SortOrder.LayoutOrder
sideLayout.Parent = sidebar

local sideLine = Instance.new("Frame")
sideLine.Size = UDim2.new(0, 1, 1, 0)
sideLine.Position = UDim2.new(0, 96, 0, 0)
sideLine.BackgroundColor3 = C.Border
sideLine.BorderSizePixel = 0
sideLine.Parent = main

--// Contenedor Derecho (Pestañas)
local content = Instance.new("Frame")
content.Name = "Content"
content.Size = UDim2.new(1, -97, 1, 0)
content.Position = UDim2.new(0, 97, 0, 0)
content.BackgroundTransparency = 1
content.Parent = main

local pages = {}
local navBtns = {}
local tabs = { "Hitbox", "Aimlook", "Speed", "Bot", "Setting" }

local function switchTab(tabName)
	for name, page in pairs(pages) do
		page.Visible = (name == tabName)
	end
	for name, info in pairs(navBtns) do
		local active = (name == tabName)
		info.Btn.BackgroundColor3 = active and C.BtnActive or C.BtnBg
		info.Btn.TextColor3 = active and C.Accent or C.SubText
		info.Stroke.Color = active and C.Accent or C.Border
	end
end

for i, name in ipairs(tabs) do
	local btn = Instance.new("TextButton")
	btn.Name = name .. "Btn"
	btn.LayoutOrder = i
	btn.Size = UDim2.new(1, 0, 0.2, -5)
	btn.BackgroundColor3 = C.BtnBg
	btn.BorderSizePixel = 0
	btn.Text = name
	btn.TextColor3 = C.SubText
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 12
	btn.AutoButtonColor = false
	btn.Parent = sidebar
	addCorner(btn, 6)
	local stroke = addStroke(btn, C.Border, 1)

	navBtns[name] = { Btn = btn, Stroke = stroke }

	local page = Instance.new("Frame")
	page.Name = name .. "Page"
	page.Size = UDim2.new(1, 0, 1, 0)
	page.BackgroundTransparency = 1
	page.Visible = false
	page.Parent = content
	pages[name] = page

	btn.MouseButton1Click:Connect(function()
		switchTab(name)
	end)
end

-- =========================================================
-- PESTAÑA HITBOX
-- =========================================================
local hitboxPage = pages["Hitbox"]

local TabBar = Instance.new("Frame")
TabBar.Parent = hitboxPage
TabBar.BackgroundTransparency = 1
TabBar.BorderSizePixel = 0
TabBar.Size = UDim2.new(1, 0, 0, 32)

local TabBarLine = Instance.new("Frame")
TabBarLine.Parent = hitboxPage
TabBarLine.BackgroundColor3 = C.Border
TabBarLine.BorderSizePixel = 0
TabBarLine.Position = UDim2.new(0, 0, 0, 32)
TabBarLine.Size = UDim2.new(1, 0, 0, 1)

local PrincipalTab = Instance.new("TextButton")
PrincipalTab.Parent = TabBar
PrincipalTab.BackgroundColor3 = C.AccentDim
PrincipalTab.BorderSizePixel = 0
PrincipalTab.Size = UDim2.new(0.5, -4, 1, -4)
PrincipalTab.Position = UDim2.new(0, 2, 0, 2)
PrincipalTab.Font = Enum.Font.GothamBold
PrincipalTab.Text = "Principal"
PrincipalTab.TextColor3 = C.Accent
PrincipalTab.TextSize = 13
PrincipalTab.AutoButtonColor = false
addCorner(PrincipalTab, 6)

local TargetsTab = Instance.new("TextButton")
TargetsTab.Parent = TabBar
TargetsTab.BackgroundColor3 = C.Sidebar
TargetsTab.BorderSizePixel = 0
TargetsTab.Size = UDim2.new(0.5, -4, 1, -4)
TargetsTab.Position = UDim2.new(0.5, 2, 0, 2)
TargetsTab.Font = Enum.Font.GothamBold
TargetsTab.Text = "Targets"
TargetsTab.TextColor3 = C.SubText
TargetsTab.TextSize = 13
TargetsTab.AutoButtonColor = false
addCorner(TargetsTab, 6)


local PrincipalPanel = Instance.new("Frame")
PrincipalPanel.Parent = hitboxPage
PrincipalPanel.BackgroundTransparency = 1
PrincipalPanel.Position = UDim2.new(0, 0, 0, 33)
PrincipalPanel.Size = UDim2.new(1, 0, 1, -33)
PrincipalPanel.Visible = true

local CenterContainer = Instance.new("Frame")
CenterContainer.Parent = PrincipalPanel
CenterContainer.BackgroundTransparency = 1
CenterContainer.Size = UDim2.new(1, 0, 1, 0)

local CenterPad = Instance.new("UIPadding")
CenterPad.PaddingTop = UDim.new(0, 10)
CenterPad.Parent = CenterContainer

local CenterLayout = Instance.new("UIListLayout")
CenterLayout.Parent = CenterContainer
CenterLayout.SortOrder = Enum.SortOrder.LayoutOrder
CenterLayout.Padding = UDim.new(0, 8)
CenterLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center

local TargetSelector = Instance.new("TextBox")
TargetSelector.Parent = CenterContainer
TargetSelector.LayoutOrder = 1
TargetSelector.BackgroundColor3 = C.InputBg
TargetSelector.BorderColor3 = C.Border
TargetSelector.BorderSizePixel = 1
TargetSelector.Size = UDim2.new(0, 224, 0, 28)
TargetSelector.Font = Enum.Font.Gotham
TargetSelector.Text = ""
TargetSelector.TextColor3 = C.Text
TargetSelector.TextSize = 11
TargetSelector.TextXAlignment = Enum.TextXAlignment.Center
TargetSelector.PlaceholderText = "Agregar target (mínimo 3 letras)"
TargetSelector.PlaceholderColor3 = C.SubText

local ToggleButton = Instance.new("TextButton")
ToggleButton.Parent = CenterContainer
ToggleButton.LayoutOrder = 2
ToggleButton.BackgroundColor3 = C.BtnBg
ToggleButton.BorderColor3 = C.Border
ToggleButton.BorderSizePixel = 1
ToggleButton.Size = UDim2.new(0, 112, 0, 32)
ToggleButton.Font = Enum.Font.GothamBold
ToggleButton.Text = "OFF"
ToggleButton.TextColor3 = C.SubText
ToggleButton.TextSize = 14
ToggleButton.AutoButtonColor = false

local SizeFrame = Instance.new("Frame")
SizeFrame.Parent = CenterContainer
SizeFrame.LayoutOrder = 3
SizeFrame.BackgroundColor3 = C.ControlBg
SizeFrame.BorderColor3 = C.Border
SizeFrame.BorderSizePixel = 1
SizeFrame.Size = UDim2.new(0, 224, 0, 44)

local SizeLabel = Instance.new("TextLabel")
SizeLabel.Parent = SizeFrame
SizeLabel.BackgroundTransparency = 1
SizeLabel.Size = UDim2.new(1, 0, 0, 16)
SizeLabel.Position = UDim2.new(0, 0, 0, 4)
SizeLabel.Font = Enum.Font.Gotham
SizeLabel.Text = "Hitbox Size: 7"
SizeLabel.TextColor3 = C.Text
SizeLabel.TextSize = 11
SizeLabel.TextXAlignment = Enum.TextXAlignment.Center

local SizeSlider = Instance.new("TextBox")
SizeSlider.Parent = SizeFrame
SizeSlider.BackgroundColor3 = C.InputBg
SizeSlider.BorderColor3 = C.Border
SizeSlider.BorderSizePixel = 1
SizeSlider.Size = UDim2.new(0, 192, 0, 18)
SizeSlider.Position = UDim2.new(0.5, -96, 0, 21)
SizeSlider.Font = Enum.Font.Gotham
SizeSlider.Text = "7"
SizeSlider.TextColor3 = C.Text
SizeSlider.TextSize = 11
SizeSlider.TextXAlignment = Enum.TextXAlignment.Center
SizeSlider.PlaceholderText = "1 - 50"
SizeSlider.PlaceholderColor3 = C.SubText

local TransparencyFrame = Instance.new("Frame")
TransparencyFrame.Parent = CenterContainer
TransparencyFrame.LayoutOrder = 4
TransparencyFrame.BackgroundColor3 = C.ControlBg
TransparencyFrame.BorderColor3 = C.Border
TransparencyFrame.BorderSizePixel = 1
TransparencyFrame.Size = UDim2.new(0, 224, 0, 36)

local TransparencyLabel = Instance.new("TextLabel")
TransparencyLabel.Parent = TransparencyFrame
TransparencyLabel.BackgroundTransparency = 1
TransparencyLabel.Size = UDim2.new(0, 128, 0, 16)
TransparencyLabel.Position = UDim2.new(0, 10, 0, 10)
TransparencyLabel.Font = Enum.Font.Gotham
TransparencyLabel.Text = "Modo Transparencia:"
TransparencyLabel.TextColor3 = C.Text
TransparencyLabel.TextSize = 10
TransparencyLabel.TextXAlignment = Enum.TextXAlignment.Left

local TransparencyButton = Instance.new("TextButton")
TransparencyButton.Parent = TransparencyFrame
TransparencyButton.BackgroundColor3 = C.AccentDim
TransparencyButton.BorderColor3 = C.Accent
TransparencyButton.BorderSizePixel = 1
TransparencyButton.Size = UDim2.new(0, 56, 0, 20)
TransparencyButton.Position = UDim2.new(0, 158, 0, 8)
TransparencyButton.Font = Enum.Font.GothamBold
TransparencyButton.Text = "80%"
TransparencyButton.TextColor3 = C.Accent
TransparencyButton.TextSize = 11
TransparencyButton.AutoButtonColor = false

local CollideFrame = Instance.new("Frame")
CollideFrame.Parent = CenterContainer
CollideFrame.LayoutOrder = 5
CollideFrame.BackgroundColor3 = C.ControlBg
CollideFrame.BorderColor3 = C.Border
CollideFrame.BorderSizePixel = 1
CollideFrame.Size = UDim2.new(0, 224, 0, 36)

local CollideLabel = Instance.new("TextLabel")
CollideLabel.Parent = CollideFrame
CollideLabel.BackgroundTransparency = 1
CollideLabel.Size = UDim2.new(0, 140, 0, 16)
CollideLabel.Position = UDim2.new(0, 10, 0, 10)
CollideLabel.Font = Enum.Font.Gotham
CollideLabel.Text = "Colisión (al Agarrar):"
CollideLabel.TextColor3 = C.Text
CollideLabel.TextSize = 10
CollideLabel.TextXAlignment = Enum.TextXAlignment.Left

local CollideButton = Instance.new("TextButton")
CollideButton.Parent = CollideFrame
CollideButton.BackgroundColor3 = C.InputBg
CollideButton.BorderColor3 = C.Border
CollideButton.BorderSizePixel = 1
CollideButton.Size = UDim2.new(0, 56, 0, 20)
CollideButton.Position = UDim2.new(0, 158, 0, 8)
CollideButton.Font = Enum.Font.GothamBold
CollideButton.Text = "OFF"
CollideButton.TextColor3 = C.SubText
CollideButton.TextSize = 11
CollideButton.AutoButtonColor = false

local TargetsPanel = Instance.new("Frame")
TargetsPanel.Parent = hitboxPage
TargetsPanel.BackgroundTransparency = 1
TargetsPanel.BorderSizePixel = 0
TargetsPanel.Position = UDim2.new(0, 0, 0, 33)
TargetsPanel.Size = UDim2.new(1, 0, 1, -33)
TargetsPanel.Visible = false

local DeleteAllButton = Instance.new("TextButton")
DeleteAllButton.Parent = TargetsPanel
DeleteAllButton.BackgroundColor3 = C.DangerDim
DeleteAllButton.BorderColor3 = C.Danger
DeleteAllButton.BorderSizePixel = 1
DeleteAllButton.Size = UDim2.new(0, 224, 0, 28)
DeleteAllButton.Position = UDim2.new(0.5, -112, 0, 8)
DeleteAllButton.Font = Enum.Font.GothamBold
DeleteAllButton.Text = "Eliminar Todos"
DeleteAllButton.TextColor3 = C.Danger
DeleteAllButton.TextSize = 11
DeleteAllButton.AutoButtonColor = false

local TargetsList = Instance.new("ScrollingFrame")
TargetsList.Parent = TargetsPanel
TargetsList.BackgroundColor3 = C.ControlBg
TargetsList.BorderColor3 = C.Border
TargetsList.BorderSizePixel = 1
TargetsList.Size = UDim2.new(0, 224, 0, 174)
TargetsList.Position = UDim2.new(0.5, -112, 0, 42)
TargetsList.CanvasSize = UDim2.new(0, 0, 0, 0)
TargetsList.ScrollBarThickness = 3
TargetsList.ScrollBarImageColor3 = C.Accent

local TargetsListLayout = Instance.new("UIListLayout")
TargetsListLayout.Parent = TargetsList
TargetsListLayout.SortOrder = Enum.SortOrder.LayoutOrder
TargetsListLayout.Padding = UDim.new(0, 4)

local TargetsListPad = Instance.new("UIPadding")
TargetsListPad.PaddingTop = UDim.new(0, 4)
TargetsListPad.PaddingLeft = UDim.new(0, 4)
TargetsListPad.PaddingRight = UDim.new(0, 4)
TargetsListPad.Parent = TargetsList

local SelectionGui = Instance.new("Frame")
SelectionGui.Parent = PrincipalPanel
SelectionGui.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
SelectionGui.BackgroundTransparency = 0.35
SelectionGui.BorderSizePixel = 0
SelectionGui.Size = UDim2.new(1, 0, 1, 0)
SelectionGui.Visible = false
SelectionGui.ZIndex = 10

local SelectionBox = Instance.new("Frame")
SelectionBox.Parent = SelectionGui
SelectionBox.BackgroundColor3 = C.Sidebar
SelectionBox.BorderColor3 = C.Accent
SelectionBox.BorderSizePixel = 1
SelectionBox.Size = UDim2.new(0, 224, 0, 168)
SelectionBox.Position = UDim2.new(0.5, -112, 0.5, -84)
SelectionBox.ZIndex = 11

local SelectionTitle = Instance.new("TextLabel")
SelectionTitle.Parent = SelectionBox
SelectionTitle.BackgroundColor3 = C.AccentDim
SelectionTitle.BorderSizePixel = 0
SelectionTitle.Size = UDim2.new(1, 0, 0, 30)
SelectionTitle.Font = Enum.Font.GothamBold
SelectionTitle.Text = "Selecciona un jugador"
SelectionTitle.TextColor3 = C.Accent
SelectionTitle.TextSize = 12
SelectionTitle.TextXAlignment = Enum.TextXAlignment.Center
SelectionTitle.ZIndex = 11

local SelectionList = Instance.new("ScrollingFrame")
SelectionList.Parent = SelectionBox
SelectionList.BackgroundColor3 = C.ControlBg
SelectionList.BorderColor3 = C.Border
SelectionList.BorderSizePixel = 1
SelectionList.Size = UDim2.new(0, 208, 0, 92)
SelectionList.Position = UDim2.new(0, 8, 0, 36)
SelectionList.ZIndex = 11
SelectionList.CanvasSize = UDim2.new(0, 0, 0, 0)
SelectionList.ScrollBarThickness = 3
SelectionList.ScrollBarImageColor3 = C.Accent

local SelectionListLayout = Instance.new("UIListLayout")
SelectionListLayout.Parent = SelectionList
SelectionListLayout.SortOrder = Enum.SortOrder.LayoutOrder
SelectionListLayout.Padding = UDim.new(0, 4)

local SelPad = Instance.new("UIPadding")
SelPad.PaddingTop = UDim.new(0, 4)
SelPad.PaddingLeft = UDim.new(0, 4)
SelPad.PaddingRight = UDim.new(0, 4)
SelPad.Parent = SelectionList

local CancelButton = Instance.new("TextButton")
CancelButton.Parent = SelectionBox
CancelButton.BackgroundColor3 = C.BtnBg
CancelButton.BorderColor3 = C.Border
CancelButton.BorderSizePixel = 1
CancelButton.Size = UDim2.new(0, 80, 0, 24)
CancelButton.Position = UDim2.new(0.5, -40, 1, -32)
CancelButton.Font = Enum.Font.GothamBold
CancelButton.Text = "Cancelar"
CancelButton.TextColor3 = C.Text
CancelButton.TextSize = 11
CancelButton.AutoButtonColor = false
CancelButton.ZIndex = 11

local SavedTargets = {}
local HitboxExtender = {
	Enabled = false,
	HitboxSize = 7,
	TransparentMode = "soft",
	AllTargets = false,
	Collide = false,
}


local HitboxParts = setmetatable({}, { __mode = "k" })
local ActivePlayers = setmetatable({}, { __mode = "k" })
local Neutralizados = setmetatable({}, { __mode = "k" })
local wasNeutralized = setmetatable({}, { __mode = "k" })
local wasActive = setmetatable({}, { __mode = "k" })
local NeutralizedPartsByChar = setmetatable({}, { __mode = "k" })
local OriginalHRPState = setmetatable({}, { __mode = "k" })
local charConns = setmetatable({}, { __mode = "k" })

local TargetIds = {}
local function RebuildTargetIds()
	TargetIds = {}
	for _, t in ipairs(SavedTargets) do
		TargetIds[t.UserId] = true
	end
end

local function esTarget(plr)
	return TargetIds[plr.UserId] == true
end

local function esActivoAhora(plr)
	if plr == player then return false end
	if TargetIds[plr.UserId] == true then return true end
	if HitboxExtender.AllTargets and #SavedTargets == 0 then return true end
	if ActivePlayers[plr] == true then return true end
	return false
end

local cachedSizeValue = -1
local cachedSizeVec = nil
local function getTargetSize()
	if cachedSizeValue ~= HitboxExtender.HitboxSize then
		cachedSizeValue = HitboxExtender.HitboxSize
		cachedSizeVec = Vector3.new(cachedSizeValue, cachedSizeValue, cachedSizeValue)
	end
	return cachedSizeVec
end

local function ApplyAppearance(part)
	local mode = HitboxExtender.TransparentMode
	part.Material = Enum.Material.SmoothPlastic
	if mode == "soft" then
		part.Transparency = 0.8
		part.Color = Color3.fromRGB(255, 50, 50)
		part.Reflectance = 0
	else
		part.Transparency = 1
		part.Reflectance = 0
	end
end

local function isInGrabStateHitbox(plr)
	if not plr then return false end
	local char = plr.Character
	if char then
		for _, attr in ipairs(GRAB_ATTRS) do
			if char:GetAttribute(attr) == true then return true end
		end
	end
	for _, attr in ipairs(GRAB_ATTRS) do
		if plr:GetAttribute(attr) == true then return true end
	end
	return false
end

local function saveOriginalHRP(char)
	if OriginalHRPState[char] then return end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end
	local hum = char:FindFirstChildOfClass("Humanoid")
	OriginalHRPState[char] = {
		Size = hrp.Size,
		CanCollide = hrp.CanCollide,
		HipHeight = hum and hum.HipHeight or nil,
	}
end

local function applyCollisionToTarget(p, wantCollide)
	local char = p.Character
	if not char then return end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local orig = OriginalHRPState[char]
	if not orig then
		saveOriginalHRP(char)
		orig = OriginalHRPState[char]
	end
	if not orig then return end

	if wantCollide then
		local newSize = Vector3.new(COLLISION_WIDTH, HitboxExtender.HitboxSize, COLLISION_WIDTH)
		hrp.Size = newSize
		hrp.CanCollide = true
		if hum and orig.HipHeight ~= nil then
			hum.HipHeight = orig.HipHeight - ((newSize.Y - orig.Size.Y) / 2)
		end
	else
		if hrp.Size ~= orig.Size then hrp.Size = orig.Size end
		if hrp.CanCollide ~= orig.CanCollide then hrp.CanCollide = orig.CanCollide end
		if hum and orig.HipHeight ~= nil and hum.HipHeight ~= orig.HipHeight then
			hum.HipHeight = orig.HipHeight
		end
	end
end

local function EnsurePart(p)
	if p == player then return nil end
	local existing = HitboxParts[p]
	if existing and existing.Parent then return existing end
	local char = p.Character
	if not char then return nil end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp then return nil end

	saveOriginalHRP(char)
	for _, obj in ipairs(char:GetDescendants()) do
		if obj:IsA("BasePart") and obj.Name == "HitboxExpander" then
			obj:Destroy()
		end
	end

	local part = Instance.new("Part")
	part.Name = "HitboxExpander"
	part.Size = getTargetSize()
	part.CFrame = hrp.CFrame
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.Locked = true
	part.CastShadow = false
	part.Transparency = 1
	part.Color = Color3.fromRGB(255, 50, 50)
	part.Parent = char

	HitboxParts[p] = part
	return part
end

local function SetPartEnabled(p, enabled)
	local part = EnsurePart(p)
	if not part or not part.Parent then return end
	if enabled then
		part.Size = getTargetSize()
		ApplyAppearance(part)
		part.CanCollide = false
		part.CanTouch = true
		part.CanQuery = true
	else
		part.Transparency = 1
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		applyCollisionToTarget(p, false)
	end
end

local function DestroyPart(p)
	local part = HitboxParts[p]
	if part then
		HitboxParts[p] = nil
		if part.Parent then part:Destroy() end
	end
	applyCollisionToTarget(p, false)
end

local function RefreshAllSizes()
	local size = getTargetSize()
	for _, part in pairs(HitboxParts) do
		if part and part.Parent and part.CanTouch then
			part.Size = size
		end
	end
end

local function RefreshAllAppearance()
	for _, part in pairs(HitboxParts) do
		if part and part.Parent and part.CanTouch then
			ApplyAppearance(part)
		end
	end
end

local function RefreshAllCollide()
	for p in pairs(HitboxParts) do
		local hitbox = HitboxParts[p]
		if hitbox and hitbox.CanTouch then
			local wantCollide = HitboxExtender.Collide and isInGrabStateHitbox(p)
			applyCollisionToTarget(p, wantCollide)
		else
			applyCollisionToTarget(p, false)
		end
	end
end

local function NeutralizarParte(obj)
	if not obj or not obj:IsA("BasePart") then return end
	if obj.Name == "HitboxExpander" then return end
	if obj.CanCollide or obj.CanTouch or obj.CanQuery then
		pcall(function()
			obj.CanCollide = false
			obj.CanTouch = false
			obj.CanQuery = false
		end)
	end
end

local function NeutralizarHitbox(char)
	if not char or not char.Parent then return end
	if Neutralizados[char] then return end
	Neutralizados[char] = true
	local parts = {}
	NeutralizedPartsByChar[char] = parts
	for _, obj in ipairs(char:GetDescendants()) do
		if obj:IsA("BasePart") then
			NeutralizarParte(obj)
			parts[#parts + 1] = obj
		end
		local n = obj.Name:lower()
		if n:find("hitbox") or n:find("hit") then
			pcall(function()
				obj.CanCollide = false
				obj.CanTouch = false
				obj.CanQuery = false
				if obj:IsA("BasePart") then obj.Transparency = 1 end
			end)
		end
	end
end

local function RestaurarHitbox(char)
	if not char or not char.Parent then return end
	Neutralizados[char] = nil
	NeutralizedPartsByChar[char] = nil
	for _, obj in ipairs(char:GetDescendants()) do
		if obj:IsA("BasePart") and obj.Name ~= "HitboxExpander" then
			pcall(function()
				obj.CanCollide = true
				obj.CanTouch = true
				obj.CanQuery = true
			end)
		end
	end
end

local function SmartPoll(p)
	local char = p.Character
	if not char then return end
	local parts = NeutralizedPartsByChar[char]
	if not parts then return end
	for i = #parts, 1, -1 do
		local part = parts[i]
		if not part.Parent then
			table.remove(parts, i)
		elseif part.CanCollide or part.CanTouch or part.CanQuery then
			pcall(function()
				part.CanCollide = false
				part.CanTouch = false
				part.CanQuery = false
			end)
		end
	end
end

local function HookCharacterNeutral(p, char)
	if charConns[char] then
		charConns[char]:Disconnect()
		charConns[char] = nil
	end
	if HitboxExtender.Enabled and not esActivoAhora(p) then
		NeutralizarHitbox(char)
	end
	charConns[char] = char.DescendantAdded:Connect(function(obj)
		if not HitboxExtender.Enabled then return end
		if esActivoAhora(p) then return end
		if not obj:IsA("BasePart") then return end
		if obj.Name == "HitboxExpander" then return end
		if obj.CanCollide or obj.CanTouch or obj.CanQuery then
			pcall(function()
				obj.CanCollide = false
				obj.CanTouch = false
				obj.CanQuery = false
			end)
		end
		local n = obj.Name:lower()
		if (n:find("hitbox") or n:find("hit")) and obj.Transparency ~= 1 then
			pcall(function() obj.Transparency = 1 end)
		end
		local parts = NeutralizedPartsByChar[char]
		if parts then
			parts[#parts + 1] = obj
		else
			NeutralizedPartsByChar[char] = { obj }
		end
	end)
end

local function RefrescarTodo()
	if not HitboxExtender.Enabled then return end
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player and p.Character then
			if esActivoAhora(p) then
				ActivePlayers[p] = true
				if wasNeutralized[p] then
					RestaurarHitbox(p.Character)
					wasNeutralized[p] = nil
				end
				SetPartEnabled(p, true)
			else
				NeutralizarHitbox(p.Character)
				wasNeutralized[p] = true
			end
		end
	end
end

local function RebuildActiveCache()
	table.clear(ActivePlayers)
	if not HitboxExtender.Enabled then return end
	if HitboxExtender.AllTargets and #SavedTargets == 0 then
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= player then ActivePlayers[p] = true end
		end
	else
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= player and esTarget(p) then
				ActivePlayers[p] = true
			end
		end
	end
end

local function UpdateAllActive(enabled)
	for p in pairs(ActivePlayers) do
		SetPartEnabled(p, enabled)
	end
end

local heartbeatConn = nil
local function IniciarProteccion()
	if heartbeatConn then heartbeatConn:Disconnect() end
	heartbeatConn = RunService.Heartbeat:Connect(function()
		if not HitboxExtender.Enabled then return end
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= player and p.Character then
				local isTargetNow = esActivoAhora(p)
				local part = HitboxParts[p]
				local tieneParteActiva = part and part.Parent and part.CanTouch

				if isTargetNow then
					if not tieneParteActiva then
						if wasNeutralized[p] then
							RestaurarHitbox(p.Character)
							wasNeutralized[p] = nil
						end
						SetPartEnabled(p, true)
					end
					ActivePlayers[p] = true
					wasNeutralized[p] = nil

					local currentPart = HitboxParts[p]
					if currentPart and currentPart.Parent then
						local hrp = p.Character:FindFirstChild("HumanoidRootPart")
						if hrp then currentPart.CFrame = hrp.CFrame end
					end

					local wantCollide = HitboxExtender.Collide and isInGrabStateHitbox(p)
					applyCollisionToTarget(p, wantCollide)
				else
					if tieneParteActiva then
						SetPartEnabled(p, false)
					end
					if not wasNeutralized[p] then
						NeutralizarHitbox(p.Character)
						wasNeutralized[p] = true
					end
					SmartPoll(p)
				end
				wasActive[p] = isTargetNow
			end
		end
	end)
end

local function DetenerProteccion()
	if heartbeatConn then
		heartbeatConn:Disconnect()
		heartbeatConn = nil
	end
end

local function ToggleHitbox()
	if HitboxExtender.Enabled then
		HitboxExtender.Enabled = false
		HitboxExtender.AllTargets = false
		if _G.CompactHubQuickBtns and _G.CompactHubQuickBtns.QB_Hitbox then
			_G.CompactHubQuickBtns.QB_Hitbox.set(false)
		end
		pcall(function()
			for p in pairs(HitboxParts) do SetPartEnabled(p, false) end
			table.clear(ActivePlayers)
			table.clear(wasNeutralized)
			table.clear(wasActive)
			table.clear(NeutralizedPartsByChar)
			DetenerProteccion()
			for _, p in ipairs(Players:GetPlayers()) do
				if p ~= player and p.Character then
					RestaurarHitbox(p.Character)
					applyCollisionToTarget(p, false)
				end
			end
		end)
		if ToggleButton then
			ToggleButton.BackgroundColor3 = C.BtnBg
			ToggleButton.TextColor3 = C.SubText
			ToggleButton.BorderColor3 = C.Border
			ToggleButton.Text = "OFF"
		end
	else
		HitboxExtender.Enabled = true
		HitboxExtender.AllTargets = (#SavedTargets == 0)
		if _G.CompactHubQuickBtns and _G.CompactHubQuickBtns.QB_Hitbox then
			_G.CompactHubQuickBtns.QB_Hitbox.set(true)
		end
		pcall(function()
			table.clear(wasActive)
			table.clear(wasNeutralized)
			RebuildActiveCache()
			UpdateAllActive(true)
			IniciarProteccion()
			RefrescarTodo()
		end)
		if ToggleButton then
			ToggleButton.BackgroundColor3 = C.AccentDim
			ToggleButton.TextColor3 = C.Accent
			ToggleButton.BorderColor3 = C.Accent
			ToggleButton.Text = "ON"
		end
	end
end

_G.ToggleHitboxFn = ToggleHitbox

_G.GrabSpam = {
	REMOTE_NAME = "Grab",
	REMOTE_PATH = nil,
	CALLS_PER_FRAME = 4,
	ARGUMENTS = {},
	enabled = false,
	conn = nil,
	remote = nil,
	gHeld = false,
}

do
	local function findRemoteRecursive(parent, name)
		for _, child in ipairs(parent:GetChildren()) do
			if (child:IsA("RemoteEvent") or child:IsA("RemoteFunction")) and child.Name == name then
				return child
			end
			local found = findRemoteRecursive(child, name)
			if found then return found end
		end
		return nil
	end

	if _G.GrabSpam.REMOTE_PATH then
		_G.GrabSpam.remote = loadstring("return " .. _G.GrabSpam.REMOTE_PATH)()
	else
		for _, r in ipairs({game, game:GetService("ReplicatedStorage"), game:GetService("Workspace"), game:GetService("Lighting"), game:GetService("Players"), game:GetService("ReplicatedFirst")}) do
			_G.GrabSpam.remote = findRemoteRecursive(r, _G.GrabSpam.REMOTE_NAME)
			if _G.GrabSpam.remote then break end
		end
	end
end

_G.GrabSpam.start = function()
	if not _G.GrabSpam.remote or _G.GrabSpam.enabled then return end
	_G.GrabSpam.enabled = true
	if _G.GrabSpam.conn then _G.GrabSpam.conn:Disconnect() end
	_G.GrabSpam.conn = game:GetService("RunService").Heartbeat:Connect(function()
		if not _G.GrabSpam.enabled then return end
		for _ = 1, _G.GrabSpam.CALLS_PER_FRAME do
			if not _G.GrabSpam.enabled then break end
			pcall(function()
				if _G.GrabSpam.remote:IsA("RemoteEvent") then
					_G.GrabSpam.remote:FireServer(table.unpack(_G.GrabSpam.ARGUMENTS))
				else
					_G.GrabSpam.remote:InvokeServer(table.unpack(_G.GrabSpam.ARGUMENTS))
				end
			end)
		end
	end)
end

_G.GrabSpam.stop = function()
	if not _G.GrabSpam.enabled then return end
	_G.GrabSpam.enabled = false
	if _G.GrabSpam.conn then
		_G.GrabSpam.conn:Disconnect()
		_G.GrabSpam.conn = nil
	end
end


-- Conecta el botón HB de la barra flotante a ToggleHitbox()
if _G.CompactHubQuickBtns and _G.CompactHubQuickBtns.QB_Hitbox then
	_G.CompactHubQuickBtns.QB_Hitbox.btn.MouseButton1Click:Connect(ToggleHitbox)
end
	if _G.CompactHubQuickBtns.QB_Aim then
		_G.CompactHubQuickBtns.QB_Aim.btn.MouseButton1Click:Connect(function()
			if _G.ToggleAimFn then
				_G.ToggleAimFn()
			end
		end)
	end
	if _G.CompactHubQuickBtns.QB_Speed then
		_G.CompactHubQuickBtns.QB_Speed.btn.MouseButton1Click:Connect(function()
			if _G.ToggleSpeedFn then
				_G.ToggleSpeedFn()
			end
		end)
	end
	if _G.CompactHubQuickBtns.QB_Bot then
		_G.CompactHubQuickBtns.QB_Bot.btn.MouseButton1Click:Connect(function()
			if _G.ToggleBotFn then
				_G.ToggleBotFn()
			end
		end)
	end
	if _G.CompactHubQuickBtns.QB_Grab then
		_G.CompactHubQuickBtns.QB_Grab.btn.MouseButton1Click:Connect(function()
			if _G.ToggleGrabFn then
				_G.ToggleGrabFn()
			end
		end)
	end





local function FindPlayersByName(inputName)
	if #inputName < 3 then return {} end
	inputName = string.lower(inputName)
	local matches = {}
	for _, v in ipairs(Players:GetPlayers()) do
		if v ~= player then
			local dn, un = string.lower(v.DisplayName), string.lower(v.Name)
			if dn == inputName or un == inputName then return { v } end
			if string.find(dn, inputName, 1, true) or string.find(un, inputName, 1, true) then
				table.insert(matches, v)
			end
		end
	end
	return matches
end

local function SortTargets()
	table.sort(SavedTargets, function(a, b)
		return string.lower(a.DisplayName) < string.lower(b.DisplayName)
	end)
end

local function ClearTargetsList()
	for _, child in ipairs(TargetsList:GetChildren()) do
		if child:IsA("Frame") or child:IsA("TextLabel") then child:Destroy() end
	end
end

local RefreshTargetsList
local function RemoveTarget(userId)
	local idx
	for i, t in ipairs(SavedTargets) do
		if t.UserId == userId then idx = i; break end
	end
	if not idx then return end
	table.remove(SavedTargets, idx)
	RebuildTargetIds()

	local tp = Players:GetPlayerByUserId(userId)
	if #SavedTargets == 0 then
		if HitboxExtender.Enabled then
			HitboxExtender.AllTargets = true
			for _, p in ipairs(Players:GetPlayers()) do
				if p ~= player then
					ActivePlayers[p] = true
					wasActive[p] = nil
					wasNeutralized[p] = nil
					if p.Character then
						Neutralizados[p.Character] = nil
						RestaurarHitbox(p.Character)
						if p.Character:FindFirstChild("HumanoidRootPart") then
							SetPartEnabled(p, true)
						end
					end
				end
			end
		elseif tp then
			ActivePlayers[tp] = nil
			wasNeutralized[tp] = nil
			wasActive[tp] = nil
			SetPartEnabled(tp, false)
			applyCollisionToTarget(tp, false)
			if tp.Character then Neutralizados[tp.Character] = nil end
		end
	elseif tp then
		ActivePlayers[tp] = nil
		wasNeutralized[tp] = nil
		wasActive[tp] = nil
		SetPartEnabled(tp, false)
		applyCollisionToTarget(tp, false)
		if tp.Character then Neutralizados[tp.Character] = nil end
	end

	RebuildActiveCache()
	if TargetsPanel.Visible then RefreshTargetsList() end
end

RefreshTargetsList = function()
	ClearTargetsList()
	if #SavedTargets == 0 then
		local lbl = Instance.new("TextLabel")
		lbl.Name = "EmptyLabel"
		lbl.Parent = TargetsList
		lbl.BackgroundTransparency = 1
		lbl.Size = UDim2.new(1, -8, 0, 40)
		lbl.Font = Enum.Font.Gotham
		lbl.Text = "No hay targets guardados\nSe aplicará a TODOS"
		lbl.TextColor3 = C.SubText
		lbl.TextSize = 10
		lbl.TextXAlignment = Enum.TextXAlignment.Center
		lbl.TextYAlignment = Enum.TextYAlignment.Center
		TargetsList.CanvasSize = UDim2.new(0, 0, 0, 56)
		return
	end
	for _, target in ipairs(SavedTargets) do
		local frame = Instance.new("Frame")
		frame.Parent = TargetsList
		frame.BackgroundColor3 = C.BtnBg
		frame.BorderColor3 = C.Border
		frame.BorderSizePixel = 1
		frame.Size = UDim2.new(1, -4, 0, 28)

		local lbl = Instance.new("TextLabel")
		lbl.Parent = frame
		lbl.BackgroundTransparency = 1
		lbl.Size = UDim2.new(1, -34, 1, 0)
		lbl.Position = UDim2.new(0, 8, 0, 0)
		lbl.Font = Enum.Font.Gotham
		lbl.Text = target.DisplayName .. " (@" .. target.Name .. ")"
		lbl.TextColor3 = C.Text
		lbl.TextSize = 10
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextYAlignment = Enum.TextYAlignment.Center

		local del = Instance.new("TextButton")
		del.Parent = frame
		del.BackgroundColor3 = C.DangerDim
		del.BorderSizePixel = 0
		del.Size = UDim2.new(0, 22, 0, 20)
		del.Position = UDim2.new(1, -26, 0.5, -10)
		del.Font = Enum.Font.GothamBold
		del.Text = "X"
		del.TextColor3 = C.Danger
		del.TextSize = 12
		del.AutoButtonColor = false
		local uid = target.UserId
		del.MouseButton1Click:Connect(function() RemoveTarget(uid) end)
	end
	TargetsList.CanvasSize = UDim2.new(0, 0, 0, #SavedTargets * 32 + 8)
end

local function SaveTarget(tp)
	for _, t in ipairs(SavedTargets) do
		if t.UserId == tp.UserId then return false end
	end
	if HitboxExtender.AllTargets then HitboxExtender.AllTargets = false end
	table.insert(SavedTargets, {
		UserId = tp.UserId,
		Name = tp.Name,
		DisplayName = tp.DisplayName
	})
	SortTargets()
	RebuildTargetIds()
	RebuildActiveCache()

	wasActive[tp] = nil
	wasNeutralized[tp] = nil
	if tp.Character then Neutralizados[tp.Character] = nil end

	if HitboxExtender.Enabled then
		if tp.Character and tp.Character:FindFirstChild("HumanoidRootPart") then
			RestaurarHitbox(tp.Character)
			SetPartEnabled(tp, true)
		end
	else
		EnsurePart(tp)
	end
	if TargetsPanel.Visible then RefreshTargetsList() end
	return true
end

local function RemoveAllTargets()
	SavedTargets = {}
	RebuildTargetIds()
	if HitboxExtender.Enabled then
		HitboxExtender.AllTargets = true
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= player then
				ActivePlayers[p] = true
				wasActive[p] = nil
				wasNeutralized[p] = nil
				if p.Character then
					Neutralizados[p.Character] = nil
					RestaurarHitbox(p.Character)
					if p.Character:FindFirstChild("HumanoidRootPart") then
						SetPartEnabled(p, true)
					end
				end
			end
		end
	else
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= player then
				ActivePlayers[p] = nil
				wasNeutralized[p] = nil
				wasActive[p] = nil
				SetPartEnabled(p, false)
				applyCollisionToTarget(p, false)
			end
		end
	end
	RebuildActiveCache()
	if TargetsPanel.Visible then RefreshTargetsList() end
end

local function ShowSelectionDialog(matches, callback)
	for _, child in pairs(SelectionList:GetChildren()) do
		if child:IsA("TextButton") then child:Destroy() end
	end
	for _, match in pairs(matches) do
		local btn = Instance.new("TextButton")
		btn.Parent = SelectionList
		btn.BackgroundColor3 = C.BtnBg
		btn.BorderColor3 = C.Border
		btn.BorderSizePixel = 1
		btn.Size = UDim2.new(1, -4, 0, 26)
		btn.Font = Enum.Font.Gotham
		btn.Text = match.DisplayName .. " (@" .. match.Name .. ")"
		btn.TextColor3 = C.Text
		btn.TextSize = 10
		btn.AutoButtonColor = false
		btn.ZIndex = 11
		btn.MouseButton1Click:Connect(function()
			SelectionGui.Visible = false
			callback(match)
		end)
	end
	SelectionList.CanvasSize = UDim2.new(0, 0, 0, #matches * 30 + 8)
	SelectionGui.Visible = true
end

PrincipalTab.MouseButton1Click:Connect(function()
	PrincipalPanel.Visible = true
	TargetsPanel.Visible = false
	PrincipalTab.BackgroundColor3 = C.AccentDim
	PrincipalTab.TextColor3 = C.Accent
	TargetsTab.BackgroundColor3 = C.Sidebar
	TargetsTab.TextColor3 = C.SubText
end)

TargetsTab.MouseButton1Click:Connect(function()
	PrincipalPanel.Visible = false
	TargetsPanel.Visible = true
	PrincipalTab.BackgroundColor3 = C.Sidebar
	PrincipalTab.TextColor3 = C.SubText
	TargetsTab.BackgroundColor3 = C.AccentDim
	TargetsTab.TextColor3 = C.Accent
	RefreshTargetsList()
end)

CancelButton.MouseButton1Click:Connect(function()
	SelectionGui.Visible = false
end)

TargetSelector.FocusLost:Connect(function()
	local name = TargetSelector.Text
	if #name < 3 then return end
	local matches = FindPlayersByName(name)
	if #matches == 0 then return end
	if #matches == 1 then
		SaveTarget(matches[1])
		TargetSelector.Text = ""
	else
		ShowSelectionDialog(matches, function(sel)
			SaveTarget(sel)
			TargetSelector.Text = ""
		end)
	end
end)

SizeSlider.FocusLost:Connect(function()
	local v = tonumber(SizeSlider.Text)
	if v then
		v = math.clamp(v, 1, 50)
		HitboxExtender.HitboxSize = v
		SizeSlider.Text = tostring(v)
		SizeLabel.Text = "Hitbox Size: " .. v
		cachedSizeValue = -1
		RefreshAllSizes()
	else
		SizeSlider.Text = tostring(HitboxExtender.HitboxSize)
	end
end)

TransparencyButton.MouseButton1Click:Connect(function()
	if HitboxExtender.TransparentMode == "soft" then
		HitboxExtender.TransparentMode = "full"
		TransparencyButton.Text = "100%"
		TransparencyButton.TextColor3 = C.SubText
		TransparencyButton.BackgroundColor3 = C.InputBg
		TransparencyButton.BorderColor3 = C.Border
	else
		HitboxExtender.TransparentMode = "soft"
		TransparencyButton.Text = "80%"
		TransparencyButton.TextColor3 = C.Accent
		TransparencyButton.BackgroundColor3 = C.AccentDim
		TransparencyButton.BorderColor3 = C.Accent
	end
	RefreshAllAppearance()
end)

CollideButton.MouseButton1Click:Connect(function()
	HitboxExtender.Collide = not HitboxExtender.Collide
	if HitboxExtender.Collide then
		CollideButton.Text = "ON"
		CollideButton.TextColor3 = C.Accent
		CollideButton.BackgroundColor3 = C.AccentDim
		CollideButton.BorderColor3 = C.Accent
	else
		CollideButton.Text = "OFF"
		CollideButton.TextColor3 = C.SubText
		CollideButton.BackgroundColor3 = C.InputBg
		CollideButton.BorderColor3 = C.Border
	end
	RefreshAllCollide()
end)

ToggleButton.MouseButton1Click:Connect(ToggleHitbox)
DeleteAllButton.MouseButton1Click:Connect(RemoveAllTargets)

UserInputService.InputBegan:Connect(function(input, gp)
	if gp then return end
	if input.KeyCode == Enum.KeyCode.E then
		ToggleHitbox()
	end
end)

local function HookPlayer(p)
	if p == player then return end
	p.CharacterAdded:Connect(function(char)
		wasActive[p] = nil
		wasNeutralized[p] = nil
		HitboxParts[p] = nil
		HookCharacterNeutral(p, char)

		if HitboxExtender.Enabled then
			if esActivoAhora(p) then
				ActivePlayers[p] = true
				local hrp = char:FindFirstChild("HumanoidRootPart")
				if hrp then
					RestaurarHitbox(char)
					SetPartEnabled(p, true)
				else
					local conn
					conn = char.ChildAdded:Connect(function(child)
						if child.Name == "HumanoidRootPart" then
							if conn then conn:Disconnect(); conn = nil end
							if HitboxExtender.Enabled and esActivoAhora(p) then
								RestaurarHitbox(char)
								SetPartEnabled(p, true)
							end
						end
					end)
				end
			else
				NeutralizarHitbox(char)
				wasNeutralized[p] = true
			end
		end
	end)

	if p.Character then
		HookCharacterNeutral(p, p.Character)
		if HitboxExtender.Enabled then
			if esActivoAhora(p) then
				ActivePlayers[p] = true
				wasNeutralized[p] = nil
				wasActive[p] = nil
				if p.Character:FindFirstChild("HumanoidRootPart") then
					SetPartEnabled(p, true)
				end
			else
				NeutralizarHitbox(p.Character)
				wasNeutralized[p] = true
			end
		end
	end
end

for _, p in ipairs(Players:GetPlayers()) do HookPlayer(p) end
Players.PlayerAdded:Connect(HookPlayer)

-- =========================================================
-- PESTAÑA AIMLOOK
-- =========================================================
local aimPage = pages["Aimlook"]

local AimTabBar = Instance.new("Frame")
AimTabBar.Parent = aimPage
AimTabBar.BackgroundTransparency = 1
AimTabBar.BorderSizePixel = 0
AimTabBar.Size = UDim2.new(1, 0, 0, 32)

local AimTabBarLine = Instance.new("Frame")
AimTabBarLine.Parent = aimPage
AimTabBarLine.BackgroundColor3 = C.Border
AimTabBarLine.BorderSizePixel = 0
AimTabBarLine.Position = UDim2.new(0, 0, 0, 32)
AimTabBarLine.Size = UDim2.new(1, 0, 0, 1)

local AimPrincipalTab = Instance.new("TextButton")
AimPrincipalTab.Parent = AimTabBar
AimPrincipalTab.BackgroundColor3 = C.AccentDim
AimPrincipalTab.BorderSizePixel = 0
AimPrincipalTab.Size = UDim2.new(0.5, -4, 1, -4)
AimPrincipalTab.Position = UDim2.new(0, 2, 0, 2)
AimPrincipalTab.Font = Enum.Font.GothamBold
AimPrincipalTab.Text = "Principal"
AimPrincipalTab.TextColor3 = C.Accent
AimPrincipalTab.TextSize = 13
AimPrincipalTab.AutoButtonColor = false
addCorner(AimPrincipalTab, 6)

local AimTargetsTab = Instance.new("TextButton")
AimTargetsTab.Parent = AimTabBar
AimTargetsTab.BackgroundColor3 = C.Sidebar
AimTargetsTab.BorderSizePixel = 0
AimTargetsTab.Size = UDim2.new(0.5, -4, 1, -4)
AimTargetsTab.Position = UDim2.new(0.5, 2, 0, 2)
AimTargetsTab.Font = Enum.Font.GothamBold
AimTargetsTab.Text = "Targets"
AimTargetsTab.TextColor3 = C.SubText
AimTargetsTab.TextSize = 13
AimTargetsTab.AutoButtonColor = false
addCorner(AimTargetsTab, 6)


local AimPrincipalPanel = Instance.new("Frame")
AimPrincipalPanel.Parent = aimPage
AimPrincipalPanel.BackgroundTransparency = 1
AimPrincipalPanel.Position = UDim2.new(0, 0, 0, 33)
AimPrincipalPanel.Size = UDim2.new(1, 0, 1, -33)
AimPrincipalPanel.Visible = true

local AimCenter = Instance.new("Frame")
AimCenter.Parent = AimPrincipalPanel
AimCenter.BackgroundTransparency = 1
AimCenter.Size = UDim2.new(1, 0, 1, 0)

local AimCenterPad = Instance.new("UIPadding")
AimCenterPad.PaddingTop = UDim.new(0, 18)
AimCenterPad.Parent = AimCenter

local AimCenterLayout = Instance.new("UIListLayout")
AimCenterLayout.Parent = AimCenter
AimCenterLayout.SortOrder = Enum.SortOrder.LayoutOrder
AimCenterLayout.Padding = UDim.new(0, 12)
AimCenterLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center

local targetBox = Instance.new("TextBox")
targetBox.Parent = AimCenter
targetBox.LayoutOrder = 1
targetBox.Size = UDim2.new(0, 224, 0, 32)
targetBox.BackgroundColor3 = C.InputBg
targetBox.BorderColor3 = C.Border
targetBox.BorderSizePixel = 1
targetBox.TextColor3 = C.Text
targetBox.PlaceholderText = "User (mínimo 3 letras)"
targetBox.PlaceholderColor3 = C.SubText
targetBox.Text = ""
targetBox.TextSize = 11
targetBox.Font = Enum.Font.Gotham
targetBox.ClearTextOnFocus = false

local aimButton = Instance.new("TextButton")
aimButton.Parent = AimCenter
aimButton.LayoutOrder = 2
aimButton.Size = UDim2.new(0, 224, 0, 34)
aimButton.BackgroundColor3 = C.BtnBg
aimButton.BorderColor3 = C.Border
aimButton.BorderSizePixel = 1
aimButton.TextColor3 = C.SubText
aimButton.Text = "AIM  OFF"
aimButton.TextSize = 13
aimButton.Font = Enum.Font.GothamBold
aimButton.AutoButtonColor = false

local unlimitedButton = Instance.new("TextButton")
unlimitedButton.Parent = AimCenter
unlimitedButton.LayoutOrder = 3
unlimitedButton.Size = UDim2.new(0, 224, 0, 34)
unlimitedButton.BackgroundColor3 = C.BtnBg
unlimitedButton.BorderColor3 = C.Border
unlimitedButton.BorderSizePixel = 1
unlimitedButton.TextColor3 = C.SubText
unlimitedButton.Text = "UNLIMITED  OFF"
unlimitedButton.TextSize = 12
unlimitedButton.Font = Enum.Font.GothamBold
unlimitedButton.AutoButtonColor = false

local AimTargetsPanel = Instance.new("Frame")
AimTargetsPanel.Parent = aimPage
AimTargetsPanel.BackgroundTransparency = 1
AimTargetsPanel.BorderSizePixel = 0
AimTargetsPanel.Position = UDim2.new(0, 0, 0, 33)
AimTargetsPanel.Size = UDim2.new(1, 0, 1, -33)
AimTargetsPanel.Visible = false

local AimTargetsList = Instance.new("ScrollingFrame")
AimTargetsList.Parent = AimTargetsPanel
AimTargetsList.BackgroundColor3 = C.ControlBg
AimTargetsList.BorderColor3 = C.Border
AimTargetsList.BorderSizePixel = 1
AimTargetsList.Size = UDim2.new(0, 224, 0, 204)
AimTargetsList.Position = UDim2.new(0.5, -112, 0, 12)
AimTargetsList.CanvasSize = UDim2.new(0, 0, 0, 0)
AimTargetsList.ScrollBarThickness = 3
AimTargetsList.ScrollBarImageColor3 = C.Accent

local AimTargetsListLayout = Instance.new("UIListLayout")
AimTargetsListLayout.Parent = AimTargetsList
AimTargetsListLayout.SortOrder = Enum.SortOrder.LayoutOrder
AimTargetsListLayout.Padding = UDim.new(0, 4)

local AimTargetsListPad = Instance.new("UIPadding")
AimTargetsListPad.PaddingTop = UDim.new(0, 4)
AimTargetsListPad.PaddingLeft = UDim.new(0, 4)
AimTargetsListPad.PaddingRight = UDim.new(0, 4)
AimTargetsListPad.Parent = AimTargetsList

local AimSelectionGui = Instance.new("Frame")
AimSelectionGui.Parent = AimPrincipalPanel
AimSelectionGui.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
AimSelectionGui.BackgroundTransparency = 0.35
AimSelectionGui.BorderSizePixel = 0
AimSelectionGui.Size = UDim2.new(1, 0, 1, 0)
AimSelectionGui.Visible = false
AimSelectionGui.ZIndex = 10

local AimSelectionBox = Instance.new("Frame")
AimSelectionBox.Parent = AimSelectionGui
AimSelectionBox.BackgroundColor3 = C.Sidebar
AimSelectionBox.BorderColor3 = C.Accent
AimSelectionBox.BorderSizePixel = 1
AimSelectionBox.Size = UDim2.new(0, 224, 0, 168)
AimSelectionBox.Position = UDim2.new(0.5, -112, 0.5, -84)
AimSelectionBox.ZIndex = 11

local AimSelectionTitle = Instance.new("TextLabel")
AimSelectionTitle.Parent = AimSelectionBox
AimSelectionTitle.BackgroundColor3 = C.AccentDim
AimSelectionTitle.BorderSizePixel = 0
AimSelectionTitle.Size = UDim2.new(1, 0, 0, 30)
AimSelectionTitle.Font = Enum.Font.GothamBold
AimSelectionTitle.Text = "Selecciona un jugador"
AimSelectionTitle.TextColor3 = C.Accent
AimSelectionTitle.TextSize = 12
AimSelectionTitle.TextXAlignment = Enum.TextXAlignment.Center
AimSelectionTitle.ZIndex = 11

local AimSelectionList = Instance.new("ScrollingFrame")
AimSelectionList.Parent = AimSelectionBox
AimSelectionList.BackgroundColor3 = C.ControlBg
AimSelectionList.BorderColor3 = C.Border
AimSelectionList.BorderSizePixel = 1
AimSelectionList.Size = UDim2.new(0, 208, 0, 92)
AimSelectionList.Position = UDim2.new(0, 8, 0, 36)
AimSelectionList.ZIndex = 11
AimSelectionList.CanvasSize = UDim2.new(0, 0, 0, 0)
AimSelectionList.ScrollBarThickness = 3
AimSelectionList.ScrollBarImageColor3 = C.Accent

local AimSelLayout = Instance.new("UIListLayout")
AimSelLayout.Parent = AimSelectionList
AimSelLayout.SortOrder = Enum.SortOrder.LayoutOrder
AimSelLayout.Padding = UDim.new(0, 4)

local AimSelPad = Instance.new("UIPadding")
AimSelPad.PaddingTop = UDim.new(0, 4)
AimSelPad.PaddingLeft = UDim.new(0, 4)
AimSelPad.PaddingRight = UDim.new(0, 4)
AimSelPad.Parent = AimSelectionList

local AimCancelButton = Instance.new("TextButton")
AimCancelButton.Parent = AimSelectionBox
AimCancelButton.BackgroundColor3 = C.BtnBg
AimCancelButton.BorderColor3 = C.Border
AimCancelButton.BorderSizePixel = 1
AimCancelButton.Size = UDim2.new(0, 80, 0, 24)
AimCancelButton.Position = UDim2.new(0.5, -40, 1, -32)
AimCancelButton.Font = Enum.Font.GothamBold
AimCancelButton.Text = "Cancelar"
AimCancelButton.TextColor3 = C.Text
AimCancelButton.TextSize = 11
AimCancelButton.AutoButtonColor = false
AimCancelButton.ZIndex = 11

local selectedTargets = {}
local aimbotEnabled = false
local unlimitedRange = false
local lastTargetPos, lastTargetTime, lastTargetRef = nil, nil, nil
local grabCooldownEnd = 0

local refreshAimTargets, removeAimTarget, addAimTarget

addAimTarget = function(p)
	if not p or p == player then return end
	for _, t in ipairs(selectedTargets) do
		if t == p then return end
	end
	table.insert(selectedTargets, p)
	refreshAimTargets()
end

removeAimTarget = function(p)
	for i, t in ipairs(selectedTargets) do
		if t == p then
			table.remove(selectedTargets, i)
			break
		end
	end
	refreshAimTargets()
end

refreshAimTargets = function()
	for i = #selectedTargets, 1, -1 do
		if not selectedTargets[i].Parent then
			table.remove(selectedTargets, i)
		end
	end
	for _, child in ipairs(AimTargetsList:GetChildren()) do
		if child:IsA("Frame") or child:IsA("TextLabel") then
			child:Destroy()
		end
	end
	AimTargetsTab.Text = "Targets (" .. #selectedTargets .. ")"

	if #selectedTargets == 0 then
		local emptyLabel = Instance.new("TextLabel")
		emptyLabel.Size = UDim2.new(1, -8, 0, 36)
		emptyLabel.BackgroundTransparency = 1
		emptyLabel.TextColor3 = C.SubText
		emptyLabel.TextSize = 10
		emptyLabel.Font = Enum.Font.Gotham
		emptyLabel.Text = "Sin objetivos"
		emptyLabel.Parent = AimTargetsList
		AimTargetsList.CanvasSize = UDim2.new(0, 0, 0, 44)
	else
		for i, target in ipairs(selectedTargets) do
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, -4, 0, 28)
			row.BackgroundColor3 = C.BtnBg
			row.BorderColor3 = C.Border
			row.BorderSizePixel = 1
			row.LayoutOrder = i
			row.Parent = AimTargetsList

			local nameLabel = Instance.new("TextLabel")
			nameLabel.Size = UDim2.new(1, -34, 1, 0)
			nameLabel.Position = UDim2.new(0, 8, 0, 0)
			nameLabel.BackgroundTransparency = 1
			nameLabel.TextColor3 = C.Text
			nameLabel.TextSize = 10
			nameLabel.Font = Enum.Font.Gotham
			nameLabel.TextXAlignment = Enum.TextXAlignment.Left
			nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
			nameLabel.Text = target.DisplayName .. " (@" .. target.Name .. ")"
			nameLabel.Parent = row

			local xBtn = Instance.new("TextButton")
			xBtn.Size = UDim2.new(0, 22, 0, 20)
			xBtn.Position = UDim2.new(1, -26, 0.5, -10)
			xBtn.BackgroundColor3 = C.DangerDim
			xBtn.TextColor3 = C.Danger
			xBtn.TextSize = 12
			xBtn.Font = Enum.Font.GothamBold
			xBtn.Text = "X"
			xBtn.BorderSizePixel = 0
			xBtn.AutoButtonColor = false
			xBtn.Parent = row
			xBtn.MouseButton1Click:Connect(function()
				removeAimTarget(target)
			end)
		end
		AimTargetsList.CanvasSize = UDim2.new(0, 0, 0, #selectedTargets * 32 + 8)
	end
end

AimPrincipalTab.MouseButton1Click:Connect(function()
	AimPrincipalPanel.Visible = true
	AimTargetsPanel.Visible = false
	AimPrincipalTab.BackgroundColor3 = C.AccentDim
	AimPrincipalTab.TextColor3 = C.Accent
	AimTargetsTab.BackgroundColor3 = C.Sidebar
	AimTargetsTab.TextColor3 = C.SubText
end)

AimTargetsTab.MouseButton1Click:Connect(function()
	AimPrincipalPanel.Visible = false
	AimTargetsPanel.Visible = true
	AimPrincipalTab.BackgroundColor3 = C.Sidebar
	AimPrincipalTab.TextColor3 = C.SubText
	AimTargetsTab.BackgroundColor3 = C.AccentDim
	AimTargetsTab.TextColor3 = C.Accent
	refreshAimTargets()
end)

AimCancelButton.MouseButton1Click:Connect(function()
	AimSelectionGui.Visible = false
end)

local function isInGrabStateAim()
	if not rootPart or not character or not humanoid then return false end
	if rootPart.Anchored then return true end

	local st = humanoid:GetState()
	if st == Enum.HumanoidStateType.PlatformStanding or st == Enum.HumanoidStateType.Physics then
		return true
	end

	for _, c in ipairs(rootPart:GetChildren()) do
		if c:IsA("WeldConstraint") or c:IsA("Weld") or c:IsA("Motor6D") then
			local p0, p1 = c.Part0, c.Part1
			if p0 and p1 then
				if p0:IsDescendantOf(character) ~= p1:IsDescendantOf(character) then
					return true
				end
			end
		end
	end

	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= player and other.Character then
			local otherRoot = other.Character:FindFirstChild("HumanoidRootPart")
			if otherRoot and (rootPart.Position - otherRoot.Position).Magnitude < GRAB_DISTANCE then
				return true
			end
		end
	end

	for _, name in ipairs({
		"Grabbing", "IsGrabbing",
		"Holding", "IsHolding",
		"Carrying", "IsCarrying",
		"Grabbed", "IsGrabbed"
	}) do
		if character:GetAttribute(name) == true then return true end
		if rootPart:GetAttribute(name) == true then return true end
		if humanoid:GetAttribute(name) == true then return true end
	end

	return false
end

local function findAimMatches(query)
	query = string.lower(query)
	local exact, prefix = {}, {}
	for _, target in ipairs(Players:GetPlayers()) do
		if target ~= player then
			local un = string.lower(target.Name)
			local dn = string.lower(target.DisplayName)
			if un == query or dn == query then
				table.insert(exact, target)
			elseif string.sub(un, 1, #query) == query or string.sub(dn, 1, #query) == query then
				table.insert(prefix, target)
			end
		end
	end
	return #exact > 0 and exact or prefix
end

local function showAimSelection(matches)
	for _, child in ipairs(AimSelectionList:GetChildren()) do
		if child:IsA("TextButton") then child:Destroy() end
	end
	for i, match in ipairs(matches) do
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, -4, 0, 26)
		btn.BackgroundColor3 = C.BtnBg
		btn.BorderColor3 = C.Border
		btn.BorderSizePixel = 1
		btn.TextColor3 = C.Text
		btn.TextSize = 10
		btn.Font = Enum.Font.Gotham
		btn.Text = match.DisplayName .. " (@" .. match.Name .. ")"
		btn.AutoButtonColor = false
		btn.LayoutOrder = i
		btn.ZIndex = 11
		btn.Parent = AimSelectionList
		btn.MouseButton1Click:Connect(function()
			addAimTarget(match)
			targetBox.Text = ""
			AimSelectionGui.Visible = false
		end)
	end
	AimSelectionList.CanvasSize = UDim2.new(0, 0, 0, #matches * 30 + 8)
	AimSelectionGui.Visible = true
end

targetBox.Focused:Connect(function()
	targetBox.Text = ""
	AimSelectionGui.Visible = false
	targetBox.BorderColor3 = C.Accent
end)

targetBox.FocusLost:Connect(function()
	targetBox.BorderColor3 = C.Border
	local query = targetBox.Text
	if query == "" or #query < MIN_QUERY_LENGTH then
		AimSelectionGui.Visible = false
		return
	end
	local matches = findAimMatches(query)
	if #matches == 0 then
		AimSelectionGui.Visible = false
	elseif #matches == 1 then
		addAimTarget(matches[1])
		targetBox.Text = ""
		AimSelectionGui.Visible = false
	else
		showAimSelection(matches)
	end
end)

local function getAimTarget()
	for i = #selectedTargets, 1, -1 do
		if not selectedTargets[i].Parent then
			table.remove(selectedTargets, i)
		end
	end
	local maxDist = unlimitedRange and math.huge or AIM_DISTANCE
	if not rootPart then return nil end

	if #selectedTargets > 0 then
		local closest, closestDist = nil, maxDist
		for _, t in ipairs(selectedTargets) do
			if t.Character and t.Character:FindFirstChild("HumanoidRootPart") then
				local dist = (rootPart.Position - t.Character.HumanoidRootPart.Position).Magnitude
				if dist < closestDist then
					closestDist = dist
					closest = t
				end
			end
		end
		return closest
	end

	if targetBox.Text == "" then
		local closest, closestDist = nil, maxDist
		for _, target in ipairs(Players:GetPlayers()) do
			if target ~= player and target.Character and target.Character:FindFirstChild("HumanoidRootPart") then
				local dist = (rootPart.Position - target.Character.HumanoidRootPart.Position).Magnitude
				if dist < closestDist then
					closestDist = dist
					closest = target
				end
			end
		end
		return closest
	end
	return nil
end

_G.ToggleAimFn = function()
	aimbotEnabled = not aimbotEnabled
	if aimbotEnabled then
		aimButton.Text = "AIM  ON"
		aimButton.BackgroundColor3 = C.AccentDim
		aimButton.TextColor3 = C.Accent
		aimButton.BorderColor3 = C.Accent
	else
		aimButton.Text = "AIM  OFF"
		aimButton.BackgroundColor3 = C.BtnBg
		aimButton.TextColor3 = C.SubText
		aimButton.BorderColor3 = C.Border
	end
	if _G.CompactHubQuickBtns and _G.CompactHubQuickBtns.QB_Aim then
		_G.CompactHubQuickBtns.QB_Aim.set(aimbotEnabled)
	end
end

aimButton.MouseButton1Click:Connect(_G.ToggleAimFn)


unlimitedButton.MouseButton1Click:Connect(function()
	unlimitedRange = not unlimitedRange
	if unlimitedRange then
		unlimitedButton.Text = "UNLIMITED  ON"
		unlimitedButton.BackgroundColor3 = C.AccentDim
		unlimitedButton.TextColor3 = C.Accent
		unlimitedButton.BorderColor3 = C.Accent
	else
		unlimitedButton.Text = "UNLIMITED  OFF"
		unlimitedButton.BackgroundColor3 = C.BtnBg
		unlimitedButton.TextColor3 = C.SubText
		unlimitedButton.BorderColor3 = C.Border
	end
end)

RunService.RenderStepped:Connect(function()
	if isInGrabStateAim() then
		grabCooldownEnd = tick() + GRAB_COOLDOWN_TIME
		lastTargetPos, lastTargetTime, lastTargetRef = nil, nil, nil
		return
	end
	if tick() < grabCooldownEnd then return end

	local currentTarget = getAimTarget()
	if aimbotEnabled and currentTarget and currentTarget.Character then
		local tRoot = currentTarget.Character:FindFirstChild("HumanoidRootPart")
		if tRoot and rootPart then
			local distance = (rootPart.Position - tRoot.Position).Magnitude
			local effectiveLockDistance = unlimitedRange and math.huge or AIM_LOCK_DISTANCE
			if distance <= effectiveLockDistance then
				local now = tick()
				local currentPos = tRoot.Position
				if lastTargetRef ~= currentTarget then
					lastTargetRef = currentTarget
					lastTargetPos = currentPos
					lastTargetTime = now
				end

				local leadPos = currentPos
				if lastTargetPos and lastTargetTime then
					local dt = now - lastTargetTime
					if dt > 0.001 then
						local velocity = (currentPos - lastTargetPos) / dt
						local horizVel = Vector3.new(velocity.X, 0, velocity.Z)
						if horizVel.Magnitude > MIN_SPEED_FOR_LEAD then
							leadPos = currentPos + horizVel * PREDICTION_TIME
						end
					end
				end
				lastTargetPos = currentPos
				lastTargetTime = now

				local lookPos = Vector3.new(leadPos.X, rootPart.Position.Y, leadPos.Z)
				rootPart.CFrame = CFrame.lookAt(rootPart.Position, lookPos)
			else
				lastTargetPos, lastTargetTime, lastTargetRef = nil, nil, nil
			end
		end
	else
		lastTargetPos, lastTargetTime, lastTargetRef = nil, nil, nil
	end
end)

-- =========================================================
-- PESTAÑA SPEED
-- =========================================================
local speedPage = pages["Speed"]

local SpeedHeader = Instance.new("Frame")
SpeedHeader.Parent = speedPage
SpeedHeader.BackgroundTransparency = 1
SpeedHeader.BorderSizePixel = 0
SpeedHeader.Size = UDim2.new(1, 0, 0, 32)

local SpeedHeaderLine = Instance.new("Frame")
SpeedHeaderLine.Parent = speedPage
SpeedHeaderLine.BackgroundColor3 = C.Border
SpeedHeaderLine.BorderSizePixel = 0
SpeedHeaderLine.Position = UDim2.new(0, 0, 0, 32)
SpeedHeaderLine.Size = UDim2.new(1, 0, 0, 1)

local SpeedTitle = Instance.new("TextLabel")
SpeedTitle.Parent = SpeedHeader
SpeedTitle.BackgroundTransparency = 1
SpeedTitle.Size = UDim2.new(1, 0, 1, 0)
SpeedTitle.Font = Enum.Font.GothamBold
SpeedTitle.Text = "TPWalk / Anti-Slow"
SpeedTitle.TextColor3 = C.Accent
SpeedTitle.TextSize = 13

local SpeedCenter = Instance.new("Frame")
SpeedCenter.Parent = speedPage
SpeedCenter.BackgroundTransparency = 1
SpeedCenter.Position = UDim2.new(0, 0, 0, 33)
SpeedCenter.Size = UDim2.new(1, 0, 1, -33)

local SpeedCenterPad = Instance.new("UIPadding")
SpeedCenterPad.PaddingTop = UDim.new(0, 18)
SpeedCenterPad.Parent = SpeedCenter

local SpeedCenterLayout = Instance.new("UIListLayout")
SpeedCenterLayout.Parent = SpeedCenter
SpeedCenterLayout.SortOrder = Enum.SortOrder.LayoutOrder
SpeedCenterLayout.Padding = UDim.new(0, 12)
SpeedCenterLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center

local SpeedSizeFrame = Instance.new("Frame")
SpeedSizeFrame.Parent = SpeedCenter
SpeedSizeFrame.LayoutOrder = 1
SpeedSizeFrame.BackgroundColor3 = C.ControlBg
SpeedSizeFrame.BorderColor3 = C.Border
SpeedSizeFrame.BorderSizePixel = 1
SpeedSizeFrame.Size = UDim2.new(0, 224, 0, 48)

local SpeedLabel = Instance.new("TextLabel")
SpeedLabel.Parent = SpeedSizeFrame
SpeedLabel.BackgroundTransparency = 1
SpeedLabel.Size = UDim2.new(1, 0, 0, 18)
SpeedLabel.Position = UDim2.new(0, 0, 0, 4)
SpeedLabel.Font = Enum.Font.Gotham
SpeedLabel.Text = "TP Speed (1 - 50)"
SpeedLabel.TextColor3 = C.Text
SpeedLabel.TextSize = 11

local TPSpeedBox = Instance.new("TextBox")
TPSpeedBox.Parent = SpeedSizeFrame
TPSpeedBox.BackgroundColor3 = C.InputBg
TPSpeedBox.BorderColor3 = C.Border
TPSpeedBox.BorderSizePixel = 1
TPSpeedBox.Position = UDim2.new(0.5, -60, 0, 24)
TPSpeedBox.Size = UDim2.new(0, 120, 0, 18)
TPSpeedBox.Font = Enum.Font.Gotham
TPSpeedBox.PlaceholderText = "1-50"
TPSpeedBox.PlaceholderColor3 = C.SubText
TPSpeedBox.Text = tostring(getgenv().TPSpeed)
TPSpeedBox.TextColor3 = C.Text
TPSpeedBox.TextSize = 11

local TPWalkToggle = Instance.new("TextButton")
TPWalkToggle.Parent = SpeedCenter
TPWalkToggle.LayoutOrder = 2
TPWalkToggle.BackgroundColor3 = C.BtnBg
TPWalkToggle.BorderColor3 = C.Border
TPWalkToggle.BorderSizePixel = 1
TPWalkToggle.Size = UDim2.new(0, 224, 0, 34)
TPWalkToggle.Font = Enum.Font.GothamBold
TPWalkToggle.Text = "TP: OFF  (R)"
TPWalkToggle.TextColor3 = C.SubText
TPWalkToggle.TextSize = 12
TPWalkToggle.AutoButtonColor = false

local AntiSlowToggle = Instance.new("TextButton")
AntiSlowToggle.Parent = SpeedCenter
AntiSlowToggle.LayoutOrder = 3
AntiSlowToggle.BackgroundColor3 = C.AccentDim
AntiSlowToggle.BorderColor3 = C.Accent
AntiSlowToggle.BorderSizePixel = 1
AntiSlowToggle.Size = UDim2.new(0, 224, 0, 34)
AntiSlowToggle.Font = Enum.Font.GothamBold
AntiSlowToggle.Text = "ANTI: ON  (Y)"
AntiSlowToggle.TextColor3 = C.Accent
AntiSlowToggle.TextSize = 12
AntiSlowToggle.AutoButtonColor = false

local function updateSpeedUI()
	if getgenv().TPWalk then
		TPWalkToggle.Text = "TP: ON  (R)"
		TPWalkToggle.BackgroundColor3 = C.AccentDim
		TPWalkToggle.TextColor3 = C.Accent
		TPWalkToggle.BorderColor3 = C.Accent
	else
		TPWalkToggle.Text = "TP: OFF  (R)"
		TPWalkToggle.BackgroundColor3 = C.BtnBg
		TPWalkToggle.TextColor3 = C.SubText
		TPWalkToggle.BorderColor3 = C.Border
	end
	if getgenv().AntiSlow then
		AntiSlowToggle.Text = "ANTI: ON  (Y)"
		AntiSlowToggle.BackgroundColor3 = C.AccentDim
		AntiSlowToggle.TextColor3 = C.Accent
		AntiSlowToggle.BorderColor3 = C.Accent
	else
		AntiSlowToggle.Text = "ANTI: OFF  (Y)"
		AntiSlowToggle.BackgroundColor3 = C.BtnBg
		AntiSlowToggle.TextColor3 = C.SubText
		AntiSlowToggle.BorderColor3 = C.Border
	end
	-- Sincroniza el botón SPD en la barra flotante
	if _G.CompactHubQuickBtns and _G.CompactHubQuickBtns.QB_Speed then
		_G.CompactHubQuickBtns.QB_Speed.set(getgenv().TPWalk == true)
	end
end


TPSpeedBox.FocusLost:Connect(function()
	local value = tonumber(TPSpeedBox.Text)
	if value then
		value = math.clamp(value, 1, 50)
		getgenv().TPSpeed = value
		TPSpeedBox.Text = tostring(value)
	else
		TPSpeedBox.Text = tostring(getgenv().TPSpeed)
	end
end)

_G.ToggleSpeedFn = function()
	getgenv().TPWalk = not getgenv().TPWalk
	updateSpeedUI()
end

TPWalkToggle.MouseButton1Click:Connect(_G.ToggleSpeedFn)


AntiSlowToggle.MouseButton1Click:Connect(function()
	getgenv().AntiSlow = not getgenv().AntiSlow
	updateSpeedUI()
end)

local function restoreWalkSpeed(hum)
	if restoring then return end
	if hum.WalkSpeed < MIN_WALKSPEED then
		restoring = true
		hum.WalkSpeed = MIN_WALKSPEED
		restoring = false
	end
end

hookHumanoidSpeed = function(hum)
	autoAdoptTimer = 0
	hum:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
		if getgenv().AntiSlow and hum.WalkSpeed < MIN_WALKSPEED then
			restoreWalkSpeed(hum)
		end
	end)
end

loadCharacter(player.Character or player.CharacterAdded:Wait())
player.CharacterAdded:Connect(function(newChar)
	loadCharacter(newChar)
	TPSpeedBox.Text = tostring(getgenv().TPSpeed)
	updateSpeedUI()
end)

RunService.Heartbeat:Connect(function(dt)
	local currentChar = player.Character
	if not currentChar then return end
	local currentHumanoid = currentChar:FindFirstChildOfClass("Humanoid")
	if not currentHumanoid then return end

	if getgenv().AntiSlow then
		local ws = currentHumanoid.WalkSpeed
		if ws < MIN_WALKSPEED then
			autoAdoptTimer = 0
			restoreWalkSpeed(currentHumanoid)
		elseif ws > MIN_WALKSPEED then
			autoAdoptTimer = autoAdoptTimer + dt
			if autoAdoptTimer >= AUTO_ADOPT_DELAY then
				MIN_WALKSPEED = ws
				autoAdoptTimer = 0
			end
		else
			autoAdoptTimer = 0
		end
	end

	if getgenv().TPWalk and currentHumanoid.MoveDirection.Magnitude > 0 then
		local speedMultiplier = getSpeedMultiplier(getgenv().TPSpeed)
		local moveDirection = currentHumanoid.MoveDirection
		local baseMoveDistance = 0.05
		local moveDistance = baseMoveDistance * speedMultiplier
		currentChar:TranslateBy(moveDirection * moveDistance)
	end
end)

UserInputService.InputBegan:Connect(function(input, gp)
	if gp then return end
	if input.KeyCode == Enum.KeyCode.R then
		getgenv().TPWalk = not getgenv().TPWalk
		updateSpeedUI()
	elseif input.KeyCode == Enum.KeyCode.Y then
		getgenv().AntiSlow = not getgenv().AntiSlow
		updateSpeedUI()
	end
end)

-- =========================================================
-- PESTAÑA BOT (MeSoPro integrado, paleta CompactHub)
-- =========================================================
local botPage = pages["Bot"]

local function BotNotify(msg)
	pcall(function()
		StarterGui:SetCore("SendNotification", {
			Title = "MeSoPro",
			Text = tostring(msg),
			Duration = 3
		})
	end)
end

local CONFIG_FILE = "MeSoPro_Config.json"
local DefaultConfig = {
	SwitchInterval = 0.5,
	NoDelayV1 = false,
	NoDelayV2 = true,
	BehindDistance = 3,
	BehindHeight = 0,
	TopSpeed = 800,
	TopDistance = 0,
	TopHeight = 14,
	TpGrabBehindDistance = 3,
	TpGrabBehindHeight = 0,
	TpGrabTopSpeed = 800,
	TpGrabTopDistance = 0,
	TpGrabTopHeight = 8,
	TpGrabStartDelay = 0.01,
	TpGrabDuration = 0.2,
	TpGrabReturnBehind = 0.45,
	TpGrabReturnTop = 0.55,
	BugBehindApproachHeight = -10,
	BugTopApproachHeight = 16,
	FlingHeight = 0,
	FlingDistance = 0,
	FlingSpeed = 100,
	FlingV2Height = 0,
	FlingV2Distance = -2.5,
	FlingV2Speed = 50000,
}

local State = {
	Targets = {},
	TargetIndex = 1,
	Active = false,
	Mode = "Behind",
	TpGrab = false,
	BugGrab = false,
	TpGrabRunning = false,
	TpGrabPhase = nil,
}
for k, v in pairs(DefaultConfig) do State[k] = v end

local function SaveConfig()
	local data = {}
	for k in pairs(DefaultConfig) do data[k] = State[k] end
	local env = (typeof(getgenv) == "function" and getgenv()) or _G
	env.MeSoProSavedConfig = data
	local okJson, encoded = pcall(function() return HttpService:JSONEncode(data) end)
	if okJson and typeof(writefile) == "function" then
		pcall(writefile, CONFIG_FILE, encoded)
	end
end

local function LoadConfig()
	local loaded = nil
	if typeof(isfile) == "function" and typeof(readfile) == "function" then
		local okExists, exists = pcall(isfile, CONFIG_FILE)
		if okExists and exists then
			local okRead, raw = pcall(readfile, CONFIG_FILE)
			if okRead and type(raw) == "string" then
				local okDec, decoded = pcall(function() return HttpService:JSONDecode(raw) end)
				if okDec and type(decoded) == "table" then loaded = decoded end
			end
		end
	end
	if not loaded then
		local env = (typeof(getgenv) == "function" and getgenv()) or _G
		if type(env.MeSoProSavedConfig) == "table" then loaded = env.MeSoProSavedConfig end
	end
	if loaded then
		for k, defVal in pairs(DefaultConfig) do
			if loaded[k] ~= nil and type(loaded[k]) == type(defVal) then
				State[k] = loaded[k]
			end
		end
	end
end

local function ResetConfig()
	for k, defVal in pairs(DefaultConfig) do State[k] = defVal end
	local env = (typeof(getgenv) == "function" and getgenv()) or _G
	env.MeSoProSavedConfig = nil
	if typeof(isfile) == "function" and typeof(delfile) == "function" then
		local okExists, exists = pcall(isfile, CONFIG_FILE)
		if okExists and exists then pcall(delfile, CONFIG_FILE) end
	elseif typeof(writefile) == "function" then
		SaveConfig()
	end
end
LoadConfig()

local function GetPlayerAttr(plr, attrName)
	if not plr then return nil end
	local char = plr.Character
	if char then
		local val = char:GetAttribute(attrName)
		if val ~= nil then return val end
	end
	return plr:GetAttribute(attrName)
end

local function IsGrabber(plr)
	return GetPlayerAttr(plr, "GrabAttack") == true or GetPlayerAttr(plr, "CalmGrab") == true
end

local function IsVictim(plr)
	return GetPlayerAttr(plr, "Grabbed") == true
end

local GrabRF = nil
local function GetGrabRemote()
	if GrabRF and GrabRF.Parent then return GrabRF end
	pcall(function()
		GrabRF = ReplicatedStorage.Packages.Knit.Services.CombatService.RF.Grab
	end)
	if not GrabRF then
		for _, inst in ipairs(ReplicatedStorage:GetDescendants()) do
			if (inst:IsA("RemoteFunction") or inst:IsA("RemoteEvent")) and inst.Name == "Grab" then
				GrabRF = inst
				break
			end
		end
	end
	return GrabRF
end
task.spawn(GetGrabRemote)

local function FireGrabRemote(remote)
	if not remote or not remote.Parent then return end
	if remote:IsA("RemoteFunction") then
		task.spawn(function() pcall(function() remote:InvokeServer() end) end)
	elseif remote:IsA("RemoteEvent") then
		pcall(function() remote:FireServer() end)
	end
end

local function GetCurrentTarget()
	if #State.Targets == 0 then
		State.TargetIndex = 1
		return nil
	end
	if State.TargetIndex > #State.Targets or State.TargetIndex < 1 then
		State.TargetIndex = 1
	end

	-- Busca primero desde TargetIndex alguno que esté actualmente en el servidor
	local total = #State.Targets
	for offset = 0, total - 1 do
		local idx = ((State.TargetIndex - 1 + offset) % total) + 1
		local entry = State.Targets[idx]
		local plr = entry and Players:GetPlayerByUserId(entry.UserId)
		if plr and plr.Parent then
			State.TargetIndex = idx
			return plr
		end
	end

	return nil
end

local function HasTarget(plr)
	for _, entry in ipairs(State.Targets) do
		if entry.UserId == plr.UserId then return true end
	end
	return false
end


local function RestoreOwnCamera()
	local char = LocalPlayer.Character
	local ownHum = char and char:FindFirstChildOfClass("Humanoid")
	if ownHum and workspace.CurrentCamera and workspace.CurrentCamera.CameraSubject ~= ownHum then
		workspace.CurrentCamera.CameraSubject = ownHum
	end
end

do
	local lastSafePos = nil
	local voidThreshold = -80
	RunService.Heartbeat:Connect(function()
		local char = LocalPlayer.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not root or not hum or hum.Health <= 0 then return end
		if not State.Active and hum.FloorMaterial ~= Enum.Material.Air and root.Position.Y > voidThreshold + 10 then
			lastSafePos = root.CFrame
		end
		if root.Position.Y < voidThreshold then
			local rescueCF = lastSafePos or CFrame.new(0, 50, 0)
			root.CFrame = rescueCF + Vector3.new(0, 3, 0)
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
		end
	end)
end

local RepRoot = {}
do
	local refHolder = Instance.new("Part")
	local nilRef = nil
	local function mintRef(inst)
		local ok, handle = pcall(function()
			refHolder:SetAttribute("r", inst)
			return refHolder:GetAttribute("r")
		end)
		if ok and typeof(handle) == "InstanceHandle" then return handle end
		return nil
	end
	function RepRoot.Set(root, target)
		if not root or typeof(sethiddenproperty) ~= "function" then return false end
		if nilRef == nil then
			nilRef = false
			if typeof(gethiddenproperty) == "function" then
				local ok, val = pcall(gethiddenproperty, refHolder, "PhysicsRepRootRef")
				if ok and typeof(val) == "InstanceHandle" then nilRef = val end
			end
		end
		if nilRef then
			local ref = target and mintRef(target) or nilRef
			if ref and pcall(sethiddenproperty, root, "PhysicsRepRootRef", ref) then return true end
		end
		return pcall(sethiddenproperty, root, "PhysicsRepRootPart", target or root)
	end
end

local BPD = { Enabled = false, ConnHeartbeat = nil, ConnPreSim = nil }
function BPD.Attach(targetPlayer)
	BPD.Detach()
	if not targetPlayer or not targetPlayer.Character then return end
	local char = LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local targetRoot = targetPlayer.Character:FindFirstChild("HumanoidRootPart")
	if not root or not targetRoot then return end
	BPD.Enabled = true
	RepRoot.Set(root, targetRoot)
	BPD.ConnHeartbeat = RunService.Heartbeat:Connect(function()
		if not BPD.Enabled then return end
		local c = LocalPlayer.Character
		local r = c and c:FindFirstChild("HumanoidRootPart")
		local curT = GetCurrentTarget()
		local tc = curT and curT.Character
		local tr = tc and tc:FindFirstChild("HumanoidRootPart")
		if r then RepRoot.Set(r, tr) end
	end)
	BPD.ConnPreSim = RunService.PreSimulation:Connect(function()
		if not BPD.Enabled then return end
		local c = LocalPlayer.Character
		local r = c and c:FindFirstChild("HumanoidRootPart")
		if r and State.Mode ~= "Fling" and State.Mode ~= "FlingV2" then
			r.AssemblyLinearVelocity = Vector3.zero
			r.AssemblyAngularVelocity = Vector3.zero
		end
	end)
end

function BPD.Detach()
	BPD.Enabled = false
	if BPD.ConnHeartbeat then BPD.ConnHeartbeat:Disconnect(); BPD.ConnHeartbeat = nil end
	if BPD.ConnPreSim then BPD.ConnPreSim:Disconnect(); BPD.ConnPreSim = nil end
	local c = LocalPlayer.Character
	local r = c and c:FindFirstChild("HumanoidRootPart")
	if r then
		RepRoot.Set(r, nil)
		r.AssemblyLinearVelocity = Vector3.zero
		r.AssemblyAngularVelocity = Vector3.zero
	end
end

local V2Weld = {
	Connection = nil,
	Active = false,
	TargetPart = nil,
	OffsetCF = CFrame.new(),
	OldSubject = nil,
	Velocity = Vector3.zero,
	SavedProps = nil,
}

local function V2SetHiddenRefs(root, targetPart)
	if typeof(sethiddenproperty) ~= "function" then return end
	local ok = false
	pcall(function()
		if InstanceHandle and typeof(InstanceHandle.new) == "function" then
			sethiddenproperty(root, "PhysicsRepRootRef", InstanceHandle.new(targetPart))
			ok = true
		end
	end)
	if not ok then
		pcall(sethiddenproperty, root, "PhysicsRepRootPart", targetPart)
	end
end

function V2Weld.Destroy()
	if V2Weld.Connection then V2Weld.Connection:Disconnect(); V2Weld.Connection = nil end
	if V2Weld.OldSubject and workspace.CurrentCamera then
		pcall(function() workspace.CurrentCamera.CameraSubject = V2Weld.OldSubject end)
	end
	V2Weld.OldSubject = nil
	V2Weld.Active = false
	V2Weld.TargetPart = nil
	V2Weld.Velocity = Vector3.zero

	local char = LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root then
		if typeof(sethiddenproperty) == "function" then
			pcall(sethiddenproperty, root, "PhysicsRepRootPart", nil)
			pcall(function()
				if InstanceHandle and typeof(InstanceHandle.new) == "function" then
					sethiddenproperty(root, "PhysicsRepRootRef", InstanceHandle.new(nil))
				end
			end)
		end
		root.Velocity = Vector3.zero
		root.RotVelocity = Vector3.zero
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end
	if V2Weld.SavedProps then
		for part, props in pairs(V2Weld.SavedProps) do
			if part and part.Parent then
				part.CanCollide = props.CanCollide
				part.Massless = props.Massless
			end
		end
		V2Weld.SavedProps = nil
	end
	RestoreOwnCamera()
end

function V2Weld.Update(targetPart, offsetCF)
	if not targetPart or not targetPart.Parent then V2Weld.Destroy(); return end
	V2Weld.TargetPart = targetPart
	V2Weld.OffsetCF = offsetCF
	if V2Weld.Active and V2Weld.Connection then return end

	local char = LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return end

	if not V2Weld.SavedProps then
		V2Weld.SavedProps = {}
		for _, part in ipairs(char:GetDescendants()) do
			if part:IsA("BasePart") then
				V2Weld.SavedProps[part] = { CanCollide = part.CanCollide, Massless = part.Massless }
				part.CanCollide = false
				part.Massless = true
			end
		end
	end
	if workspace.CurrentCamera and not V2Weld.OldSubject then
		V2Weld.OldSubject = workspace.CurrentCamera.CameraSubject
		if State.Mode ~= "FlingV2" then
			local ownHum = char:FindFirstChildOfClass("Humanoid")
			if ownHum then workspace.CurrentCamera.CameraSubject = ownHum end
		end
	end

	V2Weld.Active = true
	V2Weld.Connection = RunService.Heartbeat:Connect(function()
		local c = LocalPlayer.Character
		local r = c and c:FindFirstChild("HumanoidRootPart")
		local tp = V2Weld.TargetPart
		if not r or not tp or not tp.Parent then V2Weld.Destroy(); return end
		r.CFrame = tp.CFrame * V2Weld.OffsetCF
		r.AssemblyLinearVelocity = V2Weld.Velocity
		r.AssemblyAngularVelocity = Vector3.zero
		V2SetHiddenRefs(r, tp)
	end)
end

local AnimBlockConn = nil
local DisabledAnimateScript = nil
local function EnableAnimations()
	if AnimBlockConn then AnimBlockConn:Disconnect(); AnimBlockConn = nil end
	if DisabledAnimateScript and DisabledAnimateScript.Parent then
		pcall(function() DisabledAnimateScript.Disabled = false end)
	end
	DisabledAnimateScript = nil
end

local function DisableAllAnimations()
	local char = LocalPlayer.Character
	if not char then return end
	local animate = char:FindFirstChild("Animate")
	if animate and animate:IsA("LocalScript") and not animate.Disabled then
		DisabledAnimateScript = animate
		pcall(function() animate.Disabled = true end)
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		local animator = hum:FindFirstChildOfClass("Animator")
		local targetObj = animator or hum
		for _, track in ipairs(targetObj:GetPlayingAnimationTracks()) do
			pcall(function() track:Stop(0) end)
		end
		if not AnimBlockConn then
			AnimBlockConn = targetObj.AnimationPlayed:Connect(function(track)
				if State.Active and State.Mode == "FlingV2" then
					pcall(function() track:Stop(0) end)
				end
			end)
		end
	end
end

RunService.RenderStepped:Connect(function()
	local curTarget = GetCurrentTarget()
	if not State.Active or not curTarget or not curTarget.Character or State.Mode == "Fling" then return end
	local myChar = LocalPlayer.Character
	local root = myChar and myChar:FindFirstChild("HumanoidRootPart")
	local hum = myChar and myChar:FindFirstChildOfClass("Humanoid")
	local tRoot = curTarget.Character:FindFirstChild("HumanoidRootPart")
	local tHum = curTarget.Character:FindFirstChildOfClass("Humanoid")
	if hum and hum.AutoRotate then hum.AutoRotate = false end
	if workspace.CurrentCamera then
		if State.Mode == "FlingV2" then
			local subject = tHum or tRoot
			if subject and workspace.CurrentCamera.CameraSubject ~= subject then
				workspace.CurrentCamera.CameraSubject = subject
			end
		else
			RestoreOwnCamera()
		end
	end
	if root and tRoot then
		if State.Mode == "Top" then
			local activeTopDist = (State.TpGrab or State.BugGrab) and State.TpGrabTopDistance or State.TopDistance
			if math.abs(activeTopDist) > 0.05 and (root.Position - tRoot.Position).Magnitude > 0.05 then
				root.CFrame = CFrame.lookAt(root.Position, tRoot.Position)
			else
				root.CFrame = CFrame.new(root.Position) * tRoot.CFrame.Rotation * CFrame.Angles(math.rad(-90), 0, 0)
			end
		elseif State.Mode == "FlingV2" then
			root.CFrame = CFrame.new(root.Position) * tRoot.CFrame.Rotation
		else
			local lookPos = Vector3.new(tRoot.Position.X, root.Position.Y, tRoot.Position.Z)
			if (root.Position - lookPos).Magnitude > 0.05 then
				root.CFrame = CFrame.lookAt(root.Position, lookPos)
			else
				root.CFrame = CFrame.new(root.Position) * tRoot.CFrame.Rotation
			end
		end
	end
end)

local function ApplyPositioning(worldCF, attachPart)
	local char = LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root or not attachPart then return end
	if State.NoDelayV2 then
		local relativeCF = attachPart.CFrame:Inverse() * worldCF
		V2Weld.Update(attachPart, relativeCF)
		return
	end
	root.CFrame = worldCF
	if State.NoDelayV1 then RepRoot.Set(root, attachPart) end
	if State.Mode ~= "FlingV2" then
		root.Velocity = Vector3.zero
		root.RotVelocity = Vector3.zero
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end
end

local ActionConn, NoclipConn, FlingThread, FlingSavedCF = nil, nil, nil, nil
local OrbitAngle, FlingPhase, SwitchTimer = 0, 0, 0

local function CleanFlingOriginal()
	if FlingThread then pcall(task.cancel, FlingThread); FlingThread = nil end
	local char = LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum:SetStateEnabled(Enum.HumanoidStateType.Seated, true)
		hum:ChangeState(Enum.HumanoidStateType.GettingUp)
		if workspace.CurrentCamera then workspace.CurrentCamera.CameraSubject = hum end
	end
	if root then
		local bv = root:FindFirstChild("EpixVel")
		if bv then bv:Destroy() end
		root.Velocity = Vector3.zero
		root.RotVelocity = Vector3.zero
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		if FlingSavedCF then root.CFrame = FlingSavedCF end
	end
	if char then
		for _, p in ipairs(char:GetDescendants()) do
			if p:IsA("BasePart") then p.Velocity = Vector3.zero; p.RotVelocity = Vector3.zero end
		end
	end
	FlingSavedCF = nil
end

local function StopAction()
	if ActionConn then ActionConn:Disconnect(); ActionConn = nil end
	if NoclipConn then NoclipConn:Disconnect(); NoclipConn = nil end
	EnableAnimations()
	CleanFlingOriginal()
	BPD.Detach()
	V2Weld.Destroy()
	RestoreOwnCamera()
	local char = LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if root then
		root.Velocity = Vector3.zero
		root.RotVelocity = Vector3.zero
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end
	if char then
		for _, p in ipairs(char:GetDescendants()) do
			if p:IsA("BasePart") then
				p.Velocity = Vector3.zero
				p.RotVelocity = Vector3.zero
				if p.Name == "HumanoidRootPart" or p.Name == "Torso" or p.Name == "UpperTorso" or p.Name == "LowerTorso" then
					p.CanCollide = true
				end
			end
		end
	end
	if hum then hum.AutoRotate = true end
end

local UpdateTargetStatusText
local function StartAction()
	StopAction()
	local initialTarget = GetCurrentTarget()
	if not initialTarget then return end
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum and State.Mode ~= "Fling" then hum.AutoRotate = false end

	if State.Mode == "Fling" then
		if V2Weld.Active then V2Weld.Destroy() end
		FlingThread = task.spawn(function()
			local c = LocalPlayer.Character
			local h = c and c:FindFirstChildOfClass("Humanoid")
			local root = h and h.RootPart
			if not c or not h or not root then return end
			FlingSavedCF = root.CFrame
			local bv = Instance.new("BodyVelocity")
			bv.Name = "EpixVel"
			bv.Parent = root
			bv.Velocity = Vector3.new(9e8, 9e8, 9e8)
			bv.MaxForce = Vector3.new(1 / 0, 1 / 0, 1 / 0)
			h:SetStateEnabled(Enum.HumanoidStateType.Seated, false)

			local angle = 0
			local function FPos(basePart, posOffset, angOffset)
				local extraOffset = CFrame.new(0, State.FlingHeight, State.FlingDistance)
				local finalCF = CFrame.new(basePart.Position) * extraOffset * posOffset * angOffset
				root.CFrame = finalCF
				c:SetPrimaryPartCFrame(finalCF)
				root.Velocity = Vector3.new(9e7, 9e7 * 10, 9e7)
				root.RotVelocity = Vector3.new(9e8, 9e8, 9e8)
			end

			local lastSwitch = tick()
			while State.Active and State.Mode == "Fling" do
				if #State.Targets > 1 and (tick() - lastSwitch) >= math.max(0.05, State.SwitchInterval) then
					lastSwitch = tick()
					State.TargetIndex = (State.TargetIndex % #State.Targets) + 1
					if UpdateTargetStatusText then UpdateTargetStatusText() end
				end
				local tPlayer = GetCurrentTarget()
				local tChar = tPlayer and tPlayer.Character
				local tHum = tChar and tChar:FindFirstChildOfClass("Humanoid")
				local tRoot = tHum and tHum.RootPart
				local tHead = tChar and tChar:FindFirstChild("Head")
				local basePart = tRoot or tHead
				if not tPlayer then break end
				if not tChar or not tHum or tHum.Health <= 0 or not basePart then
					if #State.Targets > 1 then
						State.TargetIndex = (State.TargetIndex % #State.Targets) + 1
						if UpdateTargetStatusText then UpdateTargetStatusText() end
					end
					task.wait(0.05)
				else
					if workspace.CurrentCamera then workspace.CurrentCamera.CameraSubject = tHead or basePart end
					local timeStart = tick()
					local maxDuration = (#State.Targets > 1) and math.max(0.05, State.SwitchInterval) or 2
					repeat
						if not State.Active or State.Mode ~= "Fling" then break end
						angle = angle + State.FlingSpeed
						if basePart.Velocity.Magnitude < 50 then
							FPos(basePart, CFrame.new(0, 1.5, 0) + tHum.MoveDirection * basePart.Velocity.Magnitude / 1.25, CFrame.Angles(math.rad(angle), 0, 0)); task.wait()
							FPos(basePart, CFrame.new(0, -1.5, 0) + tHum.MoveDirection * basePart.Velocity.Magnitude / 1.25, CFrame.Angles(math.rad(angle), 0, 0)); task.wait()
							FPos(basePart, CFrame.new(2.25, 1.5, -2.25) + tHum.MoveDirection * basePart.Velocity.Magnitude / 1.25, CFrame.Angles(math.rad(angle), 0, 0)); task.wait()
							FPos(basePart, CFrame.new(-2.25, -1.5, 2.25) + tHum.MoveDirection * basePart.Velocity.Magnitude / 1.25, CFrame.Angles(math.rad(angle), 0, 0)); task.wait()
							FPos(basePart, CFrame.new(0, 1.5, 0) + tHum.MoveDirection, CFrame.Angles(math.rad(angle), 0, 0)); task.wait()
							FPos(basePart, CFrame.new(0, -1.5, 0) + tHum.MoveDirection, CFrame.Angles(math.rad(angle), 0, 0)); task.wait()
						else
							FPos(basePart, CFrame.new(0, 1.5, tHum.WalkSpeed), CFrame.Angles(math.rad(90), 0, 0)); task.wait()
							FPos(basePart, CFrame.new(0, -1.5, -tHum.WalkSpeed), CFrame.Angles(0, 0, 0)); task.wait()
							FPos(basePart, CFrame.new(0, 1.5, tHum.WalkSpeed), CFrame.Angles(math.rad(90), 0, 0)); task.wait()
							FPos(basePart, CFrame.new(0, 1.5, tRoot.Velocity.Magnitude / 1.25), CFrame.Angles(math.rad(90), 0, 0)); task.wait()
							FPos(basePart, CFrame.new(0, -1.5, -tRoot.Velocity.Magnitude / 1.25), CFrame.Angles(0, 0, 0)); task.wait()
							FPos(basePart, CFrame.new(0, 1.5, tRoot.Velocity.Magnitude / 1.25), CFrame.Angles(math.rad(90), 0, 0)); task.wait()
							FPos(basePart, CFrame.new(0, -1.5, 0), CFrame.Angles(math.rad(90), 0, 0)); task.wait()
							FPos(basePart, CFrame.new(0, -1.5, 0), CFrame.Angles(0, 0, 0)); task.wait()
							FPos(basePart, CFrame.new(0, -1.5, 0), CFrame.Angles(math.rad(-90), 0, 0)); task.wait()
							FPos(basePart, CFrame.new(0, -1.5, 0), CFrame.Angles(0, 0, 0)); task.wait()
						end
					until basePart.Velocity.Magnitude > 500 or not State.Active or State.Mode ~= "Fling" or tick() > timeStart + maxDuration
				end
				task.wait()
			end
		end)
		return
	end

	if State.Mode == "FlingV2" then
		DisableAllAnimations()
		local tChar = initialTarget.Character
		local tHum = tChar and tChar:FindFirstChildOfClass("Humanoid")
		local tRoot = tChar and tChar:FindFirstChild("HumanoidRootPart")
		if workspace.CurrentCamera and (tHum or tRoot) then
			workspace.CurrentCamera.CameraSubject = tHum or tRoot
		end
		NoclipConn = RunService.Stepped:Connect(function()
			local c = LocalPlayer.Character
			if not c then return end
			for _, part in ipairs(c:GetDescendants()) do
				if part:IsA("BasePart") and part.CanCollide then part.CanCollide = false end
			end
		end)
	else
		RestoreOwnCamera()
	end

	if State.NoDelayV1 and not State.NoDelayV2 then BPD.Attach(initialTarget) end
	OrbitAngle, FlingPhase, SwitchTimer = 0, 0, 0

	ActionConn = RunService.Heartbeat:Connect(function(dt)
		if not State.Active then StopAction(); return end
		if #State.Targets > 1 then
			SwitchTimer = SwitchTimer + dt
			if SwitchTimer >= math.max(0.05, State.SwitchInterval) then
				SwitchTimer = 0
				State.TargetIndex = (State.TargetIndex % #State.Targets) + 1
				if UpdateTargetStatusText then UpdateTargetStatusText() end
			end
		end
		local curTarget = GetCurrentTarget()
		if not curTarget then StopAction(); return end
		local myChar = LocalPlayer.Character
		local root = myChar and myChar:FindFirstChild("HumanoidRootPart")
		local targetChar = curTarget.Character
		if not root or not targetChar then return end
		local targetRoot = targetChar:FindFirstChild("HumanoidRootPart")
		local targetHum = targetChar:FindFirstChildOfClass("Humanoid")
		if not targetRoot or not targetHum or targetHum.Health <= 0 then return end

		if State.Mode == "Behind" then
			V2Weld.Velocity = Vector3.zero
			if (State.TpGrab or State.BugGrab) and (State.TpGrabPhase == "Approach" or State.TpGrabPhase == "ReturnApproach") then
				local approachHeight = State.BugGrab and State.BugBehindApproachHeight or -10
				local approachPos = targetRoot.Position + Vector3.new(0, approachHeight, 0)
				ApplyPositioning(CFrame.new(approachPos) * targetRoot.CFrame.Rotation, targetRoot)
			else
				local activeBehindDist = (State.TpGrab or State.BugGrab) and State.TpGrabBehindDistance or State.BehindDistance
				local activeBehindHeight = (State.TpGrab or State.BugGrab) and State.TpGrabBehindHeight or State.BehindHeight
				local lookVec = targetRoot.CFrame.LookVector
				local behindPos = targetRoot.Position - (lookVec * activeBehindDist)
				behindPos = Vector3.new(behindPos.X, targetRoot.Position.Y + activeBehindHeight, behindPos.Z)
				local flatTarget = Vector3.new(targetRoot.Position.X, behindPos.Y, targetRoot.Position.Z)
				local worldCF = (behindPos - flatTarget).Magnitude > 0.001
					and CFrame.lookAt(behindPos, flatTarget)
					or (CFrame.new(behindPos) * targetRoot.CFrame.Rotation)
				ApplyPositioning(worldCF, targetRoot)
			end
		elseif State.Mode == "Top" then
			V2Weld.Velocity = Vector3.zero
			if (State.TpGrab or State.BugGrab) and (State.TpGrabPhase == "Approach" or State.TpGrabPhase == "ReturnApproach") then
				local approachHeight = State.BugGrab and State.BugTopApproachHeight or 16
				local approachPos = targetRoot.Position + Vector3.new(0, approachHeight, 0)
				ApplyPositioning(CFrame.new(approachPos) * targetRoot.CFrame.Rotation * CFrame.Angles(math.rad(-90), 0, 0), targetRoot)
			elseif (State.TpGrab or State.BugGrab) and State.TpGrabPhase == "Grab" then
				local grabPos = targetRoot.Position + Vector3.new(0, State.TpGrabTopHeight, 0)
				ApplyPositioning(CFrame.new(grabPos) * targetRoot.CFrame.Rotation * CFrame.Angles(math.rad(-90), 0, 0), targetRoot)
			else
				local activeTopSpeed = (State.TpGrab or State.BugGrab) and State.TpGrabTopSpeed or State.TopSpeed
				local activeTopDist = (State.TpGrab or State.BugGrab) and State.TpGrabTopDistance or State.TopDistance
				local activeTopHeight = (State.TpGrab or State.BugGrab) and State.TpGrabTopHeight or State.TopHeight
				OrbitAngle = OrbitAngle + (dt * activeTopSpeed * 0.05)
				local targetPos = targetRoot.Position + Vector3.new(math.cos(OrbitAngle) * activeTopDist, activeTopHeight, math.sin(OrbitAngle) * activeTopDist)
				local worldCF = (math.abs(activeTopDist) > 0.05)
					and CFrame.lookAt(targetPos, targetRoot.Position)
					or (CFrame.new(targetPos) * targetRoot.CFrame.Rotation * CFrame.Angles(math.rad(-90), 0, 0))
				ApplyPositioning(worldCF, targetRoot)
			end
		elseif State.Mode == "FlingV2" then
			DisableAllAnimations()
			FlingPhase = FlingPhase + (dt * State.FlingV2Speed)
			local swing = (State.FlingV2Speed > 0) and (math.sin(FlingPhase) * 1.8) or 0
			local behindPosition = targetRoot.Position - (targetRoot.CFrame.LookVector * (State.FlingV2Distance + swing))
			behindPosition = Vector3.new(behindPosition.X, targetRoot.Position.Y + State.FlingV2Height, behindPosition.Z)
			local boost = Vector3.new(9e9, 9e9, 9e9)
			V2Weld.Velocity = boost
			ApplyPositioning(CFrame.new(behindPosition) * targetRoot.CFrame.Rotation, targetRoot)
			root.Velocity = boost
			root.AssemblyLinearVelocity = boost
			root.RotVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
		end
	end)
end

--// Sub-páginas de Bot
local BotCurrentPage = "Main"

local BotMainPage = Instance.new("Frame")
BotMainPage.Size = UDim2.new(1, 0, 1, 0)
BotMainPage.BackgroundTransparency = 1
BotMainPage.Visible = true
BotMainPage.Parent = botPage

local BotPlayersPage = Instance.new("Frame")
BotPlayersPage.Size = UDim2.new(1, 0, 1, 0)
BotPlayersPage.BackgroundTransparency = 1
BotPlayersPage.Visible = false
BotPlayersPage.Parent = botPage

local BotTimingPage = Instance.new("Frame")
BotTimingPage.Size = UDim2.new(1, 0, 1, 0)
BotTimingPage.BackgroundTransparency = 1
BotTimingPage.Visible = false
BotTimingPage.Parent = botPage

local BotSettingsPage = Instance.new("Frame")
BotSettingsPage.Size = UDim2.new(1, 0, 1, 0)
BotSettingsPage.BackgroundTransparency = 1
BotSettingsPage.Visible = false
BotSettingsPage.Parent = botPage

local RefreshBotPlayers, RefreshBotTiming, RefreshBotSettings
local function ShowBotPage(pageName)
	BotCurrentPage = pageName
	BotMainPage.Visible = (pageName == "Main")
	BotPlayersPage.Visible = (pageName == "Players")
	BotTimingPage.Visible = (pageName == "Timing")
	BotSettingsPage.Visible = (pageName == "Settings")
	if pageName == "Players" and RefreshBotPlayers then RefreshBotPlayers()
	elseif pageName == "Timing" and RefreshBotTiming then RefreshBotTiming()
	elseif pageName == "Settings" and RefreshBotSettings then RefreshBotSettings() end
end

-- Header Bot Main
local BotHeader = Instance.new("Frame")
BotHeader.Parent = BotMainPage
BotHeader.BackgroundTransparency = 1
BotHeader.BorderSizePixel = 0
BotHeader.Size = UDim2.new(1, 0, 0, 32)

local BotHeaderLine = Instance.new("Frame")
BotHeaderLine.Parent = BotMainPage
BotHeaderLine.BackgroundColor3 = C.Border
BotHeaderLine.BorderSizePixel = 0
BotHeaderLine.Position = UDim2.new(0, 0, 0, 32)
BotHeaderLine.Size = UDim2.new(1, 0, 0, 1)

local BotTitle = Instance.new("TextLabel")
BotTitle.Parent = BotHeader
BotTitle.BackgroundTransparency = 1
BotTitle.Size = UDim2.new(1, -12, 1, 0)
BotTitle.Position = UDim2.new(0, 10, 0, 0)
BotTitle.Font = Enum.Font.GothamBold
BotTitle.Text = "MeSoPro Bot"
BotTitle.TextColor3 = C.Accent
BotTitle.TextSize = 13
BotTitle.TextXAlignment = Enum.TextXAlignment.Left

local BotTargetBox = Instance.new("TextBox")
BotTargetBox.Size = UDim2.new(0.9, 0, 0, 26)
BotTargetBox.Position = UDim2.new(0.05, 0, 0, 40)
BotTargetBox.BackgroundColor3 = C.InputBg
BotTargetBox.BorderColor3 = C.Border
BotTargetBox.BorderSizePixel = 1
BotTargetBox.PlaceholderText = "Add Target name..."
BotTargetBox.PlaceholderColor3 = C.SubText
BotTargetBox.Text = ""
BotTargetBox.TextColor3 = C.Text
BotTargetBox.Font = Enum.Font.Gotham
BotTargetBox.TextSize = 11
BotTargetBox.ClearTextOnFocus = false
BotTargetBox.Parent = BotMainPage

local BotTargetStatus = Instance.new("TextLabel")
BotTargetStatus.Size = UDim2.new(0.9, -82, 0, 22)
BotTargetStatus.Position = UDim2.new(0.05, 0, 0, 72)
BotTargetStatus.BackgroundTransparency = 1
BotTargetStatus.Text = "Target: None"
BotTargetStatus.TextColor3 = C.SubText
BotTargetStatus.Font = Enum.Font.Gotham
BotTargetStatus.TextSize = 10
BotTargetStatus.TextXAlignment = Enum.TextXAlignment.Left
BotTargetStatus.TextTruncate = Enum.TextTruncate.AtEnd
BotTargetStatus.Parent = BotMainPage

local function MakeBotIconBtn(txt, xOffset)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0, 24, 0, 22)
	b.Position = UDim2.new(0.95, xOffset, 0, 72)
	b.BackgroundColor3 = C.BtnBg
	b.BorderColor3 = C.Border
	b.BorderSizePixel = 1
	b.Text = txt
	b.TextColor3 = C.Accent
	b.Font = Enum.Font.GothamBold
	b.TextSize = 11
	b.AutoButtonColor = false
	b.Parent = BotMainPage
	return b
end

local BtnBotTiming = MakeBotIconBtn("T", -76)
local BtnBotPlayers = MakeBotIconBtn("P", -50)
local BtnBotSettings = MakeBotIconBtn("S", -24)

BtnBotTiming.MouseButton1Click:Connect(function() ShowBotPage("Timing") end)
BtnBotPlayers.MouseButton1Click:Connect(function() ShowBotPage("Players") end)
BtnBotSettings.MouseButton1Click:Connect(function() ShowBotPage("Settings") end)

UpdateTargetStatusText = function()
	local cur = GetCurrentTarget()
	if #State.Targets == 0 then
		BotTargetStatus.Text = "Target: None"
		BotTargetStatus.TextColor3 = C.SubText
	elseif not cur then
		BotTargetStatus.Text = "Saved (" .. #State.Targets .. "): Offline"
		BotTargetStatus.TextColor3 = C.SubText
	elseif #State.Targets == 1 then
		BotTargetStatus.Text = "Target: " .. cur.Name
		BotTargetStatus.TextColor3 = C.Accent
	else
		BotTargetStatus.Text = "Target (" .. #State.Targets .. "): " .. cur.Name
		BotTargetStatus.TextColor3 = C.Accent
	end
end


local function CreateBotMainBtn(text, xScale, widthScale, yPos, fontSize)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(widthScale, 0, 0, 30)
	btn.Position = UDim2.new(xScale, 0, 0, yPos)
	btn.BackgroundColor3 = C.BtnBg
	btn.BorderColor3 = C.Border
	btn.BorderSizePixel = 1
	btn.Text = text
	btn.TextColor3 = C.SubText
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = fontSize or 11
	btn.AutoButtonColor = false
	btn.Parent = BotMainPage
	return btn
end

local BtnBotToggle  = CreateBotMainBtn("OFF  (V)", 0.05,  0.90,  100, 12)
local BtnBotBehind  = CreateBotMainBtn("Behind",   0.05,  0.21,  136, 10)
local BtnBotTop     = CreateBotMainBtn("Top",      0.28,  0.21,  136, 10)
local BtnBotFling   = CreateBotMainBtn("Fling",    0.51,  0.21,  136, 10)
local BtnBotFlingV2 = CreateBotMainBtn("FlingV2",  0.74,  0.21,  136, 9)
local BtnBotV1      = CreateBotMainBtn("V1",       0.05,  0.435, 172, 11)
local BtnBotV2      = CreateBotMainBtn("V2",       0.515, 0.435, 172, 11)
local BtnBotTpGrab  = CreateBotMainBtn("TP Grab",  0.05,  0.435, 208, 11)
local BtnBotBug     = CreateBotMainBtn("Bug",      0.515, 0.435, 208, 11)

local function SetBotBtnStyle(btn, active)
	btn.BackgroundColor3 = active and C.AccentDim or C.BtnBg
	btn.TextColor3 = active and C.Accent or C.SubText
	btn.BorderColor3 = active and C.Accent or C.Border
end

local function RefreshBotButtons()
	local isOn = (State.Active or State.TpGrabRunning)
	BtnBotToggle.Text = isOn and "ON  (V)" or "OFF  (V)"
	SetBotBtnStyle(BtnBotToggle, isOn)
	SetBotBtnStyle(BtnBotBehind, State.Mode == "Behind")
	SetBotBtnStyle(BtnBotTop, State.Mode == "Top")
	SetBotBtnStyle(BtnBotFling, State.Mode == "Fling")
	SetBotBtnStyle(BtnBotFlingV2, State.Mode == "FlingV2")
	SetBotBtnStyle(BtnBotV1, State.NoDelayV1)
	SetBotBtnStyle(BtnBotV2, State.NoDelayV2)
	SetBotBtnStyle(BtnBotTpGrab, State.TpGrab)
	SetBotBtnStyle(BtnBotBug, State.BugGrab)

	-- Agrega esto para sincronizar la barra flotante:
	if _G.CompactHubQuickBtns then
		if _G.CompactHubQuickBtns.QB_Bot then
			_G.CompactHubQuickBtns.QB_Bot.set(isOn)
		end
		if _G.CompactHubQuickBtns.QB_Grab then
			_G.CompactHubQuickBtns.QB_Grab.set(State.TpGrab == true)
		end
	end
end
RefreshBotButtons()


local function TriggerTpGrab(isBugMode)
	if State.TpGrabRunning then return end
	local target = GetCurrentTarget()
	if not target then
		BotTargetStatus.Text = "Target: Add one first!"
		BotTargetStatus.TextColor3 = C.Danger
		BotNotify("Add a target first!")
		return
	end
	if IsVictim(target) then BotNotify(target.Name .. " is already grabbed!"); return end
	if IsVictim(LocalPlayer) then BotNotify("You are currently grabbed!"); return end
	if State.Mode ~= "Behind" and State.Mode ~= "Top" then State.Mode = "Behind" end
	local char = LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return end

	State.TpGrabRunning = true
	State.Active = true
	State.TpGrabPhase = "Approach"
	StartAction()
	RefreshBotButtons()

	local savedCF = root.CFrame
	local remote = GetGrabRemote()
	local startDelay = math.max(0, State.TpGrabStartDelay)
	local grabDuration = math.max(0.01, State.TpGrabDuration)
	local maxDuration = (State.Mode == "Top") and math.max(0.05, State.TpGrabReturnTop) or math.max(0.05, State.TpGrabReturnBehind)
	if isBugMode then maxDuration = maxDuration + 0.25 end
	local finished = false

	local function FinishTpGrab()
		if finished then return end
		finished = true
		State.TpGrabPhase = nil
		State.Active = false
		State.TpGrabRunning = false
		StopAction()
		RefreshBotButtons()
		local c = LocalPlayer.Character
		local r = c and c:FindFirstChild("HumanoidRootPart")
		if r then
			r.CFrame = savedCF
			r.Velocity = Vector3.zero
			r.RotVelocity = Vector3.zero
			r.AssemblyLinearVelocity = Vector3.zero
			r.AssemblyAngularVelocity = Vector3.zero
		end
	end

	task.delay(maxDuration, FinishTpGrab)
	task.spawn(function()
		RunService.Heartbeat:Wait()
		if startDelay > 0 then task.wait(startDelay) end
		State.TpGrabPhase = "Grab"
		local startTime = tick()
		local grabbed = false
		while not finished and (tick() - startTime) < grabDuration do
			if IsGrabber(LocalPlayer) and IsVictim(target) then grabbed = true; break end
			if not remote or not remote.Parent then remote = GetGrabRemote() end
			FireGrabRemote(remote)
			RunService.Heartbeat:Wait()
		end
		if not grabbed and not finished then
			if not remote or not remote.Parent then remote = GetGrabRemote() end
			FireGrabRemote(remote)
		end
		if isBugMode and not finished then
			State.TpGrabPhase = "ReturnApproach"
			RunService.Heartbeat:Wait()
			RunService.Heartbeat:Wait()
			task.wait(startDelay > 0 and math.max(0.03, startDelay) or 0.03)
			FinishTpGrab()
			return
		end
		if not finished then
			local waitStart = tick()
			while not finished do
				if IsGrabber(LocalPlayer) and IsVictim(target) then FinishTpGrab(); return end
				if (tick() - waitStart) > grabDuration then FinishTpGrab(); return end
				RunService.Heartbeat:Wait()
			end
		end
	end)
end

--// Bot Players Sub-page
local BotPlayersBack = Instance.new("TextButton")
BotPlayersBack.Size = UDim2.new(0, 62, 0, 22)
BotPlayersBack.Position = UDim2.new(0.05, 0, 0, 8)
BotPlayersBack.BackgroundColor3 = C.BtnBg
BotPlayersBack.BorderColor3 = C.Border
BotPlayersBack.BorderSizePixel = 1
BotPlayersBack.Text = "< Back"
BotPlayersBack.TextColor3 = C.Accent
BotPlayersBack.Font = Enum.Font.GothamBold
BotPlayersBack.TextSize = 11
BotPlayersBack.Parent = BotPlayersPage
BotPlayersBack.MouseButton1Click:Connect(function() ShowBotPage("Main") end)

local BotPlayersHeaderLbl = Instance.new("TextLabel")
BotPlayersHeaderLbl.Size = UDim2.new(0.9, -68, 0, 22)
BotPlayersHeaderLbl.Position = UDim2.new(0.05, 68, 0, 8)
BotPlayersHeaderLbl.BackgroundTransparency = 1
BotPlayersHeaderLbl.Text = "Targets (0)"
BotPlayersHeaderLbl.TextColor3 = C.Accent
BotPlayersHeaderLbl.Font = Enum.Font.GothamBold
BotPlayersHeaderLbl.TextSize = 11
BotPlayersHeaderLbl.TextXAlignment = Enum.TextXAlignment.Right
BotPlayersHeaderLbl.Parent = BotPlayersPage

local BotIntervalLbl = Instance.new("TextLabel")
BotIntervalLbl.Size = UDim2.new(0.55, 0, 0, 22)
BotIntervalLbl.Position = UDim2.new(0.05, 0, 0, 36)
BotIntervalLbl.BackgroundTransparency = 1
BotIntervalLbl.Text = "Interval (s):"
BotIntervalLbl.TextColor3 = C.Text
BotIntervalLbl.Font = Enum.Font.Gotham
BotIntervalLbl.TextSize = 11
BotIntervalLbl.TextXAlignment = Enum.TextXAlignment.Left
BotIntervalLbl.Parent = BotPlayersPage

local BotIntervalBox = Instance.new("TextBox")
BotIntervalBox.Size = UDim2.new(0.35, 0, 0, 22)
BotIntervalBox.Position = UDim2.new(0.60, 0, 0, 36)
BotIntervalBox.BackgroundColor3 = C.InputBg
BotIntervalBox.BorderColor3 = C.Border
BotIntervalBox.BorderSizePixel = 1
BotIntervalBox.Text = tostring(State.SwitchInterval)
BotIntervalBox.TextColor3 = C.Accent
BotIntervalBox.Font = Enum.Font.GothamBold
BotIntervalBox.TextSize = 11
BotIntervalBox.ClearTextOnFocus = false
BotIntervalBox.Parent = BotPlayersPage
BotIntervalBox.FocusLost:Connect(function()
	local val = tonumber(BotIntervalBox.Text:gsub(",", "."))
	if val and val >= 0.05 then State.SwitchInterval = val end
	BotIntervalBox.Text = tostring(State.SwitchInterval)
end)

local BotPlayersScroll = Instance.new("ScrollingFrame")
BotPlayersScroll.Size = UDim2.new(0.9, 0, 0, 184)
BotPlayersScroll.Position = UDim2.new(0.05, 0, 0, 64)
BotPlayersScroll.BackgroundColor3 = C.ControlBg
BotPlayersScroll.BorderColor3 = C.Border
BotPlayersScroll.BorderSizePixel = 1
BotPlayersScroll.ScrollBarThickness = 3
BotPlayersScroll.ScrollBarImageColor3 = C.Accent
BotPlayersScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
BotPlayersScroll.Parent = BotPlayersPage

local BotPlayersLayout = Instance.new("UIListLayout")
BotPlayersLayout.Padding = UDim.new(0, 4)
BotPlayersLayout.SortOrder = Enum.SortOrder.LayoutOrder
BotPlayersLayout.Parent = BotPlayersScroll

RefreshBotPlayers = function()
	GetCurrentTarget()
	BotIntervalBox.Text = tostring(State.SwitchInterval)
	BotPlayersHeaderLbl.Text = "Targets (" .. #State.Targets .. ")"
	for _, child in ipairs(BotPlayersScroll:GetChildren()) do
		if child ~= BotPlayersLayout then child:Destroy() end
	end
	if #State.Targets == 0 then
		local empty = Instance.new("TextLabel")
		empty.Size = UDim2.new(1, 0, 0, 30)
		empty.BackgroundTransparency = 1
		empty.Text = "No targets added"
		empty.TextColor3 = C.SubText
		empty.Font = Enum.Font.Gotham
		empty.TextSize = 11
		empty.Parent = BotPlayersScroll
		BotPlayersScroll.CanvasSize = UDim2.new(0, 0, 0, 30)
		return
	end
	for i, entry in ipairs(State.Targets) do
		local isOnline = (entry and entry.UserId and Players:GetPlayerByUserId(entry.UserId) ~= nil)

		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -4, 0, 28)
		row.BackgroundColor3 = C.BtnBg
		row.BorderColor3 = C.Border
		row.BorderSizePixel = 1
		row.LayoutOrder = i
		row.Parent = BotPlayersScroll

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Size = UDim2.new(1, -34, 1, 0)
		nameLbl.Position = UDim2.new(0, 8, 0, 0)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Text = isOnline and entry.Name or (tostring(entry.Name) .. " (Offline)")
		nameLbl.TextColor3 = isOnline and C.Text or C.SubText
		nameLbl.Font = Enum.Font.GothamBold
		nameLbl.TextSize = 11
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		nameLbl.Parent = row

		local rem = Instance.new("TextButton")
		rem.Size = UDim2.new(0, 22, 0, 20)
		rem.Position = UDim2.new(1, -26, 0.5, -10)
		rem.BackgroundColor3 = C.DangerDim
		rem.BorderSizePixel = 0
		rem.Text = "X"
		rem.TextColor3 = C.Danger
		rem.Font = Enum.Font.GothamBold
		rem.TextSize = 11
		rem.Parent = row
		rem.MouseButton1Click:Connect(function()
			for idx, item in ipairs(State.Targets) do
				if item.UserId == entry.UserId then
					table.remove(State.Targets, idx)
					break
				end
			end
			UpdateTargetStatusText()
			RefreshBotPlayers()
			if not GetCurrentTarget() and State.Active then
				State.Active = false
				StopAction()
				RefreshBotButtons()
			end
		end)
	end
	BotPlayersScroll.CanvasSize = UDim2.new(0, 0, 0, #State.Targets * 32)
end



--// Bot Timings Sub-page
local BotTimingBack = Instance.new("TextButton")
BotTimingBack.Size = UDim2.new(0, 62, 0, 22)
BotTimingBack.Position = UDim2.new(0.05, 0, 0, 8)
BotTimingBack.BackgroundColor3 = C.BtnBg
BotTimingBack.BorderColor3 = C.Border
BotTimingBack.BorderSizePixel = 1
BotTimingBack.Text = "< Back"
BotTimingBack.TextColor3 = C.Accent
BotTimingBack.Font = Enum.Font.GothamBold
BotTimingBack.TextSize = 11
BotTimingBack.Parent = BotTimingPage
BotTimingBack.MouseButton1Click:Connect(function() ShowBotPage("Main") end)

local BotTimingTitle = Instance.new("TextLabel")
BotTimingTitle.Size = UDim2.new(0.9, -68, 0, 22)
BotTimingTitle.Position = UDim2.new(0.05, 68, 0, 8)
BotTimingTitle.BackgroundTransparency = 1
BotTimingTitle.Text = "Config: Timings"
BotTimingTitle.TextColor3 = C.Accent
BotTimingTitle.Font = Enum.Font.GothamBold
BotTimingTitle.TextSize = 11
BotTimingTitle.TextXAlignment = Enum.TextXAlignment.Right
BotTimingTitle.Parent = BotTimingPage

local BotTimingFields = Instance.new("Frame")
BotTimingFields.Size = UDim2.new(0.9, 0, 0, 170)
BotTimingFields.Position = UDim2.new(0.05, 0, 0, 38)
BotTimingFields.BackgroundTransparency = 1
BotTimingFields.Parent = BotTimingPage

local function CreateBotTimingRow(labelText, yOffset, stateKey, minAllowed)
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 32)
	row.Position = UDim2.new(0, 0, 0, yOffset)
	row.BackgroundColor3 = C.ControlBg
	row.BorderColor3 = C.Border
	row.BorderSizePixel = 1
	row.Parent = BotTimingFields

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(0.62, 0, 1, 0)
	lbl.Position = UDim2.new(0, 8, 0, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = labelText
	lbl.TextColor3 = C.Text
	lbl.Font = Enum.Font.Gotham
	lbl.TextSize = 11
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = row

	local box = Instance.new("TextBox")
	box.Size = UDim2.new(0.32, 0, 0, 20)
	box.Position = UDim2.new(0.64, 0, 0.5, -10)
	box.BackgroundColor3 = C.InputBg
	box.BorderColor3 = C.Border
	box.BorderSizePixel = 1
	box.Text = tostring(State[stateKey])
	box.TextColor3 = C.Accent
	box.Font = Enum.Font.GothamBold
	box.TextSize = 11
	box.ClearTextOnFocus = false
	box.Parent = row
	box.FocusLost:Connect(function()
		local num = tonumber(box.Text:gsub(",", "."))
		if num ~= nil and num >= minAllowed then
			State[stateKey] = math.floor(num * 1000 + 0.5) / 1000
		end
		box.Text = tostring(State[stateKey])
	end)
end

RefreshBotTiming = function()
	for _, child in ipairs(BotTimingFields:GetChildren()) do child:Destroy() end
	CreateBotTimingRow("Grab Delay (s):", 0, "TpGrabStartDelay", 0)
	CreateBotTimingRow("Grab Active (s):", 38, "TpGrabDuration", 0.01)
	CreateBotTimingRow("Return Behind (s):", 76, "TpGrabReturnBehind", 0.05)
	CreateBotTimingRow("Return Top (s):", 114, "TpGrabReturnTop", 0.05)
end

local BtnSaveTiming = Instance.new("TextButton")
BtnSaveTiming.Size = UDim2.new(0.435, 0, 0, 28)
BtnSaveTiming.Position = UDim2.new(0.05, 0, 0, 218)
BtnSaveTiming.BackgroundColor3 = C.AccentDim
BtnSaveTiming.BorderColor3 = C.Accent
BtnSaveTiming.BorderSizePixel = 1
BtnSaveTiming.Text = "Save"
BtnSaveTiming.TextColor3 = C.Accent
BtnSaveTiming.Font = Enum.Font.GothamBold
BtnSaveTiming.TextSize = 11
BtnSaveTiming.Parent = BotTimingPage
BtnSaveTiming.MouseButton1Click:Connect(function()
	SaveConfig()
	BotNotify("Timings saved")
end)

local BtnResetTiming = Instance.new("TextButton")
BtnResetTiming.Size = UDim2.new(0.435, 0, 0, 28)
BtnResetTiming.Position = UDim2.new(0.515, 0, 0, 218)
BtnResetTiming.BackgroundColor3 = C.DangerDim
BtnResetTiming.BorderColor3 = C.Danger
BtnResetTiming.BorderSizePixel = 1
BtnResetTiming.Text = "Reset"
BtnResetTiming.TextColor3 = C.Danger
BtnResetTiming.Font = Enum.Font.GothamBold
BtnResetTiming.TextSize = 11
BtnResetTiming.Parent = BotTimingPage
BtnResetTiming.MouseButton1Click:Connect(function()
	ResetConfig()
	BotIntervalBox.Text = tostring(State.SwitchInterval)
	RefreshBotButtons()
	if RefreshBotTiming then RefreshBotTiming() end
	if RefreshBotSettings then RefreshBotSettings() end
	if State.Active and not State.TpGrabRunning then StartAction() end
	BotNotify("Configuration reset")
end)

--// Bot Settings Sub-page
local BotSettingsBack = Instance.new("TextButton")
BotSettingsBack.Size = UDim2.new(0, 62, 0, 22)
BotSettingsBack.Position = UDim2.new(0.05, 0, 0, 8)
BotSettingsBack.BackgroundColor3 = C.BtnBg
BotSettingsBack.BorderColor3 = C.Border
BotSettingsBack.BorderSizePixel = 1
BotSettingsBack.Text = "< Back"
BotSettingsBack.TextColor3 = C.Accent
BotSettingsBack.Font = Enum.Font.GothamBold
BotSettingsBack.TextSize = 11
BotSettingsBack.Parent = BotSettingsPage
BotSettingsBack.MouseButton1Click:Connect(function() ShowBotPage("Main") end)

local BotSettingsTitle = Instance.new("TextLabel")
BotSettingsTitle.Size = UDim2.new(0.9, -68, 0, 22)
BotSettingsTitle.Position = UDim2.new(0.05, 68, 0, 8)
BotSettingsTitle.BackgroundTransparency = 1
BotSettingsTitle.Text = "Config: Behind"
BotSettingsTitle.TextColor3 = C.Accent
BotSettingsTitle.Font = Enum.Font.GothamBold
BotSettingsTitle.TextSize = 11
BotSettingsTitle.TextXAlignment = Enum.TextXAlignment.Right
BotSettingsTitle.Parent = BotSettingsPage

local BotSettingsFields = Instance.new("ScrollingFrame")
BotSettingsFields.Size = UDim2.new(0.9, 0, 0, 174)
BotSettingsFields.Position = UDim2.new(0.05, 0, 0, 36)
BotSettingsFields.BackgroundTransparency = 1
BotSettingsFields.BorderSizePixel = 0
BotSettingsFields.ScrollBarThickness = 3
BotSettingsFields.ScrollBarImageColor3 = C.Accent
BotSettingsFields.CanvasSize = UDim2.new(0, 0, 0, 0)
BotSettingsFields.Parent = BotSettingsPage

local ActiveSliderConns = {}
local function ClearBotSliderConns()
	for _, conn in ipairs(ActiveSliderConns) do
		if conn then conn:Disconnect() end
	end
	ActiveSliderConns = {}
end

local function CreateSimpleBotRow(labelText, yOffset, stateKey)
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, -4, 0, 30)
	row.Position = UDim2.new(0, 0, 0, yOffset)
	row.BackgroundColor3 = C.ControlBg
	row.BorderColor3 = C.Border
	row.BorderSizePixel = 1
	row.Parent = BotSettingsFields

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(0.55, 0, 1, 0)
	lbl.Position = UDim2.new(0, 8, 0, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = labelText
	lbl.TextColor3 = C.Text
	lbl.Font = Enum.Font.Gotham
	lbl.TextSize = 11
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = row

	local box = Instance.new("TextBox")
	box.Size = UDim2.new(0.38, 0, 0, 20)
	box.Position = UDim2.new(0.58, 0, 0.5, -10)
	box.BackgroundColor3 = C.InputBg
	box.BorderColor3 = C.Border
	box.BorderSizePixel = 1
	box.Text = tostring(State[stateKey])
	box.TextColor3 = C.Accent
	box.Font = Enum.Font.GothamBold
	box.TextSize = 11
	box.ClearTextOnFocus = false
	box.Parent = row
	box.FocusLost:Connect(function()
		local num = tonumber(box.Text:gsub(",", "."))
		if num ~= nil then State[stateKey] = num end
		box.Text = tostring(State[stateKey])
	end)
end

local function CreateBotSliderRow(labelText, yOffset, stateKey, minVal, maxVal, isCenteredZero, stepVal)
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, -4, 0, 42)
	row.Position = UDim2.new(0, 0, 0, yOffset)
	row.BackgroundColor3 = C.ControlBg
	row.BorderColor3 = C.Border
	row.BorderSizePixel = 1
	row.Parent = BotSettingsFields

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(0.60, 0, 0, 20)
	lbl.Position = UDim2.new(0, 8, 0, 2)
	lbl.BackgroundTransparency = 1
	lbl.Text = labelText
	lbl.TextColor3 = C.Text
	lbl.Font = Enum.Font.Gotham
	lbl.TextSize = 10
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = row

	local box = Instance.new("TextBox")
	box.Size = UDim2.new(0.32, 0, 0, 18)
	box.Position = UDim2.new(0.64, 0, 0, 4)
	box.BackgroundColor3 = C.InputBg
	box.BorderColor3 = C.Border
	box.BorderSizePixel = 1
	box.Text = tostring(State[stateKey])
	box.TextColor3 = C.Accent
	box.Font = Enum.Font.GothamBold
	box.TextSize = 10
	box.ClearTextOnFocus = false
	box.Parent = row

	local sliderArea = Instance.new("TextButton")
	sliderArea.Size = UDim2.new(1, -16, 0, 14)
	sliderArea.Position = UDim2.new(0, 8, 0, 24)
	sliderArea.BackgroundTransparency = 1
	sliderArea.Text = ""
	sliderArea.AutoButtonColor = false
	sliderArea.Parent = row

	local track = Instance.new("Frame")
	track.Size = UDim2.new(1, 0, 0, 4)
	track.Position = UDim2.new(0, 0, 0.5, -2)
	track.BackgroundColor3 = C.Bg
	track.BorderSizePixel = 0
	track.Parent = sliderArea

	local fill = Instance.new("Frame")
	fill.Size = UDim2.new(0, 0, 1, 0)
	fill.Position = UDim2.new(isCenteredZero and 0.5 or 0, 0, 0, 0)
	fill.BackgroundColor3 = C.Accent
	fill.BorderSizePixel = 0
	fill.Parent = track

	local knob = Instance.new("Frame")
	knob.Size = UDim2.new(0, 10, 0, 10)
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Position = UDim2.new(isCenteredZero and 0.5 or 0, 0, 0.5, 0)
	knob.BackgroundColor3 = C.Accent
	knob.BorderSizePixel = 0
	knob.ZIndex = 3
	knob.Parent = track

	local function SyncVisuals(val)
		local alpha = math.clamp((val - minVal) / (maxVal - minVal), 0, 1)
		knob.Position = UDim2.new(alpha, 0, 0.5, 0)
		if isCenteredZero then
			if alpha >= 0.5 then
				fill.Position = UDim2.new(0.5, 0, 0, 0)
				fill.Size = UDim2.new(alpha - 0.5, 0, 1, 0)
			else
				fill.Position = UDim2.new(alpha, 0, 0, 0)
				fill.Size = UDim2.new(0.5 - alpha, 0, 1, 0)
			end
		else
			fill.Position = UDim2.new(0, 0, 0, 0)
			fill.Size = UDim2.new(alpha, 0, 1, 0)
		end
	end
	SyncVisuals(State[stateKey])

	local function ApplyFromScreenX(screenX)
		local absPos, absSize = track.AbsolutePosition.X, track.AbsoluteSize.X
		if absSize <= 0 then return end
		local alpha = math.clamp((screenX - absPos) / absSize, 0, 1)
		local stepped = math.floor(((minVal + alpha * (maxVal - minVal)) / stepVal) + 0.5) * stepVal
		stepped = math.floor(stepped * 100 + 0.5) / 100
		if isCenteredZero and math.abs(alpha - 0.5) < 0.025 then stepped = 0 end
		State[stateKey] = stepped
		box.Text = tostring(stepped)
		SyncVisuals(stepped)
	end

	local draggingSlider = false
	sliderArea.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			draggingSlider = true
			ApplyFromScreenX(input.Position.X)
		end
	end)
	table.insert(ActiveSliderConns, UserInputService.InputChanged:Connect(function(input)
		if draggingSlider and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			ApplyFromScreenX(input.Position.X)
		end
	end))
	table.insert(ActiveSliderConns, UserInputService.InputEnded:Connect(function(input)
		if draggingSlider and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			draggingSlider = false
		end
	end))
	box.FocusLost:Connect(function()
		local num = tonumber(box.Text:gsub(",", "."))
		if num ~= nil then State[stateKey] = num end
		box.Text = tostring(State[stateKey])
		SyncVisuals(State[stateKey])
	end)
end

RefreshBotSettings = function()
	ClearBotSliderConns()
	for _, child in ipairs(BotSettingsFields:GetChildren()) do child:Destroy() end
	local canvasH = 0
	if State.Mode == "Behind" then
		if State.BugGrab then
			BotSettingsTitle.Text = "Config: Bug (Behind)"
			CreateBotSliderRow("Height:", 0, "TpGrabBehindHeight", -25, 25, true, 0.5)
			CreateBotSliderRow("Go/Return Height:", 46, "BugBehindApproachHeight", -25, 25, true, 0.5)
			CreateBotSliderRow("Distance:", 92, "TpGrabBehindDistance", -25, 25, true, 0.5)
			canvasH = 138
		elseif State.TpGrab then
			BotSettingsTitle.Text = "Config: TP Grab (Behind)"
			CreateBotSliderRow("Height:", 0, "TpGrabBehindHeight", -25, 25, true, 0.5)
			CreateBotSliderRow("Distance:", 46, "TpGrabBehindDistance", -25, 25, true, 0.5)
			canvasH = 92
		else
			BotSettingsTitle.Text = "Config: Behind"
			CreateBotSliderRow("Height:", 0, "BehindHeight", -25, 25, true, 0.5)
			CreateBotSliderRow("Distance:", 46, "BehindDistance", -25, 25, true, 0.5)
			canvasH = 92
		end
	elseif State.Mode == "Top" then
		if State.BugGrab then
			BotSettingsTitle.Text = "Config: Bug (Top)"
			CreateBotSliderRow("Height:", 0, "TpGrabTopHeight", -25, 25, true, 0.5)
			CreateBotSliderRow("Go/Return Height:", 46, "BugTopApproachHeight", -25, 25, true, 0.5)
			CreateBotSliderRow("Distance:", 92, "TpGrabTopDistance", -25, 25, true, 0.5)
			CreateBotSliderRow("Speed:", 138, "TpGrabTopSpeed", 0, 1500, false, 25)
			canvasH = 184
		elseif State.TpGrab then
			BotSettingsTitle.Text = "Config: TP Grab (Top)"
			CreateBotSliderRow("Height:", 0, "TpGrabTopHeight", -25, 25, true, 0.5)
			CreateBotSliderRow("Distance:", 46, "TpGrabTopDistance", -25, 25, true, 0.5)
			CreateBotSliderRow("Speed:", 92, "TpGrabTopSpeed", 0, 1500, false, 25)
			canvasH = 138
		else
			BotSettingsTitle.Text = "Config: Top"
			CreateBotSliderRow("Height:", 0, "TopHeight", -25, 25, true, 0.5)
			CreateBotSliderRow("Distance:", 46, "TopDistance", -25, 25, true, 0.5)
			CreateBotSliderRow("Speed:", 92, "TopSpeed", 0, 1500, false, 25)
			canvasH = 138
		end
	elseif State.Mode == "Fling" then
		BotSettingsTitle.Text = "Config: Fling"
		CreateSimpleBotRow("Height:", 0, "FlingHeight")
		CreateSimpleBotRow("Distance:", 36, "FlingDistance")
		CreateSimpleBotRow("Speed:", 72, "FlingSpeed")
		canvasH = 108
	elseif State.Mode == "FlingV2" then
		BotSettingsTitle.Text = "Config: FlingV2"
		CreateBotSliderRow("Height:", 0, "FlingV2Height", -25, 25, true, 0.5)
		CreateBotSliderRow("Distance:", 46, "FlingV2Distance", -25, 25, true, 0.5)
		CreateBotSliderRow("Speed:", 92, "FlingV2Speed", 0, 50000, false, 500)
		canvasH = 138
	end
	BotSettingsFields.CanvasSize = UDim2.new(0, 0, 0, canvasH)
end

local BtnSaveConfig = Instance.new("TextButton")
BtnSaveConfig.Size = UDim2.new(0.435, 0, 0, 28)
BtnSaveConfig.Position = UDim2.new(0.05, 0, 0, 218)
BtnSaveConfig.BackgroundColor3 = C.AccentDim
BtnSaveConfig.BorderColor3 = C.Accent
BtnSaveConfig.BorderSizePixel = 1
BtnSaveConfig.Text = "Save"
BtnSaveConfig.TextColor3 = C.Accent
BtnSaveConfig.Font = Enum.Font.GothamBold
BtnSaveConfig.TextSize = 11
BtnSaveConfig.Parent = BotSettingsPage
BtnSaveConfig.MouseButton1Click:Connect(function()
	SaveConfig()
	BotNotify("Configuration saved")
end)

local BtnResetConfig = Instance.new("TextButton")
BtnResetConfig.Size = UDim2.new(0.435, 0, 0, 28)
BtnResetConfig.Position = UDim2.new(0.515, 0, 0, 218)
BtnResetConfig.BackgroundColor3 = C.DangerDim
BtnResetConfig.BorderColor3 = C.Danger
BtnResetConfig.BorderSizePixel = 1
BtnResetConfig.Text = "Reset"
BtnResetConfig.TextColor3 = C.Danger
BtnResetConfig.Font = Enum.Font.GothamBold
BtnResetConfig.TextSize = 11
BtnResetConfig.Parent = BotSettingsPage
BtnResetConfig.MouseButton1Click:Connect(function()
	ResetConfig()
	BotIntervalBox.Text = tostring(State.SwitchInterval)
	RefreshBotButtons()
	if RefreshBotSettings then RefreshBotSettings() end
	if RefreshBotTiming then RefreshBotTiming() end
	if State.Active and not State.TpGrabRunning then StartAction() end
	BotNotify("Configuration reset")
end)

--// Selection Modal Bot
local BotSelectionGui = Instance.new("Frame")
BotSelectionGui.Parent = BotMainPage
BotSelectionGui.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
BotSelectionGui.BackgroundTransparency = 0.35
BotSelectionGui.BorderSizePixel = 0
BotSelectionGui.Size = UDim2.new(1, 0, 1, 0)
BotSelectionGui.Visible = false
BotSelectionGui.ZIndex = 10

local BotSelectionBox = Instance.new("Frame")
BotSelectionBox.Parent = BotSelectionGui
BotSelectionBox.BackgroundColor3 = C.Sidebar
BotSelectionBox.BorderColor3 = C.Accent
BotSelectionBox.BorderSizePixel = 1
BotSelectionBox.Size = UDim2.new(0, 224, 0, 168)
BotSelectionBox.Position = UDim2.new(0.5, -112, 0.5, -84)
BotSelectionBox.ZIndex = 11

local BotSelectionTitle = Instance.new("TextLabel")
BotSelectionTitle.Parent = BotSelectionBox
BotSelectionTitle.BackgroundColor3 = C.AccentDim
BotSelectionTitle.BorderSizePixel = 0
BotSelectionTitle.Size = UDim2.new(1, 0, 0, 30)
BotSelectionTitle.Font = Enum.Font.GothamBold
BotSelectionTitle.Text = "Selecciona un jugador"
BotSelectionTitle.TextColor3 = C.Accent
BotSelectionTitle.TextSize = 12
BotSelectionTitle.ZIndex = 11

local BotSelectionList = Instance.new("ScrollingFrame")
BotSelectionList.Parent = BotSelectionBox
BotSelectionList.BackgroundColor3 = C.ControlBg
BotSelectionList.BorderColor3 = C.Border
BotSelectionList.BorderSizePixel = 1
BotSelectionList.Size = UDim2.new(0, 208, 0, 92)
BotSelectionList.Position = UDim2.new(0, 8, 0, 36)
BotSelectionList.ZIndex = 11
BotSelectionList.CanvasSize = UDim2.new(0, 0, 0, 0)
BotSelectionList.ScrollBarThickness = 3
BotSelectionList.ScrollBarImageColor3 = C.Accent

local BotSelLayout = Instance.new("UIListLayout")
BotSelLayout.Parent = BotSelectionList
BotSelLayout.SortOrder = Enum.SortOrder.LayoutOrder
BotSelLayout.Padding = UDim.new(0, 4)

local BotSelPad = Instance.new("UIPadding")
BotSelPad.PaddingTop = UDim.new(0, 4)
BotSelPad.PaddingLeft = UDim.new(0, 4)
BotSelPad.PaddingRight = UDim.new(0, 4)
BotSelPad.Parent = BotSelectionList

local BotCancelBtn = Instance.new("TextButton")
BotCancelBtn.Parent = BotSelectionBox
BotCancelBtn.BackgroundColor3 = C.BtnBg
BotCancelBtn.BorderColor3 = C.Border
BotCancelBtn.BorderSizePixel = 1
BotCancelBtn.Size = UDim2.new(0, 80, 0, 24)
BotCancelBtn.Position = UDim2.new(0.5, -40, 1, -32)
BotCancelBtn.Font = Enum.Font.GothamBold
BotCancelBtn.Text = "Cancelar"
BotCancelBtn.TextColor3 = C.Text
BotCancelBtn.TextSize = 11
BotCancelBtn.ZIndex = 11
BotCancelBtn.MouseButton1Click:Connect(function() BotSelectionGui.Visible = false end)

local function AddBotTargetPlayer(p)
	if not p or p == LocalPlayer then return end
	if not HasTarget(p) then
		table.insert(State.Targets, {
			UserId = p.UserId,
			Name = p.Name,
			DisplayName = p.DisplayName,
		})
	end
	UpdateTargetStatusText()
	if BotCurrentPage == "Players" then RefreshBotPlayers() end
	if State.Active and not State.TpGrabRunning then StartAction() end
end


BotTargetBox.Focused:Connect(function()
	BotTargetBox.Text = ""
	BotSelectionGui.Visible = false
end)

BotTargetBox.FocusLost:Connect(function()
	local query = BotTargetBox.Text:lower()
	if query == "" then return end
	local matches = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LocalPlayer and (p.Name:lower():find(query, 1, true) or p.DisplayName:lower():find(query, 1, true)) then
			table.insert(matches, p)
		end
	end
	if #matches == 0 then
		BotTargetStatus.Text = "Target: Not found"
		BotTargetStatus.TextColor3 = C.Danger
	elseif #matches == 1 then
		AddBotTargetPlayer(matches[1])
	else
		for _, c in ipairs(BotSelectionList:GetChildren()) do
			if c:IsA("TextButton") then c:Destroy() end
		end
		for i, p in ipairs(matches) do
			local btn = Instance.new("TextButton")
			btn.Size = UDim2.new(1, -4, 0, 26)
			btn.BackgroundColor3 = C.BtnBg
			btn.BorderColor3 = C.Border
			btn.BorderSizePixel = 1
			btn.TextColor3 = C.Text
			btn.TextSize = 10
			btn.Font = Enum.Font.Gotham
			btn.Text = p.Name .. " (@" .. p.DisplayName .. ")"
			btn.LayoutOrder = i
			btn.ZIndex = 11
			btn.Parent = BotSelectionList
			btn.MouseButton1Click:Connect(function()
				AddBotTargetPlayer(p)
				BotTargetBox.Text = p.Name
				BotSelectionGui.Visible = false
			end)
		end
		BotSelectionList.CanvasSize = UDim2.new(0, 0, 0, #matches * 30 + 8)
		BotSelectionGui.Visible = true
	end
end)

local function ToggleBotActive()
	if not GetCurrentTarget() then
		BotTargetStatus.Text = "Target: Add one first!"
		BotTargetStatus.TextColor3 = C.Danger
		BotNotify("Add a target first!")
		return
	end
	if State.TpGrab then TriggerTpGrab(false); return
	elseif State.BugGrab then TriggerTpGrab(true); return end
	State.Active = not State.Active
	if State.Active then StartAction(); BotNotify("Script: ON")
	else StopAction(); BotNotify("Script: OFF") end
	RefreshBotButtons()
end

_G.ToggleBotFn = ToggleBotActive
BtnBotToggle.MouseButton1Click:Connect(_G.ToggleBotFn)


local function SelectBotMode(newMode)
	if State.Mode == newMode then return end
	State.Mode = newMode
	if newMode == "Fling" or newMode == "FlingV2" then
		State.TpGrab = false
		State.BugGrab = false
	end
	if State.Active and not State.TpGrabRunning then StartAction() end
	RefreshBotButtons()
	if BotCurrentPage == "Settings" then RefreshBotSettings() end
end

BtnBotBehind.MouseButton1Click:Connect(function() SelectBotMode("Behind") end)
BtnBotTop.MouseButton1Click:Connect(function() SelectBotMode("Top") end)
BtnBotFling.MouseButton1Click:Connect(function() SelectBotMode("Fling") end)
BtnBotFlingV2.MouseButton1Click:Connect(function() SelectBotMode("FlingV2") end)

_G.ToggleGrabFn = function()
	State.TpGrab = not State.TpGrab
	if State.TpGrab then
		State.BugGrab = false
		if State.Mode ~= "Behind" and State.Mode ~= "Top" then State.Mode = "Behind" end
		if State.Active and not State.TpGrabRunning then State.Active = false; StopAction() end
		if _G.GrabSpam and _G.GrabSpam.start then _G.GrabSpam.start() end
	else
		if _G.GrabSpam and _G.GrabSpam.stop then _G.GrabSpam.stop() end
	end
	RefreshBotButtons()
	if BotCurrentPage == "Settings" then RefreshBotSettings() end
end
BtnBotTpGrab.MouseButton1Click:Connect(_G.ToggleGrabFn)



BtnBotBug.MouseButton1Click:Connect(function()
	State.BugGrab = not State.BugGrab
	if State.BugGrab then
		State.TpGrab = false
		if State.Mode ~= "Behind" and State.Mode ~= "Top" then State.Mode = "Behind" end
		if State.Active and not State.TpGrabRunning then State.Active = false; StopAction() end
	end
	RefreshBotButtons()
	if BotCurrentPage == "Settings" then RefreshBotSettings() end
end)

BtnBotV1.MouseButton1Click:Connect(function()
	State.NoDelayV1 = not State.NoDelayV1
	if State.NoDelayV1 then
		State.NoDelayV2 = false
		V2Weld.Destroy()
		local cur = GetCurrentTarget()
		if State.Active and cur and State.Mode ~= "Fling" then BPD.Attach(cur) end
	else
		BPD.Detach()
	end
	RefreshBotButtons()
end)

BtnBotV2.MouseButton1Click:Connect(function()
	State.NoDelayV2 = not State.NoDelayV2
	if State.NoDelayV2 then
		State.NoDelayV1 = false
		BPD.Detach()
		local cur = GetCurrentTarget()
		if State.Active and cur and State.Mode ~= "Fling" then StartAction() end
	else
		V2Weld.Destroy()
	end
	RefreshBotButtons()
end)

UserInputService.InputBegan:Connect(function(input, gp)
	if gp then return end
	if input.KeyCode == Enum.KeyCode.V then
		ToggleBotActive()
	end
end)

-- Limpieza al salir jugador (Hitbox + Aimlook + Bot)
Players.PlayerRemoving:Connect(function(p)
	local char = p.Character
	if char and charConns[char] then
		charConns[char]:Disconnect()
		charConns[char] = nil
	end
	DestroyPart(p)
	ActivePlayers[p] = nil
	wasNeutralized[p] = nil
	wasActive[p] = nil
	removeAimTarget(p)

		UpdateTargetStatusText()
	if BotCurrentPage == "Players" then RefreshBotPlayers() end
	if not GetCurrentTarget() and State.Active then
		State.Active = false
		StopAction()
		RefreshBotButtons()
	end
	BotSelectionGui.Visible = false

end)
-- =========================================================
-- PESTAÑA SETTING (Anti 1-4 + Temas dinámicos)
-- =========================================================
local settingPage = pages["Setting"]

local SettingHeader = Instance.new("Frame")
SettingHeader.Parent = settingPage
SettingHeader.BackgroundTransparency = 1
SettingHeader.BorderSizePixel = 0
SettingHeader.Size = UDim2.new(1, 0, 0, 32)

local SettingHeaderLine = Instance.new("Frame")
SettingHeaderLine.Parent = settingPage
SettingHeaderLine.BackgroundColor3 = C.Border
SettingHeaderLine.BorderSizePixel = 0
SettingHeaderLine.Position = UDim2.new(0, 0, 0, 32)
SettingHeaderLine.Size = UDim2.new(1, 0, 0, 1)

local SettingTitle = Instance.new("TextLabel")
SettingTitle.Parent = SettingHeader
SettingTitle.BackgroundTransparency = 1
SettingTitle.Size = UDim2.new(1, 0, 1, 0)
SettingTitle.Font = Enum.Font.GothamBold
SettingTitle.Text = "Settings & Temas"
SettingTitle.TextColor3 = C.Accent
SettingTitle.TextSize = 13

-- Contenedor principal de Setting
local SettingBody = Instance.new("Frame")
SettingBody.Parent = settingPage
SettingBody.BackgroundTransparency = 1
SettingBody.Position = UDim2.new(0, 0, 0, 33)
SettingBody.Size = UDim2.new(1, 0, 1, -33)

-- Sección: Anti (2x2)
local AntiLabel = Instance.new("TextLabel")
AntiLabel.Parent = SettingBody
AntiLabel.BackgroundTransparency = 1
AntiLabel.Position = UDim2.new(0.05, 0, 0, 10)
AntiLabel.Size = UDim2.new(0.9, 0, 0, 18)
AntiLabel.Font = Enum.Font.GothamBold
AntiLabel.Text = "Protecciones"
AntiLabel.TextColor3 = C.SubText
AntiLabel.TextSize = 11
AntiLabel.TextXAlignment = Enum.TextXAlignment.Left

local AntiGrid = Instance.new("Frame")
AntiGrid.Parent = SettingBody
AntiGrid.BackgroundTransparency = 1
AntiGrid.Position = UDim2.new(0.05, 0, 0, 32)
AntiGrid.Size = UDim2.new(0.9, 0, 0, 74)

local AntiState = { false, false, false, false }
local AntiButtons = {}

local function CreateAntiBtn(index, xScale, yOffset)
	local btn = Instance.new("TextButton")
	btn.Name = "Anti" .. index
	btn.Parent = AntiGrid
	btn.Size = UDim2.new(0.48, 0, 0, 32)
	btn.Position = UDim2.new(xScale, 0, 0, yOffset)
	btn.BackgroundColor3 = C.BtnBg
	btn.BorderColor3 = C.Border
	btn.BorderSizePixel = 1
	btn.Font = Enum.Font.GothamBold
	btn.Text = "Anti " .. index
	btn.TextColor3 = C.SubText
	btn.TextSize = 12
	btn.AutoButtonColor = false
	addCorner(btn, 6)

	btn.MouseButton1Click:Connect(function()
		AntiState[index] = not AntiState[index]
		local on = AntiState[index]
		btn.BackgroundColor3 = on and C.AccentDim or C.BtnBg
		btn.TextColor3 = on and C.Accent or C.SubText
		btn.BorderColor3 = on and C.Accent or C.Border
		-- Aquí puedes conectar la lógica real de cada Anti 1-4
	end)

	AntiButtons[index] = btn
end

CreateAntiBtn(1, 0,    0)
CreateAntiBtn(2, 0.52, 0)
CreateAntiBtn(3, 0,    40)
CreateAntiBtn(4, 0.52, 40)

-- Sección: Temas (2x2)
local ThemeLabel = Instance.new("TextLabel")
ThemeLabel.Parent = SettingBody
ThemeLabel.BackgroundTransparency = 1
ThemeLabel.Position = UDim2.new(0.05, 0, 0, 118)
ThemeLabel.Size = UDim2.new(0.9, 0, 0, 18)
ThemeLabel.Font = Enum.Font.GothamBold
ThemeLabel.Text = "Temas de la Interfaz"
ThemeLabel.TextColor3 = C.SubText
ThemeLabel.TextSize = 11
ThemeLabel.TextXAlignment = Enum.TextXAlignment.Left

local ThemeGrid = Instance.new("Frame")
ThemeGrid.Parent = SettingBody
ThemeGrid.BackgroundTransparency = 1
ThemeGrid.Position = UDim2.new(0.05, 0, 0, 140)
ThemeGrid.Size = UDim2.new(0.9, 0, 0, 74)

local Themes = {
	Azul = {
		Bg = Color3.fromRGB(10, 12, 16),
		Sidebar = Color3.fromRGB(14, 18, 26),
		BtnBg = Color3.fromRGB(20, 26, 36),
		BtnActive = Color3.fromRGB(24, 38, 58),
		Border = Color3.fromRGB(40, 62, 92),
		Accent = Color3.fromRGB(70, 165, 255),
		AccentDim = Color3.fromRGB(18, 36, 58),
		ControlBg = Color3.fromRGB(16, 22, 32),
		InputBg = Color3.fromRGB(20, 28, 42),
	},
	Rojo = {
		Bg = Color3.fromRGB(14, 10, 10),
		Sidebar = Color3.fromRGB(22, 14, 14),
		BtnBg = Color3.fromRGB(32, 20, 20),
		BtnActive = Color3.fromRGB(48, 22, 22),
		Border = Color3.fromRGB(85, 38, 38),
		Accent = Color3.fromRGB(255, 75, 75),
		AccentDim = Color3.fromRGB(52, 20, 20),
		ControlBg = Color3.fromRGB(24, 16, 16),
		InputBg = Color3.fromRGB(34, 22, 22),
	},
	Dorado = {
		Bg = Color3.fromRGB(14, 13, 10),
		Sidebar = Color3.fromRGB(20, 18, 12),
		BtnBg = Color3.fromRGB(30, 27, 18),
		BtnActive = Color3.fromRGB(46, 38, 20),
		Border = Color3.fromRGB(88, 72, 32),
		Accent = Color3.fromRGB(255, 200, 50),
		AccentDim = Color3.fromRGB(52, 42, 16),
		ControlBg = Color3.fromRGB(22, 20, 14),
		InputBg = Color3.fromRGB(32, 28, 18),
	},
	Rosado = {
		Bg = Color3.fromRGB(15, 11, 14),
		Sidebar = Color3.fromRGB(24, 16, 22),
		BtnBg = Color3.fromRGB(34, 22, 30),
		BtnActive = Color3.fromRGB(50, 26, 42),
		Border = Color3.fromRGB(92, 44, 76),
		Accent = Color3.fromRGB(255, 105, 180),
		AccentDim = Color3.fromRGB(54, 22, 40),
		ControlBg = Color3.fromRGB(24, 18, 22),
		InputBg = Color3.fromRGB(34, 24, 30),
	},
}

local CurrentThemeName = nil
local ThemeButtons = {}

local function ApplyTheme(themeName)
	local t = Themes[themeName]
	if not t then return end
	CurrentThemeName = themeName

	-- Guardar colores anteriores para reemplazarlos en toda la UI
	local oldBg        = C.Bg
	local oldSidebar   = C.Sidebar
	local oldBtnBg     = C.BtnBg
	local oldBtnActive = C.BtnActive
	local oldBorder    = C.Border
	local oldAccent    = C.Accent
	local oldAccentDim = C.AccentDim
	local oldControlBg = C.ControlBg
	local oldInputBg   = C.InputBg

	-- Actualizar tabla C
	C.Bg        = t.Bg
	C.Sidebar   = t.Sidebar
	C.BtnBg     = t.BtnBg
	C.BtnActive = t.BtnActive
	C.Border    = t.Border
	C.Accent    = t.Accent
	C.AccentDim = t.AccentDim
	C.ControlBg = t.ControlBg
	C.InputBg   = t.InputBg

	-- Recorrer toda la interfaz y repintar lo que use la paleta
	local function remapColor(col)
		if col == oldBg then return C.Bg end
		if col == oldSidebar then return C.Sidebar end
		if col == oldBtnBg then return C.BtnBg end
		if col == oldBtnActive then return C.BtnActive end
		if col == oldBorder then return C.Border end
		if col == oldAccent then return C.Accent end
		if col == oldAccentDim then return C.AccentDim end
		if col == oldControlBg then return C.ControlBg end
		if col == oldInputBg then return C.InputBg end
		return col
	end

	for _, inst in ipairs(screenGui:GetDescendants()) do
		if inst:IsA("GuiObject") then
			inst.BackgroundColor3 = remapColor(inst.BackgroundColor3)
			inst.BorderColor3 = remapColor(inst.BorderColor3)
			if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then
				inst.TextColor3 = remapColor(inst.TextColor3)
			end
			if inst:IsA("ScrollingFrame") then
				inst.ScrollBarImageColor3 = remapColor(inst.ScrollBarImageColor3)
			end
		elseif inst:IsA("UIStroke") then
			inst.Color = remapColor(inst.Color)
		end
	end

	-- Resaltar botón de tema activo
	for name, btn in pairs(ThemeButtons) do
		local active = (name == themeName)
		btn.BackgroundColor3 = active and C.AccentDim or C.BtnBg
		btn.BorderColor3 = active and C.Accent or Themes[name].Accent
		btn.TextColor3 = active and C.Accent or Themes[name].Accent
	end
end

local function CreateThemeBtn(themeKey, label, xScale, yOffset)
	local btn = Instance.new("TextButton")
	btn.Name = "Theme_" .. themeKey
	btn.Parent = ThemeGrid
	btn.Size = UDim2.new(0.48, 0, 0, 32)
	btn.Position = UDim2.new(xScale, 0, 0, yOffset)
	btn.BackgroundColor3 = C.BtnBg
	btn.BorderColor3 = Themes[themeKey].Accent
	btn.BorderSizePixel = 1
	btn.Font = Enum.Font.GothamBold
	btn.Text = label
	btn.TextColor3 = Themes[themeKey].Accent
	btn.TextSize = 11
	btn.AutoButtonColor = false
	addCorner(btn, 6)

	btn.MouseButton1Click:Connect(function()
		ApplyTheme(themeKey)
	end)

	ThemeButtons[themeKey] = btn
end

CreateThemeBtn("Azul",   "Azul / Negro",   0,    0)
CreateThemeBtn("Rojo",   "Rojo / Negro",   0.52, 0)
CreateThemeBtn("Dorado", "Dorado / Negro", 0,    40)
CreateThemeBtn("Rosado", "Rosado / Negro", 0.52, 40)

-- Inicia en Hitbox
-- Actualizar lista del Bot cuando un target vuelve a entrar
Players.PlayerAdded:Connect(function()
	task.wait(0.2)
	UpdateTargetStatusText()
	if BotCurrentPage == "Players" then RefreshBotPlayers() end
end)

-- Inicia en Hitbox
switchTab("Hitbox")

