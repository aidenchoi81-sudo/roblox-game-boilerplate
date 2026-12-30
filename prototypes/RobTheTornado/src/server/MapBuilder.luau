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
