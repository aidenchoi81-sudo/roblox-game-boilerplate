--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Drive = require(Shared:WaitForChild("Drive")) :: any
local Orbit = require(Shared:WaitForChild("Orbit")) :: any
local Reel = require(Shared:WaitForChild("Reel")) :: any
local Storm = require(Shared:WaitForChild("Storm")) :: any

export type Loot = {
	Id: number,
	Kind: string,
	State: string,
	Orbit: { Radius: number, Height: number, Speed: number, Phase: number },
	Reel: { Progress: number, Tension: number },
	HookedAt: number,
	Shooter: number,
	Muzzle: number,
	Slot: number,
}

export type Rider = { UserId: number, IsDriver: boolean, Muzzle: number, IsBeginner: boolean }

export type World = {
	TruckPosition: Vector3,
	TruckVelocity: Vector3,
	Riders: { Rider },
}

export type Emit = (name: string, ...any) -> ()

type Shot = { LootId: number, HitsAt: number, Rider: Rider }

local Match = {}
Match.__index = Match

local function flatDistance(first: Vector3, second: Vector3): number
	return Vector3.new(first.X - second.X, 0, first.Z - second.Z).Magnitude
end

function Match.new(random: Random, emit: Emit, now: number)
	local self = setmetatable({
		Phase = "Break",
		PhaseEndsAt = now + 1,
		StormNumber = 0,
		Storm = Storm.New(-math.pi / 2, 1),
		Elapsed = 0,
		HasDeparted = false,
		HasNoticed = false,
		Lift = 0,
		Loot = {} :: { [number]: Loot },
		Banked = 0,
		_random = random,
		_emit = emit,
		_nextLootId = 0,
		_shots = {} :: { [number]: Shot },
		_holding = {} :: { [number]: boolean },
		_nextShotAt = {} :: { [number]: number },
		_boarded = {} :: { [number]: boolean },
	}, Match)
	return self
end

export type Match = typeof(Match.new(Random.new(), function(_name: string, ...: any) end, 0))

function Match.CargoWeight(self: Match): number
	local weight = 0
	for _, loot in self.Loot do
		if loot.State == "Bed" then
			weight += Config.Kinds[loot.Kind].Weight
		end
	end
	return weight
end

function Match.CargoCount(self: Match): number
	local count = 0
	for _, loot in self.Loot do
		if loot.State == "Bed" then
			count += 1
		end
	end
	return count
end

function Match.LineFor(self: Match, userId: number): Loot?
	for _, loot in self.Loot do
		if loot.State == "Line" and loot.Shooter == userId then
			return loot
		end
	end
	return nil
end

function Match.HasLine(self: Match): boolean
	for _, loot in self.Loot do
		if loot.State == "Line" then
			return true
		end
	end
	return false
end

function Match._freeSlot(self: Match): number?
	local taken: { [number]: boolean } = {}
	for _, loot in self.Loot do
		if loot.State == "Bed" then
			taken[loot.Slot] = true
		end
	end
	for slot = 1, #Config.Truck.Slots do
		if not taken[slot] then
			return slot
		end
	end
	return nil
end

function Match._startStorm(self: Match)
	for id, loot in self.Loot do
		if loot.State ~= "Display" then
			self.Loot[id] = nil
		end
	end
	self.StormNumber += 1
	self.Phase = "Storm"
	self.Elapsed = 0
	self.HasDeparted = false
	self.HasNoticed = false
	self.Lift = 0
	self._shots = {}
	self._holding = {}
	self._boarded = {}
	local direction = if self._random:NextInteger(0, 1) == 0 then -1 else 1
	local angle = math.pi / 2 + self._random:NextNumber(-0.7, 0.7)
	self.Storm = Storm.New(angle, direction)
	for _, kindName in Config.KindOrder do
		local kind = Config.Kinds[kindName]
		local offset = self._random:NextNumber(0, math.pi * 2)
		for index = 1, kind.Count do
			self._nextLootId += 1
			self.Loot[self._nextLootId] = {
				Id = self._nextLootId,
				Kind = kindName,
				State = "Orbit",
				Orbit = {
					Radius = kind.Radius,
					Height = kind.Height,
					Speed = kind.Speed * direction,
					Phase = offset + index / kind.Count * math.pi * 2,
				},
				Reel = { Progress = 0, Tension = 0 },
				HookedAt = 0,
				Shooter = 0,
				Muzzle = 1,
				Slot = 0,
			}
		end
	end
	self._emit("StormStarted", self.StormNumber)
end

function Match._endStorm(self: Match, outcome: string, now: number, breakTime: number)
	self.Phase = "Break"
	self.PhaseEndsAt = now + breakTime
	self._shots = {}
	self.Lift = 0
	for id, loot in self.Loot do
		if loot.State == "Line" then
			loot.State = "Orbit"
		elseif loot.State == "Bed" and outcome ~= "Banked" then
			self.Loot[id] = nil
		end
	end
end

function Match._bank(self: Match, now: number)
	local kinds: { string } = {}
	local capacity = Config.Map.DisplayColumns * Config.Map.DisplayRows
	for _, loot in self.Loot do
		if loot.State == "Bed" then
			table.insert(kinds, loot.Kind)
			local displaySlot = self.Banked % capacity + 1
			for id, other in self.Loot do
				if other.State == "Display" and other.Slot == displaySlot then
					self.Loot[id] = nil
				end
			end
			self.Banked += 1
			loot.State = "Display"
			loot.Slot = displaySlot
		end
	end
	self:_endStorm("Banked", now, Config.Round.BreakTime)
	self._emit("Banked", kinds, self:_boardedIds())
end

function Match._boardedIds(self: Match): { number }
	local ids: { number } = {}
	for userId in self._boarded do
		table.insert(ids, userId)
	end
	return ids
end

function Match._throw(self: Match, now: number)
	self.Phase = "Thrown"
	self.PhaseEndsAt = now + Config.Round.ThrowTime
	self._shots = {}
	self.Lift = 1
	local kinds: { string } = {}
	for id, loot in self.Loot do
		if loot.State == "Bed" then
			table.insert(kinds, loot.Kind)
			self.Loot[id] = nil
		elseif loot.State == "Line" then
			loot.State = "Orbit"
		end
	end
	self._emit("Thrown", kinds, self:_boardedIds())
end

function Match.Fire(self: Match, now: number, world: World, rider: Rider, lootId: number): boolean
	if self.Phase ~= "Storm" or now < (self._nextShotAt[rider.UserId] or 0) then
		return false
	end
	if self:LineFor(rider.UserId) or self._shots[rider.UserId] then
		return false
	end
	local settings = Config.Harpoon
	if rider.IsDriver and world.TruckVelocity.Magnitude > settings.DriverMaxSpeed + settings.ServerGrace then
		return false
	end
	self._nextShotAt[rider.UserId] = now + settings.Cooldown
	local loot = self.Loot[lootId]
	if not loot or loot.State ~= "Orbit" then
		return false
	end
	local position = Orbit.Position(loot.Orbit, self.Storm.Position, now)
	local distance = (position - world.TruckPosition).Magnitude
	if distance > settings.Range + settings.ServerGrace then
		return false
	end
	local travel = distance / settings.Speed
	self._shots[rider.UserId] = { LootId = lootId, HitsAt = now + travel, Rider = rider }
	self._emit("Shot", rider.UserId, lootId, rider.Muzzle, travel)
	return true
end

function Match.Hold(self: Match, userId: number, isHolding: boolean)
	if isHolding then
		self._holding[userId] = true
	else
		self._holding[userId] = nil
	end
end

function Match.Forget(self: Match, userId: number)
	self._holding[userId] = nil
	self._shots[userId] = nil
	self._nextShotAt[userId] = nil
	self._boarded[userId] = nil
	local loot = self:LineFor(userId)
	if loot then
		loot.State = "Orbit"
	end
end

function Match._stepShots(self: Match, now: number)
	for userId, shot in self._shots do
		if now < shot.HitsAt then
			continue
		end
		self._shots[userId] = nil
		local loot = self.Loot[shot.LootId]
		if loot and loot.State == "Orbit" and self:_canLoad() then
			loot.Reel = { Progress = 0, Tension = 0 }
			loot.HookedAt = now
			loot.Shooter = userId
			loot.Muzzle = shot.Rider.Muzzle
			loot.State = "Line"
			self._emit("Hooked", userId, loot.Id)
		else
			self._emit("Missed", userId)
		end
	end
end

function Match._canLoad(self: Match): boolean
	local used = self:CargoCount()
	for _, loot in self.Loot do
		if loot.State == "Line" then
			used += 1
		end
	end
	return used < #Config.Truck.Slots
end

function Match._stepLines(self: Match, now: number, dt: number, world: World)
	local aboard: { [number]: boolean } = {}
	for _, rider in world.Riders do
		aboard[rider.UserId] = true
	end
	for _, loot in self.Loot do
		if loot.State ~= "Line" then
			continue
		end
		local isHolding = self._holding[loot.Shooter] == true
		local snapAt = 1 + Config.Reel.ServerGrace
		local outcome = Reel.Step(loot.Reel, loot.Kind, isHolding, now - loot.HookedAt, dt, snapAt)
		local anchor = Orbit.Position(loot.Orbit, self.Storm.Position, now)
		local isTooFar = (anchor - world.TruckPosition).Magnitude > Config.Harpoon.BreakDistance
		local slot = if outcome == "Landed" then self:_freeSlot() else nil
		if slot then
			loot.Slot = slot
			loot.State = "Bed"
			self.HasNoticed = true
			self._emit("Landed", loot.Shooter, loot.Id, loot.Kind)
		elseif outcome == "Snapped" or isTooFar or not aboard[loot.Shooter] then
			loot.State = "Orbit"
			self._emit("Snapped", loot.Shooter, loot.Id)
		end
	end
end

function Match.Step(self: Match, now: number, dt: number, world: World)
	if self.Phase == "Break" then
		if now >= self.PhaseEndsAt then
			self:_startStorm()
		end
		return
	elseif self.Phase == "Thrown" then
		if now >= self.PhaseEndsAt then
			self._emit("ThrowFinished")
			self:_endStorm("Thrown", now, Config.Round.BreakTime)
		end
		return
	end

	local yardDistance = flatDistance(world.TruckPosition, Vector3.zero)
	local isInYard = yardDistance < Config.Map.YardRadius
	if not isInYard then
		for _, rider in world.Riders do
			if not self._boarded[rider.UserId] then
				self._boarded[rider.UserId] = true
				self._emit("RunJoined", rider.UserId)
			end
		end
		if #world.Riders > 0 then
			self.HasDeparted = true
		end
	end
	if self.HasDeparted then
		self.Elapsed += dt
	end

	local isBeginner = #world.Riders > 0
	for _, rider in world.Riders do
		isBeginner = isBeginner and rider.IsBeginner
	end

	local weight = self:CargoWeight()
	Storm.Step(self.Storm, dt, {
		Position = world.TruckPosition,
		Velocity = world.TruckVelocity,
		IsHunted = self.HasNoticed,
		HasLine = self:HasLine(),
		Weight = weight,
		TopSpeed = Drive.TopSpeed(weight, false),
		Elapsed = self.Elapsed,
	})
	self:_stepShots(now)
	self:_stepLines(now, dt, world)

	if isInYard and self:CargoCount() > 0 then
		self:_bank(now)
		return
	end

	local settings = Config.Storm
	local stormDistance = flatDistance(world.TruckPosition, self.Storm.Position)
	if stormDistance < settings.DangerRadius and #world.Riders > 0 then
		local closeness = 1 + 0.5 * (1 - stormDistance / settings.DangerRadius)
		local liftTime = settings.LiftTime * (if isBeginner then settings.BeginnerLift else 1)
		self.Lift += dt / liftTime * closeness
		if self.Lift >= 1 then
			self:_throw(now)
			return
		end
	else
		self.Lift = math.max(self.Lift - dt * settings.LiftRecover, 0)
	end

	if self.Elapsed >= Config.Round.FadeAt then
		self:_endStorm("Faded", now, Config.Round.BreakTime)
		self._emit("Faded", self:_boardedIds())
	end
end

return Match
