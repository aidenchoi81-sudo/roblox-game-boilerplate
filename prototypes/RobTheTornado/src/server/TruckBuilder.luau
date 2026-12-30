--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Blocks = require(Shared:WaitForChild("Blocks"))
local Config = require(Shared:WaitForChild("Config"))

export type Truck = {
	Model: Model,
	Root: Part,
	Seats: { Seat },
	Prompts: { [Seat]: ProximityPrompt },
}

local TruckBuilder = {}

local body = Color3.fromRGB(232, 122, 62)
local trim = Color3.fromRGB(58, 62, 70)
local tyre = Color3.fromRGB(34, 34, 38)

local panels: { Blocks.Piece } = {
	{ Size = Vector3.new(9, 1.2, 21), At = CFrame.new(0, 0.2, 0), Color = trim },
	{ Size = Vector3.new(9, 2.6, 5), At = CFrame.new(0, 2, -8.4), Color = body },
	{ Size = Vector3.new(7, 1.2, 0.4), At = CFrame.new(0, 1.8, -11), Color = Color3.fromRGB(255, 244, 190) },
	{
		Size = Vector3.new(9, 2.4, 0.4),
		At = CFrame.new(0, 4.4, -6) * CFrame.Angles(-0.3, 0, 0),
		Color = Color3.fromRGB(170, 210, 230),
		Transparency = 0.5,
	},
	{ Size = Vector3.new(0.6, 2.4, 5), At = CFrame.new(-4.4, 2, -3.6), Color = body },
	{ Size = Vector3.new(0.6, 2.4, 5), At = CFrame.new(4.4, 2, -3.6), Color = body },
	{ Size = Vector3.new(9.4, 3.4, 2.6), At = CFrame.new(0, 2.4, 0), Color = body },
	{ Size = Vector3.new(9.4, 0.5, 9.6), At = CFrame.new(0, 1.8, 6.2), Color = trim },
	{ Size = Vector3.new(0.5, 1.6, 9.6), At = CFrame.new(-4.5, 2.8, 6.2), Color = body },
	{ Size = Vector3.new(0.5, 1.6, 9.6), At = CFrame.new(4.5, 2.8, 6.2), Color = body },
	{ Size = Vector3.new(9.4, 1.6, 0.5), At = CFrame.new(0, 2.8, 10.8), Color = body },
	{ Size = Vector3.new(0.6, 5, 0.6), At = CFrame.new(0, 6.2, -2), Color = trim },
	{ Size = Vector3.new(0.8, 0.8, 3), At = CFrame.new(0, 9, -3), Color = Color3.fromRGB(255, 212, 84) },
	{ Size = Vector3.new(1.4, 3.6, 3.6), At = CFrame.new(-4.8, -0.2, -7), Color = tyre, Shape = "Cylinder" },
	{ Size = Vector3.new(1.4, 3.6, 3.6), At = CFrame.new(4.8, -0.2, -7), Color = tyre, Shape = "Cylinder" },
	{ Size = Vector3.new(1.4, 3.6, 3.6), At = CFrame.new(-4.8, -0.2, 7), Color = tyre, Shape = "Cylinder" },
	{ Size = Vector3.new(1.4, 3.6, 3.6), At = CFrame.new(4.8, -0.2, 7), Color = tyre, Shape = "Cylinder" },
}

TruckBuilder.Panels = panels

local seatPlans = {
	{ Name = "Driver", At = CFrame.new(-1.6, 1.6, -3.6), Muzzle = 1 },
	{ Name = "Shooter1", At = CFrame.new(-3.2, 4.4, 0), Muzzle = 2 },
	{ Name = "Shooter2", At = CFrame.new(3.2, 4.4, 0), Muzzle = 3 },
	{ Name = "Shooter3", At = CFrame.new(0, 4.4, 0), Muzzle = 4 },
}

local function attach(part: BasePart, root: BasePart, at: CFrame, model: Model)
	part.CFrame = root.CFrame * at
	part.Massless = true
	part.Parent = model
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = part
	weld.Parent = part
	part.Anchored = false
end

function TruckBuilder.Build(): Truck
	local model = Instance.new("Model")
	model.Name = "Truck"

	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Config.Truck.Size
	root.Transparency = 1
	root.CanCollide = true
	root.Anchored = true
	root.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0, 0, 100, 100)
	root.CollisionGroup = "Truck"
	root.CFrame = Config.Map.TruckSpawn
	root.Parent = model
	model.PrimaryPart = root

	for _, panel in panels do
		attach(Blocks.Part(panel), root, panel.At, model)
	end

	local seats: { Seat } = {}
	local prompts: { [Seat]: ProximityPrompt } = {}
	for _, plan in seatPlans do
		local seat = Instance.new("Seat")
		seat.Name = plan.Name
		seat.Size = Vector3.new(2, 0.6, 2)
		seat.Color = trim
		seat.TopSurface = Enum.SurfaceType.Smooth
		seat.CanCollide = false
		seat.CanTouch = false
		seat.CanQuery = false
		seat:SetAttribute("Muzzle", plan.Muzzle)
		attach(seat, root, plan.At, model)
		table.insert(seats, seat)

		local isDriver = plan.Name == "Driver"
		if isDriver or plan.Name == "Shooter1" then
			local holder = Instance.new("Attachment")
			holder.Position = if isDriver then Vector3.new(5, 1, -5) else Vector3.new(5, 1, 7)
			holder.Parent = root
			local prompt = Instance.new("ProximityPrompt")
			prompt.ActionText = if isDriver then "Drive" else "Ride and shoot"
			prompt.ObjectText = ""
			prompt.KeyboardKeyCode = if isDriver then Enum.KeyCode.E else Enum.KeyCode.F
			prompt.GamepadKeyCode = if isDriver then Enum.KeyCode.ButtonX else Enum.KeyCode.ButtonY
			prompt.HoldDuration = 0
			prompt.MaxActivationDistance = 18
			prompt.RequiresLineOfSight = false
			prompt.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
			prompt.Parent = holder
			prompts[seat] = prompt
		end
	end

	local centre = Instance.new("Attachment")
	centre.Name = "Centre"
	centre.Parent = root

	local push = Instance.new("LinearVelocity")
	push.Name = "Push"
	push.Attachment0 = centre
	push.RelativeTo = Enum.ActuatorRelativeTo.World
	push.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	push.PrimaryTangentAxis = Vector3.xAxis
	push.SecondaryTangentAxis = Vector3.zAxis
	push.PlaneVelocity = Vector2.zero
	push.MaxForce = 400000
	push.Parent = root

	local upright = Instance.new("AlignOrientation")
	upright.Name = "Upright"
	upright.Mode = Enum.OrientationAlignmentMode.OneAttachment
	upright.Attachment0 = centre
	upright.CFrame = Config.Map.TruckSpawn.Rotation
	upright.MaxTorque = 10000000
	upright.Responsiveness = 60
	upright.Parent = root

	model.Parent = workspace
	root.Anchored = false
	return { Model = model, Root = root, Seats = seats, Prompts = prompts }
end

return TruckBuilder
