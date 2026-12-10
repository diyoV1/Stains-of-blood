--!strict
-- LiveConfig (D-134): events, promo codes, prestige, invites, AFK and vote-kick rules. [ROBLOX] our own design; every
-- number is a [HYPOTHESIS]. Pure data + rules (Lune-tested: Live.spec). Nothing here is ever sold.

export type Code = { bit: number, sigils: number, xp: number, untilTime: number? }
export type Event = { id: string, name: string, line: string, xp: number, snow: boolean? }

local LiveConfig = {
	REMOTES_FOLDER = "LiveRemotes", -- Redeem (RemoteFunction), Prestige, VoteKick (RemoteEvents)
	EVENT_ATTRIBUTE = "LiveEvent", -- ReplicatedStorage: the running event's id ("" = none)
	EVENT_NAME_ATTRIBUTE = "LiveEventName",
	XP_ATTRIBUTE = "XpMult", -- ReplicatedStorage: XP multiplier for everyone

	-- Promo codes: once per player, remembered in the profile as a bit mask, so `bit` must never be reused (0..40).
	CODES = {
		FIRSTBLOOD = { bit = 0, sigils = 100, xp = 500 },
		HOLLOWBELL = { bit = 1, sigils = 150, xp = 0 },
		STAINED = { bit = 2, sigils = 75, xp = 1000 },
	} :: { [string]: Code },

	-- Yearly events by UTC date: { month, day } first and last day (may wrap over New Year). First match wins; on any
	-- other Saturday or Sunday it is the weekend event.
	EVENTS = {
		{
			id = "winter",
			name = "CRIMSON WINTER",
			line = "The dead walk in the snow. Double XP.",
			xp = 2,
			snow = true,
			from = { 12, 18 },
			to = { 1, 4 },
		},
		{
			id = "hallow",
			name = "HALLOW NIGHTS",
			line = "Every grave is open. Double XP.",
			xp = 2,
			from = { 10, 24 },
			to = { 11, 2 },
		},
	},
	WEEKEND = { id = "weekend", name = "BLOOD WEEKEND", line = "Double XP until Monday.", xp = 2 } :: Event,

	-- Prestige: at rank 60, start again from rank 1 with everything you unlocked, a star and Blood Sigils.
	PRESTIGE_MAX = 10,
	PRESTIGE_SIGILS = 500,

	INVITE_SIGILS = 100, -- to a brand-new player who joined through a friend's invite, and to the friend (same server)

	AFK_TIME = 480, -- s without moving or earning anything, with teammates on the server, before being sent off
	AFK_WARN = 60, -- s before that: a warning
	VOTE_MIN_PLAYERS = 3, -- players on the server before a vote-kick is possible
	VOTE_MIN_VOTES = 2,
	MAP_VOTE_TIME = 12, -- s to vote for the map when several players are in the menu
}

local Logic = {}

-- Code text as typed -> its key ("  first blood " -> "FIRSTBLOOD"), or nil.
function Logic.code(text: any): string?
	if type(text) ~= "string" or #text > 40 then
		return nil
	end
	local key = string.gsub(string.upper(text), "[^%w]", "")
	return if LiveConfig.CODES[key] then key else nil
end

function Logic.used(mask: number, bit: number): boolean
	return math.floor(mask / 2 ^ bit) % 2 == 1
end

function Logic.mark(mask: number, bit: number): number
	return if Logic.used(mask, bit) then mask else mask + 2 ^ bit
end

-- Unix time -> year-independent UTC month, day and weekday (0 = Sunday).
function Logic.date(unix: number): (number, number, number)
	local days = math.floor(unix / 86400)
	local weekday = (days + 4) % 7 -- 1 January 1970 was a Thursday
	local z = days + 719468
	local era = math.floor(z / 146097)
	local doe = z - era * 146097
	local yoe = math.floor((doe - math.floor(doe / 1460) + math.floor(doe / 36524) - math.floor(doe / 146096)) / 365)
	local doy = doe - (365 * yoe + math.floor(yoe / 4) - math.floor(yoe / 100))
	local mp = math.floor((5 * doy + 2) / 153)
	local day = doy - math.floor((153 * mp + 2) / 5) + 1
	local month = if mp < 10 then mp + 3 else mp - 9
	return month, day, weekday
end

-- The event running at this time, or nil.
function Logic.event(unix: number): Event?
	local month, day, weekday = Logic.date(unix)
	local now = month * 100 + day
	for _, e in LiveConfig.EVENTS do
		local from, to = e.from[1] * 100 + e.from[2], e.to[1] * 100 + e.to[2]
		local inside = if from <= to then now >= from and now <= to else now >= from or now <= to
		if inside then
			return e :: any
		end
	end
	return if weekday == 0 or weekday == 6 then LiveConfig.WEEKEND else nil
end

-- Enough votes to remove someone? `others` = players on the server besides the target.
function Logic.kickPasses(votes: number, others: number): boolean
	return others + 1 >= LiveConfig.VOTE_MIN_PLAYERS and votes >= LiveConfig.VOTE_MIN_VOTES and votes * 2 > others
end

-- The map with the most votes (`votes` = voter -> map id; a tie goes to `first`, else the smallest id).
function Logic.mapWinner(votes: { [any]: string }, first: string): string
	local count: { [string]: number } = {}
	for _, id in votes do
		count[id] = (count[id] or 0) + 1
	end
	local best, bestN = first, count[first] or 0
	for id, n in count do
		if n > bestN or (n == bestN and best ~= first and id < best) then
			best, bestN = id, n
		end
	end
	return best
end

LiveConfig.logic = table.freeze(Logic)
return LiveConfig
