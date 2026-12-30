--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Layout = require(Shared.Layout)
local Tells = require(Shared.Tells)
local Session = require(script.Parent.Session)

local Statues = {}

local wrongShakeSeconds = 0.6
local tilted: { [Model]: boolean } = {}

local function degreesFor(statue: Model, now: number): number
	local wrongAt = statue:GetAttribute("WronglyAccusedAt") :: number?
	if wrongAt and now - wrongAt < wrongShakeSeconds then
		return math.sin((now - wrongAt) * 60) * 5 * (1 - (now - wrongAt) / wrongShakeSeconds)
	end
	local startedAt = statue:GetAttribute("StartedAt") :: number?
	if not startedAt then
		return 0
	end
	local strain = Tells.Strain(
		statue:GetAttribute("StrainAtStart") :: number,
		startedAt,
		statue:GetAttribute("IsCarrying") == true,
		now
	)
	return Tells.WobbleDegrees(strain, statue:GetAttribute("Seed") :: number, math.max(now - startedAt, 0))
end

function Statues.Start()
	RunService.RenderStepped:Connect(function()
		local now = Workspace:GetServerTimeNow()
		for _, statue in Session.Statues:GetChildren() do
			local index = statue:GetAttribute("PlinthIndex") :: number?
			if statue:IsA("Model") and statue.PrimaryPart and index then
				local degrees = degreesFor(statue, now)
				if degrees ~= 0 or tilted[statue] then
					tilted[statue] = degrees ~= 0
					statue:PivotTo(
						Layout.PlinthFrame(index)
							* CFrame.Angles(math.rad(degrees * 0.4), 0, math.rad(degrees))
					)
				end
			end
		end
	end)
	Session.Statues.ChildRemoved:Connect(function(child: Instance)
		tilted[child :: any] = nil
	end)
end

return Statues
