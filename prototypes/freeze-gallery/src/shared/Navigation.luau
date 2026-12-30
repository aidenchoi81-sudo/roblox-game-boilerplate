--!strict

local Layout = require(script.Parent.Layout)
local Sight = require(script.Parent.Sight)

local Navigation = {}

local cellSize = 2
local clearance = 1.6
local columns = math.floor(Layout.HalfWidth * 2 / cellSize)
local rows = math.floor(Layout.HalfDepth * 2 / cellSize)
local maxCachedFields = 80

type Box = { X: number, Z: number, HalfWidth: number, HalfDepth: number }

local boxes: { Box } = {}
for _, wall in Layout.Partitions do
	table.insert(boxes, {
		X = wall.X,
		Z = wall.Z,
		HalfWidth = wall.Width / 2 + clearance,
		HalfDepth = wall.Depth / 2 + clearance,
	})
end
for _, plinth in Layout.Plinths do
	local half = Layout.PlinthSize / 2 + clearance
	table.insert(boxes, { X = plinth.Position.X, Z = plinth.Position.Z, HalfWidth = half, HalfDepth = half })
end

local function center(column: number, row: number): Vector3
	return Vector3.new(
		-Layout.HalfWidth + (column + 0.5) * cellSize,
		0,
		-Layout.HalfDepth + (row + 0.5) * cellSize
	)
end

local blocked: { [number]: boolean } = {}
for row = 0, rows - 1 do
	for column = 0, columns - 1 do
		local point = center(column, row)
		local isEdge = column == 0 or row == 0 or column == columns - 1 or row == rows - 1
		local isBlocked = isEdge
		for _, box in boxes do
			if math.abs(point.X - box.X) < box.HalfWidth and math.abs(point.Z - box.Z) < box.HalfDepth then
				isBlocked = true
				break
			end
		end
		blocked[row * columns + column] = isBlocked
	end
end

local function cellOf(position: Vector3): (number, number)
	local column = math.clamp(math.floor((position.X + Layout.HalfWidth) / cellSize), 0, columns - 1)
	local row = math.clamp(math.floor((position.Z + Layout.HalfDepth) / cellSize), 0, rows - 1)
	return column, row
end

local function openCell(position: Vector3): number
	local column, row = cellOf(position)
	local best, bestDistance = row * columns + column, math.huge
	if not blocked[best] then
		return best
	end
	for nearRow = math.max(row - 4, 0), math.min(row + 4, rows - 1) do
		for nearColumn = math.max(column - 4, 0), math.min(column + 4, columns - 1) do
			local index = nearRow * columns + nearColumn
			local distance = (center(nearColumn, nearRow) - Sight.Flat(position)).Magnitude
			if not blocked[index] and distance < bestDistance then
				best, bestDistance = index, distance
			end
		end
	end
	return best
end

function Navigation.IsWalkable(from: Vector3, to: Vector3): boolean
	for _, box in boxes do
		if Sight.CrossesBox(from, to, box.X, box.Z, box.HalfWidth - 0.3, box.HalfDepth - 0.3) then
			return false
		end
	end
	return true
end

local fields: { [number]: { [number]: number } } = {}
local fieldCount = 0

local function fieldTo(goal: number): { [number]: number }
	local cached = fields[goal]
	if cached then
		return cached
	end
	if fieldCount >= maxCachedFields then
		table.clear(fields)
		fieldCount = 0
	end
	local distances: { [number]: number } = { [goal] = 0 }
	local queue = { goal }
	local head = 1
	while head <= #queue do
		local index = queue[head]
		head += 1
		local column, row = index % columns, index // columns
		for _, step in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local nextColumn, nextRow = column + step[1], row + step[2]
			local nextIndex = nextRow * columns + nextColumn
			if
				nextColumn >= 0
				and nextColumn < columns
				and nextRow >= 0
				and nextRow < rows
				and not blocked[nextIndex]
				and not distances[nextIndex]
			then
				distances[nextIndex] = distances[index] + 1
				table.insert(queue, nextIndex)
			end
		end
	end
	fields[goal] = distances
	fieldCount += 1
	return distances
end

function Navigation.NextPoint(from: Vector3, to: Vector3): Vector3
	if Navigation.IsWalkable(from, to) then
		return Sight.Flat(to)
	end
	local distances = fieldTo(openCell(to))
	local index = openCell(from)
	local target = center(index % columns, index // columns)
	for _ = 1, 12 do
		local column, row = index % columns, index // columns
		local best, bestDistance = index, distances[index] or math.huge
		for _, step in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local nextIndex = (row + step[2]) * columns + column + step[1]
			local distance = distances[nextIndex]
			if distance and distance < bestDistance then
				best, bestDistance = nextIndex, distance
			end
		end
		if best == index then
			break
		end
		index = best
		local candidate = center(index % columns, index // columns)
		if Navigation.IsWalkable(from, candidate) then
			target = candidate
		end
	end
	return target
end

function Navigation.IsReachable(from: Vector3, to: Vector3): boolean
	return fieldTo(openCell(to))[openCell(from)] ~= nil
end

return Navigation
