--!nocheck

local roblox = require("@lune/roblox")
local task = require("@lune/task")

local Vector3, Vector2, CFrame = roblox.Vector3, roblox.Vector2, roblox.CFrame

local FakeEngine = { Clock = 1000, Viewport = Vector2.new(1280, 720), Client = nil }

local parents = {
	Part = "BasePart",
	WedgePart = "BasePart",
	Seat = "BasePart",
	SpawnLocation = "BasePart",
	BasePart = "PVInstance",
	Model = "PVInstance",
	Frame = "GuiObject",
	TextLabel = "GuiObject",
	TextButton = "GuiObject",
}

local defaults = {
	Transparency = 0,
	AssemblyLinearVelocity = Vector3.zero,
	AssemblyAngularVelocity = Vector3.zero,
	Position = Vector3.zero,
	CFrame = CFrame.new(),
	Size = Vector3.new(4, 1, 2),
	Shape = "Block",
	Material = "Plastic",
	Anchored = false,
	Health = 100,
	Enabled = true,
	FieldOfView = 70,
	IsLoaded = false,
}
local eventNames = {
	ChildAdded = true,
	ChildRemoved = true,
	DescendantAdded = true,
	Triggered = true,
	CharacterAdded = true,
	InputBegan = true,
	InputEnded = true,
	Activated = true,
	OnServerEvent = true,
	OnClientEvent = true,
}
local nilable = { Parent = true, Occupant = true, SeatPart = true, Character = true, PrimaryPart = true }

function FakeEngine.Signal()
	local signal = { Handlers = {} }
	function signal:Connect(handler)
		table.insert(self.Handlers, handler)
		return { Disconnect = function() end }
	end
	function signal:Fire(...)
		for _, handler in self.Handlers do
			task.spawn(handler, ...)
		end
	end
	return signal
end

local secrets = setmetatable({}, { __mode = "k" })
local methods = {}

local function isA(class, wanted)
	while class do
		if class == wanted then
			return true
		end
		class = parents[class]
	end
	return wanted == "Instance"
end

local meta = {}
function meta.__index(object, key)
	local secret = secrets[object]
	if methods[key] then
		return methods[key]
	elseif eventNames[key] then
		secret.Events[key] = secret.Events[key] or FakeEngine.Signal()
		return secret.Events[key]
	elseif key == "Position" and isA(secret.Class, "BasePart") then
		return object.CFrame.Position
	elseif secret.Properties[key] ~= nil then
		return secret.Properties[key]
	end
	for _, child in secret.Children do
		if child.Name == key then
			return child
		end
	end
	if defaults[key] ~= nil then
		return defaults[key]
	elseif nilable[key] then
		return nil
	end
	error(`{secret.Class} "{secret.Properties.Name}" has no value for {key}`, 2)
end
function meta.__newindex(object, key, value)
	local secret = secrets[object]
	if key == "Parent" then
		local old = secret.Properties.Parent
		if old then
			local siblings = secrets[old].Children
			table.remove(siblings, table.find(siblings, object))
			old.ChildRemoved:Fire(object)
		end
		secret.Properties.Parent = value
		if value then
			table.insert(secrets[value].Children, object)
			value.ChildAdded:Fire(object)
		end
		return
	end
	secret.Properties[key] = value
end
function meta.__tostring(object)
	return object.Name
end

function FakeEngine.New(class, name)
	local object = setmetatable({}, meta)
	secrets[object] = {
		Class = class,
		Properties = { Name = name or class, ClassName = class },
		Children = {},
		Events = {},
		Attributes = {},
	}
	return object
end

function methods.IsA(object, class)
	return isA(secrets[object].Class, class)
end
function methods.GetChildren(object)
	return table.clone(secrets[object].Children)
end
function methods.GetDescendants(object)
	local found = {}
	local function visit(from)
		for _, child in secrets[from].Children do
			table.insert(found, child)
			visit(child)
		end
	end
	visit(object)
	return found
end
function methods.FindFirstChild(object, name)
	for _, child in secrets[object].Children do
		if child.Name == name then
			return child
		end
	end
	return nil
end
function methods.WaitForChild(object, name)
	return methods.FindFirstChild(object, name) or error(`WaitForChild would hang: {object.Name}.{name}`, 2)
end
function methods.FindFirstChildOfClass(object, class)
	for _, child in secrets[object].Children do
		if secrets[child].Class == class then
			return child
		end
	end
	return nil
end
function methods.IsDescendantOf(object, ancestor)
	local parent = object.Parent
	while parent do
		if parent == ancestor then
			return true
		end
		parent = parent.Parent
	end
	return false
end
function methods.Destroy(object)
	object.Parent = nil
end
function methods.GetAttribute(object, name)
	return secrets[object].Attributes[name]
end
function methods.SetAttribute(object, name, value)
	local kind = typeof(value)
	assert(kind ~= "table" and kind ~= "function", `attribute {name} cannot hold a {kind}`)
	secrets[object].Attributes[name] = value
end
function methods.GetPropertyChangedSignal(object, name)
	local events = secrets[object].Events
	events["Changed" .. name] = events["Changed" .. name] or FakeEngine.Signal()
	return events["Changed" .. name]
end
function methods.GetServerTimeNow()
	return FakeEngine.Clock
end
function methods.BulkMoveTo(_, parts, frames)
	assert(#parts == #frames, "BulkMoveTo lists differ in length")
	for index, part in parts do
		part.CFrame = frames[index]
	end
end
function methods.SetNetworkOwner(object, owner)
	assert(not object.Anchored, "SetNetworkOwner on an anchored part")
	secrets[object].Owner = owner
end
function methods.Sit(object, humanoid)
	object.Occupant = humanoid
	humanoid.SeatPart = object
	object:GetPropertyChangedSignal("Occupant"):Fire()
end
function methods.SetStateEnabled(object, _, isEnabled)
	secrets[object].Jumping = isEnabled
end
function methods.GetStateEnabled(object)
	return secrets[object].Jumping ~= false
end
function methods.FireServer(object, ...)
	object.OnServerEvent:Fire(FakeEngine.Client, ...)
end
function methods.FireAllClients(object, ...)
	object.OnClientEvent:Fire(...)
end
function methods.PivotTo(object, target)
	local primary = object.PrimaryPart
	if not primary then
		return
	end
	local inverse = primary.CFrame:Inverse()
	for _, part in secrets[object].Children do
		if part:IsA("BasePart") then
			part.CFrame = target * (inverse * part.CFrame)
		end
	end
end
function methods.ScaleTo(object, scale)
	assert(scale > 0, "ScaleTo needs a positive scale")
	local ratio = scale / (secrets[object].Scale or 1)
	secrets[object].Scale = scale
	local from = object.PrimaryPart.CFrame
	for _, part in secrets[object].Children do
		local offset = from:Inverse() * part.CFrame
		part.Size = part.Size * ratio
		part.CFrame = from * (CFrame.new(offset.Position * ratio) * (offset - offset.Position))
	end
end

function methods.ViewportPointToRay(camera, x, y)
	local viewport = FakeEngine.Viewport
	local scale = math.tan(math.rad(camera.FieldOfView) / 2)
	local right = (x / viewport.X * 2 - 1) * scale * viewport.X / viewport.Y
	local up = (1 - y / viewport.Y * 2) * scale
	local origin = camera.CFrame.Position
	local direction = camera.CFrame * Vector3.new(right, up, -1) - origin
	return { Origin = origin, Direction = direction.Unit }
end
methods.ScreenPointToRay = methods.ViewportPointToRay
function methods.WorldToScreenPoint(camera, position)
	local viewport = FakeEngine.Viewport
	local at = camera.CFrame:Inverse() * position
	local scale = math.tan(math.rad(camera.FieldOfView) / 2)
	local depth = -at.Z
	local x = (at.X / depth / (scale * viewport.X / viewport.Y) + 1) / 2 * viewport.X
	local y = (1 - at.Y / depth / scale) / 2 * viewport.Y
	local isVisible = depth > 0 and x > 0 and x < viewport.X and y > 0 and y < viewport.Y
	return Vector3.new(x, y, depth), isVisible
end

return FakeEngine
