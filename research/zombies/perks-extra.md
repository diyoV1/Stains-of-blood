# Extra perks: shock-on-reload, web perk, random perk machine (BO3 Electric Cherry, Widow's Wine, Der Wunderfizz)

## 1. Subject
How three BO3 perk systems work, for our own versions: "Static Coil" (shock on reload), "Black Silk" (webs) and the
"Bone Dice" random perk machine (names in `architecture/roblox-mapping.md`).

## 2. Explanation
- **Shock on reload:** starting a reload releases a shock around the player. Its size and damage grow the emptier the
  magazine was. Reloading again soon after hits fewer and fewer zombies. Going down releases one big shock.
- **Webs:** the perk swaps your lethal grenades for web grenades and your knife for a web knife. Knife hits can web a
  zombie. A zombie hitting you sets off a web blast (it uses one grenade). Webbed zombies are slowed, or wrapped almost
  still, and give points over time. They can drop a grenade refill.
- **Random perk machine:** pay, the machine cycles bottles, then offers a random perk you don't have. Take it within
  10 s or lose it. After some uses it moves to another spot (only on maps with several spots) and refunds that use.

## 3. Evidence
All from ate47/bo3-source @ `fe040b1` (S01), fetched 2026-12-05 into `ext/bo3-source/` (not committed). [DECOMP]
STRONGLY SUPPORTED at most (not cross-checked with Mod Tools, S02).

**Shock on reload** — `scripts/zm/_zm_perk_electric_cherry.gsc`
- `electric_cherry_reload_attack`: on `reload_start`, `n_fraction = clip / clip_max`;
  radius = `linear_map(n_fraction, 1, 0, 32, 128)` units (full mag 32, empty 128);
  damage = `linear_map(n_fraction, 1, 0, 1, 1045)`. **Note:** the decompiled code sets `n_clip_current = 1`,
  `n_clip_max = 10` as constants, so as dumped it always uses fraction 0.1 (radius 118.4, damage 940.6). This looks
  like a decompiler or stub artefact. Using the real magazine fraction is our [HYPOTHESIS].
- Consecutive reloads: 1st = no limit, 2nd = 8 zombies, 3rd = 4, 4th = 2, 5th+ = none. `electric_cherry_cooldown_timer`
  resets the count after `0.25 (x reload multiplier) + 3` s without a new reload. The same weapon is not counted again
  until its reload completes (`wait_on_reload`).
- A zombie killed by the shock gives +40 points. Survivors are stunned for 4 s (`electric_cherry_stun`: ignoreall,
  `wait 4`). Each zombie is hit 0.1 s after the previous one, closest first.
- `electric_cherry_laststand`: on going down, every zombie within 500 units takes 1000 damage (+40 per kill, survivors
  stunned).
- `register_perk_basic_info(..., 10, ...)`: price **10** in the dump. That looks like a placeholder, and the real price
  is UNKNOWN from code. Ours is 2000 [HYPOTHESIS].

**Webs** — `scripts/zm/_zm_perk_widows_wine.gsc`
- Price 4000 (`register_perk_basic_info`).
- `widows_wine_perk_activate`: lethal grenade → `sticky_grenade_widows_wine`, knife → web knife.
- `widows_wine_zombie_damage_response`: on a melee hit from a player with the perk, if the weapon is the web grenade or
  `randomfloat(1) <= 0.5` (50 %): within 100 units (`distancesquared <= 10000`) of the hit point → cocoon, otherwise →
  slow.
- Cocoon: animation rate 0.1 for 16 s; the player gets 10 points every 1.6 s, at most 10 times
  (`widows_wine_cocoon_zombie_score(e_player, 16, 10)`).
- Slow: animation rate 0.7 for 12 s; 10 points every 2 s, at most 6 times.
- `widows_wine_damage_callback`: when the player is hit while holding web grenades, `widows_wine_contact_explosion`
  throws one at the player's position (+48 units up) and uses one grenade. The decompiled condition is malformed
  (`MOD_EXPLOSIVE && (MOD_MELEE ...)`). Our reading, "a zombie's melee hit", is a [HYPOTHESIS].
- `widows_wine_zombie_death_watch`: a webbed zombie killed by the player drops a grenade power-up with 20 % chance
  (15 % if killed by the web grenade, 25 % if by the web knife).
- The web grenade's own radius and damage are in its weapon asset, which is not in the scripts: UNKNOWN.

**Random perk machine** — `scripts/zm/_zm_perk_random.gsc`
- Cost 1500 (`level._random_zombie_perk_cost`).
- `machine_think`: pay → 1 s → bottles cycle 3 s → offer. The grab window is 10 s (`time_out_check: wait 10`).
- `get_weighted_random_perk`: random order over the machine's perk list; the first one the player does not have.
- The player's perk purchase limit is checked (`get_player_perk_purchase_limit`).
- It moves after `randomintrange(3, 7)` uses, only if the map has more than one machine spot. On a move, that use is
  refunded.

## 4. Sources and URLs
- S01 ate47/bo3-source @ fe040b1: `scripts/zm/_zm_perk_electric_cherry.gsc`, `_zm_perk_widows_wine.gsc`,
  `_zm_perk_random.gsc` (raw.githubusercontent.com, 2026-12-05).

## 5. Code references
See Evidence (path + function name). No code copied.

## 6. Verified behaviour
None observed in-game. Everything is [DECOMP] STRONGLY SUPPORTED at most, or as labelled.

## 7. Assumptions
- Unit → stud factor ~0.072 (same as the lure and rites; D-002 still open): 32 / 128 / 100 / 500 units →
  2.3 / 9.2 / 7.2 / 36 studs. [HYPOTHESIS]
- "Animation rate" in BO3 also slows movement (the walk is root-motion driven), so we use it as a move-speed multiplier.
  [HYPOTHESIS]

## 8. Unknowns
- The real stock price of the shock perk (the dump says 10).
- The web grenade's blast radius and damage (weapon asset).
- Whether stock Electric Cherry reads the real clip fraction (the dump has constants).

## 9. Roblox implementation considerations
- Server hooks are needed on reload start (WeaponService), knife hit (MeleeService), zombie melee on a player
  (ZombieAIService damage hook), grenade detonation (GrenadeService) and going down (PlayerStateService.Downed).
- Slow and cocoon use `ZombieAIService.stagger` / `stun` (speed multiplier + no attacks).
- Our frags are not swapped for a separate web grenade. With the web perk, frag blasts also web zombies near the
  centre, and a zombie's hit uses one frag for a web blast at your feet. This is simpler than a separate grenade type
  [HYPOTHESIS].
- Random machine: one spot per map, so it never moves. The grab step is kept: the offered perk can be taken within 10 s.
