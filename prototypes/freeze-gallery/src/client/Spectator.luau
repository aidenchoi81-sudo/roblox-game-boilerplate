--!strict

local Workspace = game:GetService("Workspace")

local Session = require(script.Parent.Session)

local Spectator = {}

local revealDelay = 1.5

local function subject(): Humanoid?
	local character = Session.Player.Character
	local isWatching = Session.IsActive()
		and (Session.Role() == "Watching" or Session.Status() == "Caught" or not character)
	if isWatching then
		character = Session.Bodies("Guard")[1]
	end
	return if character then character:FindFirstChildOfClass("Humanoid") else nil
end

function Spectator.Start()
	task.spawn(function()
		local caughtSince: number? = nil
		while true do
			task.wait(0.1)
			if Session.Status() == "Caught" then
				caughtSince = caughtSince or os.clock()
			else
				caughtSince = nil
			end
			local camera = Workspace.CurrentCamera
			local wanted = subject()
			if
				camera
				and wanted
				and camera.CameraSubject ~= wanted
				and not (caughtSince and os.clock() - caughtSince < revealDelay)
			then
				camera.CameraType = Enum.CameraType.Custom
				camera.CameraSubject = wanted
			end
		end
	end)
end

return Spectator
