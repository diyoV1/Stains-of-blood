--!strict
-- CutsceneConfig (D-128, owner 2026-12-07: "cut scenes ... how everything started ... animation, subtitles and characters
-- ... a really good story ... play it with your friends"). In-engine 3D cutscenes for STORY mode.
--   * A scene happens on a SET (built by the client far above the map, CutsceneSets) with ACTORS (part-built characters,
--     ActorRig; "squad1".."squad4" are the players' own avatars, so a party sees itself in the story).
--   * SHOTS move the camera from -> to (positions relative to the set origin); ACTS move / pose actors; LINES are
--     subtitles (who = speaker, "" = narration, "{squad1}" = that player's name); FX are fades, flashes, shakes, the
--     bell, heartbeats, title cards.
--   * The server (CutsceneService) only says which scenes play and when they started (server time); everyone watches
--     in sync; a majority vote skips.
-- All story text, characters and places are our own. Pure data + rules (Lune-tested), no Roblox APIs.

export type V3 = { number }
export type Cam = { pos: V3, look: V3 }
export type Shot = { t: number, d: number, from: Cam, to: Cam, fov: number? }
export type Line = { t: number, d: number, who: string, text: string }
export type Act = {
	t: number,
	a: string, -- actor id
	act: string, -- walk | pose | glow | show | hide | face
	to: V3?, -- walk target (set space)
	d: number?, -- walk time
	pose: string?, -- idle | kneel | raise | hold | aim | point | cower | zombie | fall | sit | phone | cheer
	yaw: number?, -- face: degrees (0 = looking -Z)
}
export type Fx = { t: number, fx: string, d: number?, text: string? }
export type ActorDef = { id: string, rig: string, at: V3, yaw: number?, pose: string?, hidden: boolean?, prop: string? }
export type Scene = {
	id: string,
	set: string,
	duration: number,
	actors: { ActorDef },
	shots: { Shot },
	acts: { Act },
	lines: { Line },
	fx: { Fx },
}
export type Rig = {
	name: string,
	skin: { number },
	shirt: { number },
	pants: { number },
	scale: number?,
	robe: boolean?,
	hood: boolean?,
	coat: { number }?,
	hat: { number }?,
	mask: boolean?,
	hair: { number }?,
	eyes: { number }?, -- glowing eye colour
	glasses: boolean?,
	prop: boolean?, -- not a person: a single glowing object (heart, train, screen)
}

local CutsceneConfig = {
	FOLDER = "Cutscene", -- ReplicatedStorage folder: attributes Queue ("a,b,c"), StartAt (server time), Votes, Need
	SKIP_REMOTE = "Skip", -- C->S, no arguments
	ATTRIBUTE_IN = "InCutscene", -- Player attribute while a scene plays
	STAGE = { 0, 2600, 0 } :: V3, -- the sets are built here, far above every map
	GAP = 0.4, -- s of black between two scenes of one queue
	FIRST_DELAY = 1.5, -- s from the server's start to the first frame (clients build the set meanwhile)
}

local SKIN = { 214, 170, 140 }
local PALE = { 190, 176, 160 }
local DEAD = { 120, 128, 110 }

CutsceneConfig.RIGS = {
	abbot = {
		name = "Abbot Vey",
		skin = PALE,
		shirt = { 110, 14, 18 },
		pants = { 60, 8, 10 },
		robe = true,
		hood = true,
		scale = 1.05,
	},
	abbot_risen = {
		name = "The Blood Abbot",
		skin = { 90, 20, 20 },
		shirt = { 70, 6, 8 },
		pants = { 40, 4, 6 },
		robe = true,
		hood = true,
		scale = 1.6,
		eyes = { 255, 40, 30 },
	},
	monk = { name = "Monk", skin = SKIN, shirt = { 84, 62, 44 }, pants = { 60, 44, 32 }, robe = true, hood = true },
	sexton_young = {
		name = "Elias",
		skin = SKIN,
		shirt = { 70, 70, 74 },
		pants = { 40, 36, 34 },
		hair = { 60, 40, 24 },
		scale = 0.9,
	},
	sexton = {
		name = "Elias Crane",
		skin = PALE,
		shirt = { 60, 60, 62 },
		pants = { 34, 32, 30 },
		coat = { 44, 42, 40 },
		hair = { 200, 200, 196 },
	},
	villager = {
		name = "Villager",
		skin = SKIN,
		shirt = { 150, 130, 100 },
		pants = { 70, 60, 50 },
		hair = { 70, 50, 30 },
	},
	villager_b = {
		name = "Villager",
		skin = SKIN,
		shirt = { 90, 60, 70 },
		pants = { 50, 40, 40 },
		hat = { 50, 40, 30 },
	},
	turned = {
		name = "Turned",
		skin = DEAD,
		shirt = { 80, 70, 60 },
		pants = { 50, 44, 40 },
		eyes = { 255, 50, 40 },
	},
	vask = {
		name = "Dr. Vask",
		skin = SKIN,
		shirt = { 120, 140, 160 },
		pants = { 50, 50, 60 },
		coat = { 235, 235, 230 },
		hair = { 30, 24, 20 },
		glasses = true,
	},
	vask_old = {
		name = "Dr. Vask",
		skin = { 150, 160, 140 },
		shirt = { 120, 140, 160 },
		pants = { 50, 50, 60 },
		coat = { 200, 205, 190 },
		hair = { 220, 220, 220 },
		glasses = true,
		eyes = { 140, 255, 90 },
	},
	scientist = {
		name = "Scientist",
		skin = SKIN,
		shirt = { 90, 110, 90 },
		pants = { 40, 40, 44 },
		coat = { 230, 230, 226 },
		glasses = true,
	},
	collector = {
		name = "The Collector",
		skin = { 240, 236, 228 },
		shirt = { 20, 18, 22 },
		pants = { 14, 12, 16 },
		coat = { 16, 14, 18 },
		hat = { 12, 10, 14 },
		mask = true,
		scale = 1.15,
	},
	collector_bound = {
		name = "The Heartbound",
		skin = { 240, 236, 228 },
		shirt = { 120, 10, 14 },
		pants = { 40, 4, 6 },
		coat = { 60, 4, 8 },
		mask = true,
		scale = 1.7,
		eyes = { 255, 30, 30 },
	},
	survivor = {
		name = "Survivor",
		skin = SKIN,
		shirt = { 70, 80, 60 },
		pants = { 40, 44, 36 },
		hair = { 40, 30, 20 },
	},
	heart = { name = "Heart", skin = { 200, 10, 16 }, shirt = { 255, 30, 30 }, pants = { 0, 0, 0 }, prop = true },
	heart_half = { name = "Half", skin = { 170, 10, 14 }, shirt = { 255, 40, 30 }, pants = { 0, 0, 0 }, prop = true },
	screen = { name = "Screen", skin = { 20, 30, 24 }, shirt = { 120, 255, 140 }, pants = { 0, 0, 0 }, prop = true },
	train = { name = "Train", skin = { 40, 38, 36 }, shirt = { 255, 200, 120 }, pants = { 0, 0, 0 }, prop = true },
} :: { [string]: Rig }

-- Sets the client knows how to build (CutsceneSets), with their lighting.
CutsceneConfig.SETS = {
	village = { clock = 0.5, ambient = { 40, 46, 70 }, fog = { 40, 46, 64 }, fogEnd = 260 },
	ossuary = { clock = 0, ambient = { 30, 16, 14 }, fog = { 10, 4, 4 }, fogEnd = 120 },
	road = { clock = 23, ambient = { 30, 34, 50 }, fog = { 22, 24, 34 }, fogEnd = 220 },
	lab = { clock = 12, ambient = { 70, 80, 76 }, fog = { 20, 26, 24 }, fogEnd = 300 },
	gate = { clock = 22, ambient = { 36, 44, 40 }, fog = { 30, 40, 34 }, fogEnd = 280 },
	pit = { clock = 0, ambient = { 60, 10, 10 }, fog = { 30, 4, 4 }, fogEnd = 160 },
	core = { clock = 0, ambient = { 24, 50, 30 }, fog = { 8, 20, 10 }, fogEnd = 160 },
	depot = { clock = 18.2, ambient = { 90, 40, 30 }, fog = { 120, 40, 24 }, fogEnd = 360 },
	foundry = { clock = 0, ambient = { 80, 36, 20 }, fog = { 50, 16, 8 }, fogEnd = 200 },
	dawn = { clock = 6.3, ambient = { 140, 110, 100 }, fog = { 230, 170, 130 }, fogEnd = 500 },
} :: { [string]: { clock: number, ambient: { number }, fog: { number }, fogEnd: number } }

local function cam(px: number, py: number, pz: number, lx: number, ly: number, lz: number): Cam
	return { pos = { px, py, pz }, look = { lx, ly, lz } }
end

local SQUAD: { ActorDef } = {
	{ id = "squad1", rig = "squad", at = { -6, 0, 2 } },
	{ id = "squad2", rig = "squad", at = { -2, 0, 4 } },
	{ id = "squad3", rig = "squad", at = { 2, 0, 4 } },
	{ id = "squad4", rig = "squad", at = { 6, 0, 2 } },
}
local function squadAt(points: { V3 }, yaw: number?, pose: string?): { ActorDef }
	local out = {}
	for i, s in SQUAD do
		table.insert(out, { id = s.id, rig = "squad", at = points[i] or s.at, yaw = yaw, pose = pose } :: ActorDef)
	end
	return out
end
local function join(a: { ActorDef }, b: { ActorDef }): { ActorDef }
	local out = table.clone(a)
	for _, v in b do
		table.insert(out, v)
	end
	return out
end

CutsceneConfig.SCENES = {
	------------------------------------------------------------------------------------------------ PROLOGUE (1911)
	p1_village = {
		id = "p1_village",
		set = "village",
		duration = 24,
		actors = {
			{ id = "marta", rig = "villager", at = { -4, 0, 6 }, yaw = 160 },
			{ id = "jonas", rig = "villager_b", at = { 2, 0, 8 }, yaw = 200 },
			{ id = "monk1", rig = "monk", at = { -5, 0, -14 } },
			{ id = "monk2", rig = "monk", at = { -1, 0, -12 } },
			{ id = "monk3", rig = "monk", at = { 3, 0, -15 } },
		},
		shots = {
			{ t = 0, d = 7, from = cam(0, 30, 70, 0, 12, -30), to = cam(0, 22, 48, 0, 12, -30) },
			{ t = 7, d = 6, from = cam(-14, 6, -2, 0, 7, -28), to = cam(-10, 5, -10, 0, 7, -28) },
			{ t = 13, d = 6, from = cam(5, 4, 18, -1, 4, 6), to = cam(3, 4, 14, -1, 4, 6) },
			{ t = 19, d = 5, from = cam(4, 2, -16, 12, 34, -36), to = cam(6, 2, -18, 12, 34, -36), fov = 60 },
		},
		acts = {
			{ t = 7, a = "monk1", act = "walk", to = { -2, 0, -29 }, d = 5 },
			{ t = 7.4, a = "monk2", act = "walk", to = { 0, 0, -29 }, d = 5 },
			{ t = 7.8, a = "monk3", act = "walk", to = { 2, 0, -29 }, d = 5 },
			{ t = 12.5, a = "monk1", act = "hide" },
			{ t = 12.8, a = "monk2", act = "hide" },
			{ t = 13, a = "monk3", act = "hide" },
			{ t = 15, a = "jonas", act = "pose", pose = "point" },
			{ t = 19, a = "marta", act = "pose", pose = "cower" },
		},
		lines = {
			{ t = 1, d = 2.4, who = "", text = "Hollowmere. 1911." },
			{
				t = 3.6,
				d = 3.4,
				who = "",
				text = "A village that rang its bell for weddings, for funerals... and for nothing else.",
			},
			{
				t = 7.4,
				d = 5.4,
				who = "",
				text = "For forty years the monks of the Choir of the Hollow Bell had been digging under their chapel.",
			},
			{ t = 13.3, d = 2.8, who = "MARTA", text = "They're down there again. Every night now." },
			{ t = 16.2, d = 2.6, who = "OLD JONAS", text = "Let them dig, Marta. Bones don't bite." },
			{ t = 19.4, d = 4, who = "", text = "But that night, something under the hill had a pulse." },
		},
		fx = {
			{ t = 0, fx = "fade_in", d = 1.5 },
			{ t = 20.5, fx = "heart" },
			{ t = 21.8, fx = "heart" },
			{ t = 22.8, fx = "fade_out", d = 1.2 },
		},
	},
	p1_ossuary = {
		id = "p1_ossuary",
		set = "ossuary",
		duration = 32,
		actors = {
			{ id = "abbot", rig = "abbot", at = { 0, 0, -11 } },
			{ id = "tomas", rig = "monk", at = { -5, 0, -9 }, yaw = -20, pose = "kneel" },
			{ id = "monk2", rig = "monk", at = { 5, 0, -9 }, yaw = 20, pose = "kneel" },
			{ id = "monk3", rig = "monk", at = { -2, 0, -5 }, pose = "kneel" },
			{ id = "monk4", rig = "monk", at = { 3, 0, -4 }, pose = "kneel" },
			{ id = "elias", rig = "sexton_young", at = { 7, 2, 5 }, yaw = 20, prop = "lantern" },
			{ id = "heart", rig = "heart", at = { 0, 3.4, -18 }, hidden = true },
			{ id = "half", rig = "heart_half", at = { 0, 5.5, -15.5 }, hidden = true },
		},
		shots = {
			{ t = 0, d = 7, from = cam(0, 10, 8, 0, 2, -16), to = cam(0, 8, 2, 0, 2, -16) },
			{ t = 7, d = 6, from = cam(3.5, 5, -11, 0, 3.5, -18), to = cam(2.5, 4.6, -13, 0, 3.5, -18), fov = 55 },
			{ t = 13, d = 7, from = cam(-4, 2, -9, 0, 5, -16), to = cam(-3, 2.6, -10.5, 0, 5, -16) },
			{ t = 20, d = 5, from = cam(3, 5, -1, 7, 4.5, 5), to = cam(4, 5, 0.5, 7, 4.5, 5), fov = 50 },
			{ t = 25, d = 7, from = cam(0, 12, 6, 0, 3, -16), to = cam(0, 14, 10, 0, 3, -16) },
		},
		acts = {
			{ t = 1, a = "abbot", act = "pose", pose = "raise" },
			{ t = 7, a = "abbot", act = "walk", to = { 0, 0, -15.5 }, d = 2 },
			{ t = 8.8, a = "heart", act = "show" },
			{ t = 9.5, a = "tomas", act = "pose", pose = "point" },
			{ t = 13, a = "abbot", act = "pose", pose = "hold" },
			{ t = 13.2, a = "heart", act = "walk", to = { 0, 5.5, -14.4 }, d = 1.6 },
			{ t = 20.2, a = "elias", act = "pose", pose = "cower" },
			{ t = 25.3, a = "heart", act = "walk", to = { 0, 5.5, -14.4 }, d = 0.1 },
			{ t = 25.3, a = "half", act = "show" },
			{ t = 25.4, a = "half", act = "walk", to = { 40, 30, -80 }, d = 1.4 },
			{ t = 25.4, a = "abbot", act = "glow" },
			{ t = 26.5, a = "tomas", act = "glow" },
			{ t = 26.6, a = "monk2", act = "glow" },
			{ t = 26.8, a = "monk3", act = "glow" },
			{ t = 27, a = "monk4", act = "glow" },
			{ t = 27.4, a = "tomas", act = "pose", pose = "zombie" },
			{ t = 27.6, a = "monk3", act = "pose", pose = "zombie" },
		},
		lines = {
			{ t = 1, d = 3, who = "ABBOT VEY", text = "Forty years, brothers. Forty years of bones and dust." },
			{ t = 4.2, d = 2.6, who = "ABBOT VEY", text = "And tonight the saints finally answer." },
			{ t = 9.6, d = 3.2, who = "BROTHER TOMAS", text = "Father... it's beating." },
			{ t = 14, d = 3.4, who = "ABBOT VEY", text = "The saints did not give us bones. They gave us a door." },
			{ t = 17.5, d = 2.4, who = "ABBOT VEY", text = "And a door wants to be opened." },
			{ t = 20.5, d = 4, who = "ELIAS", text = "(whispering) Father Vey... don't. Please." },
			{
				t = 26,
				d = 3,
				who = "",
				text = "The Heart split in two. One half stayed in the Abbot's hands.",
			},
			{
				t = 29,
				d = 2.8,
				who = "",
				text = "The other half fell somewhere far to the east... and waited.",
			},
		},
		fx = {
			{ t = 0, fx = "fade_in", d = 1.2 },
			{ t = 9, fx = "heart" },
			{ t = 10.4, fx = "heart" },
			{ t = 11.6, fx = "heart" },
			{ t = 25.2, fx = "flash" },
			{ t = 25.2, fx = "shake", d = 1.5 },
			{ t = 30.8, fx = "fade_out", d = 1.2 },
		},
	},
	p1_turning = {
		id = "p1_turning",
		set = "village",
		duration = 21,
		actors = {
			{ id = "marta", rig = "villager", at = { -4, 0, 6 }, yaw = 160 },
			{ id = "jonas", rig = "villager_b", at = { 2, 0, 8 }, yaw = 200 },
			{ id = "dead1", rig = "turned", at = { -10, 0, -6 }, pose = "zombie" },
			{ id = "dead2", rig = "turned", at = { 9, 0, -4 }, pose = "zombie" },
			{ id = "elias", rig = "sexton_young", at = { 8, 0, -26 }, yaw = 150 },
		},
		shots = {
			{ t = 0, d = 6, from = cam(26, 28, -14, 12, 34, -36), to = cam(22, 31, -20, 12, 34, -36) },
			{ t = 6, d = 7, from = cam(0, 4, 22, 0, 3, 4), to = cam(0, 4, 17, 0, 3, 4) },
			{ t = 13, d = 8, from = cam(-12, 3, -10, 6, 3, -22), to = cam(-14, 3.5, 2, 2, 3, -10) },
		},
		acts = {
			{ t = 7.5, a = "jonas", act = "glow" },
			{ t = 8.4, a = "jonas", act = "pose", pose = "zombie" },
			{ t = 8.6, a = "jonas", act = "face", yaw = 140 },
			{ t = 9, a = "dead1", act = "walk", to = { -5, 0, 2 }, d = 5 },
			{ t = 9, a = "dead2", act = "walk", to = { 3, 0, 3 }, d = 5 },
			{ t = 10.5, a = "marta", act = "pose", pose = "cower" },
			{ t = 13, a = "elias", act = "walk", to = { -8, 0, 4 }, d = 6.5 },
		},
		lines = {
			{ t = 1, d = 4, who = "ABBOT VEY", text = "Ring it! Ring it until the dead remember our names!" },
			{
				t = 6.5,
				d = 3.6,
				who = "",
				text = "Every stroke of the bell woke someone buried under Hollowmere.",
			},
			{ t = 10.3, d = 2.6, who = "MARTA", text = "Jonas? Jonas, what's wrong with your eyes?" },
			{ t = 13.5, d = 3.4, who = "ELIAS", text = "I rang it. God forgive me, I rang it for him." },
		},
		fx = {
			{ t = 0, fx = "fade_in", d = 1 },
			{ t = 1.2, fx = "bell" },
			{ t = 3.6, fx = "bell" },
			{ t = 6.2, fx = "bell" },
			{ t = 1.2, fx = "shake", d = 0.8 },
			{ t = 3.6, fx = "shake", d = 0.8 },
			{ t = 16.8, fx = "title", d = 3.6, text = "PROLOGUE|THE FIRST BELL" },
			{ t = 19.8, fx = "fade_out", d = 1.2 },
		},
	},
	------------------------------------------------------------------------------------------------ CHAPTER 1
	c1_road = {
		id = "c1_road",
		set = "road",
		duration = 26,
		actors = join(squadAt({ { -5, 0, 1 }, { -6, 0, 5 }, { -2, 0, 7 }, { 0, 0, 9 } }, 0), {
			{ id = "phone", rig = "screen", at = { 4, 3.3, -4.4 } },
			{ id = "dead1", rig = "turned", at = { -6, 0, -60 }, pose = "zombie" },
			{ id = "dead2", rig = "turned", at = { 4, 0, -66 }, pose = "zombie" },
			{ id = "dead3", rig = "turned", at = { 10, 0, -58 }, pose = "zombie" },
		}),
		shots = {
			{ t = 0, d = 6, from = cam(-16, 7, 28, 2, 2, 0), to = cam(-12, 5, 20, 2, 2, 0) },
			{ t = 6, d = 6, from = cam(-1, 5, -12, -4, 3, 3), to = cam(-2, 4.5, -9, -4, 3, 3), fov = 55 },
			{ t = 12, d = 6, from = cam(3, 4.2, -1, 4, 3.3, -4.4), to = cam(3.6, 3.9, -2.6, 4, 3.3, -4.4), fov = 45 },
			{ t = 18, d = 8, from = cam(0, 2.5, 12, 0, 4, -60), to = cam(0, 3, 8, 0, 4, -60) },
		},
		acts = {
			{ t = 0.5, a = "squad1", act = "pose", pose = "aim" },
			{ t = 6.2, a = "squad2", act = "pose", pose = "point" },
			{ t = 18, a = "dead1", act = "walk", to = { -4, 0, -30 }, d = 8 },
			{ t = 18, a = "dead2", act = "walk", to = { 2, 0, -34 }, d = 8 },
			{ t = 18, a = "dead3", act = "walk", to = { 7, 0, -28 }, d = 8 },
			{ t = 21.2, a = "squad1", act = "pose", pose = "aim" },
			{ t = 21.4, a = "squad2", act = "pose", pose = "aim" },
			{ t = 21.6, a = "squad3", act = "pose", pose = "aim" },
			{ t = 21.8, a = "squad4", act = "pose", pose = "aim" },
		},
		lines = {
			{ t = 0.8, d = 1.8, who = "", text = "Today." },
			{
				t = 2.7,
				d = 3.3,
				who = "",
				text = "There is a reward for anyone who finds out what happened to Hollowmere. Nobody has ever claimed it.",
			},
			{ t = 6.5, d = 2.8, who = "{squad1}", text = "This is it. Hollowmere's past that hill." },
			{ t = 9.4, d = 2.6, who = "{squad2}", text = "Truck's dead. So is the radio. So is my phone." },
			{ t = 12.8, d = 2.4, who = "{squad3}", text = "...Then whose phone is that?" },
			{
				t = 15.3,
				d = 2.7,
				who = "UNKNOWN NUMBER",
				text = "You came for the reward. Everyone does. Pick up the phone.",
			},
			{ t = 18.5, d = 2.4, who = "{squad4}", text = "Guys. There are people on the road." },
			{ t = 21, d = 2.4, who = "{squad1}", text = "Those aren't people. Weapons up!" },
		},
		fx = {
			{ t = 0, fx = "fade_in", d = 1.5 },
			{ t = 12.4, fx = "ring" },
			{ t = 13.6, fx = "ring" },
			{ t = 22.6, fx = "title", d = 3.2, text = "CHAPTER 1|THE HOLLOW BELL" },
			{ t = 24.8, fx = "fade_out", d = 1.2 },
		},
	},
	c1_end = {
		id = "c1_end",
		set = "pit",
		duration = 31,
		actors = join(squadAt({ { -8, 0, 2 }, { -3, 0, 4 }, { 3, 0, 4 }, { 8, 0, 2 } }, 0), {
			{ id = "abbot", rig = "abbot_risen", at = { 0, 0, -14 }, pose = "fall" },
			{ id = "half", rig = "heart_half", at = { 0, 0.8, -9 } },
			{ id = "elias", rig = "sexton", at = { 18, 0, 12 }, yaw = 230 },
			{ id = "collector", rig = "collector", at = { 0, 0, -24 }, hidden = true },
		}),
		shots = {
			{ t = 0, d = 6, from = cam(0, 12, 22, 0, 2, -10), to = cam(0, 10, 17, 0, 2, -10) },
			{ t = 6, d = 7, from = cam(22, 4, 0, 12, 3, 8), to = cam(18, 4, -3, 6, 3, -2) },
			{ t = 13, d = 6, from = cam(-3, 3, -3, 1.5, 1.5, -9), to = cam(-2, 2.6, -4.5, 1.5, 1.5, -9), fov = 55 },
			{ t = 19, d = 6, from = cam(7, 4, -2, 0, 4, -18), to = cam(5, 4, -4, 0, 4, -18) },
			{ t = 25, d = 6, from = cam(0, 5.5, -4, 0, 5.5, -13), to = cam(0, 5.5, -6.5, 0, 5.5, -13), fov = 50 },
		},
		acts = {
			{ t = 0.2, a = "squad1", act = "pose", pose = "aim" },
			{ t = 6, a = "elias", act = "walk", to = { 2, 0, -7 }, d = 6 },
			{ t = 13, a = "elias", act = "pose", pose = "kneel" },
			{ t = 14.5, a = "half", act = "walk", to = { 2.2, 3.6, -8.2 }, d = 1 },
			{ t = 15, a = "elias", act = "pose", pose = "hold" },
			{ t = 14.2, a = "squad1", act = "pose", pose = "point" },
			{ t = 19.4, a = "collector", act = "show" },
			{ t = 19.5, a = "collector", act = "walk", to = { 0, 0, -12 }, d = 3 },
			{ t = 23.4, a = "elias", act = "hide" },
			{ t = 23.5, a = "half", act = "walk", to = { 0.8, 4.4, -11 }, d = 0.6 },
			{ t = 24, a = "collector", act = "pose", pose = "hold" },
			{ t = 29.6, a = "collector", act = "hide" },
			{ t = 29.6, a = "half", act = "hide" },
		},
		lines = {
			{
				t = 0.6,
				d = 4,
				who = "",
				text = "The Blood Abbot fell. For the first time in a hundred years, the bell went quiet.",
			},
			{
				t = 6.5,
				d = 3.3,
				who = "ELIAS",
				text = "You did it. A hundred years I waited for someone who could kill him.",
			},
			{ t = 10, d = 2.8, who = "ELIAS", text = "He never let go of it. Not even dead." },
			{ t = 14, d = 2, who = "{squad1}", text = "Elias. Put it down." },
			{ t = 16.1, d = 2.8, who = "ELIAS", text = "I rang the bell for him. Now it will ring for me." },
			{ t = 20, d = 2.4, who = "THE COLLECTOR", text = "Mr. Crane. You kept it warm for me." },
			{ t = 22.5, d = 1.6, who = "ELIAS", text = "No! You promised I could keep..." },
			{
				t = 25.3,
				d = 2.6,
				who = "THE COLLECTOR",
				text = "Half a heart. The other half beats under a place called Zone-7.",
			},
			{ t = 28, d = 1.8, who = "THE COLLECTOR", text = "Do try to keep up." },
		},
		fx = {
			{ t = 0, fx = "fade_in", d = 1.5 },
			{ t = 19.2, fx = "flash" },
			{ t = 23.4, fx = "flash" },
			{ t = 23.4, fx = "shake", d = 0.8 },
			{ t = 29.5, fx = "flash" },
			{ t = 29.8, fx = "fade_out", d = 1.2 },
		},
	},
	------------------------------------------------------------------------------------------------ CHAPTER 2
	p2_lab = {
		id = "p2_lab",
		set = "lab",
		duration = 28,
		actors = {
			{ id = "vask", rig = "vask", at = { -10, 0, -2 }, yaw = 30 },
			{ id = "sci1", rig = "scientist", at = { 9, 0, -3 }, yaw = -30 },
			{ id = "sci2", rig = "scientist", at = { 4, 0, -7 }, yaw = -10 },
			{ id = "half", rig = "heart_half", at = { 0, 5, -12 } },
		},
		shots = {
			{ t = 0, d = 7, from = cam(0, 10, 14, 0, 4, -12), to = cam(0, 8, 8, 0, 4, -12) },
			{ t = 7, d = 7, from = cam(-15, 5, 2, -10, 3.5, -2), to = cam(-13, 4.8, -1, -10, 3.5, -2), fov = 55 },
			{ t = 14, d = 6, from = cam(3, 5, -3, 0, 5, -12), to = cam(2, 5, -5.5, 0, 5, -12), fov = 50 },
			{ t = 20, d = 8, from = cam(0, 13, 12, 0, 2, -6), to = cam(0, 15, 16, 0, 2, -6) },
		},
		acts = {
			{ t = 8, a = "vask", act = "pose", pose = "point" },
			{ t = 11, a = "sci1", act = "pose", pose = "cower" },
			{ t = 20.5, a = "sci2", act = "pose", pose = "fall" },
			{ t = 23, a = "sci2", act = "glow" },
			{ t = 23.2, a = "sci2", act = "pose", pose = "zombie" },
			{ t = 23.4, a = "sci2", act = "walk", to = { 8, 0, -1 }, d = 3 },
			{ t = 21, a = "vask", act = "walk", to = { -18, 0, 12 }, d = 5 },
		},
		lines = {
			{ t = 0.6, d = 1.8, who = "", text = "Zone-7. 1986." },
			{
				t = 2.6,
				d = 4,
				who = "",
				text = "They built the reactor on the hill where something red fell out of the sky, seventy-five years before.",
			},
			{
				t = 7.4,
				d = 3.4,
				who = "DR. VASK",
				text = "Readings are climbing again. It beats faster when the reactor runs.",
			},
			{ t = 11, d = 2.8, who = "SCIENTIST", text = "Doctor, the counters... they're going backwards." },
			{
				t = 14.5,
				d = 4,
				who = "DR. VASK",
				text = "It was never a power source. It's half of a heart. And it's waking up.",
			},
			{
				t = 20.8,
				d = 3.8,
				who = "PA SYSTEM",
				text = "Containment breach, sector seven. All staff evacuate. Do not open the doors for...",
			},
			{ t = 24.8, d = 2.4, who = "", text = "Zone-7 was sealed that night. Nobody saw Dr. Vask leave." },
		},
		fx = {
			{ t = 0, fx = "fade_in", d = 1.5 },
			{ t = 14.2, fx = "heart" },
			{ t = 15.4, fx = "heart" },
			{ t = 16.4, fx = "heart" },
			{ t = 20, fx = "alarm", d = 8 },
			{ t = 20.4, fx = "flash" },
			{ t = 26.8, fx = "fade_out", d = 1.2 },
		},
	},
	c2_gate = {
		id = "c2_gate",
		set = "gate",
		duration = 22,
		actors = join(squadAt({ { -5, 0, 26 }, { -2, 0, 29 }, { 2, 0, 28 }, { 5, 0, 26 } }, 0), {
			{ id = "dead1", rig = "turned", at = { -12, 0, -34 }, pose = "zombie" },
			{ id = "dead2", rig = "turned", at = { 6, 0, -38 }, pose = "zombie" },
			{ id = "dead3", rig = "turned", at = { 16, 0, -30 }, pose = "zombie" },
		}),
		shots = {
			{ t = 0, d = 7, from = cam(0, 5, 44, 0, 8, -60), to = cam(0, 4, 32, 0, 8, -60) },
			{ t = 7, d = 7, from = cam(-1, 5, 10, -4, 3.6, 4), to = cam(-1.5, 4.5, 8, -4, 3.6, 4), fov = 50 },
			{ t = 14, d = 8, from = cam(0, 6, 16, 0, 4, -30), to = cam(0, 5, 12, 0, 4, -30) },
		},
		acts = {
			{ t = 0, a = "squad1", act = "walk", to = { -4, 0, 4 }, d = 6.5 },
			{ t = 0, a = "squad2", act = "walk", to = { -1, 0, 7 }, d = 6.5 },
			{ t = 0, a = "squad3", act = "walk", to = { 2, 0, 6 }, d = 6.5 },
			{ t = 0, a = "squad4", act = "walk", to = { 5, 0, 4 }, d = 6.5 },
			{ t = 7, a = "squad1", act = "pose", pose = "phone" },
			{ t = 14, a = "dead1", act = "walk", to = { -10, 0, -12 }, d = 7 },
			{ t = 14, a = "dead2", act = "walk", to = { 5, 0, -12 }, d = 7 },
			{ t = 14, a = "dead3", act = "walk", to = { 14, 0, -12 }, d = 7 },
			{ t = 16, a = "squad3", act = "pose", pose = "aim" },
		},
		lines = {
			{ t = 0.5, d = 1.8, who = "", text = "Now." },
			{
				t = 2.5,
				d = 3.6,
				who = "{squad2}",
				text = "Two halves of a heart. One's gone with him. One's in there.",
			},
			{
				t = 7.5,
				d = 3.2,
				who = "DR. VASK",
				text = "This is Dr. Vask, Zone-7 containment. You have the sexton's phone.",
			},
			{ t = 10.8, d = 2.2, who = "{squad1}", text = "Vask? You were here in '86. You'd be..." },
			{ t = 13, d = 2, who = "DR. VASK", text = "Old. Yes. Come inside. Hurry." },
			{ t = 15, d = 3, who = "{squad3}", text = "She sounds way too calm for someone stuck in a dead reactor." },
		},
		fx = {
			{ t = 0, fx = "fade_in", d = 1.5 },
			{ t = 7.2, fx = "ring" },
			{ t = 18, fx = "title", d = 3.4, text = "CHAPTER 2|THE BEATING CORE" },
			{ t = 20.8, fx = "fade_out", d = 1.2 },
		},
	},
	c2_end = {
		id = "c2_end",
		set = "core",
		duration = 30,
		actors = join(squadAt({ { -8, 0, 0 }, { -5, 0, 3 }, { 0, 0, 4 }, { 5, 0, 2 } }, 0), {
			{ id = "vask", rig = "vask_old", at = { -3, 0, -6 }, pose = "sit", yaw = 160 },
			{ id = "screen", rig = "screen", at = { 10, 6, -19.4 } },
		}),
		shots = {
			{ t = 0, d = 6, from = cam(0, 10, 18, 0, 6, -14), to = cam(0, 9, 14, 0, 6, -14) },
			{ t = 6, d = 8, from = cam(-7, 3, -1, -3, 1.5, -6), to = cam(-6, 3, -2.5, -3, 1.5, -6), fov = 55 },
			{ t = 14, d = 7, from = cam(1, 3.5, -2, -3, 1.6, -6), to = cam(0, 3.2, -3, -3, 1.6, -6), fov = 50 },
			{ t = 21, d = 9, from = cam(3, 6, -6, 10, 6, -19.4), to = cam(5, 6, -10, 10, 6, -19.4), fov = 55 },
		},
		acts = {
			{ t = 6, a = "squad1", act = "walk", to = { -4, 0, -3 }, d = 2.5 },
			{ t = 8.6, a = "squad1", act = "pose", pose = "kneel" },
			{ t = 15, a = "vask", act = "pose", pose = "point" },
			{ t = 20.4, a = "vask", act = "pose", pose = "fall" },
			{ t = 22, a = "squad3", act = "face", yaw = -60 },
			{ t = 22.2, a = "squad4", act = "face", yaw = -40 },
		},
		lines = {
			{
				t = 0.6,
				d = 4.6,
				who = "",
				text = "The Core went quiet. Whatever wore the Abbot's face was gone again.",
			},
			{
				t = 6.5,
				d = 3.4,
				who = "DR. VASK",
				text = "I'm sorry I lied. I needed you angry enough to come down here.",
			},
			{
				t = 10,
				d = 3.6,
				who = "DR. VASK",
				text = "I've been half dead since '86. The heart kept me... like this.",
			},
			{
				t = 14.5,
				d = 3.3,
				who = "DR. VASK",
				text = "He came last winter. White mask. He took the half from my core.",
			},
			{
				t = 17.9,
				d = 2.6,
				who = "DR. VASK",
				text = "Ashfall. The old rail depot. He's putting it back together.",
			},
			{ t = 21.6, d = 2.8, who = "THE COLLECTOR", text = "Doctor Vask. Always so dramatic." },
			{
				t = 24.5,
				d = 3,
				who = "THE COLLECTOR",
				text = "Both halves are mine now. Come to Ashfall, and bring me the last beat.",
			},
			{ t = 27.6, d = 2.2, who = "{squad4}", text = "...The last beat is us. Isn't it." },
		},
		fx = {
			{ t = 0, fx = "fade_in", d = 1.5 },
			{ t = 21, fx = "flash" },
			{ t = 28.8, fx = "fade_out", d = 1.2 },
		},
	},
	------------------------------------------------------------------------------------------------ CHAPTER 3
	c3_depot = {
		id = "c3_depot",
		set = "depot",
		duration = 32,
		actors = join(squadAt({ { -6, 1.5, 3 }, { -2, 1.5, 4 }, { 2, 1.5, 4 }, { 6, 1.5, 3 } }, 0), {
			{ id = "train", rig = "train", at = { -140, 0, -4 } },
			{ id = "collector", rig = "collector", at = { 0, 22, -38 }, yaw = 180 },
			{ id = "engine", rig = "heart", at = { 0, 25, -44 } },
			{ id = "dead1", rig = "turned", at = { -10, 0, -8 }, pose = "fall", hidden = true },
			{ id = "dead2", rig = "turned", at = { 4, 0, -9 }, pose = "fall", hidden = true },
			{ id = "dead3", rig = "turned", at = { 12, 0, -7 }, pose = "fall", hidden = true },
		}),
		shots = {
			{ t = 0, d = 7, from = cam(34, 9, 32, -10, 4, -4), to = cam(26, 7, 24, -10, 4, -4) },
			{ t = 7, d = 7, from = cam(0, 6, 18, 0, 3.5, 2), to = cam(0, 5, 13, 0, 3.5, 2) },
			{ t = 14, d = 8, from = cam(0, 7, -6, 0, 23, -42), to = cam(0, 6, -12, 0, 23, -42), fov = 60 },
			{ t = 22, d = 10, from = cam(15, 5, 12, 0, 3, -6), to = cam(10, 5, 9, 0, 3, -6) },
		},
		acts = {
			{ t = 0, a = "train", act = "walk", to = { -20, 0, -4 }, d = 7 },
			{ t = 7.6, a = "squad1", act = "pose", pose = "aim" },
			{ t = 15, a = "collector", act = "pose", pose = "point" },
			{ t = 22.2, a = "collector", act = "pose", pose = "raise" },
			{ t = 23, a = "dead1", act = "show" },
			{ t = 23.2, a = "dead2", act = "show" },
			{ t = 23.4, a = "dead3", act = "show" },
			{ t = 24, a = "dead1", act = "pose", pose = "zombie" },
			{ t = 24.3, a = "dead2", act = "pose", pose = "zombie" },
			{ t = 24.6, a = "dead3", act = "pose", pose = "zombie" },
			{ t = 25, a = "dead1", act = "walk", to = { -8, 0, -3 }, d = 6 },
			{ t = 25, a = "dead2", act = "walk", to = { 3, 0, -3 }, d = 6 },
			{ t = 25, a = "dead3", act = "walk", to = { 10, 0, -3 }, d = 6 },
			{ t = 25.4, a = "squad2", act = "pose", pose = "aim" },
			{ t = 25.6, a = "squad3", act = "pose", pose = "phone" },
			{ t = 25.8, a = "squad4", act = "pose", pose = "aim" },
		},
		lines = {
			{ t = 0.6, d = 2.2, who = "", text = "Ashfall Depot." },
			{
				t = 3,
				d = 4,
				who = "",
				text = "Every town that ever dug up something it shouldn't have sent it here by rail, to be burned.",
			},
			{ t = 7.5, d = 2.4, who = "{squad1}", text = "Smells like a funeral pyre." },
			{ t = 10, d = 2.6, who = "{squad2}", text = "That's because it is one. Look up." },
			{
				t = 14.5,
				d = 3.8,
				who = "THE COLLECTOR",
				text = "Welcome. You brought me so much already. The Abbot's half. Vask's half.",
			},
			{
				t = 18.4,
				d = 3.4,
				who = "THE COLLECTOR",
				text = "And something neither of them ever had: hunters who refuse to stay dead.",
			},
			{ t = 22.6, d = 2.2, who = "THE COLLECTOR", text = "Feed the Engine, Ashfall." },
			{ t = 25, d = 2, who = "{squad3}", text = "Phone again. Unknown number." },
			{ t = 27, d = 1.8, who = "UNKNOWN NUMBER", text = "Two halves. One heart. End it." },
		},
		fx = {
			{ t = 0, fx = "fade_in", d = 1.5 },
			{ t = 15, fx = "heart" },
			{ t = 16.4, fx = "heart" },
			{ t = 22.4, fx = "flash" },
			{ t = 22.6, fx = "shake", d = 1.4 },
			{ t = 25.2, fx = "ring" },
			{ t = 28.4, fx = "title", d = 3.2, text = "CHAPTER 3|THE LAST HEARTBEAT" },
			{ t = 30.8, fx = "fade_out", d = 1.2 },
		},
	},
	c3_end = {
		id = "c3_end",
		set = "foundry",
		duration = 31,
		actors = join(squadAt({ { -7, 0, 4 }, { -3, 0, 6 }, { 3, 0, 6 }, { 7, 0, 4 } }, 0), {
			{ id = "bound", rig = "collector_bound", at = { 0, 0, -4 }, pose = "fall" },
			{ id = "heart", rig = "heart", at = { 1, 0.9, -1 } },
			{ id = "dead1", rig = "turned", at = { -18, 0, -2 }, pose = "zombie" },
			{ id = "dead2", rig = "turned", at = { 16, 0, 0 }, pose = "zombie" },
			{ id = "dead3", rig = "turned", at = { -12, 0, 14 }, pose = "zombie" },
		}),
		shots = {
			{ t = 0, d = 7, from = cam(0, 10, 18, 0, 2, -6), to = cam(0, 8, 13, 0, 2, -6) },
			{ t = 7, d = 7, from = cam(-4, 3, 3, 1, 1.5, -1), to = cam(-3.5, 2.8, 1.5, 1, 1.5, -1), fov = 55 },
			{ t = 14, d = 8, from = cam(-9, 5, -4, 0, 4, -16), to = cam(-8, 5, -7, 0, 4, -16) },
			{ t = 22, d = 9, from = cam(0, 16, 22, 0, 2, -4), to = cam(0, 19, 28, 0, 2, -4) },
		},
		acts = {
			{ t = 7, a = "squad1", act = "walk", to = { 0, 0, 1 }, d = 2 },
			{ t = 9.2, a = "squad1", act = "pose", pose = "kneel" },
			{ t = 10.4, a = "heart", act = "walk", to = { -0.6, 3.6, 0.2 }, d = 0.8 },
			{ t = 11, a = "squad1", act = "pose", pose = "hold" },
			{ t = 14, a = "squad1", act = "walk", to = { 0, 0, -10 }, d = 3.6 },
			{ t = 14, a = "heart", act = "walk", to = { -0.6, 3.6, -10.8 }, d = 3.6 },
			{ t = 18.2, a = "heart", act = "walk", to = { 0, 3, -17 }, d = 1 },
			{ t = 18.2, a = "squad1", act = "pose", pose = "point" },
			{ t = 19.3, a = "heart", act = "hide" },
			{ t = 22.4, a = "dead1", act = "pose", pose = "fall" },
			{ t = 22.6, a = "dead2", act = "pose", pose = "fall" },
			{ t = 22.8, a = "dead3", act = "pose", pose = "fall" },
			{ t = 24, a = "squad2", act = "pose", pose = "cheer" },
			{ t = 24.3, a = "squad3", act = "pose", pose = "cheer" },
		},
		lines = {
			{
				t = 0.6,
				d = 4,
				who = "",
				text = "The Collector burned like paper. The Heart did not.",
			},
			{
				t = 7.5,
				d = 3.4,
				who = "THE COLLECTOR",
				text = "(dying) Wait... hold it. Just once. Then you'll understand.",
			},
			{ t = 11.4, d = 2.4, who = "{squad1}", text = "Yeah. I understand." },
			{ t = 14.5, d = 3.4, who = "THE COLLECTOR", text = "No... NO! A thousand years it waited for me!" },
			{
				t = 19.6,
				d = 3.6,
				who = "",
				text = "It screamed when it burned. Every dead thing in Ashfall fell down at the same moment.",
			},
			{ t = 23.4, d = 2.2, who = "{squad2}", text = "Is it... over?" },
			{ t = 25.8, d = 2.8, who = "{squad4}", text = "Listen. No heartbeat. Nothing." },
		},
		fx = {
			{ t = 0, fx = "fade_in", d = 1.5 },
			{ t = 1, fx = "heart" },
			{ t = 2.4, fx = "heart" },
			{ t = 8, fx = "heart" },
			{ t = 19.2, fx = "flash" },
			{ t = 19.2, fx = "shake", d = 2 },
			{ t = 29.8, fx = "fade_out", d = 1.2 },
		},
	},
	c3_dawn = {
		id = "c3_dawn",
		set = "dawn",
		duration = 26,
		actors = join(squadAt({ { -6, 2.2, 0 }, { -2, 2.2, 1 }, { 2, 2.2, 0 }, { 6, 2.2, 1 } }, 180, "sit"), {
			{ id = "phone", rig = "screen", at = { 6.6, 3.8, 0.4 } },
		}),
		shots = {
			{ t = 0, d = 8, from = cam(-34, 7, 22, 0, 4, 0), to = cam(-12, 6, 20, 0, 4, 0) },
			{ t = 8, d = 8, from = cam(0, 5, 14, 0, 3.5, 0), to = cam(0, 4.5, 10, 0, 3.5, 0) },
			{ t = 16, d = 10, from = cam(8, 5, 5, 6.6, 3.8, 0.4), to = cam(7.6, 4.6, 3, 6.6, 3.8, 0.4), fov = 45 },
		},
		acts = {
			{ t = 9, a = "squad3", act = "pose", pose = "cheer" },
			{ t = 16.6, a = "squad4", act = "pose", pose = "phone" },
		},
		lines = {
			{ t = 1, d = 1.8, who = "", text = "Dawn." },
			{
				t = 3,
				d = 4.4,
				who = "",
				text = "For the first time in a hundred years, nothing under the ground had a pulse.",
			},
			{ t = 8.5, d = 2.4, who = "{squad3}", text = "Somebody's buying breakfast." },
			{ t = 11, d = 2.8, who = "{squad1}", text = "And somebody's finally claiming that reward." },
			{ t = 17, d = 2.2, who = "{squad4}", text = "...Whose phone is ringing?" },
			{ t = 19.4, d = 2.8, who = "UNKNOWN NUMBER", text = "Hollowmere. The bell rang tonight." },
		},
		fx = {
			{ t = 0, fx = "fade_in", d = 2 },
			{ t = 16.4, fx = "ring" },
			{ t = 17.6, fx = "ring" },
			{ t = 22, fx = "title", d = 3.4, text = "THE END?|THANK YOU FOR PLAYING" },
			{ t = 24.8, fx = "fade_out", d = 1.2 },
		},
	},
} :: { [string]: Scene }

local Logic = {}

-- Which shot is on at time t, and how far through it (0..1). Past the end: the last shot at 1.
function Logic.shotAt(scene: Scene, t: number): (number, number)
	local shots = scene.shots
	for i = #shots, 1, -1 do
		local s = shots[i]
		if t >= s.t then
			return i, math.clamp((t - s.t) / math.max(s.d, 1e-3), 0, 1)
		end
	end
	return 1, 0
end

-- The subtitle on screen at time t (the latest one that has started and not ended), or nil.
function Logic.lineAt(scene: Scene, t: number): Line?
	local best: Line? = nil
	for _, l in scene.lines do
		if t >= l.t and t < l.t + l.d and (best == nil or l.t > best.t) then
			best = l
		end
	end
	return best
end

-- Smooth start and stop for camera moves.
function Logic.ease(a: number): number
	a = math.clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

-- Votes needed to skip: more than half of the players (solo: 1).
function Logic.skipNeed(players: number): number
	return math.max(1, math.floor(players / 2) + 1)
end

-- The speaker's name: "{squadN}" is the N-th player's name (or "SURVIVOR N").
function Logic.speaker(who: string, names: { string }): string
	local n = string.match(who, "^{squad(%d)}$")
	if n then
		local i = tonumber(n) :: number
		return string.upper(names[i] or ("SURVIVOR " .. i))
	end
	return who
end

-- The scenes of a queue string "a,b,c" that exist (unknown ids dropped).
function Logic.parseQueue(q: any): { string }
	local out = {}
	if type(q) ~= "string" then
		return out
	end
	for id in string.gmatch(q, "[%w_]+") do
		if CutsceneConfig.SCENES[id] then
			table.insert(out, id)
		end
	end
	return out
end

-- Where in a queue time t falls: scene index and time inside it (nil past the end). GAP s of black between scenes.
function Logic.queueAt(ids: { string }, t: number): (number?, number)
	local start = 0
	for i, id in ids do
		local d = CutsceneConfig.SCENES[id].duration
		if t < start + d then
			return i, math.max(0, t - start)
		end
		start += d + CutsceneConfig.GAP
	end
	return nil, 0
end

function Logic.queueLength(ids: { string }): number
	local total = 0
	for i, id in ids do
		total += CutsceneConfig.SCENES[id].duration + (if i < #ids then CutsceneConfig.GAP else 0)
	end
	return total
end

-- Checks a scene's data; returns nil when fine, else the first problem.
function Logic.validate(scene: Scene): string?
	if CutsceneConfig.SETS[scene.set] == nil then
		return "unknown set " .. scene.set
	end
	local ids: { [string]: boolean } = {}
	for _, a in scene.actors do
		if ids[a.id] then
			return "duplicate actor " .. a.id
		end
		ids[a.id] = true
		if a.rig ~= "squad" and CutsceneConfig.RIGS[a.rig] == nil then
			return "unknown rig " .. a.rig
		end
	end
	local edge = 0
	for i, s in scene.shots do
		if math.abs(s.t - edge) > 1e-6 then
			return "shot " .. i .. " does not start where the last ended"
		end
		edge = s.t + s.d
	end
	if math.abs(edge - scene.duration) > 1e-6 then
		return "shots do not cover the scene"
	end
	for _, a in scene.acts do
		if not ids[a.a] then
			return "act for unknown actor " .. a.a
		end
		if a.t < 0 or a.t > scene.duration then
			return "act outside the scene"
		end
	end
	for _, l in scene.lines do
		if l.t < 0 or l.t + l.d > scene.duration + 1e-6 or #l.text == 0 then
			return "bad line at " .. l.t
		end
	end
	for _, f in scene.fx do
		if f.t < 0 or f.t > scene.duration then
			return "fx outside the scene"
		end
	end
	return nil
end

return {
	config = CutsceneConfig,
	logic = table.freeze(Logic),
}
