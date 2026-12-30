--!strict

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Blocks = require(Shared:WaitForChild("Blocks"))
local Config = require(Shared:WaitForChild("Config"))
local Orbit = require(Shared:WaitForChild("Orbit"))
local Reel = require(Shared:WaitForChild("Reel"))
local Session = require(script.Parent:WaitForChild("Session"))
local StormView = require(script.Parent:WaitForChild("StormView"))

type View = {
	Record: Instance,
	Model: Model,
	Kind: string,
	State: string,
	Frame: CFrame,
	Offset: Vector3,
	Blend: number,
	Age: number,
	Scale: number,
	Pop: number,
	IsSettled: boolean,
}

type Falling = { Model: Model, Position: Vector3, Velocity: Vector3, Age: number }

local LootView = { LocalReel = { Progress = 0, Tension = 0 } }

local views: { [Instance]: View } = {}
local falling: { Falling } = {}
local folder = Instance.new("Folder")
folder.Name = "LootView"
local lastLine: Instance? = nil

local function add(record: Instance)
	local kind = record:GetAttribute("Kind") :: string
	local model = Blocks.Loot(kind)
	model:PivotTo(CFrame.new(0, -500, 0))
	model.Parent = folder
	views[record] = {
		Record = record,
		Model = model,
		Kind = kind,
		State = "",
		Frame = CFrame.new(0, -500, 0),
		Offset = Vector3.zero,
		Blend = 0,
		Age = 0,
		Scale = 1,
		Pop = 0,
		IsSettled = false,
	}
end

local function remove(record: Instance)
	local view = views[record]
	if not view then
		return
	end
	views[record] = nil
	if view.State == "Bed" and #falling < 8 then
		table.insert(falling, {
			Model = view.Model,
			Position = view.Frame.Position,
			Velocity = Vector3.new(math.random(-45, 45), math.random(55, 90), math.random(-45, 45)),
			Age = 0,
		})
	else
		view.Model:Destroy()
	end
end

function LootView.Start()
	folder.Parent = workspace
	Session.Loot.ChildAdded:Connect(add)
	Session.Loot.ChildRemoved:Connect(remove)
	for _, record in Session.Loot:GetChildren() do
		add(record)
	end
end

function LootView.OrbitPosition(record: Instance, at: number): Vector3
	return Orbit.Position({
		Radius = Session.Number(record, "Radius"),
		Height = Session.Number(record, "Height"),
		Speed = Session.Number(record, "Speed"),
		Phase = Session.Number(record, "Phase"),
	}, StormView.Position, at)
end

function LootView.Position(record: Instance): Vector3?
	local view = views[record]
	return if view then view.Frame.Position else nil
end

local function displayFrame(slot: number): CFrame
	local map = Config.Map
	local column = (slot - 1) % map.DisplayColumns
	local row = (slot - 1) // map.DisplayColumns
	return CFrame.new(
		map.DisplayStart + Vector3.new(column * map.DisplaySpacing, 0, row * map.DisplaySpacing)
	)
end

local function stepLine(view: View, line: Instance?, isHolding: boolean, now: number, dt: number): number
	local record = view.Record
	local progress = Session.Number(record, "Progress")
	if record ~= line then
		return progress
	end
	local reel = LootView.LocalReel
	if lastLine ~= line then
		lastLine = line
		reel.Progress = 0
		reel.Tension = 0
	end
	Reel.Step(reel, view.Kind, isHolding, now - Session.Number(record, "HookedAt"), dt, 2)
	local blend = 1 - math.exp(-2.5 * dt)
	reel.Progress += (progress - reel.Progress) * blend
	reel.Tension += (Session.Number(record, "Tension") - reel.Tension) * blend
	reel.Tension = math.min(reel.Tension, 1)
	return reel.Progress
end

function LootView.Step(dt: number, isHolding: boolean)
	local now = Session.Now()
	local line = Session.MyLine()
	if not line then
		lastLine = nil
	end
	local rootFrame = Session.Root.CFrame

	for record, view in views do
		local newState = record:GetAttribute("State") :: string
		local slot = Session.Number(record, "Slot")
		if view.IsSettled and newState == view.State then
			continue
		end
		local target: CFrame
		local wantedScale = 1
		if newState == "Orbit" then
			local position = LootView.OrbitPosition(record, now)
			local spin = now * 1.6 + slot + Session.Number(record, "Phase")
			target = CFrame.new(position) * CFrame.Angles(spin * 0.7, spin, spin * 0.4)
		elseif newState == "Line" then
			local progress = stepLine(view, line, isHolding, now, dt)
			local bed = rootFrame * Config.Truck.Slots[1].Position
			local position = Orbit.OnLine(LootView.OrbitPosition(record, now), bed, progress)
			local isTugging = Reel.IsTugging(now - Session.Number(record, "HookedAt"))
			local jerk = if isTugging then 1.6 else 0.3
			position += Vector3.new(math.sin(now * 31), math.cos(now * 37), math.sin(now * 29)) * jerk
			target = CFrame.new(position) * CFrame.Angles(math.sin(now * 5) * 0.6, now * 2.4, 0)
		elseif newState == "Bed" then
			local place = Config.Truck.Slots[math.max(slot, 1)] or Config.Truck.Slots[1]
			target = rootFrame * place
			wantedScale = Config.Kinds[view.Kind].BedScale
		else
			target = displayFrame(slot)
		end

		if newState ~= view.State then
			local isNew = view.State == ""
			view.State = newState
			view.IsSettled = false
			view.Offset = if isNew then Vector3.zero else view.Frame.Position - target.Position
			view.Blend = if isNew then 0 else 1
			if newState == "Bed" or newState == "Display" then
				view.Pop = 1
			end
		end
		view.Age += dt
		view.Blend *= math.exp(-(if newState == "Display" then 3.2 else 9) * dt)
		view.Pop = math.max(view.Pop - dt * 3, 0)

		local arc = if newState == "Display"
			then math.sin(math.clamp(view.Blend, 0, 1) * math.pi) * math.min(view.Offset.Magnitude * 0.35, 40)
			else 0
		view.Frame = target + view.Offset * view.Blend + Vector3.new(0, arc, 0)
		view.Model:PivotTo(view.Frame)

		local growth = if newState == "Orbit" then math.clamp(view.Age * 1.2, 0.2, 1) else 1
		local scale = wantedScale * growth * (1 + math.sin(view.Pop * math.pi) * 0.28)
		if math.abs(scale - view.Scale) > 0.01 then
			view.Scale = scale
			view.Model:ScaleTo(scale)
		end
		if newState == "Display" and view.Blend < 0.002 and view.Pop == 0 then
			view.IsSettled = true
		end
	end

	for index = #falling, 1, -1 do
		local item = falling[index]
		item.Age += dt
		item.Velocity -= Vector3.new(0, 95, 0) * dt
		item.Position += item.Velocity * dt
		item.Model:PivotTo(CFrame.new(item.Position) * CFrame.Angles(item.Age * 7, item.Age * 5, 0))
		if item.Age > 3 then
			item.Model:Destroy()
			table.remove(falling, index)
		end
	end
end

return LootView
