--!strict
-- RewindLogic (D-135): PvP lag compensation maths. [ROBLOX] our own design. The server remembers where everybody was
-- for a short while; a bullet that misses the bodies as they stand now is tested against where the shooter saw them.
-- Pure numbers, no Roblox types (Lune-tested: Rewind.spec).

local RewindLogic = {
	KEEP = 0.5, -- s of history
	MAX_REWIND = 0.3, -- s: however bad the ping, nobody is shot further back than this
	INTERP = 0.1, -- s other players' movement is shown late on a client [HYPOTHESIS]
	HEAD_RADIUS = 0.85,
	BODY_RADIUS = 1.25,
}

export type V = { number } -- {x, y, z}

-- Seconds to look back for a shooter with this ping.
function RewindLogic.rewind(ping: number): number
	if ping ~= ping or ping < 0 then
		ping = 0
	end
	return math.min(RewindLogic.MAX_REWIND, ping + RewindLogic.INTERP)
end

-- Where something was at time t: `samples` = { t, pos } oldest first. nil when there is no history yet.
function RewindLogic.at(samples: { { t: number, p: V } }, t: number): V?
	local n = #samples
	if n == 0 then
		return nil
	end
	if t >= samples[n].t then
		return samples[n].p
	end
	for i = n - 1, 1, -1 do
		local a, b = samples[i], samples[i + 1]
		if t >= a.t then
			local f = (t - a.t) / math.max(1e-6, b.t - a.t)
			return {
				a.p[1] + (b.p[1] - a.p[1]) * f,
				a.p[2] + (b.p[2] - a.p[2]) * f,
				a.p[3] + (b.p[3] - a.p[3]) * f,
			}
		end
	end
	return samples[1].p
end

-- Distance along the ray (origin o, unit direction d) where it first comes within `r` of the point c, or nil.
function RewindLogic.raySphere(o: V, d: V, c: V, r: number): number?
	local x, y, z = c[1] - o[1], c[2] - o[2], c[3] - o[3]
	local along = x * d[1] + y * d[2] + z * d[3]
	local off = x * x + y * y + z * z - along * along
	if along < 0 or off > r * r then
		return nil
	end
	return math.max(0, along - math.sqrt(r * r - off))
end

-- What a ray hits on a body whose root was at `root`: "Head" | "UpperTorso" | "LeftLowerLeg", and the distance.
function RewindLogic.hitBody(o: V, d: V, root: V): (string?, number)
	local parts = {
		{ name = "Head", y = 1.6, r = RewindLogic.HEAD_RADIUS },
		{ name = "UpperTorso", y = 0.5, r = RewindLogic.BODY_RADIUS },
		{ name = "UpperTorso", y = -0.4, r = RewindLogic.BODY_RADIUS },
		{ name = "LeftLowerLeg", y = -1.4, r = 1 },
		{ name = "LeftLowerLeg", y = -2.2, r = 1 },
	}
	for _, p in parts do -- top first, so a head hit counts as one
		local dist = RewindLogic.raySphere(o, d, { root[1], root[2] + p.y, root[3] }, p.r)
		if dist then
			return p.name, dist
		end
	end
	return nil, 0
end

return RewindLogic
