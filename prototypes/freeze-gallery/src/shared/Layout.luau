--!strict

export type Wall = { X: number, Z: number, Width: number, Depth: number }
export type Plinth = { Position: Vector3, Yaw: number }
export type Painting = { Position: Vector3, Normal: Vector3, Color: Color3 }

local Layout = {}

Layout.HalfWidth = 48
Layout.HalfDepth = 36
Layout.WallHeight = 14
Layout.PlinthSize = 5
Layout.PlinthHeight = 1.6
Layout.ExitRadius = 7

Layout.Partitions = {
	{ X = -16, Z = -6, Width = 2, Depth = 28 },
	{ X = 16, Z = 6, Width = 2, Depth = 28 },
} :: { Wall }

local function plinth(x: number, z: number, yaw: number): Plinth
	return { Position = Vector3.new(x, 0, z), Yaw = yaw }
end

Layout.Plinths = {
	plinth(-32, -20, 180),
	plinth(-38, -4, 270),
	plinth(-26, 6, 90),
	plinth(-34, 20, 0),
	plinth(-6, -22, 180),
	plinth(6, -10, 90),
	plinth(-6, 6, 270),
	plinth(6, 22, 0),
	plinth(34, -20, 180),
	plinth(26, -6, 270),
	plinth(38, 4, 90),
	plinth(32, 20, 0),
}

local function painting(x: number, z: number, normalX: number, normalZ: number, hue: number): Painting
	return {
		Position = Vector3.new(x, 5, z),
		Normal = Vector3.new(normalX, 0, normalZ),
		Color = Color3.fromHSV(hue, 0.6, 0.95),
	}
end

Layout.Paintings = {
	painting(-28, -35.8, 0, 1, 0.02),
	painting(4, -35.8, 0, 1, 0.1),
	painting(28, 35.8, 0, -1, 0.18),
	painting(-4, 35.8, 0, -1, 0.3),
	painting(-47.8, -14, 1, 0, 0.42),
	painting(-47.8, 6, 1, 0, 0.5),
	painting(47.8, 14, -1, 0, 0.58),
	painting(47.8, -6, -1, 0, 0.68),
	painting(-14.8, -6, 1, 0, 0.78),
	painting(14.8, 6, -1, 0, 0.88),
}

Layout.Exits = { Vector3.new(-43, 0, 31), Vector3.new(43, 0, -31) }
Layout.GuardSpawn = Vector3.new(0, 0, -3)
Layout.PenCenter = Vector3.new(0, 0, -58)

Layout.Patrol = {
	Vector3.new(-32, 0, -28),
	Vector3.new(-32, 0, 0),
	Vector3.new(-26, 0, 27),
	Vector3.new(0, 0, 28),
	Vector3.new(0, 0, 0),
	Vector3.new(0, 0, -28),
	Vector3.new(26, 0, -27),
	Vector3.new(32, 0, 0),
	Vector3.new(32, 0, 28),
}

function Layout.PlinthFrame(index: number): CFrame
	local entry = Layout.Plinths[index]
	return CFrame.new(entry.Position + Vector3.new(0, Layout.PlinthHeight, 0))
		* CFrame.Angles(0, math.rad(entry.Yaw), 0)
end

function Layout.PlinthApproach(index: number): Vector3
	local entry = Layout.Plinths[index]
	local look = (CFrame.Angles(0, math.rad(entry.Yaw), 0)).LookVector
	return entry.Position + look * (Layout.PlinthSize / 2 + 2.5)
end

function Layout.PaintingApproach(index: number): Vector3
	local entry = Layout.Paintings[index]
	return Vector3.new(entry.Position.X, 0, entry.Position.Z) + entry.Normal * 4
end

return Layout
