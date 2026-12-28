--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Figure = require(Shared.Figure)
local Layout = require(Shared.Layout)
local Sight = require(Shared.Sight)
local Kit = require(script.Parent.Kit)
local Session = require(script.Parent.Session)

local Actions = {}

type Target = { Kind: string, Id: number, Adornee: Instance }

local poseKeys: { [Enum.KeyCode]: number } = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4,
	[Enum.KeyCode.DPadLeft] = 1,
	[Enum.KeyCode.DPadUp] = 2,
	[Enum.KeyCode.DPadRight] = 3,
	[Enum.KeyCode.DPadDown] = 4,
}
local gamepadHints = { "Left", "Up", "Right", "Down" }

local target: Target? = nil

local function nearestPlinth(position: Vector3): Target?
	local best: Target?, bestDistance = nil, Config.Thief.PoseRange
	for _, part in Session.Gallery:GetChildren() do
		local index = part:GetAttribute("PlinthIndex") :: number?
		if index and part:IsA("BasePart") and part:GetAttribute("IsOccupied") == false then
			local distance = Sight.Distance(position, part.Position)
			if distance <= bestDistance then
				best, bestDistance = { Kind = "Pose", Id = index, Adornee = part }, distance
			end
		end
	end
	return best
end

local function bestSuspect(root: BasePart): Target?
	local best: Target?, bestScore = nil, math.huge
	local position, facing = root.Position, root.CFrame.LookVector
	local function consider(kind: string, id: number, adornee: Instance, at: Vector3)
		local distance = Sight.Distance(position, at)
		if
			distance > Config.Guard.AccuseRange
			or not Sight.IsWithinCone(position, facing, at, Config.Guard.AccuseHalfAngle)
			or not Sight.IsClear(position, at)
		then
			return
		end
		local offset = Sight.Flat(at) - Sight.Flat(position)
		local alignment = if offset.Magnitude > 0.5 then offset.Unit:Dot(Sight.Flat(facing).Unit) else 1
		local score = distance * (2 - alignment) - (if kind == "AccuseRunner" then 6 else 0)
		if score < bestScore then
			best, bestScore = { Kind = kind, Id = id, Adornee = adornee }, score
		end
	end
	if (Session.State:GetAttribute("Accusations") :: number? or 0) > 0 then
		for _, statue in Session.Statues:GetChildren() do
			local index = statue:GetAttribute("PlinthIndex") :: number?
			if index then
				consider("AccuseStatue", index, statue, Layout.Plinths[index].Position)
			end
		end
	end
	for _, body in Session.Bodies("Thief") do
		local bodyRoot = body:FindFirstChild("HumanoidRootPart")
		local id = body:GetAttribute("ActorId") :: number?
		if id and body:GetAttribute("Status") == "Free" and bodyRoot and bodyRoot:IsA("BasePart") then
			consider("AccuseRunner", id, body, bodyRoot.Position)
		end
	end
	return best
end

local function findTarget(): Target?
	local root = Session.Root()
	if not root or not Session.IsActive() then
		return nil
	end
	if Session.Role() == "Guard" then
		return if Session.Phase() == "Playing" then bestSuspect(root) else nil
	elseif Session.Role() == "Thief" and Session.Status() == "Free" then
		return nearestPlinth(root.Position)
	end
	return nil
end

local function pose(index: number)
	if target and target.Kind == "Pose" then
		Session.Request:FireServer("Pose", target.Id, index)
	end
end

local function accuse()
	if target and target.Kind ~= "Pose" then
		Session.Request:FireServer(target.Kind, target.Id)
	end
end

local function stepDown()
	if Session.Role() == "Thief" and Session.Status() == "Posed" then
		Session.Request:FireServer("StepDown")
	end
end

local function posePicture(parent: Instance, index: number)
	local viewport = Instance.new("ViewportFrame")
	viewport.Size = UDim2.fromScale(0.9, 0.78)
	viewport.Position = UDim2.fromScale(0.5, 0.05)
	viewport.AnchorPoint = Vector2.new(0.5, 0)
	viewport.BackgroundTransparency = 1
	viewport.Ambient = Color3.fromRGB(190, 190, 200)
	viewport.LightDirection = Vector3.new(-1, -1, 1)
	local figure = Figure.Build(index, Kit.Paper)
	figure.Parent = viewport
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	camera.CFrame = CFrame.lookAt(Vector3.new(4, 3.5, -11.5), Vector3.new(0, 2.9, 0))
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	viewport.Parent = parent
end

function Actions.Start(parent: Instance)
	local screen = Kit.Screen("Actions", 6)
	local poseButtons: { TextButton } = {}
	local poseHints: { TextLabel } = {}
	local anchor = Vector2.new(1, 1)
	for index, entry in Figure.Poses do
		local button = Kit.Button(screen, UDim2.fromOffset(80, 80), UDim2.fromScale(1, 1), anchor, Kit.Faded)
		posePicture(button, index)
		poseHints[index] =
			Kit.Label(button, UDim2.new(1, 0, 0, 18), UDim2.fromScale(0.5, 0.98), Vector2.new(0.5, 1), 15)
		poseHints[index].Text = entry.Name
		button.Activated:Connect(function()
			pose(index)
		end)
		poseButtons[index] = button
	end
	local function wideButton(color: Color3, callback: () -> ()): (TextButton, TextLabel)
		local button = Kit.Button(screen, UDim2.fromOffset(170, 90), UDim2.fromScale(1, 1), anchor, color)
		button.Activated:Connect(callback)
		local label =
			Kit.Label(button, UDim2.fromScale(1, 1), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), 24)
		return button, label
	end
	local accuseButton, accuseText = wideButton(Kit.Red, accuse)
	local downButton, downText = wideButton(Kit.Blue, stepDown)
	screen.Parent = parent

	local highlight = Instance.new("Highlight")
	highlight.FillTransparency = 0.8
	highlight.OutlineTransparency = 0
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Enabled = false
	highlight.Parent = Workspace

	local function arrange()
		local camera = Workspace.CurrentCamera
		local size = if camera then camera.ViewportSize else Vector2.new(1280, 720)
		local isTouch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		local isSmall = math.min(size.X, size.Y) <= 500
		local side = if isSmall then 68 else 92
		local gap = 8
		if isTouch then
			local right = if isSmall then 112 else 190
			for index, button in poseButtons do
				local column, line = (index - 1) % 2, (index - 1) // 2
				button.Size = UDim2.fromOffset(side, side)
				button.Position =
					UDim2.new(1, -right - (1 - column) * (side + gap), 1, -16 - (1 - line) * (side + gap))
			end
			for _, button in { accuseButton, downButton } do
				button.Size = UDim2.fromOffset(side * 2 + gap, side + 14)
				button.Position = UDim2.new(1, -right, 1, -24)
			end
		else
			for index, button in poseButtons do
				button.Size = UDim2.fromOffset(side, side)
				button.Position = UDim2.new(0.5, (index - 2) * (side + gap) - gap / 2, 1, -20)
			end
			for _, button in { accuseButton, downButton } do
				button.Size = UDim2.fromOffset(240, 70)
				button.Position = UDim2.new(0.5, 120, 1, -24)
			end
		end
	end

	local function update()
		arrange()
		target = findTarget()
		local current = target
		local input = UserInputService.PreferredInput
		local isPosing = current ~= nil and current.Kind == "Pose"
		for index, button in poseButtons do
			button.Visible = isPosing
			local name = Figure.Poses[index].Name
			poseHints[index].Text = if input == Enum.PreferredInput.Touch
				then name
				elseif input == Enum.PreferredInput.Gamepad then `D-pad {gamepadHints[index]}`
				else `{index}  {name}`
		end
		accuseButton.Visible = current ~= nil and not isPosing
		local isRunner = current ~= nil and current.Kind == "AccuseRunner"
		local prefix = if input == Enum.PreferredInput.Touch
			then ""
			elseif input == Enum.PreferredInput.Gamepad then "(X)  "
			else "[E]  "
		accuseText.Text = prefix .. (if isRunner then "GRAB!" else "ACCUSE!")
		local isPosed = Session.IsActive() and Session.Status() == "Posed" and Session.Role() == "Thief"
		downButton.Visible = isPosed
		downText.Text = if input == Enum.PreferredInput.Touch
			then "STEP DOWN"
			elseif input == Enum.PreferredInput.Gamepad then "(A)  STEP DOWN"
			else "[Space]  STEP DOWN"
		local adornee: Instance? = if current then current.Adornee else nil
		local color = if current and not isPosing then Kit.Red else Kit.Green
		if isPosed then
			local ownPlinth = Session.Player:GetAttribute("PlinthIndex")
			for _, statue in Session.Statues:GetChildren() do
				if statue:GetAttribute("PlinthIndex") == ownPlinth then
					adornee = statue
				end
			end
		end
		highlight.Adornee = adornee
		highlight.Enabled = adornee ~= nil
		highlight.FillColor = color
		highlight.OutlineColor = color
		for _, descendant in Session.Gallery:GetDescendants() do
			if descendant:IsA("ProximityPrompt") then
				descendant.Enabled = Session.IsActive()
					and Session.Role() == "Thief"
					and Session.Status() == "Free"
					and Session.Player:GetAttribute("Carrying") == nil
					and descendant:GetAttribute("IsAvailable") == true
			end
		end
	end

	UserInputService.InputBegan:Connect(function(input: InputObject, isTyping: boolean)
		if isTyping then
			return
		end
		local poseIndex = poseKeys[input.KeyCode]
		if poseIndex then
			pose(poseIndex)
		elseif input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.ButtonX then
			accuse()
		end
	end)
	UserInputService.JumpRequest:Connect(stepDown)
	task.spawn(function()
		while true do
			update()
			task.wait(0.1)
		end
	end)
end

return Actions
