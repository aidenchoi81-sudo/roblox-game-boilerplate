--!nocheck

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local projectRoot = process.args[1] or "."
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local built = {}

local function handle(side, name)
	return setmetatable({ Side = side, Name = name }, {
		__index = function(_, key)
			if key == "WaitForChild" then
				return function(_, child)
					return handle(if child == "Shared" then "shared" else side, child)
				end
			end
			return handle(side, key)
		end,
	})
end

local bakedWorkspace = roblox.Instance.new("Folder")
local environment = {
	workspace = bakedWorkspace,
	game = {
		GetService = function()
			return handle("shared", "")
		end,
	},
	CFrame = setmetatable({
		lookAt = function(from, to)
			local back = (from - to).Unit
			local right = Vector3.new(0, 1, 0):Cross(back).Unit
			return CFrame.fromMatrix(from, right, back:Cross(right), back)
		end,
	}, { __index = CFrame }),
}
for _, name in { "Instance", "Vector3", "Vector2", "Color3", "UDim2", "Enum", "PhysicalProperties", "Font" } do
	environment[name] = roblox[name]
end

local function load(side, name)
	local path = `{projectRoot}/src/{side}/{name}.luau`
	if built[path] == nil then
		local moduleEnvironment = table.clone(environment)
		moduleEnvironment.script = handle(side, name)
		moduleEnvironment.require = function(target)
			return load(target.Side, target.Name)
		end
		built[path] = luau.load(fs.readFile(path), { debugName = path, environment = moduleEnvironment })()
	end
	return built[path]
end

local function save(object, name)
	fs.writeFile(`{projectRoot}/assets/{name}.rbxm`, roblox.serializeModel({ object }))
end

local Blocks = load("shared", "Blocks")
local Config = load("shared", "Config")
save(load("server", "MapBuilder").Build(), "Map")

local preview = roblox.Instance.new("Folder")
preview.Name = "Preview"
local function show(piece, parent)
	local part = Blocks.Part(piece)
	part.Parent = parent
	return part
end

local truckModel = roblox.Instance.new("Model")
truckModel.Name = "TruckPreview"
truckModel.Parent = preview
for _, panel in load("server", "TruckBuilder").Panels do
	local piece = table.clone(panel)
	piece.At = Config.Map.TruckSpawn * panel.At
	show(piece, truckModel)
end

local stormModel = roblox.Instance.new("Model")
stormModel.Name = "TornadoPreview"
stormModel.Parent = preview
local centre = Config.Storm.PathCentre
for index = 1, 14 do
	local share = (index - 1) / 13
	local radius = 6 + share * share * 44
	show({
		Size = Vector3.new(13, radius * 2, radius * 2),
		At = CFrame.new(centre + Vector3.new(math.sin(index * 0.55) * share * 13, 5 + (index - 1) * 11, 0))
			* CFrame.Angles(0, 0, math.pi / 2),
		Color = roblox.Color3.fromRGB(104, 110, 122),
		Shape = "Cylinder",
	}, stormModel)
end
save(preview, "Preview")
print("Baked assets/Map.rbxm and assets/Preview.rbxm")
