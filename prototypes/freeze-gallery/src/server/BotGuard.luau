--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Layout = require(Shared.Layout)
local Navigation = require(Shared.Navigation)
local Sight = require(Shared.Sight)
local Bodies = require(script.Parent.Bodies)
local Match = require(script.Parent.Match)
local Types = require(script.Parent.Types)

local BotGuard = {}

local bots = Config.Bots
local hidingRadius = 13

local function sees(actor: Types.Actor, target: Vector3): boolean
	return Sight.CanSee(
		Bodies.Position(actor.Body),
		Bodies.Facing(actor.Body),
		target,
		Config.Guard.ViewRange,
		Config.Guard.ViewHalfAngle
	)
end

local function walkTo(actor: Types.Actor, target: Vector3, stopWithin: number): boolean
	local position = Bodies.Position(actor.Body)
	if Sight.Distance(position, target) <= stopWithin and Sight.IsClear(position, target) then
		Bodies.Stop(actor.Body)
		return true
	end
	Bodies.Walk(actor.Body, Navigation.NextPoint(position, target))
	return false
end

local function nearestRunner(match: Match.Match, actor: Types.Actor): Types.Actor?
	local position = Bodies.Position(actor.Body)
	local best: Types.Actor?, bestDistance = nil, math.huge
	for _, other in match.Actors do
		if other.Role == "Thief" and other.Status == "Free" and not other.IsRespawning then
			local target = Bodies.Position(other.Body)
			local distance = Sight.Distance(position, target)
			if distance < bestDistance and sees(actor, target) then
				best, bestDistance = other, distance
			end
		end
	end
	return best
end

local function studyStatues(match: Match.Match, actor: Types.Actor, dt: number)
	local suspicion = actor.Brain.Suspicion
	local position = Bodies.Position(actor.Body)
	for index, plinth in match.Gallery.Plinths do
		local value = suspicion[index] or 0
		local target = Layout.Plinths[index].Position
		if not plinth.Statue then
			value = 0
		elseif sees(actor, target) then
			local closeness = 1 - Sight.Distance(position, target) / (Config.Guard.ViewRange * 1.15)
			local gain = match:WobbleOf(index) / Config.Tell.MaxDegrees * bots.GuardTellGain * 4
				+ match.Random:NextNumber(0, 2) * bots.GuardFalseGain
			value = math.min(value + gain * closeness * dt, 1.5)
		else
			value = if value > 0 then math.max(value - bots.GuardForgetPerSecond * dt, 0) else value
		end
		suspicion[index] = value
	end
end

local function mostSuspicious(actor: Types.Actor): number?
	local best: number?, bestValue = nil, 1
	for index, value in actor.Brain.Suspicion do
		if value >= bestValue then
			best, bestValue = index, value
		end
	end
	return best
end

local function suspectHidingSpots(match: Match.Match, actor: Types.Actor, lastSeen: Vector3)
	local suspicion = actor.Brain.Suspicion
	local best: number?, bestDistance = nil, hidingRadius
	for index, plinth in match.Gallery.Plinths do
		local distance = Sight.Distance(lastSeen, Layout.Plinths[index].Position)
		if plinth.Statue and distance < bestDistance then
			best, bestDistance = index, distance
		end
	end
	if best then
		suspicion[best] = (suspicion[best] or 0) + bots.GuardHidingSuspicion
	end
end

local function chase(match: Match.Match, actor: Types.Actor, now: number): boolean
	local brain = actor.Brain
	local runner = nearestRunner(match, actor)
	if runner then
		if brain.ChaseId ~= runner.Id then
			brain.ChaseId = runner.Id
			brain.NoticedAt = now
		end
		local target = Bodies.Position(runner.Body)
		brain.LastSeen = target
		if now - (brain.NoticedAt or now) < bots.GuardReaction then
			return true
		end
		if walkTo(actor, target, Config.Guard.AccuseRange * 0.75) then
			match:TryAccuseRunner(actor, runner.Id)
		end
		return true
	end
	brain.ChaseId = nil
	if brain.LastSeen then
		if walkTo(actor, brain.LastSeen, 5) then
			suspectHidingSpots(match, actor, brain.LastSeen)
			brain.LastSeen = nil
		end
		return true
	end
	return false
end

local function investigate(match: Match.Match, actor: Types.Actor, now: number): boolean
	local brain = actor.Brain
	local index = mostSuspicious(actor)
	if not index or match.Accusations <= 0 then
		brain.DwellSince = nil
		return false
	end
	if walkTo(actor, Layout.Plinths[index].Position, Config.Guard.AccuseRange * 0.7) then
		brain.DwellSince = brain.DwellSince or now
		if now - (brain.DwellSince :: number) >= bots.GuardAccuseDwell then
			match:TryAccuseStatue(actor, index)
			brain.Suspicion[index] = -0.5
			brain.DwellSince = nil
		end
	else
		brain.DwellSince = nil
	end
	return true
end

function BotGuard.Think(match: Match.Match, actor: Types.Actor, dt: number)
	local now = match:Now()
	studyStatues(match, actor, dt)
	if chase(match, actor, now) or investigate(match, actor, now) then
		return
	end
	local brain = actor.Brain
	if walkTo(actor, Layout.Patrol[brain.PatrolIndex], 3) then
		brain.PatrolIndex = match.Random:NextInteger(1, #Layout.Patrol)
	end
end

return BotGuard
