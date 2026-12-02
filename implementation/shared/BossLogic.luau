--!strict
-- BossLogic (D-040): pure rules for the final-round boss (Lune-tested). BossService applies them.

local BossLogic = {}

export type Cfg = {
	HEALTH_MULT: number,
	HEALTH_PER_EXTRA_PLAYER: number,
	ENRAGE_AT: number,
	SLAM_RADIUS: number,
	SLAM_DAMAGE: number,
	SLAM_EDGE_MULT: number,
	SLAM_INTERVAL: number,
	ENRAGED_SLAM_INTERVAL: number,
}

-- Boss max health from the round's zombie health and the player count (1-4+).
function BossLogic.health(cfg: Cfg, zombieHealth: number, players: number): number
	local n = math.max(1, math.floor(players))
	local factor = 1 + (n - 1) * cfg.HEALTH_PER_EXTRA_PLAYER
	return math.max(1, math.floor(zombieHealth * cfg.HEALTH_MULT * factor + 0.5))
end

-- true once health share is at or below ENRAGE_AT.
function BossLogic.enraged(cfg: Cfg, health: number, maxHealth: number): boolean
	if maxHealth <= 0 then
		return false
	end
	return health / maxHealth <= cfg.ENRAGE_AT
end

function BossLogic.slamInterval(cfg: Cfg, enraged: boolean): number
	return if enraged then cfg.ENRAGED_SLAM_INTERVAL else cfg.SLAM_INTERVAL
end

-- Slam damage to a player `dist` studs from the boss: full at 0, SLAM_EDGE_MULT at the radius, 0 outside.
function BossLogic.slamDamage(cfg: Cfg, dist: number): number
	if dist ~= dist or dist > cfg.SLAM_RADIUS then
		return 0
	end
	local t = math.clamp(dist / cfg.SLAM_RADIUS, 0, 1)
	return math.max(1, math.floor(cfg.SLAM_DAMAGE * (1 + (cfg.SLAM_EDGE_MULT - 1) * t) + 0.5))
end

-- Victory vote: "restart" only with a strict majority of the votes cast; otherwise "continue".
function BossLogic.voteResult(continueVotes: number, restartVotes: number): string
	return if restartVotes > continueVotes then "restart" else "continue"
end

return table.freeze(BossLogic)
