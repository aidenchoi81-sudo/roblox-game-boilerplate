--!nocheck

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local Harness = {}

function Harness.Loader(root)
	local cache = {}
	local env = {
		Vector3 = roblox.Vector3,
		Vector2 = roblox.Vector2,
		CFrame = roblox.CFrame,
		Color3 = roblox.Color3,
		UDim2 = roblox.UDim2,
		Enum = roblox.Enum,
	}
	env.Random = {
		new = function(seed)
			local state = (seed or 1) % 2147483647
			if state == 0 then
				state = 1
			end
			local function nextUnit()
				state = state * 48271 % 2147483647
				return state / 2147483647
			end
			return {
				NextNumber = function(_, low, high)
					return (low or 0) + ((high or 1) - (low or 0)) * nextUnit()
				end,
				NextInteger = function(_, low, high)
					return math.min(low + math.floor(nextUnit() * (high - low + 1)), high)
				end,
			}
		end,
	}

	local load
	local function handle(side, name)
		return setmetatable({ Side = side, Name = name }, {
			__index = function(_, key)
				if key == "WaitForChild" then
					return function(_, child)
						return handle(if child == "Shared" then "shared" else side, child)
					end
				elseif key == "Parent" then
					return handle(side, "")
				end
				return handle(side, key)
			end,
		})
	end
	function load(side, name)
		local path = `{root}/src/{side}/{name}.luau`
		if cache[path] == nil then
			local scriptEnv = {
				script = handle(side, name),
				game = {
					GetService = function()
						return handle("shared", "")
					end,
				},
				require = function(target)
					return load(target.Side, target.Name)
				end,
			}
			for key, value in env do
				scriptEnv[key] = value
			end
			cache[path] = luau.load(
				fs.readFile(path),
				{ debugName = path, environment = scriptEnv, injectGlobals = true }
			)()
		end
		return cache[path]
	end
	return load, env
end

return Harness
