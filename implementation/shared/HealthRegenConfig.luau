--!strict
-- HealthRegenConfig (gap step 3, owner go 2026-12-05): player health regeneration and post-hit protection.
-- Source: `_zm_playerhealth.gsc :: playerhealthregen / playerinvul` (decompiled dump S01) — [DECOMP] STRONGLY SUPPORTED
-- (research/multiplayer/last-stand.md, research/gap-analysis-2026-12-05.md). Pure data + pure logic, no Roblox APIs.
--   * No damage for REGEN_DELAY s -> health climbs back to full.
--   * At or below LOW_FRACTION of max when hit last, the wait is LOW_DELAY s instead.
--   * Climbing = STEP_FRACTION of max every STEP_TIME s (10 % per 0.05 s: about half a second from empty to full).
--   * After a hit, the player cannot be hurt again for INVUL_TIME s (BO3 0.3-0.5 s after a big hit; we apply it to
--     every zombie hit so a crowd cannot delete a player in one frame — [HYPOTHESIS] simplification).

local HealthRegenConfig = table.freeze({
	REGEN_DELAY = 2.4,
	LOW_FRACTION = 0.2,
	LOW_DELAY = 5,
	STEP_FRACTION = 0.1,
	STEP_TIME = 0.05,
	INVUL_TIME = 0.3,
})

local Logic = {}

-- Seconds to wait after the last hit before health starts to come back.
function Logic.delayFor(healthAtHit: number, maxHealth: number): number
	if maxHealth > 0 and healthAtHit / maxHealth <= HealthRegenConfig.LOW_FRACTION then
		return HealthRegenConfig.LOW_DELAY
	end
	return HealthRegenConfig.REGEN_DELAY
end

-- New health after `dt` seconds of regeneration (clamped to max). `sinceHit` = seconds since the last hit.
function Logic.step(health: number, maxHealth: number, healthAtHit: number, sinceHit: number, dt: number): number
	if health <= 0 or health >= maxHealth or sinceHit < Logic.delayFor(healthAtHit, maxHealth) then
		return math.min(health, maxHealth)
	end
	local perSecond = maxHealth * HealthRegenConfig.STEP_FRACTION / HealthRegenConfig.STEP_TIME
	return math.min(maxHealth, health + perSecond * dt)
end

-- True while a fresh hit is still inside the protection window.
function Logic.isProtected(sinceHit: number): boolean
	return sinceHit >= 0 and sinceHit < HealthRegenConfig.INVUL_TIME
end

return {
	config = HealthRegenConfig,
	logic = table.freeze(Logic),
}
