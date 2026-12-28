--!strict

export type Pose = { Name: string, Joints: { [string]: Vector3 } }

local Figure = {}

Figure.Poses = {
	{
		Name = "HERO",
		Joints = {
			RightShoulder = Vector3.new(0, 0, 50),
			RightElbow = Vector3.new(0, 0, -105),
			LeftShoulder = Vector3.new(0, 0, -50),
			LeftElbow = Vector3.new(0, 0, 105),
			RightHip = Vector3.new(0, 0, 12),
			LeftHip = Vector3.new(0, 0, -12),
		},
	},
	{
		Name = "THINK",
		Joints = {
			RightShoulder = Vector3.new(50, 0, -12),
			RightElbow = Vector3.new(95, 0, -12),
			LeftShoulder = Vector3.new(35, 0, 15),
			LeftElbow = Vector3.new(55, 0, 40),
			Neck = Vector3.new(-15, 0, 0),
			LeftHip = Vector3.new(18, 0, 0),
			LeftKnee = Vector3.new(-18, 0, 0),
		},
	},
	{
		Name = "POINT",
		Joints = {
			RightShoulder = Vector3.new(95, 0, 10),
			LeftShoulder = Vector3.new(0, 0, -50),
			LeftElbow = Vector3.new(0, 0, 105),
			RightHip = Vector3.new(24, 0, 0),
			RightKnee = Vector3.new(-18, 0, 0),
			LeftHip = Vector3.new(-20, 0, 0),
			Neck = Vector3.new(6, 0, 0),
		},
	},
	{
		Name = "DANCE",
		Joints = {
			RightShoulder = Vector3.new(0, 0, 145),
			RightElbow = Vector3.new(0, 0, 55),
			LeftShoulder = Vector3.new(0, 0, -145),
			LeftElbow = Vector3.new(0, 0, -55),
			RightHip = Vector3.new(15, 0, 40),
			RightKnee = Vector3.new(-75, 0, 0),
			Waist = Vector3.new(0, 0, 5),
		},
	},
} :: { Pose }

local sizes: { [string]: Vector3 } = {
	Torso = Vector3.new(2, 2, 1),
	Head = Vector3.new(1.2, 1.2, 1.2),
	UpperArm = Vector3.new(0.9, 1.15, 0.9),
	LowerArm = Vector3.new(0.8, 1.15, 0.8),
	UpperLeg = Vector3.new(0.95, 1.15, 0.95),
	LowerLeg = Vector3.new(0.9, 1.15, 0.9),
}

local function angles(value: Vector3?): CFrame
	if not value then
		return CFrame.new()
	end
	return CFrame.Angles(math.rad(value.X), math.rad(value.Y), math.rad(value.Z))
end

function Figure.Frames(poseIndex: number): { { Name: string, Size: Vector3, Frame: CFrame } }
	local joints = Figure.Poses[poseIndex].Joints
	local result: { { Name: string, Size: Vector3, Frame: CFrame } } = {}
	local function add(name: string, kind: string, frame: CFrame)
		table.insert(result, { Name = name, Size = sizes[kind], Frame = frame })
	end
	local waist = angles(joints.Waist)
	add("Torso", "Torso", waist * CFrame.new(0, 1, 0))
	add("Head", "Head", waist * CFrame.new(0, 2, 0) * angles(joints.Neck) * CFrame.new(0, 0.65, 0))
	for _, side in { "Left", "Right" } do
		local sign = if side == "Left" then -1 else 1
		local shoulder = waist * CFrame.new(1.45 * sign, 1.6, 0) * angles(joints[side .. "Shoulder"])
		add(side .. "UpperArm", "UpperArm", shoulder * CFrame.new(0, -0.4, 0))
		local elbow = shoulder * CFrame.new(0, -0.9, 0) * angles(joints[side .. "Elbow"])
		add(side .. "LowerArm", "LowerArm", elbow * CFrame.new(0, -0.5, 0))
		local hip = CFrame.new(0.52 * sign, 0, 0) * angles(joints[side .. "Hip"])
		add(side .. "UpperLeg", "UpperLeg", hip * CFrame.new(0, -0.5, 0))
		local knee = hip * CFrame.new(0, -1, 0) * angles(joints[side .. "Knee"])
		add(side .. "LowerLeg", "LowerLeg", knee * CFrame.new(0, -0.5, 0))
	end
	local lowest = 0
	for _, entry in result do
		for _, x in { -0.5, 0.5 } do
			for _, z in { -0.5, 0.5 } do
				local corner = entry.Frame
					* Vector3.new(entry.Size.X * x, -entry.Size.Y / 2, entry.Size.Z * z)
				lowest = math.min(lowest, corner.Y)
			end
		end
	end
	for _, entry in result do
		entry.Frame = CFrame.new(0, -lowest, 0) * entry.Frame
	end
	return result
end

function Figure.Build(poseIndex: number, color: Color3): Model
	local model = Instance.new("Model")
	model.Name = "Statue"
	local base = Instance.new("Part")
	base.Name = "Base"
	base.Size = Vector3.new(0.2, 0.2, 0.2)
	base.Transparency = 1
	base.Anchored = true
	base.CanCollide = false
	base.CanQuery = false
	base.CanTouch = false
	base.CFrame = CFrame.new()
	base.Parent = model
	model.PrimaryPart = base
	for _, entry in Figure.Frames(poseIndex) do
		local part = Instance.new("Part")
		part.Name = entry.Name
		part.Size = entry.Size
		part.CFrame = entry.Frame
		part.Color = color
		part.Material = Enum.Material.Marble
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Parent = model
	end
	return model
end

return Figure
