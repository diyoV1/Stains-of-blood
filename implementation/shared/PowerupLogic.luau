--!strict
-- PowerupLogic (D-043): pure drop rules, research/zombies/powerups.md. No Roblox APIs (Lune tests).
-- Mirrors `watch_for_drop`, `powerup_drop`, `get_next_powerup` and `powerup_timeout` (_zm_powerups.gsc, S01 [DECOMP]).

local PowerupLogic = {}

export type DropState = {
	scoreToDrop: number, -- team score total that raises the drop flag next
	increment: number, -- grows x INCREMENT_GROWTH every time the flag is raised
	dropItem: boolean, -- `zombie_drop_item`: the next kill may drop
	dropsThisRound: number, -- `level.powerup_drop_count`
}

export type Bag = { order: { string }, index: number }

-- Start of a game: threshold = players x start points + increment (`watch_for_drop`).
function PowerupLogic.newDropState(players: number, startPoints: number, cfg: any): DropState
	return {
		scoreToDrop = math.max(1, players) * startPoints + cfg.DROP_INCREMENT,
		increment = cfg.DROP_INCREMENT,
		dropItem = false,
		dropsThisRound = 0,
	}
end

-- `totalScore` = points every player has EARNED this game (spending does not lower it). Raises the flag when the total
-- passes the threshold, then moves the threshold to total + the grown increment. Returns true when the flag was raised.
function PowerupLogic.updateScore(state: DropState, totalScore: number, cfg: any): boolean
	if totalScore > state.scoreToDrop then
		state.increment *= cfg.INCREMENT_GROWTH
		state.scoreToDrop = totalScore + state.increment
		state.dropItem = true
		return true
	end
	return false
end

-- A zombie died: should it drop? `roll01` in [0, 1). Returns (drop, reason) with reason "score" | "random" | why not.
-- BO3: randomint(100) > 2 needs the score flag; 0..2 (3 %) drops anyway. The cap is checked first.
function PowerupLogic.wantsDrop(state: DropState, cfg: any, roll01: number): (boolean, string)
	if state.dropsThisRound >= cfg.MAX_PER_ROUND then
		return false, "cap"
	end
	local r = math.floor(math.clamp(roll01, 0, 0.999999) * 100)
	if r > math.floor(cfg.RANDOM_CHANCE * 100) - 1 then
		if not state.dropItem then
			return false, "no_flag"
		end
		return true, "score"
	end
	return true, "random"
end

-- The drop really happened (it landed in the playable area): count it and lower the flag.
function PowerupLogic.commitDrop(state: DropState)
	state.dropsThisRound += 1
	state.dropItem = false
end

function PowerupLogic.roundStart(state: DropState)
	state.dropsThisRound = 0
end

-- Shuffled bag (`randomize_powerups` / `get_next_powerup`): walks the order, reshuffles when it wraps.
-- `shuffle` shuffles a list in place (math.random in the game, a fixed function in tests).
function PowerupLogic.newBag(ids: { string }, shuffle: ({ string }) -> ()): Bag
	local order = table.clone(ids)
	shuffle(order)
	return { order = order, index = 1 }
end

-- Next id the bag allows (`get_valid_powerup`: skips ids whose drop rule says no). nil when nothing is allowed.
function PowerupLogic.nextFromBag(bag: Bag, allowed: (string) -> boolean, shuffle: ({ string }) -> ()): string?
	for _ = 1, #bag.order * 2 do
		local id = bag.order[bag.index]
		bag.index += 1
		if bag.index > #bag.order then
			bag.index = 1
			shuffle(bag.order)
		end
		if id and allowed(id) then
			return id
		end
	end
	return nil
end

-- Lifetime on the ground: total seconds before it vanishes (15 + blinks = 26.5 s with the BO3 numbers).
function PowerupLogic.lifetime(cfg: any): number
	local t = cfg.SOLID_TIME
	for _, phase in cfg.BLINKS do
		t += phase.count * phase.step
	end
	return t
end

-- Is the pickup drawn at `age` seconds? (visible, expired). Blink i (0-based) is hidden when i is odd.
function PowerupLogic.visibleAt(age: number, cfg: any): (boolean, boolean)
	if age < cfg.SOLID_TIME then
		return true, false
	end
	local t = age - cfg.SOLID_TIME
	local i = 0
	for _, phase in cfg.BLINKS do
		for _ = 1, phase.count do
			if t < phase.step then
				return i % 2 == 0, false
			end
			t -= phase.step
			i += 1
		end
	end
	return false, true
end

-- New end time for a timed power-up picked at `now` while it already ends at `currentEnd` (0 = off).
function PowerupLogic.timerEnd(now: number, currentEnd: number, cfg: any): number
	if cfg.STACK and currentEnd > now then
		return currentEnd + cfg.DURATION
	end
	return now + cfg.DURATION
end

-- Point scalar while Bounty ends at `doubleEnd`.
function PowerupLogic.pointScalar(now: number, doubleEnd: number, cfg: any): number
	return if doubleEnd > now then cfg.DOUBLE_POINTS_SCALAR else 1
end

-- Rebuild may only drop once enough windows are fully torn down.
function PowerupLogic.carpenterAllowed(destroyedWindows: number, cfg: any): boolean
	return destroyedWindows >= cfg.CARPENTER_MIN_DESTROYED
end

return table.freeze(PowerupLogic)
