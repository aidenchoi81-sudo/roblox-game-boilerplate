--!strict

local Orbit = {}

export type Params = { Radius: number, Height: number, Speed: number, Phase: number }

function Orbit.Position(params: Params, stormPosition: Vector3, now: number): Vector3
	local angle = params.Phase + params.Speed * now
	local bob = math.sin(now * 1.3 + params.Phase * 3) * 2.5
	local reach = params.Radius + math.sin(now * 0.7 + params.Phase * 5) * 2
	return stormPosition + Vector3.new(math.cos(angle) * reach, params.Height + bob, math.sin(angle) * reach)
end

function Orbit.OnLine(orbitPosition: Vector3, bedPosition: Vector3, progress: number): Vector3
	local lift = math.sin(progress * math.pi) * 7
	return orbitPosition:Lerp(bedPosition, progress) + Vector3.new(0, lift, 0)
end

return Orbit
