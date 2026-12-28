--!strict

local ContentProvider = game:GetService("ContentProvider")
local SoundService = game:GetService("SoundService")

local Sounds = {}

type Recipe = { Files: { string }, Volume: number, Pitch: number }

local recipes: { [string]: Recipe } = {
	Shoot = { Files = { "Rocket shot.wav", "swordlunge.wav", "swordlunge.mp3" }, Volume = 0.5, Pitch = 1.5 },
	Hit = { Files = { "collide.wav", "collide.mp3", "hit.wav" }, Volume = 0.6, Pitch = 1.5 },
	Miss = { Files = { "swordslash.wav", "swordslash.mp3" }, Volume = 0.3, Pitch = 0.8 },
	Click = { Files = { "clickfast.wav", "clickfast.mp3", "switch.wav" }, Volume = 0.45, Pitch = 1 },
	Snap = { Files = { "snap.wav", "snap.mp3" }, Volume = 0.9, Pitch = 0.7 },
	Land = { Files = { "bass.wav", "bass.mp3" }, Volume = 0.9, Pitch = 1.1 },
	Bank = { Files = { "electronicpingshort.wav", "electronicpingshort.mp3" }, Volume = 0.7, Pitch = 1 },
	Win = { Files = { "victory.wav", "victory.mp3" }, Volume = 0.5, Pitch = 1 },
	Crash = { Files = { "Rocket whoosh 01.wav", "collide.wav", "collide.mp3" }, Volume = 0.8, Pitch = 0.6 },
	Wind = { Files = { "action_falling.ogg", "action_falling.mp3" }, Volume = 0, Pitch = 0.5 },
}

local loaded: { [string]: Sound } = {}

function Sounds.Start()
	for name, recipe in recipes do
		task.spawn(function()
			for _, file in recipe.Files do
				local sound = Instance.new("Sound")
				sound.Name = name
				sound.SoundId = "rbxasset://sounds/" .. file
				sound.Volume = recipe.Volume
				sound.PlaybackSpeed = recipe.Pitch
				sound.Parent = SoundService
				pcall(function()
					ContentProvider:PreloadAsync({ sound })
				end)
				if sound.IsLoaded then
					loaded[name] = sound
					if name == "Wind" then
						sound.Looped = true
						sound:Play()
					end
					return
				end
				sound:Destroy()
			end
		end)
	end
end

function Sounds.Play(name: string, pitch: number?)
	local sound = loaded[name]
	if sound then
		sound.PlaybackSpeed = recipes[name].Pitch * (pitch or 1) * (0.96 + math.random() * 0.08)
		SoundService:PlayLocalSound(sound)
	end
end

function Sounds.Wind(volume: number, pitch: number)
	local sound = loaded.Wind
	if sound then
		sound.Volume = volume
		sound.PlaybackSpeed = pitch
	end
end

return Sounds
