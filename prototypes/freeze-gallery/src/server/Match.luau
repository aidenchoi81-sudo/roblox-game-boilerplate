--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Figure = require(Shared.Figure)
local Layout = require(Shared.Layout)
local Sight = require(Shared.Sight)
local Tells = require(Shared.Tells)
local Bodies = require(script.Parent.Bodies)
local Types = require(script.Parent.Types)

type Actor = Types.Actor

local statueColor = Color3.fromRGB(214, 214, 220)
local penSeconds = 1.5

local Match = {}
Match.__index = Match

type Fields = {
	Gallery: Types.Gallery,
	State: Folder,
	Moment: RemoteEvent,
	Actors: { Actor },
	Random: Random,
	NextId: number,
	Stolen: number,
	Accusations: number,
	LastAccusedAt: number,
	IsActive: boolean,
	Winner: Types.Role?,
	Reason: string,
}

export type Match = typeof(setmetatable({} :: Fields, Match))

function Match.new(gallery: Types.Gallery, state: Folder, moment: RemoteEvent): Match
	return setmetatable(
		{
			Gallery = gallery,
			State = state,
			Moment = moment,
			Actors = {} :: { Actor },
			Random = Random.new(),
			NextId = 0,
			Stolen = 0,
			Accusations = Config.Guard.Accusations,
			LastAccusedAt = 0,
			IsActive = false,
			Winner = nil :: Types.Role?,
			Reason = "",
		} :: Fields,
		Match
	)
end

function Match.Now(_self: Match): number
	return Workspace:GetServerTimeNow()
end

function Match.Publish(_self: Match, actor: Actor)
	local model = actor.Body.Model
	model:SetAttribute("ActorId", actor.Id)
	model:SetAttribute("Role", actor.Role)
	model:SetAttribute("Status", actor.Status)
	local player = actor.Player
	if player then
		player:SetAttribute("Role", actor.Role)
		player:SetAttribute("Status", actor.Status)
		player:SetAttribute("Carrying", actor.Carrying)
		player:SetAttribute("PlinthIndex", actor.PlinthIndex)
	end
end

function Match.Announce(_self: Match, kind: string, position: Vector3?, name: string?)
	_self.Moment:FireAllClients(kind, position, name)
end

function Match.PublishScore(self: Match)
	self.State:SetAttribute("Stolen", self.Stolen)
	self.State:SetAttribute("Accusations", self.Accusations)
end

function Match.ActorOf(self: Match, player: Player): Actor?
	for _, actor in self.Actors do
		if actor.Player == player then
			return actor
		end
	end
	return nil
end

function Match.ActorById(self: Match, id: number): Actor?
	for _, actor in self.Actors do
		if actor.Id == id then
			return actor
		end
	end
	return nil
end

function Match.Guard(self: Match): Actor?
	for _, actor in self.Actors do
		if actor.Role == "Guard" then
			return actor
		end
	end
	return nil
end

function Match.SpeedOf(_self: Match, actor: Actor): number
	if actor.Role == "Guard" then
		return Config.Guard.WalkSpeed * (if actor.Player then 1 else Config.Bots.GuardSpeedScale)
	end
	local speed = if actor.Carrying then Config.Thief.CarrySpeed else Config.Thief.WalkSpeed
	return speed * (if actor.Player then 1 else Config.Bots.ThiefSpeedScale)
end

function Match.SpawnFrame(_self: Match, actor: Actor): (Vector3, Vector3)
	if actor.Role == "Guard" then
		return Layout.GuardSpawn, Vector3.new(0, 0, -1)
	end
	local exit = Layout.Exits[actor.Id % #Layout.Exits + 1]
	local offset = Vector3.new((actor.Id % 3 - 1) * 3, 0, 0)
	return exit + offset, Vector3.new(-exit.X, 0, -exit.Z)
end

function Match.AddActor(self: Match, name: string, role: Types.Role, body: Types.Body, player: Player?): Actor
	self.NextId += 1
	local actor: Actor = {
		Id = self.NextId,
		Name = name,
		Player = player,
		Role = role,
		Status = "Free",
		Body = body,
		Strain = 0,
		StrainAt = self:Now(),
		Seed = self.Random:NextNumber(1, 1000),
		PosedAt = 0,
		IsRespawning = false,
		Brain = {
			Goal = "None",
			WaitUntil = 0,
			Reaction = 0,
			PatrolIndex = self.Random:NextInteger(1, #Layout.Patrol),
			Suspicion = {},
			StuckSince = 0,
		},
	}
	table.insert(self.Actors, actor)
	self:Embody(actor, body, player)
	local position, facing = self:SpawnFrame(actor)
	Bodies.Place(body, position, facing)
	return actor
end

function Match.Embody(self: Match, actor: Actor, body: Types.Body, player: Player?)
	actor.Body = body
	actor.Player = player
	Bodies.SetHidden(body, false)
	Bodies.Dress(body, actor.Role)
	Bodies.SetCanvas(body, if actor.Carrying then Layout.Paintings[actor.Carrying].Color else nil)
	body.Humanoid.WalkSpeed = self:SpeedOf(actor)
	self:Publish(actor)
end

function Match.SetStatue(self: Match, plinthIndex: number, poseIndex: number?, owner: Actor?)
	local plinth = self.Gallery.Plinths[plinthIndex]
	if plinth.Statue then
		plinth.Statue:Destroy()
	end
	plinth.Statue = nil
	plinth.ActorId = nil
	plinth.Part:SetAttribute("IsOccupied", poseIndex ~= nil)
	if not poseIndex then
		return
	end
	local statue = Figure.Build(poseIndex, statueColor)
	statue:PivotTo(Layout.PlinthFrame(plinthIndex))
	statue:SetAttribute("PlinthIndex", plinthIndex)
	if owner then
		statue:SetAttribute("StrainAtStart", owner.Strain)
		statue:SetAttribute("StartedAt", owner.StrainAt)
		statue:SetAttribute("IsCarrying", owner.Carrying ~= nil)
		statue:SetAttribute("Seed", owner.Seed)
		plinth.ActorId = owner.Id
	end
	plinth.PoseIndex = poseIndex
	plinth.Statue = statue
	statue.Parent = self.Gallery.Statues
end

function Match.FreePlinths(self: Match): { number }
	local free: { number } = {}
	for index, plinth in self.Gallery.Plinths do
		if not plinth.Statue then
			table.insert(free, index)
		end
	end
	return free
end

function Match.Reset(self: Match)
	table.clear(self.Actors)
	for index in self.Gallery.Plinths do
		self:SetStatue(index, nil, nil)
	end
	for index in self.Gallery.Paintings do
		self:SetPainting(index, "Wall")
	end
	for _ = 1, Config.Round.RealStatues do
		local free = self:FreePlinths()
		self:SetStatue(
			free[self.Random:NextInteger(1, #free)],
			self.Random:NextInteger(1, #Figure.Poses),
			nil
		)
	end
	self.Stolen = 0
	self.Accusations = Config.Guard.Accusations
	self.LastAccusedAt = 0
	self.Winner = nil
	self.Reason = ""
	self:PublishScore()
end

function Match.SetPainting(self: Match, index: number, state: "Wall" | "Carried" | "Gone")
	local painting = self.Gallery.Paintings[index]
	painting.State = state
	painting.Canvas.Transparency = if state == "Wall" then 0 else 1
	painting.Prompt:SetAttribute("IsAvailable", state == "Wall")
end

function Match.StrainOf(self: Match, actor: Actor): number
	if actor.Status == "Posed" then
		return Tells.Strain(actor.Strain, actor.StrainAt, actor.Carrying ~= nil, self:Now())
	end
	return Tells.Recovered(actor.Strain, actor.StrainAt, self:Now())
end

function Match.WobbleOf(self: Match, plinthIndex: number): number
	local id = self.Gallery.Plinths[plinthIndex].ActorId
	local actor = if id then self:ActorById(id) else nil
	if not actor then
		return 0
	end
	return math.abs(Tells.WobbleDegrees(self:StrainOf(actor), actor.Seed, self:Now() - actor.PosedAt))
end

function Match.TryPose(self: Match, actor: Actor, plinthIndex: number, poseIndex: number): boolean
	local plinth = self.Gallery.Plinths[plinthIndex]
	if not self.IsActive or actor.Role ~= "Thief" or actor.Status ~= "Free" or actor.IsRespawning then
		return false
	end
	if not plinth or plinth.Statue or not Figure.Poses[poseIndex] then
		return false
	end
	local distance = Sight.Distance(Bodies.Position(actor.Body), Layout.Plinths[plinthIndex].Position)
	if distance > Config.Thief.PoseRange + 2 then
		return false
	end
	actor.Strain = self:StrainOf(actor)
	actor.StrainAt = self:Now()
	actor.PosedAt = actor.StrainAt
	actor.Seed = self.Random:NextNumber(1, 1000)
	actor.Status = "Posed"
	actor.PlinthIndex = plinthIndex
	local frame = Layout.PlinthFrame(plinthIndex)
	Bodies.Freeze(actor.Body, true)
	Bodies.Place(actor.Body, frame.Position, frame.LookVector)
	Bodies.SetHidden(actor.Body, true)
	self:SetStatue(plinthIndex, poseIndex, actor)
	self:Publish(actor)
	return true
end

function Match.Unpose(self: Match, actor: Actor)
	local plinthIndex = actor.PlinthIndex
	if actor.Status ~= "Posed" or not plinthIndex then
		return
	end
	actor.Strain = self:StrainOf(actor)
	actor.StrainAt = self:Now()
	actor.Status = "Free"
	actor.PlinthIndex = nil
	self:SetStatue(plinthIndex, nil, nil)
	Bodies.SetHidden(actor.Body, false)
	Bodies.Place(actor.Body, Layout.PlinthApproach(plinthIndex), Layout.PlinthFrame(plinthIndex).LookVector)
	Bodies.Freeze(actor.Body, false)
	self:Publish(actor)
end

function Match.TryStepDown(self: Match, actor: Actor): boolean
	if not self.IsActive or actor.Status ~= "Posed" then
		return false
	end
	if self:Now() - actor.PosedAt < Config.Thief.StepDownDelay then
		return false
	end
	self:Unpose(actor)
	return true
end

function Match.TrySteal(self: Match, actor: Actor, index: number): boolean
	local painting = self.Gallery.Paintings[index]
	if not self.IsActive or not painting or painting.State ~= "Wall" then
		return false
	end
	if actor.Role ~= "Thief" or actor.Status ~= "Free" or actor.Carrying then
		return false
	end
	local position = Bodies.Position(actor.Body)
	if Sight.Distance(position, painting.Canvas.Position) > Config.Thief.StealRange + 3 then
		return false
	end
	self:SetPainting(index, "Carried")
	actor.Carrying = index
	Bodies.SetCanvas(actor.Body, Layout.Paintings[index].Color)
	actor.Body.Humanoid.WalkSpeed = self:SpeedOf(actor)
	self:Publish(actor)
	self:Announce("Took", painting.Canvas.Position, actor.Name)
	return true
end

function Match.DropPainting(self: Match, actor: Actor, state: "Wall" | "Gone")
	if not actor.Carrying then
		return
	end
	self:SetPainting(actor.Carrying, state)
	actor.Carrying = nil
	Bodies.SetCanvas(actor.Body, nil)
	actor.Body.Humanoid.WalkSpeed = self:SpeedOf(actor)
	self:Publish(actor)
end

function Match.BankPaintings(self: Match)
	for _, actor in self.Actors do
		if actor.Carrying and actor.Status == "Free" then
			local position = Bodies.Position(actor.Body)
			for _, exit in Layout.Exits do
				if Sight.Distance(position, exit) <= Layout.ExitRadius then
					self:DropPainting(actor, "Gone")
					self.Stolen += 1
					self:PublishScore()
					self:Announce("Banked", exit, actor.Name)
					break
				end
			end
		end
	end
end

function Match.Catch(self: Match, actor: Actor)
	local position = Bodies.Position(actor.Body)
	self:Unpose(actor)
	self:DropPainting(actor, "Wall")
	actor.Status = "Caught"
	Bodies.Freeze(actor.Body, true)
	self:Publish(actor)
	self:Announce("Caught", position + Vector3.new(0, 4, 0), actor.Name)
	local body = actor.Body
	task.delay(penSeconds, function()
		local isSameRound = self:ActorById(actor.Id) == actor
		if isSameRound and actor.Body == body and Bodies.IsAlive(body) then
			local offset = Vector3.new((actor.Id % 5 - 2) * 4, 0, 0)
			Bodies.Place(body, Layout.PenCenter + offset, Vector3.new(0, 0, 1))
		end
	end)
end

function Match.CanAccuse(self: Match, guard: Actor, target: Vector3): boolean
	if not self.IsActive or guard.Role ~= "Guard" or guard.IsRespawning then
		return false
	end
	if self:Now() - self.LastAccusedAt < Config.Guard.AccuseCooldown then
		return false
	end
	local position = Bodies.Position(guard.Body)
	return Sight.Distance(position, target) <= Config.Guard.AccuseRange + Config.Guard.ServerRangeSlack
		and Sight.IsClear(position, target)
end

function Match.TryAccuseStatue(self: Match, guard: Actor, plinthIndex: number): boolean
	local plinth = self.Gallery.Plinths[plinthIndex]
	if not plinth or not plinth.Statue or self.Accusations <= 0 then
		return false
	end
	local position = Layout.Plinths[plinthIndex].Position
	if not self:CanAccuse(guard, position) then
		return false
	end
	self.LastAccusedAt = self:Now()
	local thief = if plinth.ActorId then self:ActorById(plinth.ActorId) else nil
	if thief then
		self:Catch(thief)
	else
		self.Accusations -= 1
		self:PublishScore()
		plinth.Statue:SetAttribute("WronglyAccusedAt", self:Now())
		self:Announce("Wrong", position + Vector3.new(0, 6, 0), guard.Name)
	end
	return true
end

function Match.TryAccuseRunner(self: Match, guard: Actor, actorId: number): boolean
	local thief = self:ActorById(actorId)
	if not thief or thief.Role ~= "Thief" or thief.Status ~= "Free" or thief.IsRespawning then
		return false
	end
	if not self:CanAccuse(guard, Bodies.Position(thief.Body)) then
		return false
	end
	self.LastAccusedAt = self:Now()
	self:Catch(thief)
	return true
end

function Match.ShuffleStatues(self: Match)
	local movers: { number } = {}
	for index, plinth in self.Gallery.Plinths do
		if
			plinth.Statue
			and not plinth.ActorId
			and self.Random:NextNumber() < Config.Blackout.StatueMoveChance
		then
			table.insert(movers, index)
		end
	end
	local free = self:FreePlinths()
	for _, index in movers do
		if #free == 0 then
			break
		end
		local target = table.remove(free, self.Random:NextInteger(1, #free)) :: number
		self:SetStatue(index, nil, nil)
		self:SetStatue(target, self.Random:NextInteger(1, #Figure.Poses), nil)
	end
end

function Match.CountThieves(self: Match): (number, number)
	local total, humans = 0, 0
	for _, actor in self.Actors do
		if actor.Role == "Thief" and actor.Status ~= "Caught" then
			total += 1
			if actor.Player then
				humans += 1
			end
		end
	end
	return total, humans
end

function Match.Finish(self: Match, winner: Types.Role, reason: string)
	if not self.Winner then
		self.Winner = winner
		self.Reason = reason
		self.IsActive = false
	end
end

return Match
