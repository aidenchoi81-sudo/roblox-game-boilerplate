--!strict

local Config = require(script.Parent.Config)

export type State = { Yaw: number, Speed: number, Velocity: Vector3 }
export type Input = { Throttle: number, Steer: number }

local Drive = {}

function Drive.TopSpeed(weight: number, hasLine: boolean): number
	local truck = Config.Truck
	return truck.TopSpeed / (1 + truck.WeightDrag * weight) * (if hasLine then truck.LineDrag else 1)
end

function Drive.Forward(yaw: number): Vector3
	return Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
end

function Drive.Step(state: State, input: Input, weight: number, hasLine: boolean, dt: number)
	local truck = Config.Truck
	local topSpeed = Drive.TopSpeed(weight, hasLine)
	local wanted = if input.Throttle >= 0
		then input.Throttle * topSpeed
		else input.Throttle * truck.ReverseSpeed
	local rate = truck.Coast
	if input.Throttle ~= 0 then
		local isBraking = state.Speed * wanted < 0 or math.abs(state.Speed) > math.abs(wanted)
		rate = if isBraking then truck.Brake else truck.Acceleration / (1 + weight * 0.05)
	elseif math.abs(state.Speed) < 18 then
		rate = truck.Brake
	end
	local change = math.clamp(wanted - state.Speed, -rate * dt, rate * dt)
	state.Speed += change

	local bite = math.clamp(state.Speed / 22, -1, 1)
	local heavy = 1 / (1 + weight * 0.02)
	state.Yaw -= input.Steer * truck.SteerRate * bite * heavy * dt

	local heading = Drive.Forward(state.Yaw) * state.Speed
	state.Velocity = state.Velocity:Lerp(heading, 1 - math.exp(-truck.Grip * dt))
end

return Drive
