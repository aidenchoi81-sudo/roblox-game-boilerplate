--!strict

local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))
local Session = require(script.Parent:WaitForChild("Session"))

local Controls = {
	Throttle = 0,
	Steer = 0,
	Look = Vector2.zero,
	IsFiring = false,
	JustPressed = false,
	Tap = nil :: Vector2?,
	Device = "Keyboard",
}

local stickRadius = 62
local stickTouch: InputObject? = nil
local stickStart = Vector2.zero
local stickValue = Vector2.zero
local lookTouch: InputObject? = nil
local lookStart = Vector2.zero
local lookLast = Vector2.zero
local lookBegan = 0
local touchLook = Vector2.zero
local isButtonHeld = false
local isMouseHeld = false
local wasSeated = false
local wasFiring = false

local gui = Instance.new("ScreenGui")
gui.Name = "Stick"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Enabled = false

local function circle(diameter: number, transparency: number): Frame
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Size = UDim2.fromOffset(diameter, diameter)
	frame.BackgroundColor3 = Color3.new(1, 1, 1)
	frame.BackgroundTransparency = transparency
	frame.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = frame
	frame.Parent = gui
	return frame
end

local base = circle(stickRadius * 2 + 20, 0.75)
local knob = circle(58, 0.35)

local function flatten(position: Vector3): Vector2
	return Vector2.new(position.X, position.Y)
end

local function drawStick()
	local rest = UDim2.new(0, 130, 1, -120)
	if stickTouch then
		local inset = GuiService:GetGuiInset()
		local origin = stickStart + inset
		base.Position = UDim2.fromOffset(origin.X, origin.Y)
		local at = origin + stickValue * stickRadius
		knob.Position = UDim2.fromOffset(at.X, at.Y)
	else
		base.Position = rest
		knob.Position = rest
	end
end

local function releaseTouches()
	stickTouch = nil
	lookTouch = nil
	stickValue = Vector2.zero
	touchLook = Vector2.zero
	isButtonHeld = false
	isMouseHeld = false
end

function Controls.SetButtonHeld(isHeld: boolean)
	isButtonHeld = isHeld
end

function Controls.Start()
	gui.Parent = Session.Player:WaitForChild("PlayerGui")

	UserInputService.TouchStarted:Connect(function(input: InputObject, isProcessed: boolean)
		if isProcessed or not wasSeated then
			return
		end
		local position = flatten(input.Position)
		local camera = workspace.CurrentCamera
		local isLeft = position.X < camera.ViewportSize.X * 0.42
		if isLeft and not stickTouch then
			stickTouch = input
			stickStart = position
			stickValue = Vector2.zero
		elseif not lookTouch then
			lookTouch = input
			lookStart = position
			lookLast = position
			lookBegan = os.clock()
		end
	end)
	UserInputService.TouchMoved:Connect(function(input: InputObject)
		local position = flatten(input.Position)
		if input == stickTouch then
			local offset = (position - stickStart) / stickRadius
			stickValue = if offset.Magnitude > 1 then offset.Unit else offset
		elseif input == lookTouch then
			touchLook += position - lookLast
			lookLast = position
		end
	end)
	UserInputService.TouchEnded:Connect(function(input: InputObject)
		if input == stickTouch then
			stickTouch = nil
			stickValue = Vector2.zero
		elseif input == lookTouch then
			lookTouch = nil
			local isQuick = os.clock() - lookBegan < 0.3
			if isQuick and (lookLast - lookStart).Magnitude < 14 then
				Controls.Tap = lookLast
			end
		end
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject, isProcessed: boolean)
		if input.UserInputType == Enum.UserInputType.MouseButton1 and not isProcessed then
			isMouseHeld = true
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			isMouseHeld = false
		end
	end)
	UserInputService.WindowFocusReleased:Connect(releaseTouches)
end

local function analog(value: Vector2): (number, number)
	local magnitude = math.min(value.Magnitude, 1)
	if magnitude < 0.18 then
		return 0, 0
	end
	local throttle = if value.Y < -0.5 then value.Y else math.min(magnitude / 0.65, 1)
	return throttle, math.clamp(value.X, -1, 1)
end

local function isDown(...: Enum.KeyCode): boolean
	for _, key in { ... } do
		if UserInputService:IsKeyDown(key) then
			return true
		end
	end
	return false
end

function Controls.Step(dt: number)
	local isSeated = Session.Seat() ~= nil
	if isSeated ~= wasSeated then
		wasSeated = isSeated
		releaseTouches()
		GuiService.TouchControlsEnabled = not isSeated
	end

	local preferred = UserInputService.PreferredInput
	Controls.Device = if preferred == Enum.PreferredInput.Touch
		then "Touch"
		elseif preferred == Enum.PreferredInput.Gamepad then "Gamepad"
		else "Keyboard"
	gui.Enabled = isSeated and Controls.Device == "Touch"
	drawStick()

	Controls.Throttle, Controls.Steer = 0, 0
	Controls.Look = Vector2.zero
	local isFiring = false

	if isSeated then
		if isDown(Enum.KeyCode.W, Enum.KeyCode.Up) then
			Controls.Throttle += 1
		end
		if isDown(Enum.KeyCode.S, Enum.KeyCode.Down) then
			Controls.Throttle -= 1
		end
		if isDown(Enum.KeyCode.D, Enum.KeyCode.Right) then
			Controls.Steer += 1
		end
		if isDown(Enum.KeyCode.A, Enum.KeyCode.Left) then
			Controls.Steer -= 1
		end

		local stick = Vector2.new(stickValue.X, -stickValue.Y)
		local look = touchLook * Config.Camera.TouchTurn
		touchLook = Vector2.zero
		for _, input in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
			local position = input.Position
			if input.KeyCode == Enum.KeyCode.Thumbstick1 and position.Magnitude > 0.18 then
				stick = Vector2.new(position.X, position.Y)
			elseif input.KeyCode == Enum.KeyCode.Thumbstick2 and position.Magnitude > 0.18 then
				look += Vector2.new(position.X, -position.Y) * Config.Camera.StickTurn * dt
			end
		end
		if Controls.Throttle == 0 and Controls.Steer == 0 then
			Controls.Throttle, Controls.Steer = analog(stick)
		end

		if UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
			look += UserInputService:GetMouseDelta() * Config.Camera.MouseTurn
		else
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		end
		Controls.Look = look
		isFiring = isFiring or isButtonHeld or isMouseHeld or isDown(Enum.KeyCode.Space)
		for _, button in { Enum.KeyCode.ButtonR2, Enum.KeyCode.ButtonA } do
			isFiring = isFiring or UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, button)
		end
	else
		Controls.Tap = nil
	end

	Controls.IsFiring = isFiring
	Controls.JustPressed = isFiring and not wasFiring
	wasFiring = isFiring
end

return Controls
