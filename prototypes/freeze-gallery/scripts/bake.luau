local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Mock = require("../tests/MockRoblox")

local placePath = "build/FreezeGallery.rbxl"
local statuePlinths = { 1, 4, 5, 8, 11 }
local copied = { "Name", "Size", "CFrame", "Color", "Material", "Transparency", "Anchored", "Shape" }

Mock.Mount("src")
local gallery = Mock.Require(Mock.Server.GalleryBuilder).Build()
local Figure = Mock.Require(Mock.Shared.Figure)
local Layout = Mock.Require(Mock.Shared.Layout)
for index, plinth in statuePlinths do
	local statue = Figure.Build((index - 1) % #Figure.Poses + 1, roblox.Color3.fromRGB(214, 214, 220))
	statue:PivotTo(Layout.PlinthFrame(plinth))
	statue.Parent = gallery.Statues
end

local place = roblox.deserializePlace(fs.readFile(placePath))
local workspace = place:GetService("Workspace")
local preview = roblox.Instance.new("Model")
preview.Name = "GalleryPreview"
preview.Parent = workspace
for _, source in gallery.Folder:GetDescendants() do
	if source:IsA("BasePart") and source.Name ~= "Base" then
		local part = roblox.Instance.new("Part")
		for _, property in copied do
			local value = source[property]
			if property ~= "Shape" or value ~= "Block" then
				part[property] = value
			end
		end
		part.Parent = preview
	end
end

local camera = roblox.Instance.new("Camera")
camera.Name = "Camera"
camera.CFrame = Mock.CFrame.lookAt(roblox.Vector3.new(0, 75, 72), roblox.Vector3.new(0, 0, 4))
camera.Focus = roblox.CFrame.new(0, 0, 4)
camera.FieldOfView = 70
camera.Parent = workspace
workspace.CurrentCamera = camera

fs.writeFile(placePath, roblox.serializePlace(place))
print(`Baked {#preview:GetChildren()} preview parts`)
