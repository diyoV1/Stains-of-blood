--!strict
-- SpectateConfig (D-140): the spectate camera's views and rules. Pure (Lune-tested). [ROBLOX] HYPOTHESIS tuning.
--   shoulder  behind the teammate's shoulder (the old view)
--   eyes      through their eyes
--   orbit     circles round them; the mouse / right stick turns it
--   free      fly anywhere near them (WASD / left stick, Space / Ctrl up and down)

local SpectateConfig = {}

SpectateConfig.MODES = { "shoulder", "eyes", "orbit", "free" }
SpectateConfig.NAMES = { shoulder = "SHOULDER", eyes = "FIRST PERSON", orbit = "ORBIT", free = "FREE CAM" }
SpectateConfig.ORBIT_DISTANCE = 14 -- studs
SpectateConfig.ORBIT_HEIGHT = 5
SpectateConfig.ORBIT_SPIN = 0.25 -- radians a second while nobody turns it
SpectateConfig.FREE_SPEED = 30 -- studs a second
SpectateConfig.FREE_RANGE = 90 -- studs: the free camera stays this close to the one you watch
SpectateConfig.LOOK_SPEED = 0.004 -- radians per pixel of mouse
SpectateConfig.PITCH_LIMIT = 1.35 -- radians up / down

local Logic = {}
SpectateConfig.Logic = Logic

-- The next (or, with step -1, previous) view.
function Logic.nextMode(mode: string, step: number): string
	local list = SpectateConfig.MODES
	local i = table.find(list, mode) or 1
	return list[((i - 1 + step) % #list) + 1]
end

-- The next index in a list of n watchable players (0 = none chosen yet).
function Logic.cycle(index: number, n: number, step: number): number
	if n <= 0 then
		return 0
	end
	if index < 1 or index > n then
		return if step < 0 then n else 1
	end
	return ((index - 1 + step) % n) + 1
end

-- Keeps the free camera within FREE_RANGE of the watched player (positions as {x, y, z}).
function Logic.clampFree(pos: { number }, centre: { number }): { number }
	local dx, dy, dz = pos[1] - centre[1], pos[2] - centre[2], pos[3] - centre[3]
	local d = math.sqrt(dx * dx + dy * dy + dz * dz)
	local r = SpectateConfig.FREE_RANGE
	if d <= r then
		return pos
	end
	local k = r / d
	return { centre[1] + dx * k, centre[2] + dy * k, centre[3] + dz * k }
end

function Logic.clampPitch(p: number): number
	return math.clamp(p, -SpectateConfig.PITCH_LIMIT, SpectateConfig.PITCH_LIMIT)
end

-- The health line of the card: "72 / 100", or the state when they are down.
function Logic.healthText(health: number, maxHealth: number, life: string?): string
	if life == "Downed" then
		return "DOWN - REVIVE THEM"
	end
	return string.format("%d / %d", math.max(0, math.ceil(health)), math.max(1, math.floor(maxHealth)))
end

return SpectateConfig
