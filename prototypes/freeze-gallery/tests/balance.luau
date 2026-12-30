local process = require("@lune/process")
local Mock = require("./MockRoblox")

local rounds = tonumber(process.args[1]) or 60
Mock.IsQuiet = true
Mock.Mount("src")
local Shared, Server = Mock.Shared, Mock.Server
local Config = Mock.Require(Shared.Config)

for index = 2, #process.args do
	local group, key, value = string.match(process.args[index], "(%w+)%.(%w+)=([%d%.]+)")
	assert(Config[group][key] ~= nil, `Unknown setting {process.args[index]}`)
	Config[group][key] = tonumber(value)
end

local totals = {
	Guard = 0,
	Thief = 0,
	Stolen = 0,
	Caught = 0,
	CaughtPosed = 0,
	Wrong = 0,
	Seconds = 0,
	Posed = 0,
	Active = 0,
	Stuck = 0,
	Poses = 0,
}

Mock.Task.spawn(function()
	local Bodies = Mock.Require(Server.Bodies)
	local BotGuard = Mock.Require(Server.BotGuard)
	local BotThief = Mock.Require(Server.BotThief)
	local Match = Mock.Require(Server.Match)
	Bodies.Setup()
	local gallery = Mock.Require(Server.GalleryBuilder).Build()
	local moment = { FireAllClients = function() end }
	local match = Match.new(gallery, gallery.Folder, moment)
	local originalCatch = Match.Catch
	Match.Catch = function(self, actor)
		totals.Caught += 1
		if actor.Status == "Posed" then
			totals.CaughtPosed += 1
		end
		return originalCatch(self, actor)
	end
	local bodies = {}
	for index = 1, Config.Round.ActorCount do
		bodies[index] = Bodies.ForBot(`Bot{index}`)
	end
	for _ = 1, rounds do
		match:Reset()
		for index, body in bodies do
			match:AddActor(`Bot{index}`, if index == 1 then "Guard" else "Thief", body, nil)
			Bodies.Freeze(body, index == 1)
		end
		match.IsActive = true
		local started = Mock.Now()
		local shuffleAt = started + Config.Round.HeadStartSeconds + Config.Blackout.EverySeconds
		local still = {}
		while match.IsActive do
			local dt = Mock.Task.wait(Config.Bots.ThinkSeconds)
			local elapsed = Mock.Now() - started
			local guard = match:Guard()
			if elapsed > Config.Round.HeadStartSeconds and guard.Body.Root.Anchored then
				Bodies.Freeze(guard.Body, false)
			end
			for _, actor in match.Actors do
				local wasPosed = actor.Status == "Posed"
				if actor.Role == "Thief" then
					BotThief.Think(match, actor)
				elseif not actor.Body.Root.Anchored then
					BotGuard.Think(match, actor, dt)
				end
				if actor.Role == "Thief" and actor.Status ~= "Caught" then
					totals.Active += dt
					if actor.Status == "Posed" then
						totals.Posed += dt
						if not wasPosed then
							totals.Poses += 1
						end
					end
				end
				if actor.Status == "Posed" then
					still[actor.Id] = nil
				end
				if actor.Status == "Free" and not actor.Body.Root.Anchored then
					local position = Bodies.Position(actor.Body)
					local record = still[actor.Id]
					if not record or (record.Position - position).Magnitude > 1 then
						still[actor.Id] = { Position = position, Since = Mock.Now() }
					elseif Mock.Now() - record.Since > Config.Bots.ThiefDawdleMax + 8 then
						totals.Stuck += 1
						if totals.Stuck <= 4 then
							print("stuck", actor.Role, position, actor.Brain.Goal, actor.Brain.Index)
						end
						record.Since = Mock.Now()
					end
				end
			end
			match:BankPaintings()
			if Config.Blackout.Enabled and Mock.Now() >= shuffleAt then
				shuffleAt += Config.Blackout.EverySeconds
				match:ShuffleStatues()
			end
			if match.Stolen >= Config.Round.PaintingsToWin then
				match:Finish("Thief", "stolen")
			elseif match:CountThieves() == 0 then
				match:Finish("Guard", "caught")
			elseif elapsed > Config.Round.HeadStartSeconds + Config.Round.Seconds then
				match:Finish("Guard", "time")
			end
		end
		totals[match.Winner] += 1
		totals.Stolen += match.Stolen
		totals.Wrong += Config.Guard.Accusations - match.Accusations
		totals.Seconds += Mock.Now() - started
	end
	totals.Done = true
end)
Mock.RunUntil(function()
	return totals.Done
end, rounds * 200)
assert(totals.Done, "Simulation did not finish")
print(string.format("%d all-bot rounds: thieves won %d, guard won %d", rounds, totals.Thief, totals.Guard))
print(
	string.format(
		"per round: %.1f stolen, %.1f caught (%.1f while posed), %.1f wrong accusations, %.0f seconds",
		totals.Stolen / rounds,
		totals.Caught / rounds,
		totals.CaughtPosed / rounds,
		totals.Wrong / rounds,
		totals.Seconds / rounds
	)
)
print(
	string.format(
		"thieves spent %.0f%% of their time posed over %.1f poses; bots stuck %d times",
		totals.Posed / totals.Active * 100,
		totals.Poses / rounds,
		totals.Stuck
	)
)
