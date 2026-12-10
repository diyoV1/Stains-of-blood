--!strict
-- DailyConfig (D-099, 20-step list item 8): daily challenges. Every UTC day the same COUNT challenges are picked from
-- POOL for every player (seeded by the day number, so all servers agree). Progress counts across games that day and is
-- saved (DataStore STORE_NAME, once the place is published). Finishing one pays its XP (D-098). A new day = new
-- challenges and fresh progress. Stats fed by DailyService:
--   kill, headshot, melee, explosive (kills by damage type), special (special-zombie kills), wonder (mythic-weapon
--   kills), points (points earned), repair (window boards), round (highest round reached today: a best, not a sum),
--   skulls (the Watching Skulls broken, D-097).
-- Every number is a [HYPOTHESIS] placeholder. Pure data + rules (Lune-tested: Daily.spec).

export type Challenge = { id: string, text: string, stat: string, goal: number, xp: number, best: boolean? }
export type State = { day: number, progress: { [string]: number }, done: { [string]: boolean } }

local POOL: { Challenge } = {
	{ id = "kills", text = "Kill %d zombies", stat = "kill", goal = 100, xp = 400 },
	{ id = "headshots", text = "Get %d headshot kills", stat = "headshot", goal = 40, xp = 500 },
	{ id = "melee", text = "Kill %d zombies with your knife", stat = "melee", goal = 20, xp = 500 },
	{ id = "explosive", text = "Kill %d zombies with explosions", stat = "explosive", goal = 30, xp = 500 },
	{ id = "specials", text = "Kill %d special zombies", stat = "special", goal = 8, xp = 500 },
	{ id = "wonder", text = "Kill %d zombies with a wonder weapon", stat = "wonder", goal = 50, xp = 700 },
	{ id = "points", text = "Earn %d points", stat = "points", goal = 15000, xp = 400 },
	{ id = "repair", text = "Repair %d window boards", stat = "repair", goal = 25, xp = 400 },
	{ id = "round", text = "Reach round %d", stat = "round", goal = 12, xp = 600, best = true },
	{ id = "skulls", text = "Break the Watching Skulls", stat = "skulls", goal = 1, xp = 800 },
}

-- D-134: one big challenge a week (same for everyone, changes on Monday UTC), counted and paid the same way.
local WEEKLY: { Challenge } = {
	{ id = "w_kills", text = "Kill %d zombies", stat = "kill", goal = 1500, xp = 4000 },
	{ id = "w_headshots", text = "Get %d headshot kills", stat = "headshot", goal = 500, xp = 4000 },
	{ id = "w_points", text = "Earn %d points", stat = "points", goal = 150000, xp = 4000 },
	{ id = "w_special", text = "Kill %d special zombies", stat = "special", goal = 60, xp = 4000 },
	{ id = "w_melee", text = "Kill %d zombies with your knife", stat = "melee", goal = 150, xp = 4000 },
	{ id = "w_round", text = "Reach round %d", stat = "round", goal = 25, xp = 5000, best = true },
}

local DailyConfig = {
	WEEKLY = WEEKLY,
	WEEKLY_SIGILS = 200, -- Blood Sigils for the weekly one
	WEEK_ATTRIBUTE = "Weekly", -- Player attribute: JSON { text, progress, goal, done, xp }
	COUNT = 3,
	POOL = POOL,
	STORE_NAME = "SoB_Daily_v1",
	ATTRIBUTE = "Daily", -- Player attribute: JSON list { text, progress, goal, done } for the HUD
	DAY_SECONDS = 86400,
}

local Logic = {}

function Logic.dayOf(unixTime: number): number
	return math.floor(unixTime / DailyConfig.DAY_SECONDS)
end

-- The week number (weeks start on Monday UTC; 1 January 1970 was a Thursday).
function Logic.weekOf(unixTime: number): number
	return math.floor((Logic.dayOf(unixTime) + 3) / 7)
end

function Logic.pickWeek(week: number): { Challenge }
	return { WEEKLY[(week % #WEEKLY) + 1] }
end

-- The challenges of `day` (COUNT distinct pool entries, the same everywhere).
function Logic.pick(day: number): { Challenge }
	-- a small pure LCG (no Random: the same sequence in Roblox and in Lune tests)
	local seed = (math.floor(day) * 7919 + 13) % 2147483647
	local function nextInt(n: number): number
		seed = (seed * 48271) % 2147483647
		return (seed % n) + 1
	end
	local idx = {}
	for i = 1, #POOL do
		idx[i] = i
	end
	for i = #idx, 2, -1 do
		local j = nextInt(i)
		idx[i], idx[j] = idx[j], idx[i]
	end
	local out = {}
	for k = 1, math.min(DailyConfig.COUNT, #POOL) do
		table.insert(out, POOL[idx[k]])
	end
	return out
end

-- A saved value -> a valid state for `day` (another day's progress is dropped).
function Logic.sanitize(raw: any, day: number): State
	local s: State = { day = day, progress = {}, done = {} }
	if type(raw) ~= "table" or raw.day ~= day then
		return s
	end
	if type(raw.progress) == "table" then
		for k, v in raw.progress do
			if type(k) == "string" and type(v) == "number" and v == v and v >= 0 and v < 1e9 then
				s.progress[k] = math.floor(v)
			end
		end
	end
	if type(raw.done) == "table" then
		for k, v in raw.done do
			if type(k) == "string" and v == true then
				s.done[k] = true
			end
		end
	end
	return s
end

-- Count `amount` of `stat` for today's challenges. Returns the challenges finished by this call.
function Logic.advance(state: State, picked: { Challenge }, stat: string, amount: number): { Challenge }
	local finished = {}
	if amount <= 0 then
		return finished
	end
	for _, c in picked do
		if c.stat == stat and not state.done[c.id] then
			local now = state.progress[c.id] or 0
			now = if c.best then math.max(now, math.floor(amount)) else now + math.floor(amount)
			state.progress[c.id] = math.min(now, c.goal)
			if now >= c.goal then
				state.done[c.id] = true
				table.insert(finished, c)
			end
		end
	end
	return finished
end

-- The challenge line for the HUD ("Kill 100 zombies").
function Logic.label(c: Challenge): string
	return if string.find(c.text, "%d", 1, true) then string.format(c.text, c.goal) else c.text
end

DailyConfig.logic = table.freeze(Logic)
return DailyConfig
