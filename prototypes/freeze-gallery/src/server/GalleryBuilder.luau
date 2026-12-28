--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Layout = require(Shared.Layout)
local Types = require(script.Parent.Types)

local GalleryBuilder = {}

local floorColor = Color3.fromRGB(120, 122, 130)
local wallColor = Color3.fromRGB(176, 178, 188)
local plinthColor = Color3.fromRGB(92, 94, 104)
local exitColor = Color3.fromRGB(80, 220, 130)

local function block(name: string, size: Vector3, position: Vector3, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.Position = position
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function buildRoom(folder: Folder)
	local width, depth, height = Layout.HalfWidth * 2, Layout.HalfDepth * 2, Layout.WallHeight
	block("Floor", Vector3.new(width + 4, 2, depth + 4), Vector3.new(0, -1, 0), floorColor, folder)
	for _, side in { -1, 1 } do
		block(
			"SideWall",
			Vector3.new(2, height, depth + 4),
			Vector3.new(side * (Layout.HalfWidth + 1), height / 2, 0),
			wallColor,
			folder
		)
		block(
			"EndWall",
			Vector3.new(width, height, 2),
			Vector3.new(0, height / 2, side * (Layout.HalfDepth + 1)),
			wallColor,
			folder
		)
	end
	for _, wall in Layout.Partitions do
		block(
			"Partition",
			Vector3.new(wall.Width, height, wall.Depth),
			Vector3.new(wall.X, height / 2, wall.Z),
			wallColor,
			folder
		)
	end
end

local function buildExits(folder: Folder)
	for _, position in Layout.Exits do
		local pad = block(
			"Exit",
			Vector3.new(0.3, Layout.ExitRadius * 2, Layout.ExitRadius * 2),
			position + Vector3.new(0, 0.1, 0),
			exitColor,
			folder
		)
		pad.Shape = Enum.PartType.Cylinder
		pad.CFrame = CFrame.new(position + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.rad(90))
		pad.CanCollide = false
		pad.Material = Enum.Material.Neon
		pad.Transparency = 0.45
		local wallX = math.sign(position.X) * (Layout.HalfWidth - 0.2)
		local door =
			block("ExitDoor", Vector3.new(0.4, 9, 6), Vector3.new(wallX, 4.5, position.Z), exitColor, folder)
		door.Material = Enum.Material.Neon
	end
end

local function buildPen(folder: Folder)
	local position = Layout.PenCenter
	block("PenFloor", Vector3.new(24, 2, 14), position - Vector3.new(0, 1, 0), plinthColor, folder)
	for _, side in { -1, 1 } do
		local ends = block(
			"PenWall",
			Vector3.new(24, 16, 1),
			position + Vector3.new(0, 8, side * 7),
			wallColor,
			folder
		)
		ends.Transparency = 0.7
		local sides = block(
			"PenWall",
			Vector3.new(1, 16, 14),
			position + Vector3.new(side * 12, 8, 0),
			wallColor,
			folder
		)
		sides.Transparency = 0.7
	end
end

local function buildPlinths(folder: Folder): { Types.PlinthState }
	local plinths: { Types.PlinthState } = {}
	for index, entry in Layout.Plinths do
		local part = block(
			"Plinth",
			Vector3.new(Layout.PlinthSize, Layout.PlinthHeight, Layout.PlinthSize),
			entry.Position + Vector3.new(0, Layout.PlinthHeight / 2, 0),
			plinthColor,
			folder
		)
		part:SetAttribute("PlinthIndex", index)
		part:SetAttribute("IsOccupied", false)
		plinths[index] = { Part = part, PoseIndex = 1 }
	end
	return plinths
end

local function buildPaintings(folder: Folder): { Types.PaintingState }
	local paintings: { Types.PaintingState } = {}
	for index, entry in Layout.Paintings do
		local facing = CFrame.lookAlong(entry.Position, entry.Normal)
		local frame = block("Frame", Vector3.new(6, 4.6, 0.2), entry.Position, plinthColor, folder)
		frame.CFrame = facing
		frame.CanCollide = false
		local canvas = block("Canvas", Vector3.new(5.2, 3.8, 0.3), entry.Position, entry.Color, folder)
		canvas.CFrame = facing * CFrame.new(0, 0, -0.15)
		canvas.CanCollide = false
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "TakePrompt"
		prompt.ActionText = "Take"
		prompt.ObjectText = "Painting"
		prompt.HoldDuration = Config.Thief.StealSeconds
		prompt.MaxActivationDistance = Config.Thief.StealRange
		prompt.RequiresLineOfSight = false
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
		prompt.Enabled = false
		prompt:SetAttribute("PaintingIndex", index)
		prompt.Parent = canvas
		paintings[index] = { Canvas = canvas, Prompt = prompt, State = "Wall" }
	end
	return paintings
end

function GalleryBuilder.Build(): Types.Gallery
	local preview = Workspace:FindFirstChild("GalleryPreview")
	if preview then
		preview:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Gallery"
	buildRoom(folder)
	buildExits(folder)
	buildPen(folder)
	local plinths = buildPlinths(folder)
	local paintings = buildPaintings(folder)
	local statues = Instance.new("Folder")
	statues.Name = "Statues"
	statues.Parent = folder
	folder.Parent = Workspace
	return { Folder = folder, Statues = statues, Plinths = plinths, Paintings = paintings }
end

return GalleryBuilder
