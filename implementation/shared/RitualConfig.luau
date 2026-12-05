--!strict
-- RitualConfig (D-092, owner 2026-12-05: "make the boss fight like a spiritual ritual with the 5 star with blood on it
-- everywhere ... a blank map with no cover ... make the boss hard ... before the fight make the souls of zombies leave
-- their body ... praising ... to drop something"). The final-round boss now happens as a blood rite:
--   HARVEST  round FINAL_ROUND - 1: every zombie killed frees a soul that flies to the gathering point (the start spawns)
--            and kneels in rings, bowing toward the centre.
--   RITE     round FINAL_ROUND starts: the souls spiral in, the Blood Heart falls from the sky, a countdown, then every
--            player is dragged into the Blood Pit (a flat arena far from the map: no cover, a giant five-point star,
--            blood everywhere, red sky).
--   FIGHT    the Blood Abbot rises from the star. Three phases (health share); attacks: swipe, slam, blood geysers under
--            the players, charges, homing soul swarms, blood rain. Victory -> back to the map.
-- Original fiction: no real religious figure is named (the owner said "satan"; kept generic for Roblox moderation).
-- Every number is a [HYPOTHESIS] balance placeholder; not a BO3 mechanic (BO3 boss arenas were not researched).
-- Pure data + rules (Lune-tested: Ritual.spec).

local RitualConfig = {
	NAME = "THE BLOOD ABBOT",
	ARENA_ORIGIN = { 3000, 400, 3000 }, -- far from every map (maps live in 0..600 on X/Z)
	ARENA_RADIUS = 78, -- studs: floor disc; players can't leave it (rim wall)
	STAR_RADIUS = 52, -- studs: the five tips of the star
	SOUL_CAP = 48, -- souls kept kneeling (more are counted, not drawn)
	RITE_TIME = 9, -- s from the round start until the Heart lands
	PULL_TIME = 10, -- s from the landing until everyone is dragged in
	RETURN_DELAY = 8, -- s after the kill before the players go back
	-- boss
	HEALTH_MULT = 70, -- x the round's zombie health (old boss: 40)
	HEALTH_PER_EXTRA_PLAYER = 0.7,
	SPEED = { 13, 16, 19 }, -- WalkSpeed per phase (players walk 16, sprint 24)
	PHASE_AT = { 0.66, 0.33 }, -- health share where phase 2 / 3 begin
	SWIPE_REACH = 8,
	SWIPE_DAMAGE = 45,
	SWIPE_COOLDOWN = 1.4,
	GEYSER_EVERY = { 7, 5, 3.5 }, -- s per phase: a geyser under every alive player
	GEYSER_WARN = 1.1,
	GEYSER_RADIUS = 5,
	GEYSER_DAMAGE = 55,
	RAIN_COUNT = 4, -- phase 3: extra geysers at random spots each cycle
	CHARGE_EVERY = 9, -- s (phase 2+)
	CHARGE_WARN = 1,
	CHARGE_LENGTH = 60,
	CHARGE_SPEED = 75,
	CHARGE_WIDTH = 5,
	CHARGE_DAMAGE = 55,
	SWARM_EVERY = 16, -- s (phase 2+; also once on entering phase 2 and 3)
	SWARM_COUNT = { 0, 5, 8 },
	SWARM_SPEED = 15, -- studs/s (slower than a sprint: run, don't stand)
	SWARM_LIFE = 7,
	SWARM_HIT_RADIUS = 2.5,
	SWARM_DAMAGE = 25,
	KILL_REWARD = 5000,
}

local Logic = {}

-- The five tips of the star, as {x, z} offsets from the centre, starting at the top (−Z) and going clockwise.
function Logic.starPoints(radius: number): { { number } }
	local out = {}
	for i = 0, 4 do
		local a = math.rad(-90 + i * 72)
		table.insert(out, { radius * math.cos(a), radius * math.sin(a) })
	end
	return out
end

-- The star's five lines (each tip joins the tip two steps on): pairs of tip indices.
function Logic.starLines(): { { number } }
	local out = {}
	for i = 1, 5 do
		table.insert(out, { i, ((i + 1) % 5) + 1 })
	end
	return out
end

-- Fight phase (1, 2, 3) for a health share in [0, 1].
function Logic.phase(share: number): number
	local at = RitualConfig.PHASE_AT
	if share <= at[2] then
		return 3
	elseif share <= at[1] then
		return 2
	end
	return 1
end

-- Boss health: HEALTH_MULT x zombie health, + HEALTH_PER_EXTRA_PLAYER of that per extra player.
function Logic.health(zombieHealth: number, players: number): number
	local c = RitualConfig
	local solo = zombieHealth * c.HEALTH_MULT
	return math.floor(solo * (1 + c.HEALTH_PER_EXTRA_PLAYER * math.max(0, players - 1)) + 0.5)
end

-- Where soul number `n` (1-based) kneels around the gathering point: rings of 8, 12, 16 ... at 6, 9, 12 ... studs.
-- Returns the {x, z} offset and the ring number.
function Logic.soulSlot(n: number): ({ number }, number)
	local ring, first, size = 1, 1, 8
	while n >= first + size do
		first += size
		ring += 1
		size += 4
	end
	local k = n - first
	local r = 3 + ring * 3
	local a = (k / size) * math.pi * 2 + ring * 0.37
	return { r * math.cos(a), r * math.sin(a) }, ring
end

-- Is point (px, pz) within `width` / 2 of the segment (ax, az) -> (bx, bz)?
function Logic.nearSegment(
	px: number,
	pz: number,
	ax: number,
	az: number,
	bx: number,
	bz: number,
	width: number
): boolean
	local dx, dz = bx - ax, bz - az
	local len2 = dx * dx + dz * dz
	local t = if len2 > 0 then math.clamp(((px - ax) * dx + (pz - az) * dz) / len2, 0, 1) else 0
	local cx, cz = ax + dx * t, az + dz * t
	local ex, ez = px - cx, pz - cz
	return ex * ex + ez * ez <= (width / 2) ^ 2
end

RitualConfig.logic = table.freeze(Logic)
return RitualConfig
