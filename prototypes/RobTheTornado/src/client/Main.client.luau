--!strict

local ProximityPromptService = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Blocks = require(Shared:WaitForChild("Blocks"))
local Config = require(Shared:WaitForChild("Config"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local Controls = require(script.Parent:WaitForChild("Controls"))
local GateView = require(script.Parent:WaitForChild("GateView"))
local Harpoon = require(script.Parent:WaitForChild("Harpoon"))
local Hud = require(script.Parent:WaitForChild("Hud"))
local LootView = require(script.Parent:WaitForChild("LootView"))
local Session = require(script.Parent:WaitForChild("Session"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))
local StormView = require(script.Parent:WaitForChild("StormView"))
local TruckDriver = require(script.Parent:WaitForChild("TruckDriver"))

local gold = Color3.fromRGB(255, 212, 84)
local green = Color3.fromRGB(110, 226, 138)
local red = Color3.fromRGB(255, 78, 66)
local white = Color3.fromRGB(250, 250, 246)

StormView.Start()
LootView.Start()
GateView.Start()
Controls.Start()
Harpoon.Start()
Hud.Start()
Sounds.Start()

local pointer = Blocks.Part({
	Size = Vector3.new(3, 1, 4),
	At = CFrame.new(0, -600, 0),
	Color = gold,
	Shape = "Wedge",
	Material = Enum.Material.Neon,
})
pointer.Name = "Pointer"
pointer.Parent = workspace

local function lootName(kind: string): string
	return Config.Kinds[kind].Name
end

local function isMe(userId: number): boolean
	return userId == Session.Player.UserId
end

local function wasAboard(ids: { number }): boolean
	return table.find(ids, Session.Player.UserId) ~= nil
end

local hasNoticed = false

local effects: { [string]: (...any) -> () } = {
	StormStarted = function()
		hasNoticed = false
		Hud.Banner("STORM COMING", white, 1.6)
	end,
	Shot = Harpoon.ShowShot,
	Hooked = function(userId: number)
		Sounds.Play("Hit")
		if isMe(userId) then
			CameraRig.Shake(0.9)
			CameraRig.Kick(-6)
			Hud.Banner("HOOKED!", gold, 0.7)
		end
	end,
	Missed = function(userId: number)
		if isMe(userId) then
			Sounds.Play("Miss")
		end
	end,
	Snapped = function(userId: number)
		Sounds.Play("Snap")
		if isMe(userId) then
			CameraRig.Shake(0.8)
			Hud.Banner("LINE SNAPPED!", red, 1)
		end
	end,
	Landed = function(_userId: number, _lootId: number, kind: string)
		Sounds.Play("Land", 1.25 - Config.Kinds[kind].Weight * 0.08)
		if Session.Seat() then
			CameraRig.Shake(0.7 + Config.Kinds[kind].Weight * 0.2)
			Hud.Banner(`{lootName(kind)} ABOARD!`, green, 1.1)
		end
		if not hasNoticed then
			hasNoticed = true
			task.delay(1.2, function()
				if hasNoticed and Session.Phase() == "Storm" then
					Hud.Banner("THE STORM SAW YOU", red, 1.4)
				end
			end)
		end
	end,
	Banked = function(kinds: { string }, ids: { number })
		if wasAboard(ids) then
			CameraRig.Kick(8)
			Hud.Banner(
				if #kinds > 1 then `{#kinds} HAULED HOME!` else `{lootName(kinds[1])} HAULED HOME!`,
				green,
				2.6
			)
			Sounds.Play("Win")
		end
		for index = 1, #kinds do
			task.delay(0.35 + index * 0.16, function()
				Sounds.Play("Bank", 1 + index * 0.08)
			end)
		end
	end,
	Thrown = function(_kinds: { string }, ids: { number })
		Sounds.Play("Crash")
		if wasAboard(ids) then
			Hud.Banner("IT GOT YOU!", red, 2.4)
		end
	end,
	ThrowFinished = function()
		Sounds.Play("Land", 0.7)
		if Session.Seat() then
			CameraRig.Shake(2)
			Hud.Banner("LOOT LOST", white, 1.6)
		end
	end,
	Faded = function(ids: { number })
		if wasAboard(ids) then
			Hud.Banner("THE STORM BLEW OUT", white, 2)
		end
	end,
}

Session.Remote("Effect").OnClientEvent:Connect(function(name: string, ...: any)
	local effect = effects[name]
	if effect then
		effect(...)
	end
end)

local wasSeated = false

local function stepSeat()
	local humanoid = Session.Humanoid()
	local isSeated = Session.Seat() ~= nil
	if isSeated ~= wasSeated then
		wasSeated = isSeated
		ProximityPromptService.Enabled = not isSeated
		if isSeated then
			Sounds.Play("Click", 0.8)
		else
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		end
	end
	if not humanoid then
		return
	end
	if humanoid:GetStateEnabled(Enum.HumanoidStateType.Jumping) == isSeated then
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, not isSeated)
	end
	if Hud.LeaveRequested then
		Hud.LeaveRequested = false
		if isSeated then
			humanoid.Sit = false
			task.delay(0.15, function()
				local character = Session.Player.Character
				if character and not Session.Seat() then
					character:PivotTo(Session.Root.CFrame * CFrame.new(10, 2, -3))
				end
			end)
		end
	end
end

local lastClick = 0

local function stepReelSound()
	local line = Session.MyLine()
	if line and Controls.IsFiring then
		local tension = LootView.LocalReel.Tension
		if os.clock() - lastClick > 0.13 - tension * 0.07 then
			lastClick = os.clock()
			Sounds.Play("Click", 0.9 + tension * 0.9)
		end
	end
end

local function stepPointer()
	local root = Session.Root
	if not Session.IsDriver() or Session.Phase() ~= "Storm" then
		pointer.CFrame = CFrame.new(0, -600, 0)
		return
	end
	local hasCargo = Session.Number(Session.State, "Cargo") > 0
	local goal = if hasCargo then Vector3.zero else StormView.Position
	local isNear = StormView.Distance < 130 or (hasCargo and Session.YardDistance() < 60)
	if isNear then
		pointer.CFrame = CFrame.new(0, -600, 0)
		return
	end
	local offset = goal - root.Position
	local direction = Vector3.new(offset.X, 0, offset.Z).Unit
	local bob = math.sin(os.clock() * 5) * 0.5
	local at = root.Position + Vector3.new(0, 10 + bob, 0) + direction * 9
	pointer.Color = if hasCargo then green else gold
	pointer.CFrame = CFrame.lookAt(at, at + direction)
end

local testKeys = {
	[Enum.KeyCode.One] = "StormHere",
	[Enum.KeyCode.Two] = "FillTruck",
	[Enum.KeyCode.Three] = "Throw",
	[Enum.KeyCode.Four] = "EndStorm",
}
if RunService:IsStudio() then
	UserInputService.InputBegan:Connect(function(input: InputObject)
		local test = testKeys[input.KeyCode]
		if test then
			Session.Remote("Test"):FireServer(test)
		end
	end)
end

RunService.PreSimulation:Connect(TruckDriver.StepPhysics)
RunService.PreRender:Connect(function(dt: number)
	Controls.Step(dt)
	stepSeat()
	StormView.Step(dt)
	GateView.Step(dt)
	TruckDriver.StepView()
	Harpoon.StepInput()
	LootView.Step(dt, Controls.IsFiring)
	CameraRig.Step(dt)
	Harpoon.StepView()
	stepPointer()
	stepReelSound()
	Hud.Step(dt)
end)
