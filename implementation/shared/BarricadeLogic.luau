--!strict
-- BarricadeLogic: pure window rules (D-026), research/zombies/barricades.md [DECOMP] STRONGLY SUPPORTED. No Roblox APIs.
-- Boards are a list of booleans: true = closed (in place), false = open (torn off).

local BarricadeLogic = {}

function BarricadeLogic.closedCount(boards: { boolean }): number
	local n = 0
	for _, closed in boards do
		if closed then
			n += 1
		end
	end
	return n
end

-- Uniformly random index among boards whose state equals `closed` (true: pick one to tear, false: one to repair).
-- `rand(n)` returns an integer 1..n (injected so tests are deterministic). nil when there is none.
function BarricadeLogic.pickBoard(boards: { boolean }, closed: boolean, rand: (n: number) -> number): number?
	local candidates: { number } = {}
	for i, state in boards do
		if state == closed then
			table.insert(candidates, i)
		end
	end
	if #candidates == 0 then
		return nil
	end
	return candidates[rand(#candidates)]
end

-- Per-round repair cap: min(perRound x round, max).
function BarricadeLogic.repairCap(round: number, perRound: number, max: number): number
	return math.min(perRound * math.max(1, round), max)
end

-- handle_post_board_repair_rewards: add the reward to the player's round total FIRST, then pay only when the new total
-- is strictly below the cap. Returns (pay, newTotal). The total grows even when nothing is paid.
function BarricadeLogic.repairReward(total: number, reward: number, cap: number): (boolean, number)
	local newTotal = total + reward
	return newTotal < cap, newTotal
end

return table.freeze(BarricadeLogic)
