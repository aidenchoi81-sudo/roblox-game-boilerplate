--!strict

local Config = require(script.Parent.Config)

export type State = { Progress: number, Tension: number }
export type Outcome = "Reeling" | "Landed" | "Snapped"

local Reel = {}

function Reel.IsTugging(elapsed: number): boolean
	local period = Config.Reel.TugPeriod
	return elapsed % period > period - Config.Reel.TugLength
end

function Reel.Step(
	state: State,
	kindName: string,
	isHolding: boolean,
	elapsed: number,
	dt: number,
	snapAt: number
): Outcome
	local kind = Config.Kinds[kindName]
	local isTugging = Reel.IsTugging(elapsed)
	if isHolding then
		state.Progress = math.min(state.Progress + dt / kind.ReelTime, 1)
		state.Tension += kind.Rise * dt * (if isTugging then Config.Reel.TugRise else 1)
	else
		state.Progress = math.max(state.Progress - Config.Reel.Slip * dt, 0)
		state.Tension = math.max(state.Tension - Config.Reel.Relax * dt, 0)
	end
	if state.Progress >= 1 then
		return "Landed"
	elseif state.Tension >= snapAt then
		return "Snapped"
	end
	return "Reeling"
end

return Reel
