--!nocheck

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local projectRoot = process.args[1] or "."
local map = roblox.deserializeModel(fs.readFile(`{projectRoot}/assets/Map.rbxm`))[1]
local solids = {}
for _, part in map:GetDescendants() do
	if part:IsA("BasePart") and part.CanCollide and part.Name ~= "Ground" then
		table.insert(solids, part)
	end
end

local function blocker(x, z, halfWidth, height)
	for _, part in solids do
		local at, size = part.CFrame.Position, part.Size
		local isLow = at.Y - size.Y / 2 < height
		if
			isLow
			and math.abs(at.X - x) < size.X / 2 + halfWidth
			and math.abs(at.Z - z) < size.Z / 2 + halfWidth
		then
			return part.Name
		end
	end
	return nil
end

for z = 40, 100 do
	assert(not blocker(0, z, 2, 6), "a player should walk straight through the gate")
end
assert(blocker(0, 48, 5, 6), "the truck should not fit through the gate")
for x = -52, 52, 4 do
	if math.abs(x) > 8 then
		assert(blocker(x, 48, 1, 6), `gap in the front fence at {x}`)
	end
	assert(blocker(x, 107, 1, 6), `gap in the back fence at {x}`)
end
for z = 50, 105, 5 do
	assert(blocker(-56, z, 1, 6) and blocker(56, z, 1, 6), `gap in the side fence at {z}`)
end
for z = -120, 30, 3 do
	assert(not blocker(0, z, 7, 8), "the truck needs a clear way into the yard")
end
print("pass the pen is closed all round, players fit the gate and the truck reaches the yard")
