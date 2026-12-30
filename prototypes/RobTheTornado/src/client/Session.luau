--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Session = {}

Session.Player = Players.LocalPlayer
Session.State = ReplicatedStorage:WaitForChild("State")
Session.Loot = Session.State:WaitForChild("Loot")
Session.Remotes = ReplicatedStorage:WaitForChild("Remotes")
Session.Truck = workspace:WaitForChild("Truck") :: Model
Session.Root = Session.Truck:WaitForChild("Root") :: Part

function Session.Now(): number
	return workspace:GetServerTimeNow()
end

function Session.Number(holder: Instance, name: string): number
	local value = holder:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

function Session.Phase(): string
	return Session.State:GetAttribute("Phase") :: string
end

function Session.Remote(name: string): RemoteEvent
	return Session.Remotes:WaitForChild(name) :: RemoteEvent
end

function Session.Humanoid(): Humanoid?
	local character = Session.Player.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

function Session.Seat(): BasePart?
	local humanoid = Session.Humanoid()
	local seat = humanoid and humanoid.SeatPart
	return if seat and seat:IsDescendantOf(Session.Truck) then seat else nil
end

function Session.IsDriver(): boolean
	local seat = Session.Seat()
	return seat ~= nil and seat.Name == "Driver"
end

function Session.MyLine(): Instance?
	for _, record in Session.Loot:GetChildren() do
		if
			record:GetAttribute("State") == "Line"
			and record:GetAttribute("Shooter") == Session.Player.UserId
		then
			return record
		end
	end
	return nil
end

function Session.YardDistance(): number
	local position = Session.Root.Position
	return Vector3.new(position.X, 0, position.Z).Magnitude
end

return Session
