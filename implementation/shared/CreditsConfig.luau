--!strict
-- CreditsConfig: the in-game credits (next-steps #17). CC BY assets must be credited in the game (content/asset-register.md
-- "Credits"; CLAUDE.md content rules). Only assets that are actually IN GAME belong here: add a line when an asset goes in,
-- remove it when the asset is dropped. Pure data, frozen. The client CreditsPanel shows it from the main menu.

export type Line = { title: string, author: string, licence: string, source: string }
export type Section = { heading: string, lines: { Line } }

local CC_BY_4 = "CC BY 4.0"

local CreditsConfig = {
	GAME = "Stains of Blood",
	-- shown above the sections
	INTRO = "Original game. Third-party models and sounds are used under their licences.",
	LICENCE_URLS = {
		[CC_BY_4] = "creativecommons.org/licenses/by/4.0",
	},
	SECTIONS = {
		{
			heading = "Weapon models (Sketchfab)",
			lines = {
				{
					title = "SMG-M32",
					author = "Frostoise",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/smg-m32-3a5f98f75e804e5888379cbe640cc883",
				},
				{
					title = "AR-181",
					author = "Frostoise",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/ar-181-f32fe06215434fb2a159d29343079a1e",
				},
				{
					title = "Remington 870 (PBR|GR)",
					author = "tris09",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/remington-870-pbrgr-26e37df4c38c4e8a9da8adeb4b66bff6",
				},
				{
					title = 'Low-Poly AS "Val"',
					author = "notcplkerry",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/low-poly-as-val-2b8cda7a787d4c2ca8ea51f9baa4a1ec",
				},
				{
					title = "Low-Poly FN FAL",
					author = "TastyTony",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/low-poly-fn-fal-c737946bdccf4441b558b97ede5d0e3b",
				},
				{
					title = "Machine Pistol MAC-11",
					author = "kutejnikov",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/machine-pistol-mac-11-59b6839f305f44c5a9bc5c2762e7be93",
				},
				{
					title = "Double Barrel Shotgun",
					author = "Pepego",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/double-barrel-shotgun-04741a40f2224cffafc343b0236d5bbe",
				},
				{
					title = "RPG 7 ( Free Model )",
					author = "javadbayat",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/rpg-7-free-model-99c0af8a1803490a86edc48cd3bfc700",
				},
				{
					title = "Katana (*FREE*)",
					author = "Kimblyy",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/katana-free-5d51e5d1ce734d75aa7522dad6351935",
				},
				{
					title = "GameReady: Colt Python Revolver",
					author = "HYQQM",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/gameready-colt-python-revolver-3def6e3980e64dfa832f298004ce1b94",
				},
				{
					title = "Combat Knife",
					author = "San.Dro (OverLord)",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/combat-knife-48e00da7aeb94530a5d0e0c3d58ca274",
				},
				{
					title = "M67 Fragmentation Grenade",
					author = "Vextin",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/m67-fragmentation-grenade-05e2a29118c3408eaa574bcec6997aba",
				},
				{
					title = "Sci Fi Assault rifle laser blaster",
					author = "Artem.Goyko",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/sci-fi-assault-rifle-laser-blaster-f730872e1ee843e9a3934e9e3f6719c0",
				},
			},
		},
	} :: { Section },
}

-- "Title" by Author, licensed CC BY 4.0 (creativecommons.org/...), source
function CreditsConfig.format(line: Line): string
	local url = CreditsConfig.LICENCE_URLS[line.licence]
	local licence = if url then string.format("%s (%s)", line.licence, url) else line.licence
	return string.format('"%s" by %s, licensed %s. %s', line.title, line.author, licence, line.source)
end

local function deepFreeze(t: any)
	if type(t) == "table" and not table.isfrozen(t) then
		for _, v in t do
			deepFreeze(v)
		end
		table.freeze(t)
	end
end
deepFreeze(CreditsConfig)

return CreditsConfig
