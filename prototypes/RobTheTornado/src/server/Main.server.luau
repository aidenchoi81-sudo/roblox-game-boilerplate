--!strict

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local MapBuilder = require(script.Parent:WaitForChild("MapBuilder"))
local Match = require(script.Parent:WaitForChild("Match"))
local TruckBuilder = require(script.Parent:WaitForChild("TruckBuilder"))

PhysicsService:RegisterCollisionGroup("Truck")
PhysicsService:RegisterCollisionGroup("Characters")
PhysicsService:CollisionGroupSetCollidable("Truck", "Characters", false)

local preview = workspace:FindFirstChild("Preview")
if preview then
	preview:Destroy()
end
if not workspace:FindFirstChild("Map") then
	MapBuilder.Build()
end
local truck = TruckBuilder.Build()
local root = truck.Root

local state = Instance.new("Folder")
state.Name = "State"
local lootFolder = Instance.new("Folder")
lootFolder.Name = "Loot"
lootFolder.Parent = state
local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
local function remote(name: string): RemoteEvent
	local event = Instance.new("RemoteEvent")
	event.Name = name
	event.Parent = remotes
	return event
end
local fireRemote = remote("Fire")
local holdRemote = remote("Hold")
local effectRemote = remote("Effect")
local testRemote = remote("Test")

local function now(): number
	return workspace:GetServerTimeNow()
end

local function seatOf(player: Player): Seat?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	if seat and seat:IsA("Seat") and seat:IsDescendantOf(truck.Model) then
		return seat
	end
	return nil
end

local function driver(): Player?
	local occupant = truck.Seats[1].Occupant
	return if occupant and occupant.Parent then Players:GetPlayerFromCharacter(occupant.Parent) else nil
end

local function numberOf(player: Player, name: string): number
	local value = player:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

local function add(player: Player, name: string)
	player:SetAttribute(name, numberOf(player, name) + 1)
end

local function riderFor(player: Player): Match.Rider?
	local seat = seatOf(player)
	if not seat then
		return nil
	end
	local muzzle = seat:GetAttribute("Muzzle")
	return {
		UserId = player.UserId,
		IsDriver = seat.Name == "Driver",
		Muzzle = if type(muzzle) == "number" then muzzle else 1,
		IsBeginner = numberOf(player, "Runs") <= 1,
	}
end

local function world(): Match.World
	local riders: { Match.Rider } = {}
	for _, player in Players:GetPlayers() do
		local rider = riderFor(player)
		if rider then
			table.insert(riders, rider)
		end
	end
	return {
		TruckPosition = root.Position,
		TruckVelocity = root.AssemblyLinearVelocity,
		Riders = riders,
	}
end

local function claimTruck()
	if root.Anchored then
		return
	end
	root:SetNetworkOwner(driver())
end

local function placeTruck(at: CFrame)
	root.Anchored = true
	root.CFrame = at
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	state:SetAttribute("Placement", (state:GetAttribute("Placement") :: number) + 1)
	task.delay(0.15, function()
		root.Anchored = false
		claimTruck()
	end)
end

local function report(player: Player)
	local joinedAt = numberOf(player, "JoinedAt")
	print(
		string.format(
			"[Rob the Tornado] %s: runs %d, banked %d, thrown %d, went again %d of %d storms, played %d s",
			player.Name,
			numberOf(player, "Runs"),
			numberOf(player, "Banks"),
			numberOf(player, "Throws"),
			numberOf(player, "WentAgain"),
			numberOf(player, "Offers"),
			now() - joinedAt
		)
	)
end

local function forEachId(ids: { number }, action: (player: Player) -> ())
	for _, userId in ids do
		local player = Players:GetPlayerByUserId(userId)
		if player then
			action(player)
		end
	end
end

local handlers: { [string]: (...any) -> () } = {
	StormStarted = function()
		for _, player in Players:GetPlayers() do
			if numberOf(player, "Runs") > 0 then
				add(player, "Offers")
			end
		end
		local fromYard = (root.Position * Vector3.new(1, 0, 1)).Magnitude
		if fromYard > 350 or (fromYard > Config.Map.YardRadius and not driver()) then
			placeTruck(Config.Map.TruckSpawn)
		end
	end,
	RunJoined = function(userId: number)
		forEachId({ userId }, function(player)
			if
				numberOf(player, "Runs") > 0
				and numberOf(player, "Offers") > numberOf(player, "WentAgain")
			then
				add(player, "WentAgain")
			end
			add(player, "Runs")
		end)
	end,
	Banked = function(_kinds: { string }, ids: { number })
		forEachId(ids, function(player)
			add(player, "Banks")
			report(player)
		end)
	end,
	Thrown = function(_kinds: { string }, ids: { number })
		state:SetAttribute("ThrowFrom", root.CFrame)
		state:SetAttribute("ThrowAt", now())
		root.Anchored = true
		forEachId(ids, function(player)
			add(player, "Throws")
			report(player)
		end)
	end,
	ThrowFinished = function()
		placeTruck(Config.Map.TruckSpawn)
	end,
	Faded = function(ids: { number })
		forEachId(ids, report)
	end,
}

state:SetAttribute("Placement", 0)

local match = Match.new(Random.new(), function(name: string, ...: any)
	local handler = handlers[name]
	if handler then
		handler(...)
	end
	effectRemote:FireAllClients(name, ...)
end, now())

local lootRecords: { [number]: Configuration } = {}

local function createRecord(id: number, loot: Match.Loot): Configuration
	local record = Instance.new("Configuration")
	record.Name = tostring(id)
	record:SetAttribute("Kind", loot.Kind)
	record:SetAttribute("Radius", loot.Orbit.Radius)
	record:SetAttribute("Height", loot.Orbit.Height)
	record:SetAttribute("Speed", loot.Orbit.Speed)
	record:SetAttribute("Phase", loot.Orbit.Phase)
	lootRecords[id] = record
	return record
end

local function syncLoot()
	for id, record in lootRecords do
		if not match.Loot[id] then
			record:Destroy()
			lootRecords[id] = nil
		end
	end
	for id, loot in match.Loot do
		local record = lootRecords[id] or createRecord(id, loot)
		record:SetAttribute("Slot", loot.Slot)
		record:SetAttribute("Shooter", loot.Shooter)
		record:SetAttribute("Muzzle", loot.Muzzle)
		record:SetAttribute("HookedAt", loot.HookedAt)
		record:SetAttribute("Progress", loot.Reel.Progress)
		record:SetAttribute("Tension", loot.Reel.Tension)
		record:SetAttribute("State", loot.State)
		if not record.Parent then
			record.Parent = lootFolder
		end
	end
end

local function syncState()
	state:SetAttribute("Phase", match.Phase)
	state:SetAttribute("PhaseEndsAt", match.PhaseEndsAt)
	state:SetAttribute("StormPosition", match.Storm.Position)
	state:SetAttribute("StormVelocity", match.Storm.Velocity)
	state:SetAttribute("StormAt", now())
	state:SetAttribute("Charge", match.Storm.Charge)
	state:SetAttribute("Noticed", match.HasNoticed)
	state:SetAttribute("Lift", match.Lift)
	state:SetAttribute("Elapsed", math.floor(match.Elapsed))
	state:SetAttribute("Cargo", match:CargoCount())
	state:SetAttribute("Weight", match:CargoWeight())
	state:SetAttribute("HasLine", match:HasLine())
	truck.Prompts[truck.Seats[1]].Enabled = truck.Seats[1].Occupant == nil
	local hasFreeSeat = false
	for index = 2, #truck.Seats do
		hasFreeSeat = hasFreeSeat or truck.Seats[index].Occupant == nil
	end
	truck.Prompts[truck.Seats[2]].Enabled = hasFreeSeat
end

local function sit(player: Player, first: number, last: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or seatOf(player) or match.Phase == "Thrown" then
		return
	end
	for index = first, last do
		local seat = truck.Seats[index]
		if not seat.Occupant then
			seat:Sit(humanoid)
			return
		end
	end
end

truck.Prompts[truck.Seats[1]].Triggered:Connect(function(player: Player)
	sit(player, 1, 1)
end)
truck.Prompts[truck.Seats[2]].Triggered:Connect(function(player: Player)
	sit(player, 2, #truck.Seats)
end)
truck.Seats[1]:GetPropertyChangedSignal("Occupant"):Connect(function()
	claimTruck()
	task.delay(0.25, claimTruck)
end)

local function setUpCharacter(character: Model)
	local function group(part: Instance)
		if part:IsA("BasePart") then
			part.CollisionGroup = "Characters"
		end
	end
	for _, descendant in character:GetDescendants() do
		group(descendant)
	end
	character.DescendantAdded:Connect(group)
end

local function setUpPlayer(player: Player)
	player:SetAttribute("JoinedAt", now())
	for _, name in { "Runs", "Banks", "Throws", "WentAgain", "Offers" } do
		player:SetAttribute(name, 0)
	end
	player.CharacterAdded:Connect(setUpCharacter)
	if player.Character then
		setUpCharacter(player.Character)
	end
end

Players.PlayerAdded:Connect(setUpPlayer)
for _, player in Players:GetPlayers() do
	setUpPlayer(player)
end
Players.PlayerRemoving:Connect(function(player: Player)
	report(player)
	match:Forget(player.UserId)
end)

fireRemote.OnServerEvent:Connect(function(player: Player, lootId: unknown)
	local rider = riderFor(player)
	if rider and type(lootId) == "number" then
		match:Fire(now(), world(), rider, lootId)
	end
end)
holdRemote.OnServerEvent:Connect(function(player: Player, isHolding: unknown)
	match:Hold(player.UserId, isHolding == true)
end)

local tests: { [string]: () -> () } = {
	StormHere = function()
		match.Storm.Position = Vector3.new(0, 0, -190)
		match.HasNoticed = true
	end,
	FillTruck = function()
		for _, loot in match.Loot do
			local slot = match:_freeSlot()
			if slot and loot.State == "Orbit" then
				loot.Slot = slot
				loot.State = "Bed"
			end
		end
		match.HasNoticed = true
	end,
	Throw = function()
		match:_throw(now())
	end,
	EndStorm = function()
		match.Elapsed = Config.Round.FadeAt
	end,
}
testRemote.OnServerEvent:Connect(function(_player: Player, name: unknown)
	if RunService:IsStudio() and type(name) == "string" and tests[name] and match.Phase == "Storm" then
		tests[name]()
	end
end)

local sinceSync = 0
RunService.Heartbeat:Connect(function(dt: number)
	match:Step(now(), math.min(dt, 0.1), world())
	sinceSync += dt
	if sinceSync >= 1 / 20 then
		sinceSync = 0
		syncLoot()
		syncState()
	end
end)

syncState()
state.Parent = ReplicatedStorage
remotes.Parent = ReplicatedStorage
