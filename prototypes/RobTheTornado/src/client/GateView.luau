--!strict

local Players = game:GetService("Players")

local Config =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config")) :: any
local Sounds = require(script.Parent:WaitForChild("Sounds"))

type Leaf = { Side: number, Hinge: CFrame, Parts: { [BasePart]: CFrame } }

local GateView = {}

local leaves: { Leaf } = {}
local swing = 0
local isOpen = false
local pen = Config.Map.Pen
local centre = Vector3.new(0, 0, pen.Front)
local openAngle = math.rad(100)

function GateView.Start()
	local folder = workspace:WaitForChild("Map"):WaitForChild("Pen")
	for _, side in { -1, 1 } do
		local source = folder:WaitForChild(if side < 0 then "LeftLeaf" else "RightLeaf")
		local hinge = CFrame.new(side * pen.GateWidth / 2, 0, pen.Front)
		local parts: { [BasePart]: CFrame } = {}
		for _, part in source:GetChildren() do
			if part:IsA("BasePart") then
				parts[part] = hinge:ToObjectSpace(part.CFrame)
			end
		end
		table.insert(leaves, { Side = side, Hinge = hinge, Parts = parts })
	end
end

local function isSomeoneNear(): boolean
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if humanoid and root and root:IsA("BasePart") and not humanoid.SeatPart then
			local offset = root.Position - centre
			if Vector3.new(offset.X, 0, offset.Z).Magnitude < pen.GateOpensAt then
				return true
			end
		end
	end
	return false
end

function GateView.Step(dt: number)
	local shouldOpen = isSomeoneNear()
	if shouldOpen ~= isOpen then
		isOpen = shouldOpen
		Sounds.Play("Click", 0.6)
	end
	local goal = if isOpen then 1 else 0
	if math.abs(goal - swing) < 0.002 then
		return
	end
	swing += (goal - swing) * (1 - math.exp(-7 * dt))
	for _, leaf in leaves do
		local frame = leaf.Hinge * CFrame.Angles(0, leaf.Side * swing * openAngle, 0)
		for part, offset in leaf.Parts do
			part.CFrame = frame * offset
		end
	end
end

return GateView
