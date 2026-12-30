--!strict

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Drive = require(Shared:WaitForChild("Drive"))
local ThrowPath = require(Shared:WaitForChild("ThrowPath"))
local Controls = require(script.Parent:WaitForChild("Controls"))
local Session = require(script.Parent:WaitForChild("Session"))
local StormView = require(script.Parent:WaitForChild("StormView"))

local TruckDriver = { Yaw = 0, Speed = 0 }

local drive: Drive.State = { Yaw = 0, Speed = 0, Velocity = Vector3.zero }
local isActive = false
local lastPlacement = -1
local blockedFor = 0
local push = Session.Root:WaitForChild("Push") :: LinearVelocity
local upright = Session.Root:WaitForChild("Upright") :: AlignOrientation

local function yawOf(frame: CFrame): number
	local look = frame.LookVector
	return math.atan2(-look.X, -look.Z)
end

local function reset()
	drive.Yaw = yawOf(Session.Root.CFrame)
	drive.Speed = 0
	drive.Velocity = Vector3.zero
	blockedFor = 0
end

function TruckDriver.Kick(speed: number)
	drive.Velocity += Drive.Forward(drive.Yaw) * speed
end

function TruckDriver.StepPhysics(dt: number)
	local root = Session.Root
	local placement = Session.Number(Session.State, "Placement")
	local canDrive = Session.IsDriver() and not root.Anchored and Session.Phase() ~= "Thrown"
	if not canDrive then
		if isActive then
			isActive = false
			push.PlaneVelocity = Vector2.zero
		end
		return
	end
	if not isActive or placement ~= lastPlacement then
		isActive = true
		lastPlacement = placement
		reset()
	end

	local actual = root.AssemblyLinearVelocity
	local actualFlat = Vector3.new(actual.X, 0, actual.Z)
	if drive.Velocity.Magnitude > 18 and actualFlat.Magnitude < drive.Velocity.Magnitude * 0.35 then
		blockedFor += dt
		if blockedFor > 0.12 then
			drive.Speed *= 0.2
			drive.Velocity = actualFlat
			blockedFor = 0
		end
	else
		blockedFor = 0
	end

	local input = { Throttle = Controls.Throttle, Steer = Controls.Steer }
	local weight = Session.Number(Session.State, "Weight")
	Drive.Step(drive, input, weight, Session.State:GetAttribute("HasLine") == true, dt)

	local velocity = drive.Velocity
	local lift = Session.Number(Session.State, "Lift")
	if StormView.Strength > 0.9 and StormView.Distance < Config.Storm.DangerRadius then
		local offset = StormView.Position - root.Position
		local direction = Vector3.new(offset.X, 0, offset.Z)
		if direction.Magnitude > 1 then
			velocity += direction.Unit * Config.Storm.PullSpeed
		end
	end
	push.PlaneVelocity = Vector2.new(velocity.X, velocity.Z)
	local wobble = math.sin(os.clock() * 19) * lift * 0.05
	upright.CFrame = CFrame.Angles(0, drive.Yaw, 0) * CFrame.Angles(lift * 0.14, 0, wobble)
end

function TruckDriver.StepView()
	local root = Session.Root
	if Session.Phase() == "Thrown" and root.Anchored then
		local from = Session.State:GetAttribute("ThrowFrom")
		if typeof(from) == "CFrame" then
			local elapsed = Session.Now() - Session.Number(Session.State, "ThrowAt")
			local alpha = math.clamp(elapsed / (Config.Round.ThrowTime - 0.15), 0, 1)
			root.CFrame = ThrowPath.Sample(from, StormView.Position, alpha)
		end
	end
	local velocity = root.AssemblyLinearVelocity
	TruckDriver.Speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	TruckDriver.Yaw = yawOf(root.CFrame)
end

return TruckDriver
