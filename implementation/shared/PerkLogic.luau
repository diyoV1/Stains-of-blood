--!strict
-- PerkLogic: pure perk rules (D-028), research/zombies/perks.md. No Roblox APIs (Lune tests).
-- A player's perks are a list of ids; the Player attribute "Perks" carries them as "a,b,c".

local PerkLogic = {}

function PerkLogic.encode(perks: { string }): string
	return table.concat(perks, ",")
end

function PerkLogic.decode(text: any): { string }
	local out: { string } = {}
	if type(text) == "string" then
		for id in string.gmatch(text, "[^,]+") do
			table.insert(out, id)
		end
	end
	return out
end

-- Why a purchase is refused, or nil when it is allowed.
-- owned: current perks · limit: max perks · soloRevivesBought: Second Wind buys this game (solo only).
function PerkLogic.refusal(
	perkId: string,
	owned: { string },
	limit: number,
	solo: boolean,
	soloRevivesBought: number,
	soloReviveMax: number
): string?
	if table.find(owned, perkId) then
		return "owned"
	end
	if #owned >= limit then
		return "limit"
	end
	if perkId == "perk_revive" and solo and soloRevivesBought >= soloReviveMax then
		return "solo_limit"
	end
	return nil
end

-- Price: the slot's price, except Second Wind in solo (revive_cost_override).
function PerkLogic.price(perkId: string, slotCost: number, solo: boolean, soloReviveCost: number): number
	if perkId == "perk_revive" and solo then
		return soloReviveCost
	end
	return slotCost
end

-- Multipliers / bonus the owned perks give: (maxHealthBonus, reloadMult, fireRateMult, reviveTimeMult).
function PerkLogic.effects(owned: { string }, cfg: any): (number, number, number, number)
	local has = function(id: string): boolean
		return table.find(owned, id) ~= nil
	end
	return if has("perk_health") then cfg.HEALTH_BONUS else 0,
		if has("perk_reload") then cfg.RELOAD_MULT else 1,
		if has("perk_firerate") then cfg.FIRE_RATE_MULT else 1,
		if has("perk_revive") then cfg.REVIVE_TIME_MULT else 1
end

return table.freeze(PerkLogic)
