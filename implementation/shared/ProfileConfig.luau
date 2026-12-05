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
}

export type Badge = { key: string, name: string, id: number, stat: string, atLeast: number }

local FIELDS = { "Kills", "Headshots", "Downs", "Revives", "Games", "Victories", "HighestRound" }

local ProfileConfig = {
	STORE_NAME = "SoB_Profile_v1",
	LEADERBOARD_NAME = "SoB_HighestRound_v1", -- OrderedDataStore: key = user id, value = highest round
	LEADERBOARD_SIZE = 10,
	LEADERBOARD_REFRESH = 120, -- s
	LEADERBOARD_ATTRIBUTE = "Leaderboard", -- ReplicatedStorage attribute: JSON { {name, round} }
	SAVE_INTERVAL = 60, -- s
	FIELDS = FIELDS,
	-- Player attributes for the menu's records panel (lifetime numbers; the per-game ones are StatsService's Stat_<name>)
	ATTRIBUTE_PREFIX = "Life_", -- Life_Kills, Life_HighestRound, ...
	BADGES = {
		{ key = "first_blood", name = "First Blood", id = 0, stat = "Kills", atLeast = 1 },
		{ key = "hundred", name = "A Hundred Graves", id = 0, stat = "Kills", atLeast = 100 },
		{ key = "thousand", name = "Gravedigger", id = 0, stat = "Kills", atLeast = 1000 },
		{ key = "round_10", name = "Still Standing (round 10)", id = 0, stat = "HighestRound", atLeast = 10 },
		{ key = "round_20", name = "Night Without End (round 20)", id = 0, stat = "HighestRound", atLeast = 20 },
		{ key = "medic", name = "Field Medic", id = 0, stat = "Revives", atLeast = 1 },
		{ key = "victory", name = "The Last Light", id = 0, stat = "Victories", atLeast = 1 },
	} :: { Badge },
}

local Logic = {}

function Logic.defaults(): Profile
	return { Kills = 0, Headshots = 0, Downs = 0, Revives = 0, Games = 0, Victories = 0, HighestRound = 0 }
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
	if type(t[stat]) ~= "number" or stat == "HighestRound" or stat == "Games" or stat == "Victories" then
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

-- Badges this profile qualifies for (whether or not they have an id yet).
function Logic.earned(p: Profile): { Badge }
	local out = {}
	for _, b in ProfileConfig.BADGES do
		if ((p :: any)[b.stat] or 0) >= b.atLeast then
			table.insert(out, b)
		end
	end
	return out
end

return {
	config = ProfileConfig,
	logic = table.freeze(Logic),
}
