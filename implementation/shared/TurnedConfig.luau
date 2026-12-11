--!strict
-- TurnedConfig (D-139, owner 2026-12-11: "you get hit by the last zombie on earth and you become the zombie and you have
-- to fight your friends ... become a boss and have a super power ... they have better guns now ... they kill you to save
-- humanity"). The part of Chapter 4 where every player is the monster.
--   "fever"  bitten: slower, the screen beats red, still has guns
--   "husk"   turned: no guns, claws only, against three friends who do not want to shoot
--   "boss"   the Last Heart: one shared health bar, three powers, against survivors with far better guns. It cannot be
--            won: the bar always runs out.
-- All numbers are [ROBLOX] HYPOTHESIS balance values. Pure data + rules (Lune: Turned.spec).

export type Fighter = {
	name: string,
	skin: { number },
	shirt: { number },
	pants: { number },
	gun: string, -- WeaponModels id they hold
	health: number, -- claws take MeleeConfig.DAMAGE (150) a swipe
	immortal: boolean?, -- cannot be killed; leaves when the fight is over
	hurt: string?, -- spoken when first hit
	die: string?, -- spoken when they fall
}

local TurnedConfig = {
	ATTRIBUTE = "Turned", -- Player attribute: "fever" | "husk" | "boss" | nil
	FOLDER = "TurnedState", -- ReplicatedStorage: attributes BossHealth (0..1), Active; remotes Power (C->S), Fx (S->C)
	FEVER_SPEED = 0.8,
	SHOT_RANGE = 70, -- studs a friend shoots from
	STAND_OFF = 26, -- studs they like to keep
	SPAWN_MIN = 16, -- studs from any player
	HUSK = {
		mercy = 9, -- s before anybody can bring themselves to shoot
		shotEvery = 1.7,
		hitChance = 0.55,
		shotDamage = 6,
		floor = 12, -- a husk never drops below this health
		fighters = {
			{
				name = "DIEGO",
				skin = { 200, 150, 112 },
				shirt = { 60, 90, 130 },
				pants = { 50, 50, 56 },
				gun = "gravel_12",
				health = 1000,
				hurt = "It's me! It's DIEGO! The peaches! Remember the peaches!",
				die = "It's okay... it's okay. I know it's not you.",
			},
			{
				name = "RUTH",
				skin = { 110, 76, 56 },
				shirt = { 190, 60, 50 },
				pants = { 36, 40, 60 },
				gun = "bastion_ar",
				health = 1000,
				hurt = "Look at me. LOOK at me! You're still in there!",
				die = "The children... Wren. Go to the children.",
			},
			{
				name = "WREN",
				skin = { 226, 192, 170 },
				shirt = { 56, 46, 70 },
				pants = { 30, 30, 36 },
				gun = "ember_38",
				health = 1000,
				immortal = true,
				hurt = "Please. Please don't make me.",
			},
		} :: { Fighter },
	},
	BOSS = {
		health = 100,
		healthPerPlayer = 0.6, -- + this share for each player after the first
		alive = 4, -- survivors in the fight at once, + 1 per extra player
		every = 2.5, -- s between two of them coming in
		shotEvery = 1.15,
		hitChance = 0.75,
		shotDamage = 0.42, -- of the bar
		ramp = 55, -- s: their shots hurt twice as much after this long
		limit = 150, -- s: it ends no later than this
		killHeal = 1.5, -- of the bar, for each survivor that falls
		survivors = {
			{
				name = "WREN",
				skin = { 226, 192, 170 },
				shirt = { 56, 46, 70 },
				pants = { 30, 30, 36 },
				gun = "lumen_lance",
				health = 1000,
				immortal = true,
				hurt = "I'm not running any more!",
			},
			{
				name = "SOLDIER",
				skin = { 190, 150, 120 },
				shirt = { 62, 70, 52 },
				pants = { 46, 50, 40 },
				gun = "bulwark_lmg",
				health = 450,
			},
			{
				name = "MEDIC",
				skin = { 130, 92, 70 },
				shirt = { 190, 190, 186 },
				pants = { 60, 64, 72 },
				gun = "warden_dmr",
				health = 300,
			},
			{
				name = "FARMER",
				skin = { 214, 170, 140 },
				shirt = { 130, 60, 40 },
				pants = { 50, 60, 90 },
				gun = "arc_caster",
				health = 450,
			},
			{
				name = "RADIO OPERATOR",
				skin = { 90, 62, 46 },
				shirt = { 40, 60, 90 },
				pants = { 30, 34, 44 },
				gun = "bastion_ar",
				health = 300,
			},
		} :: { Fighter },
		-- what they shout, at these shares of the bar
		lines = {
			{ at = 0.85, who = "SOLDIER", text = "That's not a person any more! FIRE!" },
			{
				at = 0.65,
				who = "WREN",
				text = "It carried me out of Ashfall on its back. Keep shooting. KEEP SHOOTING!",
			},
			{
				at = 0.45,
				who = "RADIO OPERATOR",
				text = "There are eleven kids in that cellar! It does NOT get past us!",
			},
			{ at = 0.25, who = "WREN", text = "You told me you'd always get up. Please. Just this once... stay down." },
			{ at = 0.08, who = "", text = "Somewhere, very far away, someone is saying your name." },
		},
	},
	-- the powers of the Last Heart: cooldown (s), radius (studs), damage to survivors
	POWERS = {
		leap = { cooldown = 5, radius = 13, damage = 300, air = 1 },
		scream = { cooldown = 9, radius = 30, damage = 220 },
		heart = { cooldown = 35, radius = 55, damage = 450, heal = 8 },
	} :: { [string]: { cooldown: number, radius: number, damage: number, air: number?, heal: number? } },
	POWER_ORDER = { "leap", "scream", "heart" },
	POWER_NAMES = { leap = "LEAP", scream = "SCREAM", heart = "BLACK HEART" } :: { [string]: string },
	LEAP_UP = 52,
	LEAP_FORWARD = 62,
}

local Logic = {}

-- May this power be used now? `last` = when it was last used (nil = never).
function Logic.ready(power: any, now: number, last: number?): boolean
	local p = if type(power) == "string" then TurnedConfig.POWERS[power] else nil
	return p ~= nil and (last == nil or now - last >= p.cooldown)
end

-- The whole bar for `players` players.
function Logic.bossHealth(players: number): number
	local b = TurnedConfig.BOSS
	return b.health * (1 + b.healthPerPlayer * math.clamp(math.floor(players) - 1, 0, 3))
end

-- What one hit takes off the bar `t` s into the fight.
function Logic.bossHit(t: number): number
	local b = TurnedConfig.BOSS
	return b.shotDamage * (1 + math.max(0, t) / b.ramp)
end

-- Damage to a husk: it is hurt but never killed.
function Logic.huskDamage(health: number, amount: number): number
	return math.clamp(amount, 0, math.max(0, health - TurnedConfig.HUSK.floor))
end

-- Which shouted lines are due when the bar is at `share` (0..1); `said` = how many were said already.
function Logic.linesDue(share: number, said: number): number
	local n = said
	while n < #TurnedConfig.BOSS.lines and share <= TurnedConfig.BOSS.lines[n + 1].at do
		n += 1
	end
	return n
end

-- Does this state mean claws instead of guns?
function Logic.clawed(state: any): boolean
	return state == "husk" or state == "boss"
end

return { config = TurnedConfig, logic = table.freeze(Logic) }
