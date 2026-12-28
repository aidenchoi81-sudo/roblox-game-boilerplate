--!strict

local Layout = require(script.Parent.Layout)

local Sight = {}

function Sight.Flat(position: Vector3): Vector3
	return Vector3.new(position.X, 0, position.Z)
end

function Sight.Distance(a: Vector3, b: Vector3): number
	return (Sight.Flat(a) - Sight.Flat(b)).Magnitude
end

function Sight.CrossesBox(
	from: Vector3,
	to: Vector3,
	x: number,
	z: number,
	halfWidth: number,
	halfDepth: number
): boolean
	local enter, leave = 0, 1
	local origins = { from.X - x, from.Z - z }
	local deltas = { to.X - from.X, to.Z - from.Z }
	local halves = { halfWidth, halfDepth }
	for axis = 1, 2 do
		local origin, delta, half = origins[axis], deltas[axis], halves[axis]
		if math.abs(delta) < 1e-6 then
			if math.abs(origin) > half then
				return false
			end
		else
			local first, second = (-half - origin) / delta, (half - origin) / delta
			enter = math.max(enter, math.min(first, second))
			leave = math.min(leave, math.max(first, second))
			if enter > leave then
				return false
			end
		end
	end
	return true
end

function Sight.IsClear(from: Vector3, to: Vector3): boolean
	for _, wall in Layout.Partitions do
		if Sight.CrossesBox(from, to, wall.X, wall.Z, wall.Width / 2, wall.Depth / 2) then
			return false
		end
	end
	return true
end

function Sight.IsWithinCone(from: Vector3, facing: Vector3, to: Vector3, halfAngle: number): boolean
	local offset = Sight.Flat(to) - Sight.Flat(from)
	local look = Sight.Flat(facing)
	if offset.Magnitude < 0.5 then
		return true
	end
	if look.Magnitude < 1e-3 then
		return false
	end
	return offset.Unit:Dot(look.Unit) >= math.cos(math.rad(halfAngle))
end

function Sight.CanSee(from: Vector3, facing: Vector3, to: Vector3, range: number, halfAngle: number): boolean
	return Sight.Distance(from, to) <= range
		and Sight.IsWithinCone(from, facing, to, halfAngle)
		and Sight.IsClear(from, to)
end

return Sight
