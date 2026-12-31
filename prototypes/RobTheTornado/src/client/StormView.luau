--!strict

local Blocks = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Blocks"))
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))
local Session = require(script.Parent:WaitForChild("Session"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))

local StormView = { Position = Vector3.zero, Strength = 0, Distance = 9999 }

local ringCount = 14
local debrisCount = 34
local calm = Color3.fromRGB(104, 110, 122)
local angry = Color3.fromRGB(96, 52, 58)

local rings: { BasePart } = {}
local debris: { BasePart } = {}
local danger: BasePart
local parts: { BasePart } = {}
local frames: { CFrame } = {}
local tint = 0
local lastTint = -1
local hasPosition = false
local away = CFrame.new(0, -600, 0)

function StormView.Start()
	local folder = Instance.new("Folder")
	folder.Name = "StormView"
	for index = 1, ringCount do
		local share = (index - 1) / (ringCount - 1)
		local radius = 6 + share * share * 44
		local ring = Blocks.Part({
			Size = Vector3.new(13, radius * 2, radius * 2),
			At = away,
			Color = calm,
			Shape = "Cylinder",
		})
		ring.Parent = folder
		rings[index] = ring
		table.insert(parts, ring)
	end
	for index = 1, debrisCount do
		local size = 1.2 + index % 4 * 0.8
		local chunk = Blocks.Part({
			Size = Vector3.new(size, size, size * 1.7),
			At = away,
			Color = Color3.fromRGB(86, 80, 74),
		})
		chunk.Parent = folder
		debris[index] = chunk
		table.insert(parts, chunk)
	end
	local diameter = Config.Storm.DangerRadius * 2
	danger = Blocks.Part({
		Size = Vector3.new(0.3, diameter, diameter),
		At = away,
		Color = Color3.fromRGB(196, 92, 84),
		Shape = "Cylinder",
	})
	danger.Parent = folder
	table.insert(parts, danger)
	folder.Parent = workspace
end

function StormView.Step(dt: number)
	local phase = Session.Phase()
	local target = Session.State:GetAttribute("StormPosition")
	if typeof(target) ~= "Vector3" then
		return
	end
	local velocity = Session.State:GetAttribute("StormVelocity")
	if phase == "Storm" and typeof(velocity) == "Vector3" then
		local age = math.clamp(Session.Now() - Session.Number(Session.State, "StormAt"), 0, 0.25)
		target += velocity * age
		StormView.Position += velocity * dt
	end
	if not hasPosition or (target - StormView.Position).Magnitude > 90 then
		StormView.Position = target
		hasPosition = true
	else
		StormView.Position = StormView.Position:Lerp(target, 1 - math.exp(-9 * dt))
	end
	local goal = if phase == "Break" then 0 else 1
	StormView.Strength += math.clamp(goal - StormView.Strength, -dt * 0.7, dt * 0.7)

	local position = StormView.Position
	local offset = position - Session.Root.Position
	StormView.Distance = Vector3.new(offset.X, 0, offset.Z).Magnitude
	local strength = StormView.Strength
	local clock = os.clock()

	local wantedTint = if Session.State:GetAttribute("Noticed") and phase ~= "Break"
		then 0.35 + Session.Number(Session.State, "Charge") * 0.65
		else 0
	tint += (wantedTint - tint) * (1 - math.exp(-3 * dt))
	if math.abs(tint - lastTint) > 0.02 then
		lastTint = tint
		for index, ring in rings do
			ring.Color = calm:Lerp(angry, tint):Lerp(Color3.new(0, 0, 0), index % 2 * 0.09)
		end
	end

	if strength <= 0.01 then
		for index = 1, #parts do
			frames[index] = away
		end
	else
		local sink = (1 - strength) * -190
		for index = 1, ringCount do
			local share = (index - 1) / (ringCount - 1)
			local sway = share * 13
			local x = math.sin(clock * 1.7 + index * 0.55) * sway
			local z = math.cos(clock * 1.3 + index * 0.5) * sway
			local tilt = math.sin(clock * 2.3 + index) * 0.1
			frames[index] = CFrame.new(position + Vector3.new(x, 5 + (index - 1) * 11 + sink, z))
				* CFrame.Angles(tilt, 0, math.pi / 2 + tilt)
		end
		for index = 1, debrisCount do
			local share = index / debrisCount
			local angle = clock * (2.6 - share * 1.2) + index * 2.4
			local height = 3 + share * 120
			local radius = 12 + share * share * 48 + math.sin(clock + index) * 3
			frames[ringCount + index] = CFrame.new(
				position + Vector3.new(math.cos(angle) * radius, height + sink, math.sin(angle) * radius)
			) * CFrame.Angles(clock * 3 + index, clock * 2, 0)
		end
		frames[#parts] = if strength > 0.9
			then CFrame.new(position.X, 0.18, position.Z) * CFrame.Angles(0, 0, math.pi / 2)
			else away
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)

	local closeness = math.clamp(1 - (StormView.Distance - 40) / 500, 0, 1)
	Sounds.Wind((0.08 + closeness * closeness * 0.8) * strength, 0.45 + closeness * 0.35 + tint * 0.25)
end

return StormView
