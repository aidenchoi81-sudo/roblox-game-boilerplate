--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Bodies = require(script.Parent.Bodies)
local BotGuard = require(script.Parent.BotGuard)
local BotThief = require(script.Parent.BotThief)
local GalleryBuilder = require(script.Parent.GalleryBuilder)
local Match = require(script.Parent.Match)
local Playtest = require(script.Parent.Playtest)
local Roster = require(script.Parent.Roster)
local Types = require(script.Parent.Types)

local RoundService = {}

local botNames = { "Pip", "Moss", "Juno", "Bram", "Olive", "Fig" }
local requestInterval = 0.1
local allCaughtReason = "Every player was caught"

local match: Match.Match
local state: Folder
local roundNumber = 0
local playerBodies: { [Player]: Types.Body } = {}
local botBodies: { [string]: Types.Body } = {}
local lastRequest: { [Player]: number } = {}
local blackoutThread: thread? = nil

local function setPhase(phase: string, seconds: number)
	state:SetAttribute("EndsAt", match:Now() + seconds)
	state:SetAttribute("Phase", phase)
end

local function playerBody(player: Player): Types.Body?
	local body = playerBodies[player]
	if body and Bodies.IsAlive(body) then
		return body
	end
	local loaded = Bodies.ForPlayer(player)
	if loaded and player.Parent then
		playerBodies[player] = loaded
		return loaded
	end
	return nil
end

local function spareBot(): (string, Types.Body)
	for _, name in botNames do
		local isUsed = false
		for _, actor in match.Actors do
			if actor.Body == botBodies[name] then
				isUsed = true
				break
			end
		end
		if not isUsed then
			local existing = botBodies[name]
			if existing and Bodies.IsAlive(existing) then
				return name, existing
			end
			if existing then
				Bodies.Destroy(existing)
			end
			local body = Bodies.ForBot(name)
			botBodies[name] = body
			return name, body
		end
	end
	error("More actors than bot names")
end

local function park(body: Types.Body)
	Bodies.SetHidden(body, false)
	Bodies.Freeze(body, true)
	body.Model:SetAttribute("Role", nil)
	Bodies.Place(body, Vector3.new(0, -60, 0), Vector3.new(0, 0, -1))
end

local function loadBodies(players: { Player })
	local pending = #players
	for _, player in players do
		task.spawn(function()
			playerBody(player)
			pending -= 1
		end)
	end
	local deadline = os.clock() + 12
	while pending > 0 and os.clock() < deadline do
		task.wait()
	end
end

local function setUpRound()
	roundNumber += 1
	loadBodies(Players:GetPlayers())
	local ready: { Player } = {}
	for _, player in Players:GetPlayers() do
		local body = playerBodies[player]
		if body and Bodies.IsAlive(body) and #ready < Config.Round.ActorCount then
			table.insert(ready, player)
		end
	end
	match:Reset()
	for _, body in botBodies do
		park(body)
	end
	for _, entry in Roster.Next(ready, roundNumber) do
		local player = entry.Player
		if player and playerBodies[player] then
			match:AddActor(player.DisplayName, entry.Role, playerBodies[player], player)
		else
			local name, body = spareBot()
			match:AddActor(name, entry.Role, body, nil)
		end
	end
	for _, actor in match.Actors do
		Bodies.Freeze(actor.Body, actor.Role == "Guard")
	end
	state:SetAttribute("Round", roundNumber)
	state:SetAttribute("Winner", nil)
	state:SetAttribute("Reason", nil)
	state:SetAttribute("Lights", "On")
end

local function setLights(mode: string)
	state:SetAttribute("Lights", mode)
	local guard = match:Guard()
	local light = if guard then guard.Body.Light else nil
	if light then
		light.Enabled = mode ~= "Off"
	end
end

local function runBlackouts()
	while true do
		task.wait(Config.Blackout.EverySeconds - Config.Blackout.FlickerSeconds)
		setLights("Flicker")
		task.wait(Config.Blackout.FlickerSeconds)
		setLights("Off")
		task.wait(Config.Blackout.DarkSeconds / 2)
		match:ShuffleStatues()
		task.wait(Config.Blackout.DarkSeconds / 2)
		setLights("On")
	end
end

local function respawn(actor: Types.Actor)
	local player = actor.Player
	if actor.IsRespawning or not player then
		return
	end
	actor.IsRespawning = true
	match:Unpose(actor)
	match:DropPainting(actor, "Wall")
	task.spawn(function()
		local body = playerBody(player)
		if body and actor.Player == player then
			match:Embody(actor, body, player)
			local position, facing = match:SpawnFrame(actor)
			Bodies.Place(body, position, facing)
			Bodies.Freeze(body, not match.IsActive or actor.Status == "Caught")
		end
		actor.IsRespawning = false
	end)
end

local function step(dt: number)
	for _, actor in match.Actors do
		if actor.Player then
			if not Bodies.IsAlive(actor.Body) then
				respawn(actor)
			end
		elseif actor.Role == "Thief" then
			BotThief.Think(match, actor)
		elseif not actor.Body.Root.Anchored then
			BotGuard.Think(match, actor, dt)
		end
	end
	match:BankPaintings()
end

local function judge(endsAt: number)
	local thieves, humanThieves = match:CountThieves()
	local guard = match:Guard()
	if match.Stolen >= Config.Round.PaintingsToWin then
		match:Finish("Thief", `{Config.Round.PaintingsToWin} paintings stolen`)
	elseif thieves == 0 then
		match:Finish("Guard", "Every thief was caught")
	elseif humanThieves == 0 and not (guard and guard.Player) then
		match:Finish("Guard", allCaughtReason)
	elseif match:Now() >= endsAt then
		match:Finish("Guard", "Time ran out")
	end
end

local function playRound()
	match.IsActive = true
	setPhase("HeadStart", Config.Round.HeadStartSeconds)
	local guardFreeAt = match:Now() + Config.Round.HeadStartSeconds
	local endsAt = guardFreeAt + Config.Round.Seconds
	local isGuardFree = false
	while match.IsActive and #Players:GetPlayers() > 0 do
		local dt = task.wait(Config.Bots.ThinkSeconds)
		if not isGuardFree and match:Now() >= guardFreeAt then
			isGuardFree = true
			local guard = match:Guard()
			if guard then
				Bodies.Freeze(guard.Body, false)
			end
			setPhase("Playing", Config.Round.Seconds)
			if Config.Blackout.Enabled then
				blackoutThread = task.spawn(runBlackouts)
			end
		end
		step(dt)
		judge(endsAt)
	end
	match.IsActive = false
	if blackoutThread then
		task.cancel(blackoutThread)
		blackoutThread = nil
	end
	setLights("On")
end

local function showResults()
	if match.Reason == allCaughtReason then
		task.wait(Config.Round.AllHumansCaughtSeconds)
	end
	for _, actor in match.Actors do
		if Bodies.IsAlive(actor.Body) then
			Bodies.Stop(actor.Body)
			Bodies.Freeze(actor.Body, true)
		end
		if actor.Player then
			Playtest.RoundFinished(actor.Player, actor.Role == "Guard")
		end
	end
	state:SetAttribute("Winner", match.Winner)
	state:SetAttribute("Reason", match.Reason)
	setPhase("Results", Config.Round.ResultsSeconds)
	print(
		`[Freeze] Round {roundNumber}: {match.Winner or "Nobody"} won, {match.Reason}.`
			.. ` Stolen {match.Stolen}, accusations left {match.Accusations}`
	)
	local deadline = match:Now() + Config.Round.ResultsSeconds
	while match:Now() < deadline and not Playtest.IsEveryoneReady() do
		task.wait(0.1)
	end
	Playtest.CloseOffers()
end

local function joinRunningRound(player: Player)
	if not match.IsActive then
		return
	end
	local endsAt = state:GetAttribute("EndsAt") :: number
	local isTooLate = state:GetAttribute("Phase") == "Playing"
		and endsAt - match:Now() < Config.Round.LateJoinCutoffSeconds
	local body = playerBody(player)
	if not body or isTooLate or not match.IsActive or match:ActorOf(player) then
		return
	end
	for _, actor in match.Actors do
		if actor.Role == "Thief" and not actor.Player and actor.Status == "Free" and not actor.Carrying then
			local botBody = actor.Body
			actor.Name = player.DisplayName
			match:Embody(actor, body, player)
			park(botBody)
			local position, facing = match:SpawnFrame(actor)
			Bodies.Place(body, position, facing)
			Bodies.Freeze(body, false)
			return
		end
	end
end

local function handToBot(player: Player)
	local actor = match:ActorOf(player)
	if not actor then
		return
	end
	local position, facing = Bodies.Position(actor.Body), Bodies.Facing(actor.Body)
	local wasFrozen = actor.Body.Root.Anchored and actor.Status ~= "Posed"
	match:Unpose(actor)
	local _, body = spareBot()
	match:Embody(actor, body, nil)
	Bodies.Place(body, position, facing)
	Bodies.Freeze(body, wasFrozen)
end

local function onPlayerAdded(player: Player)
	player:SetAttribute("Role", "Watching")
	Playtest.Add(player)
	joinRunningRound(player)
end

local function onPlayerRemoving(player: Player)
	handToBot(player)
	Playtest.Remove(player)
	Roster.Forget(player)
	playerBodies[player] = nil
	lastRequest[player] = nil
end

local function isIndex(value: unknown): boolean
	return type(value) == "number" and value % 1 == 0 and value >= 1
end

local function onRequest(player: Player, kind: unknown, first: unknown, second: unknown)
	local now = os.clock()
	if now - (lastRequest[player] or 0) < requestInterval then
		return
	end
	lastRequest[player] = now
	if kind == "GoAgain" then
		if state:GetAttribute("Phase") == "Results" then
			Playtest.GoAgain(player)
		end
		return
	end
	local actor = match:ActorOf(player)
	if not actor then
		return
	end
	if kind == "StepDown" then
		match:TryStepDown(actor)
	elseif not isIndex(first) then
		return
	elseif kind == "Pose" and isIndex(second) then
		match:TryPose(actor, first :: number, second :: number)
	elseif kind == "AccuseStatue" then
		match:TryAccuseStatue(actor, first :: number)
	elseif kind == "AccuseRunner" then
		match:TryAccuseRunner(actor, first :: number)
	end
end

function RoundService.Start()
	Bodies.Setup()
	state = Instance.new("Folder")
	state.Name = "RoundState"
	state:SetAttribute("Phase", "Waiting")
	state:SetAttribute("Lights", "On")
	local moment = Instance.new("RemoteEvent")
	moment.Name = "Moment"
	local request = Instance.new("RemoteEvent")
	request.Name = "Request"
	local gallery = GalleryBuilder.Build()
	match = Match.new(gallery, state, moment)
	for index, painting in gallery.Paintings do
		painting.Prompt.Triggered:Connect(function(player: Player)
			local actor = match:ActorOf(player)
			if actor then
				match:TrySteal(actor, index)
			end
		end)
	end
	request.OnServerEvent:Connect(onRequest)
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	moment.Parent = ReplicatedStorage
	request.Parent = ReplicatedStorage
	state.Parent = ReplicatedStorage

	while true do
		while #Players:GetPlayers() == 0 do
			task.wait(0.2)
		end
		setUpRound()
		if #Players:GetPlayers() > 0 then
			playRound()
			showResults()
		end
	end
end

return RoundService
