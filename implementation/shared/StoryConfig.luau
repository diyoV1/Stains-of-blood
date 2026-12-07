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
			texts = { "It's awake. The saint gives you his lance. Take it. You'll need it." },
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
			id = "ending",
			kind = "ending",
			title = "The bell is silent",
			texts = { "..." },
		},
	},
	epilogue = {
		"The Blood Heart split in two, and the red light went out of the pit.",
		"By morning the fog had left the hill. The bell hung still and cracked.",
		"Nobody found the sexton. His phone was on the altar, the screen still on.",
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
			texts = { "The Core is stable. The lab built one weapon from its waste. It's yours now." },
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
	hook = "Two halves of a heart. Who is collecting them?",
}

local StoryConfig = {
	ATTRIBUTE = "StoryChapter", -- ReplicatedStorage attribute: chapter number while STORY mode runs (nil = not story)
	FINAL_ATTRIBUTE = "StoryFinalRound", -- ReplicatedStorage attribute: the round the Abbot comes (set by the rite step)
	FOLDER = "Story", -- ReplicatedStorage folder: attributes Step (index), StepId, Title, Progress, Done; RemoteEvent Event
	DONE_PREFIX = "StoryDone_", -- profile flag per chapter
	MODE_ID = "story", -- MapSelect.Choose 3rd argument
	OBJECTIVE_PRIORITY = -1, -- the story target goes before every other phone objective
	CHAPTERS = { CHAPTER_1, CHAPTER_2 } :: { Chapter },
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

StoryConfig.logic = table.freeze(Logic)
return StoryConfig
