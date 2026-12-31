--!strict

local Config = require(script.Parent.Config)

export type State = {
	Position: Vector3,
	Heading: Vector3,
	Velocity: Vector3,
	Charge: number,
	PathAngle: number,
	PathDirection: number,
}

export type Target = {
	Position: Vector3,
	Velocity: Vector3,
	IsHunted: boolean,
	HasLine: boolean,
	Weight: number,
	TopSpeed: number,
	Elapsed: number,
}

local Storm = {}

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

local function pathPoint(angle: number): Vector3
	local settings = Config.Storm
	return settings.PathCentre
		+ Vector3.new(math.cos(angle) * settings.PathRadiusX, 0, math.sin(angle) * settings.PathRadiusZ)
end

function Storm.New(pathAngle: number, pathDirection: number): State
	return {
		Position = pathPoint(pathAngle),
		Heading = Vector3.new(0, 0, 1),
		Velocity = Vector3.zero,
		Charge = 0,
		PathAngle = pathAngle,
		PathDirection = pathDirection,
	}
end

local function move(state: State, dt: number, target: Target)
	local settings = Config.Storm
	local rage = math.max(target.Elapsed - Config.Round.RageAt, 0) * Config.Round.RageGain
	if not target.IsHunted and rage <= 0 then
		local radius = (settings.PathRadiusX + settings.PathRadiusZ) / 2
		state.PathAngle += state.PathDirection * settings.DriftSpeed / radius * dt
		local nextPosition = pathPoint(state.PathAngle)
		local moved = nextPosition - state.Position
		if moved.Magnitude > 0.001 then
			state.Heading = moved.Unit
		end
		state.Position = nextPosition
		return
	end

	local offset = flat(target.Position - state.Position)
	local distance = offset.Magnitude
	if distance > 1 then
		local wanted = math.atan2(offset.X, offset.Z)
		local current = math.atan2(state.Heading.X, state.Heading.Z)
		local difference = (wanted - current + math.pi) % (2 * math.pi) - math.pi
		local limit = settings.TurnRate * dt
		local angle = current + math.clamp(difference, -limit, limit)
		state.Heading = Vector3.new(math.sin(angle), 0, math.cos(angle))

		local fleeing = flat(target.Velocity):Dot(offset.Unit)
		local isCommitted = distance > settings.ChargeFrom or state.Charge > settings.ChargeCommit
		if fleeing > 12 and target.IsHunted and isCommitted and not target.HasLine then
			state.Charge = math.min(state.Charge + dt / settings.ChargeUp, 1)
		else
			state.Charge = math.max(state.Charge - dt / settings.ChargeDown, 0)
		end
	end

	local gap = settings.ChaseGap - settings.ChaseGapPerWeight * target.Weight
	local closing =
		math.clamp((distance - gap) * settings.ChaseEase, -settings.SlowDown, settings.CatchUpSpeed)
	local chaseSpeed = target.TopSpeed + closing
	local speed = settings.NearSpeed + (chaseSpeed - settings.NearSpeed) * state.Charge + rage
	state.Position += state.Heading * math.min(speed * dt, distance)

	local fromYard = flat(state.Position)
	if fromYard.Magnitude < settings.KeepOut then
		local outward = if fromYard.Magnitude > 0.1 then fromYard.Unit else Vector3.new(0, 0, -1)
		state.Position = outward * settings.KeepOut
	end
end

function Storm.Step(state: State, dt: number, target: Target)
	local before = state.Position
	move(state, dt, target)
	state.Velocity = (state.Position - before) / math.max(dt, 0.001)
end

return Storm
