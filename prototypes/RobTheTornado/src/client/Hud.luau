--!strict

local TweenService = game:GetService("TweenService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Reel = require(Shared:WaitForChild("Reel"))
local Controls = require(script.Parent:WaitForChild("Controls"))
local Harpoon = require(script.Parent:WaitForChild("Harpoon"))
local LootView = require(script.Parent:WaitForChild("LootView"))
local Session = require(script.Parent:WaitForChild("Session"))
local StormView = require(script.Parent:WaitForChild("StormView"))
local TruckDriver = require(script.Parent:WaitForChild("TruckDriver"))

local Hud = { LeaveRequested = false }

local ink = Color3.fromRGB(24, 26, 32)
local white = Color3.fromRGB(250, 250, 246)
local gold = Color3.fromRGB(255, 212, 84)
local green = Color3.fromRGB(110, 226, 138)
local red = Color3.fromRGB(255, 78, 66)

local gui = Instance.new("ScreenGui")
gui.Name = "Hud"
gui.ResetOnSpawn = false
gui.DisplayOrder = 2

local overlay = Instance.new("ScreenGui")
overlay.Name = "Overlay"
overlay.ResetOnSpawn = false
overlay.IgnoreGuiInset = true
overlay.DisplayOrder = 1

local function round(target: GuiObject, radius: UDim)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius
	corner.Parent = target
end

local function text(parent: Instance, size: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextSize = size
	label.TextColor3 = color
	label.Text = ""
	local stroke = Instance.new("UIStroke")
	stroke.Color = ink
	stroke.Thickness = 2.5
	stroke.Parent = label
	label.Parent = parent
	return label
end

local prompt = text(gui, 26, white)
prompt.AnchorPoint = Vector2.new(0.5, 0)
prompt.Position = UDim2.new(0.5, 0, 0, 14)
prompt.Size = UDim2.new(0.6, 0, 0, 34)

local banner = text(gui, 46, gold)
banner.AnchorPoint = Vector2.new(0.5, 0.5)
banner.Position = UDim2.fromScale(0.5, 0.27)
banner.Size = UDim2.new(0.9, 0, 0, 56)
banner.Visible = false
local bannerScale = Instance.new("UIScale")
bannerScale.Parent = banner

local results = Instance.new("Frame")
results.AnchorPoint = Vector2.new(1, 0)
results.Position = UDim2.new(1, -12, 0, 10)
results.Size = UDim2.fromOffset(214, 66)
results.BackgroundColor3 = ink
results.BackgroundTransparency = 0.35
results.BorderSizePixel = 0
round(results, UDim.new(0, 10))
results.Parent = gui
local resultsText = Instance.new("TextLabel")
resultsText.BackgroundTransparency = 1
resultsText.Position = UDim2.fromOffset(12, 6)
resultsText.Size = UDim2.new(1, -24, 1, -12)
resultsText.Font = Enum.Font.GothamBold
resultsText.TextSize = 14
resultsText.TextColor3 = white
resultsText.TextXAlignment = Enum.TextXAlignment.Left
resultsText.Text = ""
resultsText.Parent = results

local bar = Instance.new("Frame")
bar.AnchorPoint = Vector2.new(0.5, 0.5)
bar.Position = UDim2.fromScale(0.5, 0.74)
bar.Size = UDim2.fromOffset(300, 26)
bar.BackgroundColor3 = ink
bar.BorderSizePixel = 0
bar.Visible = false
round(bar, UDim.new(1, 0))
bar.Parent = gui
local barStroke = Instance.new("UIStroke")
barStroke.Color = ink
barStroke.Thickness = 4
barStroke.Parent = bar
local fill = Instance.new("Frame")
fill.BackgroundColor3 = green
fill.BorderSizePixel = 0
fill.Size = UDim2.fromScale(0, 1)
round(fill, UDim.new(1, 0))
fill.Parent = bar
local barText = text(bar, 24, white)
barText.AnchorPoint = Vector2.new(0.5, 1)
barText.Position = UDim2.new(0.5, 0, 0, -8)
barText.Size = UDim2.fromOffset(400, 28)

local reticle = Instance.new("Frame")
reticle.AnchorPoint = Vector2.new(0.5, 0.5)
reticle.Size = UDim2.fromOffset(74, 74)
reticle.BackgroundTransparency = 1
reticle.Visible = false
round(reticle, UDim.new(1, 0))
local reticleStroke = Instance.new("UIStroke")
reticleStroke.Color = gold
reticleStroke.Thickness = 5
reticleStroke.Parent = reticle
reticle.Parent = gui

local function button(size: number, label: string, color: Color3): TextButton
	local object = Instance.new("TextButton")
	object.Size = UDim2.fromOffset(size, size)
	object.BackgroundColor3 = color
	object.BackgroundTransparency = 0.12
	object.BorderSizePixel = 0
	object.Font = Enum.Font.GothamBlack
	object.TextSize = 22
	object.TextColor3 = ink
	object.Text = label
	object.AutoButtonColor = false
	object.Visible = false
	object.Parent = gui
	return object
end

local fire = button(124, "FIRE", gold)
fire.AnchorPoint = Vector2.new(1, 1)
fire.Position = UDim2.new(1, -34, 1, -34)
round(fire, UDim.new(1, 0))
local fireScale = Instance.new("UIScale")
fireScale.Parent = fire

local leave = button(100, "GET OUT", white)
leave.Size = UDim2.fromOffset(136, 44)
leave.TextSize = 16
leave.AnchorPoint = Vector2.new(1, 0)
leave.Position = UDim2.new(1, -12, 0, 86)
round(leave, UDim.new(0, 10))

local edges: { Frame } = {}

local function edge(position: UDim2, size: UDim2, rotation: number)
	local frame = Instance.new("Frame")
	frame.Position = position
	frame.Size = size
	frame.BackgroundColor3 = red
	frame.BorderSizePixel = 0
	frame.BackgroundTransparency = 1
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = rotation
	gradient.Transparency = NumberSequence.new(0, 1)
	gradient.Parent = frame
	frame.Parent = overlay
	table.insert(edges, frame)
end

edge(UDim2.fromScale(0, 0), UDim2.fromScale(0.2, 1), 0)
edge(UDim2.fromScale(0.8, 0), UDim2.fromScale(0.2, 1), 180)
edge(UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.22), 90)
edge(UDim2.fromScale(0, 0.78), UDim2.fromScale(1, 0.22), 270)

local yardTag = Instance.new("BillboardGui")
yardTag.Size = UDim2.fromOffset(150, 34)
yardTag.StudsOffsetWorldSpace = Vector3.new(0, 34, 0)
yardTag.AlwaysOnTop = true
yardTag.LightInfluence = 0
yardTag.MaxDistance = 5000
yardTag.Enabled = false
local yardText = text(yardTag, 22, green)
yardText.Size = UDim2.fromScale(1, 1)

local bannerId = 0

function Hud.Banner(message: string, color: Color3, duration: number)
	bannerId += 1
	local id = bannerId
	banner.Text = message
	banner.TextColor3 = color
	banner.Visible = true
	bannerScale.Scale = 0.5
	TweenService
		:Create(
			bannerScale,
			TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = 1 }
		)
		:Play()
	task.delay(duration, function()
		if bannerId == id then
			banner.Visible = false
		end
	end)
end

function Hud.Start()
	local playerGui = Session.Player:WaitForChild("PlayerGui")
	gui.Parent = playerGui
	overlay.Parent = playerGui
	yardTag.Adornee = workspace:WaitForChild("Map"):WaitForChild("Yard") :: BasePart
	yardTag.Parent = playerGui
	fire.InputBegan:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			Controls.SetButtonHeld(true)
		end
	end)
	fire.InputEnded:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			Controls.SetButtonHeld(false)
		end
	end)
	leave.Activated:Connect(function()
		Hud.LeaveRequested = true
	end)
end

local fireNames = { Touch = "FIRE", Keyboard = "CLICK", Gamepad = "RT" }
local reelNames = { Touch = "HOLD", Keyboard = "HOLD CLICK", Gamepad = "HOLD RT" }

local function promptText(line: Instance?): (string, Color3)
	local phase = Session.Phase()
	local state = Session.State
	local cargo = Session.Number(state, "Cargo")
	if phase == "Thrown" then
		return "", white
	elseif not Session.Seat() then
		return "GET IN THE TRUCK", gold
	elseif phase == "Break" then
		local left = math.max(math.ceil(Session.Number(state, "PhaseEndsAt") - Session.Now()), 1)
		return `NEXT STORM IN {left}`, white
	elseif Session.Number(state, "Lift") > 0.02 then
		return "TOO CLOSE! DRIVE AWAY!", red
	elseif line then
		return "", white
	end
	local isDriver = Session.IsDriver()
	if cargo > 0 and Session.Number(state, "Charge") > 0.3 then
		local behind = StormView.Distance - Config.Storm.DangerRadius - Config.Truck.Size.Z / 2
		return if behind > 25
			then "IT'S CATCHING UP! GET TO THE YARD!"
			else "RIGHT BEHIND YOU! DON'T SLOW DOWN!",
			red
	elseif StormView.Distance > 190 then
		if cargo > 0 then
			return "GET IT HOME TO THE YARD", green
		end
		return if isDriver then "DRIVE TO THE STORM" else "HOLD ON", white
	elseif cargo >= #Config.Truck.Slots then
		return "TRUCK FULL! RACE HOME!", green
	elseif Harpoon.MustStop then
		return "STOP TO SHOOT", gold
	elseif Harpoon.Target then
		return `{fireNames[Controls.Device]} TO HARPOON IT`, gold
	elseif cargo > 0 then
		return "ONE MORE? OR RACE HOME?", white
	end
	return if StormView.Distance > 110 then "GET CLOSER" else "WAIT FOR LOOT TO SWING PAST", white
end

local function showResults()
	local player = Session.Player
	local seconds = math.floor(math.max(Session.Now() - Session.Number(player, "JoinedAt"), 0))
	resultsText.Text = string.format(
		"Runs %d   Got home %d   Thrown %d\nWent again %d of %d storms\nPlayed %d:%02d",
		Session.Number(player, "Runs"),
		Session.Number(player, "Banks"),
		Session.Number(player, "Throws"),
		Session.Number(player, "WentAgain"),
		Session.Number(player, "Offers"),
		seconds // 60,
		seconds % 60
	)
end

function Hud.Step(_dt: number)
	local line = Session.MyLine()
	local clock = os.clock()
	prompt.Text, prompt.TextColor3 = promptText(line)
	showResults()

	bar.Visible = line ~= nil
	if line then
		local reel = LootView.LocalReel
		local isTugging = Reel.IsTugging(Session.Now() - Session.Number(line, "HookedAt"))
		local isTight = reel.Tension > Config.Reel.WarnAt
		fill.Size = UDim2.fromScale(math.clamp(reel.Tension, 0.08, 1), 1)
		fill.BackgroundColor3 = green:Lerp(red, math.clamp(reel.Tension * 1.15, 0, 1))
		barStroke.Color = if isTight then red else ink
		local jitter = if isTight or isTugging then math.sin(clock * 60) * 4 else 0
		bar.Position = UDim2.new(0.5, jitter, 0.74, 0)
		barText.Text = if isTight
			then "LET GO!"
			elseif isTugging then "IT'S PULLING!"
			else `{reelNames[Controls.Device]} TO REEL`
		barText.TextColor3 = if isTight then red elseif isTugging then gold else white
	end

	local target = Harpoon.Target
	local position = if target then LootView.Position(target) else nil
	reticle.Visible = false
	if position then
		local point, isVisible = workspace.CurrentCamera:WorldToScreenPoint(position)
		if isVisible then
			reticle.Visible = true
			reticle.Position = UDim2.fromOffset(point.X, point.Y)
			reticleStroke.Color = if Harpoon.MustStop then white else gold
			local size = 70 + math.sin(clock * 9) * 6
			reticle.Size = UDim2.fromOffset(size, size)
		end
	end

	local isSeated = Session.Seat() ~= nil
	local isTouch = Controls.Device == "Touch"
	fire.Visible = isSeated and isTouch and Session.Phase() == "Storm"
	fire.Text = if line then "REEL" else "FIRE"
	fire.BackgroundColor3 = if line and LootView.LocalReel.Tension > Config.Reel.WarnAt
		then red
		elseif line or target then gold
		else white
	fireScale.Scale = if Controls.IsFiring then 0.9 else 1
	local isStopped = TruckDriver.Speed < 6
	leave.Visible = isSeated and isStopped and Session.YardDistance() < Config.Map.YardRadius

	local lift = Session.Number(Session.State, "Lift")
	local isNear = isSeated and StormView.Strength > 0.9 and StormView.Distance < Config.Storm.WarnRadius
	local glow = if isSeated and lift > 0.02
		then 0.35 + lift * 0.45 + math.sin(clock * 12) * 0.1
		elseif isNear then 0.16
		else 0
	for _, frame in edges do
		frame.BackgroundTransparency = 1 - glow
	end
	if isSeated and Session.Number(Session.State, "Charge") > 0.3 then
		local closeness = math.clamp(1 - (StormView.Distance - Config.Storm.DangerRadius) / 160, 0, 1)
		local pulse = 0.12 + closeness * 0.7 + math.sin(clock * (6 + closeness * 8)) * 0.08
		edges[#edges].BackgroundTransparency = 1 - math.max(glow, pulse)
	end

	yardTag.Enabled = isSeated and Session.YardDistance() > 90
	yardText.Text = `YARD {math.floor(Session.YardDistance() / 10) * 10}`
end

return Hud
