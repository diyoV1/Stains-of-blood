--!strict
-- MenuSounds: creates the menu Sound objects from MenuConfig.SOUND_IDS (placeholders are empty = silent).
-- Volume follows MenuState.volume. Destroyed with the menu.

local MenuConfig = require(script.Parent:WaitForChild("MenuConfig"))
local MenuState = require(script.Parent:WaitForChild("MenuState"))

local MenuSounds = {}

export type Bank = {
	play: (name: string) -> (),
	refreshVolume: () -> (),
	destroy: () -> (),
}

function MenuSounds.new(parent: Instance): Bank
	local folder = Instance.new("Folder")
	folder.Name = "MenuSounds"
	folder.Parent = parent

	local sounds: { [string]: Sound } = {}
	for name, id in MenuConfig.SOUND_IDS do
		local s = Instance.new("Sound")
		s.Name = name
		s.SoundId = id
		s.Looped = name == "ambience"
		s.Parent = folder
		sounds[name] = s
	end

	local function refreshVolume()
		local master = MenuState.get().volume
		for name, s in sounds do
			s.Volume = (MenuConfig.SOUND_BASE_VOLUME[name] or 1) * master
		end
	end
	refreshVolume()

	local ambience = sounds["ambience"]
	if ambience and ambience.SoundId ~= "" then
		ambience:Play()
	end

	local bank = {} :: Bank
	function bank.play(name: string)
		local s = sounds[name]
		if s and s.SoundId ~= "" then
			s.TimePosition = 0
			s:Play()
		end
	end
	bank.refreshVolume = refreshVolume
	function bank.destroy()
		folder:Destroy()
	end
	return bank
end

return MenuSounds
