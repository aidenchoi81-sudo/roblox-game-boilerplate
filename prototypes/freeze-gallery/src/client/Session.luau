--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local state = ReplicatedStorage:WaitForChild("RoundState")
local gallery = Workspace:WaitForChild("Gallery")

local Session = {
	Player = player,
	State = state,
	Gallery = gallery,
	Statues = gallery:WaitForChild("Statues"),
	Request = ReplicatedStorage:WaitForChild("Request") :: RemoteEvent,
	Moment = ReplicatedStorage:WaitForChild("Moment") :: RemoteEvent,
}

function Session.Phase(): string
	return state:GetAttribute("Phase") :: string? or "Waiting"
end

function Session.Role(): string
	return player:GetAttribute("Role") :: string? or "Watching"
end

function Session.Status(): string
	return player:GetAttribute("Status") :: string? or "Free"
end

function Session.IsActive(): boolean
	local phase = Session.Phase()
	return phase == "Playing" or phase == "HeadStart"
end

function Session.SecondsLeft(): number
	local endsAt = state:GetAttribute("EndsAt") :: number? or 0
	return math.max(endsAt - Workspace:GetServerTimeNow(), 0)
end

function Session.Root(): BasePart?
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root else nil
end

function Session.Bodies(role: string): { Model }
	local found: { Model } = {}
	for _, model in CollectionService:GetTagged("Body") do
		if model:IsA("Model") and model:GetAttribute("Role") == role and model:IsDescendantOf(Workspace) then
			table.insert(found, model)
		end
	end
	return found
end

function Session.GuardRoot(): BasePart?
	local guard = Session.Bodies("Guard")[1]
	local root = if guard then guard:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root else nil
end

return Session
