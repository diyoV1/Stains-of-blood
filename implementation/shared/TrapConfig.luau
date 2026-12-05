--!strict
-- TrapConfig (gap step 13, owner go 2026-12-05): the "Shock Gate", our electric trap. BO3 rules (S01
-- `_zm_traps.gsc`, `_zm_trap_electric.gsc`, read 2026-12-05 — [DECOMP] STRONGLY SUPPORTED):
--   * default cost 1000 (Config.TRAP_COST); waits for the power switch on maps that have one;
--   * electric trap: on for 40 s, then 60 s cooldown before it can be bought again;
--   * a zombie touching it dies (damage = its health + 666); trap kills give the buyer no kill points [HYPOTHESIS:
--     the killing blow has no player attacker];
--   * a player touching it is shocked: downed, unless they have the health perk and more than 100 health, then 50
--     damage. How often a player standing in it is re-shocked is not read: PLAYER_HIT_INTERVAL [HYPOTHESIS].
-- Pure data + rules (Lune-tested: Trap.spec).

local TrapConfig = table.freeze({
	DISPLAY_NAME = "Shock Gate",
	ACTIVE_TIME = 40, -- s
	COOLDOWN = 60, -- s
	REQUIRE_POWER = true,
	HEALTH_PERK = "perk_health", -- our Iron Vial
	PERK_DAMAGE = 50,
	PLAYER_HIT_INTERVAL = 0.5, -- s between shocks of one player [HYPOTHESIS]
	TICK = 0.1, -- s between trap checks
})

export type Phase = "ready" | "active" | "cooldown"

local Logic = {}

-- Phase of a trap bought at `boughtAt` (nil = never), at time `now`; second value = seconds left in that phase.
function Logic.phase(now: number, boughtAt: number?): (Phase, number)
	if boughtAt == nil then
		return "ready", 0
	end
	local t = now - boughtAt
	if t < TrapConfig.ACTIVE_TIME then
		return "active", TrapConfig.ACTIVE_TIME - t
	end
	if t < TrapConfig.ACTIVE_TIME + TrapConfig.COOLDOWN then
		return "cooldown", TrapConfig.ACTIVE_TIME + TrapConfig.COOLDOWN - t
	end
	return "ready", 0
end

-- What a shock does to a player: "down", or "hurt" with the damage.
function Logic.shock(hasHealthPerk: boolean, health: number): ("down" | "hurt", number)
	if not hasHealthPerk or health - 100 < 1 then
		return "down", 0
	end
	return "hurt", TrapConfig.PERK_DAMAGE
end

return {
	config = TrapConfig,
	logic = table.freeze(Logic),
}
