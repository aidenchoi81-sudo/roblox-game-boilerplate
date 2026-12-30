--!strict

local Config = require(script.Parent.Config)

local Tells = {}

function Tells.Strain(strainAtStart: number, startedAt: number, isCarrying: boolean, now: number): number
	local rate = (if isCarrying then Config.Tell.CarryingMultiplier else 1) / Config.Tell.HoldSeconds
	return math.clamp(strainAtStart + math.max(now - startedAt, 0) * rate, 0, 1)
end

function Tells.Recovered(strain: number, since: number, now: number): number
	return math.clamp(strain - math.max(now - since, 0) / Config.Tell.RecoverSeconds, 0, 1)
end

local function chance(seed: number, slot: number): number
	local value = math.sin(seed * 12.9898 + slot * 78.233) * 43758.5453
	return value - math.floor(value)
end

function Tells.WobbleDegrees(strain: number, seed: number, heldFor: number): number
	local tell = Config.Tell
	if strain <= tell.SafeStrain then
		return 0
	end
	local severity = (strain - tell.SafeStrain) / (1 - tell.SafeStrain)
	local slot = math.floor(heldFor / tell.SlotSeconds)
	if chance(seed, slot) > tell.MinChance + (tell.MaxChance - tell.MinChance) * severity then
		return 0
	end
	local phase = heldFor / tell.SlotSeconds - slot
	local envelope = math.sin(phase * math.pi)
	local degrees = tell.MinDegrees + (tell.MaxDegrees - tell.MinDegrees) * severity
	return math.sin(phase * math.pi * 6) * envelope * degrees
end

return Tells
