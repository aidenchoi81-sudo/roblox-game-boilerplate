--!strict

local Config = require(script.Parent.Config)

local ThrowPath = {}

local spinShare = 0.55

function ThrowPath.Sample(start: CFrame, stormPosition: Vector3, alpha: number): CFrame
	local offset = start.Position - stormPosition
	local startAngle = math.atan2(offset.Z, offset.X)
	local startRadius = Vector3.new(offset.X, 0, offset.Z).Magnitude

	local function orbit(share: number): CFrame
		local angle = startAngle + share * share * math.pi * 3
		local radius = startRadius + (30 - startRadius) * share
		local position = stormPosition
			+ Vector3.new(math.cos(angle) * radius, start.Y + share * 75, math.sin(angle) * radius)
		return CFrame.new(position)
			* start.Rotation:Lerp(CFrame.Angles(0, -angle, 0), share)
			* CFrame.Angles(share * 1.1, 0, share * math.pi * 2)
	end

	if alpha < spinShare then
		return orbit(alpha / spinShare)
	end
	local share = math.clamp((alpha - spinShare) / (1 - spinShare), 0, 1)
	local from = orbit(1)
	local landing = Config.Map.TruckSpawn
	local arc = math.sin(share * math.pi) * 55
	local position = from.Position:Lerp(landing.Position, share) + Vector3.new(0, arc, 0)
	local settle = share * share
	return CFrame.new(position)
		* from.Rotation:Lerp(landing.Rotation, settle)
		* CFrame.Angles(-share * math.pi * 4, 0, 0)
end

return ThrowPath
