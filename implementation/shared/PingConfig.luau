--!strict
-- PingConfig (2026-12-07, owner "do what you can do": big step "ping to mark"). Co-op zombies only.
-- Tap the ping key (default J, middle mouse, gamepad D-pad right, touch "Ping") = a smart ping where you look:
--   on a zombie -> "zombie" (the marker follows it until it dies), on something with a prompt (door, wall gun, box,
--   perk...) -> "item" with its name, anywhere else -> "spot". Hold the key = "help" at your own position.
-- The client sends intent (kind wish + aim point + the instance it hit); the server re-checks range / rate / the
-- instance and decides the kind and label (PingService). Pure data + rules, no Roblox APIs.
-- Pattern from co-op shooters' contextual ping systems [HYPOTHESIS, our own design]; no BO3 equivalent.

local PingConfig = {
	REMOTES_FOLDER = "PingRemotes",
	MAX_RANGE = 350, -- studs from the head to the aim point
	ORIGIN_SLACK = 12, -- studs the client's head may differ from the server's
	LIFETIME = 8, -- seconds a marker stays
	HELP_LIFETIME = 6,
	HOLD_TIME = 0.4, -- seconds held = help
	MIN_GAP = 0.6, -- seconds between two pings from one player
	BURST = 3, -- at most this many pings ...
	BURST_WINDOW = 5, -- ... in this many seconds
	MAX_ACTIVE = 3, -- markers per player at once (the oldest goes)
	LABEL_MAX = 24, -- characters
	KINDS = { "spot", "zombie", "item", "help" },
	GLYPH = { spot = "◆", zombie = "☠", item = "★", help = "✚" } :: { [string]: string },
	WORD = { spot = "HERE", zombie = "ZOMBIE", item = "", help = "HELP" } :: { [string]: string },
	COLOR = {
		spot = { 255, 214, 120 },
		zombie = { 235, 60, 45 },
		item = { 120, 210, 255 },
		help = { 120, 255, 140 },
	} :: { [string]: { number } },
}

local Logic = {}

export type Limit = { last: number, times: { number } }

function Logic.newLimit(): Limit
	return { last = -math.huge, times = {} }
end

-- true (and records it) when a ping at `now` is allowed for this player
function Logic.allow(l: Limit, now: number): boolean
	if now - l.last < PingConfig.MIN_GAP then
		return false
	end
	local kept = {}
	for _, t in l.times do
		if now - t < PingConfig.BURST_WINDOW then
			table.insert(kept, t)
		end
	end
	if #kept >= PingConfig.BURST then
		l.times = kept
		return false
	end
	table.insert(kept, now)
	l.times = kept
	l.last = now
	return true
end

-- The kind the server settles on: help stays help; a zombie hit beats a prompt; a prompt makes an item.
function Logic.kind(wish: any, isZombie: boolean, hasPrompt: boolean): string
	if wish == "help" then
		return "help"
	end
	if isZombie then
		return "zombie"
	end
	if hasPrompt then
		return "item"
	end
	return "spot"
end

-- A prompt's text cut to LABEL_MAX, "" when there is nothing usable.
function Logic.label(text: any): string
	if type(text) ~= "string" then
		return ""
	end
	local clean = string.gsub(text, "[%c]", "")
	if #clean > PingConfig.LABEL_MAX then
		clean = string.sub(clean, 1, PingConfig.LABEL_MAX - 1) .. "…"
	end
	return clean
end

-- The marker's text: "☠ ZOMBIE", "★ Wall gun", "✚ HELP" ...
function Logic.text(kind: string, label: string): string
	local word = if label ~= "" then label else (PingConfig.WORD[kind] or "")
	return (PingConfig.GLYPH[kind] or "◆") .. (if word ~= "" then " " .. word else "")
end

function Logic.lifetime(kind: string): number
	return if kind == "help" then PingConfig.HELP_LIFETIME else PingConfig.LIFETIME
end

return {
	config = table.freeze(PingConfig),
	logic = table.freeze(Logic),
}
