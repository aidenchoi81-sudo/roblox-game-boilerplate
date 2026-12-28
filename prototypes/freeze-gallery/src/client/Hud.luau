--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Kit = require(script.Parent.Kit)
local Session = require(script.Parent.Session)
local Tension = require(script.Parent.Tension)

local Hud = {}

local center = Vector2.new(0.5, 0.5)
local topCenter = Vector2.new(0.5, 0)

local function row(
	parent: Instance,
	count: number,
	color: Color3,
	position: UDim2,
	anchor: Vector2
): { Frame }
	local holder = Kit.Frame(parent, UDim2.fromOffset(count * 34, 28), position, anchor, color)
	holder.BackgroundTransparency = 1
	local pips: { Frame } = {}
	for index = 1, count do
		local pip = Kit.Frame(
			holder,
			UDim2.fromOffset(26, 22),
			UDim2.new(0, (index - 0.5) * 34, 0.5, 0),
			center,
			color
		)
		Kit.Corner(pip, 0.2)
		Kit.Outline(pip, 2.5)
		pips[index] = pip
	end
	return pips
end

local function hintFor(role: string, status: string, isCarrying: boolean): string
	if Session.Phase() == "Waiting" then
		return "Opening the gallery..."
	elseif role == "Guard" then
		if (Session.State:GetAttribute("Accusations") :: number? or 0) <= 0 then
			return "No accusations left. Chase thieves who move!"
		end
		return "One of these statues just moved..."
	elseif status == "Caught" then
		return "Caught! Watch the guard until the next round."
	elseif status == "Posed" then
		return "Hold still. You wobble more the longer you stay."
	elseif role == "Thief" and isCarrying then
		return "Carry it to a green exit!"
	elseif role == "Thief" then
		return "Take a painting. Guard coming? Freeze on a plinth!"
	end
	return "You'll be in the next round."
end

local function minutes(seconds: number): string
	local whole = math.max(math.ceil(seconds), 0)
	return string.format("%d:%02d", whole // 60, whole % 60)
end

function Hud.Start(parent: Instance)
	local screen = Kit.Screen("Hud", 5)
	local root = Kit.Frame(screen, UDim2.fromScale(1, 1), UDim2.fromScale(0.5, 0.5), center, Kit.Ink)
	root.BackgroundTransparency = 1
	local scale = Instance.new("UIScale")
	scale.Parent = root

	local timer = Kit.Label(root, UDim2.fromOffset(120, 40), UDim2.new(0.5, 0, 0, 4), topCenter, 34)
	local paintings =
		row(root, Config.Round.PaintingsToWin, Kit.Faded, UDim2.new(0.5, -75, 0, 10), Vector2.new(1, 0))
	local accusations =
		row(root, Config.Guard.Accusations, Kit.Red, UDim2.new(0.5, 75, 0, 10), Vector2.new(0, 0))
	local hint = Kit.Label(root, UDim2.fromOffset(620, 30), UDim2.new(0.5, 0, 0, 48), topCenter, 22)
	local banner = Kit.Label(root, UDim2.fromOffset(900, 80), UDim2.fromScale(0.5, 0.3), center, 60)

	local strain = Kit.Frame(root, UDim2.fromOffset(280, 18), UDim2.new(0.5, 0, 0, 84), topCenter, Kit.Ink)
	Kit.Corner(strain, 0.5)
	Kit.Outline(strain, 2.5)
	local strainFill =
		Kit.Frame(strain, UDim2.fromScale(0, 1), UDim2.fromScale(0, 0), Vector2.zero, Kit.Green)
	Kit.Corner(strainFill, 0.5)

	local blindfold = Kit.Frame(screen, UDim2.new(1, 0, 1, 300), UDim2.fromScale(0.5, 0.5), center, Kit.Ink)
	blindfold.ZIndex = 5
	local blindText = Kit.Label(blindfold, UDim2.new(0.9, 0, 0, 100), UDim2.fromScale(0.5, 0.5), center, 34)

	local results = Kit.Frame(root, UDim2.fromOffset(460, 300), UDim2.fromScale(0.5, 0.52), center, Kit.Ink)
	results.BackgroundTransparency = 0.1
	results.Visible = false
	Kit.Corner(results, 0.06)
	local outcome = Kit.Label(results, UDim2.new(1, -30, 0, 50), UDim2.new(0.5, 0, 0, 14), topCenter, 40)
	local reason = Kit.Label(results, UDim2.new(1, -30, 0, 28), UDim2.new(0.5, 0, 0, 66), topCenter, 22)
	local stats = Kit.Label(results, UDim2.new(1, -30, 0, 60), UDim2.new(0.5, 0, 0, 104), topCenter, 20)
	local again = Kit.Button(
		results,
		UDim2.fromOffset(300, 74),
		UDim2.new(0.5, 0, 1, -22),
		Vector2.new(0.5, 1),
		Kit.Green
	)
	local againText = Kit.Label(again, UDim2.fromScale(1, 1), UDim2.fromScale(0.5, 0.5), center, 30)
	screen.Parent = parent

	local function goAgain()
		if results.Visible and not Session.Player:GetAttribute("IsReady") then
			Session.Request:FireServer("GoAgain")
			Kit.Punch(again, 0.9)
		end
	end
	again.Activated:Connect(goAgain)
	UserInputService.InputBegan:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.ButtonX then
			goAgain()
		end
	end)

	local bannerId = 0
	local function showBanner(text: string, color: Color3, seconds: number)
		bannerId += 1
		local id = bannerId
		banner.Text = text
		banner.TextColor3 = color
		Kit.Punch(banner, 0.5)
		task.delay(seconds, function()
			if bannerId == id then
				banner.Text = ""
			end
		end)
	end

	Session.State:GetAttributeChangedSignal("Phase"):Connect(function()
		local phase, role = Session.Phase(), Session.Role()
		if phase == "HeadStart" and role == "Thief" then
			showBanner("YOU ARE A THIEF", Kit.Green, 2.5)
		elseif phase == "Playing" then
			showBanner(
				if role == "Guard" then "CATCH THEM!" else "THE GUARD IS HERE",
				if role == "Guard" then Kit.Blue else Kit.Red,
				1.6
			)
		elseif phase == "Results" then
			banner.Text = ""
			Kit.Punch(results, 0.6)
		end
	end)
	Session.Moment.OnClientEvent:Connect(function(kind: string, _position: Vector3?, name: string?)
		if kind == "Banked" then
			showBanner(`{name} STOLE ONE!`, Kit.Gold, 1.4)
			local stolen = math.clamp(Session.State:GetAttribute("Stolen") :: number? or 1, 1, #paintings)
			Kit.Punch(paintings[stolen], 2)
		elseif kind == "Caught" then
			showBanner(`{name} WAS CAUGHT!`, Kit.Red, 1.6)
		elseif kind == "Wrong" then
			showBanner("JUST A STATUE!", Kit.Paper, 1.4)
		end
	end)

	local function update()
		local camera = Workspace.CurrentCamera
		if camera then
			local size = camera.ViewportSize
			scale.Scale = math.clamp(math.min(size.X / 1000, size.Y / 620), 0.7, 1.4)
			root.Size = UDim2.fromScale(1 / scale.Scale, 1 / scale.Scale)
		end
		local role, status = Session.Role(), Session.Status()
		local phase = Session.Phase()
		local isPosed = status == "Posed" and Session.IsActive()
		timer.Text = if phase == "Playing" then minutes(Session.SecondsLeft()) else ""
		hint.Text = if phase == "Results"
			then ""
			else hintFor(role, status, Session.Player:GetAttribute("Carrying") ~= nil)
		local stolen = Session.State:GetAttribute("Stolen") :: number? or 0
		for index, pip in paintings do
			pip.BackgroundColor3 = if index <= stolen then Kit.Gold else Kit.Faded
		end
		local left = Session.State:GetAttribute("Accusations") :: number? or 0
		for index, pip in accusations do
			pip.BackgroundColor3 = if index <= left then Kit.Red else Kit.Faded
		end
		strain.Visible = isPosed
		if isPosed then
			local amount = Tension.OwnStrain()
			strainFill.Size = UDim2.fromScale(math.max(amount, 0.07), 1)
			strainFill.BackgroundColor3 = Kit.Green:Lerp(Kit.Red, amount)
		end
		blindfold.Visible = role == "Guard" and phase == "HeadStart"
		if blindfold.Visible then
			blindText.Text =
				`YOU ARE THE GUARD\nThieves are sneaking in... {math.ceil(Session.SecondsLeft())}`
		end
		results.Visible = phase == "Results"
		if results.Visible then
			local winner = Session.State:GetAttribute("Winner")
			outcome.Text = if winner == role
				then "YOU WIN!"
				elseif winner == "Thief" then "THIEVES WIN"
				else "THE GUARD WINS"
			outcome.TextColor3 = if winner == "Thief" then Kit.Green else Kit.Blue
			reason.Text = Session.State:GetAttribute("Reason") :: string? or ""
			local own = Session.Player
			stats.Text = `Rounds played {own:GetAttribute("RoundsPlayed") or 0}`
				.. `   Time {minutes(own:GetAttribute("SecondsPlayed") :: number? or 0)}`
				.. `\nWent again {own:GetAttribute("GoAgainCount") or 0} of {own:GetAttribute("GoAgainOffers") or 0}`
			local isReady = own:GetAttribute("IsReady") == true
			again.BackgroundColor3 = if isReady then Kit.Faded else Kit.Green
			againText.Text = if isReady
				then "Get ready..."
				else `GO AGAIN  {math.ceil(Session.SecondsLeft())}`
		end
	end
	task.spawn(function()
		while true do
			update()
			task.wait(0.1)
		end
	end)
end

return Hud
