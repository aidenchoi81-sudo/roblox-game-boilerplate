local Mock = require("./MockRoblox")
local roblox = require("@lune/roblox")

Mock.Mount("src")
local Config = Mock.Require(Mock.Shared.Config)
local Layout = Mock.Require(Mock.Shared.Layout)
local Navigation = Mock.Require(Mock.Shared.Navigation)
local workspace = Mock.Workspace
local passed = 0
local sawDark = false
Config.Blackout.EverySeconds = 8

local function check(condition, message)
	assert(condition, message)
	passed += 1
	print("ok", message)
end

Mock.Run(Mock.Server.Bootstrap)
local player = Mock.AddPlayer("Tester")
Mock.Run(Mock.Client.Bootstrap)

local replicated = Mock.Service("ReplicatedStorage")
local state, request = replicated.RoundState, replicated.Request
local gallery = workspace.Gallery

state:GetAttributeChangedSignal("Lights"):Connect(function()
	sawDark = sawDark or state:GetAttribute("Lights") == "Off"
end)

local function phase()
	return state:GetAttribute("Phase")
end
local function waitFor(condition, seconds, message)
	check(Mock.RunUntil(condition, seconds), message)
end
local function root(of)
	return of.Character.HumanoidRootPart
end
local function send(...)
	Mock.RunUntil(function()
		return false
	end, 0.15)
	request:FireServer(...)
end
local function teleport(of, position)
	of.Character:PivotTo(root(of).CFrame - root(of).Position + position + roblox.Vector3.new(0, 3, 0))
end
local function freePlinth()
	for _, part in gallery:GetChildren() do
		if part:GetAttribute("PlinthIndex") and not part:GetAttribute("IsOccupied") then
			return part:GetAttribute("PlinthIndex")
		end
	end
	error("No free plinth")
end
local function actorCount(role)
	local count = 0
	for _, model in workspace:GetChildren() do
		if model:IsA("Model") and model:GetAttribute("Role") == role then
			count += 1
		end
	end
	return count
end
local function screen(name)
	return player.PlayerGui[name]
end
local function visiblePoseButtons()
	local count = 0
	for _, button in screen("Actions"):GetChildren() do
		if button:FindFirstChild("ViewportFrame") and button.Visible then
			count += 1
		end
	end
	return count
end

for index = 1, #Layout.Plinths do
	for _, exit in Layout.Exits do
		assert(Navigation.IsReachable(exit, Layout.PlinthApproach(index)), `Plinth {index} unreachable`)
	end
end
for index = 1, #Layout.Paintings do
	assert(
		Navigation.IsReachable(Layout.Exits[1], Layout.PaintingApproach(index)),
		`Painting {index} unreachable`
	)
end
check(true, "every plinth and painting can be reached from the exits")

waitFor(function()
	return phase() == "HeadStart"
end, 30, "a round starts with one player")
check(player:GetAttribute("Role") == "Thief", "a solo player starts as a thief")
check(actorCount("Guard") == 1 and actorCount("Thief") == 5, "bots fill the round to six")
check(#gallery.Statues:GetChildren() == Config.Round.RealStatues, "real statues are on show")

local plinth = freePlinth()
teleport(player, Layout.PlinthApproach(plinth))
Mock.RunUntil(function()
	return false
end, 0.3)
check(visiblePoseButtons() == 4, "four pose buttons show beside an empty plinth")
send("Pose", plinth, 9)
check(player:GetAttribute("Status") == "Free", "an unknown pose is refused")
send("Pose", 0 / 0, 1)
send("Pose", "x", {})
send("Pose", plinth, 2)
check(player:GetAttribute("Status") == "Posed", "the player can pose")
check(root(player).Anchored and player.Character.Head.Transparency == 1, "the posed body is held and hidden")
check(#gallery.Statues:GetChildren() == Config.Round.RealStatues + 1, "a statue takes the player's place")
send("StepDown")
Mock.RunUntil(function()
	return false
end, 0.5)
send("StepDown")
check(player:GetAttribute("Status") == "Free", "the player can step down")
check(
	not root(player).Anchored and player.Character.Head.Transparency == 0,
	"the body comes back and can move"
)
check(root(player).Transparency == 1, "invisible parts stay invisible")

local index = nil
for _, canvas in gallery:GetChildren() do
	local prompt = canvas:FindFirstChild("TakePrompt")
	if prompt and prompt:GetAttribute("IsAvailable") then
		index = prompt:GetAttribute("PaintingIndex")
		teleport(player, Layout.PaintingApproach(index))
		prompt.Triggered:Fire(player)
		break
	end
end
check(player:GetAttribute("Carrying") == index, "the player can take a painting")
check(player.Character.Humanoid.WalkSpeed == Config.Thief.CarrySpeed, "carrying slows the player")
local before = state:GetAttribute("Stolen")
teleport(player, Layout.Exits[1])
waitFor(function()
	return player:GetAttribute("Carrying") == nil
end, 1, "reaching an exit banks the painting")
check(state:GetAttribute("Stolen") > before, "the score goes up")

player.Character.Humanoid.Health = 0
waitFor(function()
	return player.Character and player.Character.Humanoid.Health == 100
end, 5, "a player who dies respawns")

local second = Mock.AddPlayer("Friend")
waitFor(function()
	return second:GetAttribute("Role") == "Thief"
end, 5, "a late joiner replaces a bot")
check(actorCount("Thief") == 5, "late joining keeps five thieves")
Mock.RemovePlayer(second)
Mock.RunUntil(function()
	return false
end, 1)
check(actorCount("Thief") + actorCount("Guard") == 6, "a bot takes over when a player leaves")

waitFor(function()
	return phase() == "Results"
end, 200, "the round ends")
check(state:GetAttribute("Winner") ~= nil, `someone wins: {state:GetAttribute("Reason")}`)
check(player:GetAttribute("RoundsPlayed") == 1, "the round is counted")
Mock.RunUntil(function()
	return false
end, 0.3)
request:FireServer("GoAgain")
check(player:GetAttribute("GoAgainCount") == 1, "Go again is counted")
waitFor(function()
	return phase() == "HeadStart" and state:GetAttribute("Round") == 2
end, 5, "Go again starts the next round early")
check(player:GetAttribute("Role") == "Guard", "roles swap in round two")
check(root(player).Anchored, "the guard waits during the head start")
waitFor(function()
	return phase() == "Playing"
end, 10, "the guard is released")
check(not root(player).Anchored, "the guard can move")

local function findStatue(isThief)
	for _, statue in gallery.Statues:GetChildren() do
		if (statue:GetAttribute("StartedAt") ~= nil) == isThief then
			return statue:GetAttribute("PlinthIndex")
		end
	end
	return nil
end
local real = findStatue(false)
teleport(player, Layout.Exits[if Layout.Plinths[real].Position.X > 0 then 1 else 2])
send("AccuseStatue", real)
check(state:GetAttribute("Accusations") == Config.Guard.Accusations, "far accusations do not count")
teleport(player, Layout.PlinthApproach(real))
Mock.RunUntil(function()
	return false
end, 1.6)
real = findStatue(false)
teleport(player, Layout.PlinthApproach(real))
local left = state:GetAttribute("Accusations")
send("AccuseStatue", real)
check(state:GetAttribute("Accusations") == left - 1, "accusing a real statue costs an accusation")
send("AccuseStatue", real)
check(state:GetAttribute("Accusations") == left - 1, "accusations have a cooldown")
teleport(player, roblox.Vector3.zero)
waitFor(function()
	local found = findStatue(true)
	if found then
		teleport(player, Layout.PlinthApproach(found))
		request:FireServer("AccuseStatue", found)
	end
	for _, model in workspace:GetChildren() do
		if model:IsA("Model") and model:GetAttribute("Status") == "Caught" then
			return true
		end
	end
	return phase() == "Results"
end, 120, "accusing a posed thief catches them")
check(state:GetAttribute("Accusations") == left - 1, "a correct accusation is free")
waitFor(function()
	return phase() == "Results"
end, 200, "round two ends")
waitFor(function()
	return state:GetAttribute("Round") == 3
end, 12, "round three starts by itself")
check(player:GetAttribute("GoAgainCount") == 1, "an automatic start is not counted as Go again")
check(player:GetAttribute("GoAgainOffers") == 2, "both offers are counted")
check(sawDark, "the lights go out during a round")
print(`{passed} checks passed`)
