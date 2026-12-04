--!strict
-- ComboConfig (D-047): style points for skilful play (ComboService). Our own design: BO3 has no combo system
-- ([HYPOTHESIS] design, [ROBLOX] HYPOTHESIS values). Bonuses go through EconomyService.award, so Bounty doubles them.
-- Kept small on purpose: a round's combos should be worth a perk or a door, never more than the kills themselves.

local ComboConfig = {}

-- Kill streak: kills less than STREAK_WINDOW seconds apart keep the streak alive.
ComboConfig.STREAK_WINDOW = 3
-- Streak milestones (kills in the streak) -> bonus and label.
ComboConfig.STREAKS = table.freeze({
	table.freeze({ kills = 5, bonus = 50, label = "BLOODLUST" }),
	table.freeze({ kills = 10, bonus = 100, label = "CARNAGE" }),
	table.freeze({ kills = 20, bonus = 200, label = "MASSACRE" }),
	table.freeze({ kills = 35, bonus = 350, label = "UNSTOPPABLE" }),
})
-- Multi-kill: 2+ zombies killed by the same shot (pellets, beams, rockets, swings, chain lightning).
ComboConfig.MULTI_BONUS_PER_EXTRA = 20 -- per kill after the first
ComboConfig.MULTI_LABELS = table.freeze({ [2] = "DOUBLE KILL", [3] = "TRIPLE KILL", [4] = "QUAD KILL" })
ComboConfig.MULTI_LABEL_MAX = "SLAUGHTER" -- 5 or more
-- Headshot chain: this many headshot kills in a row (any non-head kill resets it).
ComboConfig.HEADSHOT_CHAIN = 3
ComboConfig.HEADSHOT_BONUS = 40
ComboConfig.HEADSHOT_LABEL = "DEADEYE"
-- Close call: a kill while your health is at or below this share of max health.
ComboConfig.CLOSE_CALL_HEALTH = 0.3
ComboConfig.CLOSE_CALL_BONUS = 50
ComboConfig.CLOSE_CALL_LABEL = "CLOSE CALL"
ComboConfig.CLOSE_CALL_COOLDOWN = 5 -- s between two close-call bonuses
-- Melee kill bonus label (no extra points: a knife kill already pays more), shown for the feel.
ComboConfig.MELEE_LABEL = "BUTCHERED"

ComboConfig.REMOTE_NAME = "ComboFx" -- in EconomyRemotes: (label, bonus) to the earner only

return table.freeze(ComboConfig)
