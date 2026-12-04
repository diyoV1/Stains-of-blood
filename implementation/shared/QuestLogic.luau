--!strict
-- QuestLogic (D-046): pure state machine for "The Conduit" (Lune-tested). QuestService drives it.
-- Stages: "cells" (collect) -> "charge" (all cells in, waiting) -> "charging" -> "done" (reward claimable).

local QuestLogic = {}

export type State = {
	stage: string,
	cells: number,
	taken: { [number]: boolean }, -- cell index -> collected
	charge: number, -- 0..1
	claimed: { [number]: boolean }, -- player UserId -> took the reward
}

function QuestLogic.new(): State
	return { stage = "cells", cells = 0, taken = {}, charge = 0, claimed = {} }
end

-- Takes cell `index` (1..count). Returns true when it was still there.
function QuestLogic.takeCell(state: State, index: number, count: number): boolean
	if state.stage ~= "cells" or index < 1 or index > count or state.taken[index] then
		return false
	end
	state.taken[index] = true
	state.cells += 1
	if state.cells >= count then
		state.stage = "charge"
	end
	return true
end

-- Starts charging the Conduit. Returns true when it started.
function QuestLogic.startCharge(state: State): boolean
	if state.stage ~= "charge" then
		return false
	end
	state.stage = "charging"
	return true
end

-- Advances the charge by dt. `near` = a living player is within the radius. Returns true on the step it completes.
function QuestLogic.tick(state: State, dt: number, near: boolean, cfg: any): boolean
	if state.stage ~= "charging" or dt <= 0 or dt ~= dt then
		return false
	end
	local rate = 1 / cfg.CHARGE_TIME
	if near then
		state.charge = math.min(1, state.charge + rate * dt)
	else
		state.charge = math.max(0, state.charge - rate * cfg.CHARGE_DRAIN * dt)
	end
	if state.charge >= 1 then
		state.stage = "done"
		return true
	end
	return false
end

-- A player claims the reward. Returns true the first time (per game) once the quest is done.
function QuestLogic.claim(state: State, userId: number): boolean
	if state.stage ~= "done" or state.claimed[userId] then
		return false
	end
	state.claimed[userId] = true
	return true
end

-- Picks `count` distinct indices out of `n` candidates (1..n) with `rand(k)` -> 1..k. Fewer when n < count.
function QuestLogic.pickDistinct(n: number, count: number, rand: (number) -> number): { number }
	local pool: { number } = {}
	for i = 1, n do
		table.insert(pool, i)
	end
	local out: { number } = {}
	while #out < count and #pool > 0 do
		local k = math.clamp(rand(#pool), 1, #pool)
		table.insert(out, table.remove(pool, k) :: number)
	end
	return out
end

return table.freeze(QuestLogic)
