--!nocheck

local process = require("@lune/process")
local Harness = require("./Harness")

local load, env = Harness.Loader(process.args[1] or ".")
local Config = load("shared", "Config")
local Orbit = load("shared", "Orbit")
local Reel = load("shared", "Reel")
local ThrowPath = load("shared", "ThrowPath")
local Match = load("server", "Match")
local Vector3, CFrame = env.Vector3, env.CFrame
local dt = 1 / 30

local function start(riders)
	local game = { Now = 100, Events = {}, World = nil }
	game.Match = Match.new(env.Random.new(5), function(name, ...)
		table.insert(game.Events, { Name = name, Args = { ... } })
	end, game.Now)
	game.World = { TruckPosition = Vector3.new(0, 2, 8), TruckVelocity = Vector3.zero, Riders = riders }
	function game:Step(seconds, before)
		for _ = 1, math.ceil(seconds / dt) do
			self.Now += dt
			if before then
				before()
			end
			self.Match:Step(self.Now, dt, self.World)
		end
	end
	function game:Count(name)
		local count = 0
		for _, event in self.Events do
			count += if event.Name == name then 1 else 0
		end
		return count
	end
	function game:Nearest(kind)
		local best, bestDistance = nil, math.huge
		for id, loot in self.Match.Loot do
			if loot.State == "Orbit" and loot.Kind == kind then
				local at = Orbit.Position(loot.Orbit, self.Match.Storm.Position, self.Now)
				local distance = (at - self.World.TruckPosition).Magnitude
				if distance < bestDistance then
					best, bestDistance = id, distance
				end
			end
		end
		return best, bestDistance
	end
	function game:Beside(distance)
		self.World.TruckPosition = self.Match.Storm.Position + Vector3.new(0, 2, distance)
	end
	game:Step(1.2)
	return game
end

local function rider(userId, isDriver)
	return { UserId = userId, IsDriver = isDriver, Muzzle = userId, IsBeginner = false }
end

local function hook(game, who, kind)
	for _ = 1, 600 do
		local id, distance = game:Nearest(kind)
		if distance < Config.Harpoon.Range and game.Match:Fire(game.Now, game.World, who, id) then
			break
		end
		game:Beside(95)
		game:Step(dt)
	end
	game:Step(0.4)
	return game.Match:LineFor(who.UserId)
end

local tests = {}

function tests.StormWaitsUntilSomeoneLeavesTheYard()
	local game = start({})
	game:Step(300)
	assert(game.Match.Phase == "Storm" and game.Match.Elapsed == 0)
end

function tests.TwoPlayersReelAtOnceAndBothGetTheBank()
	local driver, shooter = rider(1, true), rider(2, false)
	local game = start({ driver, shooter })
	assert(hook(game, driver, "Cow"), "driver never hooked")
	assert(hook(game, shooter, "Safe"), "shooter never hooked")
	assert(game.Match:LineFor(1) and game.Match:LineFor(2))
	for _ = 1, 40 do
		for _, who in { 1, 2 } do
			local line = game.Match:LineFor(who)
			game.Match:Hold(who, line ~= nil and line.Reel.Tension < 0.6)
		end
		game:Beside(95)
		game:Step(0.25)
	end
	assert(game.Match:CargoCount() == 2, "both items should be aboard")
	game.World.TruckPosition = Vector3.new(0, 2, 0)
	game:Step(dt)
	assert(game:Count("Banked") == 1 and game.Match.Banked == 2)
	assert(#game.Events[#game.Events].Args[2] == 2, "both players share the bank")
end

function tests.LeavingPlayerDropsTheirLine()
	local driver, shooter = rider(1, true), rider(2, false)
	local game = start({ driver, shooter })
	assert(hook(game, shooter, "Cow"))
	game.Match:Forget(2)
	assert(not game.Match:HasLine())
end

function tests.DriverCannotShootAtSpeedAndNobodyShootsFromFarAway()
	local driver, shooter = rider(1, true), rider(2, false)
	local game = start({ driver, shooter })
	game:Beside(95)
	local id = game:Nearest("Cow")
	game.World.TruckVelocity = Vector3.new(60, 0, 0)
	assert(not game.Match:Fire(game.Now, game.World, driver, id))
	game.World.TruckPosition = Vector3.new(0, 2, 0)
	assert(not game.Match:Fire(game.Now, game.World, shooter, id))
end

function tests.HoldingThroughEverythingLandsACowButSnapsAShed()
	local function holdAll(kind)
		local state = { Progress = 0, Tension = 0 }
		local elapsed, outcome = 0, "Reeling"
		while outcome == "Reeling" do
			elapsed += dt
			outcome = Reel.Step(state, kind, true, elapsed, dt, 1)
		end
		return outcome
	end
	assert(holdAll("Cow") == "Landed")
	assert(holdAll("Shed") == "Snapped")
end

function tests.StayingTooCloseWarnsThenThrowsAndLosesTheLoot()
	local game = start({ rider(1, true) })
	assert(hook(game, rider(1, true), "Cow"))
	game.Match:Hold(1, true)
	game:Step(4, function()
		game:Beside(95)
	end)
	assert(game.Match:CargoCount() == 1)
	local warnedFor = 0
	while game.Match.Phase == "Storm" do
		game:Beside(20)
		game:Step(dt)
		warnedFor += dt
	end
	assert(game.Match.Phase == "Thrown" and warnedFor > 1.8 and warnedFor < 4)
	assert(game.Match:CargoCount() == 0)
	game:Step(Config.Round.ThrowTime + Config.Round.BreakTime + 0.2)
	assert(game:Count("StormStarted") == 2, "next storm inside ten seconds")
	assert(Config.Round.ThrowTime + Config.Round.BreakTime < 10)
end

function tests.BedNeverOverfills()
	local game = start({ rider(1, true), rider(2, false) })
	for _, loot in game.Match.Loot do
		local slot = game.Match:_freeSlot()
		if slot and game.Match:CargoCount() < 5 then
			loot.State, loot.Slot = "Bed", slot
		end
	end
	assert(game.Match:CargoCount() == 5)
	local first = hook(game, rider(1, true), "Cow") or hook(game, rider(1, true), "Safe")
	assert(first)
	local id = game:Nearest("Shed")
	game:Beside(80)
	game.Match:Fire(game.Now, game.World, rider(2, false), id)
	game:Step(0.5)
	assert(not game.Match:LineFor(2))
end

function tests.StormNeverEntersTheYard()
	local game = start({ rider(1, true) })
	game.World.TruckPosition = Vector3.new(0, 2, -50)
	game.Match.HasNoticed = true
	game:Step(120, function()
		if game.Match.Phase == "Storm" then
			local at = game.Match.Storm.Position
			assert(Vector3.new(at.X, 0, at.Z).Magnitude >= Config.Storm.KeepOut - 0.01)
		end
	end)
end

function tests.StormFadesInTheEnd()
	local game = start({ rider(1, true) })
	game.World.TruckPosition = Vector3.new(400, 2, -100)
	game.World.Riders[1].IsBeginner = true
	while game.Match.Phase == "Storm" do
		local storm = game.Match.Storm.Position
		game.World.TruckPosition = storm + Vector3.new(0, 2, 300)
		game:Step(dt)
	end
	assert(game:Count("Faded") == 1)
end

function tests.ThrowStartsAtTheTruckAndEndsInTheYard()
	local from = CFrame.new(300, 2, -600)
	local storm = Vector3.new(330, 0, -610)
	assert((ThrowPath.Sample(from, storm, 0).Position - from.Position).Magnitude < 0.1)
	local spawn = Config.Map.TruckSpawn
	local last = ThrowPath.Sample(from, storm, 1)
	assert((last.Position - spawn.Position).Magnitude < 0.1)
	assert((last.LookVector - spawn.LookVector).Magnitude < 0.01)
	local previous = from.Position
	for step = 1, 126 do
		local at = ThrowPath.Sample(from, storm, step / 126).Position
		assert((at - previous).Magnitude < 25, "the throw jumps")
		assert(at.Y > 1.5, "the truck goes underground")
		previous = at
	end
end

function tests.ChasePutsTheRedAreaAtTheBackTires()
	local game = start({ rider(1, true) })
	assert(hook(game, rider(1, true), "Cow"))
	game.Match:Hold(1, true)
	game:Step(4, function()
		game:Beside(95)
	end)
	assert(game.Match:CargoCount() == 1)
	local speed = Config.Truck.TopSpeed / (1 + Config.Truck.WeightDrag)
	local position = game.Match.Storm.Position + Vector3.new(0, 2, 95)
	local closest, last = math.huge, 0
	game.World.TruckVelocity = Vector3.new(0, 0, speed)
	while position.Z < -120 do
		position += Vector3.new(0, 0, speed * dt)
		game.World.TruckPosition = position
		game:Step(dt)
		last = position.Z - game.Match.Storm.Position.Z - Config.Storm.DangerRadius
		closest = math.min(closest, last)
	end
	assert(game.Match.Phase == "Storm" and game.Match.Lift == 0, "full speed stays safe")
	assert(last > 7 and last < 18, `red edge is {last} behind the middle of the truck`)
	game.World.TruckVelocity = Vector3.zero
	game:Step(4.5)
	assert(game.Match.Phase == "Thrown" or game.Match.Lift > 0.4, "stopping gets you caught")
end

local failed = 0
for name, test in tests do
	local isFine, message = pcall(test)
	print((if isFine then "pass " else "FAIL ") .. name .. (if isFine then "" else `: {message}`))
	failed += if isFine then 0 else 1
end
process.exit(if failed > 0 then 1 else 0)
