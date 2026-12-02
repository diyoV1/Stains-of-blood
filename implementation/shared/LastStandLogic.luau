--!strict
-- LastStandLogic: pure life-state rules (D-024). No Roblox APIs (Lune tests).
-- States: "Alive" -> (fatal hit) "Downed" -> (revive) "Alive" | (bleed-out timer) "Dead" -> (round end / new game) "Alive".
-- A hit that is not fatal keeps the player Alive. Downed and Dead players take no zombie damage.

export type State = "Alive" | "Downed" | "Dead"

local LastStandLogic = {}

-- What a hit of `amount` does to a player with `health`: "ignore" (not Alive / bad amount), "hurt" or "down".
function LastStandLogic.onDamage(state: State, health: number, amount: number): string
	if state ~= "Alive" or type(amount) ~= "number" or amount ~= amount or amount <= 0 then
		return "ignore"
	end
	return if health - amount > 0 then "hurt" else "down"
end

function LastStandLogic.canRevive(target: State, reviver: State, sameplayer: boolean): boolean
	return target == "Downed" and reviver == "Alive" and not sameplayer
end

-- Seconds of bleed-out left (never negative).
function LastStandLogic.bleedoutLeft(endsAt: number, now: number): number
	return math.max(0, endsAt - now)
end

-- Distance check with slack (server side; the prompt distance is only a client hint).
function LastStandLogic.inReach(distance: number, reach: number, slack: number): boolean
	return distance == distance and distance <= reach + slack
end

return table.freeze(LastStandLogic)
