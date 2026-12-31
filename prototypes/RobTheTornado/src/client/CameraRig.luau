--!strict

local GuiService = game:GetService("GuiService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Controls = require(script.Parent:WaitForChild("Controls"))
local Session = require(script.Parent:WaitForChild("Session"))
local StormView = require(script.Parent:WaitForChild("StormView"))
local TruckDriver = require(script.Parent:WaitForChild("TruckDriver"))

local CameraRig = {}

local yaw = 0
local pitch = -0.2
local sinceLook = 10
local shake = 0
local kick = 0
local chase = 0
local isControlling = false
local watchFrom: Vector3? = nil

local function turnToward(current: number, wanted: number, share: number): number
	local difference = (wanted - current + math.pi) % (2 * math.pi) - math.pi
	return current + difference * share
end

function CameraRig.Shake(amount: number)
	shake = math.min(shake + amount, 2.4)
end

function CameraRig.Kick(degrees: number)
	kick = math.min(kick + degrees, 14)
end

function CameraRig.IsAiming(): boolean
	if Session.Phase() ~= "Storm" or Session.Seat() == nil then
		return false
	end
	if Session.IsDriver() then
		return StormView.Distance < 190 and TruckDriver.Speed < Config.Harpoon.DriverMaxSpeed + 4
	end
	return StormView.Distance < 160
end

function CameraRig.Step(dt: number)
	local camera = workspace.CurrentCamera
	local seat = Session.Seat()
	if not seat then
		if isControlling then
			isControlling = false
			camera.CameraType = Enum.CameraType.Custom
			camera.FieldOfView = 70
		end
		return
	end
	local settings = Config.Camera
	if not isControlling then
		isControlling = true
		yaw = TruckDriver.Yaw
		pitch = -0.2
	end
	camera.CameraType = Enum.CameraType.Scriptable

	local root = Session.Root
	if Session.Phase() == "Thrown" and root.Anchored then
		local from = watchFrom or camera.CFrame.Position + Vector3.new(0, 14, 0)
		watchFrom = from
		local distance = (root.Position - from).Magnitude
		if distance > 150 then
			from = root.Position + (from - root.Position).Unit * 150
			from = Vector3.new(from.X, math.max(from.Y, 8), from.Z)
			watchFrom = from
		end
		camera.CFrame = CFrame.lookAt(from, root.Position)
		camera.FieldOfView = 58
		yaw = 0
		return
	end
	watchFrom = nil

	if Controls.Look.Magnitude > 0 then
		sinceLook = 0
		yaw -= Controls.Look.X
		pitch = math.clamp(pitch - Controls.Look.Y, -0.9, 0.35)
	else
		sinceLook += dt
	end

	local isChased = Session.Phase() == "Storm" and Session.Number(Session.State, "Charge") > 0.3
	chase += ((if isChased then 1 else 0) - chase) * (1 - math.exp(-2.5 * dt))
	if sinceLook > settings.FollowDelay then
		if CameraRig.IsAiming() then
			local offset = StormView.Position - root.Position
			local share = 1 - math.exp(-5 * dt)
			yaw = turnToward(yaw, math.atan2(-offset.X, -offset.Z), share)
			pitch += (-0.04 - pitch) * share
		elseif TruckDriver.Speed > 12 or not Session.IsDriver() then
			local share = 1 - math.exp(-4.2 * dt)
			yaw = turnToward(yaw, TruckDriver.Yaw, share)
			pitch += (-0.2 - chase * settings.ChasePitch - pitch) * share
		end
	end

	local lift = Session.Number(Session.State, "Lift")
	local pivot = root.Position + Vector3.new(0, settings.Height * 0.62, 0)
	local frame = CFrame.new(pivot)
		* CFrame.Angles(0, yaw, 0)
		* CFrame.Angles(pitch, 0, 0)
		* CFrame.new(0, settings.Height * 0.3, settings.Distance + chase * settings.ChaseDistance)
	if frame.Position.Y < 2.5 then
		frame += Vector3.new(0, 2.5 - frame.Position.Y, 0)
	end

	shake = math.max(shake - dt * 3.2, 0)
	kick *= math.exp(-6 * dt)
	local strength = if GuiService.ReducedMotionEnabled then 0 else shake + lift * 0.55
	local clock = os.clock()
	camera.CFrame = frame
		* CFrame.new(math.sin(clock * 47) * strength * 0.4, math.cos(clock * 53) * strength * 0.4, 0)
		* CFrame.Angles(0, 0, math.sin(clock * 41) * strength * 0.012)
	local rush = math.clamp(TruckDriver.Speed / Config.Truck.TopSpeed, 0, 1) * 7
	camera.FieldOfView = settings.FieldOfView + rush + kick
end

return CameraRig
