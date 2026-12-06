--!strict
-- BossConfig (D-040): the final-round boss. Owner decision 2026-12-02: the boss comes on round 25 and is the final round;
-- killing it wins the game, then the players vote to keep going (endless rounds, no more boss) or start a new game.
-- Original creature and name (not based on any Treyarch boss). Every number is a [ROBLOX] HYPOTHESIS balance placeholder:
-- BO3 boss rules are not researched and are not the model here.
-- Pure data, frozen.

local BossConfig = table.freeze({
	-- 25 — owner choice 2026-12-02 (AskUserQuestion) — final round
	FINAL_ROUND = 25,
	-- display name on the boss bar (original)
	NAME = "THE FOREMAN",
	-- boss health = HEALTH_MULT x the round's zombie health x player factor (see BossLogic.health)
	HEALTH_MULT = 40,
	-- each player after the first adds this share of the solo health
	HEALTH_PER_EXTRA_PLAYER = 0.6,
	-- size multiplier on top of the normal zombie scale
	SCALE = 1.9,
	-- WalkSpeed multiplier (calm / enraged)
	SPEED_MULT = 0.8,
	ENRAGED_SPEED_MULT = 1.15,
	-- swipe damage multiplier (zombie melee x this) and extra reach in studs (it is big)
	DAMAGE_MULT = 2.5,
	REACH_BONUS = 3,
	-- below this health share it enrages: faster, slams more often, roars
	ENRAGE_AT = 0.5,
	-- ground slam: every SLAM_INTERVAL s (enraged: ENRAGED_SLAM_INTERVAL) if a player is within SLAM_TRIGGER studs;
	-- SLAM_WINDUP s warning (red ring on the floor), then players inside SLAM_RADIUS take SLAM_DAMAGE at the centre
	-- falling to SLAM_EDGE_MULT at the edge and are thrown back
	SLAM_INTERVAL = 9,
	ENRAGED_SLAM_INTERVAL = 6,
	SLAM_TRIGGER = 18,
	SLAM_WINDUP = 1.2,
	SLAM_RADIUS = 16,
	SLAM_DAMAGE = 70,
	SLAM_EDGE_MULT = 0.3,
	SLAM_KNOCKBACK = 55, -- studs/s outward
	SLAM_UP = 25, -- studs/s up
	-- the normal horde keeps spawning during the boss fight at this share of the round's budget
	HORDE_SHARE = 0.5,
	-- points for every player when the boss dies
	KILL_REWARD = 2500,
	-- D-093 mid-game mini-boss: since D-092 the final round is the blood rite, so The Foreman (all the slam / enrage
	-- rules above) now walks in as a mini-boss MINI_DELAY s into each MINI_ROUNDS round (skipped on a hound night). It
	-- holds the round open until it dies; killing it pays MINI_REWARD to everyone and drops a power-up where it fell.
	MINI_ROUNDS = { 10, 17 },
	MINI_DELAY = 20,
	MINI_HEALTH_MULT = 18,
	MINI_REWARD = 1000,
	-- victory screen: seconds to vote; ties and no votes = keep going (endless)
	VICTORY_TIME = 20,
})

return BossConfig
