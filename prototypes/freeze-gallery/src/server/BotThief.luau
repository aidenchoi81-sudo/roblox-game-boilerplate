--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Figure = require(Shared.Figure)
local Layout = require(Shared.Layout)
local Navigation = require(Shared.Navigation)
local Sight = require(Shared.Sight)
local Bodies = require(script.Parent.Bodies)
local Match = require(script.Parent.Match)
local Types = require(script.Parent.Types)

local BotThief = {}

local bots = Config.Bots
local arriveDistance = 2.2

local function isWatched(guard: Types.Actor?, position: Vector3): (boolean, number)
	if not guard then
		return false, math.huge
	end
	local from = Bodies.Position(guard.Body)
	local distance = Sight.Distance(from, position)
	local isSeen = Sight.CanSee(
		from,
		Bodies.Facing(guard.Body),
		position,
		Config.Guard.ViewRange,
		Config.Guard.ViewHalfAngle
	)
	return isSeen, distance
end

local function pickPainting(match: Match.Match, actor: Types.Actor, guard: Types.Actor?): number?
	local taken: { [number]: boolean } = {}
	for _, other in match.Actors do
		if
			other ~= actor
			and other.Status ~= "Caught"
			and other.Brain.Goal == "Painting"
			and other.Brain.Index
		then
			taken[other.Brain.Index] = true
		end
	end
	local position = Bodies.Position(actor.Body)
	local best: number?, bestScore = nil, -math.huge
	for index, painting in match.Gallery.Paintings do
		if painting.State == "Wall" and not taken[index] then
			local approach = Layout.PaintingApproach(index)
			local guardDistance = if guard then Sight.Distance(Bodies.Position(guard.Body), approach) else 40
			local score = math.min(guardDistance, 45)
				- Sight.Distance(position, approach) * 0.6
				+ match.Random:NextNumber(0, 18)
			if score > bestScore then
				best, bestScore = index, score
			end
		end
	end
	return best
end

local function pickHiding(match: Match.Match, actor: Types.Actor, guardDistance: number): number?
	local position = Bodies.Position(actor.Body)
	local best: number?, bestDistance = nil, math.min(guardDistance * 1.2, 28)
	for _, index in match:FreePlinths() do
		local distance = Sight.Distance(position, Layout.PlinthApproach(index))
		if distance < bestDistance then
			best, bestDistance = index, distance
		end
	end
	return best
end

local function nearestExit(position: Vector3, guard: Types.Actor?): Vector3
	local best, bestScore = Layout.Exits[1], math.huge
	for _, exit in Layout.Exits do
		local guardDistance = if guard then Sight.Distance(Bodies.Position(guard.Body), exit) else 40
		local score = Sight.Distance(position, exit) - math.min(guardDistance, 40)
		if score < bestScore then
			best, bestScore = exit, score
		end
	end
	return best
end

local function setGoal(match: Match.Match, actor: Types.Actor, goal: string, index: number?)
	local brain = actor.Brain
	brain.Goal = goal
	brain.Index = index
	brain.NoticedAt = nil
	brain.Reaction = match.Random:NextNumber(bots.ThiefReactionMin, bots.ThiefReactionMax)
end

local function walkTo(actor: Types.Actor, target: Vector3): boolean
	local position = Bodies.Position(actor.Body)
	if Sight.Distance(position, target) <= arriveDistance then
		Bodies.Stop(actor.Body)
		return true
	end
	Bodies.Walk(actor.Body, Navigation.NextPoint(position, target))
	return false
end

local function thinkPosed(
	match: Match.Match,
	actor: Types.Actor,
	isSeen: boolean,
	distance: number,
	now: number
)
	if now - actor.PosedAt < bots.ThiefMinPoseSeconds then
		return
	end
	local strain = match:StrainOf(actor)
	local isSafe = not isSeen and distance > bots.ThiefSafeRange
	local isDesperate = strain > 0.8 and not isSeen
	if (isSafe or isDesperate) and match.Random:NextNumber() < 0.08 then
		if match:TryStepDown(actor) then
			setGoal(match, actor, "None", nil)
			actor.Brain.WaitUntil = 0
		end
	end
end

function BotThief.Think(match: Match.Match, actor: Types.Actor)
	local brain = actor.Brain
	local now = match:Now()
	local guard = match:Guard()
	local position = Bodies.Position(actor.Body)
	local isSeen, distance = isWatched(guard, position)
	if actor.Status == "Posed" then
		thinkPosed(match, actor, isSeen, distance, now)
		return
	end
	if actor.Status ~= "Free" then
		return
	end

	local isInDanger = isSeen or distance < bots.ThiefDangerRange
	if brain.Goal ~= "Hide" then
		if isInDanger then
			brain.NoticedAt = brain.NoticedAt or now
		else
			brain.NoticedAt = nil
		end
		if brain.NoticedAt and now - brain.NoticedAt >= brain.Reaction then
			local hiding = pickHiding(match, actor, distance)
			if hiding and match:StrainOf(actor) < 0.6 then
				setGoal(match, actor, "Hide", hiding)
			elseif actor.Carrying then
				setGoal(match, actor, "Exit", nil)
			end
		end
	end

	if brain.Goal == "Hide" and brain.Index then
		if match.Gallery.Plinths[brain.Index].Statue then
			setGoal(match, actor, "None", nil)
		elseif walkTo(actor, Layout.PlinthApproach(brain.Index)) then
			match:TryPose(actor, brain.Index, match.Random:NextInteger(1, #Figure.Poses))
		end
		return
	end

	if actor.Carrying then
		if brain.Goal ~= "Exit" then
			setGoal(match, actor, "Exit", nil)
		end
		walkTo(actor, nearestExit(position, guard))
		return
	end

	if brain.Goal ~= "Painting" or not brain.Index then
		setGoal(match, actor, "Painting", pickPainting(match, actor, guard))
		brain.WaitUntil = now + match.Random:NextNumber(bots.ThiefDawdleMin, bots.ThiefDawdleMax)
	end
	if not brain.Index or now < brain.WaitUntil then
		return
	end
	if match.Gallery.Paintings[brain.Index].State ~= "Wall" then
		setGoal(match, actor, "None", nil)
	elseif walkTo(actor, Layout.PaintingApproach(brain.Index)) then
		if not brain.DwellSince then
			brain.DwellSince = now
		elseif now - brain.DwellSince >= Config.Thief.StealSeconds then
			match:TrySteal(actor, brain.Index)
			brain.DwellSince = nil
		end
	else
		brain.DwellSince = nil
	end
end

return BotThief
