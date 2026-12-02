--!strict
-- ZombieBodyLogic: pure helpers for the zombie body (run items 1-2). No Roblox APIs (Lune-tested).

local ZombieBodyLogic = {}

-- Velocity that slides a player off a zombie they are standing on: horizontal, away from the zombie's centre, plus a small
-- upward kick. When the player is (almost) exactly above the centre, uses the fallback direction (e.g. the player's look).
-- Returns (vx, vy, vz).
function ZombieBodyLogic.pushVelocity(
	px: number,
	pz: number,
	zx: number,
	zz: number,
	speed: number,
	up: number,
	fallbackX: number,
	fallbackZ: number
): (number, number, number)
	local dx, dz = px - zx, pz - zz
	local len = math.sqrt(dx * dx + dz * dz)
	if len < 0.05 then
		dx, dz = fallbackX, fallbackZ
		len = math.sqrt(dx * dx + dz * dz)
		if len < 1e-6 then
			dx, dz, len = 1, 0, 1
		end
	end
	return dx / len * speed, up, dz / len * speed
end

-- Debug counter text for the overlay / chat command.
function ZombieBodyLogic.countLine(
	server: number?,
	models: number,
	living: number,
	visible: number,
	hidden: number,
	missing: number
): string
	local s = if server then tostring(server) else "?"
	local line = string.format(
		"zombies  server alive %s | client models %d, living %d, visible %d, hidden-by-fx %d, missing parts %d",
		s,
		models,
		living,
		visible,
		hidden,
		missing
	)
	if server ~= nil and (visible < server or hidden > 0 or missing > 0) then
		line ..= "  << MISMATCH"
	end
	return line
end

return ZombieBodyLogic
