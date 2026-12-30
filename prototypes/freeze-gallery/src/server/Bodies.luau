--!strict

local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Types = require(script.Parent.Types)

type Body = Types.Body

local Bodies = {}

local collisionGroup = "Bodies"
local walkAnimation = "rbxassetid://507777826"
local idleAnimation = "rbxassetid://507766388"
local loadTimeout = 10

function Bodies.Setup()
	PhysicsService:RegisterCollisionGroup(collisionGroup)
	PhysicsService:CollisionGroupSetCollidable(collisionGroup, collisionGroup, false)
end

local function wrap(model: Model, isBot: boolean): Body?
	local root = model:WaitForChild("HumanoidRootPart", loadTimeout)
	local humanoid = model:WaitForChild("Humanoid", loadTimeout)
	if not root or not root:IsA("BasePart") or not humanoid or not humanoid:IsA("Humanoid") then
		return nil
	end
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	local function assign(instance: Instance)
		if instance:IsA("BasePart") then
			instance.CollisionGroup = collisionGroup
		end
	end
	for _, descendant in model:GetDescendants() do
		assign(descendant)
	end
	model.DescendantAdded:Connect(assign)
	CollectionService:AddTag(model, "Body")
	return {
		Model = model,
		Root = root,
		Humanoid = humanoid,
		IsBot = isBot,
		IsHidden = false,
		Hidden = {},
		Props = {},
	}
end

local function weldedPart(
	body: Body,
	name: string,
	size: Vector3,
	frame: CFrame,
	color: Color3,
	to: BasePart
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CFrame = to.CFrame * frame
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = to
	weld.Part1 = part
	weld.Parent = part
	part.Parent = body.Model
	return part
end

local function blockRig(): Model
	local model = Instance.new("Model")
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 1)
	root.Transparency = 1
	root.Parent = model
	model.PrimaryPart = root
	local shapes: { { Name: string, Size: Vector3, Offset: Vector3 } } = {
		{ Name = "UpperTorso", Size = Vector3.new(2, 2, 1), Offset = Vector3.zero },
		{ Name = "Head", Size = Vector3.new(1.2, 1.2, 1.2), Offset = Vector3.new(0, 1.6, 0) },
		{ Name = "LeftLeg", Size = Vector3.new(0.9, 2, 0.9), Offset = Vector3.new(-0.5, -2, 0) },
		{ Name = "RightLeg", Size = Vector3.new(0.9, 2, 0.9), Offset = Vector3.new(0.5, -2, 0) },
	}
	for _, shape in shapes do
		local part = Instance.new("Part")
		part.Name = shape.Name
		part.Size = shape.Size
		part.CFrame = root.CFrame * CFrame.new(shape.Offset)
		part.CanCollide = false
		part.Color = Color3.fromRGB(150, 152, 160)
		part.Parent = model
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = part
		weld.Parent = part
	end
	local humanoid = Instance.new("Humanoid")
	humanoid.HipHeight = 2
	humanoid.RequiresNeck = false
	humanoid.Parent = model
	return model
end

local function animate(body: Body)
	local animator = Instance.new("Animator")
	local existing = body.Humanoid:FindFirstChildOfClass("Animator")
	if existing then
		animator = existing
	else
		animator.Parent = body.Humanoid
	end
	local function track(id: string, priority: Enum.AnimationPriority): AnimationTrack
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		local loaded = animator:LoadAnimation(animation)
		loaded.Looped = true
		loaded.Priority = priority
		return loaded
	end
	local idle = track(idleAnimation, Enum.AnimationPriority.Idle)
	local walk = track(walkAnimation, Enum.AnimationPriority.Movement)
	idle:Play()
	body.Humanoid.Running:Connect(function(speed: number)
		if speed > 0.75 then
			if not walk.IsPlaying then
				walk:Play(0.15)
			end
			walk:AdjustSpeed(speed / 12)
		else
			walk:Stop(0.15)
		end
	end)
end

function Bodies.ForBot(name: string): Body
	local description = Instance.new("HumanoidDescription")
	local skin = Color3.fromRGB(158, 160, 168)
	local clothes = Color3.fromRGB(70, 72, 82)
	description.HeadColor = skin
	description.LeftArmColor = skin
	description.RightArmColor = skin
	description.TorsoColor = clothes
	description.LeftLegColor = clothes
	description.RightLegColor = clothes
	local succeeded, result = pcall(function(): Model
		return Players:CreateHumanoidModelFromDescriptionAsync(description, Enum.HumanoidRigType.R15)
	end)
	local model: Model
	if succeeded then
		model = result
	else
		warn(`[Freeze] Using a block bot because the R15 rig failed to load: {result}`)
		model = blockRig()
	end
	local animateScript = model:FindFirstChild("Animate")
	if animateScript then
		animateScript:Destroy()
	end
	model.Name = name
	model.Parent = Workspace
	local body = wrap(model, true)
	assert(body, "Bot rig has no HumanoidRootPart or Humanoid")
	if succeeded then
		animate(body)
	end
	Bodies.Freeze(body, true)
	return body
end

function Bodies.ForPlayer(player: Player): Body?
	local succeeded, message = pcall(function()
		player:LoadCharacterAsync()
	end)
	if not succeeded then
		warn(`[Freeze] Could not load {player.Name}'s character: {message}`)
	end
	local character = player.Character
	if not character or not player.Parent then
		return nil
	end
	return wrap(character, false)
end

function Bodies.IsAlive(body: Body): boolean
	return body.Model.Parent ~= nil and body.Root.Parent ~= nil and body.Humanoid.Health > 0
end

function Bodies.Destroy(body: Body)
	body.Model:Destroy()
end

function Bodies.Position(body: Body): Vector3
	local position = body.Root.Position
	return Vector3.new(position.X, 0, position.Z)
end

function Bodies.Facing(body: Body): Vector3
	return body.Root.CFrame.LookVector
end

function Bodies.Place(body: Body, ground: Vector3, facing: Vector3)
	local height = body.Humanoid.HipHeight + body.Root.Size.Y / 2 + 0.1
	local flat = Vector3.new(facing.X, 0, facing.Z)
	local look = if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, -1)
	body.Model:PivotTo(CFrame.lookAlong(ground + Vector3.new(0, height, 0), look))
	body.Root.AssemblyLinearVelocity = Vector3.zero
end

function Bodies.Freeze(body: Body, isFrozen: boolean)
	body.Root.Anchored = isFrozen
	if body.IsBot and not isFrozen then
		body.Root:SetNetworkOwner(nil)
	end
end

function Bodies.SetHidden(body: Body, isHidden: boolean)
	if body.IsHidden == isHidden then
		return
	end
	body.IsHidden = isHidden
	if isHidden then
		for _, descendant in body.Model:GetDescendants() do
			if descendant:IsA("BasePart") or descendant:IsA("Decal") then
				local visual = descendant :: any
				body.Hidden[descendant :: Instance] = visual.Transparency
				visual.Transparency = 1
			end
		end
	else
		for instance, transparency in body.Hidden do
			(instance :: any).Transparency = transparency
		end
		table.clear(body.Hidden)
	end
end

function Bodies.Walk(body: Body, target: Vector3)
	body.Humanoid:MoveTo(Vector3.new(target.X, body.Root.Position.Y, target.Z))
end

function Bodies.Stop(body: Body)
	body.Humanoid:MoveTo(body.Root.Position)
end

function Bodies.SetCanvas(body: Body, color: Color3?)
	if body.Canvas then
		body.Hidden[body.Canvas] = nil
		body.Canvas:Destroy()
		body.Canvas = nil
	end
	if color then
		body.Canvas = weldedPart(
			body,
			"StolenPainting",
			Vector3.new(4, 3, 0.3),
			CFrame.new(0, 0.4, 0.9),
			color,
			body.Root
		)
	end
end

function Bodies.Dress(body: Body, role: Types.Role)
	for _, prop in body.Props do
		prop:Destroy()
	end
	table.clear(body.Props)
	body.Light = nil
	if role ~= "Guard" then
		return
	end
	local head = body.Model:FindFirstChild("Head")
	local anchor = if head and head:IsA("BasePart") then head else body.Root
	local navy = Color3.fromRGB(35, 60, 140)
	local capHeight = if anchor == body.Root then 2.3 else anchor.Size.Y / 2 + 0.15
	local cap = weldedPart(body, "Cap", Vector3.new(1.5, 0.5, 1.5), CFrame.new(0, capHeight, 0), navy, anchor)
	local brim = weldedPart(
		body,
		"Brim",
		Vector3.new(1.5, 0.15, 0.7),
		CFrame.new(0, capHeight - 0.2, -1),
		navy,
		anchor
	)
	local torch = weldedPart(
		body,
		"Torch",
		Vector3.new(0.4, 0.4, 1),
		CFrame.new(0.9, 0.4, -1),
		Color3.fromRGB(40, 40, 45),
		body.Root
	)
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Front
	light.Range = Config.Guard.ViewRange
	light.Angle = Config.Guard.LightAngle
	light.Brightness = Config.Guard.LightBrightness
	light.Color = Color3.fromRGB(255, 240, 205)
	light.Shadows = false
	light.Parent = torch
	body.Light = light
	body.Props = { cap, brim, torch } :: { Instance }
end

return Bodies
