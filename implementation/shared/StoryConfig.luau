--!strict
-- StoryConfig (D-107, owner approved 2026-12-06, architecture/story-mode.md): STORY mode chapters. A chapter is an
-- ordered list of steps on one map; StoryService (server) runs them, the phone shows the texts and the target.
-- Original story and characters ([HYPOTHESIS] design). Numbers are [ROBLOX] HYPOTHESIS balance values.
-- Step kinds:
--   intro       just the texts, then the next step after `wait` s
--   round       reach round `round`
--   power       the map power is on (GameState PowerOn)
--   items       the map quest items are all found (QuestStage leaves "cells")
--   charge      the altar is charged (QuestStage "done")
--   claim       any player took the map's wonder weapon
--   bell        hold the prompt at the bell, then survive `time` s of a horde (`rate` extra zombies a second)
--   sigils      `count` blood sigils, each fed by `kills` kills within `radius` studs
--   rite        the blood rite: harvest now, the Blood Abbot on the next round (RitualService / BossService)
--   ending      the epilogue screen
--   D-128 (owner 2026-12-07 "more missions", "cut scenes", "play it with your friends"):
--   cutscene    play `scenes` (CutsceneConfig ids) for everyone; next step when they end or are skipped
--   terminals   `count` switches in far-apart zones; hold each `hold` s; all of them within `time` s or they reset
--               (made for a squad splitting up; solo it is a run)
--   hold        stay inside `radius` of a point for `time` s (only while someone is inside) while extra zombies come
--   carry       pick up an object in a far zone and carry it to `to` ("bell" | "power" | "start"); the carrier is
--               slower and drops it when downed; anyone can pick it up again
--   hunt        kill the named elite `name` (health x `health` x players); it is marked on everyone's phone
--   Any step may carry `reward`: Blood paid to every player when it is done.
-- Each step: id, kind, title (the goal line + phone), texts (sent by the contact when the step starts).
-- Pure data + rules, no Roblox APIs (Lune: Story.spec).

export type Step = {
	id: string,
	kind: string,
	title: string,
	texts: { string },
	round: number?,
	time: number?,
	rate: number?,
	count: number?,
	kills: number?,
	radius: number?,
	wait: number?,
	scenes: { string }?, -- cutscene
	hold: number?, -- terminals: prompt hold time
	to: string?, -- carry destination
	name: string?, -- hunt: the elite's name
	health: number?, -- hunt: health multiplier
	reward: number?, -- Blood to every player when done
}
export type Chapter = {
	number: number,
	name: string,
	map: string, -- MapSelect id
	contact: string, -- who texts the phone
	blurb: string,
	steps: { Step },
	epilogue: { string },
	hook: string, -- the last text (next chapter)
	xp: number, -- paid once per player on the first finish
	sigilGroups: { string }, -- map part-name prefixes for the sigil spots (by zone); empty = random zones
}

local SEXTON = "THE SEXTON"

local CHAPTER_1: Chapter = {
	number = 1,
	name = "The Hollow Bell",
	map = "Hollowmere",
	contact = SEXTON,
	blurb = "Hollowmere has bled for forty nights. Someone on the hill wants you to stop it.",
	xp = 5000,
	sigilGroups = { "Nave_Sigil", "Scriptorium_Sigil", "Ossuary_Sigil" },
	steps = {
		{
			id = "prologue",
			kind = "cutscene",
			title = "How it started",
			scenes = { "p1_village", "p1_ossuary", "p1_turning", "c1_road" },
			texts = {},
		},
		{
			id = "arrival",
			kind = "intro",
			title = "Answer the phone",
			wait = 12, -- s: the three intro texts go out first
			texts = {
				"You came. Good. Don't say anything, they hear voices.",
				"I'm the sexton. I rang the bell here for thirty years. I'm hiding under the chapel.",
				"The Abbot let something in. A heart. It beats under the hill, and the dead walk to it.",
			},
		},
		{
			id = "first_night",
			kind = "round",
			round = 3,
			title = "Survive the first night (reach round 3)",
			reward = 500,
			texts = { "First, live. Board the windows, keep moving. They are slow at the start." },
		},
		{
			id = "power",
			kind = "power",
			title = "Restart the bell engine (turn on the power)",
			texts = {
				"The bell engine in the tower runs every light on this hill. Get it going.",
				"Open the doors toward the belfry. The lever is by the furnace.",
			},
		},
		{
			id = "vigil",
			kind = "terminals",
			count = 3,
			time = 90,
			hold = 2,
			reward = 1000,
			title = "Light the three vigil lamps (all within 90 s)",
			texts = {
				"The Choir kept three vigil lamps. Lit together, they show what the bones hide.",
				"Split up if you have friends. Alone, run. They go out if you are too slow.",
			},
		},
		{
			id = "bones",
			kind = "items",
			title = "Find the three Saint's Bones",
			texts = {
				"Lights. Good. Now you'll see them glowing: three bones of the first saint.",
				"The Choir hid them around the chapel. Your phone can find them, it hears their hum.",
			},
		},
		{
			id = "ossuary",
			kind = "charge",
			title = "Wake the Ossuary and hold it",
			texts = {
				"Bring them to the Ossuary. Lay them down and stay close while it wakes.",
				"It will call the dead. Do not leave it.",
			},
		},
		{
			id = "lance",
			kind = "claim",
			title = "Take the Bone Lance",
			reward = 1500,
			texts = { "It's awake. The saint gives you his lance. Take it. You'll need it." },
		},
		{
			id = "clapper",
			kind = "carry",
			to = "bell",
			reward = 1000,
			title = "Carry the bell's iron clapper to the belfry",
			texts = {
				"The bell has no tongue. The monks hid the clapper in the bones so nobody could ring it.",
				"It's heavy. Whoever carries it is slow. The rest of you, keep them alive.",
			},
		},
		{
			id = "bell",
			kind = "bell",
			time = 60,
			rate = 1.2,
			title = "Ring the Hollow Bell, then survive",
			texts = {
				"Now the bell. Pull the rope in the belfry. One ring and the heart will show itself.",
				"They will all come when it rings. All of them. Hold the tower.",
			},
		},
		{
			id = "gravedigger",
			kind = "hunt",
			name = "THE GRAVEDIGGER",
			health = 14,
			reward = 2000,
			title = "Kill the Gravedigger",
			texts = {
				"Something big heard the bell. The Gravedigger. He buried half this village, and dug them up again.",
				"Your phone will find him. Bring him down before he fills the yard.",
			},
		},
		{
			id = "sigils",
			kind = "sigils",
			count = 3,
			kills = 12,
			radius = 22,
			title = "Feed the three blood sigils",
			texts = {
				"See the marks on the floors? Nave, scriptorium, ossuary. They're drinking.",
				"Kill them close to the marks. Let the sigils take their blood.",
			},
		},
		{
			id = "rite",
			kind = "rite",
			title = "Go down. Kill the Blood Abbot",
			texts = {
				"Yes. YES. The hollow is open. Thank you for your hands.",
				"Did you think I was hiding from him? I was waiting for you to do the work.",
				"Kneel, little ringers. The Abbot is hungry.",
			},
		},
		{
			id = "aftermath",
			kind = "cutscene",
			title = "The bell is silent",
			scenes = { "c1_end" },
			texts = {},
		},
		{
			id = "ending",
			kind = "ending",
			title = "The bell is silent",
			texts = { "..." },
		},
	},
	epilogue = {
		"The Blood Heart split in two, and the red light went out of the pit.",
		"By morning the fog had left the hill. The bell hung still and cracked.",
		"Of the sexton there was only ash, and his phone on the altar, the screen still on.",
	},
	hook = "Zone-7. The core is beating.",
}

local CONTROLLER = "DR. VASK"

local CHAPTER_2: Chapter = {
	number = 2,
	name = "The Beating Core",
	map = "Zone7",
	contact = CONTROLLER,
	blurb = "The sexton's phone rang again. Zone-7's dead reactor has a pulse.",
	xp = 6000,
	sigilGroups = {}, -- random zones, spread out
	steps = {
		{
			id = "prologue",
			kind = "cutscene",
			title = "Zone-7, 1986",
			scenes = { "p2_lab", "c2_gate" },
			texts = {},
		},
		{
			id = "arrival",
			kind = "intro",
			title = "Answer the phone",
			wait = 12,
			texts = {
				"This is Dr. Vask, Zone-7 containment. You have the sexton's phone. So he's gone.",
				"Listen. When your bell went quiet, our reactor started beating. Same rhythm. Same heart.",
				"Half of it is here. My team is down there. What's left of them.",
			},
		},
		{
			id = "first_shift",
			kind = "round",
			round = 4,
			title = "Hold the checkpoint (reach round 4)",
			texts = { "The checkpoint doors still hold. Stay alive while I get the cameras up." },
		},
		{
			id = "power",
			kind = "power",
			title = "Restore the station power",
			texts = {
				"Cameras need power. The breaker room is past the decontamination hall.",
				"Pull the main switch. The lights will draw them, so be ready.",
			},
		},
		{
			id = "cooling",
			kind = "terminals",
			count = 3,
			time = 75,
			hold = 2.5,
			reward = 1000,
			title = "Reboot the three cooling terminals (all within 75 s)",
			texts = {
				"Power's back but the cooling isn't. Three terminals, far apart. They must reboot together.",
				"If one comes back alone the others trip again. Be fast.",
			},
		},
		{
			id = "rods",
			kind = "items",
			title = "Recover the three Fuel Rods",
			texts = {
				"I see you. Good. The rods were pulled out when it started. Three of them, still hot.",
				"Your phone can pick up their glow. Bring them back before something else does.",
			},
		},
		{
			id = "core",
			kind = "charge",
			title = "Load the Core and hold it",
			texts = {
				"Put them back in the Core. It needs a minute to take them. Don't let them reach it.",
			},
		},
		{
			id = "launcher",
			kind = "claim",
			title = "Take the Isotope Launcher",
			reward = 1500,
			texts = { "The Core is stable. The lab built one weapon from its waste. It's yours now." },
		},
		{
			id = "checkpoint",
			kind = "hold",
			time = 60,
			radius = 16,
			reward = 1500,
			title = "Hold the decontamination checkpoint",
			texts = {
				"I need sixty seconds to open the lower levels. Stand on the checkpoint and don't move.",
				"Nobody inside the line means the clock stops.",
			},
		},
		{
			id = "second_shift",
			kind = "round",
			round = 12,
			title = "Survive the long shift (reach round 12)",
			texts = {
				"The pulse is getting louder. Something is coming up through the cooling shafts.",
				"Hold until round twelve. I need the readings.",
			},
		},
		{
			id = "patient_zero",
			kind = "hunt",
			name = "PATIENT ZERO",
			health = 16,
			reward = 2500,
			title = "Kill Patient Zero",
			texts = {
				"The first one. Shift worker, sector seven, 02:14. He never stopped walking.",
				"He carries the heart's rhythm. While he lives the marks won't open. Hunt him.",
			},
		},
		{
			id = "sigils",
			kind = "sigils",
			count = 3,
			kills = 14,
			radius = 22,
			title = "Burn out the three blood marks",
			texts = {
				"There are marks on the floor that weren't there an hour ago. Same as the ones in Hollowmere.",
				"They feed on the dead. Feed them until they burst. It weakens the heart.",
			},
		},
		{
			id = "rite",
			kind = "rite",
			title = "Kill what wears the Abbot's face",
			texts = {
				"The heart's open. It's pulling the Abbot back together from whatever was left.",
				"I lied about my team. There is no team. There's only me, and I'm not in the control room.",
				"I'm in the Core. Come down. He wants to meet you.",
			},
		},
		{
			id = "aftermath",
			kind = "cutscene",
			title = "The core is quiet",
			scenes = { "c2_end" },
			texts = {},
		},
		{
			id = "ending",
			kind = "ending",
			title = "The core is quiet",
			texts = { "..." },
		},
	},
	epilogue = {
		"The second half of the heart went dark, and Zone-7's counters came back on, one by one.",
		"Dr. Vask's badge was found in the Core. Nobody found Dr. Vask.",
		"On the sexton's phone, a new contact appeared with no name. It says: two down.",
	},
	hook = "Ashfall Depot. The Collector is waiting.",
}

local CHAPTER_3: Chapter = {
	number = 3,
	name = "The Last Heartbeat",
	map = "Ashfall",
	contact = "UNKNOWN NUMBER",
	blurb = "Both halves of the Heart are in Ashfall Depot. The Collector wants the last beat: yours.",
	xp = 8000,
	sigilGroups = {},
	steps = {
		{
			id = "prologue",
			kind = "cutscene",
			title = "Ashfall Depot",
			scenes = { "c3_depot" },
			texts = {},
		},
		{
			id = "arrival",
			kind = "intro",
			title = "Answer the phone",
			wait = 12,
			texts = {
				"You don't know me. I knew Elias. I knew Vask. I'm the one who keeps calling.",
				"The Collector fused the halves inside a machine he calls the Engine. It runs on the dead.",
				"Starve it. Break it. I'll tell you how, one step at a time.",
			},
		},
		{
			id = "first_train",
			kind = "round",
			round = 3,
			reward = 500,
			title = "Survive the platform (reach round 3)",
			texts = { "First the platform. They come off the freight cars. Keep your backs to each other." },
		},
		{
			id = "power",
			kind = "power",
			title = "Light the foundry (turn on the power)",
			texts = { "The foundry's breaker is in the boiler house. The Engine draws on the same line. Take it back." },
		},
		{
			id = "switches",
			kind = "terminals",
			count = 3,
			time = 80,
			hold = 2,
			reward = 1200,
			title = "Throw the three rail switches (all within 80 s)",
			texts = {
				"He ships the dead in by rail. Three switches route every train into the Engine.",
				"Throw them together and the next train goes into the river instead.",
			},
		},
		{
			id = "cores",
			kind = "items",
			title = "Find the three Ember Cores",
			texts = { "The furnace needs fuel hot enough to melt a heart. Ember Cores. Three of them. Find them." },
		},
		{
			id = "stoke",
			kind = "charge",
			title = "Stoke the Furnace and hold it",
			texts = { "Feed them to the Furnace and stand close. It takes a while to get that hot." },
		},
		{
			id = "claim",
			kind = "claim",
			reward = 1500,
			title = "Take the Furnace's weapon",
			texts = { "The Furnace made you something. Take it. You will need every bit of it." },
		},
		{
			id = "cold_core",
			kind = "carry",
			to = "power",
			reward = 1500,
			title = "Carry the Cold Core to the boiler house",
			texts = {
				"There's a frozen core in the freight yard, from Zone-7. Put it in the boiler and the Engine chokes.",
				"Whoever carries it walks slow. Everybody else: you are their wall.",
			},
		},
		{
			id = "signal",
			kind = "hold",
			time = 75,
			radius = 18,
			reward = 2000,
			title = "Hold the signal point while the last train comes",
			texts = {
				"The last train is coming and he's emptied the graveyard onto it.",
				"Hold the signal point until it passes. Stay inside the circle.",
			},
		},
		{
			id = "conductor",
			kind = "hunt",
			name = "THE CONDUCTOR",
			health = 20,
			reward = 3000,
			title = "Kill the Conductor",
			texts = {
				"Something got off that train. He wears a conductor's coat and he punches tickets in people.",
				"Kill him. He holds the Engine's key.",
			},
		},
		{
			id = "long_night",
			kind = "round",
			round = 14,
			reward = 2000,
			title = "Outlast the long night (reach round 14)",
			texts = { "The Engine is starving. It's calling everything it has left. Live through it." },
		},
		{
			id = "sigils",
			kind = "sigils",
			count = 3,
			kills = 16,
			radius = 22,
			title = "Burst the three blood marks",
			texts = {
				"The marks again. Last time. Feed them until they burst and the Engine opens.",
			},
		},
		{
			id = "rite",
			kind = "rite",
			title = "Kill the Heartbound",
			texts = {
				"He did it. He put the Heart inside himself.",
				"What's coming isn't the Abbot this time. It's the Collector, wearing the Abbot's power.",
				"End it.",
			},
		},
		{
			id = "aftermath",
			kind = "cutscene",
			title = "The last heartbeat",
			scenes = { "c3_end", "c3_dawn" },
			texts = {},
		},
		{
			id = "ending",
			kind = "ending",
			title = "The Heart is ash",
			texts = { "..." },
		},
	},
	epilogue = {
		"The Heart burned in the Ashfall furnace, and every dead thing it held went still.",
		"The reward for Hollowmere was paid at last, split between the ones who walked out.",
		"Somewhere a bell rang once, on its own. Nobody was near it.",
	},
	hook = "The bell rang tonight.",
}

local StoryConfig = {
	ATTRIBUTE = "StoryChapter", -- ReplicatedStorage attribute: chapter number while STORY mode runs (nil = not story)
	FINAL_ATTRIBUTE = "StoryFinalRound", -- ReplicatedStorage attribute: the round the Abbot comes (set by the rite step)
	FOLDER = "Story", -- ReplicatedStorage folder: attributes Step (index), StepId, Title, Progress, Done; RemoteEvent Event
	DONE_PREFIX = "StoryDone_", -- profile flag per chapter
	MODE_ID = "story", -- MapSelect.Choose 3rd argument
	OBJECTIVE_PRIORITY = -1, -- the story target goes before every other phone objective
	CHAPTERS = { CHAPTER_1, CHAPTER_2, CHAPTER_3 } :: { Chapter },
	TERMINAL_CAP = 24, -- hold / hunt extra zombies stop while this many are alive
	CARRY_SPEED = 0.7, -- carrier walk speed multiplier
	SQUAD_XP = 0.15, -- chapter XP bonus per extra player (co-op)
	BELL_HOLD = 2, -- s on the bell rope prompt
	BELL_CAP = 26, -- extra bell zombies stop while this many zombies are alive
}

local Logic = {}

function Logic.chapter(n: any): Chapter?
	if type(n) ~= "number" then
		return nil
	end
	return StoryConfig.CHAPTERS[n]
end

-- The chapter number for a map + mode choice (nil = no story): the mode must be MODE_ID and the map the chapter's.
-- Without a chapter number, the chapter whose map it is.
function Logic.chapterFor(mapId: any, mode: any, chapter: any): number?
	if mode ~= StoryConfig.MODE_ID or type(mapId) ~= "string" then
		return nil
	end
	if type(chapter) == "number" then
		local n = math.floor(chapter)
		local c = StoryConfig.CHAPTERS[n]
		return if c and c.map == mapId then n else nil
	end
	-- no number: the chapter played on this map (D-125: chapter 2 is on Zone-7)
	for n, c in StoryConfig.CHAPTERS do
		if c.map == mapId then
			return n
		end
	end
	return nil
end

-- Goal line with progress, e.g. "Feed the three blood sigils (1/3)".
function Logic.goalText(step: Step, have: number?, need: number?): string
	if have and need and need > 0 then
		return string.format("%s (%d/%d)", step.title, math.min(have, need), need)
	end
	return step.title
end

-- Sigil progress: count of sigils fed (kills each >= need).
function Logic.sigilsDone(counts: { number }, need: number): number
	local n = 0
	for _, c in counts do
		if c >= need then
			n += 1
		end
	end
	return n
end

-- The sigil a kill at distance list `dists` (one per sigil) feeds: the nearest one still hungry within radius, or 0.
function Logic.sigilFor(dists: { number }, counts: { number }, need: number, radius: number): number
	local best, bestD = 0, math.huge
	for i, d in dists do
		if d <= radius and (counts[i] or 0) < need and d < bestD then
			best, bestD = i, d
		end
	end
	return best
end

-- Spread-out pick: from `points` (list of {X, Z}), choose `count` indices greedily maximising the smallest distance.
function Logic.spread(points: { { number } }, count: number): { number }
	local chosen: { number } = {}
	if #points == 0 then
		return chosen
	end
	table.insert(chosen, 1)
	while #chosen < math.min(count, #points) do
		local bestI, bestD = 0, -1
		for i, p in points do
			if not table.find(chosen, i) then
				local nearest = math.huge
				for _, j in chosen do
					local q = points[j]
					local d = math.sqrt((p[1] - q[1]) ^ 2 + (p[2] - q[2]) ^ 2)
					nearest = math.min(nearest, d)
				end
				if nearest > bestD then
					bestI, bestD = i, nearest
				end
			end
		end
		table.insert(chosen, bestI)
	end
	return chosen
end

-- D-128: chapter XP with the squad bonus (+SQUAD_XP per extra player, up to 3 extra).
function Logic.squadXp(base: number, players: number): number
	local extra = math.clamp(math.floor(players) - 1, 0, 3)
	return math.floor(base * (1 + StoryConfig.SQUAD_XP * extra))
end

-- D-128 terminals: true when every switch was thrown within `window` s of the first one (times = when each was
-- thrown, nil = not yet).
function Logic.terminalsDone(times: { number? }, count: number, window: number): boolean
	local lo, hi, n = math.huge, -math.huge, 0
	for i = 1, count do
		local t = times[i]
		if t == nil then
			return false
		end
		n += 1
		lo, hi = math.min(lo, t), math.max(hi, t)
	end
	return n == count and hi - lo <= window
end

-- D-128 hunt: the elite's health multiplier for `players` players (more friends, more health).
function Logic.huntHealth(mult: number, players: number): number
	return mult * (1 + 0.6 * math.clamp(math.floor(players) - 1, 0, 3))
end

StoryConfig.logic = table.freeze(Logic)
return StoryConfig
