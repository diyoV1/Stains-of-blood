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
--   D-130 (owner 2026-12-10 "it just feels like doing tasks ... make the story go harder"):
--   choice      everyone votes between two options; it is remembered (steps with `when` depend on it)
--   stalk       an enemy far too strong to kill hunts the squad for `time` s, then leaves
--   escape      the place is coming down: reach the exit (an open zone) within `time` s or go down
--   Any step may also carry: `act` (big act card), `talk` / `mid` (spoken lines at the start / half way through),
--   `beats` (things that happen in the world: blackout, quake, whisper, apparition, lightning, roar, heart, swarm),
--   D-139 (owner 2026-12-11, Chapter 4):
--   memory      `spots` quiet things to find and hold F on; each one says its lines
--   turned      the players are the monster: fight `fight` ("husk" | "boss"), TurnedService / TurnedConfig
--   Any step may carry `quiet` (no zombies at all) and `turned` ("fever" | "husk" | "boss": what the players are);
--   hunt may carry `lone` (one weak, slow, plain zombie).
--   `checkpoint` (a wipe resumes here), `when` (only played if that choice was made), `music` (MusicConfig key).
-- Each step: id, kind, title (the goal line + phone), texts (sent by the contact when the step starts).
-- Pure data + rules, no Roblox APIs (Lune: Story.spec).

export type Talk = { who: string, text: string } -- who: "{squadN}" = that player, or the survivor who fills the seat
export type Beat = { at: number, beat: string, n: number?, text: string?, rig: string? } -- at = s into the step
export type Choice = {
	id: string,
	prompt: string,
	options: { string }, -- two
	replies: { Talk }, -- what is said after each
	rewards: { number }?, -- Blood to everyone for each
}
export type Spot = { label: string, action: string, look: string, say: { Talk } } -- look: candle | can | radio | map | letter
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
	act: string?, -- "ACT II|THE BELL"
	talk: { Talk }?,
	mid: { Talk }?,
	beats: { Beat }?,
	checkpoint: boolean?,
	when: { id: string, is: number }?,
	choice: Choice?,
	spots: { Spot }?, -- memory
	fight: string?, -- turned
	quiet: boolean?,
	light: string?, -- "dusk" | "dawn"
	turned: string?,
	lone: boolean?, -- hunt
	music: string?,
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
	alt: { id: string, is: number, epilogue: { string }, hook: string }?, -- the other ending, if that choice was made
	xp: number, -- paid once per player on the first finish
	sigilGroups: { string }, -- map part-name prefixes for the sigil spots (by zone); empty = random zones
}

local A, B, C, D = "{squad1}", "{squad2}", "{squad3}", "{squad4}" -- Mason, Ruth, Diego, Wren when nobody plays them
local function say(...: string): { Talk }
	local list, out = { ... }, {}
	for i = 1, #list, 2 do
		table.insert(out, { who = list[i], text = list[i + 1] })
	end
	return out
end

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
			scenes = { "p1_village", "p1_ossuary", "p1_turning", "c1_road", "c1_fight" },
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
			act = "ACT I|FORTY NIGHTS",
			music = "dread",
			talk = say(
				A,
				"Windows first. Nobody goes anywhere alone.",
				C,
				"Nobody goes anywhere alone. Love that. Very comforting.",
				B,
				"If you get hurt, you shout. I patch you up. That's the deal."
			),
			mid = say(D, "...Does anyone else hear a heartbeat?", A, "That's yours. Keep shooting."),
			beats = {
				{ at = 25, beat = "whisper", text = "IT KNOWS YOU ARE HERE" },
				{ at = 60, beat = "heart" },
			},
			kind = "round",
			round = 3,
			title = "Survive the first night (reach round 3)",
			reward = 500,
			texts = { "First, live. Board the windows, keep moving. They are slow at the start." },
		},
		{
			id = "power",
			talk = say(B, "Who keeps an engine running under a chapel?", A, "Somebody who needed the bell to ring."),
			beats = { { at = 12, beat = "blackout" }, { at = 30, beat = "apparition", rig = "monk" } },
			kind = "power",
			title = "Restart the bell engine (turn on the power)",
			texts = {
				"The bell engine in the tower runs every light on this hill. Get it going.",
				"Open the doors toward the belfry. The lever is by the furnace.",
			},
		},
		{
			id = "vigil",
			talk = say(C, "Three lamps. Ninety seconds. I'm in terrible shape for this."),
			mid = say(D, "The one behind us just lit by itself.", A, "Don't look at it. Run."),
			beats = { { at = 20, beat = "lightning" }, { at = 45, beat = "apparition", rig = "monk" } },
			checkpoint = true, -- D-140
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
			talk = say(
				B,
				"These aren't saints. Look at the size. They're children.",
				C,
				"...Okay. I want to go home now."
			),
			mid = say(D, "It said thank you. When I picked it up. It said thank you."),
			beats = { { at = 30, beat = "whisper", text = "GIVE US BACK" } },
			kind = "items",
			title = "Find the three Saint's Bones",
			texts = {
				"Lights. Good. Now you'll see them glowing: three bones of the first saint.",
				"The Choir hid them around the chapel. Your phone can find them, it hears their hum.",
			},
		},
		{
			id = "ossuary",
			music = "hunt",
			talk = say(A, "Backs to the altar. Nothing gets through us."),
			beats = { { at = 4, beat = "quake" }, { at = 18, beat = "blackout" }, { at = 30, beat = "quake" } },
			kind = "charge",
			title = "Wake the Ossuary and hold it",
			texts = {
				"Bring them to the Ossuary. Lay them down and stay close while it wakes.",
				"It will call the dead. Do not leave it.",
			},
		},
		{
			id = "lance",
			mid = say(C, "Dibs. I'm calling dibs."),
			kind = "claim",
			title = "Take the Bone Lance",
			reward = 1500,
			texts = { "It's awake. The saint gives you his lance. Take it. You'll need it." },
		},
		{
			id = "clapper",
			act = "ACT II|THE BELL",
			checkpoint = true,
			music = "dread",
			talk = say(
				D,
				"They hid it for a reason. Why would monks hide a piece of their own bell?",
				A,
				"Ask the sexton."
			),
			mid = say(C, "It's warm. Why is it warm?"),
			beats = { { at = 20, beat = "apparition", rig = "turned" }, { at = 40, beat = "heart" } },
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
			music = "boss",
			talk = say(B, "He's awfully sure about what happens when it rings."),
			mid = say(A, "HOLD! Hold the tower!", D, "The ground. Look at the ground!"),
			beats = { { at = 30, beat = "quake" }, { at = 45, beat = "lightning" } },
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
			id = "rise",
			kind = "cutscene",
			title = "The graves open",
			scenes = { "c1_rise" },
			texts = {},
		},
		{
			id = "gravedigger",
			checkpoint = true,
			music = "boss",
			talk = say(A, "Big one! Spread out, aim for the head!", C, "He has a SHOVEL! Why does that make it worse?"),
			mid = say(B, "He's slowing down. Keep it up!"),
			beats = { { at = 6, beat = "roar" }, { at = 25, beat = "swarm", n = 5 } },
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
			id = "elias_choice",
			kind = "choice",
			time = 22,
			title = "Can you trust the Sexton?",
			music = "sad",
			texts = { "You're so close now. One more thing and the hill is free. You trust me, don't you?" },
			talk = say(D, "There was a page in the Gravedigger's coat. It says: the ringer serves me still."),
			choice = {
				id = "elias",
				prompt = "The page says the Sexton serves the Abbot. He says he needs you.",
				options = { "TRUST HIM", "CUT HIM OFF" },
				replies = {
					{
						who = SEXTON,
						text = "Good. GOOD. I left something for you. And something is coming to meet you.",
					},
					{ who = A, text = "Then we finish this without you." },
				},
				rewards = { 2500, 0 },
			},
		},
		{
			id = "hangman",
			kind = "stalk",
			when = { id = "elias", is = 1 },
			name = "THE HANGMAN",
			time = 45,
			reward = 1500,
			music = "hunt",
			title = "You can't kill it. SURVIVE",
			texts = { "His name was Father Orrin. He hanged himself from the bell rope. It didn't take." },
			talk = say(B, "The bullets aren't doing anything!", A, "Then stop shooting and RUN!"),
			beats = {
				{ at = 1, beat = "blackout" },
				{ at = 14, beat = "whisper", text = "HE SENT ME" },
				{ at = 26, beat = "blackout" },
			},
		},
		{
			id = "sigils",
			act = "ACT III|THE HOLLOW OPENS",
			checkpoint = true,
			talk = say(
				B,
				"We're feeding it. Whatever is down there, we're feeding it.",
				A,
				"And if we stop, it eats the next village."
			),
			mid = say(D, "The heartbeat is faster. It's matching mine."),
			beats = {
				{ at = 20, beat = "heart" },
				{ at = 40, beat = "quake" },
				{ at = 70, beat = "apparition", rig = "abbot" },
			},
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
			id = "collapse",
			kind = "escape",
			time = 35,
			reward = 1500,
			music = "escape",
			title = "The hill is caving in. GET OUT",
			texts = { "It's opening. Run, little ringers. Run to me." },
			talk = say(C, "The floor! THE FLOOR IS GOING!", A, "MOVE! Everybody MOVE!"),
		},
		{
			id = "betrayal",
			kind = "cutscene",
			title = "The ringer",
			scenes = { "c1_betrayal" },
			texts = {},
		},
		{
			id = "rite",
			checkpoint = true,
			music = "boss",
			talk = say(A, "A hundred years of this. It ends with us."),
			kind = "rite",
			title = "Go down. Kill the Blood Abbot",
			texts = {
				"Yes. YES. The hollow is open. Thank you for your hands.",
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
			act = "ACT I|THE DEAD SHIFT",
			music = "dread",
			talk = say(
				C,
				"So the last person who texted us fed us to a demon. And we picked up AGAIN.",
				B,
				"You could have stayed home.",
				C,
				"With that thing beating? I can hear it when I sleep."
			),
			mid = say(D, "They're still wearing their badges."),
			beats = { { at = 30, beat = "heart" }, { at = 70, beat = "whisper", text = "SECTOR SEVEN" } },
			kind = "round",
			round = 4,
			title = "Hold the checkpoint (reach round 4)",
			texts = { "The checkpoint doors still hold. Stay alive while I get the cameras up." },
		},
		{
			id = "power",
			talk = say(A, "My rule: when someone says the lights will draw them, you load first."),
			beats = { { at = 10, beat = "blackout" } },
			kind = "power",
			title = "Restore the station power",
			texts = {
				"Cameras need power. The breaker room is past the decontamination hall.",
				"Pull the main switch. The lights will draw them, so be ready.",
			},
		},
		{
			id = "cooling",
			music = "escape",
			talk = say(B, "If the cooling fails, how long do we have?", "DR. VASK", "Long enough to regret it."),
			mid = say(A, "One's up! Go go go!"),
			beats = { { at = 15, beat = "quake" }, { at = 40, beat = "lightning" } },
			checkpoint = true, -- D-140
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
			talk = say(D, "The hands that pulled these out. Look at the scratches. They were pulling from the inside."),
			beats = { { at = 30, beat = "apparition", rig = "scientist" } },
			kind = "items",
			title = "Recover the three Fuel Rods",
			texts = {
				"I see you. Good. The rods were pulled out when it started. Three of them, still hot.",
				"Your phone can pick up their glow. Bring them back before something else does.",
			},
		},
		{
			id = "core",
			music = "hunt",
			talk = say(A, "One minute. Nobody dies in the next minute."),
			beats = { { at = 5, beat = "quake" }, { at = 25, beat = "blackout" } },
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
			act = "ACT II|LOWER LEVELS",
			checkpoint = true,
			music = "hunt",
			talk = say(B, "Vask, how many people were on your team?", "DR. VASK", "Focus on the checkpoint, please."),
			mid = say(C, "She didn't answer. Did anyone notice she didn't answer?"),
			beats = { { at = 20, beat = "swarm", n = 5 }, { at = 40, beat = "swarm", n = 6 } },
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
			music = "dread",
			talk = say(
				D,
				"I found the staff list. Thirty-one names. Thirty of them are crossed out.",
				B,
				"Who's the one that isn't?",
				D,
				"Hers."
			),
			beats = {
				{ at = 40, beat = "whisper", text = "DO NOT OPEN THE DOORS" },
				{ at = 100, beat = "apparition", rig = "vask_old" },
			},
			kind = "round",
			round = 12,
			title = "Survive the long shift (reach round 12)",
			texts = {
				"The pulse is getting louder. Something is coming up through the cooling shafts.",
				"Hold until round twelve. I need the readings.",
			},
		},
		{
			id = "zero_scene",
			kind = "cutscene",
			title = "Sector seven, 02:14",
			scenes = { "c2_zero" },
			texts = {},
		},
		{
			id = "patient_zero",
			checkpoint = true,
			music = "boss",
			talk = say(
				B,
				"He had two daughters, Vask. You told us that like it was the weather.",
				A,
				"Put him to rest."
			),
			mid = say(C, "He's crying. Is he CRYING?"),
			beats = { { at = 6, beat = "roar" }, { at = 25, beat = "swarm", n = 6 } },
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
			id = "tunnel_choice",
			kind = "choice",
			time = 22,
			title = "There are voices in the sealed tunnel",
			music = "sad",
			texts = { "Motion in tunnel four. Ignore it. Seal it and the heart gets weaker. That is an order." },
			talk = say(D, "There are people in there. Alive. I can hear them counting each other."),
			choice = {
				id = "tunnel",
				prompt = "Somebody is knocking from inside tunnel four. Vask orders you to seal it.",
				options = { "OPEN IT", "SEAL IT" },
				replies = {
					{ who = C, text = "They're out! Six of them, they're OUT! ...Wait. What's that behind them?" },
					{ who = "DR. VASK", text = "There. You see how easy it is? Now you know how I did it." },
				},
				rewards = { 0, 2500 },
			},
		},
		{
			id = "follower",
			kind = "stalk",
			when = { id = "tunnel", is = 1 },
			name = "THE NIGHT SHIFT",
			time = 45,
			reward = 3000,
			music = "hunt",
			title = "Keep it away from the survivors. SURVIVE",
			texts = { "What have you done?" },
			talk = say(A, "Get its attention! Lead it away from them!"),
			mid = say(B, "They're clear! Six people, {squad1}. Six!"),
			beats = { { at = 1, beat = "blackout" }, { at = 20, beat = "quake" } },
		},
		{
			id = "sigils",
			act = "ACT III|THE LAST METER",
			checkpoint = true,
			talk = say(A, "Vask. After this, you and me, face to face.", "DR. VASK", "Yes. I would like that."),
			mid = say(D, "She's not in the control room. The calls are coming from below us."),
			beats = { { at = 30, beat = "heart" }, { at = 60, beat = "quake" } },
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
			id = "meltdown",
			kind = "escape",
			time = 35,
			reward = 2000,
			music = "escape",
			title = "Core meltdown. GET OUT",
			texts = { "The shielding is gone. Run. I want you to reach me alive." },
			talk = say(B, "Radiation's climbing! We have to go NOW!", C, "I KNEW I should have stayed in school!"),
		},
		{
			id = "lie",
			kind = "cutscene",
			title = "The last name on the list",
			scenes = { "c2_lie" },
			texts = {},
		},
		{
			id = "rite",
			checkpoint = true,
			music = "boss",
			talk = say(A, "Thirty-one names. Let's cross out the last one."),
			kind = "rite",
			title = "Kill what wears the Abbot's face",
			texts = {
				"He's coming through me. I can't hold him. Please. Don't let me wake up again.",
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
			act = "ACT I|END OF THE LINE",
			music = "dread",
			talk = say(
				A,
				"Elias used us. Vask used us. This one gives us orders too.",
				D,
				"This one sounds sad.",
				C,
				"Great. A sad one."
			),
			mid = say(B, "Their clothes. These are from Hollowmere. He dug them all up."),
			beats = { { at = 20, beat = "heart" }, { at = 55, beat = "whisper", text = "TICKETS PLEASE" } },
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
			talk = say(C, "Dropping a train into a river. Finally, a plan I like."),
			mid = say(A, "Two more! MOVE!"),
			beats = { { at = 15, beat = "quake" }, { at = 35, beat = "apparition", rig = "collector" } },
			checkpoint = true, -- D-140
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
			talk = say(
				B,
				"{squad4}. You've been quiet.",
				D,
				"The number that calls us. I looked it up. It was disconnected in 1911."
			),
			beats = { { at = 35, beat = "apparition", rig = "marta_ghost" } },
			kind = "items",
			title = "Find the three Ember Cores",
			texts = { "The furnace needs fuel hot enough to melt a heart. Ember Cores. Three of them. Find them." },
		},
		{
			id = "stoke",
			music = "hunt",
			beats = { { at = 5, beat = "quake" }, { at = 25, beat = "swarm", n = 6 } },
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
			id = "visit",
			kind = "stalk",
			name = "THE COLLECTOR",
			time = 40,
			reward = 2000,
			checkpoint = true,
			music = "hunt",
			title = "He came himself. SURVIVE",
			texts = { "He's there. He's standing right there. RUN!" },
			talk = say(
				"THE COLLECTOR",
				"I thought I would see my collection before it is finished.",
				A,
				"That's him! Light him up!",
				"THE COLLECTOR",
				"No."
			),
			mid = say("THE COLLECTOR", "Such strong hearts. All four of them."),
			beats = { { at = 1, beat = "blackout" }, { at = 18, beat = "heart" }, { at = 30, beat = "blackout" } },
		},
		{
			id = "cold_core",
			act = "ACT II|STARVE THE ENGINE",
			talk = say(A, "He could have killed us. He didn't.", B, "He's not hunting us. He's keeping us fresh."),
			beats = { { at = 25, beat = "quake" } },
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
			music = "hunt",
			talk = say(C, "If we live, I'm never taking public transport again."),
			mid = say(A, "Here it comes! STAY IN THE CIRCLE!"),
			beats = { { at = 30, beat = "quake" }, { at = 50, beat = "swarm", n = 7 } },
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
			id = "train_scene",
			kind = "cutscene",
			title = "The last train",
			scenes = { "c3_train" },
			texts = {},
		},
		{
			id = "conductor",
			checkpoint = true,
			music = "boss",
			talk = say("THE CONDUCTOR", "TICKETS.", C, "I have a season pass! It's called a SHOTGUN!"),
			mid = say(B, "He's almost down!"),
			beats = { { at = 5, beat = "roar" }, { at = 25, beat = "swarm", n = 7 } },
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
			id = "marta",
			kind = "cutscene",
			title = "The voice on the phone",
			scenes = { "c3_marta" },
			texts = {},
		},
		{
			id = "marta_choice",
			kind = "choice",
			time = 25,
			title = "Marta's last wish",
			music = "sad",
			texts = { "When the Heart burns, I go out with it. Promise me you'll still do it." },
			choice = {
				id = "marta",
				prompt = "If the Heart burns, Marta is gone forever. She is asking you to promise.",
				options = { "PROMISE HER", "FIND ANOTHER WAY" },
				replies = {
					{ who = "MARTA", text = "Thank you. I'm so tired of being awake." },
					{ who = D, text = "No. We're not losing you too. We'll keep one ember. Just one." },
				},
			},
		},
		{
			id = "long_night",
			act = "ACT III|THE LAST HEARTBEAT",
			checkpoint = true,
			music = "dread",
			talk = say(
				A,
				"Last night. One way or the other.",
				B,
				"It's been an honor. All of you.",
				C,
				"Don't. If you make it sound like the end, it's the end."
			),
			beats = {
				{ at = 30, beat = "heart" },
				{ at = 70, beat = "blackout" },
				{ at = 120, beat = "apparition", rig = "marta_ghost" },
			},
			kind = "round",
			round = 14,
			reward = 2000,
			title = "Outlast the long night (reach round 14)",
			texts = { "The Engine is starving. It's calling everything it has left. Live through it." },
		},
		{
			id = "sigils",
			checkpoint = true,
			talk = say(D, "Marta says the well in Hollowmere had the sweetest water. She wanted us to know."),
			beats = { { at = 20, beat = "heart" }, { at = 45, beat = "quake" } },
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
			id = "blast",
			kind = "escape",
			time = 35,
			reward = 2500,
			music = "escape",
			title = "The Engine is blowing up. GET OUT",
			texts = { "It's going to blow! Get away from the furnace!" },
			talk = say(A, "GO GO GO!", C, "WHY IS IT ALWAYS RUNNING?"),
		},
		{
			id = "bound",
			kind = "cutscene",
			title = "The Heartbound",
			scenes = { "c3_bound" },
			texts = {},
		},
		{
			id = "rite",
			checkpoint = true,
			music = "boss",
			talk = say(A, "For Hollowmere.", B, "For Zone-7.", D, "For Marta."),
			kind = "rite",
			title = "Kill the Heartbound",
			texts = {
				"End it. Whatever happens to me. End it.",
			},
		},
		{
			id = "aftermath",
			kind = "cutscene",
			title = "The last heartbeat",
			scenes = { "c3_end", "c3_goodbye" },
			when = { id = "marta", is = 1 },
			texts = {},
		},
		{
			id = "aftermath_ember",
			kind = "cutscene",
			title = "The last heartbeat",
			scenes = { "c3_end", "c3_ember" },
			when = { id = "marta", is = 2 },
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
		"In Hollowmere, somebody put fresh flowers on the well. The bell has not rung since.",
		"The phone still works. Nobody has called it.",
	},
	hook = "This number is no longer in service.",
	alt = {
		id = "marta",
		is = 2,
		epilogue = {
			"The Heart burned in the Ashfall furnace. Almost all of it.",
			"One ember went home in somebody's pocket. It was warm. It kept time with their pulse.",
			"Forty nights later, in a town that never had a church, a bell rang.",
		},
		hook = "Thank you for keeping me. I'm hungry.",
	},
}

local CHAPTER_4: Chapter = {
	number = 4,
	name = "The Last One",
	map = "Hollowmere",
	contact = "WREN",
	blurb = "The Heart is ash. The dead are almost gone. Go home, light the candles, count to zero. The last chapter.",
	xp = 12000,
	sigilGroups = {},
	steps = {
		{
			id = "prologue",
			kind = "cutscene",
			title = "The last two hundred",
			scenes = { "c4_count" },
			texts = {},
		},
		{
			id = "arrival",
			kind = "intro",
			title = "Answer the phone",
			wait = 12,
			texts = {
				"It's Wren. I'm in the bell tower with the radio.",
				"They're counting down. Two hundred and six of them left. In the whole world.",
				"And they're ALL walking here. Last time. Let's finish it.",
			},
		},
		{
			id = "last_horde",
			act = "ACT I|THE LAST TWO HUNDRED",
			music = "hunt",
			talk = say(
				"DIEGO",
				"Two hundred. We used to do two hundred before breakfast.",
				"RUTH",
				"Then let's not be late for it.",
				A,
				"Stay close. Nobody dies on the last night."
			),
			mid = say("WREN", "Radio says forty. FORTY left on the whole planet!"),
			beats = { { at = 30, beat = "roar" }, { at = 60, beat = "swarm", n = 8 } },
			kind = "round",
			round = 5,
			reward = 2500,
			title = "Break the last horde (reach round 5)",
			texts = { "Here they come. Every one that's left." },
		},
		{
			id = "quiet",
			light = "dusk",
			kind = "cutscene",
			title = "Ninety days later",
			scenes = { "c4_quiet" },
			quiet = true,
			texts = {},
		},
		{
			id = "candles",
			light = "dusk",
			act = "ACT II|ZERO",
			checkpoint = true,
			quiet = true,
			music = "sad",
			kind = "memory",
			reward = 1500,
			title = "Light a candle for each of the lost",
			texts = {
				"The radio has said zero for nine days. Come outside. You won't need the gun.",
				"We never buried anybody. We never had time. We have time now.",
			},
			spots = {
				{
					label = "A candle for Elias",
					action = "Light it",
					look = "candle",
					say = say(
						"RUTH",
						"Elias Crane. Thirty years he rang that bell, so nobody would hear it ring by itself."
					),
				},
				{
					label = "A candle for Doctor Vask",
					action = "Light it",
					look = "candle",
					say = say(
						"DIEGO",
						"Vask. He fed people to a machine. Light it anyway. That's the difference between him and us."
					),
				},
				{
					label = "A candle for Marta",
					action = "Light it",
					look = "candle",
					say = say(
						"WREN",
						"Marta. She stayed on the line for a hundred years so that somebody would pick up."
					),
				},
				{
					label = "A candle for the last train",
					action = "Light it",
					look = "candle",
					say = say(
						"RUTH",
						"Everybody on that train. We never learned their names. So we'll just say: we saw you."
					),
				},
				{
					label = "A candle for the first one",
					action = "Light it",
					look = "candle",
					say = say(A, "And the first one I ever shot. I looked at the face. I still see the face."),
				},
			},
		},
		{
			id = "supper",
			light = "dusk",
			quiet = true,
			music = "calm",
			kind = "memory",
			reward = 1500,
			title = "Bring something to the last supper",
			texts = { "Diego's making dinner. He says everyone brings one thing. He's very serious about it." },
			spots = {
				{
					label = "The last can of peaches",
					action = "Take it",
					look = "can",
					say = say(
						"DIEGO",
						"PEACHES! The last can in the valley! I would have died for that can. I nearly did. Twice."
					),
				},
				{
					label = "Ruth's radio",
					action = "Take it",
					look = "radio",
					say = say("RUTH", "It only plays one song now. Leave it on. I like the song."),
				},
				{
					label = "Wren's map",
					action = "Take it",
					look = "map",
					say = say(
						"WREN",
						"Four hundred miles to the sea. I drew the line myself. There's nothing in the way any more."
					),
				},
			},
		},
		{
			id = "after_choice",
			light = "dusk",
			quiet = true,
			kind = "choice",
			time = 25,
			title = "What comes after",
			music = "calm",
			texts = {},
			talk = say("WREN", "Hey. When you wake up tomorrow, and there's nothing left to kill. What do you want?"),
			choice = {
				id = "after",
				prompt = "Wren is asking what you want, now that it's over.",
				options = { "TO SEE THE SEA", "TO SLEEP" },
				replies = {
					{ who = "WREN", text = "Then that's where we're going. First light. I'm holding you to it." },
					{ who = "WREN", text = "Then sleep. I'll keep watch. I always keep watch." },
				},
			},
		},
		{
			id = "one_scene",
			light = "dusk",
			quiet = true,
			kind = "cutscene",
			title = "The count",
			scenes = { "c4_one" },
			texts = {},
		},
		{
			id = "last_one",
			act = "ACT III|ONE",
			checkpoint = true,
			quiet = true,
			music = "dread",
			kind = "hunt",
			name = "THE LAST ONE",
			lone = true,
			health = 2,
			reward = 3000,
			title = "Find the last one",
			talk = say(
				"RUTH",
				"One left. On the whole Earth. And it's HERE?",
				"DIEGO",
				"It walked home. They all walk home.",
				"WREN",
				"...Make it quick. Whoever it was, make it quick."
			),
			texts = { "It's close. I can hear it dragging its feet." },
		},
		{
			id = "bite_scene",
			quiet = true,
			kind = "cutscene",
			title = "The last bite on Earth",
			scenes = { "c4_bite" },
			texts = {},
		},
		{
			id = "letters",
			quiet = true,
			turned = "fever",
			music = "sad",
			kind = "memory",
			reward = 1000,
			title = "Say goodbye while you still can",
			texts = {
				"You went quiet. Are you coming to the fire?",
				"Diego saved you the last peach. He's being weird about it. Come on.",
			},
			beats = {
				{ at = 8, beat = "heart" },
				{ at = 22, beat = "whisper", text = "HUNGRY" },
				{ at = 40, beat = "heart" },
				{ at = 55, beat = "blackout" },
			},
			spots = {
				{
					label = "A letter to Diego",
					action = "Write it",
					look = "letter",
					say = say(A, "Diego. Open the diner. Put peaches on the menu. Keep me the corner table."),
				},
				{
					label = "A letter to Ruth",
					action = "Write it",
					look = "letter",
					say = say(
						A,
						"Ruth. When the children ask what the monsters were, tell them the truth. They were people first."
					),
				},
				{
					label = "A letter to Wren",
					action = "Write it",
					look = "letter",
					say = say(
						A,
						"Wren. Go and see the sea. And if I'm the one standing in your way... you know what to do. I forgive you already."
					),
				},
			},
		},
		{
			id = "turn_scene",
			quiet = true,
			kind = "cutscene",
			title = "The letters",
			scenes = { "c4_turn" },
			texts = {},
		},
		{
			id = "husk",
			act = "ACT IV|WHAT YOU BECAME",
			quiet = true,
			turned = "husk",
			music = "dread",
			checkpoint = true, -- D-140
			kind = "turned",
			fight = "husk",
			title = "FEED",
			talk = say(
				"DIEGO",
				"Put your hands down. Please. Put your hands down, buddy.",
				"RUTH",
				"I can't. I can't shoot them. I CAN'T.",
				"(INSIDE)",
				"Run. All of you. Please, please run."
			),
			texts = {},
		},
		{
			id = "rise_scene",
			quiet = true,
			kind = "cutscene",
			title = "The last heart",
			scenes = { "c4_rise" },
			texts = {},
		},
		{
			id = "boss",
			act = "ACT V|THE LAST HEART",
			quiet = true,
			turned = "boss",
			music = "boss",
			checkpoint = true, -- D-140
			kind = "turned",
			fight = "boss",
			title = "KILL EVERYTHING THAT IS LEFT",
			talk = say("WREN", "Everyone who can hold a gun. Everyone. This is the last one. I'm so sorry. FIRE!"),
			texts = {},
		},
		{
			id = "last_choice",
			quiet = true,
			turned = "boss",
			music = "sad",
			kind = "choice",
			time = 25,
			title = "Your name",
			texts = {},
			talk = say("WREN", "I know you're in there. I read the letter. I read it every night."),
			choice = {
				id = "last",
				prompt = "Wren is standing in front of you. She is shaking. Under all of it, you can still hear your own name.",
				options = { "LET HER", "FIGHT IT" },
				replies = {
					{ who = "WREN", text = "...There you are. There you are." },
					{ who = "WREN", text = "No. No, no. Come back. COME BACK!" },
				},
			},
		},
		{
			id = "mercy_scene",
			quiet = true,
			kind = "cutscene",
			title = "The last shot",
			scenes = { "c4_mercy", "c4_sea" },
			when = { id = "last", is = 1 },
			texts = {},
		},
		{
			id = "fight_scene",
			quiet = true,
			kind = "cutscene",
			title = "The last shot",
			scenes = { "c4_fight", "c4_sea" },
			when = { id = "last", is = 2 },
			texts = {},
		},
		{
			id = "ending",
			light = "dawn",
			quiet = true,
			music = "hope",
			kind = "ending",
			title = "Zero",
			texts = {},
		},
	},
	epilogue = {
		"The last dead thing on Earth fell at first light, in the village where the first one rose.",
		"There are eleven children in the valley. They know what the monsters were. They were people first.",
		"There is a diner by the sea called Diego's. It serves peaches. The corner table is always empty, and always set.",
	},
	hook = "Tonight's count is zero. Goodnight, wherever you are. -W",
}

local StoryConfig = {
	ATTRIBUTE = "StoryChapter", -- ReplicatedStorage attribute: chapter number while STORY mode runs (nil = not story)
	FINAL_ATTRIBUTE = "StoryFinalRound", -- ReplicatedStorage attribute: the round the Abbot comes (set by the rite step)
	FOLDER = "Story", -- ReplicatedStorage folder: attributes Step (index), StepId, Title, Progress, Done; RemoteEvent Event
	DONE_PREFIX = "StoryDone_", -- profile flag per chapter
	MODE_ID = "story", -- MapSelect.Choose 3rd argument
	OBJECTIVE_PRIORITY = -1, -- the story target goes before every other phone objective
	CHAPTERS = { CHAPTER_1, CHAPTER_2, CHAPTER_3, CHAPTER_4 } :: { Chapter },
	TERMINAL_CAP = 24, -- hold / hunt extra zombies stop while this many are alive
	CARRY_SPEED = 0.7, -- carrier walk speed multiplier
	SQUAD_XP = 0.15, -- chapter XP bonus per extra player (co-op)
	CHOICE_REMOTE = "Choice", -- C->S (option 1 or 2)
	ESCAPE_RADIUS = 16, -- studs round the exit that count as out
	ESCAPE_SPEED = 11, -- studs a second assumed when a longer way out needs more time
	STALK_HEALTH = 4000, -- health multiplier: far too strong to kill
	FRESH_ATTRIBUTE = "StoryFresh", -- D-140 ReplicatedStorage: true = start over, ignore the save
	HOST_ATTRIBUTE = "StoryHost", -- D-140 ReplicatedStorage: user id of whoever picked the chapter
	RESUME_BLOOD = 1500, -- Blood each player gets when the squad resumes from a checkpoint, plus ...
	RESUME_PER_ROUND = 400, -- ... this per round reached
	RESUME_MAX = 8000,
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

-- D-139: chapters open one after another. `done(n)` = has this player finished chapter n?
function Logic.unlocked(n: number, done: (number) -> boolean): boolean
	return n == 1 or (StoryConfig.CHAPTERS[n] ~= nil and done(n - 1))
end

-- D-139: the chapter a player may really play when they ask for `n`: n, or the highest one open to them.
function Logic.allowed(n: number, done: (number) -> boolean): number
	local best = 1
	for i = 1, #StoryConfig.CHAPTERS do
		if Logic.unlocked(i, done) then
			best = i
		else
			break
		end
	end
	return if n <= best then n else best
end

-- D-139: the `done` test for a player (Life_Story<n>, saved profile). The owner has every chapter open (D-111).
function Logic.doneFor(player: any): (number) -> boolean
	return function(n: number): boolean
		local v = player:GetAttribute("Life_Story" .. n)
		return player:GetAttribute("IsOwner") == true or (type(v) == "number" and v >= 1)
	end
end

-- D-139: the id of a chapter in a list of maps (two chapters can share a map): "Hollowmere" or "Hollowmere#4".
-- D-140: `fresh` = ignore the saved progress, from the beginning: "Hollowmere#4n".
function Logic.mapKey(n: number, fresh: boolean?): string
	local c = StoryConfig.CHAPTERS[n]
	if fresh then
		return c.map .. "#" .. n .. "n"
	end
	return if Logic.chapterFor(c.map, StoryConfig.MODE_ID, nil) == n then c.map else c.map .. "#" .. n
end

-- The other way: (map id, chapter or nil, start over?).
function Logic.splitKey(key: string): (string, number?, boolean)
	local map, n, fresh = string.match(key, "^(.-)#(%d+)(n?)$")
	if map and n then
		return map, tonumber(n), fresh == "n"
	end
	return key, nil, false
end

-- D-140 save points: where a squad stopped, as one whole number for the saved profile (Save<n>):
-- step + 100 x round + 100000 x choices (3 values each: 0 not made, 1, 2, in step order).
function Logic.packSave(c: Chapter, step: number, round: number, choices: { [string]: number }): number
	local bits, place = 0, 1
	for _, s in c.steps do
		local ch = s.choice
		if ch then
			bits += math.clamp(choices[ch.id] or 0, 0, 2) * place
			place *= 3
		end
	end
	return step + 100 * math.clamp(math.floor(round), 1, 999) + 100000 * bits
end

-- nil when there is nothing to resume (no save, or the chapter has changed since).
function Logic.unpackSave(c: Chapter, value: any): (number?, number, { [string]: number })
	local choices: { [string]: number } = {}
	if type(value) ~= "number" or value ~= value or value < 1 then
		return nil, 1, choices
	end
	local v = math.floor(value)
	local step, round, bits = v % 100, math.floor(v / 100) % 1000, math.floor(v / 100000)
	local s = c.steps[step]
	if s == nil or not s.checkpoint or step <= 1 then
		return nil, 1, choices
	end
	for _, st in c.steps do
		local ch = st.choice
		if ch then
			local pick = bits % 3
			if pick > 0 then
				choices[ch.id] = pick
			end
			bits = math.floor(bits / 3)
		end
	end
	return step, math.max(1, round), choices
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

-- D-130: should this step be played, given the choices made so far ({ [choice id] = option })? A choice nobody made
-- counts as option 1.
function Logic.plays(step: Step, choices: { [string]: number }): boolean
	local w = step.when
	return w == nil or (choices[w.id] or 1) == w.is
end

-- The step a wiped squad resumes at: the last checkpoint at or before step `i` (1 = the start of the chapter).
function Logic.resumeAt(c: Chapter, i: number): number
	for k = math.min(i, #c.steps), 1, -1 do
		if c.steps[k].checkpoint then
			return k
		end
	end
	return 1
end

-- Blood for every player on a resume.
function Logic.resumeBlood(round: number): number
	return math.min(
		StoryConfig.RESUME_MAX,
		StoryConfig.RESUME_BLOOD + StoryConfig.RESUME_PER_ROUND * math.max(0, math.floor(round))
	)
end

-- The winning option of a vote (votes = option per voter): most votes; a tie or no vote gives `tie` (1 or 2).
function Logic.voteWinner(votes: { number }, tie: number): number
	local n = { 0, 0 }
	for _, v in votes do
		if v == 1 or v == 2 then
			n[v] += 1
		end
	end
	return if n[1] > n[2] then 1 elseif n[2] > n[1] then 2 else tie
end

-- Seconds to get out: the step's time, more when the exit is far.
function Logic.escapeTime(base: number, dist: number): number
	return math.max(base, math.ceil(dist / StoryConfig.ESCAPE_SPEED) + 12)
end

-- How long a spoken line stays up.
function Logic.lineTime(text: string): number
	return math.clamp(1.2 + #text * 0.055, 2.2, 6)
end

-- The epilogue and last text for the choices made.
function Logic.epilogue(c: Chapter, choices: { [string]: number }): ({ string }, string)
	local a = c.alt
	if a and (choices[a.id] or 1) == a.is then
		return a.epilogue, a.hook
	end
	return c.epilogue, c.hook
end

StoryConfig.logic = table.freeze(Logic)
return StoryConfig
