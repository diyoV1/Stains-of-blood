--!strict
-- AttachmentConfig (D-110, owner request 2026-12-06: "a gun attachment system"). Weapon kits: in the menu (CAMOS >
-- ATTACHMENTS) each gun gets up to MAX_PER_GUN attachments, one per slot; the gun has them whenever you get it (wall,
-- box, start). Idea from BO3 Zombies' weapon kits ([STOCK] feature, our own list, names and numbers: [HYPOTHESIS]).
-- D-121 (owner request 2026-12-07 "add a bunch of attachments like all the scopes", research/game-design/
-- gunsmith-layout.md 9.6): 52 attachments in 9 slots (LASER, ROUNDS and REAR GRIP added), up to 5 per gun, every
-- one a trade-off. The 18 older ids are kept (saved kits stay valid). Phase 2 (needs new behaviour, not in this list):
-- thermal and canted sights, bipod, bayonet, dazzler, incendiary and subsonic rounds.
-- D-122 (owner 2026-12-07 "continue with what's not done"): phase 2 built — Cold Eye (thermal), Ironwork and Flip
-- Glass (switch sight key), Gravestand (bipod), Gutting Blade (bayonet), Blind Light (dazzler), Cinder Rounds (burn).
-- Subsonic rounds are dropped: nothing in the game hears shots or shows players on the minimap yet.
-- Each attachment unlocks from kills with that gun (camo progress "k") and changes the gun's numbers through
-- Logic.apply — the server and the client run the same function, so fire rate, mag size and reload stay in step.
-- Pure data + rules, no Roblox APIs (Lune: Attachment.spec).

export type Mods = { [string]: number } -- WeaponDef field -> multiplier (RECOIL = the whole recoil pattern)
export type Attachment = {
	id: string,
	name: string,
	slot: string,
	blurb: string,
	kills: number, -- kills with this gun to unlock
	mods: Mods,
	classes: { string }?, -- only these gun CLASSes (nil = every class that takes attachments)
	notClasses: { string }?,
	-- D-122 phase 2: a behaviour beyond numbers (see FX below), and the numbers used while the sight is switched
	fx: string?,
	alt: Mods?,
}

local SLOTS = { "optic", "muzzle", "barrel", "underbarrel", "laser", "magazine", "rounds", "stock", "reargrip" }
local SLOT_NAMES = {
	optic = "OPTIC",
	muzzle = "MUZZLE",
	barrel = "BARREL",
	underbarrel = "UNDERBARREL",
	laser = "LASER",
	magazine = "MAGAZINE",
	rounds = "ROUNDS",
	stock = "STOCK",
	reargrip = "REAR GRIP",
}

local LIST: { Attachment } = {
	-- OPTIC (9)
	{
		id = "pinpoint",
		name = "Pinpoint Sight",
		slot = "optic",
		blurb = "Red dot. Tighter aim when aiming down sights; a hair slower to raise.",
		kills = 25,
		mods = { SPREAD_ADS = 0.75, ADS_TIME = 1.04 },
	},
	{
		-- D-121 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "ghost_ring",
		name = "Ghost Ring",
		slot = "optic",
		blurb = "Open ring sight: the quickest to raise, a looser aim.",
		kills = 15,
		mods = { ADS_TIME = 0.88, SPREAD_ADS = 1.1 },
	},
	{
		-- D-121 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "ember_dot",
		name = "Ember Dot",
		slot = "optic",
		blurb = "Wide reflex window: tight and quick, but the kick shows more.",
		kills = 60,
		mods = { SPREAD_ADS = 0.8, ADS_TIME = 0.96, RECOIL_ADS_MULT = 1.1 },
	},
	{
		-- D-121 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "holo_cross",
		name = "Holo Cross",
		slot = "optic",
		blurb = "Holographic ring: a very tight aim and a little zoom; slower to raise.",
		kills = 90,
		mods = { SPREAD_ADS = 0.7, ADS_FOV = 0.9, ADS_TIME = 1.08 },
	},
	{
		-- D-121 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "twin_zoom",
		name = "Flip Glass",
		slot = "optic",
		blurb = "A dot with a magnifier behind it: SWITCH SIGHT flips the magnifier in and out. More sway.",
		kills = 300,
		mods = { ADS_FOV = 0.6, SPREAD_ADS = 0.6, ADS_TIME = 1.18, VM_SWAY_GAIN = 1.2 },
		notClasses = { "pistol", "shotgun" },
		fx = "swap",
		alt = { ADS_FOV = 1, ADS_TIME = 0.95 }, -- magnifier flipped out: the plain dot
	},
	{
		-- D-121 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "hunter_sight",
		name = "Hunter Sight",
		slot = "optic",
		blurb = "Combat scope: a much closer view and a steady aim; slower to raise, worse from the hip.",
		kills = 220,
		mods = { ADS_FOV = 0.5, SPREAD_ADS = 0.55, ADS_TIME = 1.2, SPREAD_HIP = 1.15 },
		classes = { "rifle", "smg", "lmg", "marksman" },
	},
	{
		id = "long_glass",
		name = "Long Glass",
		slot = "optic",
		blurb = "Magnified scope: more zoom and a dead-steady aim, slower to raise.",
		kills = 150,
		mods = { ADS_FOV = 0.65, SPREAD_ADS = 0.5, ADS_TIME = 1.25, RECOIL_ADS_MULT = 0.9 },
		classes = { "rifle", "marksman", "lmg", "smg" },
	},
	{
		-- D-121 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "gallows_glass",
		name = "Gallows Glass",
		slot = "optic",
		blurb = "Marksman scope: a long view and the steadiest aim; much slower, worse on the move.",
		kills = 450,
		mods = { ADS_FOV = 0.38, SPREAD_ADS = 0.35, ADS_TIME = 1.4, SPREAD_MOVE = 1.25 },
		classes = { "marksman", "rifle" },
	},
	{
		-- D-121 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "grave_glass",
		name = "Grave Glass",
		slot = "optic",
		blurb = "Sniper scope: the longest view, for one perfect shot; the slowest to raise.",
		kills = 800,
		mods = { ADS_FOV = 0.28, SPREAD_ADS = 0.25, ADS_TIME = 1.6, SPREAD_MOVE = 1.35, SPREAD_HIP = 1.3 },
		classes = { "marksman" },
	},
	{
		-- D-122 phase 2 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "cold_eye",
		name = "Cold Eye",
		slot = "optic",
		blurb = "Thermal scope: while aiming, the dead show as icy shapes through dark and smoke. Slow to raise.",
		kills = 900,
		mods = { ADS_FOV = 0.6, SPREAD_ADS = 0.6, ADS_TIME = 1.3, VM_SWAY_GAIN = 1.1 },
		classes = { "rifle", "smg", "lmg", "marksman" },
		fx = "thermal",
	},
	{
		-- D-122 phase 2 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "ironwork",
		name = "Ironwork",
		slot = "optic",
		blurb = "Scope with an offset sight on its side: SWITCH SIGHT swaps between them. Slow to raise, heavier sway.",
		kills = 500,
		mods = { ADS_FOV = 0.45, SPREAD_ADS = 0.5, ADS_TIME = 1.3, VM_SWAY_GAIN = 1.15 },
		classes = { "rifle", "lmg", "marksman" },
		fx = "swap",
		alt = { ADS_FOV = 0.95, SPREAD_ADS = 0.8, ADS_TIME = 0.9 },
	},
	-- MUZZLE (8)
	{
		id = "hush_can",
		name = "Hush Can",
		slot = "muzzle",
		blurb = "Suppressor: less kick, a little less reach.",
		kills = 50,
		mods = { RECOIL = 0.9, FALLOFF_START = 0.9, FALLOFF_END = 0.9 },
	},
	{
		-- D-121 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "long_can",
		name = "Long Can",
		slot = "muzzle",
		blurb = "Long suppressor: less kick and a bit more reach; heavy to swing.",
		kills = 140,
		mods = { RECOIL = 0.88, FALLOFF_START = 1.05, FALLOFF_END = 1.05, ADS_TIME = 1.08, SPRINT_OUT_TIME = 1.1 },
		notClasses = { "pistol" },
	},
	{
		id = "flash_cage",
		name = "Flash Cage",
		slot = "muzzle",
		blurb = "Compensator: much less vertical kick; a touch slower to aim.",
		kills = 100,
		mods = { RECOIL = 0.75, SPREAD_BLOOM_PER_SHOT = 0.9, ADS_TIME = 1.05 },
		notClasses = { "shotgun" },
	},
	{
		-- D-121 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "iron_brake",
		name = "Iron Brake",
		slot = "muzzle",
		blurb = "Muzzle brake: less shake and the sight settles back faster; looser from the hip.",
		kills = 110,
		mods = { RECOIL_JITTER = 0.7, RECOIL_RECOVERY_FRACTION = 1.15, SPREAD_HIP = 1.12 },
		notClasses = { "shotgun" },
	},
	{
		-- D-121 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "ash_hood",
		name = "Ash Hood",
		slot = "muzzle",
		blurb = "Flash hider: spread builds up slower as you fire; a touch more kick.",
		kills = 35,
		mods = { SPREAD_BLOOM_PER_SHOT = 0.85, RECOIL = 1.05 },
	},
	{
		-- D-121 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "thunder_port",
		name = "Thunder Port",
		slot = "muzzle",
		blurb = "Ported booster: fires faster, kicks harder.",
		kills = 260,
		mods = { RPM = 1.1, RECOIL = 1.15 },
		classes = { "smg", "rifle", "pistol" },
	},
	{
		id = "choke",
		name = "Tight Choke",
		slot = "muzzle",
		blurb = "Shotgun choke: a tighter pellet spread; worse from the hip.",
		kills = 40,
		mods = { PELLET_SPREAD = 0.7, FALLOFF_START = 1.15, SPREAD_HIP = 1.1 },
		classes = { "shotgun" },
	},
	{
		-- D-121 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "wide_choke",
		name = "Spreader",
		slot = "muzzle",
		blurb = "Spreader choke: a wide cone that is easy to land up close; short reach.",
		kills = 30,
		mods = { PELLET_SPREAD = 1.35, SPREAD_HIP = 0.8, FALLOFF_START = 0.8, FALLOFF_END = 0.85 },
		classes = { "shotgun" },
	},
	-- BARREL (7)
	{
		id = "long_barrel",
		name = "Long Barrel",
		slot = "barrel",
		blurb = "Full damage much farther out; slower to aim.",
		kills = 75,
		mods = { FALLOFF_START = 1.35, FALLOFF_END = 1.3, MAX_RANGE = 1.1, ADS_TIME = 1.1 },
	},
	{
		id = "rapid_barrel",
		name = "Rapid Barrel",
		slot = "barrel",
		blurb = "Fires faster, spreads a bit more.",
		kills = 200,
		mods = { RPM = 1.15, SPREAD_BLOOM_PER_SHOT = 1.2 },
		notClasses = { "shotgun", "marksman" },
	},
	{
		-- D-121 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "short_barrel",
		name = "Short Barrel",
		slot = "barrel",
		blurb = "Close-quarters barrel: quick to aim and out of a sprint; shorter reach.",
		kills = 45,
		mods = { ADS_TIME = 0.88, SPRINT_OUT_TIME = 0.85, FALLOFF_START = 0.8, FALLOFF_END = 0.85 },
	},
	{
		-- D-121 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "fluted_barrel",
		name = "Fluted Barrel",
		slot = "barrel",
		blurb = "Light fluted barrel: faster to aim, less sway; more kick.",
		kills = 130,
		mods = { ADS_TIME = 0.92, VM_SWAY_GAIN = 0.85, RECOIL = 1.1 },
	},
	{
		-- D-121 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "bull_barrel",
		name = "Bull Barrel",
		slot = "barrel",
		blurb = "Heavy barrel: less kick and more reach; slow to aim and to walk while aiming.",
		kills = 240,
		mods = { RECOIL = 0.85, FALLOFF_END = 1.15, ADS_TIME = 1.12, ADS_MOVE_MULT = 0.85 },
		classes = { "rifle", "lmg", "marksman" },
	},
	{
		-- D-121 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "rifled_barrel",
		name = "Rifled Barrel",
		slot = "barrel",
		blurb = "Rifled bore: tighter and longer reach; fires a little slower.",
		kills = 180,
		mods = { PELLET_SPREAD = 0.75, SPREAD_ADS = 0.85, FALLOFF_START = 1.2, FALLOFF_END = 1.2, RPM = 0.9 },
		classes = { "shotgun", "marksman" },
	},
	{
		-- D-121 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "ported_barrel",
		name = "Ported Barrel",
		slot = "barrel",
		blurb = "Vented barrel: less climb; looser from the hip.",
		kills = 100,
		mods = { RECOIL = 0.88, SPREAD_HIP = 1.12 },
		notClasses = { "pistol" },
	},
	-- UNDERBARREL (5)
	{
		id = "fore_grip",
		name = "Fore Grip",
		slot = "underbarrel",
		blurb = "Steadier: less recoil and hip spread; a touch slower to aim.",
		kills = 40,
		mods = { RECOIL = 0.8, SPREAD_HIP = 0.9, ADS_TIME = 1.05 },
		notClasses = { "pistol" },
	},
	{
		id = "snap_grip",
		name = "Snap Grip",
		slot = "underbarrel",
		blurb = "Short grip: aims down sights a quarter faster; a bit more kick.",
		kills = 80,
		mods = { ADS_TIME = 0.75, RECOIL = 1.08 },
	},
	{
		-- D-121 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "angled_grip",
		name = "Angled Grip",
		slot = "underbarrel",
		blurb = "Angled grip: faster to aim, a little less kick; settles back slower.",
		kills = 70,
		mods = { ADS_TIME = 0.9, RECOIL = 0.93, RECOIL_RECOVERY_FRACTION = 0.9 },
		notClasses = { "pistol" },
	},
	{
		-- D-121 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		-- D-137
		id = "twin_irons",
		name = "Twin Irons",
		slot = "underbarrel",
		blurb = "A second pistol in your left hand: twice the rounds, half again the fire rate. You can't aim; slower reload.",
		kills = 120,
		mods = { MAG_SIZE = 2, RESERVE_MAX = 1.5, RPM = 1.5, SPREAD_HIP = 0.75, RELOAD_TIME = 1.35 },
		classes = { "pistol" },
		fx = "akimbo",
	},
	{
		id = "stub_grip",
		name = "Stub Grip",
		slot = "underbarrel",
		blurb = "Stubby grip: much better from the hip and on the move; more aimed kick.",
		kills = 55,
		mods = { SPREAD_HIP = 0.8, SPREAD_MOVE = 0.85, RECOIL_ADS_MULT = 1.1 },
		classes = { "smg", "shotgun", "rifle" },
	},
	{
		-- D-121 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "hand_stop",
		name = "Hand Stop",
		slot = "underbarrel",
		blurb = "Hand stop: out of a sprint much faster; slightly more kick.",
		kills = 85,
		mods = { SPRINT_OUT_TIME = 0.8, RECOIL = 1.06 },
		notClasses = { "pistol" },
	},
	{
		-- D-122 phase 2 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "bipod",
		name = "Gravestand",
		slot = "underbarrel",
		blurb = "Bipod: crouch and the gun barely kicks. Slower to aim and out of a sprint.",
		kills = 300,
		mods = { ADS_TIME = 1.15, SPRINT_OUT_TIME = 1.1 },
		classes = { "lmg", "marksman" },
		fx = "bipod",
	},
	{
		-- D-122 phase 2 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "bayonet",
		name = "Gutting Blade",
		slot = "underbarrel",
		blurb = "Bayonet: your knife hits much harder and reaches farther. Slower to aim.",
		kills = 150,
		mods = { ADS_TIME = 1.08 },
		classes = { "rifle", "shotgun" },
		fx = "bayonet",
	},
	-- LASER (4)
	{
		id = "laser_dot",
		name = "Laser Dot",
		slot = "laser",
		blurb = "Hip laser: much better hip fire, even on the move; a bit slower out of a sprint.",
		kills = 120,
		mods = { SPREAD_HIP = 0.65, SPREAD_MOVE = 0.75, SPRINT_OUT_TIME = 1.05 },
	},
	{
		-- D-121 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "steady_beam",
		name = "Steady Beam",
		slot = "laser",
		blurb = "Aiming laser: faster to aim, less sway; slower out of a sprint.",
		kills = 95,
		mods = { ADS_TIME = 0.88, VM_SWAY_GAIN = 0.85, SPRINT_OUT_TIME = 1.08 },
	},
	{
		-- D-121 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "tac_light",
		name = "Tac Light",
		slot = "laser",
		blurb = "Weapon light: lights up the dark where you point; slower out of a sprint.",
		kills = 20,
		mods = { SPREAD_HIP = 0.95, SPRINT_OUT_TIME = 1.1 },
	},
	{
		-- D-121 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "twin_laser",
		name = "Twin Laser",
		slot = "laser",
		blurb = "Hip and aim lasers: better hip fire and faster to aim; much slower out of a sprint.",
		kills = 200,
		mods = { SPREAD_HIP = 0.75, ADS_TIME = 0.9, SPRINT_OUT_TIME = 1.15 },
		notClasses = { "pistol" },
	},
	{
		-- D-122 phase 2 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "blind_light",
		name = "Blind Light",
		slot = "laser",
		blurb = "Dazzler: a steady glare that slows zombies close in front of you. Slower to aim.",
		kills = 250,
		mods = { ADS_TIME = 1.1 },
		classes = { "smg", "shotgun", "pistol" },
		fx = "dazzle",
	},
	-- MAGAZINE (6)
	{
		id = "long_mag",
		name = "Long Mag",
		slot = "magazine",
		blurb = "Half again as many rounds; slower reload.",
		kills = 60,
		mods = { MAG_SIZE = 1.5, RELOAD_TIME = 1.15, RELOAD_EMPTY_TIME = 1.15 },
	},
	{
		id = "quick_mag",
		name = "Quick Mag",
		slot = "magazine",
		blurb = "Reloads a quarter faster; a touch slower to aim.",
		kills = 90,
		mods = { RELOAD_TIME = 0.75, RELOAD_EMPTY_TIME = 0.75, ADS_TIME = 1.05 },
	},
	{
		id = "deep_pockets",
		name = "Deep Pockets",
		slot = "magazine",
		blurb = "Carry 40% more spare ammo; slower to pull out.",
		kills = 30,
		mods = { RESERVE_MAX = 1.4, EQUIP_TIME = 1.1 },
	},
	{
		-- D-121 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "drum_mag",
		name = "Coffin Drum",
		slot = "magazine",
		blurb = "Drum: twice the rounds; slow to reload, aim and leave a sprint.",
		kills = 350,
		mods = { MAG_SIZE = 2, RELOAD_TIME = 1.35, RELOAD_EMPTY_TIME = 1.35, ADS_TIME = 1.12, SPRINT_OUT_TIME = 1.12 },
		classes = { "smg", "lmg", "rifle" },
	},
	{
		-- D-121 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "light_mag",
		name = "Light Mag",
		slot = "magazine",
		blurb = "Small light mag: faster to aim and reload; fewer rounds.",
		kills = 40,
		mods = { ADS_TIME = 0.93, RELOAD_TIME = 0.85, RELOAD_EMPTY_TIME = 0.85, MAG_SIZE = 0.75 },
	},
	{
		-- D-121 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "bound_mags",
		name = "Bound Mags",
		slot = "magazine",
		blurb = "Two mags taped together: a much faster reload when not empty; slower to pull out.",
		kills = 160,
		mods = { RELOAD_TIME = 0.7, EQUIP_TIME = 1.15 },
		classes = { "smg", "rifle" },
	},
	-- ROUNDS (4)
	{
		id = "heavy_rounds",
		name = "Heavy Rounds",
		slot = "rounds",
		blurb = "Hotter loads: headshots hit a quarter harder; more kick.",
		kills = 150,
		mods = { HEADSHOT_MULT = 1.25, RECOIL = 1.1 },
		classes = { "rifle", "marksman", "pistol" },
	},
	{
		id = "punch_rounds",
		name = "Punch Rounds",
		slot = "rounds",
		blurb = "Bullets punch through a zombie into the one behind it; a little less on arms and legs.",
		kills = 200,
		mods = { PIERCE = 2, LIMB_MULT = 0.9 },
		notClasses = { "shotgun" },
	},
	{
		-- D-121 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "hollow_rounds",
		name = "Hollow Points",
		slot = "rounds",
		blurb = "Hollow points: hit harder; full damage ends sooner.",
		kills = 70,
		mods = { DAMAGE = 1.12, FALLOFF_START = 0.85, FALLOFF_END = 0.85 },
	},
	{
		-- D-121 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "hair_trigger",
		name = "Hair Trigger",
		slot = "rounds",
		blurb = "Light trigger: fires faster; spread builds up faster.",
		kills = 110,
		mods = { RPM = 1.12, SPREAD_BLOOM_PER_SHOT = 1.2 },
		classes = { "marksman", "pistol" },
	},
	{
		-- D-122 phase 2 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "cinder_rounds",
		name = "Cinder Rounds",
		slot = "rounds",
		blurb = "Incendiary rounds: hits set zombies burning. A little less damage per hit.",
		kills = 400,
		mods = { DAMAGE = 0.9 },
		notClasses = { "marksman" },
		fx = "burn",
	},
	-- STOCK (5)
	{
		id = "light_stock",
		name = "Light Stock",
		slot = "stock",
		blurb = "Aims and leaves sprint much faster; a little more sway.",
		kills = 175,
		mods = { ADS_TIME = 0.75, SPRINT_OUT_TIME = 0.75, VM_SWAY_GAIN = 1.15 },
		notClasses = { "pistol" },
	},
	{
		id = "heavy_stock",
		name = "Heavy Stock",
		slot = "stock",
		blurb = "Less recoil and steadier on the move; slower to aim.",
		kills = 250,
		mods = { RECOIL = 0.85, SPREAD_MOVE = 0.8, ADS_TIME = 1.1 },
		notClasses = { "pistol" },
	},
	{
		id = "glide_stock",
		name = "Glide Stock",
		slot = "stock",
		blurb = "Walk much faster while aiming down sights; a bit more aimed kick.",
		kills = 120,
		mods = { ADS_MOVE_MULT = 1.4, RECOIL_ADS_MULT = 1.08 },
		notClasses = { "pistol" },
	},
	{
		-- D-121 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "no_stock",
		name = "Bare Frame",
		slot = "stock",
		blurb = "Stock removed: very fast to aim and move; big kick and sway.",
		kills = 90,
		mods = { ADS_TIME = 0.78, SPRINT_OUT_TIME = 0.75, ADS_MOVE_MULT = 1.2, RECOIL = 1.25, VM_SWAY_GAIN = 1.3 },
		classes = { "smg", "shotgun", "rifle" },
	},
	{
		-- D-121 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "padded_stock",
		name = "Padded Stock",
		slot = "stock",
		blurb = "Recoil pad: much less aimed kick; slower to walk while aiming.",
		kills = 130,
		mods = { RECOIL_ADS_MULT = 0.85, ADS_MOVE_MULT = 0.9 },
		notClasses = { "pistol" },
	},
	-- REAR GRIP (4)
	{
		-- D-121 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "rubber_grip",
		name = "Rubber Grip",
		slot = "reargrip",
		blurb = "Rubber wrap: less kick; slightly slower to aim.",
		kills = 50,
		mods = { RECOIL = 0.92, ADS_TIME = 1.05 },
	},
	{
		-- D-121 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "slick_grip",
		name = "Slick Grip",
		slot = "reargrip",
		blurb = "Slick grip: faster to aim and out of a sprint; more kick.",
		kills = 75,
		mods = { ADS_TIME = 0.9, SPRINT_OUT_TIME = 0.9, RECOIL = 1.08 },
	},
	{
		-- D-121 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "stippled_grip",
		name = "Stippled Grip",
		slot = "reargrip",
		blurb = "Textured grip: less sway, settles back faster; slower out of a sprint.",
		kills = 120,
		mods = { VM_SWAY_GAIN = 0.85, RECOIL_RECOVERY_FRACTION = 1.1, SPRINT_OUT_TIME = 1.08 },
	},
	{
		-- D-121 (research/game-design/gunsmith-layout.md 9.6, our own name and numbers)
		id = "weighted_grip",
		name = "Weighted Grip",
		slot = "reargrip",
		blurb = "Weighted grip: steadier shots, less shake; slower to pull out.",
		kills = 160,
		mods = { RECOIL_JITTER = 0.75, SPREAD_BLOOM_PER_SHOT = 0.9, EQUIP_TIME = 1.15 },
	},
}

local byId: { [string]: Attachment } = {}
for _, a in LIST do
	assert(byId[a.id] == nil, "duplicate attachment " .. a.id)
	assert(SLOT_NAMES[a.slot] ~= nil, "bad slot " .. a.id)
	byId[a.id] = a
end

local AttachmentConfig = {
	MAX_PER_GUN = 5, -- D-121 (was 3)
	SLOTS = SLOTS,
	SLOT_NAMES = SLOT_NAMES,
	LIST = LIST,
	ATTRIBUTE = "Kits", -- Player attribute: JSON { [baseWeaponId] = { attachment ids } } (replicated)
	REMOTE = "KitEquip", -- C->S (gun: string, attachmentId: string, on: boolean), ReplicatedStorage
	STORE_NAME = "SoB_Kits_v1",
	-- whole-number fields: rounded after the multiplier (at least 1)
	INTEGER = { MAG_SIZE = true, RESERVE_MAX = true, PIERCE = true, RPM = false } :: { [string]: boolean },
	-- D-121: fields that must stay at or under a ceiling after the multipliers
	CAP = { RECOIL_RECOVERY_FRACTION = 0.98, ADS_MOVE_MULT = 1 } :: { [string]: number },
	-- D-121 gunsmith: plain names for the pro / con lines, and which way is better
	MOD_NAMES = {
		SPREAD_ADS = "aim spread",
		SPREAD_HIP = "hip spread",
		SPREAD_MOVE = "moving spread",
		SPREAD_BLOOM_PER_SHOT = "spread build-up",
		ADS_FOV = "zoom",
		ADS_TIME = "aim time",
		RECOIL = "recoil",
		RECOIL_ADS_MULT = "aimed recoil",
		RECOIL_JITTER = "shake",
		RECOIL_RECOVERY_FRACTION = "recoil recovery",
		FALLOFF_START = "full-damage range",
		FALLOFF_END = "damage range",
		MAX_RANGE = "max range",
		RPM = "fire rate",
		MAG_SIZE = "mag size",
		RELOAD_TIME = "reload time",
		RESERVE_MAX = "spare ammo",
		SPRINT_OUT_TIME = "sprint-out time",
		VM_SWAY_GAIN = "sway",
		PELLET_SPREAD = "pellet spread",
		ADS_MOVE_MULT = "aimed walk speed",
		EQUIP_TIME = "draw time",
		HEADSHOT_MULT = "headshot damage",
		LIMB_MULT = "limb damage",
		DAMAGE = "damage",
		PIERCE = "zombies pierced",
	} :: { [string]: string },
	-- D-122 phase-2 behaviours: the pro line in the gunsmith, and their numbers [HYPOTHESIS] (feel-tuned later)
	FX_TEXT = {
		thermal = "thermal view while aiming",
		swap = "switch sight (two views)",
		bipod = "-60% recoil when crouched",
		bayonet = "+60% knife damage, +35% reach",
		dazzle = "slows zombies in your light",
		burn = "sets zombies burning",
		akimbo = "a gun in each hand",
	} :: { [string]: string },
	BIPOD_RECOIL = 0.4, -- recoil x this while crouched
	BAYONET_DAMAGE = 1.6, -- knife damage x
	BAYONET_RANGE = 1.35, -- knife reach x
	DAZZLE_RANGE = 14, -- studs
	DAZZLE_CONE_DEG = 25, -- half-angle of the glare
	DAZZLE_SLOW = 0.6, -- zombie speed x while lit
	DAZZLE_TIME = 0.6, -- seconds the slow lasts after the light leaves it
	BURN_FRACTION = 0.35, -- a burn deals this share of the hit's damage again
	BURN_TIME = 3, -- seconds
	BURN_TICK = 0.5, -- seconds between burn ticks
	-- smaller is better for these (a smaller ADS_FOV = more zoom)
	LOWER_IS_BETTER = {
		SPREAD_ADS = true,
		SPREAD_HIP = true,
		SPREAD_MOVE = true,
		SPREAD_BLOOM_PER_SHOT = true,
		ADS_FOV = true,
		ADS_TIME = true,
		RECOIL = true,
		RECOIL_ADS_MULT = true,
		RECOIL_JITTER = true,
		RELOAD_TIME = true,
		RELOAD_EMPTY_TIME = true,
		SPRINT_OUT_TIME = true,
		VM_SWAY_GAIN = true,
		PELLET_SPREAD = true,
		EQUIP_TIME = true,
	} :: { [string]: boolean },
}

local Logic = {}

function Logic.get(id: string): Attachment?
	return byId[id]
end

-- Can a gun def take attachments at all? Plain bullet guns only (no melee, rockets, beams, wonder weapons).
function Logic.takesKits(def: any): boolean
	return def ~= nil and def.ATTACK == "bullet" and not def.INFINITE_AMMO
end

-- Does attachment `a` fit gun def `def`?
function Logic.fits(a: Attachment, def: any): boolean
	if not Logic.takesKits(def) then
		return false
	end
	local class = def.CLASS
	if a.classes and not table.find(a.classes, class) then
		return false
	end
	if a.notClasses and table.find(a.notClasses, class) then
		return false
	end
	return true
end

-- Cleans a kit list against a gun: known, fitting, unlocked (kills), one per slot, at most MAX_PER_GUN, no repeats.
-- Order kept. Anything that does not pass is dropped.
function Logic.clean(def: any, ids: any, kills: number): { string }
	local out: { string } = {}
	if type(ids) ~= "table" then
		return out
	end
	local usedSlot: { [string]: boolean } = {}
	for _, id in ids do
		local a = if type(id) == "string" then byId[id] else nil
		if
			a
			and #out < AttachmentConfig.MAX_PER_GUN
			and not usedSlot[a.slot]
			and Logic.fits(a, def)
			and kills >= a.kills
		then
			usedSlot[a.slot] = true
			table.insert(out, a.id)
		end
	end
	return out
end

-- Toggles one attachment on a kit (on = add, replacing what is in the same slot; off = remove). Returns the new kit,
-- or nil when the change is not allowed (unknown, does not fit, locked, kit full).
function Logic.toggle(def: any, kit: { string }, id: string, on: boolean, kills: number): { string }?
	local a = byId[id]
	if a == nil then
		return nil
	end
	local out: { string } = {}
	for _, k in kit do
		local b = byId[k]
		if b and k ~= id and (not on or b.slot ~= a.slot) then
			table.insert(out, k)
		end
	end
	if on then
		if not Logic.fits(a, def) or kills < a.kills or #out >= AttachmentConfig.MAX_PER_GUN then
			return nil
		end
		table.insert(out, id)
	end
	return out
end

-- The gun's numbers with a kit on: a new def table (the frozen original is untouched). Multipliers of the same field
-- stack (multiply). RECOIL scales the whole recoil pattern. Empty kit = the def itself.
-- D-122: alt = the switched sight (an attachment's `alt` numbers replace its own for those fields).
function Logic.apply(def: any, ids: { string }, alt: boolean?): any
	if #ids == 0 then
		return def
	end
	local mult: { [string]: number } = {}
	for _, id in ids do
		local a = byId[id]
		if a then
			for field, m in a.mods do
				local use = if alt and a.alt and a.alt[field] ~= nil then a.alt[field] else m
				mult[field] = (mult[field] or 1) * use
			end
		end
	end
	local out = table.clone(def)
	for field, m in mult do
		if field == "RECOIL" then
			local pattern = {}
			for i, p in def.RECOIL_PATTERN do
				pattern[i] = { p[1] * m, p[2] * m }
			end
			out.RECOIL_PATTERN = pattern
		elseif type(def[field]) == "number" then
			local v = def[field] * m
			if AttachmentConfig.INTEGER[field] then
				v = math.max(1, math.floor(v + 0.5))
			end
			local cap = AttachmentConfig.CAP[field]
			if cap and v > cap then
				v = math.max(cap, def[field]) -- never below what the gun had without the kit
			end
			out[field] = v
		end
	end
	out.KIT = table.concat(ids, ",")
	if Logic.withFx(ids, "akimbo") then
		out.NO_ADS = true -- D-137
	end
	if alt then
		out.SIGHT_ALT = true
	end
	return out
end

-- D-122: the attachment in a kit with behaviour `fx` (nil when none).
function Logic.withFx(ids: { string }, fx: string): Attachment?
	for _, id in ids do
		local a = byId[id]
		if a and a.fx == fx then
			return a
		end
	end
	return nil
end

-- D-121 gunsmith: the attachment's changes as plain lines, split into pros and cons ("-25% aim time" is a pro).
-- RELOAD_EMPTY_TIME is folded into "reload time"; PIERCE is shown as a count. Sorted so the output is stable.
function Logic.prosCons(a: Attachment): ({ string }, { string })
	local pros, cons = {}, {}
	for field, m in a.mods do
		local name = AttachmentConfig.MOD_NAMES[field]
		if name == nil then
			continue
		end
		local line: string
		if field == "PIERCE" then
			line = string.format("+%d %s", m - 1, name)
		elseif field == "ADS_FOV" then
			line = string.format("%.1fx %s", 1 / m, name)
		else
			local pct = math.round((m - 1) * 100)
			line = string.format("%s%d%% %s", if pct >= 0 then "+" else "", pct, name)
		end
		local better = if AttachmentConfig.LOWER_IS_BETTER[field] then m < 1 else m > 1
		table.insert(if better then pros else cons, line)
	end
	table.sort(pros)
	table.sort(cons)
	if a.fx and AttachmentConfig.FX_TEXT[a.fx] then
		table.insert(pros, 1, AttachmentConfig.FX_TEXT[a.fx])
	end
	return pros, cons
end

return {
	config = AttachmentConfig,
	logic = table.freeze(Logic),
}
