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
export type Shot = {
	t: number,
	d: number,
	from: Cam,
	to: Cam,
	fov: number?,
	fov2: number?, -- D-130: the view angle at the end of the shot (a push in or a pull out)
	roll: number?, -- D-130: degrees of camera tilt (a dutch angle)
	hand: number?, -- D-130: handheld shake (1 = normal, 4 = running)
	dof: number?, -- D-130: focus distance in studs (everything else goes soft)
	snap: boolean?, -- D-130: fast start, slow end (a whip move)
}
export type Line = { t: number, d: number, who: string, text: string }
export type Act = {
	t: number,
	a: string, -- actor id
	act: string, -- walk | pose | glow | show | hide | face
	to: V3?, -- walk target (set space)
	d: number?, -- walk time
	pose: string?, -- ActorRig POSES
	yaw: number?, -- face: degrees (0 = looking -Z)
}
-- fx: fade_in fade_out flash shake heart bell ring alarm title; D-130: impact (white hit + boom + view punch),
-- slam (huge word), shoot (actor `a` fires for d s), burst (dark spray + sparks at actor `a`), riser, whisper, roar,
-- sting, black (hard cut to black for d s), music (text = MusicConfig key)
export type Fx = { t: number, fx: string, d: number?, text: string?, a: string? }
export type ActorDef = { id: string, rig: string, at: V3, yaw: number?, pose: string?, hidden: boolean?, prop: string? }
export type Scene = {
	id: string,
	set: string,
	duration: number,
	music: string?, -- D-130: MusicConfig key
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
	-- D-130: who sits in a squad seat no player has (so a solo player has a squad in the story too)
	SQUAD_NAMES = { "MASON", "RUTH", "DIEGO", "WREN" },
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
	-- D-130 the four survivors: Mason (ex-soldier), Ruth (paramedic), Diego (mechanic, the joker), Wren (hears things)
	survivor1 = {
		name = "Mason",
		skin = { 150, 108, 80 },
		shirt = { 74, 82, 62 },
		pants = { 52, 54, 46 },
		hat = { 60, 66, 50 },
	},
	survivor2 = {
		name = "Ruth",
		skin = { 110, 76, 56 },
		shirt = { 190, 60, 50 },
		pants = { 36, 40, 60 },
		hair = { 24, 18, 16 },
	},
	survivor3 = {
		name = "Diego",
		skin = { 200, 150, 112 },
		shirt = { 60, 90, 130 },
		pants = { 50, 50, 56 },
		hair = { 30, 22, 18 },
	},
	survivor4 = {
		name = "Wren",
		skin = { 226, 192, 170 },
		shirt = { 56, 46, 70 },
		pants = { 30, 30, 36 },
		hair = { 180, 70, 40 },
	},
	gravedigger = {
		name = "The Gravedigger",
		skin = { 96, 104, 88 },
		shirt = { 50, 42, 34 },
		pants = { 34, 30, 26 },
		coat = { 40, 34, 28 },
		hat = { 26, 22, 18 },
		scale = 2.1,
		eyes = { 255, 170, 40 },
	},
	patient_zero = {
		name = "Patient Zero",
		skin = { 130, 150, 110 },
		shirt = { 210, 190, 60 },
		pants = { 190, 170, 50 },
		scale = 1.5,
		eyes = { 140, 255, 90 },
	},
	conductor = {
		name = "The Conductor",
		skin = { 110, 104, 96 },
		shirt = { 20, 24, 44 },
		pants = { 16, 18, 30 },
		coat = { 22, 26, 50 },
		hat = { 16, 18, 34 },
		scale = 1.7,
		eyes = { 255, 170, 40 },
	},
	marta_ghost = {
		name = "Marta",
		skin = { 196, 206, 216 },
		shirt = { 176, 186, 200 },
		pants = { 150, 160, 176 },
		robe = true,
		hair = { 120, 110, 100 },
		eyes = { 170, 210, 255 },
	},
	-- D-139 Chapter 4
	last_one = {
		name = "The Last One",
		skin = { 120, 124, 112 },
		shirt = { 120, 112, 96 },
		pants = { 70, 64, 56 },
		hair = { 210, 208, 200 },
		eyes = { 150, 90, 70 },
	},
	last_heart = {
		name = "The Last Heart",
		skin = { 44, 14, 16 },
		shirt = { 30, 6, 8 },
		pants = { 20, 8, 10 },
		scale = 1.9,
		eyes = { 255, 30, 24 },
	},
	soldier = {
		name = "Soldier",
		skin = { 190, 150, 120 },
		shirt = { 62, 70, 52 },
		pants = { 46, 50, 40 },
		hat = { 52, 58, 44 },
	},
	child = {
		name = "Child",
		skin = SKIN,
		shirt = { 220, 170, 70 },
		pants = { 60, 70, 100 },
		hair = { 70, 46, 28 },
		scale = 0.68,
	},
	child_b = {
		name = "Child",
		skin = { 130, 92, 70 },
		shirt = { 90, 150, 170 },
		pants = { 70, 60, 50 },
		hair = { 24, 18, 16 },
		scale = 0.72,
	},
	heart = { name = "Heart", skin = { 200, 10, 16 }, shirt = { 255, 30, 30 }, pants = { 0, 0, 0 }, prop = true },
	heart_half = { name = "Half", skin = { 170, 10, 14 }, shirt = { 255, 40, 30 }, pants = { 0, 0, 0 }, prop = true },
	screen = { name = "Screen", skin = { 20, 30, 24 }, shirt = { 120, 255, 140 }, pants = { 0, 0, 0 }, prop = true },
	train = { name = "Train", skin = { 40, 38, 36 }, shirt = { 255, 200, 120 }, pants = { 0, 0, 0 }, prop = true },
} :: { [string]: Rig }

-- Sets the client knows how to build (CutsceneSets), with their lighting.
CutsceneConfig.SETS =
	{
		village = { clock = 0.5, ambient = { 40, 46, 70 }, fog = { 40, 46, 64 }, fogEnd = 260, exposure = 0.4 },
		ossuary = { clock = 0, ambient = { 30, 16, 14 }, fog = { 10, 4, 4 }, fogEnd = 120, exposure = 0.4 },
		road = { clock = 23, ambient = { 30, 34, 50 }, fog = { 22, 24, 34 }, fogEnd = 220, exposure = 0.45 },
		lab = { clock = 12, ambient = { 70, 80, 76 }, fog = { 20, 26, 24 }, fogEnd = 300, exposure = 0.05 },
		gate = { clock = 22, ambient = { 36, 44, 40 }, fog = { 30, 40, 34 }, fogEnd = 280, exposure = 0.45 },
		pit = { clock = 0, ambient = { 60, 10, 10 }, fog = { 30, 4, 4 }, fogEnd = 160, exposure = 0.4 },
		core = { clock = 0, ambient = { 24, 50, 30 }, fog = { 8, 20, 10 }, fogEnd = 160, exposure = 0.35 },
		depot = { clock = 18.2, ambient = { 90, 40, 30 }, fog = { 120, 40, 24 }, fogEnd = 360, exposure = 0.15 },
		foundry = { clock = 0, ambient = { 80, 36, 20 }, fog = { 50, 16, 8 }, fogEnd = 200, exposure = 0.15 },
		yard = { clock = 0.3, ambient = { 46, 22, 24 }, fog = { 46, 12, 12 }, fogEnd = 190, exposure = 0.45 }, -- D-130
		camp = { clock = 18.1, ambient = { 96, 70, 70 }, fog = { 120, 70, 60 }, fogEnd = 420, exposure = 0.2 }, -- D-139
		village_dusk = { clock = 18, ambient = { 110, 80, 76 }, fog = { 120, 70, 60 }, fogEnd = 380, exposure = 0.35 },
		village_red = { clock = 0.5, ambient = { 110, 44, 44 }, fog = { 60, 12, 14 }, fogEnd = 260, exposure = 0.45 },
		sea = { clock = 6.2, ambient = { 150, 130, 130 }, fog = { 240, 190, 160 }, fogEnd = 900, exposure = 0.05 },
		dawn = { clock = 6.3, ambient = { 140, 110, 100 }, fog = { 230, 170, 130 }, fogEnd = 500, exposure = 0 },
	} :: { [string]: { clock: number, ambient: { number }, fog: { number }, fogEnd: number, exposure: number } }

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
		music = "calm",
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
		music = "dread",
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
			{ t = 22.5, fx = "riser" },
			{ t = 25.2, fx = "impact" },
			{ t = 25.2, fx = "shake", d = 1.8 },
			{ t = 27.2, fx = "whisper" },
			{ t = 30.8, fx = "fade_out", d = 1.2 },
		},
	},
	p1_turning = {
		id = "p1_turning",
		music = "hunt",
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
		music = "dread",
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
			{ t = 22.5, fx = "riser" },
			{ t = 25.4, fx = "black", d = 0.8 },
		},
	},
	c1_end = {
		id = "c1_end",
		music = "sad",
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
			{ t = 19.2, fx = "sting" },
			{ t = 19.2, fx = "flash" },
			{ t = 23.4, fx = "impact" },
			{ t = 23.4, fx = "burst", a = "elias" },
			{ t = 23.4, fx = "shake", d = 0.8 },
			{ t = 29.5, fx = "flash" },
			{ t = 29.8, fx = "fade_out", d = 1.2 },
		},
	},
	------------------------------------------------------------------------------------------------ CHAPTER 2
	p2_lab = {
		id = "p2_lab",
		music = "dread",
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
			{ t = 17.5, fx = "riser" },
			{ t = 20.4, fx = "impact" },
			{ t = 23, fx = "roar" },
			{ t = 26.8, fx = "fade_out", d = 1.2 },
		},
	},
	c2_gate = {
		id = "c2_gate",
		music = "dread",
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
		music = "sad",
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
		music = "dread",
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
			{ t = 22.4, fx = "impact" },
			{ t = 22.6, fx = "shake", d = 1.4 },
			{ t = 24.2, fx = "roar" },
			{ t = 25.2, fx = "ring" },
			{ t = 28.4, fx = "title", d = 3.2, text = "CHAPTER 3|THE LAST HEARTBEAT" },
			{ t = 30.8, fx = "fade_out", d = 1.2 },
		},
	},
	c3_end = {
		id = "c3_end",
		music = "boss",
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
			{ t = 7, d = 7, from = cam(8, 3.4, 0.5, 0, 2, 0), to = cam(6.4, 3, -0.5, 0, 2.2, 0.4), fov = 55 },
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
			{ t = 15.5, fx = "riser" },
			{ t = 19.2, fx = "impact" },
			{ t = 19.4, fx = "roar" },
			{ t = 19.2, fx = "shake", d = 2.5 },
			{ t = 29.8, fx = "fade_out", d = 1.2 },
		},
	},
	------------------------------------------------------------------------------------------------ D-130 (2026-12-10)
	-- Fast cuts, action and the reveals. Most scenes here have at least one hit (impact + slam).
	c1_fight = {
		id = "c1_fight",
		music = "boss",
		set = "road",
		duration = 17,
		actors = join(squadAt({ { -5, 0, 1 }, { -8, 0, 4 }, { -2, 0, 8 }, { 0, 0, 10 } }, 0, "aim"), {
			{ id = "dead1", rig = "turned", at = { -5, 0, -26 }, pose = "zombie" },
			{ id = "dead2", rig = "turned", at = { -9, 0, -30 }, pose = "zombie" },
			{ id = "dead3", rig = "turned", at = { 1, 0, -28 }, pose = "zombie" },
			{ id = "dead4", rig = "turned", at = { 5, 0, -34 }, pose = "zombie" },
			{ id = "dead5", rig = "turned", at = { -13, 0, -33 }, pose = "zombie" },
		}),
		shots = {
			{ t = 0, d = 1.7, from = cam(-3, 2, 9, -5, 3, -20), to = cam(-4, 2, 6, -5, 3, -20), fov = 70, hand = 2 },
			{
				t = 1.7,
				d = 1.3,
				from = cam(-4, 4, -5, -5, 4.2, 1),
				to = cam(-4.6, 4.2, -2.6, -5, 4.2, 1),
				fov = 48,
				dof = 4,
			},
			{
				t = 3,
				d = 1.6,
				from = cam(-4, 2, -2, -4, 3.2, -16),
				to = cam(-3, 2, -1.4, -4, 3.2, -12),
				hand = 4,
				roll = 6,
			},
			{
				t = 4.6,
				d = 1.7,
				from = cam(-17, 3, -8, -4, 3, -6),
				to = cam(-13, 3, -2, -4, 3, -4),
				fov = 56,
				hand = 2,
			},
			{
				t = 6.3,
				d = 1.5,
				from = cam(-13, 4, -5, -5, 3.4, -0.6),
				to = cam(-11, 4, -4, -5, 3.4, -0.6),
				fov = 52,
				hand = 3,
				roll = -9,
			},
			{ t = 7.8, d = 1.4, from = cam(-1, 3, 3, -5.5, 3, 0), to = cam(-1.6, 3, 2.4, -5.5, 3, 0), hand = 3 },
			{ t = 9.2, d = 1.8, from = cam(-12, 1, 6, -5, 4, 1), to = cam(-11, 1.2, 7, -5, 4, 1), fov = 60, roll = 5 },
			{ t = 11, d = 6, from = cam(-4, 4, 15, 0, 6, -60), to = cam(-3, 16, 36, 0, 9, -80), snap = true },
		},
		acts = {
			{ t = 0, a = "dead1", act = "walk", to = { -5, 0, -2.2 }, d = 6.2 },
			{ t = 0, a = "dead2", act = "walk", to = { -7, 0, -8 }, d = 4.4 },
			{ t = 0, a = "dead3", act = "walk", to = { -1, 0, -9 }, d = 4.2 },
			{ t = 0, a = "dead4", act = "walk", to = { 4, 0, -12 }, d = 7 },
			{ t = 0, a = "dead5", act = "walk", to = { -13, 0, -10 }, d = 7 },
			{ t = 4.2, a = "dead3", act = "pose", pose = "fall" },
			{ t = 5.4, a = "dead2", act = "pose", pose = "fall" },
			{ t = 6.3, a = "squad1", act = "pose", pose = "stagger" },
			{ t = 6.3, a = "dead1", act = "pose", pose = "lunge" },
			{ t = 7.8, a = "squad2", act = "face", yaw = 40 },
			{ t = 8.5, a = "dead1", act = "pose", pose = "fall" },
			{ t = 9.2, a = "squad1", act = "pose", pose = "aim" },
			{ t = 11, a = "squad1", act = "walk", to = { -4, 0, -16 }, d = 5 },
			{ t = 11.1, a = "squad2", act = "walk", to = { -8, 0, -13 }, d = 5 },
			{ t = 11.2, a = "squad3", act = "walk", to = { -1, 0, -10 }, d = 5 },
			{ t = 11.3, a = "squad4", act = "walk", to = { 1, 0, -8 }, d = 5 },
		},
		lines = {
			{ t = 1.8, d = 1.2, who = "{squad1}", text = "FIRE!" },
			{ t = 6.4, d = 1.3, who = "{squad1}", text = "It's got me! IT'S GOT ME!" },
			{ t = 9.2, d = 1.7, who = "{squad2}", text = "Told you. I patch you up." },
			{ t = 11.2, d = 2, who = "{squad3}", text = "I want double the reward!" },
		},
		fx = {
			{ t = 1.7, fx = "shoot", a = "squad1", d = 1.2 },
			{ t = 3.2, fx = "shoot", a = "squad3", d = 2.2 },
			{ t = 3.4, fx = "shoot", a = "squad2", d = 2 },
			{ t = 4.2, fx = "burst", a = "dead3" },
			{ t = 5.4, fx = "burst", a = "dead2" },
			{ t = 6.3, fx = "impact" },
			{ t = 6.3, fx = "roar" },
			{ t = 8.4, fx = "shoot", a = "squad2", d = 0.3 },
			{ t = 8.5, fx = "burst", a = "dead1" },
			{ t = 8.5, fx = "impact" },
			{ t = 11.3, fx = "bell" },
			{ t = 12.6, fx = "title", d = 3.4, text = "CHAPTER 1|THE HOLLOW BELL" },
			{ t = 15.8, fx = "fade_out", d = 1.1 },
		},
	},
	c1_rise = {
		id = "c1_rise",
		music = "dread",
		set = "yard",
		duration = 18,
		actors = join(squadAt({ { -5, 0, 12 }, { -1.5, 0, 14 }, { 2, 0, 14 }, { 5, 0, 12 } }, 0), {
			{ id = "digger", rig = "gravedigger", at = { 0, -10, -12 }, yaw = 180, pose = "zombie" },
			{ id = "dead1", rig = "turned", at = { -10, -6, -6 }, yaw = 160, pose = "zombie" },
			{ id = "dead2", rig = "turned", at = { 10, -6, -5 }, yaw = 200, pose = "zombie" },
		}),
		shots = {
			{ t = 0, d = 3, from = cam(8, 30, 6, 14, 34, -30), to = cam(6, 30, 2, 14, 34, -30), fov = 50, roll = 5 },
			{ t = 3, d = 2.6, from = cam(0, 4, 8, 0, 3.5, 16), to = cam(0, 4, 10, 0, 3.5, 16), fov = 52, dof = 6 },
			{
				t = 5.6,
				d = 2.2,
				from = cam(3, 0.8, -4, 0, 0.6, -12),
				to = cam(1.5, 0.8, -7, 0, 0.6, -12),
				fov = 50,
				hand = 2,
			},
			{ t = 7.8, d = 4.2, from = cam(0, 1, 0, 0, 2, -12), to = cam(0, 1.4, -3, 0, 10, -12), fov = 72, hand = 3 },
			{ t = 12, d = 2.4, from = cam(-9, 5, 6, 0, 5, -2), to = cam(-11, 6, 8, 0, 5, -2), hand = 2, roll = -6 },
			{
				t = 14.4,
				d = 3.6,
				from = cam(0, 9, -6, 0, 10.2, -12),
				to = cam(0, 9.6, -7.6, 0, 10.4, -12),
				fov = 55,
				fov2 = 42,
			},
		},
		acts = {
			{ t = 4, a = "squad4", act = "pose", pose = "point" },
			{ t = 7.8, a = "digger", act = "walk", to = { 0, 0, -12 }, d = 3.4 },
			{ t = 8.6, a = "dead1", act = "walk", to = { -10, 0, -6 }, d = 2 },
			{ t = 8.9, a = "dead2", act = "walk", to = { 10, 0, -5 }, d = 2 },
			{ t = 11.4, a = "digger", act = "pose", pose = "raise" },
			{ t = 12, a = "squad1", act = "pose", pose = "aim" },
			{ t = 12.2, a = "squad2", act = "pose", pose = "cower" },
			{ t = 12.3, a = "squad3", act = "walk", to = { 4, 0, 20 }, d = 1.8 },
		},
		lines = {
			{ t = 0.6, d = 2.2, who = "", text = "One ring. They heard it in every grave on the hill." },
			{ t = 3.4, d = 2, who = "{squad4}", text = "The ground is breathing." },
			{ t = 12.2, d = 2, who = "{squad3}", text = "Nope. Nope nope nope." },
		},
		fx = {
			{ t = 0, fx = "fade_in", d = 0.4 },
			{ t = 0.2, fx = "bell" },
			{ t = 2.4, fx = "shake", d = 0.6 },
			{ t = 5.4, fx = "riser" },
			{ t = 5.6, fx = "shake", d = 2 },
			{ t = 7.8, fx = "impact" },
			{ t = 7.8, fx = "burst", a = "digger" },
			{ t = 8, fx = "shake", d = 3.2 },
			{ t = 11.4, fx = "roar" },
			{ t = 14.4, fx = "impact" },
			{ t = 14.5, fx = "slam", d = 2.4, text = "THE GRAVEDIGGER" },
			{ t = 17, fx = "fade_out", d = 0.9 },
		},
	},
	c1_betrayal = {
		id = "c1_betrayal",
		music = "dread",
		set = "ossuary",
		duration = 34,
		actors = join(squadAt({ { -5, 0, -5 }, { -2, 0, -3 }, { 2, 0, -3 }, { 5, 0, -5 } }, 0), {
			{ id = "elias", rig = "sexton", at = { 0, 0, -13 } },
			{ id = "abbot", rig = "abbot_risen", at = { 0, -9, -21 }, yaw = 180, hidden = true },
			{ id = "heart", rig = "heart_half", at = { 0, 3.6, -18 } },
		}),
		shots = {
			{ t = 0, d = 4, from = cam(0, 7, 4, 0, 3, -14), to = cam(0, 5, 1, 0, 3, -14) },
			{
				t = 4,
				d = 4.4,
				from = cam(1.5, 4.2, -8, 0, 4.2, -13),
				to = cam(1, 4.2, -9.4, 0, 4.3, -13),
				fov = 46,
				dof = 5,
			},
			{ t = 8.4, d = 2.2, from = cam(-3, 4, -9, -5, 4, -5), to = cam(-3.6, 4, -8, -5, 4, -5), fov = 45, dof = 4 },
			{
				t = 10.6,
				d = 4.2,
				from = cam(-2, 3.4, -10, 0, 4.4, -13),
				to = cam(-1.4, 3.6, -10.8, 0, 4.5, -13),
				fov = 44,
				dof = 3.5,
			},
			{ t = 14.8, d = 2.4, from = cam(4, 4, -8, 2, 4, -3), to = cam(3.4, 4, -6.6, 2, 4, -3), fov = 46, dof = 4 },
			{
				t = 17.2,
				d = 5.6,
				from = cam(2, 3, -9, 0, 4.2, -13),
				to = cam(0.6, 3.6, -10.4, 0, 4.4, -13),
				fov = 48,
				fov2 = 34,
				dof = 3.5,
			},
			{
				t = 22.8,
				d = 1.7,
				from = cam(3, 4.2, -9, 5, 4.2, -5),
				to = cam(3.6, 4.2, -7.6, 5, 4.2, -5),
				fov = 42,
				hand = 3,
			},
			{ t = 24.5, d = 3.5, from = cam(0, 2, -7, 0, 4, -19), to = cam(0, 1.6, -5, 0, 8, -20), fov = 66, hand = 4 },
			{
				t = 28,
				d = 3,
				from = cam(1, 3.2, -6.4, 0, 4, -13),
				to = cam(0.6, 3.2, -7.6, 0, 4, -13),
				fov = 40,
				dof = 3,
			},
			{
				t = 31,
				d = 3,
				from = cam(0, 6.6, -14.5, 0, 8.4, -20),
				to = cam(0, 7, -15.8, 0, 8.6, -20),
				fov = 58,
				fov2 = 46,
				roll = 8,
			},
		},
		acts = {
			{ t = 4.2, a = "elias", act = "face", yaw = 180 },
			{ t = 8.6, a = "squad1", act = "pose", pose = "aim" },
			{ t = 17.2, a = "elias", act = "pose", pose = "hold" },
			{ t = 22.9, a = "squad4", act = "pose", pose = "point" },
			{ t = 24.5, a = "abbot", act = "show" },
			{ t = 24.5, a = "abbot", act = "walk", to = { 0, 0, -20.5 }, d = 1.2 },
			{ t = 25.9, a = "abbot", act = "pose", pose = "raise" },
			{ t = 25, a = "squad2", act = "pose", pose = "cower" },
			{ t = 25, a = "squad3", act = "pose", pose = "stagger" },
			{ t = 28, a = "elias", act = "glow" },
			{ t = 28.6, a = "elias", act = "pose", pose = "bow" },
		},
		lines = {
			{ t = 0.6, d = 3.2, who = "{squad2}", text = "Elias? We rang it. We fed the marks. It's done. Isn't it?" },
			{ t = 4.4, d = 3.8, who = "ELIAS", text = "Done. Yes. You lasted longer than any of the others." },
			{ t = 8.5, d = 2, who = "{squad1}", text = "What others?" },
			{
				t = 10.8,
				d = 3.8,
				who = "ELIAS",
				text = "Ninety-one squads. A hundred years. I sent every one of them the same message.",
			},
			{ t = 14.9, d = 2.2, who = "{squad3}", text = "...He was never hiding from the Abbot." },
			{
				t = 17.4,
				d = 5.2,
				who = "ELIAS",
				text = "I was nine when he made me ring it. He said if I keep bringing people... one day he'll let me die.",
			},
			{ t = 22.9, d = 1.5, who = "{squad4}", text = "Behind him. BEHIND HIM!" },
			{ t = 28.1, d = 2.6, who = "ELIAS", text = "Kneel, little ringers. Please. It hurts less if you kneel." },
		},
		fx = {
			{ t = 0, fx = "fade_in", d = 1 },
			{ t = 10.8, fx = "heart" },
			{ t = 17.6, fx = "heart" },
			{ t = 19.4, fx = "heart" },
			{ t = 20.6, fx = "riser" },
			{ t = 21, fx = "whisper" },
			{ t = 24.5, fx = "impact" },
			{ t = 24.5, fx = "music", text = "boss" },
			{ t = 24.6, fx = "burst", a = "abbot" },
			{ t = 24.6, fx = "shake", d = 2.6 },
			{ t = 26, fx = "roar" },
			{ t = 31, fx = "impact" },
			{ t = 31.1, fx = "slam", d = 2.4, text = "THE BLOOD ABBOT" },
			{ t = 33.1, fx = "fade_out", d = 0.8 },
		},
	},
	c2_zero = {
		id = "c2_zero",
		music = "hunt",
		set = "lab",
		duration = 22,
		actors = {
			{ id = "zero", rig = "patient_zero", at = { 0, 0, -7 }, yaw = 180 },
			{ id = "sci1", rig = "scientist", at = { 8, 0, 2 }, yaw = -60 },
			{ id = "sci2", rig = "scientist", at = { -6, 0, 4 }, yaw = 30 },
			{ id = "vask", rig = "vask", at = { -14, 0, 10 }, yaw = 40 },
			{ id = "half", rig = "heart_half", at = { 0, 5, -12 } },
		},
		shots = {
			{
				t = 0,
				d = 4.2,
				from = cam(17, 14, 12, 0, 2, -6),
				to = cam(16.6, 14, 11.8, 0, 2, -6),
				fov = 60,
				roll = 4,
			},
			{ t = 4.2, d = 3.6, from = cam(2, 3, 1, 0, 5.6, -7), to = cam(1, 3.4, -1.4, 0, 6, -7), fov = 46, dof = 7 },
			{ t = 7.8, d = 2.6, from = cam(6, 4, 6, 8, 3.6, 2), to = cam(6.6, 4, 5, 8, 3.6, 2), fov = 48, hand = 3 },
			{
				t = 10.4,
				d = 2.6,
				from = cam(13, 1.4, 6, 4, 5.6, -2),
				to = cam(12.4, 1.4, 5.6, 5.4, 5.8, 0),
				fov = 66,
				hand = 4,
				roll = 8,
			},
			{
				t = 13,
				d = 3.4,
				from = cam(-12, 4.2, 12.5, -14, 4, 10),
				to = cam(-12.6, 4.2, 11.8, -14, 4, 10),
				fov = 42,
				dof = 3,
			},
			{
				t = 16.4,
				d = 5.6,
				from = cam(0, 3, 10, 2, 5, 0),
				to = cam(0.6, 5, 7.4, 2, 6.4, 0),
				fov = 60,
				fov2 = 46,
				hand = 2,
			},
		},
		acts = {
			{ t = 4.4, a = "zero", act = "pose", pose = "stagger" },
			{ t = 6.6, a = "zero", act = "pose", pose = "zombie" },
			{ t = 7.8, a = "sci1", act = "pose", pose = "cower" },
			{ t = 8, a = "zero", act = "walk", to = { 5, 0, 0 }, d = 3.4 },
			{ t = 11.6, a = "zero", act = "pose", pose = "lunge" },
			{ t = 12, a = "sci1", act = "pose", pose = "fall" },
			{ t = 10, a = "sci2", act = "walk", to = { -18, 0, 12 }, d = 3 },
			{ t = 13.2, a = "vask", act = "pose", pose = "phone" },
			{ t = 14, a = "zero", act = "walk", to = { 2, 0, 0 }, d = 2 },
			{ t = 16.4, a = "zero", act = "face", yaw = 180 },
			{ t = 16.6, a = "zero", act = "pose", pose = "zombie" },
		},
		lines = {
			{ t = 0.4, d = 3.4, who = "", text = "CAMERA 7-C. 1986. 02:14 in the morning." },
			{
				t = 4.4,
				d = 3.2,
				who = "DR. VASK",
				text = "Pavel Orlov. Night shift. Two daughters. He only touched the glass.",
			},
			{ t = 7.9, d = 2.2, who = "SCIENTIST", text = "Pavel? Pavel, it's me. It's Anna. Put your hand down..." },
			{ t = 13.2, d = 3, who = "DR. VASK", text = "Security. Lock sector seven. No. Leave them inside." },
		},
		fx = {
			{ t = 0, fx = "fade_in", d = 0.4 },
			{ t = 4.2, fx = "heart" },
			{ t = 5.6, fx = "heart" },
			{ t = 6.8, fx = "alarm", d = 15 },
			{ t = 9.4, fx = "riser" },
			{ t = 12, fx = "impact" },
			{ t = 12, fx = "burst", a = "sci1" },
			{ t = 12.8, fx = "black", d = 0.3 },
			{ t = 18, fx = "impact" },
			{ t = 18, fx = "roar" },
			{ t = 18.1, fx = "slam", d = 2.6, text = "PATIENT ZERO" },
			{ t = 21, fx = "fade_out", d = 0.9 },
		},
	},
	c2_lie = {
		id = "c2_lie",
		music = "sad",
		set = "core",
		duration = 32,
		actors = join(squadAt({ { -5, 0, 3 }, { -1.5, 0, 5 }, { 2, 0, 5 }, { 5, 0, 3 } }, 0), {
			{ id = "vask", rig = "vask_old", at = { 0, 0, -6 }, yaw = 0 },
			{ id = "abbot", rig = "abbot_risen", at = { 0, -9, -9.5 }, yaw = 180, hidden = true },
		}),
		shots = {
			{ t = 0, d = 4.4, from = cam(0, 9, 15, 0, 6, -12), to = cam(0, 6, 10, 0, 5, -10) },
			{
				t = 4.4,
				d = 3,
				from = cam(-1, 4.5, 1, 0, 4.4, -6),
				to = cam(-0.6, 4.5, -1.6, 0, 4.4, -6),
				fov = 44,
				dof = 5,
			},
			{
				t = 7.4,
				d = 2.2,
				from = cam(-1, 4, 1, -1.5, 4.1, 5),
				to = cam(-1.2, 4, 2, -1.5, 4.1, 5),
				fov = 44,
				dof = 3,
			},
			{
				t = 9.6,
				d = 5.4,
				from = cam(2, 3.6, -2.6, 0, 4.2, -6),
				to = cam(1, 4, -3.8, 0, 4.4, -6),
				fov = 42,
				dof = 3,
			},
			{ t = 15, d = 2.6, from = cam(3, 4, 1.6, 2, 4.1, 5), to = cam(2.6, 4, 2.4, 2, 4.1, 5), fov = 42, dof = 3 },
			{
				t = 17.6,
				d = 5,
				from = cam(-1.6, 3.4, -2.6, 0, 3.4, -6),
				to = cam(-0.8, 3.6, -3.6, 0, 3.4, -6),
				fov = 44,
				fov2 = 34,
				dof = 2.6,
			},
			{ t = 22.6, d = 3, from = cam(0, 3, 1.6, 0, 3, -9), to = cam(0, 2.6, 4, 0, 6, -9.5), fov = 68, hand = 4 },
			{
				t = 25.6,
				d = 2.6,
				from = cam(-6, 4, -1, -5, 4.1, 3),
				to = cam(-5.6, 4.1, 0.4, -5, 4.1, 3),
				fov = 48,
				hand = 2,
			},
			{
				t = 28.2,
				d = 3.8,
				from = cam(0, 6, -1.5, 0, 8, -9.5),
				to = cam(0, 7, -3.4, 0, 8.4, -9.5),
				fov = 58,
				fov2 = 44,
				roll = -8,
			},
		},
		acts = {
			{ t = 6.6, a = "vask", act = "face", yaw = 180 },
			{ t = 7.5, a = "squad2", act = "pose", pose = "cower" },
			{ t = 17.8, a = "vask", act = "pose", pose = "kneel" },
			{ t = 22.6, a = "vask", act = "pose", pose = "fall" },
			{ t = 22.6, a = "abbot", act = "show" },
			{ t = 22.6, a = "abbot", act = "walk", to = { 0, 0, -9.5 }, d = 1.4 },
			{ t = 24.2, a = "abbot", act = "pose", pose = "raise" },
			{ t = 25.6, a = "squad1", act = "pose", pose = "aim" },
			{ t = 25.7, a = "squad3", act = "pose", pose = "aim" },
		},
		lines = {
			{
				t = 0.6,
				d = 3.6,
				who = "{squad1}",
				text = "The control room's empty, Vask. There's forty years of dust on your chair.",
			},
			{ t = 4.6, d = 2, who = "DR. VASK", text = "I know. I'm sorry. Turn the light on me." },
			{ t = 7.5, d = 2, who = "{squad2}", text = "Oh God. There's a wire in her. It goes into the core." },
			{
				t = 9.8,
				d = 5,
				who = "DR. VASK",
				text = "It kept me breathing. But it's always hungry. So I fed it my team. One every year.",
			},
			{ t = 15.1, d = 2.4, who = "{squad3}", text = "And then you ran out of team. So you called us." },
			{
				t = 17.8,
				d = 4.4,
				who = "DR. VASK",
				text = "I wanted to hate you. But you came all the way down here for me. Nobody ever came.",
			},
			{ t = 25.8, d = 2.2, who = "{squad1}", text = "Vask! VASK!" },
		},
		fx = {
			{ t = 0, fx = "fade_in", d = 1 },
			{ t = 9.6, fx = "heart" },
			{ t = 13, fx = "heart" },
			{ t = 18.8, fx = "riser" },
			{ t = 20.5, fx = "heart" },
			{ t = 22.6, fx = "impact" },
			{ t = 22.6, fx = "music", text = "boss" },
			{ t = 22.7, fx = "burst", a = "vask" },
			{ t = 22.7, fx = "alarm", d = 9 },
			{ t = 22.7, fx = "shake", d = 2.6 },
			{ t = 24.3, fx = "roar" },
			{ t = 28.2, fx = "impact" },
			{ t = 28.3, fx = "slam", d = 2.6, text = "IT WEARS HIS FACE" },
			{ t = 31, fx = "fade_out", d = 0.9 },
		},
	},
	c3_train = {
		id = "c3_train",
		music = "hunt",
		set = "depot",
		duration = 19,
		actors = join(squadAt({ { -6, 1.5, 3 }, { -2, 1.5, 4 }, { 2, 1.5, 4 }, { 6, 1.5, 3 } }, 0, "aim"), {
			{ id = "train", rig = "train", at = { -190, 0, -4 } },
			{ id = "boss", rig = "conductor", at = { 14, 1.5, 2 }, yaw = 90, hidden = true },
		}),
		shots = {
			{ t = 0, d = 2.8, from = cam(16, 3, 2, -40, 5, -4), to = cam(14, 3, 2, -40, 5, -4), fov = 50, hand = 2 },
			{ t = 2.8, d = 2, from = cam(-2, 4.6, -1, -2, 5, 4), to = cam(-1, 4.8, -1, 0, 5, 4), fov = 56, hand = 3 },
			{
				t = 4.8,
				d = 2.2,
				from = cam(-14, 1, -9, -40, 5, -4),
				to = cam(-12, 1, -9, -10, 5, -4),
				fov = 74,
				hand = 5,
				roll = 10,
			},
			{ t = 7, d = 3, from = cam(20, 6, 9, -4, 5, -3), to = cam(18, 5, 8, -4, 5, -3) },
			{ t = 10, d = 3.4, from = cam(7, 2.4, 4, 14, 3.4, 2), to = cam(8, 2.6, 3.4, 14, 6, 2), fov = 52, dof = 6 },
			{
				t = 13.4,
				d = 5.6,
				from = cam(7.6, 7, 2.6, 14, 8, 2),
				to = cam(9.4, 7.6, 2.4, 14, 8.4, 2),
				fov = 56,
				fov2 = 40,
				roll = 6,
			},
		},
		acts = {
			{ t = 0, a = "train", act = "walk", to = { -16, 0, -4 }, d = 7.4 },
			{ t = 7.6, a = "squad2", act = "pose", pose = "stagger" },
			{ t = 9.9, a = "boss", act = "show" },
			{ t = 11.6, a = "boss", act = "face", yaw = -90 },
			{ t = 13.6, a = "boss", act = "pose", pose = "point" },
		},
		lines = {
			{ t = 0.5, d = 2.2, who = "{squad4}", text = "It isn't slowing down." },
			{ t = 2.9, d = 1.8, who = "{squad1}", text = "Get back from the edge! BACK!" },
			{ t = 10.2, d = 2.4, who = "", text = "One passenger got off." },
			{ t = 13.5, d = 1.8, who = "THE CONDUCTOR", text = "Tickets. Please." },
		},
		fx = {
			{ t = 0, fx = "fade_in", d = 0.4 },
			{ t = 0.4, fx = "shake", d = 7 },
			{ t = 3.4, fx = "riser" },
			{ t = 7.2, fx = "impact" },
			{ t = 7.3, fx = "shake", d = 1.4 },
			{ t = 9.8, fx = "sting" },
			{ t = 15.3, fx = "impact" },
			{ t = 15.3, fx = "roar" },
			{ t = 15.4, fx = "slam", d = 2.4, text = "THE CONDUCTOR" },
			{ t = 18, fx = "fade_out", d = 0.9 },
		},
	},
	c3_marta = {
		id = "c3_marta",
		music = "sad",
		set = "village",
		duration = 36,
		actors = join(squadAt({ { -5, 0, 18 }, { -2, 0, 20 }, { 2, 0, 20 }, { 5, 0, 18 } }, 0), {
			{ id = "marta", rig = "marta_ghost", at = { 0, 0, 10 }, yaw = 0 },
		}),
		shots = {
			{ t = 0, d = 5, from = cam(0, 14, 40, 0, 4, 8), to = cam(0, 9, 31, 0, 4, 10) },
			{
				t = 5,
				d = 3.4,
				from = cam(3.4, 4, 15, 5, 4.1, 18),
				to = cam(3.8, 4, 15.8, 5, 4.1, 18),
				fov = 44,
				dof = 3,
			},
			{
				t = 8.4,
				d = 4.2,
				from = cam(1.6, 4.2, 15, 0, 4.3, 10),
				to = cam(1.1, 4.3, 13.8, 0, 4.4, 10),
				fov = 44,
				dof = 4,
			},
			{
				t = 12.6,
				d = 2.2,
				from = cam(-1.4, 4, 17, -2, 4.1, 20),
				to = cam(-1.6, 4, 17.6, -2, 4.1, 20),
				fov = 44,
				dof = 3,
			},
			{
				t = 14.8,
				d = 5.6,
				from = cam(-2.4, 4, 14, 0, 4.4, 10),
				to = cam(-1.6, 4.2, 13, 0, 4.4, 10),
				fov = 44,
				dof = 3.4,
			},
			{
				t = 20.4,
				d = 5.4,
				from = cam(0.6, 4.4, 13.6, 0, 4.5, 10),
				to = cam(0.3, 4.4, 12.6, 0, 4.5, 10),
				fov = 42,
				fov2 = 34,
				dof = 3,
			},
			{
				t = 25.8,
				d = 2.6,
				from = cam(1.6, 4, 17, 2, 4.1, 20),
				to = cam(1.7, 4, 17.8, 2, 4.1, 20),
				fov = 42,
				dof = 3,
			},
			{ t = 28.4, d = 7.6, from = cam(8, 5, 16, 0, 4, 13), to = cam(18, 13, 27, 0, 5, 8) },
		},
		acts = {
			{ t = 5.2, a = "squad4", act = "pose", pose = "phone" },
			{ t = 8, a = "marta", act = "face", yaw = 180 },
			{ t = 20.6, a = "marta", act = "pose", pose = "hold" },
			{ t = 29.5, a = "squad4", act = "walk", to = { 1, 0, 13.5 }, d = 3.4 },
		},
		lines = {
			{ t = 0.8, d = 3.6, who = "", text = "The phone rang. And Ashfall was gone." },
			{ t = 5.2, d = 3, who = "{squad4}", text = "Who are you? Really?" },
			{ t = 8.6, d = 3.8, who = "UNKNOWN NUMBER", text = "My name is Marta. I lived right here. By the well." },
			{ t = 12.7, d = 2, who = "{squad2}", text = "Marta from Hollowmere? That was 1911." },
			{
				t = 15,
				d = 5,
				who = "MARTA",
				text = "Jonas turned first. Then me. I've been dead a hundred years. I just never stopped calling for help.",
			},
			{
				t = 20.6,
				d = 5,
				who = "MARTA",
				text = "You're the first ones who picked up. When the Heart burns, everything it holds goes still. Me too.",
			},
			{ t = 25.9, d = 2.4, who = "{squad3}", text = "No. No, there has to be another way." },
			{ t = 28.8, d = 4, who = "MARTA", text = "Promise me you'll burn it. Please. I want to sleep." },
		},
		fx = {
			{ t = 0, fx = "fade_in", d = 2 },
			{ t = 0.2, fx = "ring" },
			{ t = 1.2, fx = "ring" },
			{ t = 15, fx = "heart" },
			{ t = 20.8, fx = "heart" },
			{ t = 34.2, fx = "fade_out", d = 1.6 },
		},
	},
	c3_bound = {
		id = "c3_bound",
		music = "dread",
		set = "foundry",
		duration = 30,
		actors = join(squadAt({ { -6, 0, 6 }, { -2, 0, 8 }, { 2, 0, 8 }, { 6, 0, 6 } }, 0, "aim"), {
			{ id = "collector", rig = "collector", at = { 0, 0, -8 }, yaw = 180 },
			{ id = "bound", rig = "collector_bound", at = { 0, 0, -8 }, yaw = 180, hidden = true },
			{ id = "heart", rig = "heart", at = { 0, 5, -5.6 } },
		}),
		shots = {
			{ t = 0, d = 4, from = cam(0, 9, 18, 0, 4, -8), to = cam(0, 6, 12, 0, 4, -8) },
			{
				t = 4,
				d = 4.6,
				from = cam(-2, 4.6, -2.4, 0, 5, -8),
				to = cam(-1.2, 4.8, -3.4, 0, 5, -8),
				fov = 48,
				dof = 5,
			},
			{ t = 8.6, d = 2.4, from = cam(-4.6, 4, 3, -6, 4.1, 6), to = cam(-5, 4, 4, -6, 4.1, 6), fov = 44, dof = 3 },
			{
				t = 11,
				d = 5,
				from = cam(2, 4.4, -2, 0, 5, -6),
				to = cam(1, 4.8, -3, 0, 5, -7),
				fov = 44,
				fov2 = 36,
				dof = 4,
			},
			{ t = 16, d = 3, from = cam(0, 5, -2, 0, 5, -7), to = cam(0, 5, -3.4, 0, 5, -7.4), fov = 40, hand = 2 },
			{ t = 19, d = 3.4, from = cam(0, 1.4, 2, 0, 5, -8), to = cam(0, 1, 5, 0, 8, -8), fov = 70, hand = 5 },
			{ t = 22.4, d = 2.6, from = cam(-9, 3, 2, 0, 5, 0), to = cam(-10, 3, 4, 0, 5, 0), hand = 3, roll = -7 },
			{
				t = 25,
				d = 5,
				from = cam(0, 7, 1, 0, 8.6, -8),
				to = cam(0, 7.6, -1.6, 0, 8.8, -8),
				fov = 56,
				fov2 = 42,
				roll = 8,
			},
		},
		acts = {
			{ t = 0.2, a = "collector", act = "pose", pose = "hold" },
			{ t = 11.2, a = "heart", act = "walk", to = { 0, 5.2, -6.4 }, d = 3 },
			{ t = 16.4, a = "heart", act = "walk", to = { 0, 5, -7.9 }, d = 2.4 },
			{ t = 16.4, a = "collector", act = "pose", pose = "raise" },
			{ t = 19, a = "heart", act = "hide" },
			{ t = 19, a = "collector", act = "hide" },
			{ t = 19, a = "bound", act = "show" },
			{ t = 19.1, a = "bound", act = "pose", pose = "raise" },
			{ t = 19.3, a = "squad2", act = "pose", pose = "stagger" },
			{ t = 19.4, a = "squad3", act = "pose", pose = "stagger" },
			{ t = 22.6, a = "bound", act = "pose", pose = "zombie" },
		},
		lines = {
			{
				t = 0.6,
				d = 3.2,
				who = "THE COLLECTOR",
				text = "A heart needs hands to carry it. I have tried so many hands.",
			},
			{
				t = 4.2,
				d = 4.2,
				who = "THE COLLECTOR",
				text = "Abbots. Doctors. All of them broke. Then you came, and you would not break.",
			},
			{ t = 8.7, d = 2.2, who = "{squad1}", text = "You don't get ours." },
			{
				t = 11.2,
				d = 4.4,
				who = "THE COLLECTOR",
				text = "I know. I was going to take yours and put it in here. But I find I am... jealous.",
			},
			{ t = 16.2, d = 2.6, who = "{squad4}", text = "He's putting it in HIMSELF!" },
			{ t = 22.6, d = 2, who = "{squad3}", text = "So that's a lot bigger than before." },
		},
		fx = {
			{ t = 0, fx = "fade_in", d = 1 },
			{ t = 4, fx = "heart" },
			{ t = 11, fx = "heart" },
			{ t = 13, fx = "heart" },
			{ t = 15.2, fx = "riser" },
			{ t = 19, fx = "impact" },
			{ t = 19, fx = "music", text = "boss" },
			{ t = 19.1, fx = "burst", a = "bound" },
			{ t = 19.1, fx = "shake", d = 3 },
			{ t = 20.2, fx = "roar" },
			{ t = 25, fx = "impact" },
			{ t = 25.1, fx = "slam", d = 2.8, text = "THE HEARTBOUND" },
			{ t = 29, fx = "fade_out", d = 0.9 },
		},
	},
	-- Ending 1: the promise was kept.
	c3_goodbye = {
		id = "c3_goodbye",
		music = "hope",
		set = "dawn",
		duration = 42,
		actors = join(squadAt({ { -6, 2.2, 0 }, { -2, 2.2, 1 }, { 2, 2.2, 0 }, { 6, 2.2, 1 } }, 180, "sit"), {
			{ id = "marta", rig = "marta_ghost", at = { 8, 0, 12 }, yaw = 0 },
			{ id = "jonas", rig = "marta_ghost", at = { 22, 0, 30 }, yaw = 0, hidden = true },
		}),
		shots = {
			{ t = 0, d = 7, from = cam(-34, 7, 22, 0, 4, 0), to = cam(-16, 6, 20, 0, 4, 0) },
			{ t = 7, d = 5, from = cam(0, 5, 12, 0, 4, 0), to = cam(0, 4.6, 9.6, 0, 4, 0) },
			{
				t = 12,
				d = 4,
				from = cam(4.4, 5, 4.4, 6, 4.4, 1),
				to = cam(4.8, 4.9, 3.6, 6, 4.4, 1),
				fov = 44,
				dof = 3,
			},
			{ t = 16, d = 6, from = cam(6, 4.2, 8, 8, 4.3, 12), to = cam(6.6, 4.3, 9, 8, 4.4, 12), fov = 42, dof = 4 },
			{ t = 22, d = 5, from = cam(4.6, 4.8, 4, 6, 4.4, 1), to = cam(5, 4.8, 3.4, 6, 4.4, 1), fov = 40, dof = 3 },
			{ t = 27, d = 6, from = cam(4, 5, 8, 14, 4, 20), to = cam(4, 6, 6, 16, 4, 22) },
			{ t = 33, d = 9, from = cam(-10, 8, 18, 0, 5, 0), to = cam(-40, 34, 60, 0, 8, -60) },
		},
		acts = {
			{ t = 26.5, a = "jonas", act = "show" },
			{ t = 27, a = "marta", act = "face", yaw = 150 },
			{ t = 27.2, a = "marta", act = "walk", to = { 21, 0, 28.5 }, d = 5.2 },
			{ t = 32.6, a = "marta", act = "hide" },
			{ t = 32.6, a = "jonas", act = "hide" },
		},
		lines = {
			{
				t = 1.5,
				d = 4.4,
				who = "",
				text = "For the first time in a hundred years, nothing under the ground had a pulse.",
			},
			{ t = 7.4, d = 2, who = "{squad1}", text = "Everybody whole?" },
			{ t = 9.5, d = 2.3, who = "{squad3}", text = "Define whole." },
			{ t = 12.3, d = 3.2, who = "{squad4}", text = "She's here. She's still here. Just for a minute." },
			{ t = 16.3, d = 5, who = "MARTA", text = "I forgot how loud the birds are. I forgot there were birds." },
			{ t = 22.2, d = 4.2, who = "{squad4}", text = "Is it dark? Where you're going?" },
			{
				t = 27.2,
				d = 4.8,
				who = "MARTA",
				text = "No. Jonas is there. He's waiting by the well. He looks so young.",
			},
		},
		fx = {
			{ t = 0, fx = "fade_in", d = 2.5 },
			{ t = 34.6, fx = "title", d = 5, text = "THE END|THE BELL IS SILENT" },
			{ t = 40, fx = "fade_out", d = 1.8 },
		},
	},
	-- Ending 2: they kept an ember.
	c3_ember = {
		id = "c3_ember",
		music = "sad",
		set = "dawn",
		duration = 36,
		actors = join(squadAt({ { -6, 2.2, 0 }, { -2, 2.2, 1 }, { 2, 2.2, 0 }, { 6, 2.2, 1 } }, 180, "sit"), {
			{ id = "ember", rig = "heart_half", at = { -5.2, 4, 1.6 }, hidden = true },
			{ id = "marta", rig = "marta_ghost", at = { -6, 0, 14 }, yaw = 0, hidden = true },
		}),
		shots = {
			{ t = 0, d = 6, from = cam(-34, 7, 22, 0, 4, 0), to = cam(-16, 6, 20, 0, 4, 0) },
			{ t = 6, d = 4, from = cam(1, 5, 5, 2, 4.4, 0), to = cam(1.4, 4.9, 4, 2, 4.4, 0), fov = 46, dof = 4 },
			{
				t = 10,
				d = 5,
				from = cam(-4, 4.6, 6, -6, 4.2, 0),
				to = cam(-4.6, 4.6, 5, -6, 4.2, 0.4),
				fov = 46,
				dof = 4,
			},
			{
				t = 15,
				d = 4.6,
				from = cam(-4.4, 4.4, 8, -6, 4.2, 14),
				to = cam(-5, 4.4, 10, -6, 4.4, 14),
				fov = 44,
				dof = 4,
			},
			{
				t = 19.6,
				d = 4.4,
				from = cam(-8, 4.6, 5, -6, 4.5, 0),
				to = cam(-7, 4.6, 4, -6, 4.6, 0),
				fov = 42,
				dof = 4,
				roll = 6,
			},
			{
				t = 24,
				d = 3,
				from = cam(-6, 4.6, 4.6, -6, 4.4, 0),
				to = cam(-6, 4.7, 3, -6, 4.4, 0),
				fov = 40,
				fov2 = 28,
			},
			{ t = 27, d = 9, from = cam(-14, 9, 22, 0, 5, 0), to = cam(-44, 40, 66, 0, 8, -60) },
		},
		acts = {
			{ t = 10.4, a = "squad1", act = "pose", pose = "sit_hold" },
			{ t = 10.8, a = "ember", act = "show" },
			{ t = 15, a = "marta", act = "show" },
			{ t = 19.4, a = "marta", act = "hide" },
			{ t = 24.4, a = "squad1", act = "glow" },
		},
		lines = {
			{ t = 1.2, d = 4, who = "", text = "Every dead thing in Ashfall lay down. Every one but one." },
			{ t = 6.2, d = 3.4, who = "{squad3}", text = "So we won. Right? This is what winning looks like?" },
			{ t = 10.4, d = 4, who = "{squad1}", text = "It's just an ember. It's small. It can't hurt anybody." },
			{
				t = 15.2,
				d = 4,
				who = "MARTA",
				text = "I asked you for one thing. I'll remember. I'll remember for a very long time.",
			},
			{ t = 20, d = 3.2, who = "{squad2}", text = "{squad1}? Your eyes." },
		},
		fx = {
			{ t = 0, fx = "fade_in", d = 2 },
			{ t = 11, fx = "heart" },
			{ t = 12.6, fx = "heart" },
			{ t = 15, fx = "whisper" },
			{ t = 20, fx = "heart" },
			{ t = 21.4, fx = "riser" },
			{ t = 24.4, fx = "heart" },
			{ t = 26.2, fx = "impact" },
			{ t = 26.4, fx = "bell" },
			{ t = 28.4, fx = "title", d = 5, text = "THE END?|THE HEART REMEMBERS" },
			{ t = 34, fx = "fade_out", d = 1.8 },
		},
	},
	------------------------------------------------------------------------------------------------ D-139 CHAPTER 4
	-- "The Last One". Ruth, Diego and Wren are themselves here (never a player seat); squad1 is you.
	c4_count = {
		id = "c4_count",
		set = "village",
		music = "hunt",
		duration = 26,
		actors = {
			{ id = "squad1", rig = "squad", at = { -4, 0, 12 }, yaw = 0, prop = "gun" },
			{ id = "ruth", rig = "survivor2", at = { -8, 0, 14 }, prop = "gun" },
			{ id = "diego", rig = "survivor3", at = { 4, 0, 13 }, prop = "gun" },
			{ id = "wren", rig = "survivor4", at = { 0, 0, 11 } },
			{ id = "d1", rig = "turned", at = { -14, 0, -22 }, pose = "zombie", yaw = 180 },
			{ id = "d2", rig = "turned", at = { -6, 0, -24 }, pose = "zombie", yaw = 180 },
			{ id = "d3", rig = "turned", at = { 18, 0, -20 }, pose = "zombie", yaw = 180 },
			{ id = "d4", rig = "turned", at = { 22, 0, -14 }, pose = "zombie", yaw = 180 },
		},
		shots = {
			{ t = 0, d = 6, from = cam(0, 46, 90, 0, 14, -30), to = cam(0, 34, 64, 0, 14, -30) },
			{ t = 6, d = 5, from = cam(6, 4, 4, -2, 4, 12), to = cam(4.6, 4, 5, -2, 4, 12), fov = 55, hand = 1 },
			{ t = 11, d = 5, from = cam(-12, 4, 6, -3, 4.4, 12), to = cam(-10, 4, 7, -3, 4.4, 12), fov = 50, hand = 1 },
			{ t = 16, d = 5, from = cam(-2, 3, 17, 0, 4, -20), to = cam(-2, 2.4, 15.5, 0, 4, -20), fov = 60, hand = 2 },
			{ t = 21, d = 5, from = cam(0, 1.4, 2, -1, 5, 13), to = cam(0, 1.2, 3.6, -1, 5, 13), fov = 62, roll = 3 },
		},
		acts = {
			{ t = 16, a = "d1", act = "walk", to = { -8, 0, -2 }, d = 9 },
			{ t = 16, a = "d2", act = "walk", to = { -3, 0, -4 }, d = 9 },
			{ t = 16, a = "d3", act = "walk", to = { 8, 0, -4 }, d = 9 },
			{ t = 16, a = "d4", act = "walk", to = { 12, 0, 0 }, d = 9 },
			{ t = 19, a = "squad1", act = "pose", pose = "aim" },
			{ t = 19.4, a = "ruth", act = "pose", pose = "aim" },
			{ t = 19.8, a = "diego", act = "pose", pose = "aim" },
		},
		lines = {
			{
				t = 0.8,
				d = 4.6,
				who = "",
				text = "Three weeks ago, the Heart burned. Since then, every night, a voice on the radio reads one number.",
			},
			{ t = 6.2, d = 4, who = "THE RADIO", text = "Tonight's world count of the dead... two hundred and six." },
			{ t = 10.6, d = 2.2, who = "DIEGO", text = "Two hundred? In which city?" },
			{ t = 13, d = 2.8, who = "THE RADIO", text = "...In the world." },
			{ t = 16.2, d = 3, who = "RUTH", text = "And every single one of them is walking here." },
			{ t = 19.4, d = 3, who = "WREN", text = "They're going home. Back to where the first one got up." },
			{ t = 22.8, d = 2.8, who = "{squad1}", text = "Then we end it where it started." },
		},
		fx = {
			{ t = 0, fx = "fade_in", d = 2 },
			{ t = 3, fx = "bell" },
			{ t = 13.2, fx = "heart" },
			{ t = 16, fx = "roar" },
			{ t = 21.5, fx = "riser" },
			{ t = 25.3, fx = "impact" },
			{ t = 25.4, fx = "black", d = 0.6 },
		},
	},
	c4_quiet = {
		id = "c4_quiet",
		set = "camp",
		music = "calm",
		duration = 47,
		actors = {
			{ id = "squad1", rig = "squad", at = { -4.6, 0, 18 }, yaw = -90, pose = "sit" },
			{ id = "ruth", rig = "survivor2", at = { 0, 0, 13.4 }, yaw = 180, pose = "sit" },
			{ id = "diego", rig = "survivor3", at = { 4.6, 0, 18 }, yaw = 90, pose = "sit" },
			{ id = "wren", rig = "survivor4", at = { 0, 0, 22.6 }, yaw = 0, pose = "sit" },
		},
		shots = {
			{ t = 0, d = 7, from = cam(0, 40, 80, 0, 6, 10), to = cam(0, 28, 62, 0, 4, 14) },
			{ t = 7, d = 6, from = cam(-10, 5, 26, 0, 2.6, 18), to = cam(-8, 4.6, 27, 0, 2.6, 18), fov = 60 },
			{ t = 13, d = 8, from = cam(-1, 3.4, 18.6, 4.6, 3, 18), to = cam(-0.4, 3.4, 18.4, 4.6, 3, 18), fov = 46 },
			{ t = 21, d = 8, from = cam(0.8, 3.4, 19.4, 0, 3, 13.4), to = cam(0.4, 3.4, 18.6, 0, 3, 13.4), fov = 46 },
			{
				t = 29,
				d = 11,
				from = cam(-0.8, 3.4, 16.6, 0, 3, 22.6),
				to = cam(-0.4, 3.4, 17.4, 0, 3, 22.6),
				fov = 46,
			},
			{ t = 40, d = 7, from = cam(0, 6, 32, 0, 3, 16), to = cam(0, 26, 56, 0, 10, -10) },
		},
		acts = {
			{ t = 13.4, a = "diego", act = "pose", pose = "point" },
			{ t = 18, a = "diego", act = "pose", pose = "sit" },
		},
		lines = {
			{
				t = 1.5,
				d = 4.4,
				who = "",
				text = "The last two hundred fell in one night. And then, for the first time in a hundred years... quiet.",
			},
			{ t = 7.2, d = 3, who = "THE RADIO", text = "World count: zero. That is nine nights now. Zero." },
			{ t = 10.4, d = 2.2, who = "DIEGO", text = "I'm never going to get tired of that." },
			{ t = 13.2, d = 4.4, who = "DIEGO", text = "I'm opening a diner. By the water. One thing on the menu." },
			{ t = 17.8, d = 1.2, who = "RUTH", text = "Peaches." },
			{ t = 19.2, d = 1.6, who = "DIEGO", text = "PEACHES!" },
			{
				t = 21.4,
				d = 4.2,
				who = "RUTH",
				text = "There are eleven kids in that cellar who've never seen a school.",
			},
			{ t = 25.8, d = 3, who = "RUTH", text = "I'm going to teach them to read. That's all. That's the plan." },
			{ t = 29.4, d = 2.2, who = "WREN", text = "I've never seen the sea." },
			{ t = 31.8, d = 2, who = "{squad1}", text = "I'll take you. I promise." },
			{
				t = 34.2,
				d = 5.4,
				who = "WREN",
				text = "You know how I fall asleep? I count you all. One. Two. Three. Four. Then I know I can close my eyes.",
			},
			{ t = 41, d = 4.6, who = "", text = "It was the last good night." },
		},
		fx = {
			{ t = 0, fx = "fade_in", d = 3 },
			{ t = 2, fx = "title", d = 4, text = "NINETY DAYS LATER|" },
			{ t = 45, fx = "fade_out", d = 1.9 },
		},
	},
	c4_one = {
		id = "c4_one",
		set = "camp",
		music = "sad",
		duration = 16,
		actors = {
			{ id = "squad1", rig = "squad", at = { -4.6, 0, 18 }, yaw = -90, pose = "sit" },
			{ id = "ruth", rig = "survivor2", at = { 0, 0, 13.4 }, yaw = 180, pose = "sit" },
			{ id = "diego", rig = "survivor3", at = { 4.6, 0, 18 }, yaw = 90, pose = "sit" },
			{ id = "wren", rig = "survivor4", at = { 0, 0, 22.6 }, yaw = 0, pose = "sit" },
		},
		shots = {
			{ t = 0, d = 6, from = cam(9, 5, 25, 0, 3, 18), to = cam(7.4, 4.4, 24, 0, 3, 18), fov = 56 },
			{ t = 6, d = 5, from = cam(-0.6, 3.4, 17, 0, 3, 22.6), to = cam(-0.4, 3.4, 18, 0, 3, 22.6), fov = 42 },
			{ t = 11, d = 5, from = cam(0, 3, 34, 0, 18, -34), to = cam(0, 4, 30, 0, 20, -34), roll = 4 },
		},
		acts = {
			{ t = 1, a = "diego", act = "pose", pose = "cheer" },
			{ t = 5.2, a = "diego", act = "pose", pose = "sit" },
			{ t = 11, a = "squad1", act = "pose", pose = "idle" },
		},
		lines = {
			{ t = 0.6, d = 3.4, who = "DIEGO", text = "To the corner table! To nobody having to run, ever again!" },
			{ t = 4.4, d = 2.2, who = "THE RADIO", text = "...Correction to tonight's count." },
			{ t = 7, d = 2, who = "THE RADIO", text = "One." },
			{ t = 9.2, d = 1.6, who = "WREN", text = "One? ...Where?" },
			{ t = 11.6, d = 3, who = "THE RADIO", text = "Hollowmere." },
		},
		fx = {
			{ t = 0, fx = "fade_in", d = 1 },
			{ t = 4.2, fx = "ring" },
			{ t = 7.2, fx = "heart" },
			{ t = 8.4, fx = "heart" },
			{ t = 11.6, fx = "impact" },
			{ t = 11.8, fx = "bell" },
			{ t = 15, fx = "fade_out", d = 1 },
		},
	},
	c4_bite = {
		id = "c4_bite",
		set = "village_dusk",
		music = "sad",
		duration = 50,
		actors = {
			{ id = "squad1", rig = "squad", at = { -4, 0, 4 }, yaw = 0, prop = "gun" },
			{ id = "wren", rig = "survivor4", at = { 0, 0, 0 }, yaw = 0 },
			{ id = "last", rig = "last_one", at = { 0, 0, -5 }, pose = "kneel", yaw = 180 },
			{ id = "ruth", rig = "survivor2", at = { -8, 0, 22 }, yaw = 0 },
			{ id = "diego", rig = "survivor3", at = { -4, 0, 24 }, yaw = 0 },
		},
		shots = {
			{ t = 0, d = 7, from = cam(7, 4, 4, 0, 2.6, -3), to = cam(5.6, 3.6, 2.6, 0, 2.6, -3), fov = 55 },
			{
				t = 7,
				d = 7,
				from = cam(0.8, 3, 1.2, 0, 2.4, -5),
				to = cam(0.6, 2.8, 0.2, 0, 2.4, -5),
				fov = 44,
				dof = 5,
			},
			{ t = 14, d = 6, from = cam(-7, 3, -5, 0, 3.4, -1), to = cam(-6, 3, -5, 0, 3.4, -1.4), fov = 50 },
			{ t = 20, d = 1.6, from = cam(6, 3.4, 2, 0, 3, -3), to = cam(7, 3.4, 1, 0, 3, -3), hand = 4, roll = 8 },
			{
				t = 21.6,
				d = 2.4,
				from = cam(7, 3.2, -8, -0.4, 3.6, -3),
				to = cam(6, 3.2, -7.6, -0.4, 3.6, -3),
				fov = 46,
				hand = 3,
			},
			{ t = 24.0, d = 6, from = cam(6, 6, 8, 0, 2, -3), to = cam(5, 9, 10, 0, 2, -3) },
			{ t = 30.0, d = 8, from = cam(0, 14, 40, 0, 12, -30), to = cam(0, 20, 46, 0, 18, -34), fov = 60 },
			{
				t = 38.0,
				d = 12,
				from = cam(-5.4, 4, 4, 0.3, 4, -2.8),
				to = cam(-4.2, 4, 3, 0, 4, -2.8),
				fov = 46,
				dof = 6,
			},
		},
		acts = {
			{ t = 1, a = "wren", act = "pose", pose = "aim" },
			{ t = 5, a = "wren", act = "pose", pose = "idle" },
			{ t = 14, a = "wren", act = "walk", to = { 1.6, 0, -2.2 }, d = 2 },
			{ t = 17, a = "wren", act = "pose", pose = "kneel" },
			{ t = 20, a = "last", act = "pose", pose = "lunge" },
			{ t = 20, a = "squad1", act = "walk", to = { -1, 0, -3.2 }, d = 0.9 },
			{ t = 20.2, a = "last", act = "walk", to = { -0.8, 0, -5 }, d = 0.8 },
			{ t = 21.2, a = "squad1", act = "pose", pose = "stagger" },
			{ t = 21.2, a = "wren", act = "pose", pose = "cower" },
			{ t = 22.8, a = "squad1", act = "pose", pose = "aim" },
			{ t = 23.6, a = "last", act = "pose", pose = "fall" },
			{ t = 27, a = "squad1", act = "pose", pose = "idle" },
			{ t = 26, a = "wren", act = "pose", pose = "idle" },
			{ t = 31, a = "ruth", act = "pose", pose = "cheer" },
			{ t = 31.5, a = "diego", act = "pose", pose = "cheer" },
			{ t = 38.5, a = "squad1", act = "pose", pose = "hold" },
			{ t = 38.5, a = "wren", act = "face", yaw = 30 },
			{ t = 42, a = "squad1", act = "face", yaw = 180 },
		},
		lines = {
			{ t = 0.6, d = 3, who = "WREN", text = "That's it? That's the last one on Earth?" },
			{ t = 4, d = 2.6, who = "{squad1}", text = "It's not even fighting." },
			{ t = 7.4, d = 3.6, who = "WREN", text = "He's wearing a wedding ring. He's just... some old man." },
			{ t = 11.2, d = 2.6, who = "WREN", text = "Somebody should close his eyes." },
			{ t = 17.4, d = 2.2, who = "WREN", text = "It's okay. You can stop walking now." },
			{ t = 20.1, d = 1.2, who = "{squad1}", text = "WREN!" },
			{ t = 24.4, d = 3.4, who = "WREN", text = "You pushed me. You... are you okay?! Are you okay?!" },
			{
				t = 30.4,
				d = 3.2,
				who = "THE RADIO",
				text = "World count... zero. Zero. It's over. Ladies and gentlemen, it's OVER!",
			},
			{ t = 34, d = 3.4, who = "DIEGO", text = "WE DID IT! WE DID IT! IT'S OVER!" },
			{ t = 38.8, d = 3, who = "WREN", text = "Did it get you?" },
			{ t = 42.2, d = 2.6, who = "{squad1}", text = "(pulling the sleeve down) Not a scratch." },
			{ t = 45.4, d = 4, who = "", text = "It was the only lie you ever told her." },
		},
		fx = {
			{ t = 0, fx = "fade_in", d = 1.5 },
			{ t = 1, fx = "heart" },
			{ t = 12, fx = "heart" },
			{ t = 18.6, fx = "riser" },
			{ t = 21.2, fx = "impact" },
			{ t = 21.2, fx = "burst", a = "squad1" },
			{ t = 21.3, fx = "shake", d = 1.2 },
			{ t = 21.4, fx = "sting" },
			{ t = 22.8, fx = "shoot", d = 0.8, a = "squad1" },
			{ t = 30, fx = "bell" },
			{ t = 33, fx = "bell" },
			{ t = 36, fx = "bell" },
			{ t = 39, fx = "heart" },
			{ t = 42, fx = "heart" },
			{ t = 43.5, fx = "heart" },
			{ t = 44.6, fx = "heart" },
			{ t = 48, fx = "fade_out", d = 1.9 },
		},
	},
	c4_turn = {
		id = "c4_turn",
		set = "camp",
		music = "sad",
		duration = 55,
		actors = {
			{ id = "squad1", rig = "squad", at = { -5, 0, 10 }, yaw = 180 },
			{ id = "ruth", rig = "survivor2", at = { 4, 0, 21 }, yaw = 30 },
			{ id = "diego", rig = "survivor3", at = { -1.6, 0, 23 }, yaw = 0 },
			{ id = "wren", rig = "survivor4", at = { 0.6, 0, 20.6 }, yaw = 20, pose = "hold" },
		},
		shots = {
			{ t = 0, d = 8, from = cam(4, 4, 15, 0.6, 3.6, 21), to = cam(3, 4, 15.6, 0.6, 3.6, 21), fov = 46 },
			{ t = 8, d = 6, from = cam(-9, 4, 5, -4, 3.6, 12), to = cam(-8, 4, 5.6, -4, 3.6, 12), fov = 48 },
			{ t = 14, d = 9, from = cam(7, 4, 12, -2, 3.4, 15), to = cam(6, 4, 11, -2, 3.4, 15), fov = 55 },
			{ t = 23, d = 8, from = cam(-0.4, 3.8, 13.6, 4, 4, 21), to = cam(0.4, 3.8, 14.6, 4, 4, 21), fov = 46 },
			{ t = 31, d = 11, from = cam(-6, 4.4, 20, -2, 3.6, 14), to = cam(-5.6, 4, 19, -2, 3.6, 14), fov = 44 },
			{
				t = 42,
				d = 7,
				from = cam(2, 4, 14.6, -5, 4.2, 10),
				to = cam(0.4, 4, 13.6, -5, 4.2, 10),
				fov = 48,
				fov2 = 34,
			},
			{
				t = 49,
				d = 6,
				from = cam(4, 3.4, 17, -5, 4.2, 10),
				to = cam(1, 3.4, 14.6, -5, 4.2, 10),
				hand = 3,
				roll = -6,
			},
		},
		acts = {
			{ t = 13, a = "wren", act = "walk", to = { -2.4, 0, 15.4 }, d = 3 },
			{ t = 22, a = "ruth", act = "face", yaw = 42 },
			{ t = 23, a = "ruth", act = "pose", pose = "aim" },
			{ t = 28.5, a = "ruth", act = "pose", pose = "idle" },
			{ t = 31, a = "squad1", act = "pose", pose = "kneel" },
			{ t = 45, a = "squad1", act = "pose", pose = "stagger" },
			{ t = 47.6, a = "squad1", act = "glow" },
			{ t = 49, a = "wren", act = "walk", to = { -1, 0, 20 }, d = 2 },
			{ t = 49, a = "squad1", act = "pose", pose = "zombie" },
		},
		lines = {
			{ t = 1, d = 2.6, who = "WREN", text = "I found three letters. One each." },
			{ t = 4, d = 3.6, who = "WREN", text = "Why would you write us letters? We're all right here." },
			{ t = 8.4, d = 2.4, who = "RUTH", text = "...Show me your arm." },
			{ t = 11.2, d = 2.6, who = "RUTH", text = "SHOW ME YOUR ARM." },
			{ t = 14.6, d = 2.8, who = "DIEGO", text = "No. No no no. It's over. We WON." },
			{ t = 18, d = 4.4, who = "{squad1}", text = "The last bite on Earth. How's that for luck." },
			{ t = 23.2, d = 3.4, who = "RUTH", text = "I promised you. If it ever came to it, I promised I would..." },
			{ t = 27, d = 3, who = "RUTH", text = "I can't. I can't do it. I can't." },
			{ t = 31.6, d = 3.6, who = "WREN", text = "You were supposed to take me to the sea." },
			{ t = 35.8, d = 2.4, who = "{squad1}", text = "Count us, Wren." },
			{ t = 38.6, d = 3, who = "WREN", text = "One. Two. Three..." },
			{ t = 42.4, d = 2.2, who = "WREN", text = "Three..." },
			{ t = 45.4, d = 2, who = "{squad1}", text = "Run." },
			{ t = 48.6, d = 3.2, who = "DIEGO", text = "Hey. HEY! Buddy! It's us! IT'S US!" },
		},
		fx = {
			{ t = 0, fx = "fade_in", d = 1.5 },
			{ t = 9, fx = "heart" },
			{ t = 14, fx = "heart" },
			{ t = 31, fx = "heart" },
			{ t = 36, fx = "heart" },
			{ t = 40, fx = "heart" },
			{ t = 42, fx = "heart" },
			{ t = 44, fx = "heart" },
			{ t = 45, fx = "riser" },
			{ t = 47.6, fx = "impact" },
			{ t = 47.8, fx = "roar" },
			{ t = 49, fx = "shake", d = 3 },
			{ t = 53, fx = "slam", text = "RUN" },
			{ t = 54.2, fx = "black", d = 0.8 },
		},
	},
	c4_rise = {
		id = "c4_rise",
		set = "village_red",
		music = "dread",
		duration = 47,
		actors = {
			{ id = "squad1", rig = "squad", at = { 0, 0, 0 }, yaw = 0, pose = "kneel" },
			{ id = "diego", rig = "survivor3", at = { -3, 0, -3 }, pose = "fall", yaw = 60 },
			{ id = "ruth", rig = "survivor2", at = { 3, 0, -2.4 }, pose = "fall", yaw = -50 },
			{ id = "wren", rig = "survivor4", at = { 0, 0, -20 }, yaw = 180, prop = "gun" },
			{ id = "beast", rig = "last_heart", at = { 0, 0, 0 }, yaw = 0, pose = "stagger", hidden = true },
		},
		shots = {
			{ t = 0, d = 9, from = cam(0, 14, 8, 0, 1, -2), to = cam(0, 8, 7, 0, 2, -2), fov = 55 },
			{ t = 9, d = 8, from = cam(3, 3.4, -13, 0, 4, -20), to = cam(2.4, 3.4, -14, 0, 4, -20), fov = 46 },
			{ t = 17, d = 6, from = cam(6, 3, -12, 0, 24, -36), to = cam(5, 2, -10, 0, 30, -36), roll = 5 },
			{ t = 23, d = 6, from = cam(0, 3, -6, 0, 3, 0), to = cam(0, 3, -5, 0, 3.4, 0), fov = 50, hand = 3 },
			{
				t = 29,
				d = 8,
				from = cam(6, 1.6, -9, 0, 7, 0),
				to = cam(4, 1.4, -8, 0, 8, 0),
				fov = 66,
				roll = -5,
				hand = 2,
			},
			{ t = 37, d = 10, from = cam(0, 30, -70, 0, 6, 0), to = cam(0, 40, -90, 0, 10, 0) },
		},
		acts = {
			{ t = 5, a = "squad1", act = "face", yaw = 40 },
			{ t = 9.5, a = "wren", act = "pose", pose = "aim" },
			{ t = 14.4, a = "wren", act = "pose", pose = "idle" },
			{ t = 17, a = "wren", act = "hide" },
			{ t = 23, a = "squad1", act = "pose", pose = "stagger" },
			{ t = 28, a = "squad1", act = "glow" },
			{ t = 29, a = "squad1", act = "hide" },
			{ t = 29, a = "beast", act = "show" },
			{ t = 29.4, a = "beast", act = "pose", pose = "cheer" },
			{ t = 34, a = "beast", act = "pose", pose = "zombie" },
		},
		lines = {
			{
				t = 1,
				d = 3.6,
				who = "",
				text = "Diego wanted a diner. Ruth wanted to teach eleven children how to read.",
			},
			{
				t = 5,
				d = 3.6,
				who = "",
				text = "You can still feel it. That is the cruel part. You can feel all of it.",
			},
			{ t = 9.6, d = 2, who = "WREN", text = "One..." },
			{ t = 12, d = 4.4, who = "WREN", text = "I count one." },
			{ t = 17.6, d = 4.8, who = "THE HEART", text = "YOU BURNED MY HEART. SO I WILL USE YOURS." },
			{ t = 37.4, d = 3.2, who = "WREN", text = "(on the radio) This is Wren. World count... one." },
			{
				t = 41,
				d = 4.4,
				who = "WREN",
				text = "Anyone who is still out there. Come to Hollowmere. Bring everything you have.",
			},
		},
		fx = {
			{ t = 0, fx = "fade_in", d = 2 },
			{ t = 2, fx = "heart" },
			{ t = 6, fx = "heart" },
			{ t = 17.4, fx = "bell" },
			{ t = 19.4, fx = "bell" },
			{ t = 21.4, fx = "bell" },
			{ t = 21.5, fx = "whisper" },
			{ t = 26, fx = "riser" },
			{ t = 29, fx = "impact" },
			{ t = 29, fx = "burst", a = "beast" },
			{ t = 29.2, fx = "roar" },
			{ t = 29.2, fx = "shake", d = 4 },
			{ t = 29, fx = "music", text = "boss" },
			{ t = 31.5, fx = "slam", text = "THE LAST HEART" },
			{ t = 45.5, fx = "fade_out", d = 1.4 },
		},
	},
	c4_mercy = {
		id = "c4_mercy",
		set = "village_red",
		music = "sad",
		duration = 52,
		actors = {
			{ id = "squad1", rig = "squad", at = { 0, 0, 0 }, yaw = 0, pose = "kneel", hidden = true },
			{ id = "beast", rig = "last_heart", at = { 0, 0, 0 }, yaw = 0, pose = "kneel" },
			{ id = "wren", rig = "survivor4", at = { 0, 0, -9 }, yaw = 180, pose = "aim", prop = "gun" },
			{ id = "s1", rig = "soldier", at = { -7, 0, -13 }, yaw = 160, pose = "aim", prop = "gun" },
			{ id = "s2", rig = "scientist", at = { 7, 0, -13 }, yaw = 200, pose = "aim", prop = "gun" },
		},
		shots = {
			{ t = 0, d = 8, from = cam(0, 4, -16, 0, 4, 0), to = cam(0, 4, -13.6, 0, 4, 0), fov = 55 },
			{ t = 8, d = 7, from = cam(6, 4, -7, 0, 3.6, -1), to = cam(5, 3.6, -5, 0, 3.4, 0), fov = 48 },
			{ t = 15, d = 9, from = cam(5, 3.4, -2, 0, 3.8, -8), to = cam(4.4, 3.4, -3, 0, 3.8, -6), fov = 46 },
			{
				t = 24,
				d = 8,
				from = cam(-4.6, 3, -5, 0, 2.6, 0),
				to = cam(-4.4, 2.8, -3, 0, 2.6, 0),
				fov = 42,
				dof = 5,
			},
			{ t = 32, d = 10, from = cam(-7.6, 4, 3.4, 0, 3.9, -2), to = cam(-6.6, 3.8, 2.4, 0, 3.9, -1.8), fov = 44 },
			{ t = 42, d = 10, from = cam(0, 12, -18, 0, 2, -2), to = cam(0, 34, -30, 0, 2, -2) },
		},
		acts = {
			{ t = 8, a = "beast", act = "hide" },
			{ t = 8, a = "squad1", act = "show" },
			{ t = 8.4, a = "squad1", act = "glow" },
			{ t = 8.8, a = "wren", act = "pose", pose = "idle" },
			{ t = 15, a = "wren", act = "walk", to = { 0, 0, -3 }, d = 5 },
			{ t = 21, a = "wren", act = "pose", pose = "kneel" },
			{ t = 32, a = "wren", act = "pose", pose = "hold" },
			{ t = 43.5, a = "squad1", act = "pose", pose = "fall" },
			{ t = 45, a = "s1", act = "pose", pose = "bow" },
			{ t = 45.4, a = "s2", act = "pose", pose = "bow" },
		},
		lines = {
			{ t = 1, d = 3, who = "SOLDIER", text = "It stopped. Why did it stop? TAKE THE SHOT!" },
			{ t = 4.4, d = 2.4, who = "WREN", text = "Nobody fires. NOBODY." },
			{ t = 9, d = 2.2, who = "{squad1}", text = "...Wren." },
			{ t = 11.6, d = 2.6, who = "{squad1}", text = "...Count." },
			{
				t = 16,
				d = 4.4,
				who = "WREN",
				text = "You carried me out of Ashfall. You kept saying it. 'I've got you. I've got you.'",
			},
			{ t = 24.4, d = 2.4, who = "WREN", text = "One." },
			{ t = 27, d = 2, who = "WREN", text = "Two. Three." },
			{ t = 29.6, d = 2, who = "WREN", text = "...Four. I count four." },
			{ t = 33, d = 3.4, who = "WREN", text = "You can close your eyes now." },
			{ t = 37.4, d = 3, who = "WREN", text = "I've got you." },
			{ t = 45.4, d = 4, who = "THE RADIO", text = "World count... zero." },
		},
		fx = {
			{ t = 0, fx = "fade_in", d = 1.5 },
			{ t = 2, fx = "heart" },
			{ t = 5, fx = "heart" },
			{ t = 8, fx = "flash" },
			{ t = 12, fx = "heart" },
			{ t = 20, fx = "heart" },
			{ t = 29, fx = "heart" },
			{ t = 36, fx = "heart" },
			{ t = 39, fx = "heart" },
			{ t = 41.4, fx = "black", d = 2.2 },
			{ t = 42.2, fx = "impact" },
			{ t = 44, fx = "bell" },
			{ t = 47, fx = "bell" },
			{ t = 50, fx = "fade_out", d = 1.9 },
		},
	},
	c4_fight = {
		id = "c4_fight",
		set = "village_red",
		music = "boss",
		duration = 36,
		actors = {
			{ id = "squad1", rig = "squad", at = { 0, 0, 0 }, yaw = 0, pose = "kneel", hidden = true },
			{ id = "beast", rig = "last_heart", at = { 0, 0, 0 }, yaw = 0, pose = "kneel" },
			{ id = "wren", rig = "survivor4", at = { 0, 0, -9 }, yaw = 180, pose = "aim", prop = "gun" },
			{ id = "s1", rig = "soldier", at = { -7, 0, -13 }, yaw = 160, pose = "aim", prop = "gun" },
			{ id = "s2", rig = "scientist", at = { 7, 0, -13 }, yaw = 200, pose = "aim", prop = "gun" },
		},
		shots = {
			{ t = 0, d = 5, from = cam(6, 2, -6, 0, 6, 0), to = cam(5, 2, -5, 0, 6, 0), hand = 3, roll = 6 },
			{ t = 5, d = 4, from = cam(0, 3, -15, 0, 5, 0), to = cam(0, 3, -13, 0, 5, -2), hand = 4 },
			{ t = 9, d = 7, from = cam(5, 4, -8, 0, 4, -5), to = cam(4.4, 4, -7.4, 0, 4, -5), fov = 48, dof = 5 },
			{ t = 16, d = 10, from = cam(-5, 4, -8, 0, 4, -5), to = cam(-4.6, 3.8, -6, 0, 3.8, -5), fov = 44 },
			{ t = 26, d = 10, from = cam(0, 12, -22, 0, 2, -4), to = cam(0, 34, -34, 0, 2, -4) },
		},
		acts = {
			{ t = 0.4, a = "beast", act = "pose", pose = "cheer" },
			{ t = 5, a = "beast", act = "pose", pose = "lunge" },
			{ t = 5, a = "beast", act = "walk", to = { 0, 0, -4.6 }, d = 2 },
			{ t = 7.2, a = "wren", act = "pose", pose = "cower" },
			{ t = 9, a = "beast", act = "pose", pose = "hold" },
			{ t = 17, a = "wren", act = "pose", pose = "idle" },
			{ t = 22, a = "wren", act = "pose", pose = "aim" },
			{ t = 26.6, a = "beast", act = "pose", pose = "fall" },
			{ t = 30, a = "s1", act = "pose", pose = "bow" },
			{ t = 30.4, a = "s2", act = "pose", pose = "bow" },
		},
		lines = {
			{ t = 1, d = 3, who = "THE HEART", text = "KILL HER. AND THEN IT IS QUIET." },
			{ t = 5.2, d = 1.8, who = "SOLDIER", text = "WREN! MOVE!" },
			{ t = 9.4, d = 3.4, who = "", text = "Your hand stopped. One inch from her face." },
			{ t = 13, d = 2.8, who = "", text = "It was the last thing you ever did. And it was you." },
			{ t = 16.6, d = 3, who = "WREN", text = "...There you are." },
			{ t = 20.2, d = 2.4, who = "WREN", text = "One. Two. Three. Four." },
			{ t = 22.8, d = 2.4, who = "WREN", text = "I've got you." },
			{ t = 29.4, d = 4, who = "THE RADIO", text = "World count... zero." },
		},
		fx = {
			{ t = 0, fx = "fade_in", d = 0.6 },
			{ t = 1, fx = "roar" },
			{ t = 4, fx = "riser" },
			{ t = 7.2, fx = "impact" },
			{ t = 7.3, fx = "black", d = 0.4 },
			{ t = 7.6, fx = "music", text = "sad" },
			{ t = 9, fx = "heart" },
			{ t = 12, fx = "heart" },
			{ t = 16, fx = "heart" },
			{ t = 21, fx = "heart" },
			{ t = 25.4, fx = "black", d = 1.6 },
			{ t = 25.6, fx = "impact" },
			{ t = 29, fx = "bell" },
			{ t = 32, fx = "bell" },
			{ t = 34, fx = "fade_out", d = 1.9 },
		},
	},
	c4_sea = {
		id = "c4_sea",
		set = "sea",
		music = "hope",
		duration = 62,
		actors = {
			{ id = "wren", rig = "survivor4", at = { 0, 0, 14 }, yaw = 0 },
			{ id = "k1", rig = "child", at = { -6, 0, 18 }, yaw = 0 },
			{ id = "k2", rig = "child_b", at = { -9, 0, 16 }, yaw = 0 },
			{ id = "k3", rig = "child", at = { 7, 0, 17 }, yaw = 0 },
			{ id = "k4", rig = "child_b", at = { 2.6, 0, 14.6 }, yaw = 20 },
		},
		shots = {
			{ t = 0, d = 9, from = cam(0, 8, 60, 0, 6, 0), to = cam(0, 6, 46, 0, 6, 0), fov = 60 },
			{ t = 9, d = 9, from = cam(-4, 4, 9, 0.6, 3.6, 13), to = cam(-3.4, 4, 9.6, 0.6, 3.6, 13), fov = 46 },
			{ t = 18, d = 8, from = cam(4, 2.4, 13, 0, 1.8, 4), to = cam(3, 2.4, 11, 0, 1.8, 4), fov = 50 },
			{ t = 26, d = 12, from = cam(5, 3, 5, 1.4, 2.6, 9), to = cam(4.6, 3, 5.4, 1.4, 2.6, 9), fov = 44 },
			{ t = 38, d = 12, from = cam(0, 4.6, 18, 0, 3.6, 0), to = cam(0, 4.8, 16.6, 0, 4, -20), fov = 50 },
			{ t = 50, d = 12, from = cam(0, 8, 30, 0, 8, -60), to = cam(0, 40, 70, 0, 14, -120) },
		},
		acts = {
			{ t = 10, a = "wren", act = "walk", to = { 0, 0, 8 }, d = 4 },
			{ t = 18, a = "wren", act = "pose", pose = "kneel" },
			{ t = 26, a = "k4", act = "walk", to = { 2.6, 0, 9 }, d = 2.6 },
			{ t = 38, a = "wren", act = "pose", pose = "idle" },
			{ t = 50, a = "k1", act = "walk", to = { -10, 0, -4 }, d = 4 },
			{ t = 50, a = "k2", act = "walk", to = { -14, 0, -2 }, d = 4 },
			{ t = 50, a = "k3", act = "walk", to = { 12, 0, -3 }, d = 4 },
		},
		lines = {
			{ t = 1.5, d = 4, who = "", text = "Four hundred miles. Nothing in the way any more." },
			{ t = 10.2, d = 3, who = "WREN", text = "You never said it was this loud." },
			{ t = 14.2, d = 3, who = "WREN", text = "It's bigger than the map." },
			{ t = 18.6, d = 3, who = "WREN", text = "Corner table, Diego. I kept it." },
			{ t = 22.2, d = 3.2, who = "WREN", text = "Ruth. They can all write their names now." },
			{ t = 27, d = 2.6, who = "CHILD", text = "Miss Wren? Were they monsters?" },
			{ t = 30.2, d = 2.8, who = "WREN", text = "No. They were people first." },
			{ t = 33.6, d = 1.8, who = "CHILD", text = "And the big one?" },
			{ t = 35.8, d = 2.6, who = "WREN", text = "...That one was my best friend." },
			{ t = 39.4, d = 1.6, who = "WREN", text = "One." },
			{ t = 41.4, d = 1.6, who = "WREN", text = "Two." },
			{ t = 43.4, d = 1.6, who = "WREN", text = "Three." },
			{ t = 46, d = 2.6, who = "WREN", text = "...Four." },
			{
				t = 50.4,
				d = 4,
				who = "THE RADIO",
				text = "This is the last broadcast. World count: zero. Goodnight, everyone. And good morning.",
			},
		},
		fx = {
			{ t = 0, fx = "fade_in", d = 3 },
			{ t = 54.6, fx = "title", d = 5, text = "STAINS OF BLOOD|THE END" },
			{ t = 60, fx = "fade_out", d = 1.9 },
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
		return string.upper(names[i] or CutsceneConfig.SQUAD_NAMES[i] or ("SURVIVOR " .. i))
	end
	return who
end

-- D-130: "{squadN}" inside a spoken line becomes that player's (or survivor's) name.
function Logic.fill(text: string, names: { string }): string
	return (
		string.gsub(text, "{squad(%d)}", function(n: string): string
			local i = tonumber(n) :: number
			local own = CutsceneConfig.SQUAD_NAMES[i] or "Survivor"
			return names[i] or (string.sub(own, 1, 1) .. string.lower(string.sub(own, 2)))
		end)
	)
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
		if f.a and not ids[f.a] then
			return "fx for unknown actor " .. f.a
		end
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
