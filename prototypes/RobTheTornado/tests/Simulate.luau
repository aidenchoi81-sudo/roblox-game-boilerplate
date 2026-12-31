--!nocheck

local process = require("@lune/process")
local Harness = require("./Harness")

local load, env = Harness.Loader(process.args[1] or ".")
local Config = load("shared", "Config")
local Drive = load("shared", "Drive")
local Reel = load("shared", "Reel")
local Orbit = load("shared", "Orbit")
local Match = load("server", "Match")
local Vector3 = env.Vector3

local function run(plan, seed, options)
	options = options or {}
	local now = 1000
	local events = {}
	local match = Match.new(env.Random.new(seed), function(name, ...)
		table.insert(events, { Name = name, At = now, Args = { ... } })
	end, now)
	local spawnCFrame = Config.Map.TruckSpawn
	local position = spawnCFrame.Position
	local drive = { Yaw = 0, Speed = 0, Velocity = Vector3.zero }
	local rider = { UserId = 1, IsDriver = true, Muzzle = 1, IsBeginner = options.IsBeginner == true }
	local dt = 1 / 30
	local wanted = table.clone(plan)
	local closest = math.huge
	local homeStart, reelHold = nil, true
	local reachedStormAt
	local gaps = {}
	while now < 1000 + 260 do
		now += dt
		local cargo = match:CargoCount()
		local line = match:LineFor(1)
		local world = { TruckPosition = position, TruckVelocity = drive.Velocity, Riders = { rider } }
		local storm = match.Storm.Position
		local offset = Vector3.new(storm.X - position.X, 0, storm.Z - position.Z)
		local input = { Throttle = 0, Steer = 0 }
		if match.Phase == "Storm" then
			local goal
			if #wanted == 0 and not line then
				homeStart = homeStart or now
				goal = Vector3.zero
				if #events > 0 then
					closest = math.min(closest, offset.Magnitude)
				end
			else
				local kind = line and line.Kind or wanted[1]
				local stand = Config.Kinds[kind].Radius + 42
				if offset.Magnitude > stand + 8 then
					if not line then
						goal = storm
					end
				elseif offset.Magnitude < (if line then stand + 20 else stand - 14) then
					goal = position - offset
				end
				reachedStormAt = reachedStormAt or (offset.Magnitude < 130 and now or nil)
			end
			if goal then
				local to = goal - position
				local angle = math.atan2(-to.X, -to.Z)
				local difference = (angle - drive.Yaw + math.pi) % (2 * math.pi) - math.pi
				input.Throttle = if math.abs(difference) > 2 and offset.Magnitude > 60 then 0.5 else 1
				input.Steer = math.clamp(-difference * 3, -1, 1)
				if goal == storm then
					local stand = Config.Kinds[wanted[1]].Radius + 42
					input.Throttle *= math.clamp((offset.Magnitude - stand) / 50, 0.15, 1)
				end
			elseif drive.Speed > 2 then
				input.Throttle = -0.4
			end
			if homeStart and now - homeStart > 6 and now - homeStart < 6 + (options.Lapse or 0) then
				input.Throttle = 0
			end
			if homeStart and match.Storm.Charge > 0.99 then
				table.insert(gaps, offset.Magnitude - Config.Storm.DangerRadius - Config.Truck.Size.Z / 2)
			end
			if line then
				local tug = Reel.IsTugging(now - line.HookedAt)
				if line.Reel.Tension > (options.Care or 0.75) then
					reelHold = false
				elseif line.Reel.Tension < 0.35 then
					reelHold = true
				end
				match:Hold(1, reelHold and not (tug and options.Expert))
			elseif #wanted > 0 and drive.Velocity.Magnitude < 14 then
				for id, loot in match.Loot do
					if loot.State == "Orbit" and loot.Kind == wanted[1] then
						local at = Orbit.Position(loot.Orbit, storm, now)
						if (at - position).Magnitude < Config.Harpoon.Range then
							match:Fire(now, world, rider, id)
							break
						end
					end
				end
			end
		end
		Drive.Step(drive, input, match:CargoWeight(), line ~= nil, dt)
		local pull = Vector3.zero
		if offset.Magnitude < Config.Storm.DangerRadius then
			pull = offset.Unit * Config.Storm.PullSpeed
		end
		position += (drive.Velocity + pull) * dt
		local before = #events
		match:Step(now, dt, world)
		for index = before + 1, #events do
			local event = events[index]
			if event.Name == "Landed" then
				table.remove(wanted, 1)
			elseif event.Name == "Banked" or event.Name == "Thrown" or event.Name == "Faded" then
				table.sort(gaps)
				return {
					Gap = gaps[math.max(#gaps // 2, 1)] or 0,
					Outcome = event.Name,
					Time = match.Elapsed,
					Arrive = (reachedStormAt or 1000) - 1001,
					Home = homeStart and now - homeStart or 0,
					Closest = closest,
					Match = match,
					Events = events,
				}
			end
		end
	end
	return {
		Outcome = "Timeout",
		Time = 999,
		Arrive = 0,
		Home = 0,
		Closest = closest,
		Gap = 0,
		Events = events,
	}
end

local plans = {
	{ "Cow" },
	{ "Cow", "Cow" },
	{ "Safe" },
	{ "Safe", "Cow", "Cow" },
	{ "Shed" },
	{ "Shed", "Safe" },
	{ "Cow", "Cow", "Safe", "Safe" },
	{ "Shed", "Shed", "Cow" },
	{ "Shed", "Safe", "Safe", "Cow" },
	{ "Shed", "Safe", "Safe", "Cow", "Cow", "Cow" },
	{ "Shed", "Shed", "Safe", "Safe", "Safe", "Cow" },
}
if process.args[2] == "trace" then
	local result = run({ "Safe", "Cow" }, 977, {})
	for _, event in result.Events do
		print(string.format("%6.1f %s", event.At - 1000, event.Name))
	end
	return
end

local seeds = 25
local lapse = tonumber(process.args[2]) or 0
print(`driver lets go of the gas for {lapse}s on the way home`)
for _, isBeginner in { false, true } do
	print(if isBeginner then "BEGINNER RUN" else "NORMAL RUN")
	for _, plan in plans do
		local tally = { Banked = 0, Thrown = 0, Faded = 0, Timeout = 0 }
		local time, home, gap, arrive = 0, 0, 0, 0
		for seed = 1, seeds do
			local result = run(plan, seed * 977, { IsBeginner = isBeginner, Lapse = lapse })
			tally[result.Outcome] += 1
			time += result.Time / seeds
			home += result.Home / seeds
			arrive += result.Arrive / seeds
			gap += result.Gap / seeds
		end
		print(
			string.format(
				"%-32s bank %3d%% throw %3d%% fade %3d%% | arrive %4.1fs run %5.1fs home %4.1fs red edge %3.0f behind bumper",
				table.concat(plan, "+"),
				tally.Banked / seeds * 100,
				tally.Thrown / seeds * 100,
				(tally.Faded + tally.Timeout) / seeds * 100,
				arrive,
				time,
				home,
				gap
			)
		)
	end
end
