--!strict
-- PartyLogic (D-117): pure party rules for the lobby (Lune-tested, no Roblox APIs). PartyService keeps the Party
-- tables and replicates them. A "server" in the PLAY menu is one Party.
--   * members are user ids in join order; members[1] is always the leader (leader leaves -> oldest member leads)
--   * the leader picks the match (mode + map + option) and FILL; a new pick clears everyone's READY except the leader
--   * START needs the leader, at least one member, everyone READY and no more members than the mode allows

local PartyLogic = {}

export type Pick = { mode: string, map: string?, opt: string? }

export type Party = {
	id: string,
	members: { number },
	ready: { [number]: boolean },
	pick: Pick,
	fill: boolean,
	started: boolean,
}

export type Cfg = { PARTY_MAX: { [string]: number } }

function PartyLogic.new(id: string, leader: number, mode: string): Party
	return {
		id = id,
		members = { leader },
		ready = {},
		pick = { mode = mode },
		fill = false,
		started = false,
	}
end

function PartyLogic.maxFor(party: Party, cfg: Cfg): number
	return cfg.PARTY_MAX[party.pick.mode] or 4
end

function PartyLogic.leader(party: Party): number?
	return party.members[1]
end

function PartyLogic.isMember(party: Party, userId: number): boolean
	return table.find(party.members, userId) ~= nil
end

function PartyLogic.hasRoom(party: Party, cfg: Cfg): boolean
	return #party.members < PartyLogic.maxFor(party, cfg)
end

-- Adds a member. Returns ok, reason ("member" | "full" | "started" | "closed").
-- `viaFill` = a stranger from JOIN A SERVER / QUICK PLAY: only allowed while FILL is on. Invites ignore FILL.
function PartyLogic.join(party: Party, userId: number, cfg: Cfg, viaFill: boolean): (boolean, string?)
	if party.started then
		return false, "started"
	end
	if PartyLogic.isMember(party, userId) then
		return false, "member"
	end
	if viaFill and not party.fill then
		return false, "closed"
	end
	if not PartyLogic.hasRoom(party, cfg) then
		return false, "full"
	end
	table.insert(party.members, userId)
	return true, nil
end

-- Removes a member. Returns true when the party is now empty (the caller deletes it).
function PartyLogic.leave(party: Party, userId: number): boolean
	local i = table.find(party.members, userId)
	if i then
		table.remove(party.members, i)
		party.ready[userId] = nil
	end
	return #party.members == 0
end

-- Leader-only kick. Returns ok.
function PartyLogic.kick(party: Party, by: number, target: number): boolean
	if by == target or PartyLogic.leader(party) ~= by or not PartyLogic.isMember(party, target) then
		return false
	end
	PartyLogic.leave(party, target)
	return true
end

function PartyLogic.setReady(party: Party, userId: number, ready: boolean): boolean
	if not PartyLogic.isMember(party, userId) or party.started then
		return false
	end
	party.ready[userId] = if ready then true else nil
	return true
end

-- Leader-only. `valid` is checked by the caller (MatchTicket.validate). A mode with a smaller cap than the current
-- member count is refused (e.g. 6 players cannot switch from Versus to Zombies).
function PartyLogic.setPick(party: Party, by: number, pick: Pick, cfg: Cfg): (boolean, string?)
	if PartyLogic.leader(party) ~= by or party.started then
		return false, "leader"
	end
	local cap = cfg.PARTY_MAX[pick.mode]
	if cap == nil then
		return false, "mode"
	end
	if #party.members > cap then
		return false, "too_many"
	end
	party.pick = { mode = pick.mode, map = pick.map, opt = pick.opt }
	for uid in party.ready do
		if uid ~= by then
			party.ready[uid] = nil
		end
	end
	return true, nil
end

function PartyLogic.setFill(party: Party, by: number, fill: boolean): boolean
	if PartyLogic.leader(party) ~= by or party.started then
		return false
	end
	party.fill = fill
	return true
end

-- Whether START may go now. Returns ok, reason ("leader" | "no_map" | "not_ready" | "too_many" | "started").
function PartyLogic.canStart(party: Party, by: number, cfg: Cfg): (boolean, string?)
	if party.started then
		return false, "started"
	end
	if PartyLogic.leader(party) ~= by then
		return false, "leader"
	end
	if party.pick.map == nil then
		return false, "no_map"
	end
	if #party.members > PartyLogic.maxFor(party, cfg) then
		return false, "too_many"
	end
	for _, uid in party.members do
		if uid ~= by and not party.ready[uid] then
			return false, "not_ready"
		end
	end
	return true, nil
end

-- Whether the party belongs on the JOIN A SERVER list.
function PartyLogic.isOpen(party: Party, cfg: Cfg): boolean
	return party.fill and not party.started and PartyLogic.hasRoom(party, cfg)
end

export type OpenEntry = { id: string, mode: string, count: number, max: number }

-- QUICK PLAY: the fullest open entry of that mode that still has room (ties: first in the list). nil = none.
function PartyLogic.pickQuick(entries: { OpenEntry }, mode: string, exclude: string?): OpenEntry?
	local best: OpenEntry? = nil
	for _, e in entries do
		if e.mode == mode and e.count < e.max and e.id ~= exclude then
			if best == nil or e.count > best.count then
				best = e
			end
		end
	end
	return best
end

return PartyLogic
