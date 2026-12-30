--!strict

local TweenService = game:GetService("TweenService")

local Kit = {}

Kit.Ink = Color3.fromRGB(24, 25, 34)
Kit.Paper = Color3.fromRGB(245, 245, 248)
Kit.Green = Color3.fromRGB(70, 205, 120)
Kit.Red = Color3.fromRGB(235, 80, 85)
Kit.Gold = Color3.fromRGB(255, 205, 80)
Kit.Blue = Color3.fromRGB(90, 150, 255)
Kit.Faded = Color3.fromRGB(110, 112, 125)
Kit.Font = Font.fromName("FredokaOne")

function Kit.Corner(parent: Instance, scale: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(scale, 0)
	corner.Parent = parent
end

function Kit.Outline(parent: Instance, thickness: number, color: Color3?): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = color or Kit.Ink
	stroke.Thickness = thickness
	stroke.ApplyStrokeMode = if parent:IsA("TextLabel")
		then Enum.ApplyStrokeMode.Contextual
		else Enum.ApplyStrokeMode.Border
	stroke.Parent = parent
	return stroke
end

function Kit.Frame(parent: Instance, size: UDim2, position: UDim2, anchor: Vector2, color: Color3): Frame
	local frame = Instance.new("Frame")
	frame.Size = size
	frame.Position = position
	frame.AnchorPoint = anchor
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.Parent = parent
	return frame
end

function Kit.Label(
	parent: Instance,
	size: UDim2,
	position: UDim2,
	anchor: Vector2,
	textSize: number
): TextLabel
	local label = Instance.new("TextLabel")
	label.Size = size
	label.Position = position
	label.AnchorPoint = anchor
	label.BackgroundTransparency = 1
	label.FontFace = Kit.Font
	label.TextSize = textSize
	label.TextColor3 = Kit.Paper
	label.Text = ""
	label.TextWrapped = true
	label.Parent = parent
	Kit.Outline(label, 2.5)
	return label
end

function Kit.Button(
	parent: Instance,
	size: UDim2,
	position: UDim2,
	anchor: Vector2,
	color: Color3
): TextButton
	local button = Instance.new("TextButton")
	button.Size = size
	button.Position = position
	button.AnchorPoint = anchor
	button.BackgroundColor3 = color
	button.AutoButtonColor = true
	button.Text = ""
	button.Parent = parent
	Kit.Corner(button, 0.2)
	Kit.Outline(button, 3)
	return button
end

function Kit.Screen(name: string, order: number): ScreenGui
	local screen = Instance.new("ScreenGui")
	screen.Name = name
	screen.ResetOnSpawn = false
	screen.DisplayOrder = order
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	return screen
end

function Kit.Punch(target: GuiObject, amount: number)
	local existing = target:FindFirstChildOfClass("UIScale")
	local scale = existing or Instance.new("UIScale")
	scale.Parent = target
	scale.Scale = amount
	TweenService
		:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
end

return Kit
