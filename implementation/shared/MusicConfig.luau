--!strict
-- MusicConfig (D-131, owner 2026-12-10 "do every missing piece"): the music and the cinematic sounds, in one place.
-- Music: APM Music and DistroKid tracks from Roblox's licensed Creator Store library (free for any Roblox experience);
-- sounds: APM / Pro Sound Effects, same library (content/asset-register.md). Every id was loaded in Studio 2026-12-10.
-- Volumes are [ROBLOX] HYPOTHESIS mix values, multiplied by the player's volume setting. Pure data + rules.

export type Track = { id: string, volume: number }

local MusicConfig = {
	-- key -> track; an empty id is silence
	TRACKS = {
		menu = { id = "rbxassetid://139743346356072", volume = 0.35 }, -- Forgotten Crypt Ambient
		calm = { id = "rbxassetid://139743346356072", volume = 0.35 },
		dread = { id = "rbxassetid://1835336655", volume = 0.3 }, -- Death Toll No Church Bell
		hunt = { id = "rbxassetid://1835248722", volume = 0.4 }, -- Stalking the Prey
		boss = { id = "rbxassetid://1838626086", volume = 0.4 }, -- Hell Ride
		escape = { id = "rbxassetid://1842754581", volume = 0.45 }, -- Enemy Escape
		sad = { id = "rbxassetid://9042833937", volume = 0.4 }, -- When I Am Laid in Earth
		hope = { id = "rbxassetid://9042589035", volume = 0.4 }, -- Summer Dawn
		secret = { id = "rbxassetid://1837247508", volume = 0.5 }, -- Adrenaline Rush (D-138 secret song)
	} :: { [string]: Track },
	SECRET_TIME = 120, -- s the secret song plays
	SECRET_ATTRIBUTE = "SecretSong", -- on ReplicatedStorage: server time it started
	-- one-shot cinematic sounds
	SFX = {
		boom = "rbxassetid://1837830314",
		sting = "rbxassetid://9044902278",
		whisper = "rbxassetid://9114228691",
		riser = "rbxassetid://1837834264",
		roar = "rbxassetid://9116302511",
		slam = "rbxassetid://9120900126",
		bell = "rbxassetid://9113804436",
	} :: { [string]: string },
	FADE = 1.6, -- s to fade between tracks
	-- who decides when several want music (highest wins)
	LAYERS = { "base", "boss", "story", "secret", "cutscene" },
}

local Logic = {}

-- The track that plays: the highest layer that asks for a known key ("" = that layer wants silence), or nil.
function Logic.pick(wants: { [string]: string }): string?
	for i = #MusicConfig.LAYERS, 1, -1 do
		local key = wants[MusicConfig.LAYERS[i]]
		if key ~= nil then
			return if MusicConfig.TRACKS[key] then key else nil
		end
	end
	return nil
end

return { config = MusicConfig, logic = table.freeze(Logic) }
