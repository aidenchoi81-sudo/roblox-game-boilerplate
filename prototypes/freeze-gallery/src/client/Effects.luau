--!strict

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Kit = require(script.Parent.Kit)
local Session = require(script.Parent.Session)

local Effects = {}

local sounds: { [string]: Sound } = {}
local lightAmbient = Lighting.Ambient
local darkAmbient = Color3.fromRGB(14, 16, 30)
local chunkCount = 10

function Effects.Play(name: string, volume: number, speed: number)
	local sound = sounds[name]
	if sound then
		sound.Volume = volume
		sound.PlaybackSpeed = speed
		sound.TimePosition = 0
		sound:Play()
	end
end

local function burst(position: Vector3, color: Color3)
	for index = 1, chunkCount do
		local chunk = Instance.new("Part")
		chunk.Size = Vector3.one * (0.4 + index % 3 * 0.2)
		chunk.Color = color
		chunk.Material = Enum.Material.SmoothPlastic
		chunk.Anchored = true
		chunk.CanCollide = false
		chunk.CanQuery = false
		chunk.CanTouch = false
		chunk.CastShadow = false
		chunk.Position = position
		chunk.Parent = Workspace
		local angle = index / chunkCount * math.pi * 2
		local offset = Vector3.new(math.cos(angle) * 5, 2 + index % 4, math.sin(angle) * 5)
		local tween = TweenService:Create(
			chunk,
			TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Position = position + offset, Size = Vector3.one * 0.05, Orientation = offset * 60 }
		)
		tween.Completed:Connect(function()
			chunk:Destroy()
		end)
		tween:Play()
	end
end

local function setAmbient(color: Color3, brightness: number, seconds: number)
	TweenService:Create(
		Lighting,
		TweenInfo.new(seconds),
		{ Ambient = color, OutdoorAmbient = color, Brightness = brightness }
	):Play()
end

local function onLights()
	local mode = Session.State:GetAttribute("Lights")
	if mode == "Off" then
		Effects.Play("Lights", 0.7, 0.5)
		setAmbient(darkAmbient, 0, 0.1)
	elseif mode == "Flicker" then
		task.spawn(function()
			for _ = 1, 3 do
				if Session.State:GetAttribute("Lights") ~= "Flicker" then
					return
				end
				Effects.Play("Lights", 0.4, 1.2)
				setAmbient(darkAmbient:Lerp(lightAmbient, 0.4), 0.4, 0.05)
				task.wait(0.12)
				if Session.State:GetAttribute("Lights") == "Flicker" then
					setAmbient(lightAmbient, 1, 0.05)
				end
				task.wait(0.2)
			end
		end)
	else
		setAmbient(lightAmbient, 1, 0.3)
	end
end

function Effects.Start()
	for name, id in Config.Sounds :: { [string]: string } do
		local sound = Instance.new("Sound")
		sound.Name = name
		sound.SoundId = id
		sound.Parent = SoundService
		sounds[name] = sound
	end
	Session.State:GetAttributeChangedSignal("Lights"):Connect(onLights)
	Session.Moment.OnClientEvent:Connect(function(kind: string, position: Vector3?)
		if kind == "Took" then
			Effects.Play("Take", 0.5, 1)
		elseif kind == "Banked" and position then
			Effects.Play("Bank", 0.5, 1.2)
			burst(position + Vector3.new(0, 3, 0), Kit.Gold)
		elseif kind == "Caught" and position then
			Effects.Play("Caught", 0.9, 1)
			burst(position, Kit.Red)
		elseif kind == "Wrong" and position then
			Effects.Play("Wrong", 0.8, 0.6)
			burst(position, Kit.Paper)
		end
	end)
end

return Effects
