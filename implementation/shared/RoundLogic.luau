--!strict
-- RoundLogic: pure round-loop rules for RoundService (D-022). No Roblox APIs (Lune tests).
-- Research: research/zombies/round-management.md [DECOMP] STRONGLY SUPPORTED: a round ends when no live round enemies remain
-- AND the spawn budget is 0. Game over without last stand / PlayerStateService: every player in the game is dead
-- ([ROBLOX] HYPOTHESIS, interim until last-stand.md is implemented).

local RoundLogic = {}

-- true when the round is over: nothing left to spawn and no zombie alive.
function RoundLogic.roundOver(remainingToSpawn: number, aliveZombies: number): boolean
	return remainingToSpawn <= 0 and aliveZombies <= 0
end

-- Zombies the players still have to kill this round (HUD counter).
function RoundLogic.zombiesLeft(remainingToSpawn: number, aliveZombies: number): number
	return math.max(0, remainingToSpawn) + math.max(0, aliveZombies)
end

-- true when there is at least one player and none of them is alive. `alive` is one boolean per player.
function RoundLogic.allDown(alive: { boolean }): boolean
	if #alive == 0 then
		return false
	end
	for _, a in alive do
		if a then
			return false
		end
	end
	return true
end

-- Player count used for a round's budget: players in the game at round start, clamped to [minPlayers, maxPlayers].
function RoundLogic.budgetPlayers(count: number, minPlayers: number, maxPlayers: number): number
	return math.clamp(count, minPlayers, maxPlayers)
end

return table.freeze(RoundLogic)
