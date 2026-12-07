--!strict
-- AttachmentModels (D-122, owner 2026-12-07: "upgrade the attachments with real models so they don't look fake").
-- Real attachment meshes from Sketchfab (CC BY 4.0, textures and maker decals removed, see content/asset-register.md
-- 6h), uploaded with Open Cloud. The server's WeaponAssetLoader puts them in ReplicatedStorage.SoBAttachments;
-- WeaponKits.addVisuals clones the pieces a LOOK names, turns them to face down the barrel, scales them to `length`
-- studs (times the gun's size factor) and welds them to the gun. An attachment without a look (or whose asset has not
-- loaded) keeps the built-in part shapes.
-- Pure data, no Roblox APIs.

export type Look = {
	asset: string, -- key in ASSETS
	parts: { string }?, -- only these parts of the asset (a pack); nil = all of it
	mount: string, -- "optic" | "muzzle" | "under" | "side" | "bayonet"
	length: number, -- studs along the barrel at gun size factor 1
	fwd: string?, -- the asset axis that points forward (down the barrel): "+X" "-X" "+Y" "-Y" "+Z" "-Z"; default "-Z"
	up: string?, -- the asset axis that points up; default "+Y"
	color: { number }?, -- tint (the meshes come untextured); default gun-metal
	axis: number?, -- optic: the sight line's height as a share of the sight's height (0 = bottom, 1 = top)
	side: number?, -- side mount: +1 right, -1 left
}

local AttachmentModels = {}

AttachmentModels.FOLDER = "SoBAttachments"

-- Roblox asset ids (Model). Uploaded 2026-12-07, all Approved. Credits: content/asset-register.md 6h.
AttachmentModels.ASSETS = table.freeze({
	reddot = 97802025379476, -- "Generic Red Dot Scope" valterjherson1
	holo = 122852841880582, -- "Holo-Sight" golovstepa
	combat_scope = 86694053089298, -- low-poly combat scope + mini reflex, notcplkerry
	long_scope = 82959697794495, -- low-poly sniper scope, valterjherson1
	silencers = 133471791977642, -- "Silencers Pack 1" pedrobelthori
	muzzles = 115651889934592, -- "low-poly Muzzle Device Set" DU1701
	minilaser = 105951702380919, -- mini laser module, valterjherson1
	taclaser = 87552217253359, -- "Tactical Laser Gun Sight" trolosqlfod
	grips = 79853081977555, -- low-poly grips, notcplkerry
	angled_grip = 117670614398290, -- low-poly angled foregrip, notcplkerry
	bayonet = 87089145024806, -- "M9 Bayonet knife" michaelkarel
}) :: { [string]: number }

local GUNMETAL = { 38, 38, 42 }
local BLACK = { 22, 22, 24 }
local COMBAT_SCOPE =
	{ "Object_0", "Object_1", "Object_2", "Object_3", "Object_42", "Object_52", "Object_62", "Object_72" }
local MINI_REFLEX = { "Object_8", "Object_92", "Object_10", "Object_112", "Object_12" }

-- Every attachment id -> its look(s). Lengths are studs at the gun size factor 1 (a ~3-stud rifle).
AttachmentModels.LOOKS = table.freeze({
	-- OPTIC
	pinpoint = { { asset = "reddot", mount = "optic", length = 0.3, axis = 0.62, color = BLACK } },
	ember_dot = { { asset = "reddot", mount = "optic", length = 0.34, axis = 0.62, color = { 70, 32, 20 } } },
	twin_zoom = {
		{ asset = "reddot", mount = "optic", length = 0.28, axis = 0.62, color = BLACK },
	},
	ghost_ring = { { asset = "combat_scope", parts = MINI_REFLEX, mount = "optic", length = 0.16, axis = 0.55 } },
	holo_cross = { { asset = "holo", mount = "optic", length = 0.34, axis = 0.62, color = BLACK } },
	hunter_sight = { { asset = "combat_scope", parts = COMBAT_SCOPE, mount = "optic", length = 0.42, axis = 0.6 } },
	ironwork = { { asset = "combat_scope", mount = "optic", length = 0.46, axis = 0.5 } },
	long_glass = { { asset = "long_scope", mount = "optic", length = 0.62, axis = 0.68 } },
	cold_eye = { { asset = "long_scope", mount = "optic", length = 0.62, axis = 0.68, color = { 26, 34, 46 } } },
	gallows_glass = { { asset = "long_scope", mount = "optic", length = 0.8, axis = 0.68 } },
	grave_glass = { { asset = "long_scope", mount = "optic", length = 1, axis = 0.68, color = BLACK } },
	-- MUZZLE (the muzzle set lies along X with the threaded end at +X; the cans lie along Z)
	hush_can = { { asset = "silencers", parts = { "SB100_low_SB100_Mat_0" }, mount = "muzzle", length = 0.6 } },
	long_can = { { asset = "silencers", parts = { "SR8_low_SR8_Mat_0" }, mount = "muzzle", length = 0.85 } },
	flash_cage = {
		{ asset = "muzzles", parts = { "Object_1", "Object_2" }, mount = "muzzle", length = 0.22, fwd = "-X" },
	},
	ash_hood = { { asset = "muzzles", parts = { "Object_0" }, mount = "muzzle", length = 0.18, fwd = "-X" } },
	wide_choke = { { asset = "muzzles", parts = { "Object_3" }, mount = "muzzle", length = 0.18, fwd = "-X" } },
	choke = { { asset = "muzzles", parts = { "Object_42" }, mount = "muzzle", length = 0.16, fwd = "-X" } },
	iron_brake = {
		{ asset = "muzzles", parts = { "Object_5", "Object_62" }, mount = "muzzle", length = 0.24, fwd = "-X" },
	},
	thunder_port = { { asset = "muzzles", parts = { "Object_72" }, mount = "muzzle", length = 0.26, fwd = "-X" } },
	-- UNDERBARREL
	fore_grip = { { asset = "grips", parts = { "Object_3" }, mount = "under", length = 0.1 } },
	snap_grip = { { asset = "grips", parts = { "Object_1" }, mount = "under", length = 0.09 } },
	stub_grip = { { asset = "grips", parts = { "Object_42" }, mount = "under", length = 0.09 } },
	hand_stop = { { asset = "grips", parts = { "Object_5" }, mount = "under", length = 0.09 } },
	angled_grip = {
		{ asset = "angled_grip", parts = { "Object_3", "Object_42", "Object_52" }, mount = "under", length = 0.24 },
	},
	bayonet = { { asset = "bayonet", mount = "bayonet", length = 0.75, color = { 70, 70, 74 } } },
	-- LASER
	laser_dot = { { asset = "minilaser", mount = "side", length = 0.2, side = 1 } },
	steady_beam = {
		{ asset = "taclaser", parts = { "Object_0", "Object_1" }, mount = "side", length = 0.2, side = -1, fwd = "-X" },
	},
	twin_laser = {
		{ asset = "minilaser", mount = "side", length = 0.2, side = 1 },
		{ asset = "taclaser", parts = { "Object_0", "Object_1" }, mount = "side", length = 0.2, side = -1, fwd = "-X" },
	},
}) :: { [string]: { Look } }

AttachmentModels.GUNMETAL = GUNMETAL

return AttachmentModels
