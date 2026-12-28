--!strict

local Blocks = {}

export type Piece = {
	Size: Vector3,
	At: CFrame,
	Color: Color3,
	Shape: string?,
	Transparency: number?,
	Material: Enum.Material?,
}

local white = Color3.fromRGB(236, 234, 228)
local dark = Color3.fromRGB(48, 48, 54)
local steel = Color3.fromRGB(120, 130, 142)
local brass = Color3.fromRGB(226, 180, 70)
local plank = Color3.fromRGB(176, 104, 78)
local roof = Color3.fromRGB(88, 80, 84)

local pieces: { [string]: { Piece } } = {
	Cow = {
		{ Size = Vector3.new(3.6, 3.2, 6), At = CFrame.new(0, 0.6, 0), Color = white },
		{ Size = Vector3.new(2.2, 2.2, 2.2), At = CFrame.new(0, 1.8, -3.8), Color = white },
		{
			Size = Vector3.new(1.6, 1, 0.8),
			At = CFrame.new(0, 1.3, -5.1),
			Color = Color3.fromRGB(232, 160, 160),
		},
		{ Size = Vector3.new(3.7, 1.8, 2), At = CFrame.new(0, 1.4, 1), Color = dark },
		{ Size = Vector3.new(0.9, 2, 0.9), At = CFrame.new(-1.2, -1.9, -2.2), Color = dark },
		{ Size = Vector3.new(0.9, 2, 0.9), At = CFrame.new(1.2, -1.9, -2.2), Color = dark },
		{ Size = Vector3.new(0.9, 2, 0.9), At = CFrame.new(-1.2, -1.9, 2.2), Color = dark },
		{ Size = Vector3.new(0.9, 2, 0.9), At = CFrame.new(1.2, -1.9, 2.2), Color = dark },
	},
	Safe = {
		{ Size = Vector3.new(4.6, 5, 4.4), At = CFrame.new(), Color = steel, Material = Enum.Material.Metal },
		{ Size = Vector3.new(3.8, 4.2, 0.3), At = CFrame.new(0, 0, -2.3), Color = dark },
		{
			Size = Vector3.new(0.5, 1.5, 1.5),
			At = CFrame.new(0.5, 0, -2.6) * CFrame.Angles(0, math.pi / 2, 0),
			Color = brass,
			Shape = "Cylinder",
		},
		{ Size = Vector3.new(0.4, 1.4, 0.4), At = CFrame.new(-1.2, 0, -2.6), Color = brass },
	},
	Shed = {
		{ Size = Vector3.new(8, 6, 8), At = CFrame.new(0, -1, 0), Color = plank },
		{ Size = Vector3.new(9, 3, 4.6), At = CFrame.new(0, 3.5, -2.3), Color = roof, Shape = "Wedge" },
		{
			Size = Vector3.new(9, 3, 4.6),
			At = CFrame.new(0, 3.5, 2.3) * CFrame.Angles(0, math.pi, 0),
			Color = roof,
			Shape = "Wedge",
		},
		{ Size = Vector3.new(3, 4.4, 0.3), At = CFrame.new(0, -1.8, -4.1), Color = dark },
	},
}

function Blocks.Part(piece: Piece): BasePart
	local part: BasePart
	if piece.Shape == "Wedge" then
		part = Instance.new("WedgePart")
	else
		local block = Instance.new("Part")
		if piece.Shape == "Cylinder" then
			block.Shape = Enum.PartType.Cylinder
		elseif piece.Shape == "Ball" then
			block.Shape = Enum.PartType.Ball
		end
		part = block
	end
	part.Size = piece.Size
	part.Color = piece.Color
	part.Material = piece.Material or Enum.Material.SmoothPlastic
	part.Transparency = piece.Transparency or 0
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.CFrame = piece.At
	return part
end

function Blocks.Loot(kindName: string): Model
	local model = Instance.new("Model")
	model.Name = kindName
	for index, piece in pieces[kindName] do
		local part = Blocks.Part(piece)
		part.Parent = model
		if index == 1 then
			model.PrimaryPart = part
		end
	end
	return model
end

return Blocks
