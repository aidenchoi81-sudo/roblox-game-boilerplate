--!strict

local StarterGui = game:GetService("StarterGui")

local Actions = require(script.Parent.Actions)
local Effects = require(script.Parent.Effects)
local Hud = require(script.Parent.Hud)
local Session = require(script.Parent.Session)
local Spectator = require(script.Parent.Spectator)
local Statues = require(script.Parent.Statues)
local Tension = require(script.Parent.Tension)

local playerGui = Session.Player:WaitForChild("PlayerGui")

StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.EmotesMenu, false)

Effects.Start()
Statues.Start()
Tension.Start(playerGui)
Actions.Start(playerGui)
Hud.Start(playerGui)
Spectator.Start()
