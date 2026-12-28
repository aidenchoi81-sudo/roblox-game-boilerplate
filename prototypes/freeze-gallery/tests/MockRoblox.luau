local roblox = require("@lune/roblox")
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local Mock = {}

local Vector3 = roblox.Vector3
local RealCFrame = roblox.CFrame

local function lookAlong(position, direction)
	local back = -direction.Unit
	local right = Vector3.new(0, 1, 0):Cross(back).Unit
	return RealCFrame.fromMatrix(position, right, back:Cross(right), back)
end

local CFrame = setmetatable({
	lookAlong = lookAlong,
	lookAt = function(from, to)
		return lookAlong(from, to - from)
	end,
}, { __index = RealCFrame })
Mock.CFrame = CFrame

local clock = 1000
local queue = {}
local cancelled = {}

local function resume(thread, ...)
	if cancelled[thread] then
		return
	end
	local ok, message = coroutine.resume(thread, ...)
	if not ok then
		error(debug.traceback(thread, tostring(message)), 0)
	end
end

local task = {}
function task.spawn(callback, ...)
	local thread = if type(callback) == "thread" then callback else coroutine.create(callback)
	resume(thread, ...)
	return thread
end
function task.wait(seconds)
	table.insert(
		queue,
		{ At = clock + math.max(seconds or 0, 1 / 60), Thread = coroutine.running(), From = clock }
	)
	return coroutine.yield()
end
function task.delay(seconds, callback, ...)
	local thread = coroutine.create(callback)
	table.insert(queue, { At = clock + seconds, Thread = thread, From = clock })
	return thread
end
function task.cancel(thread)
	cancelled[thread] = true
end

local Signal = {}
Signal.__index = Signal
function Signal.new()
	return setmetatable({ Callbacks = {} }, Signal)
end
function Signal:Connect(callback)
	local entry = { Callback = callback }
	table.insert(self.Callbacks, entry)
	return {
		Disconnect = function()
			local index = table.find(self.Callbacks, entry)
			if index then
				table.remove(self.Callbacks, index)
			end
		end,
	}
end
function Signal:Fire(...)
	for _, entry in table.clone(self.Callbacks) do
		task.spawn(entry.Callback, ...)
	end
end

local parents = {
	Part = "BasePart",
	BasePart = "PVInstance",
	Model = "PVInstance",
	Workspace = "Model",
	Frame = "GuiObject",
	TextLabel = "GuiObject",
	TextButton = "GuiObject",
	ViewportFrame = "GuiObject",
}

local defaults = {
	Humanoid = { Health = 100, HipHeight = 2, WalkSpeed = 16 },
	Part = {
		CFrame = RealCFrame.new(),
		Transparency = 0,
		Anchored = false,
		Size = Vector3.new(4, 1.2, 2),
		Orientation = Vector3.zero,
		Shape = "Block",
	},
	UIScale = { Scale = 1 },
	TextButton = { Visible = true },
	Frame = { Visible = true },
	TextLabel = { Text = "", Visible = true },
	SpotLight = { Enabled = true },
	AnimationTrack = { IsPlaying = false },
	Camera = { ViewportSize = roblox.Vector2.new(1280, 720), FieldOfView = 70, CameraSubject = false },
	Lighting = { Ambient = roblox.Color3.new(0.4, 0.4, 0.5), Brightness = 1 },
	ProximityPrompt = { Enabled = true },
}

local signalNames = {
	"Triggered",
	"OnServerEvent",
	"OnClientEvent",
	"PlayerAdded",
	"PlayerRemoving",
	"DescendantAdded",
	"ChildRemoved",
	"Running",
	"Activated",
	"InputBegan",
	"JumpRequest",
	"RenderStepped",
	"Completed",
}

local Methods = {}
local newInstance
local tags = {}

local function isDestroyed(self)
	return rawget(self, "_destroyed")
end

function Methods:IsA(name)
	local class = rawget(self, "_class")
	while class do
		if class == name then
			return true
		end
		class = parents[class]
	end
	return name == "Instance"
end
function Methods:GetChildren()
	return table.clone(rawget(self, "_children"))
end
function Methods:GetDescendants()
	local found = {}
	local function visit(node)
		for _, child in rawget(node, "_children") do
			table.insert(found, child)
			visit(child)
		end
	end
	visit(self)
	return found
end
function Methods:FindFirstChild(name)
	for _, child in rawget(self, "_children") do
		if child.Name == name then
			return child
		end
	end
	return nil
end
function Methods:FindFirstChildOfClass(class)
	for _, child in rawget(self, "_children") do
		if rawget(child, "_class") == class then
			return child
		end
	end
	return nil
end
function Methods:WaitForChild(name)
	local deadline = clock + 10
	while clock < deadline do
		local child = self:FindFirstChild(name)
		if child then
			return child
		end
		task.wait()
	end
	error(`Infinite yield on {self.Name}.{name}`)
end
function Methods:IsDescendantOf(other)
	local node = self.Parent
	while node do
		if node == other then
			return true
		end
		node = node.Parent
	end
	return false
end
function Methods:SetAttribute(name, value)
	assert(value == nil or type(value) ~= "table", "Unsupported attribute type")
	local attributes = rawget(self, "_attributes")
	if attributes[name] ~= value then
		attributes[name] = value
		local signal = rawget(self, "_attributeSignals")[name]
		if signal then
			signal:Fire()
		end
	end
end
function Methods:GetAttribute(name)
	return rawget(self, "_attributes")[name]
end
function Methods:GetAttributeChangedSignal(name)
	local signals = rawget(self, "_attributeSignals")
	signals[name] = signals[name] or Signal.new()
	return signals[name]
end
function Methods:Destroy()
	self.Parent = nil
	for _, node in self:GetDescendants() do
		rawset(node, "_destroyed", true)
	end
	rawset(self, "_destroyed", true)
end
function Methods:PivotTo(frame)
	local pivot = self.PrimaryPart or self:FindFirstChild("HumanoidRootPart")
	local delta = frame * pivot.CFrame:Inverse()
	for _, node in self:GetDescendants() do
		if node:IsA("BasePart") then
			node.CFrame = delta * node.CFrame
		end
	end
end
function Methods:SetNetworkOwner()
	assert(not self.Anchored, "Network ownership cannot be set on an anchored part")
	assert(self:IsDescendantOf(Mock.Workspace), "Network ownership needs a part in Workspace")
end
function Methods:MoveTo(target)
	rawset(self, "_target", target)
end
function Methods:LoadAnimation()
	return newInstance("AnimationTrack")
end
function Methods:Play()
	local tween = rawget(self, "_tween")
	if tween then
		for name, value in tween.Goal do
			tween.Target[name] = value
		end
		task.delay(tween.Seconds, function()
			self.Completed:Fire()
		end)
	end
	self.IsPlaying = true
end
function Methods:Stop()
	self.IsPlaying = false
end
function Methods:AdjustSpeed() end

local meta = {}
function meta.__index(self, key)
	if key == "Parent" then
		return rawget(self, "_parent")
	end
	if key == "ClassName" then
		return rawget(self, "_class")
	end
	if Methods[key] then
		return Methods[key]
	end
	local props = rawget(self, "_props")
	if props[key] ~= nil then
		return props[key]
	end
	if key == "Position" and props.CFrame then
		return props.CFrame.Position
	end
	if table.find(signalNames, key) then
		props[key] = Signal.new()
		return props[key]
	end
	local child = Methods.FindFirstChild(self, key)
	if child then
		return child
	end
	if key == "PrimaryPart" or key == "Character" then
		return nil
	end
	error(`{key} is not set on {rawget(self, "_class")} {props.Name}`, 2)
end
function meta.__newindex(self, key, value)
	if key == "Parent" then
		assert(not (isDestroyed(self) and value), "Parent of a destroyed instance is locked")
		local old = rawget(self, "_parent")
		if old == value then
			return
		end
		if old then
			local siblings = rawget(old, "_children")
			table.remove(siblings, table.find(siblings, self) :: number)
			old.ChildRemoved:Fire(self)
		end
		rawset(self, "_parent", value)
		if value then
			table.insert(rawget(value, "_children"), self)
			local node = value
			while node do
				node.DescendantAdded:Fire(self)
				node = node.Parent
			end
		end
		return
	end
	local props = rawget(self, "_props")
	if key == "Position" and props.CFrame then
		props.CFrame = RealCFrame.new(value)
		return
	end
	props[key] = value
end

function newInstance(class)
	local self = setmetatable({
		_class = class,
		_children = {},
		_attributes = {},
		_attributeSignals = {},
		_props = { Name = class },
	}, meta)
	for name, value in defaults[class] or {} do
		self[name] = value
	end
	return self
end

local services = {}
local function service(name)
	if not services[name] then
		services[name] = newInstance(name)
	end
	return services[name]
end

local workspace = service("Workspace")
Mock.Workspace = workspace
workspace.CurrentCamera = newInstance("Camera")
rawset(workspace, "GetServerTimeNow", function()
	return clock
end)

local function rig(name)
	local model = newInstance("Model")
	model.Name = name
	for _, entry in
		{ { "HumanoidRootPart", Vector3.new(2, 2, 1), 0 }, { "Head", Vector3.new(1.2, 1.2, 1.2), 1.6 } }
	do
		local part = newInstance("Part")
		part.Name = entry[1]
		part.Size = entry[2]
		part.CFrame = RealCFrame.new(0, entry[3], 0)
		part.Transparency = if entry[1] == "Head" then 0 else 1
		part.Parent = model
	end
	model.PrimaryPart = model:FindFirstChild("HumanoidRootPart")
	newInstance("Humanoid").Parent = model
	local script = newInstance("LocalScript")
	script.Name = "Animate"
	script.Parent = model
	return model
end

local players = service("Players")
rawset(players, "GetPlayers", function()
	return players:GetChildren()
end)
rawset(players, "CreateHumanoidModelFromDescriptionAsync", function()
	task.wait(0.2)
	if Mock.FailRigs then
		error("rig download failed")
	end
	return rig("Bot")
end)
rawset(service("PhysicsService"), "RegisterCollisionGroup", function() end)
rawset(service("PhysicsService"), "CollisionGroupSetCollidable", function() end)
rawset(service("StarterGui"), "SetCoreGuiEnabled", function() end)
rawset(service("CollectionService"), "AddTag", function(_, instance, tag)
	tags[tag] = tags[tag] or {}
	table.insert(tags[tag], instance)
end)
rawset(service("CollectionService"), "GetTagged", function(_, tag)
	local found = {}
	for _, instance in tags[tag] or {} do
		if not isDestroyed(instance) then
			table.insert(found, instance)
		end
	end
	return found
end)
rawset(service("TweenService"), "Create", function(_, target, info, goal)
	local tween = newInstance("Tween")
	rawset(tween, "_tween", { Target = target, Goal = goal, Seconds = info.Seconds })
	return tween
end)
service("GuiService").ReducedMotionEnabled = false
service("UserInputService").PreferredInput = roblox.Enum.KeyCode.E

function Mock.AddPlayer(name)
	local player = newInstance("Player")
	player.Name = name
	player.DisplayName = name
	local gui = newInstance("PlayerGui")
	gui.Parent = player
	rawset(player, "LoadCharacterAsync", function()
		task.wait(0.3)
		if player.Character then
			player.Character:Destroy()
		end
		local character = rig(name)
		character.Parent = workspace
		player.Character = character
	end)
	if not rawget(players, "_props").LocalPlayer then
		players.LocalPlayer = player
	end
	player.Parent = players
	players.PlayerAdded:Fire(player)
	return player
end

function Mock.RemovePlayer(player)
	players.PlayerRemoving:Fire(player)
	player.Parent = nil
	if player.Character then
		player.Character:Destroy()
	end
end

local enumProxy = setmetatable({}, {
	__index = function(_, group)
		return setmetatable({}, {
			__index = function(_, item)
				local ok, value = pcall(function()
					return roblox.Enum[group][item]
				end)
				return if ok then value else `{group}.{item}`
			end,
		})
	end,
})
Mock.Enum = enumProxy

local instanceLibrary = {
	new = function(class)
		local instance = newInstance(class)
		if class == "RemoteEvent" then
			rawset(instance, "FireAllClients", function(_, ...)
				instance.OnClientEvent:Fire(...)
			end)
			rawset(instance, "FireServer", function(_, ...)
				instance.OnServerEvent:Fire(players.LocalPlayer, ...)
			end)
		end
		return instance
	end,
}

local sources = {}
local loaded = {}

local environment = {
	game = {
		GetService = function(_, name)
			return service(name)
		end,
	},
	Instance = instanceLibrary,
	Vector3 = Vector3,
	Vector2 = roblox.Vector2,
	CFrame = CFrame,
	Color3 = roblox.Color3,
	UDim2 = roblox.UDim2,
	UDim = roblox.UDim,
	Font = roblox.Font,
	NumberSequence = roblox.NumberSequence,
	Enum = enumProxy,
	TweenInfo = {
		new = function(seconds)
			return { Seconds = seconds }
		end,
	},
	Random = {
		new = function()
			return {
				NextNumber = function(_, low, high)
					return (low or 0) + math.random() * ((high or 1) - (low or 0))
				end,
				NextInteger = function(_, low, high)
					return math.random(low, high)
				end,
			}
		end,
	},
	os = setmetatable({
		clock = function()
			return clock
		end,
	}, { __index = os }),
	task = task,
	print = function(...)
		if not Mock.IsQuiet then
			print(...)
		end
	end,
	warn = function(...)
		print("WARN", ...)
	end,
}

local function run(node)
	local source = sources[node]
	local own = table.clone(environment)
	own.script = node
	own.require = function(other)
		if loaded[other] == nil then
			loaded[other] = run(other)
		end
		return loaded[other]
	end
	return luau.load(source.Text, { debugName = source.Path, environment = own })()
end

local function mount(path, parent, name)
	local folder = newInstance("Folder")
	folder.Name = name
	folder.Parent = parent
	for _, file in fs.readDir(path) do
		local node = newInstance("ModuleScript")
		node.Name = string.gsub(string.gsub(file, "%.luau$", ""), "%.%a+$", "")
		sources[node] = { Text = fs.readFile(`{path}/{file}`), Path = file }
		node.Parent = folder
	end
	return folder
end

function Mock.Mount(root)
	Mock.Shared = mount(`{root}/shared`, service("ReplicatedStorage"), "Shared")
	Mock.Server = mount(`{root}/server`, service("ServerScriptService"), "Server")
	Mock.Client = mount(`{root}/client`, service("StarterPlayerScripts"), "Client")
end

function Mock.Require(node)
	if loaded[node] == nil then
		loaded[node] = run(node)
	end
	return loaded[node]
end

function Mock.Run(node)
	return task.spawn(function()
		run(node)
	end)
end

Mock.Service = service
Mock.Task = task

function Mock.Now()
	return clock
end

local bodyRadius = 1

local function isBlocked(position, layout)
	if
		math.abs(position.X) > layout.HalfWidth - bodyRadius
		or math.abs(position.Z) > layout.HalfDepth - bodyRadius
	then
		return true
	end
	for _, wall in layout.Partitions do
		if
			math.abs(position.X - wall.X) < wall.Width / 2 + bodyRadius
			and math.abs(position.Z - wall.Z) < wall.Depth / 2 + bodyRadius
		then
			return true
		end
	end
	for _, plinth in layout.Plinths do
		local half = layout.PlinthSize / 2 + bodyRadius
		if
			math.abs(position.X - plinth.Position.X) < half
			and math.abs(position.Z - plinth.Position.Z) < half
		then
			return true
		end
	end
	return false
end

local function simulateBodies(dt)
	local layout = Mock.Require(Mock.Shared.Layout)
	for _, model in workspace:GetChildren() do
		local humanoid = if model:IsA("Model") then model:FindFirstChildOfClass("Humanoid") else nil
		local target = if humanoid then rawget(humanoid, "_target") else nil
		local root = if target then model:FindFirstChild("HumanoidRootPart") else nil
		if root and not root.Anchored then
			local position = root.Position
			local offset = Vector3.new(target.X - position.X, 0, target.Z - position.Z)
			if offset.Magnitude > 0.2 then
				local direction = offset.Unit
				local stride = direction * math.min(humanoid.WalkSpeed * dt, offset.Magnitude)
				local moved = position
				for _, axis in { Vector3.new(stride.X, 0, 0), Vector3.new(0, 0, stride.Z) } do
					if not isBlocked(moved + axis, layout) then
						moved += axis
					end
				end
				model:PivotTo(CFrame.lookAlong(moved, direction))
			end
		end
	end
end

function Mock.Step(dt)
	clock += dt
	simulateBodies(dt)
	local due = {}
	for index = #queue, 1, -1 do
		if queue[index].At <= clock then
			table.insert(due, 1, table.remove(queue, index))
		end
	end
	table.sort(due, function(a, b)
		return a.At < b.At
	end)
	for _, entry in due do
		resume(entry.Thread, clock - entry.From)
	end
	service("RunService").RenderStepped:Fire(dt)
end

function Mock.RunUntil(condition, seconds)
	local deadline = clock + seconds
	while clock < deadline do
		Mock.Step(1 / 20)
		if condition() then
			return true
		end
	end
	return false
end

return Mock
