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
			heading = "Satan's Blood and zombies (Sketchfab, modified)",
			lines = {
				{
					title = "ONI",
					author = "juanjose34251",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/074f012279f946a5a8144878d4a0e601",
				},
				{
					title = "Demon Mask",
					author = "silentegor",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/e8f1ddf1cd344a50bdb4a30beaff8333",
				},
				{
					title = "Red Vile Hatred eyeball - blender file",
					author = "ewapodermanska",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/240ed45f64ca43bf9bf0d700d365a013",
				},
				{
					title = "Rib-cage bones low poly prop",
					author = "Eirik_Sundby",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/0390dbf638c94cefa14b2d608b015e48",
				},
			},
		},
		{
			heading = "Attachment models (Sketchfab)",
			lines = {
				{
					title = "Generic Red Dot Scope / Rifle Attachment Lowpoly",
					author = "valterjherson1",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/generic-red-dot-scope-rifle-attachment-lowpoly-8bf2794c30d04fa0aed1e3df92cd8a9e",
				},
				{
					title = "Holo-Sight",
					author = "golovstepa",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/holo-sight-9b4360b9c4464025997fda2be3eda965",
				},
				{
					title = "Low-Poly ACOG scope & RMR reflex sight",
					author = "notcplkerry",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/low-poly-trijicon-acog-scope-rmr-reflex-sight-bdc3487c2b5b40148347e1f68c2f1c86",
				},
				{
					title = "PSO-1 Sniper Scope Lowpoly Gameready",
					author = "valterjherson1",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/pso-1-1-sniper-scope-lowpoly-gameready-423a3bd9e2344f26b3aff82e0ae185d7",
				},
				{
					title = "Silencers Pack 1",
					author = "pedrobelthori",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/silencers-pack-1-e96a019757a6440390edfef888f0867e",
				},
				{
					title = "low-poly Muzzle Device Set",
					author = "DU1701",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/low-poly-muzzle-device-set-07f62ec5ca604446848d1a0238b11f1d",
				},
				{
					title = "Mini Laser Sight Attachment",
					author = "valterjherson1",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/sightmark-lopro-mini-laser-sight-attachment-817813c5c67a4cf8ba5d5f9c313d1eda",
				},
				{
					title = "Tactical Laser Gun Sight",
					author = "trolosqlfod",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/tactical-laser-gun-sight-0cebcf0fbe494b849f8502929b115b69",
				},
				{
					title = "Low-Poly AK grips",
					author = "notcplkerry",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/low-poly-ak-grips-044c2b403fc341738b5af9f3b90fefc9",
				},
				{
					title = "Low-Poly angled foregrip",
					author = "notcplkerry",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/low-poly-magpul-afg-a92a52cbb5854f7c8e33507f579073f7",
				},
				{
					title = "M9 Bayonet knife",
					author = "michaelkarel",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/m9-bayonet-knife-eb61a59f65e449d2a2eabbaef76a4a43",
				},
			},
		},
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
					title = "Fighting Ka-Bar knifes",
					author = "vitvitskyi",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/b3c3a8c7c28349268f6631567cf01d8a",
				},
				{
					title = "M69 Frag Grenade",
					author = "Riley Lewand",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/e94d90f68bdb4fd68d7a0aac6d9c5dd0",
				},
				{
					title = "Pistol 9mm - semi auto",
					author = "Hitansh 3D",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/7d363c3cf2f74a9a9fb0cab9874898eb",
				},
				{
					title = "Low-Poly M249 SAW",
					author = "TastyTony",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/76011c365636451c90a8e3a46c2d8ca5",
				},
				{
					title = "Low-Poly SR-25",
					author = "TastyTony",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/81976c51d61543a288cf135fd7485951",
				},
				{
					title = "Minigun M-134",
					author = "Nik Vega",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/2961cd5d09844921b045761108956470",
				},
				{
					title = "Sci Fi Assault rifle laser blaster",
					author = "Artem.Goyko",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/sci-fi-assault-rifle-laser-blaster-f730872e1ee843e9a3934e9e3f6719c0",
				},
				{
					title = "Electric Rifle",
					author = "Jerd",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/1a940582312e41cdadca0fbe948da754",
				},
				{
					title = "Bio-Raygun",
					author = "3D_Kalakar",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/acf2437fecd4414b926599ec2197f908",
				},
				{
					title = "Makeshift Metal Plasma Launcher",
					author = "ChampComputings",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/3ced1dd99efa478f8cf59539df89bddc",
				},
				{
					title = "Vintage Kerosene Lantern",
					author = "mana5677",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/daf80f9b7af547d0b5a78f3f8e6e7ff1",
				},
				{
					title = "Anatomical Heart 3d Model",
					author = "marminap",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/5f8489ac97bd4145a37e53d3984bc378",
				},
				{
					title = "Cemetery baby with white pupils of terror",
					author = "knowmatt",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/5ab78cf5f5864a32b5c9bf7c370b4e69",
				},
				{
					title = "Voodoo doll",
					author = "AnnaZangieva",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/a0e7fa322fac48f9b333234b8ccf433b",
				},
				{
					title = "Cursed Skull",
					author = "Nickjjscott",
					licence = CC_BY_4,
					source = "sketchfab.com/3d-models/39dab1f41dd54b95a3a7da715e86285e",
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
