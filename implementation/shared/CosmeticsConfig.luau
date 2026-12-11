--!strict
-- CosmeticsConfig (D-118, owner 2026-12-07): the LOCKER items — kill auras, katana blade skins, titles, kill FX and
-- emblems — and the rules to own and wear them. Our own design and names ([HYPOTHESIS] design, [ROBLOX] tech); the
-- looks are inspired by anime "energy / pressure" moods but copy no named weapon or character (IP rule, S99).
-- Cosmetics NEVER change stats. Item ids are saved: never rename or reuse one, only add.
-- How an item is owned (one of):
--   free                      everyone has it
--   need = {fact, atLeast}    earned from saved numbers (facts below; same idea as BannerConfig)
--   sigils = n                bought with Blood Sigils (earned in play, never sold for Robux); COMMON..EPIC only
--   robux = n, pass = key     MYTHIC only: a Roblox pass (PASS_IDS[key]; 0 = not created yet). Ownership is checked
--                             live and never saved (research/roblox/cosmetics-monetization.md, S97)
-- LEGENDARY and INFERNAL (D-120, top codex sets) items are earn-only (owner rule 2026-12-07). Pure data + rules (Lune: Cosmetics.spec).

export type Rarity = "COMMON" | "RARE" | "EPIC" | "LEGENDARY" | "MYTHIC" | "INFERNAL"
export type Kind = "aura" | "blade" | "title" | "killfx" | "emblem"
export type Need = { fact: string, atLeast: number }
export type Item = {
	id: string,
	kind: Kind,
	name: string,
	rarity: Rarity,
	blurb: string,
	theme: string?, -- blade + aura with the same theme = trail takes the aura colour (looks only)
	colors: { { number } }?, -- main / second / glow (RGB) for auras, trails, kill FX
	free: boolean?,
	need: Need?,
	hint: string?,
	sigils: number?,
	robux: number?,
	pass: string?,
	glyph: string?, -- emblems: one character Gotham draws
	set: string?, -- D-120 Infernal Codex page id
	fx: { string }?, -- D-120 aura extras: wings, horns, crown, chains, cracks, eyes, flies, halo, orbit
	style: string?, -- D-120 kill FX style: ash, mist, void, embers, pillar, smite, skull, chains, flies, soulrip
}

local ITEMS: { Item } = {
	-- AURAS ------------------------------------------------------------------------------------------------------
	{
		id = "aura_ember",
		kind = "aura",
		name = "Ember Haze",
		rarity = "COMMON",
		blurb = "Soft orange sparks drift up from your feet.",
		theme = "fire",
		colors = { { 255, 140, 40 }, { 120, 30, 10 }, { 255, 170, 80 } },
		free = true,
	},
	{
		id = "aura_voidcoil",
		kind = "aura",
		name = "Void Coil",
		rarity = "RARE",
		blurb = "A black smoke spiral with a violet core.",
		theme = "void",
		colors = { { 20, 8, 30 }, { 140, 60, 255 }, { 170, 90, 255 } },
		need = { fact = "Rank", atLeast = 15 },
		hint = "Reach rank 15",
	},
	{
		id = "aura_crimson",
		fx = { "cracks" },
		kind = "aura",
		name = "Crimson Tide",
		rarity = "EPIC",
		blurb = "Black-red flames and a red ring on the ground.",
		theme = "blood",
		colors = { { 25, 4, 6 }, { 200, 20, 20 }, { 255, 40, 30 } },
		need = { fact = "Kills", atLeast = 1000 },
		hint = "1 000 kills",
	},
	{
		id = "aura_storm",
		fx = { "eyes" },
		kind = "aura",
		name = "Storm Mantle",
		rarity = "EPIC",
		blurb = "White-blue arcs crackle around you.",
		theme = "storm",
		colors = { { 200, 230, 255 }, { 60, 120, 255 }, { 150, 200, 255 } },
		need = { fact = "Story1", atLeast = 1 },
		hint = "Finish Story chapter 1",
	},
	{
		id = "aura_dusk",
		kind = "aura",
		name = "Dusk Veil",
		rarity = "RARE",
		blurb = "Grey ash falls slowly around you.",
		theme = "ash",
		colors = { { 90, 85, 85 }, { 30, 28, 28 }, { 180, 170, 160 } },
		sigils = 600,
	},
	{
		id = "aura_abyss",
		fx = { "halo", "eyes" },
		kind = "aura",
		name = "Abyss Halo",
		rarity = "LEGENDARY",
		blurb = "Black flames with a violet core and floating ash. Earned, never bought.",
		theme = "void",
		colors = { { 10, 4, 16 }, { 120, 40, 230 }, { 200, 120, 255 } },
		need = { fact = "Kills", atLeast = 2000 },
		hint = "2 000 kills",
	},
	{
		id = "aura_bloodmoon",
		fx = { "cracks", "eyes", "horns" },
		kind = "aura",
		name = "Bloodmoon Pressure",
		rarity = "MYTHIC",
		blurb = "A dark red pressure wave rolls off you; ash falls like rain.",
		theme = "blood",
		colors = { { 40, 0, 4 }, { 230, 20, 30 }, { 255, 60, 60 } },
		robux = 800,
		pass = "aura_bloodmoon",
	},
	{
		id = "aura_sovereign",
		fx = { "crown", "wings", "chains" },
		kind = "aura",
		name = "Hollow Sovereign",
		rarity = "MYTHIC",
		blurb = "A black-white aura with a gold rim. The air bends around you.",
		theme = "sovereign",
		colors = { { 10, 10, 10 }, { 240, 240, 240 }, { 255, 210, 90 } },
		robux = 1000,
		pass = "aura_sovereign",
	},
	-- BLADES (katana skins: model + trail + hit spark + kill burst + idle + sound) -----------------------------------
	{
		id = "blade_gravesteel",
		kind = "blade",
		name = "Grave Steel",
		rarity = "COMMON",
		blurb = "Plain dark steel. A grey trail.",
		theme = "steel",
		colors = { { 120, 120, 125 }, { 60, 60, 65 }, { 200, 200, 210 } },
		free = true,
	},
	{
		id = "blade_ashenfang",
		kind = "blade",
		name = "Ashen Fang",
		rarity = "RARE",
		blurb = "A burned bone-white blade. Ash trail, ember sparks.",
		theme = "ash",
		colors = { { 230, 220, 200 }, { 90, 80, 75 }, { 255, 150, 60 } },
		need = { fact = "KatanaKills", atLeast = 300 },
		hint = "300 kills with the Nightcleaver",
	},
	{
		id = "blade_devilstithe",
		kind = "blade",
		name = "Devil's Tithe",
		rarity = "EPIC",
		blurb = "A red-hot jagged blade. Fire trail, ember blast on every kill.",
		theme = "fire",
		colors = { { 255, 70, 20 }, { 60, 5, 5 }, { 255, 180, 60 } },
		need = { fact = "KatanaDevil", atLeast = 1 },
		hint = "Devil camo on the Nightcleaver",
	},
	{
		id = "blade_triad",
		kind = "blade",
		name = "Triad Oath",
		rarity = "LEGENDARY",
		blurb = "Three blades: two more float behind your back. Purple cuts hang in the air.",
		theme = "void",
		colors = { { 20, 10, 30 }, { 150, 70, 255 }, { 220, 160, 255 } },
		need = { fact = "KatanaKills", atLeast = 1500 },
		hint = "1 500 kills with the Nightcleaver",
	},
	{
		id = "blade_soulreaver",
		kind = "blade",
		name = "Soul Reaver",
		rarity = "MYTHIC",
		blurb = "A white spirit blade. Glowing blue cuts hang in the air; kills burst into wisps.",
		theme = "spirit",
		colors = { { 235, 245, 255 }, { 60, 140, 255 }, { 120, 200, 255 } },
		robux = 400,
		pass = "blade_soulreaver",
	},
	{
		id = "blade_grimcleaver",
		kind = "blade",
		name = "Grim Cleaver",
		rarity = "MYTHIC",
		blurb = "A huge black cleaver-blade with a red edge. Red pressure crackles off it.",
		theme = "blood",
		colors = { { 15, 10, 10 }, { 220, 20, 25 }, { 255, 60, 50 } },
		robux = 600,
		pass = "blade_grimcleaver",
	},
	-- TITLES -----------------------------------------------------------------------------------------------------
	{
		id = "title_survivor",
		kind = "title",
		name = "Survivor",
		rarity = "COMMON",
		blurb = "Everyone starts here.",
		free = true,
	},
	{
		id = "title_gravewalker",
		kind = "title",
		name = "Gravewalker",
		rarity = "RARE",
		blurb = "Walked out of round 20.",
		need = { fact = "HighestRound", atLeast = 20 },
		hint = "Reach round 20",
	},
	{
		id = "title_corewalker",
		kind = "title",
		name = "Core Walker",
		rarity = "EPIC",
		blurb = "Went down into Zone-7 and came back up.",
		need = { fact = "Story2", atLeast = 1 },
		hint = "Finish Story chapter 2",
	},
	{
		id = "title_heartbreaker",
		kind = "title",
		name = "Heartbreaker",
		rarity = "LEGENDARY",
		blurb = "Burned the Heart in the Ashfall furnace.",
		need = { fact = "Story3", atLeast = 1 },
		hint = "Finish story chapter 3",
	},
	{
		id = "title_bellringer",
		kind = "title",
		name = "Bell-Ringer",
		rarity = "EPIC",
		blurb = "Heard the Hollow Bell to the end.",
		need = { fact = "Story1", atLeast = 1 },
		hint = "Finish Story chapter 1",
	},
	{
		id = "title_sealbreaker",
		kind = "title",
		name = "Seal-Breaker",
		rarity = "LEGENDARY",
		blurb = "Broke every Soul Seal.",
		need = { fact = "SoulSeals", atLeast = 1 },
		hint = "Finish the Soul Seals mission",
	},
	{
		id = "title_headsman",
		kind = "title",
		name = "Headsman",
		rarity = "EPIC",
		blurb = "1 000 heads, no more, no less.",
		need = { fact = "Headshots", atLeast = 1000 },
		hint = "1 000 headshots",
	},
	{
		id = "title_medic",
		kind = "title",
		name = "Field Medic",
		rarity = "RARE",
		blurb = "Picked up 50 friends.",
		need = { fact = "Revives", atLeast = 50 },
		hint = "50 revives",
	},
	{
		id = "title_nightowl",
		kind = "title",
		name = "Night Owl",
		rarity = "RARE",
		blurb = "Bought with sigils.",
		sigils = 300,
	},
	-- KILL FX (what a zombie does when you kill it) --------------------------------------------------------------
	{
		id = "kfx_none",
		kind = "killfx",
		name = "Plain",
		rarity = "COMMON",
		blurb = "They just drop.",
		free = true,
	},
	{
		id = "kfx_ash",
		style = "ash",
		kind = "killfx",
		name = "Ash Crumble",
		rarity = "RARE",
		blurb = "The body crumbles into grey ash.",
		colors = { { 120, 115, 110 }, { 40, 38, 36 }, { 200, 190, 180 } },
		sigils = 400,
	},
	{
		id = "kfx_bloodmist",
		style = "mist",
		kind = "killfx",
		name = "Blood Mist",
		rarity = "RARE",
		blurb = "A red mist bursts out.",
		colors = { { 170, 10, 10 }, { 60, 0, 0 }, { 255, 40, 40 } },
		need = { fact = "Kills", atLeast = 250 },
		hint = "250 kills",
	},
	{
		id = "kfx_voiddissolve",
		style = "void",
		kind = "killfx",
		name = "Void Dissolve",
		rarity = "EPIC",
		blurb = "They fade into purple sparks.",
		colors = { { 120, 40, 230 }, { 20, 6, 40 }, { 200, 130, 255 } },
		sigils = 1200,
	},
	{
		id = "kfx_embers",
		style = "embers",
		kind = "killfx",
		name = "Ember Burst",
		rarity = "EPIC",
		blurb = "They burst into embers.",
		colors = { { 255, 120, 30 }, { 90, 20, 5 }, { 255, 200, 90 } },
		need = { fact = "DevilGuns", atLeast = 1 },
		hint = "Devil camo on any gun",
	},
	-- EMBLEMS (next to your name) ---------------------------------------------------------------------------------
	{
		id = "emb_skull",
		kind = "emblem",
		name = "Skull",
		rarity = "COMMON",
		blurb = "A plain skull.",
		glyph = "☠",
		free = true,
	},
	{
		id = "emb_star",
		kind = "emblem",
		name = "Star",
		rarity = "RARE",
		blurb = "For the regulars.",
		glyph = "★",
		need = { fact = "Games", atLeast = 25 },
		hint = "Play 25 games",
	},
	{
		id = "emb_cross",
		kind = "emblem",
		name = "Grave Cross",
		rarity = "RARE",
		blurb = "Bought with sigils.",
		glyph = "✝",
		sigils = 250,
	},
	{
		id = "emb_crown",
		kind = "emblem",
		name = "Crown",
		rarity = "LEGENDARY",
		blurb = "Top rank.",
		glyph = "♛",
		need = { fact = "Rank", atLeast = 60 },
		hint = "Reach rank 60",
	},
	-- INFERNAL CODEX (D-120): demon sets named from the public-domain Dictionnaire Infernal (names only) -----------
	-- Ukobach, Stoker of the Furnaces
	{
		id = "aura_ukobach",
		kind = "aura",
		name = "Furnace Breath",
		rarity = "RARE",
		blurb = "Coal-red heat rolls off you; the floor cracks and glows.",
		set = "ukobach",
		theme = "fire",
		colors = { { 255, 120, 20 }, { 70, 15, 5 }, { 255, 190, 80 } },
		fx = { "cracks" },
		need = { fact = "Kills", atLeast = 300 },
		hint = "300 kills",
	},
	{
		id = "kfx_ukobach",
		kind = "killfx",
		name = "Stoker's Pyre",
		rarity = "RARE",
		blurb = "A column of fire swallows what you kill.",
		set = "ukobach",
		theme = "fire",
		colors = { { 255, 120, 20 }, { 70, 15, 5 }, { 255, 190, 80 } },
		style = "pillar",
		need = { fact = "Games", atLeast = 10 },
		hint = "10 games played",
	},
	{
		id = "title_ukobach",
		kind = "title",
		name = "Furnace Stoker",
		rarity = "RARE",
		blurb = "Fed the first fires.",
		set = "ukobach",
		need = { fact = "HighestRound", atLeast = 10 },
		hint = "Survive to round 10",
	},
	{
		id = "emb_ukobach",
		kind = "emblem",
		name = "Coal Mark",
		rarity = "RARE",
		blurb = "The stoker's brand.",
		set = "ukobach",
		glyph = "♨",
		need = { fact = "Revives", atLeast = 10 },
		hint = "10 revives",
	},
	-- Furfur, The Storm Hart
	{
		id = "aura_furfur",
		kind = "aura",
		name = "Hart's Tempest",
		rarity = "RARE",
		blurb = "Blue lightning crawls over you; your eyes burn white.",
		set = "furfur",
		theme = "storm",
		colors = { { 180, 220, 255 }, { 40, 70, 200 }, { 140, 200, 255 } },
		fx = { "eyes" },
		need = { fact = "Headshots", atLeast = 250 },
		hint = "250 headshots",
	},
	{
		id = "kfx_furfur",
		kind = "killfx",
		name = "Storm Brand",
		rarity = "RARE",
		blurb = "Lightning strikes whatever you kill.",
		set = "furfur",
		theme = "storm",
		colors = { { 180, 220, 255 }, { 40, 70, 200 }, { 140, 200, 255 } },
		style = "smite",
		need = { fact = "Kills", atLeast = 800 },
		hint = "800 kills",
	},
	{
		id = "title_furfur",
		kind = "title",
		name = "Stormcaller",
		rarity = "RARE",
		blurb = "Heard the hart roar.",
		set = "furfur",
		need = { fact = "Games", atLeast = 30 },
		hint = "30 games played",
	},
	{
		id = "emb_furfur",
		kind = "emblem",
		name = "Storm Rune",
		rarity = "RARE",
		blurb = "A forked bolt.",
		set = "furfur",
		glyph = "ϟ",
		need = { fact = "Rank", atLeast = 10 },
		hint = "Reach rank 10",
	},
	-- Buer, The Bone Wheel
	{
		id = "aura_buer",
		kind = "aura",
		name = "Bone Wheel",
		rarity = "EPIC",
		blurb = "Pale bone shards circle you like a turning wheel.",
		set = "buer",
		theme = "bone",
		colors = { { 235, 225, 200 }, { 90, 70, 50 }, { 255, 240, 210 } },
		fx = { "orbit" },
		need = { fact = "Revives", atLeast = 50 },
		hint = "50 revives",
	},
	{
		id = "kfx_buer",
		kind = "killfx",
		name = "Skull Burst",
		rarity = "EPIC",
		blurb = "A grinning skull bursts out of the body.",
		set = "buer",
		theme = "bone",
		colors = { { 235, 225, 200 }, { 90, 70, 50 }, { 255, 240, 210 } },
		style = "skull",
		need = { fact = "Revives", atLeast = 120 },
		hint = "120 revives",
	},
	{
		id = "title_buer",
		kind = "title",
		name = "Wheel Turner",
		rarity = "EPIC",
		blurb = "Brought the fallen back.",
		set = "buer",
		need = { fact = "Rank", atLeast = 20 },
		hint = "Reach rank 20",
	},
	{
		id = "emb_buer",
		kind = "emblem",
		name = "Wheel Sigil",
		rarity = "EPIC",
		blurb = "The five-spoked wheel.",
		set = "buer",
		glyph = "☸",
		need = { fact = "Games", atLeast = 50 },
		hint = "50 games played",
	},
	-- Abigor, Rider of the Last War
	{
		id = "aura_abigor",
		kind = "aura",
		name = "War Rider",
		rarity = "EPIC",
		blurb = "Cold steel mist and orbiting chains.",
		set = "abigor",
		theme = "steel",
		colors = { { 160, 170, 190 }, { 25, 25, 35 }, { 220, 230, 255 } },
		fx = { "chains" },
		need = { fact = "Victories", atLeast = 5 },
		hint = "5 victories",
	},
	{
		id = "kfx_abigor",
		kind = "killfx",
		name = "Grave Chains",
		rarity = "EPIC",
		blurb = "Black chains drag the body under the floor.",
		set = "abigor",
		theme = "steel",
		colors = { { 160, 170, 190 }, { 25, 25, 35 }, { 220, 230, 255 } },
		style = "chains",
		need = { fact = "Kills", atLeast = 2000 },
		hint = "2 000 kills",
	},
	{
		id = "title_abigor",
		kind = "title",
		name = "Warlord",
		rarity = "EPIC",
		blurb = "Rode through twenty nights.",
		set = "abigor",
		need = { fact = "HighestRound", atLeast = 20 },
		hint = "Survive to round 20",
	},
	{
		id = "emb_abigor",
		kind = "emblem",
		name = "Crossed Blades",
		rarity = "EPIC",
		blurb = "Two blades, one oath.",
		set = "abigor",
		glyph = "⚔",
		need = { fact = "Headshots", atLeast = 600 },
		hint = "600 headshots",
	},
	-- Eurynome, Prince of Rot
	{
		id = "aura_eurynome",
		kind = "aura",
		name = "Grave Rot",
		rarity = "EPIC",
		blurb = "A sick green haze and a cloud of flies.",
		set = "eurynome",
		theme = "rot",
		colors = { { 120, 140, 60 }, { 30, 35, 15 }, { 190, 220, 90 } },
		fx = { "flies" },
		need = { fact = "Kills", atLeast = 3500 },
		hint = "3 500 kills",
	},
	{
		id = "kfx_eurynome",
		kind = "killfx",
		name = "Swarm",
		rarity = "EPIC",
		blurb = "A swarm of flies eats what is left.",
		set = "eurynome",
		theme = "rot",
		colors = { { 120, 140, 60 }, { 30, 35, 15 }, { 190, 220, 90 } },
		style = "flies",
		need = { fact = "Games", atLeast = 100 },
		hint = "100 games played",
	},
	{
		id = "title_eurynome",
		kind = "title",
		name = "Rot Prince",
		rarity = "EPIC",
		blurb = "Smells of the deep graves.",
		set = "eurynome",
		need = { fact = "HighestRound", atLeast = 25 },
		hint = "Survive to round 25",
	},
	{
		id = "emb_eurynome",
		kind = "emblem",
		name = "Rot Seal",
		rarity = "EPIC",
		blurb = "The mark of decay.",
		set = "eurynome",
		glyph = "☣",
		need = { fact = "Revives", atLeast = 200 },
		hint = "200 revives",
	},
	-- Amduscias, The Thunder Choir
	{
		id = "aura_amduscias",
		kind = "aura",
		name = "Thunder Choir",
		rarity = "LEGENDARY",
		blurb = "A ring of thunder hangs over your head.",
		set = "amduscias",
		theme = "storm",
		colors = { { 220, 235, 255 }, { 70, 90, 255 }, { 200, 220, 255 } },
		fx = { "halo", "eyes" },
		need = { fact = "Headshots", atLeast = 1500 },
		hint = "1 500 headshots",
	},
	{
		id = "kfx_amduscias",
		kind = "killfx",
		name = "Choir Strike",
		rarity = "LEGENDARY",
		blurb = "A triple lightning strike.",
		set = "amduscias",
		theme = "storm",
		colors = { { 220, 235, 255 }, { 70, 90, 255 }, { 200, 220, 255 } },
		style = "smite",
		need = { fact = "Victories", atLeast = 15 },
		hint = "15 victories",
	},
	{
		id = "title_amduscias",
		kind = "title",
		name = "Choirmaster",
		rarity = "LEGENDARY",
		blurb = "The storm sings for you.",
		set = "amduscias",
		need = { fact = "Rank", atLeast = 35 },
		hint = "Reach rank 35",
	},
	{
		id = "emb_amduscias",
		kind = "emblem",
		name = "Choir Note",
		rarity = "LEGENDARY",
		blurb = "A note of thunder.",
		set = "amduscias",
		glyph = "♫",
		need = { fact = "GoldGuns", atLeast = 3 },
		hint = "3 Gold guns",
	},
	-- Belphegor, The Idle Throne
	{
		id = "aura_belphegor",
		kind = "aura",
		name = "Idle Throne",
		rarity = "LEGENDARY",
		blurb = "Green fire crown and a cracked, poisoned floor.",
		set = "belphegor",
		theme = "rot",
		colors = { { 150, 200, 60 }, { 40, 50, 10 }, { 210, 255, 120 } },
		fx = { "cracks", "crown" },
		need = { fact = "Kills", atLeast = 5000 },
		hint = "5 000 kills",
	},
	{
		id = "kfx_belphegor",
		kind = "killfx",
		name = "Soul Rip",
		rarity = "LEGENDARY",
		blurb = "The soul is torn up out of the body.",
		set = "belphegor",
		theme = "rot",
		colors = { { 150, 200, 60 }, { 40, 50, 10 }, { 210, 255, 120 } },
		style = "soulrip",
		need = { fact = "Games", atLeast = 200 },
		hint = "200 games played",
	},
	{
		id = "title_belphegor",
		kind = "title",
		name = "Throne Sitter",
		rarity = "LEGENDARY",
		blurb = "Watched the world rot.",
		set = "belphegor",
		need = { fact = "HighestRound", atLeast = 30 },
		hint = "Survive to round 30",
	},
	{
		id = "emb_belphegor",
		kind = "emblem",
		name = "Throne Mark",
		rarity = "LEGENDARY",
		blurb = "A crooked seat.",
		set = "belphegor",
		glyph = "☢",
		need = { fact = "UltraGuns", atLeast = 1 },
		hint = "Ultra camo on 1 gun",
	},
	-- Moloch, The Bull of Brass
	{
		id = "aura_moloch",
		kind = "aura",
		name = "Bull of Brass",
		rarity = "LEGENDARY",
		blurb = "Burning horns rise from your head; the ground splits.",
		set = "moloch",
		theme = "fire",
		colors = { { 255, 60, 10 }, { 60, 5, 0 }, { 255, 140, 40 } },
		fx = { "horns", "cracks" },
		need = { fact = "KatanaKills", atLeast = 1000 },
		hint = "1 000 katana kills",
	},
	{
		id = "kfx_moloch",
		kind = "killfx",
		name = "Brass Furnace",
		rarity = "LEGENDARY",
		blurb = "A roaring pillar of hellfire.",
		set = "moloch",
		theme = "fire",
		colors = { { 255, 60, 10 }, { 60, 5, 0 }, { 255, 140, 40 } },
		style = "pillar",
		need = { fact = "Kills", atLeast = 7500 },
		hint = "7 500 kills",
	},
	{
		id = "title_moloch",
		kind = "title",
		name = "Brass Horned",
		rarity = "LEGENDARY",
		blurb = "Fed the bull.",
		set = "moloch",
		need = { fact = "Victories", atLeast = 30 },
		hint = "30 victories",
	},
	{
		id = "emb_moloch",
		kind = "emblem",
		name = "Bull Horns",
		rarity = "LEGENDARY",
		blurb = "Two burning horns.",
		set = "moloch",
		glyph = "♉",
		need = { fact = "Rank", atLeast = 50 },
		hint = "Reach rank 50",
	},
	{
		id = "blade_moloch",
		kind = "blade",
		name = "Brass Horn",
		rarity = "LEGENDARY",
		blurb = "A curved bull-horn blade glowing at the edge.",
		set = "moloch",
		theme = "fire",
		colors = { { 255, 60, 10 }, { 60, 5, 0 }, { 255, 140, 40 } },
		need = { fact = "KatanaKills", atLeast = 2000 },
		hint = "2 000 katana kills",
	},
	-- Astaroth, Duke on the Dragon
	{
		id = "aura_astaroth",
		kind = "aura",
		name = "Dragon Duke",
		rarity = "LEGENDARY",
		blurb = "Huge smoke wings of violet fire spread behind you.",
		set = "astaroth",
		theme = "void",
		colors = { { 25, 5, 45 }, { 150, 60, 255 }, { 190, 110, 255 } },
		fx = { "wings", "eyes" },
		need = { fact = "Headshots", atLeast = 3000 },
		hint = "3 000 headshots",
	},
	{
		id = "kfx_astaroth",
		kind = "killfx",
		name = "Duke's Void",
		rarity = "LEGENDARY",
		blurb = "The body folds into a violet rift.",
		set = "astaroth",
		theme = "void",
		colors = { { 25, 5, 45 }, { 150, 60, 255 }, { 190, 110, 255 } },
		style = "void",
		need = { fact = "HighestRound", atLeast = 35 },
		hint = "Survive to round 35",
	},
	{
		id = "title_astaroth",
		kind = "title",
		name = "Dragon Rider",
		rarity = "LEGENDARY",
		blurb = "Flew over the pit.",
		set = "astaroth",
		need = { fact = "DevilGuns", atLeast = 3 },
		hint = "3 Devil guns",
	},
	{
		id = "emb_astaroth",
		kind = "emblem",
		name = "Black Moon",
		rarity = "LEGENDARY",
		blurb = "A moon that gives no light.",
		set = "astaroth",
		glyph = "☾",
		need = { fact = "SoulSeals", atLeast = 3 },
		hint = "3 Soul Seals",
	},
	-- Asmodeus, King of Wrath
	{
		id = "aura_asmodeus",
		kind = "aura",
		name = "Crown of Wrath",
		rarity = "INFERNAL",
		blurb = "Blood wings, burning horns and a crown of gold fire.",
		set = "asmodeus",
		theme = "blood",
		colors = { { 200, 10, 20 }, { 30, 0, 0 }, { 255, 190, 60 } },
		fx = { "crown", "horns", "wings" },
		need = { fact = "Kills", atLeast = 12000 },
		hint = "12 000 kills",
	},
	{
		id = "kfx_asmodeus",
		kind = "killfx",
		name = "Wrath Skull",
		rarity = "INFERNAL",
		blurb = "A screaming skull of fire.",
		set = "asmodeus",
		theme = "blood",
		colors = { { 200, 10, 20 }, { 30, 0, 0 }, { 255, 190, 60 } },
		style = "skull",
		need = { fact = "Victories", atLeast = 60 },
		hint = "60 victories",
	},
	{
		id = "title_asmodeus",
		kind = "title",
		name = "King of Wrath",
		rarity = "INFERNAL",
		blurb = "Rank sixty. Nothing left to prove.",
		set = "asmodeus",
		need = { fact = "Rank", atLeast = 60 },
		hint = "Reach rank 60",
	},
	{
		id = "emb_asmodeus",
		kind = "emblem",
		name = "Wrath Crown",
		rarity = "INFERNAL",
		blurb = "The burning crown.",
		set = "asmodeus",
		glyph = "♚",
		need = { fact = "Revives", atLeast = 500 },
		hint = "500 revives",
	},
	{
		id = "blade_asmodeus",
		kind = "blade",
		name = "Wrathbringer",
		rarity = "INFERNAL",
		blurb = "A crimson blade that leaks gold fire.",
		set = "asmodeus",
		theme = "blood",
		colors = { { 200, 10, 20 }, { 30, 0, 0 }, { 255, 190, 60 } },
		need = { fact = "KatanaKills", atLeast = 4000 },
		hint = "4 000 katana kills",
	},
	-- Beelzebub, Lord of the Swarm
	{
		id = "aura_beelzebub",
		kind = "aura",
		name = "Lord of the Swarm",
		rarity = "INFERNAL",
		blurb = "Wings of flies, a black cloud and green eyes.",
		set = "beelzebub",
		theme = "rot",
		colors = { { 15, 20, 10 }, { 90, 140, 30 }, { 180, 255, 60 } },
		fx = { "flies", "wings", "eyes" },
		need = { fact = "Kills", atLeast = 20000 },
		hint = "20 000 kills",
	},
	{
		id = "kfx_beelzebub",
		kind = "killfx",
		name = "The Swarm Feeds",
		rarity = "INFERNAL",
		blurb = "A black swarm devours the body.",
		set = "beelzebub",
		theme = "rot",
		colors = { { 15, 20, 10 }, { 90, 140, 30 }, { 180, 255, 60 } },
		style = "flies",
		need = { fact = "Headshots", atLeast = 6000 },
		hint = "6 000 headshots",
	},
	{
		id = "title_beelzebub",
		kind = "title",
		name = "Lord of Flies",
		rarity = "INFERNAL",
		blurb = "The swarm answers.",
		set = "beelzebub",
		need = { fact = "Games", atLeast = 500 },
		hint = "500 games played",
	},
	{
		id = "emb_beelzebub",
		kind = "emblem",
		name = "Swarm Mark",
		rarity = "INFERNAL",
		blurb = "Three flies.",
		set = "beelzebub",
		glyph = "⁂",
		need = { fact = "HighestRound", atLeast = 45 },
		hint = "Survive to round 45",
	},
	-- Baal, The Three-Headed King
	{
		id = "aura_baal",
		kind = "aura",
		name = "Three-Headed King",
		rarity = "INFERNAL",
		blurb = "Gold chains, a black-gold crown, wings and a breaking floor.",
		set = "baal",
		theme = "sovereign",
		colors = { { 10, 8, 6 }, { 255, 190, 40 }, { 255, 220, 120 } },
		fx = { "crown", "chains", "wings", "cracks" },
		need = { fact = "Kills", atLeast = 35000 },
		hint = "35 000 kills",
	},
	{
		id = "kfx_baal",
		kind = "killfx",
		name = "King's Chains",
		rarity = "INFERNAL",
		blurb = "Golden chains pull the body down.",
		set = "baal",
		theme = "sovereign",
		colors = { { 10, 8, 6 }, { 255, 190, 40 }, { 255, 220, 120 } },
		style = "chains",
		need = { fact = "Victories", atLeast = 150 },
		hint = "150 victories",
	},
	{
		id = "title_baal",
		kind = "title",
		name = "The First King",
		rarity = "INFERNAL",
		blurb = "Ruled every night.",
		set = "baal",
		need = { fact = "DevilGuns", atLeast = 8 },
		hint = "8 Devil guns",
	},
	{
		id = "emb_baal",
		kind = "emblem",
		name = "King's Seal",
		rarity = "INFERNAL",
		blurb = "Three crowns in one.",
		set = "baal",
		glyph = "♔",
		need = { fact = "SoulSeals", atLeast = 10 },
		hint = "10 Soul Seals",
	},
	{
		id = "blade_baal",
		kind = "blade",
		name = "Kingsblade",
		rarity = "INFERNAL",
		blurb = "A black-gold blade with chains on the hilt.",
		set = "baal",
		theme = "sovereign",
		colors = { { 10, 8, 6 }, { 255, 190, 40 }, { 255, 220, 120 } },
		need = { fact = "KatanaKills", atLeast = 8000 },
		hint = "8 000 katana kills",
	},
	-- The Morning Star, The Fallen Light
	{
		id = "aura_morningstar",
		kind = "aura",
		name = "The Morning Star",
		rarity = "INFERNAL",
		blurb = "White fire wings, a black halo and a falling-star crown.",
		set = "morningstar",
		theme = "light",
		colors = { { 255, 250, 235 }, { 20, 15, 10 }, { 255, 235, 170 } },
		fx = { "halo", "wings", "crown", "eyes" },
		need = { fact = "CodexPages", atLeast = 12 },
		hint = "Finish every Infernal Codex page",
	},
	{
		id = "kfx_morningstar",
		kind = "killfx",
		name = "Falling Star",
		rarity = "INFERNAL",
		blurb = "A white star falls on the body.",
		set = "morningstar",
		theme = "light",
		colors = { { 255, 250, 235 }, { 20, 15, 10 }, { 255, 235, 170 } },
		style = "smite",
		need = { fact = "CodexPages", atLeast = 12 },
		hint = "Finish every Infernal Codex page",
	},
	{
		id = "title_morningstar",
		kind = "title",
		name = "The Morning Star",
		rarity = "INFERNAL",
		blurb = "Finished the Infernal Codex.",
		set = "morningstar",
		need = { fact = "CodexPages", atLeast = 12 },
		hint = "Finish every Infernal Codex page",
	},
	{
		id = "emb_morningstar",
		kind = "emblem",
		name = "Fallen Star",
		rarity = "INFERNAL",
		blurb = "The last light.",
		set = "morningstar",
		glyph = "✶",
		need = { fact = "CodexPages", atLeast = 12 },
		hint = "Finish every Infernal Codex page",
	},
	{
		id = "blade_morningstar",
		kind = "blade",
		name = "Fallen Dawn",
		rarity = "INFERNAL",
		blurb = "A white blade that burns black at the edge.",
		set = "morningstar",
		theme = "light",
		colors = { { 255, 250, 235 }, { 20, 15, 10 }, { 255, 235, 170 } },
		need = { fact = "CodexPages", atLeast = 12 },
		hint = "Finish every Infernal Codex page",
	},
}

local KINDS: { Kind } = { "aura", "blade", "title", "killfx", "emblem" }

local CosmeticsConfig = {
	ITEMS = ITEMS,
	KINDS = KINDS,
	RARITIES = { "COMMON", "RARE", "EPIC", "LEGENDARY", "MYTHIC", "INFERNAL" } :: { Rarity },
	RARITY_COLOR = {
		COMMON = { 170, 165, 160 },
		RARE = { 70, 140, 255 },
		EPIC = { 170, 70, 255 },
		LEGENDARY = { 255, 170, 40 },
		MYTHIC = { 230, 30, 50 },
		INFERNAL = { 255, 60, 0 }, -- D-120: earn-only, above MYTHIC (top Infernal Codex sets); never sold
	} :: { [string]: { number } },
	-- Pass ids for the MYTHIC items (0 = not created yet: the LOCKER shows SOON and no prompt).
	PASS_IDS = { aura_bloodmoon = 0, aura_sovereign = 0, blade_soulreaver = 0, blade_grimcleaver = 0 } :: {
		[string]: number,
	},
	CODEX = {
		{ id = "ukobach", name = "Ukobach", epithet = "Stoker of the Furnaces" },
		{ id = "furfur", name = "Furfur", epithet = "The Storm Hart" },
		{ id = "buer", name = "Buer", epithet = "The Bone Wheel" },
		{ id = "abigor", name = "Abigor", epithet = "Rider of the Last War" },
		{ id = "eurynome", name = "Eurynome", epithet = "Prince of Rot" },
		{ id = "amduscias", name = "Amduscias", epithet = "The Thunder Choir" },
		{ id = "belphegor", name = "Belphegor", epithet = "The Idle Throne" },
		{ id = "moloch", name = "Moloch", epithet = "The Bull of Brass" },
		{ id = "astaroth", name = "Astaroth", epithet = "Duke on the Dragon" },
		{ id = "asmodeus", name = "Asmodeus", epithet = "King of Wrath" },
		{ id = "beelzebub", name = "Beelzebub", epithet = "Lord of the Swarm" },
		{ id = "baal", name = "Baal", epithet = "The Three-Headed King" },
	} :: { { id: string, name: string, epithet: string } },
	CODEX_FINAL = { id = "morningstar", name = "The Morning Star", epithet = "The Fallen Light" },
	KATANA_ID = "nightcleaver",
	-- D-119: MAIN GUN (show-off on HOME / PROFILE / lineup; Versus primary when DeathmatchConfig allows it)
	MAIN_GUN_ATTRIBUTE = "MainGun",
	MAIN_GUN_DEFAULT = "bastion_ar",
	-- Blood Sigils earned in play (CosmeticsService); never sold for Robux.
	SIGILS = { PER_ROUND = 2, PER_BOSS = 25, PER_RANK_UP = 50, PER_VICTORY = 150, PER_DAILY = 30, PER_PVP_WIN = 20 },
	ATTRIBUTE_PREFIX = "Cos_", -- equipped item per kind: Player attributes Cos_aura, Cos_blade, ...
	SIGIL_ATTRIBUTE = "Sigils",
	REMOTES_FOLDER = "CosmeticsRemotes",
	logic = {} :: any,
}

-------------------------------------------------------------------------------------------------- logic
local Logic = {}
CosmeticsConfig.logic = Logic

local byId: { [string]: Item } = {}
for _, it in ITEMS do
	byId[it.id] = it
end

function Logic.get(id: any): Item?
	return if type(id) == "string" then byId[id] else nil
end

function Logic.ofKind(kind: string): { Item }
	local out = {}
	for _, it in ITEMS do
		if it.kind == kind then
			table.insert(out, it)
		end
	end
	return out
end

-- The default (free) item of a kind.
function Logic.default(kind: string): string?
	for _, it in ITEMS do
		if it.kind == kind and it.free then
			return it.id
		end
	end
	return nil
end

-- Extra facts for cosmetics, added to the banner facts: katana kills and katana Devil camo.
-- `katanaStats` = the camo stats table of the katana (k = kills); `katanaBest` = its best camo index.
function Logic.addFacts(
	facts: { [string]: number },
	katanaStats: any,
	katanaBest: number,
	devilIndex: number,
	soulSeals: any
)
	local k = if type(katanaStats) == "table" then katanaStats.k else nil
	facts.KatanaKills = if type(k) == "number" then k else 0
	facts.KatanaDevil = if devilIndex > 0 and katanaBest >= devilIndex then 1 else 0
	facts.SoulSeals = if type(soulSeals) == "number" then soulSeals else 0
	facts.CodexPages = Logic.pagesDone(facts)
	return facts
end

-- D-120 Infernal Codex: the items of a page (in list order).
function Logic.setItems(setId: string): { Item }
	local out = {}
	for _, it in ITEMS do
		if it.set == setId then
			table.insert(out, it)
		end
	end
	return out
end

-- A page is done when every one of its items is earned from the facts (purchases and the owner flag do not count).
function Logic.pageDone(setId: string, facts: { [string]: number }): boolean
	local items = Logic.setItems(setId)
	if #items == 0 then
		return false
	end
	for _, it in items do
		local need = it.need
		if need == nil or (facts[need.fact] or 0) < need.atLeast then
			return false
		end
	end
	return true
end

function Logic.pagesDone(facts: { [string]: number }): number
	local n = 0
	for _, page in CosmeticsConfig.CODEX do
		if Logic.pageDone(page.id, facts) then
			n += 1
		end
	end
	return n
end

export type Owned = {
	facts: { [string]: number },
	bought: { [string]: boolean }, -- sigil purchases (saved)
	passes: { [string]: boolean }, -- live pass checks (never saved)
	owner: boolean, -- D-111: the owner has everything
}

function Logic.owns(item: Item, o: Owned): boolean
	if o.owner or item.free then
		return true
	end
	if item.need then
		local v = o.facts[item.need.fact] or 0
		return v >= item.need.atLeast
	end
	if item.sigils then
		return o.bought[item.id] == true
	end
	if item.pass then
		return o.passes[item.pass] == true
	end
	return false
end

function Logic.progress(item: Item, facts: { [string]: number }): (number, number)
	if item.need then
		local v = facts[item.need.fact] or 0
		return math.min(v, item.need.atLeast), item.need.atLeast
	end
	return 0, 1
end

-- Sigil purchase check. Returns ok, reason ("item" | "not_for_sigils" | "owned" | "poor").
function Logic.canBuy(item: Item?, sigils: number, o: Owned): (boolean, string?)
	if item == nil then
		return false, "item"
	end
	if item.sigils == nil then
		return false, "not_for_sigils"
	end
	if Logic.owns(item, o) then
		return false, "owned"
	end
	if sigils < item.sigils then
		return false, "poor"
	end
	return true, nil
end

-- What is actually worn for a kind: the saved pick when it is that kind and owned, else the free default.
function Logic.worn(kind: string, picked: any, o: Owned): string?
	local item = Logic.get(picked)
	if item and item.kind == kind and Logic.owns(item, o) then
		return item.id
	end
	return Logic.default(kind)
end

-- Blade + aura of the same theme: the trail uses the aura's glow colour (looks only). Returns that colour or nil.
function Logic.comboColor(bladeId: any, auraId: any): { number }?
	local b, a = Logic.get(bladeId), Logic.get(auraId)
	if b and a and b.theme ~= nil and b.theme == a.theme and a.colors then
		return (a.colors :: { { number } })[3]
	end
	return nil
end

return CosmeticsConfig
