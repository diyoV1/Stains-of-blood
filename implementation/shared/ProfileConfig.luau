--!strict
-- ProfileConfig (gap step 20, owner go 2026-12-05): what is saved per player between sessions, the highest-round
-- leaderboard and the badges. [ROBLOX] design (BO3 keeps similar lifetime stats — kills, downs, revives, games,
-- highest round — on its online profile [STOCK], but the shape here is ours).
-- Badge ids are 0 until the owner creates the badges on the Creator Dashboard (a badge needs a real id; 0 = skipped).
-- Pure data + rules (Lune-tested: Profile.spec).

export type Profile = {
	Kills: number,
	Headshots: number,
	Downs: number,
	Revives: number,
	Games: number,
	Victories: number,
	HighestRound: number,
	XP: number, -- D-098
	Story1: number, -- D-107: 1 = STORY chapter 1 finished
	Story2: number, -- D-126: 1 = STORY chapter 2 finished
	Story3: number, -- D-128: 1 = STORY chapter 3 finished
	Story4: number, -- D-139: 1 = STORY chapter 4 finished
	Knife: number, -- D-140 achievements: knife kills
	Bosses: number, -- bosses it was there for
	Boards: number, -- window boards repaired
	StoryCoop: number, -- story chapters finished with at least one other player
	Save1: number, -- D-140: where the squad stopped in each story chapter (StoryConfig.logic.packSave; 0 = nothing)
	Save2: number,
	Save3: number,
	Save4: number,
	Banner: number, -- D-109: equipped banner id (BannerConfig; 0 = default)
	SoulSeals: number, -- 2026-12-06: 1 = the Soul Seals mission finished (GOAT camo, with rank 60)
	Prestige: number, -- D-134: times the rank was started over
	Codes: number, -- D-134: bit mask of promo codes used (LiveConfig)
	Referred: number, -- D-134: 1 = the friend-invite reward was paid
	Lore: number, -- D-125: bit mask of lore pieces found (LoreConfig entry.bit)
}

export type Badge = { key: string, name: string, text: string, id: number, stat: string, atLeast: number, xp: number }

local FIELDS = {
	"Kills",
	"Headshots",
	"Downs",
	"Revives",
	"Games",
	"Victories",
	"HighestRound",
	"XP",
	"Story1",
	"Story2",
	"Story3",
	"Story4",
	"Knife",
	"Bosses",
	"Boards",
	"StoryCoop",
	"Save1",
	"Save2",
	"Save3",
	"Save4",
	"Banner",
	"SoulSeals",
	"Lore",
	"Prestige",
	"Codes",
	"Referred",
}

local ProfileConfig = {
	STORE_NAME = "SoB_Profile_v1",
	LEADERBOARD_NAME = "SoB_HighestRound_v1", -- OrderedDataStore: key = user id, value = highest round
	LEADERBOARD_SIZE = 10,
	LEADERBOARD_REFRESH = 120, -- s
	LEADERBOARD_ATTRIBUTE = "Leaderboard", -- ReplicatedStorage attribute: JSON { {name, round} }
	SAVE_INTERVAL = 60, -- s
	ACHIEVEMENT_ATTRIBUTE = "Achievement", -- Player: "<badge key>|<clock>" when one is earned (D-140)
	FIELDS = FIELDS,
	-- Player attributes for the menu's records panel (lifetime numbers; the per-game ones are StatsService's Stat_<name>)
	ATTRIBUTE_PREFIX = "Life_", -- Life_Kills, Life_HighestRound, ...
	-- D-140: achievements and badges are one list. `id` = the Roblox badge id (0 until the owner makes it); an
	-- achievement works without one. `xp` is paid once. `stat` = a saved field, or a name Logic.stat works out.
	BADGES = {
		{
			key = "first_blood",
			name = "First Blood",
			text = "Kill a zombie",
			id = 0,
			stat = "Kills",
			atLeast = 1,
			xp = 50,
		},
		{
			key = "hundred",
			name = "A Hundred Graves",
			text = "Kill 100 zombies",
			id = 0,
			stat = "Kills",
			atLeast = 100,
			xp = 150,
		},
		{
			key = "thousand",
			name = "Gravedigger",
			text = "Kill 1,000 zombies",
			id = 0,
			stat = "Kills",
			atLeast = 1000,
			xp = 500,
		},
		{
			key = "ten_thousand",
			name = "Mass Grave",
			text = "Kill 10,000 zombies",
			id = 0,
			stat = "Kills",
			atLeast = 10000,
			xp = 2500,
		},
		{
			key = "headshots_100",
			name = "Right Between The Eyes",
			text = "100 headshots",
			id = 0,
			stat = "Headshots",
			atLeast = 100,
			xp = 200,
		},
		{
			key = "headshots_2500",
			name = "No Heads Left",
			text = "2,500 headshots",
			id = 0,
			stat = "Headshots",
			atLeast = 2500,
			xp = 1500,
		},
		{
			key = "knife_50",
			name = "Up Close",
			text = "50 knife kills",
			id = 0,
			stat = "Knife",
			atLeast = 50,
			xp = 200,
		},
		{
			key = "knife_500",
			name = "The Butcher",
			text = "500 knife kills",
			id = 0,
			stat = "Knife",
			atLeast = 500,
			xp = 1000,
		},
		{
			key = "boards_100",
			name = "Carpenter Of The Damned",
			text = "Repair 100 window boards",
			id = 0,
			stat = "Boards",
			atLeast = 100,
			xp = 200,
		},
		{
			key = "round_5",
			name = "It Gets Worse",
			text = "Reach round 5",
			id = 0,
			stat = "HighestRound",
			atLeast = 5,
			xp = 100,
		},
		{
			key = "round_10",
			name = "Still Standing",
			text = "Reach round 10",
			id = 0,
			stat = "HighestRound",
			atLeast = 10,
			xp = 250,
		},
		{
			key = "round_20",
			name = "Night Without End",
			text = "Reach round 20",
			id = 0,
			stat = "HighestRound",
			atLeast = 20,
			xp = 1000,
		},
		{
			key = "round_30",
			name = "They Fear You Now",
			text = "Reach round 30",
			id = 0,
			stat = "HighestRound",
			atLeast = 30,
			xp = 2500,
		},
		{
			key = "boss_1",
			name = "Bigger They Are",
			text = "Help kill a boss",
			id = 0,
			stat = "Bosses",
			atLeast = 1,
			xp = 300,
		},
		{
			key = "boss_25",
			name = "Boss Of Bosses",
			text = "Help kill 25 bosses",
			id = 0,
			stat = "Bosses",
			atLeast = 25,
			xp = 1500,
		},
		{
			key = "medic",
			name = "Field Medic",
			text = "Revive a teammate",
			id = 0,
			stat = "Revives",
			atLeast = 1,
			xp = 100,
		},
		{
			key = "medic_50",
			name = "Nobody Dies Tonight",
			text = "Revive 50 times",
			id = 0,
			stat = "Revives",
			atLeast = 50,
			xp = 1000,
		},
		{
			key = "downs_50",
			name = "Still Getting Up",
			text = "Get knocked down 50 times",
			id = 0,
			stat = "Downs",
			atLeast = 50,
			xp = 200,
		},
		{
			key = "victory",
			name = "The Last Light",
			text = "Beat the final boss",
			id = 0,
			stat = "Victories",
			atLeast = 1,
			xp = 500,
		},
		{
			key = "games_50",
			name = "Regular Customer",
			text = "Finish 50 games",
			id = 0,
			stat = "Games",
			atLeast = 50,
			xp = 500,
		},
		{
			key = "story_1",
			name = "The Hollow Bell",
			text = "Finish story chapter 1",
			id = 0,
			stat = "Story1",
			atLeast = 1,
			xp = 500,
		},
		{
			key = "story_2",
			name = "The Beating Core",
			text = "Finish story chapter 2",
			id = 0,
			stat = "Story2",
			atLeast = 1,
			xp = 750,
		},
		{
			key = "story_3",
			name = "The Last Heartbeat",
			text = "Finish story chapter 3",
			id = 0,
			stat = "Story3",
			atLeast = 1,
			xp = 1000,
		},
		{
			key = "story_4",
			name = "Zero",
			text = "Finish story chapter 4",
			id = 0,
			stat = "Story4",
			atLeast = 1,
			xp = 2000,
		},
		{
			key = "story_coop",
			name = "Nobody Left Behind",
			text = "Finish a story chapter with a friend",
			id = 0,
			stat = "StoryCoop",
			atLeast = 1,
			xp = 750,
		},
		{
			key = "story_coop_4",
			name = "All Of Us",
			text = "Finish 4 story chapters with friends",
			id = 0,
			stat = "StoryCoop",
			atLeast = 4,
			xp = 2000,
		},
		{
			key = "lore_5",
			name = "Curious",
			text = "Find 5 lore pieces",
			id = 0,
			stat = "LoreFound",
			atLeast = 5,
			xp = 200,
		},
		{
			key = "lore_15",
			name = "The Archivist",
			text = "Find 15 lore pieces",
			id = 0,
			stat = "LoreFound",
			atLeast = 15,
			xp = 1000,
		},
		{
			key = "seals",
			name = "Seven Seals Broken",
			text = "Finish the Soul Seals mission",
			id = 0,
			stat = "SoulSeals",
			atLeast = 1,
			xp = 1000,
		},
		{
			key = "rank_20",
			name = "Night Watch",
			text = "Reach rank 20",
			id = 0,
			stat = "Level",
			atLeast = 20,
			xp = 500,
		},
		{ key = "rank_60", name = "Undying", text = "Reach rank 60", id = 0, stat = "Level", atLeast = 60, xp = 2500 },
		{
			key = "prestige",
			name = "Born Again",
			text = "Prestige once",
			id = 0,
			stat = "Prestige",
			atLeast = 1,
			xp = 1000,
		},
	} :: { Badge },
	-- D-098 XP and ranks (20-step list item 7). XP is saved with the profile. Sources: 1 XP per POINTS_PER_XP points
	-- earned in a game (kills, repairs, revives, bosses, secrets... anything that pays points; spending and penalties
	-- don't count), ROUND_BASE + ROUND_PER x round for every round survived (alive at the round end), VICTORY for
	-- beating the final boss. Levels 1..MAX_LEVEL; the XP to reach level n is LEVEL_BASE x (n - 1)^LEVEL_EXP. A title
	-- every 10 levels. Player attributes: Life_XP, Rank (level), RankTitle; leaderstats Rank. [HYPOTHESIS] numbers.
	XP = {
		POINTS_PER_XP = 10,
		ROUND_BASE = 20,
		ROUND_PER = 2,
		VICTORY = 2000,
		MAX_LEVEL = 60,
		LEVEL_BASE = 250,
		LEVEL_EXP = 1.6,
		TITLES = { "Fresh Meat", "Grave Walker", "Night Watch", "Bone Collector", "Blood Warden", "Abbot's Bane" },
		MAX_TITLE = "Undying", -- at MAX_LEVEL
	},
}

local Logic = {}

function Logic.defaults(): Profile
	return {
		Kills = 0,
		Headshots = 0,
		Downs = 0,
		Revives = 0,
		Games = 0,
		Victories = 0,
		HighestRound = 0,
		XP = 0,
		Story1 = 0,
		Story2 = 0,
		Story3 = 0,
		Story4 = 0,
		Knife = 0,
		Bosses = 0,
		Boards = 0,
		StoryCoop = 0,
		Save1 = 0,
		Save2 = 0,
		Save3 = 0,
		Save4 = 0,
		SoulSeals = 0,
		Banner = 0,
		Lore = 0,
		Prestige = 0,
		Codes = 0,
		Referred = 0,
	}
end

-- Any stored value -> a valid profile (unknown keys dropped, bad numbers -> 0, whole and >= 0).
function Logic.sanitize(raw: any): Profile
	local p = Logic.defaults() :: any
	if type(raw) == "table" then
		for _, f in FIELDS do
			local v = raw[f]
			if type(v) == "number" and v == v and v >= 0 and v < 1e12 then
				p[f] = math.floor(v)
			end
		end
	end
	return p
end

function Logic.add(p: Profile, stat: string, by: number): boolean
	local t = p :: any
	if
		type(t[stat]) ~= "number"
		or stat == "HighestRound"
		or stat == "Games"
		or stat == "Victories"
		or stat == "Banner"
		or stat == "Lore"
		or string.sub(stat, 1, 4) == "Save"
		or stat == "Prestige"
		or stat == "Codes"
		or stat == "Referred"
	then
		return false
	end
	t[stat] += math.max(0, math.floor(by))
	return true
end

-- A game ended on `round`. Returns true when it is a new highest round.
function Logic.endGame(p: Profile, round: number, victory: boolean): boolean
	p.Games += 1
	if victory then
		p.Victories += 1
	end
	if round > p.HighestRound then
		p.HighestRound = math.floor(round)
		return true
	end
	return false
end

-- D-140: the number an achievement counts. `get` reads a saved field.
function Logic.stat(get: (string) -> number, name: string): number
	if name == "LoreFound" then -- one bit per piece found
		local mask, n = math.floor(get("Lore")), 0
		while mask > 0 do
			n += mask % 2
			mask = math.floor(mask / 2)
		end
		return n
	elseif name == "Level" then
		return if get("Prestige") > 0 then ProfileConfig.XP.MAX_LEVEL else (Logic.level(get("XP")))
	end
	return get(name)
end

-- Badges this profile qualifies for (whether or not they have an id yet).
function Logic.earned(p: Profile): { Badge }
	local out = {}
	local function get(name: string): number
		return (p :: any)[name] or 0
	end
	for _, b in ProfileConfig.BADGES do
		if Logic.stat(get, b.stat) >= b.atLeast then
			table.insert(out, b)
		end
	end
	return out
end

-- D-098: total XP needed to reach `level` (level 1 = 0).
function Logic.xpForLevel(level: number): number
	local x = ProfileConfig.XP
	local n = math.clamp(math.floor(level), 1, x.MAX_LEVEL)
	return math.floor(x.LEVEL_BASE * (n - 1) ^ x.LEVEL_EXP + 0.5)
end

-- D-098: level for a total XP, plus XP into this level and XP this level needs (0 at the max level).
function Logic.level(xp: number): (number, number, number)
	local x = ProfileConfig.XP
	local level = 1
	while level < x.MAX_LEVEL and xp >= Logic.xpForLevel(level + 1) do
		level += 1
	end
	if level >= x.MAX_LEVEL then
		return x.MAX_LEVEL, 0, 0
	end
	local base = Logic.xpForLevel(level)
	return level, xp - base, Logic.xpForLevel(level + 1) - base
end

-- D-098: the title for a level (one per 10 levels, MAX_TITLE at the top).
function Logic.title(level: number): string
	local x = ProfileConfig.XP
	if level >= x.MAX_LEVEL then
		return x.MAX_TITLE
	end
	return x.TITLES[math.clamp(math.floor((level - 1) / 10) + 1, 1, #x.TITLES)]
end

-- D-134: the rank your unlocks count from: the top one for good after a prestige.
function Logic.unlockLevel(p: Profile): number
	return if p.Prestige > 0 then ProfileConfig.XP.MAX_LEVEL else (Logic.level(p.XP))
end

-- D-134: start over from rank 1. False when not at the top rank, or at the prestige cap.
function Logic.prestige(p: Profile, cap: number): boolean
	if Logic.level(p.XP) < ProfileConfig.XP.MAX_LEVEL or p.Prestige >= cap then
		return false
	end
	p.Prestige += 1
	p.XP = 0
	return true
end

-- D-098: XP for surviving `round`.
function Logic.roundXp(round: number): number
	return ProfileConfig.XP.ROUND_BASE + ProfileConfig.XP.ROUND_PER * math.max(0, math.floor(round))
end

return {
	config = ProfileConfig,
	logic = table.freeze(Logic),
}
