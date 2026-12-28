--!strict

local UserInputService = game:GetService("UserInputService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Blocks = require(Shared:WaitForChild("Blocks"))
local Config = require(Shared:WaitForChild("Config"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local Controls = require(script.Parent:WaitForChild("Controls"))
local LootView = require(script.Parent:WaitForChild("LootView"))
local Session = require(script.Parent:WaitForChild("Session"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))
local TruckDriver = require(script.Parent:WaitForChild("TruckDriver"))

type Shot = {
	Muzzle: number,
	Record: Instance?,
	Direction: Vector3,
	StartedAt: number,
	Travel: number,
}

type Rope = { Line: BasePart, Head: BasePart }

local Harpoon = { Target = nil :: Instance?, MustStop = false }

local shots: { Shot } = {}
local ropes: { Rope } = {}
local readyAt = 0
local wasHolding = false
local folder = Instance.new("Folder")
folder.Name = "HarpoonView"

local slack = Color3.fromRGB(240, 240, 235)
local tight = Color3.fromRGB(255, 70, 60)
local hidden = CFrame.new(0, -600, 0)

local function rope(index: number): Rope
	local existing = ropes[index]
	if existing then
		return existing
	end
	local line = Blocks.Part({
		Size = Vector3.new(0.35, 0.35, 1),
		At = hidden,
		Color = slack,
		Material = Enum.Material.Neon,
	})
	local head = Blocks.Part({
		Size = Vector3.new(1, 1, 3),
		At = hidden,
		Color = Color3.fromRGB(255, 212, 84),
		Material = Enum.Material.Neon,
	})
	line.Parent = folder
	head.Parent = folder
	local created = { Line = line, Head = head }
	ropes[index] = created
	return created
end

local function muzzlePosition(index: number): Vector3
	return Session.Root.CFrame * (Config.Truck.Muzzles[index] or Config.Truck.Muzzles[1])
end

local function myMuzzle(): number
	local seat = Session.Seat()
	return if seat then Session.Number(seat, "Muzzle") else 1
end

local function aimRay(tap: Vector2?): (Ray, number)
	local camera = workspace.CurrentCamera
	local settings = Config.Harpoon
	if tap then
		return camera:ScreenPointToRay(tap.X, tap.Y), settings.TouchCone
	elseif Controls.Device == "Keyboard" then
		local mouse = UserInputService:GetMouseLocation()
		return camera:ViewportPointToRay(mouse.X, mouse.Y), settings.MouseCone
	end
	local centre = camera.ViewportSize / 2
	return camera:ViewportPointToRay(centre.X, centre.Y), settings.ButtonCone
end

local function findTarget(ray: Ray, cone: number): Instance?
	local best: Instance? = nil
	local bestAngle = math.rad(cone)
	local truckPosition = Session.Root.Position
	for _, record in Session.Loot:GetChildren() do
		if record:GetAttribute("State") ~= "Orbit" then
			continue
		end
		local position = LootView.Position(record)
		if not position or (position - truckPosition).Magnitude > Config.Harpoon.Range then
			continue
		end
		local angle = ray.Direction.Unit:Angle((position - ray.Origin).Unit)
		if angle < bestAngle then
			bestAngle = angle
			best = record
		end
	end
	return best
end

local function shoot(record: Instance?, direction: Vector3)
	readyAt = os.clock() + Config.Harpoon.Cooldown
	local muzzle = myMuzzle()
	local distance = Config.Harpoon.Range
	if record then
		local position = LootView.Position(record)
		if position then
			distance = (position - muzzlePosition(muzzle)).Magnitude
		end
		Session.Remote("Fire"):FireServer(tonumber(record.Name))
	end
	table.insert(shots, {
		Muzzle = muzzle,
		Record = record,
		Direction = direction,
		StartedAt = os.clock(),
		Travel = distance / Config.Harpoon.Speed,
	})
	Sounds.Play("Shoot")
	CameraRig.Kick(3)
	CameraRig.Shake(0.35)
end

function Harpoon.ShowShot(userId: number, lootId: number, muzzle: number, travel: number)
	if userId == Session.Player.UserId then
		return
	end
	table.insert(shots, {
		Muzzle = muzzle,
		Record = Session.Loot:FindFirstChild(tostring(lootId)),
		Direction = Vector3.yAxis,
		StartedAt = os.clock(),
		Travel = travel,
	})
	Sounds.Play("Shoot", 0.9)
end

function Harpoon.Start()
	folder.Parent = workspace
end

local function stretch(line: BasePart, from: Vector3, to: Vector3, color: Color3, width: number)
	local length = (to - from).Magnitude
	if length < 0.5 then
		line.CFrame = hidden
		return
	end
	line.Size = Vector3.new(width, width, length)
	line.CFrame = CFrame.lookAt(from:Lerp(to, 0.5), to)
	line.Color = color
end

function Harpoon.StepInput()
	local seat = Session.Seat()
	local line = Session.MyLine()
	local isHolding = seat ~= nil and Controls.IsFiring
	if isHolding ~= wasHolding then
		wasHolding = isHolding
		Session.Remote("Hold"):FireServer(isHolding)
	end

	local tap = Controls.Tap
	Controls.Tap = nil
	Harpoon.Target = nil
	Harpoon.MustStop = false
	if not seat or line or Session.Phase() ~= "Storm" then
		return
	end
	local ray, cone = aimRay(tap)
	local target = findTarget(ray, cone)
	Harpoon.Target = target
	if Session.IsDriver() and TruckDriver.Speed > Config.Harpoon.DriverMaxSpeed then
		Harpoon.MustStop = target ~= nil
		return
	end
	if (Controls.JustPressed or tap) and os.clock() >= readyAt then
		shoot(target, ray.Direction.Unit)
	end
end

function Harpoon.StepView()
	local used = 0
	for _, record in Session.Loot:GetChildren() do
		if record:GetAttribute("State") ~= "Line" then
			continue
		end
		local position = LootView.Position(record)
		if position then
			used += 1
			local view = rope(used)
			local isMine = record:GetAttribute("Shooter") == Session.Player.UserId
			local tension = if isMine then LootView.LocalReel.Tension else Session.Number(record, "Tension")
			local from = muzzlePosition(Session.Number(record, "Muzzle"))
			stretch(view.Line, from, position, slack:Lerp(tight, tension), 0.3 + tension * 0.35)
			view.Head.CFrame = hidden
		end
	end
	local clock = os.clock()
	for index = #shots, 1, -1 do
		local shot = shots[index]
		local age = clock - shot.StartedAt
		local out = math.min(age / shot.Travel, 1)
		local from = muzzlePosition(shot.Muzzle)
		local goal = from + shot.Direction * Config.Harpoon.Range
		if shot.Record then
			goal = LootView.Position(shot.Record) or goal
		end
		local isDone = shot.Record ~= nil and shot.Record:GetAttribute("State") == "Line"
		if age > shot.Travel + (if shot.Record then 0.35 else 0) then
			out = 1 - (age - shot.Travel) / 0.3
		end
		if isDone or out <= 0 then
			table.remove(shots, index)
			continue
		end
		used += 1
		local view = rope(used)
		local tip = from:Lerp(goal, out)
		stretch(view.Line, from, tip, slack, 0.3)
		view.Head.CFrame = if (goal - from).Magnitude > 0.1
			then CFrame.lookAt(tip, tip + (goal - from))
			else hidden
	end
	for index = used + 1, #ropes do
		ropes[index].Line.CFrame = hidden
		ropes[index].Head.CFrame = hidden
	end
end

return Harpoon
