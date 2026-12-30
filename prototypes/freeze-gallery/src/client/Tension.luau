--!strict

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Sight = require(Shared.Sight)
local Tells = require(Shared.Tells)
local Effects = require(script.Parent.Effects)
local Kit = require(script.Parent.Kit)
local Session = require(script.Parent.Session)

local Tension = {}

local hearRange = 38
local normalView = 70
local heldBreathView = 58

function Tension.OwnStrain(): number
	local index = Session.Player:GetAttribute("PlinthIndex")
	for _, statue in Session.Statues:GetChildren() do
		local startedAt = statue:GetAttribute("StartedAt") :: number?
		if startedAt and statue:GetAttribute("PlinthIndex") == index then
			return Tells.Strain(
				statue:GetAttribute("StrainAtStart") :: number,
				startedAt,
				statue:GetAttribute("IsCarrying") == true,
				Workspace:GetServerTimeNow()
			)
		end
	end
	return 0
end

local function danger(): (number, boolean)
	local guard, root = Session.GuardRoot(), Session.Root()
	if
		not guard
		or not root
		or Session.Phase() ~= "Playing"
		or Session.Role() ~= "Thief"
		or Session.Status() == "Caught"
	then
		return 0, false
	end
	local isWatched = Sight.CanSee(
		guard.Position,
		guard.CFrame.LookVector,
		root.Position,
		Config.Guard.ViewRange,
		Config.Guard.ViewHalfAngle
	)
	local closeness = math.clamp(1 - Sight.Distance(guard.Position, root.Position) / hearRange, 0, 1)
	return closeness, isWatched
end

function Tension.Start(parent: Instance)
	local screen = Kit.Screen("Tension", 1)
	screen.IgnoreGuiInset = true
	local edges: { Frame } = {}
	for _, edge in
		{
			{ UDim2.new(1, 0, 0.22, 0), Vector2.new(0, 0), 90 },
			{ UDim2.new(1, 0, 0.22, 0), Vector2.new(0, 1), 270 },
			{ UDim2.new(0.16, 0, 1, 0), Vector2.new(0, 0), 0 },
			{ UDim2.new(0.16, 0, 1, 0), Vector2.new(1, 0), 180 },
		} :: { { any } }
	do
		local anchor = edge[2] :: Vector2
		local frame = Kit.Frame(screen, edge[1], UDim2.fromScale(anchor.X, anchor.Y), anchor, Kit.Red)
		frame.BackgroundTransparency = 1
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = edge[3]
		gradient.Transparency = NumberSequence.new(0, 1)
		gradient.Parent = frame
		table.insert(edges, frame)
	end
	screen.Parent = parent

	local function pulse(strength: number)
		for _, frame in edges do
			frame.BackgroundTransparency = 1 - strength
			TweenService:Create(frame, TweenInfo.new(0.45), { BackgroundTransparency = 1 - strength * 0.35 })
				:Play()
		end
	end
	local function clear()
		for _, frame in edges do
			TweenService:Create(frame, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
		end
	end

	Session.Player:GetAttributeChangedSignal("Status"):Connect(function()
		local camera = Workspace.CurrentCamera
		if camera and not GuiService.ReducedMotionEnabled then
			local view = if Session.Status() == "Posed" then heldBreathView else normalView
			TweenService:Create(camera, TweenInfo.new(0.5, Enum.EasingStyle.Quad), { FieldOfView = view })
				:Play()
		end
	end)

	task.spawn(function()
		while true do
			local closeness, isWatched = danger()
			if closeness > 0.08 or isWatched then
				local strength = math.clamp(closeness * 0.6 + (if isWatched then 0.35 else 0), 0, 0.9)
				pulse(strength)
				Effects.Play("Heartbeat", 0.3 + closeness * 0.7, 0.55)
				task.wait(0.16)
				Effects.Play("Heartbeat", 0.2 + closeness * 0.5, 0.48)
				task.wait(0.95 - closeness * 0.6)
			else
				clear()
				task.wait(0.2)
			end
		end
	end)
end

return Tension
