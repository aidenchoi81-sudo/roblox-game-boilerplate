--!nocheck

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local task = require("@lune/task")

local FakeEngine = require("./FakeEngine")

local projectRoot = process.args[1]
local device = process.args[2] or "Keyboard"
local seconds = tonumber(process.args[3]) or 150
local wantedCargo = tonumber(process.args[4]) or 2
local snapshotPath = process.args[5]

local Vector3, Vector2, CFrame, Enum = roblox.Vector3, roblox.Vector2, roblox.CFrame, roblox.Enum
local dt = 1 / 30
local newSignal = FakeEngine.Signal
local stickTouch = nil

local timers = {}
local fakeTask = {
	delay = function(after, handler, ...)
		table.insert(timers, { At = FakeEngine.Clock + after, Handler = handler, Args = { ... } })
	end,
	spawn = task.spawn,
}

local services = {}
local function service(name)
	services[name] = services[name] or FakeEngine.New(name)
	return services[name]
end
local workspace = service("Workspace")
local camera = FakeEngine.New("Camera")
camera.ViewportSize = FakeEngine.Viewport
camera.CFrame = CFrame.new(0, 20, 40)
camera.Parent = workspace
workspace.CurrentCamera = camera

local function copyInto(source, parent)
	local copy = FakeEngine.New(source.ClassName, source.Name)
	if source:IsA("BasePart") then
		copy.CFrame, copy.Size, copy.Color = source.CFrame, source.Size, source.Color
		copy.Transparency, copy.Material = source.Transparency, source.Material
		copy.Anchored = source.Anchored
		if source.ClassName == "Part" then
			copy.Shape = source.Shape
		end
	end
	copy.Parent = parent
	for _, child in source:GetChildren() do
		copyInto(child, copy)
	end
end
for _, name in { "Map", "Preview" } do
	for _, model in roblox.deserializeModel(fs.readFile(`{projectRoot}/assets/{name}.rbxm`)) do
		copyInto(model, workspace)
	end
end

local function loadFolder(path, name, parent)
	local folder = FakeEngine.New("Folder", name)
	folder.Parent = parent
	for _, file in fs.readDir(path) do
		local module = FakeEngine.New("ModuleScript", string.match(file, "^%w+"))
		module.Source = fs.readFile(`{path}/{file}`)
		module.Parent = folder
	end
	return folder
end
loadFolder(`{projectRoot}/src/shared`, "Shared", service("ReplicatedStorage"))
local serverFolder = loadFolder(`{projectRoot}/src/server`, "Server", service("ServerScriptService"))
local clientFolder = loadFolder(`{projectRoot}/src/client`, "Client", service("StarterPlayer"))

local keys, mouseDown, gamepad = {}, false, { X = 0, Y = 0, Fire = false }
local mousePosition = Vector2.new(640, 360)
local input = {
	PreferredInput = device,
	TouchStarted = newSignal(),
	TouchMoved = newSignal(),
	TouchEnded = newSignal(),
	InputBegan = newSignal(),
	InputEnded = newSignal(),
	WindowFocusReleased = newSignal(),
	IsKeyDown = function(_, key)
		return keys[key.Name] == true
	end,
	IsMouseButtonPressed = function()
		return false
	end,
	IsGamepadButtonDown = function(_, _, key)
		return gamepad.Fire and key.Name == "ButtonR2"
	end,
	GetGamepadState = function()
		if device ~= "Gamepad" then
			return {}
		end
		return { { KeyCode = Enum.KeyCode.Thumbstick1, Position = Vector3.new(gamepad.X, gamepad.Y, 0) } }
	end,
	GetMouseLocation = function()
		return mousePosition
	end,
	GetMouseDelta = function()
		return Vector2.zero
	end,
}
local run = {
	Heartbeat = newSignal(),
	PreSimulation = newSignal(),
	PreRender = newSignal(),
	IsStudio = function()
		return true
	end,
}
local localPlayer
local players = {
	PlayerAdded = newSignal(),
	PlayerRemoving = newSignal(),
	GetPlayers = function()
		return { localPlayer }
	end,
	GetPlayerFromCharacter = function(_, character)
		return if character == localPlayer.Character then localPlayer else nil
	end,
	GetPlayerByUserId = function(_, userId)
		return if userId == localPlayer.UserId then localPlayer else nil
	end,
}
local fakes = {
	Players = players,
	RunService = run,
	UserInputService = input,
	GuiService = {
		ReducedMotionEnabled = false,
		TouchControlsEnabled = true,
		GetGuiInset = function()
			return Vector2.zero, Vector2.zero
		end,
	},
	PhysicsService = {
		RegisterCollisionGroup = function() end,
		CollisionGroupSetCollidable = function() end,
	},
	ContentProvider = { PreloadAsync = function() end },
	SoundService = FakeEngine.New("SoundService"),
	ProximityPromptService = {},
	TweenService = {
		Create = function(_, object, _, goals)
			return {
				Play = function()
					for name, value in goals do
						object[name] = value
					end
				end,
			}
		end,
	},
}

localPlayer = FakeEngine.New("Player", "Tester")
localPlayer.UserId = 77
FakeEngine.Client = localPlayer
local playerGui = FakeEngine.New("Folder", "PlayerGui")
playerGui.Parent = localPlayer
local character = FakeEngine.New("Model", "Character")
character.Parent = workspace
local humanoid = FakeEngine.New("Humanoid")
humanoid.Parent = character
local body = FakeEngine.New("Part", "HumanoidRootPart")
body.CFrame = CFrame.new(0, 3, 40)
body.Transparency = 1
body.Parent = character
localPlayer.Character = character
players.LocalPlayer = localPlayer

local gameProxy = {
	GetService = function(_, name)
		return fakes[name] or service(name)
	end,
}

local instanceProxy = {
	new = function(class)
		return FakeEngine.New(class)
	end,
}
local enumProxy = setmetatable({
	PreferredInput = { Touch = "Touch", Gamepad = "Gamepad", KeyboardAndMouse = "Keyboard" },
}, { __index = Enum })

local caches = { Server = {}, Client = {} }
local globals = {
	workspace = workspace,
	game = gameProxy,
	Instance = instanceProxy,
	Enum = enumProxy,
	task = fakeTask,
	os = {
		clock = function()
			return FakeEngine.Clock
		end,
	},
	TweenInfo = { new = function() end },
	PhysicalProperties = roblox.PhysicalProperties,
	Random = {
		new = function()
			return {
				NextNumber = function(_, low, high)
					return low + (high - low) * math.random()
				end,
				NextInteger = function(_, low, high)
					return math.random(low, high)
				end,
			}
		end,
	},
}
for _, name in { "Vector3", "Vector2", "CFrame", "Color3", "UDim", "UDim2", "NumberSequence", "Ray" } do
	globals[name] = roblox[name]
end
globals.CFrame = setmetatable({
	lookAt = function(from, to)
		local back = (from - to).Unit
		local right = Vector3.new(0, 1, 0):Cross(back).Unit
		return CFrame.fromMatrix(from, right, back:Cross(right), back)
	end,
}, { __index = CFrame })
local function runScript(side, source)
	local environment = { script = source }
	for name, value in globals do
		environment[name] = value
	end
	environment.require = function(module)
		if caches[side][module] == nil then
			caches[side][module] = runScript(side, module)
		end
		return caches[side][module]
	end
	return luau.load(source.Source, { debugName = source.Name, environment = environment })()
end

runScript("Server", serverFolder.Main)
runScript("Client", clientFolder.Main)

local eventLog = {}
service("ReplicatedStorage").Remotes.Effect.OnClientEvent:Connect(function(name)
	table.insert(eventLog, string.format("%6.1f %s", FakeEngine.Clock - 1000, name))
end)

assert(not workspace:FindFirstChild("Preview"), "the preview should be gone once the game runs")
local mapCount = 0
for _, child in workspace:GetChildren() do
	mapCount += if child.Name == "Map" then 1 else 0
end
assert(mapCount == 1, "there should be exactly one map")

local state = service("ReplicatedStorage").State
local lootFolder = state.Loot
local truck = workspace.Truck
local root = truck.Root
local welded = {}
for _, part in truck:GetChildren() do
	if part ~= root then
		welded[part] = root.CFrame:ToObjectSpace(part.CFrame)
	end
end
local hold = true
local frame = 0
local texts = {}
local snapshots = {}
local marks = {}

local function snapshot(name)
	if not snapshotPath or marks[name] then
		return
	end
	marks[name] = true
	for part, offset in welded do
		part.CFrame = root.CFrame * offset
	end
	local parts = {}
	for _, part in workspace:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 and part.Position.Y > -400 then
			local shape = if part.ClassName == "WedgePart"
				then "Wedge"
				elseif part.ClassName == "Part" and part.Shape == Enum.PartType.Cylinder then "Cylinder"
				else "Block"
			table.insert(parts, {
				Shape = shape,
				Size = { part.Size.X, part.Size.Y, part.Size.Z },
				Frame = { part.CFrame:GetComponents() },
				Color = { part.Color.R, part.Color.G, part.Color.B },
				Alpha = 1 - part.Transparency,
				Glow = part.Material == Enum.Material.Neon,
			})
		end
	end
	table.insert(snapshots, {
		Name = name,
		Camera = { camera.CFrame:GetComponents() },
		FieldOfView = camera.FieldOfView,
		Parts = parts,
		Prompt = playerGui.Hud.TextLabel.Text,
	})
end

local function bot()
	keys = {}
	local wasDown = mouseDown
	mouseDown = false
	local seat = humanoid.SeatPart
	if not seat then
		if FakeEngine.Clock > 1001.2 then
			for _, prompt in truck:GetDescendants() do
				if prompt.ClassName == "ProximityPrompt" and prompt.ActionText == "Drive" then
					prompt.Triggered:Fire(localPlayer)
				end
			end
		end
		return
	end
	local storm = state:GetAttribute("StormPosition")
	local cargo = state:GetAttribute("Cargo")
	local line = state:GetAttribute("HasLine")
	local offset = Vector3.new(storm.X - root.Position.X, 0, storm.Z - root.Position.Z)
	local throttle, steer = 0, 0
	local goal
	if state:GetAttribute("Phase") == "Storm" then
		if cargo >= wantedCargo and not line then
			goal = Vector3.zero
		elseif offset.Magnitude > 102 and not line then
			goal = storm
		elseif offset.Magnitude < 78 then
			goal = root.Position - offset
		end
		if goal then
			local to = goal - root.Position
			local look = root.CFrame.LookVector
			local cross = look.X * to.Z - look.Z * to.X
			local angle = math.atan2(cross, look.X * to.X + look.Z * to.Z)
			steer = if math.abs(angle) > 0.06 then math.sign(angle) else 0
			throttle = 1
			if goal == storm and offset.Magnitude < 160 and root.AssemblyLinearVelocity.Magnitude > 25 then
				throttle = -1
			end
		elseif root.AssemblyLinearVelocity.Magnitude > 4 then
			throttle = -0.6
			if root.AssemblyLinearVelocity:Dot(root.CFrame.LookVector) < 0 then
				throttle = 0.6
			end
		end
		local target
		for _, record in lootFolder:GetChildren() do
			if record:GetAttribute("State") == "Line" then
				local tension = record:GetAttribute("Tension")
				if tension > 0.7 then
					hold = false
				elseif tension < 0.3 then
					hold = true
				end
				mouseDown = hold
				if record:GetAttribute("Progress") > 0.45 then
					snapshot("Reel")
				end
			elseif record:GetAttribute("State") == "Orbit" and not target then
				local kind = record:GetAttribute("Kind")
				local angle = record:GetAttribute("Phase") + record:GetAttribute("Speed") * FakeEngine.Clock
				local radius = record:GetAttribute("Radius")
				local position = storm
					+ Vector3.new(
						math.cos(angle) * radius,
						record:GetAttribute("Height"),
						math.sin(angle) * radius
					)
				local point, isVisible = camera:WorldToScreenPoint(position)
				if (position - root.Position).Magnitude < 60 and isVisible and kind then
					target = Vector2.new(point.X, point.Y)
				end
			end
		end
		if not line and target and cargo < wantedCargo then
			mousePosition = target
			mouseDown = not wasDown
			snapshot("Aim")
		end
	end
	if device == "Keyboard" then
		keys.W, keys.S = throttle > 0, throttle < 0
		keys.D, keys.A = steer > 0, steer < 0
		if mouseDown ~= wasDown then
			local click = { UserInputType = Enum.UserInputType.MouseButton1, KeyCode = Enum.KeyCode.Unknown }
			if mouseDown then
				input.InputBegan:Fire(click, false)
			else
				input.InputEnded:Fire(click, false)
			end
		end
	elseif device == "Gamepad" then
		gamepad.Fire = mouseDown
		gamepad.X = steer * 0.7
		gamepad.Y = if throttle < 0 then -1 elseif throttle > 0 then 0.7 else 0
	else
		local touch = stickTouch
		if throttle ~= 0 then
			if not touch then
				touch = { Position = Vector3.new(150, 600, 0) }
				stickTouch = touch
				input.TouchStarted:Fire(touch, false)
			end
			touch.Position = Vector3.new(150 + steer * 44, if throttle < 0 then 662 else 556, 0)
			input.TouchMoved:Fire(touch)
		elseif touch then
			input.TouchEnded:Fire(touch)
			stickTouch = nil
		end
		if mouseDown ~= wasDown then
			local fire
			for _, object in playerGui.Hud:GetChildren() do
				if object.ClassName == "TextButton" and (object.Text == "FIRE" or object.Text == "REEL") then
					fire = object
				end
			end
			local press = { UserInputType = Enum.UserInputType.Touch }
			fire[if mouseDown then "InputBegan" else "InputEnded"]:Fire(press)
		end
	end
end

while FakeEngine.Clock < 1000 + seconds do
	FakeEngine.Clock += dt
	frame += 1
	for index = #timers, 1, -1 do
		local timer = timers[index]
		if timer.At <= FakeEngine.Clock then
			table.remove(timers, index)
			task.spawn(timer.Handler, table.unpack(timer.Args))
		end
	end
	bot()
	run.PreRender:Fire(dt)
	run.PreSimulation:Fire(dt)
	if root.Anchored then
		root.AssemblyLinearVelocity = Vector3.zero
	else
		local push = root.Push.PlaneVelocity
		local velocity = Vector3.new(push.X, 0, push.Y)
		root.AssemblyLinearVelocity = velocity
		root.CFrame = CFrame.new(root.Position + velocity * dt) * root.Upright.CFrame
	end
	run.Heartbeat:Fire(dt)
	local phase = state:GetAttribute("Phase")
	if
		snapshotPath
		and marks.RaceHome
		and not marks.Thrown
		and phase == "Storm"
		and state:GetAttribute("Cargo") == 3
	then
		service("ReplicatedStorage").Remotes.Test:FireServer("Throw")
	end
	if frame == 30 then
		local rail = workspace.Map.Pen.LeftLeaf.Rail
		assert(math.abs(rail.Position.Z - 48) > 1.5, "the gate should swing open for a player")
		snapshot("Gate")
	elseif frame == 75 then
		local rail = workspace.Map.Pen.LeftLeaf.Rail
		assert(math.abs(rail.Position.Z - 48) < 0.2, "the gate should close behind a player")
	end
	if frame == 60 then
		snapshot("Yard")
	end
	if
		phase == "Storm"
		and state:GetAttribute("Cargo") >= wantedCargo
		and state:GetAttribute("Charge") > 0.6
	then
		snapshot("RaceHome")
	end
	local stormGap = (state:GetAttribute("StormPosition") - root.Position) * Vector3.new(1, 0, 1)
	if
		phase == "Storm"
		and marks.RaceHome
		and stormGap.Magnitude < 62
		and state:GetAttribute("Charge") >= 1
	then
		snapshot("Chase")
	end
	if phase == "Thrown" and FakeEngine.Clock - state:GetAttribute("ThrowAt") > 1.7 then
		snapshot("Thrown")
	end
	local prompt = playerGui.Hud.TextLabel.Text
	texts[prompt] = (texts[prompt] or 0) + 1
	local position = root.Position
	if math.abs(position.X) > 5000 or position ~= position then
		error("truck left the world")
	end
end

print(`== {device}, {seconds}s simulated`)
print(table.concat(eventLog, "\n"))
print("prompts seen:")
for name, count in texts do
	print(string.format("  %5.1fs %s", count * dt, name))
end
for _, name in { "Runs", "Banks", "Throws", "Offers", "WentAgain" } do
	print(name, localPlayer:GetAttribute(name))
end
if snapshotPath then
	fs.writeFile(snapshotPath, require("@lune/serde").encode("json", snapshots))
end
