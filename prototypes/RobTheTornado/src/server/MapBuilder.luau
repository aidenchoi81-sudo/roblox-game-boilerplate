--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Blocks = require(Shared:WaitForChild("Blocks"))
local Config = require(Shared:WaitForChild("Config"))

local MapBuilder = {}

local obstacles = {
	{ Vector3.new(-120, 0, -210), Vector3.new(26, 18, 34) },
	{ Vector3.new(95, 0, -270), Vector3.new(20, 12, 20) },
	{ Vector3.new(-45, 0, -390), Vector3.new(14, 8, 30) },
	{ Vector3.new(170, 0, -430), Vector3.new(30, 20, 26) },
	{ Vector3.new(-230, 0, -520), Vector3.new(24, 14, 24) },
	{ Vector3.new(60, 0, -540), Vector3.new(30, 6, 10) },
}

local function solid(parent: Instance, name: string, size: Vector3, at: CFrame, color: Color3): BasePart
	local part = Blocks.Part({ Size = size, At = at, Color = color })
	part.Name = name
	part.CanCollide = true
	part.CanQuery = true
	part.Parent = parent
	return part
end

local function sign(parent: Instance, text: string, at: CFrame)
	local board = solid(parent, "Sign", Vector3.new(40, 9, 1), at, Color3.fromRGB(52, 56, 64))
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local surface = Instance.new("SurfaceGui")
		surface.Face = face
		surface.CanvasSize = Vector2.new(800, 180)
		surface.LightInfluence = 0
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy)
		label.TextScaled = true
		label.TextColor3 = Color3.fromRGB(255, 212, 84)
		label.Text = text
		label.Parent = surface
		surface.Parent = board
	end
end

local wood = Color3.fromRGB(150, 104, 62)
local darkWood = Color3.fromRGB(112, 76, 46)

local function plank(parent: Instance, name: string, size: Vector3, at: CFrame, color: Color3): BasePart
	local part = Blocks.Part({ Size = size, At = at, Color = color, Material = Enum.Material.WoodPlanks })
	part.Name = name
	part.Parent = parent
	return part
end

local function fenceRun(parent: Instance, from: Vector3, to: Vector3)
	local length = (to - from).Magnitude
	local middle = from:Lerp(to, 0.5)
	local isAlongX = math.abs(to.X - from.X) > math.abs(to.Z - from.Z)
	local function sized(height: number, thickness: number): Vector3
		return if isAlongX
			then Vector3.new(length, height, thickness)
			else Vector3.new(thickness, height, length)
	end
	for _, height in { 1.5, 3.3, 5.1 } do
		plank(parent, "Rail", sized(0.9, 0.5), CFrame.new(middle + Vector3.new(0, height, 0)), wood)
	end
	local spans = math.max(math.round(length / 9), 1)
	for index = 0, spans do
		local at = from:Lerp(to, index / spans)
		plank(parent, "Post", Vector3.new(1.2, 6.6, 1.2), CFrame.new(at + Vector3.new(0, 3.3, 0)), darkWood)
	end
	local wall = solid(parent, "FenceWall", sized(7, 1), CFrame.new(middle + Vector3.new(0, 3.5, 0)), wood)
	wall.Transparency = 1
end

local function buildPen(parent: Instance)
	local pen = Config.Map.Pen
	local folder = Instance.new("Folder")
	folder.Name = "Pen"
	folder.Parent = parent
	local half, gate = pen.HalfWidth, pen.GateWidth / 2 + 0.1
	fenceRun(folder, Vector3.new(-half, 0, pen.Front), Vector3.new(-gate, 0, pen.Front))
	fenceRun(folder, Vector3.new(gate, 0, pen.Front), Vector3.new(half, 0, pen.Front))
	fenceRun(folder, Vector3.new(-half, 0, pen.Back), Vector3.new(half, 0, pen.Back))
	fenceRun(folder, Vector3.new(-half, 0, pen.Front), Vector3.new(-half, 0, pen.Back))
	fenceRun(folder, Vector3.new(half, 0, pen.Front), Vector3.new(half, 0, pen.Back))

	for _, side in { -1, 1 } do
		local at = CFrame.new(side * gate, 5.5, pen.Front)
		plank(folder, "GatePost", Vector3.new(1.6, 11, 1.6), at, darkWood)
	end
	local beam = Vector3.new(gate * 2 + 4, 1.2, 1.4)
	plank(folder, "GateBeam", beam, CFrame.new(0, 11, pen.Front), darkWood)

	local leafWidth = pen.GateWidth / 2 - 0.1
	for _, side in { -1, 1 } do
		local leaf = Instance.new("Folder")
		leaf.Name = if side < 0 then "LeftLeaf" else "RightLeaf"
		leaf.Parent = folder
		local x = side * (leafWidth / 2 + 0.1)
		for _, height in { 1.5, 3.3, 5.1 } do
			local at = CFrame.new(x, height, pen.Front)
			plank(leaf, "Rail", Vector3.new(leafWidth, 0.8, 0.4), at, wood)
		end
		local brace = CFrame.new(x, 3.3, pen.Front) * CFrame.Angles(0, 0, side * math.atan2(3.6, leafWidth))
		plank(leaf, "Brace", Vector3.new(math.sqrt(leafWidth ^ 2 + 3.6 ^ 2), 0.6, 0.35), brace, darkWood)
	end
end

function MapBuilder.Build(): Folder
	local map = Config.Map
	local folder = Instance.new("Folder")
	folder.Name = "Map"

	local depth = map.Near - map.Far
	local centre = (map.Near + map.Far) / 2
	local width = map.HalfWidth * 2
	local grass = Color3.fromRGB(150, 156, 146)
	solid(folder, "Ground", Vector3.new(width + 600, 8, depth + 600), CFrame.new(0, -4, centre), grass)
	for index = 1, 18 do
		local z = -60 - index * 60
		local stripe = Blocks.Part({
			Size = Vector3.new(5, 0.2, 24),
			At = CFrame.new(0, 0.1, z),
			Color = Color3.fromRGB(196, 198, 190),
		})
		stripe.Parent = folder
	end

	local fence = Color3.fromRGB(110, 114, 118)
	for _, side in { -1, 1 } do
		local at = CFrame.new(side * (map.HalfWidth + 2), 8, centre)
		solid(folder, "Fence", Vector3.new(4, 16, depth), at, fence)
	end
	solid(folder, "Fence", Vector3.new(width, 16, 4), CFrame.new(0, 8, map.Near + 2), fence)
	solid(folder, "Fence", Vector3.new(width, 16, 4), CFrame.new(0, 8, map.Far - 2), fence)

	local block = Color3.fromRGB(128, 132, 138)
	for _, obstacle in obstacles do
		local position, size = obstacle[1], obstacle[2]
		solid(folder, "Block", size, CFrame.new(position + Vector3.new(0, size.Y / 2, 0)), block)
	end

	local yard = Blocks.Part({
		Size = Vector3.new(0.3, map.YardRadius * 2, map.YardRadius * 2),
		At = CFrame.new(0, 0.12, 0) * CFrame.Angles(0, 0, math.pi / 2),
		Color = Color3.fromRGB(92, 196, 122),
		Shape = "Cylinder",
	})
	yard.Name = "Yard"
	yard.Parent = folder

	local pad = Vector3.new(
		map.DisplayColumns * map.DisplaySpacing + 4,
		0.4,
		map.DisplayRows * map.DisplaySpacing + 4
	)
	local padAt = Vector3.new(0, 0.2, map.DisplayStart.Z + (map.DisplayRows - 1) * map.DisplaySpacing / 2)
	local display = Blocks.Part({ Size = pad, At = CFrame.new(padAt), Color = Color3.fromRGB(206, 196, 160) })
	display.Name = "Display"
	display.Parent = folder
	buildPen(folder)

	for _, side in { -1, 1 } do
		local at = CFrame.new(side * 24, 11, -34)
		solid(folder, "GatePost", Vector3.new(3, 22, 3), at, Color3.fromRGB(92, 196, 122))
	end
	sign(folder, "THE YARD", CFrame.new(0, 24, -34))

	local beacon = Blocks.Part({
		Size = Vector3.new(260, 5, 5),
		At = CFrame.new(0, 130, 112) * CFrame.Angles(0, 0, math.pi / 2),
		Color = Color3.fromRGB(120, 255, 150),
		Shape = "Cylinder",
		Material = Enum.Material.Neon,
	})
	beacon.Name = "Beacon"
	beacon.Parent = folder

	local spawnPad = Instance.new("SpawnLocation")
	spawnPad.Size = Vector3.new(8, 0.4, 8)
	spawnPad.Color = Color3.fromRGB(206, 210, 216)
	spawnPad.Anchored = true
	spawnPad.CanCollide = false
	spawnPad.Neutral = true
	spawnPad.Duration = 0
	local spawnAt = map.PlayerSpawn
	spawnPad.CFrame = CFrame.lookAt(Vector3.new(spawnAt.X, 0.3, spawnAt.Z), Vector3.new(0, 0.3, -30))
	spawnPad.Parent = folder

	folder.Parent = workspace
	return folder
end

return MapBuilder
