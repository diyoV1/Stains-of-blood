--!strict
-- MatchTicket (D-117): the match choice a party carries from the lobby to the match place in its teleport data.
-- Teleport data can be read and changed by the client (research/roblox/lobby-and-matchmaking.md, S88), so a ticket
-- carries CHOICES ONLY (never points, items or rewards) and the match place validates it again before using it.
-- Pure (Lune-tested): the caller supplies what is known about maps, difficulties, PvP rules and story chapters.
--
-- Ticket = { mode = "Zombies" | "Story" | "Versus", map = <map id>, opt = <difficulty id or PvP rules id>?, p = <party id>? }

local MatchTicket = {}

export type Ticket = { mode: string, map: string, opt: string?, p: string? }

export type Known = {
	mapMode: { [string]: string }, -- map id -> "Zombies" | "Deathmatch" (the map's own Mode attribute)
	isDifficulty: (any) -> boolean,
	isRules: (any) -> boolean,
	isStoryMap: (string) -> boolean,
}

local MAX_STRING = 64

local function str(v: any): string?
	if type(v) == "string" and #v > 0 and #v <= MAX_STRING then
		return v
	end
	return nil
end

-- Returns a clean ticket (unknown fields dropped, bad option -> nil = the map's default), or nil + reason.
function MatchTicket.validate(raw: any, known: Known): (Ticket?, string?)
	if type(raw) ~= "table" then
		return nil, "type"
	end
	local mode, map = str(raw.mode), str(raw.map)
	if mode == nil or map == nil then
		return nil, "fields"
	end
	local mapMode = known.mapMode[map]
	if mapMode == nil then
		return nil, "map"
	end
	local opt = str(raw.opt)
	if mode == "Versus" then
		if mapMode ~= "Deathmatch" then
			return nil, "map_mode"
		end
		if opt ~= nil and not known.isRules(opt) then
			opt = nil
		end
	elseif mode == "Zombies" or mode == "Story" then
		if mapMode == "Deathmatch" then
			return nil, "map_mode"
		end
		if mode == "Story" and not known.isStoryMap(map) then
			return nil, "story"
		end
		if opt ~= nil and not known.isDifficulty(opt) then
			opt = nil
		end
	else
		return nil, "mode"
	end
	return { mode = mode, map = map, opt = opt, p = str(raw.p) }, nil
end

-- The arguments MapSelect's choice takes: (mapId, difficulty-or-rules, modeArg). Story passes `storyModeId`.
function MatchTicket.toChoice(t: Ticket, storyModeId: string): (string, string?, string?)
	return t.map, t.opt, if t.mode == "Story" then storyModeId else nil
end

return MatchTicket
