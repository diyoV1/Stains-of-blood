# Gap analysis: Stains of Blood vs Black Ops III Zombies fundamentals

> Status: DRAFT · Last updated: 2026-12-05 · Author/agent: bo3-researcher
> Overall confidence: mixed. BO3 rules come from `[DECOMP]` (S01, at most STRONGLY SUPPORTED, nothing VERIFIED yet: Mod
> Tools copy S02 still not checked, D-001), from existing research docs, or are labelled `[HYPOTHESIS]` (genre knowledge
> not backed by a source read in this project). Stains of Blood status was checked in code (`implementation/`) and in
> `project-management/decisions.md`. Impact and Effort columns are our own judgement (`[HYPOTHESIS]`).

## 1. Subject
A full list of what Stains of Blood (SoB) still lacks compared with the fundamentals of BO3 (T7) Zombies, by category, to
choose the next steps. Default (core-script) BO3 behaviour only. Map-specific content (Shadows of Evil beast mode, Der
Eisendrache bows, etc.) is listed only where it shows a *kind* of feature, never to copy it.

## 2. Explanation
How to read the tables:
- **BO3 behaviour**: short summary + origin tag + confidence. `S01 file :: function` = decompiled dump at `fe040b1`,
  described in our own words (no script text copied). "genre knowledge" = `[HYPOTHESIS]`: we believe it but did not read a
  source for it here.
- **SoB status**: `DONE` = exists in code (not necessarily playtested; almost nothing is playtested yet, see
  `project-management/game-audit.md`). `PARTIAL` = exists but differs in an important way or is incomplete. `MISSING` = no
  code found (searched with grep, 2026-12-05).
- **Impact on fun** H/M/L and **Effort** S/M/L (S = under a day of agent work, M = a few days, L = a week+ or needs owner
  assets) are `[HYPOTHESIS]` judgements.
- Original name suggestions replace any Treyarch-branded name (CLAUDE.md rule 6). They are placeholders until the owner picks.

## 3. Evidence (gap tables)

### 3.1 Round flow and pacing
| Feature | BO3 behaviour | SoB status | Impact | Effort |
|---|---|---|---|---|
| Zombies per round formula | 24 + per-player term, early-round scaling R1-R5 — [DECOMP] STRONGLY SUPPORTED — `round-management.md` | PARTIAL: formula in `RoundFormulas`, but live count = floor(BO3 x 1.5) + 2 x round (D-066, deliberate divergence) | M | S |
| Alive cap | 24 AI at once — [DECOMP] STRONGLY SUPPORTED — `spawning-and-zones.md` | DONE: `Config.ZOMBIE_AI_LIMIT = 24` (D-005 provisional; 4-player perf untested) | M | S |
| Spawn delay curve | 2.0/1.5/0.89/0.67 s by players, x0.95 per round, min 0.1 — [DECOMP] STRONGLY SUPPORTED | DONE: `RoundFormulas`, `SpawnScheduler` | M | S |
| Between-round break | 10 s + 2.5 s start beat — [DECOMP] STRONGLY SUPPORTED | DONE: `RoundConfig.BETWEEN_ROUND_TIME`, `ROUND_START_BEAT` (D-058) | M | S |
| Round end rule | budget spent and no live enemy, polled 1 s — [DECOMP] STRONGLY SUPPORTED | DONE: D-022 | H | S |
| Round 1 start | 8.25 s before first spawn — [DECOMP] STRONGLY SUPPORTED | DONE (variant): waits for PLAY, then `START_DELAY` 5 s (D-053) | L | S |
| Last-zombie sprint (R4-R9) | only when exactly one zombie is alive — [DECOMP] STRONGLY SUPPORTED | DONE: D-058 | M | S |
| Round-start / round-end music sting | music states driven by `_zm_audio.gsc :: sndmusicsystem_*` — [DECOMP] STRONGLY SUPPORTED (system exists; actual cues are assets) | MISSING: no audio ids anywhere (`SoundConfig` all empty) | H | S (wiring) + owner sounds |
| Round counter presentation | tally-mark/number change between rounds — [HYPOTHESIS] genre knowledge | DONE: `RoundBanner`, `RoundStatus` | M | S |
| Game length / climax | no final round; endless, ends on team wipe; map quests give an ending — [HYPOTHESIS] genre knowledge | DONE (own design): final boss R25 then endless vote (D-040). Backlog #6 suggests shorter-run option | H | M |

### 3.2 Zombie spawning and AI
| Feature | BO3 behaviour | SoB status | Impact | Effort |
|---|---|---|---|---|
| Zones and active spawn sets | spawns only in active/adjacent zones, uniform random pick — [DECOMP] STRONGLY SUPPORTED (UQ-007) | DONE: `ZoneService`, `ZoneGraph`, `SpawnService` | H | S |
| Window spawns + barricade entry | zombie spawns outside, tears boards, climbs in — [DECOMP] STRONGLY SUPPORTED — `barricades.md` | DONE: D-026 | H | S |
| Ground-rise ("riser") spawns | spawn kind with a rise-from-ground entry (`_zm_spawner.gsc`, `_zm_ai_faller.gsc` exists for ceiling fallers) — [DECOMP] STRONGLY SUPPORTED (existence) | PARTIAL: `MarkerSchema` accepts Kind `riser`; no rise animation found | M | M (animation) |
| Speed tiers walk/run/sprint by round roll | base = rounds done x 4, roll [S, S+35) — [DECOMP] STRONGLY SUPPORTED | DONE: `RoundFormulas` speed roll | H | S |
| Targeting | nearest valid player; downed/dead never targeted; points of interest override — [DECOMP] STRONGLY SUPPORTED | PARTIAL: nearest player + ignores downed (D-024); no point-of-interest (lure) system | M | M |
| Repath cadence | 0.5-1.0 s random, faster when close — [DECOMP] STRONGLY SUPPORTED | DONE (variant): 1.0 s repath, 10 Hz tick (D-005), `RepathScheduler` | M | S |
| Stuck failsafe / anti-hug | 30 s check, kill + requeue; touching 5 s downs target — [DECOMP] STRONGLY SUPPORTED | PARTIAL: stuck handling in `ZombieAIService` (D-059); anti-hug rule not found | M | S |
| Zigzag pathing | constants exist; default on/off UNKNOWN (UQ-035) | MISSING (straight paths) | L | S |
| Crawlers | explosive near a leg removes it, zombie crawls and still attacks — [DECOMP] STRONGLY SUPPORTED (UQ-037 details) | MISSING (D-044 deferred: needs animations) | M | M |
| Gibbing (limbs, head) | limb/head gibs on damage — [DECOMP] exists in `zombie_utility.gsc`; bullet-gib conditions UQ-037 | PARTIAL: head pop on headshot kill only (D-057) | M | M |
| Zombie attack range / angle | 64 units, ±60° — [DECOMP] STRONGLY SUPPORTED | DONE (converted, HYPOTHESIS units, D-002) | M | S |
| Zombie attack damage / cadence | engine melee on animation notetrack; amount UNKNOWN (UQ-011/017) | DONE as placeholder: `Config.ZOMBIE_MELEE_DAMAGE = 25` [ROBLOX] HYPOTHESIS | H | S (tune) |
| Zombies retreat during solo self-revive | flee to 480-960 units — [DECOMP] STRONGLY SUPPORTED (UQ-029) | MISSING (self-revive exists, no retreat found) | M | S |
| Zombie vocal states | ambient, sprint, behind, close, attack, teardown, crawler, pain, death, taunt — [DECOMP] STRONGLY SUPPORTED — S01 `_zm_audio.gsc :: zmbaivox_*` | MISSING (no zombie sounds) | H | S + sounds |
| Zombie looks / variety | several character models per map — [HYPOTHESIS] | DONE: `ZombieLookConfig` 6 skins x 9 outfits (D-061) | M | S |

### 3.3 Zombie health, player health and damage
| Feature | BO3 behaviour | SoB status | Impact | Effort |
|---|---|---|---|---|
| Zombie health curve | 150 +100/round to R9, then x1.1 truncated — [DECOMP] STRONGLY SUPPORTED (UQ-001) | DONE: `RoundFormulas`, `ZombieHealth` | H | S |
| Hit locations | head / neck / torso / limbs for points and damage — [DECOMP] (points) STRONGLY SUPPORTED; weapon multipliers UNKNOWN (UQ-009) | DONE: 6 hitboxes (D-032), per-gun head/limb mults [ROBLOX] HYPOTHESIS | H | S |
| Player base health 100 | [DECOMP] STRONGLY SUPPORTED — `last-stand.md` | DONE (Roblox default 100) | H | S |
| Player health regeneration | full refill after 2.4 s unhurt; at or under 20 % health wait 5 s then +10 %/0.05 s tick — [DECOMP] STRONGLY SUPPORTED — S01 `_zm_playerhealth.gsc :: playerhealthregen` (new 2026-12-05, answers UQ-016) | PARTIAL: no regen code found; Roblox's default character Health script (if present) regenerates differently. Must be checked in Studio (UQ-042) | H | S |
| Hit invulnerability window | 0.3-0.5 s invulnerable after a big hit — [DECOMP] STRONGLY SUPPORTED — same function (`invultime_*`) | MISSING (not found) | M | S |
| Low-health screen | red flashing overlay + blur at <= 20 % — [DECOMP] STRONGLY SUPPORTED — `_zm_playerhealth.gsc :: healthoverlay` | DONE (variant): `DamageVignette`, `HitDirection` | M | S |
| Armor | none in core BO3 (shields block hits) — [HYPOTHESIS] | DONE (own design): Kevlar vest loot (D-064) | L | — |
| Healing items | none in core BO3 (regen only) — [HYPOTHESIS] | DONE (own design): bandage / medkit (D-064). Note: with BO3-style regen these may become pointless; decide | L | S |
| Explosive self-damage | BO3 players take no/low self-damage from own explosives in ZM — UNKNOWN (not researched) | DONE (variant): grenades hurt zombies only (D-061) | L | S |

### 3.4 Special enemies and special rounds
| Feature | BO3 behaviour | SoB status | Impact | Effort |
|---|---|---|---|---|
| Special round (dogs) | map opt-in; first at start +4..6, then every 4-5; capped alive per player; last one drops Max Ammo — [DECOMP] STRONGLY SUPPORTED (health UQ-034) — `dog-rounds.md` | MISSING (researched, not built). Original name idea: "Hound Night" / "Ash Hounds" | H | M |
| Mini-bosses / special AI | many map AI types exist: margwa, mechz (Panzer), thrasher, raps, wasps, spiders, sentinel drones, keepers — [DECOMP] STRONGLY SUPPORTED (files exist in S01 `_zm_ai_*.gsc`); behaviour not researched | PARTIAL: own variants Sprinter / Bloater / Ironhide (D-044) + final boss (D-040); no mid-game mini-boss | H | M-L |
| Boss fight | quest-end bosses exist on several maps (`zm_castle_ee_bossfight.gsc`) — [DECOMP] (existence) | DONE (own design): The Foreman R25 (D-040), placeholder model | H | M (model) |
| Special zombie damage types | e.g. gas/explosive zombies on some maps — [HYPOTHESIS] | DONE (own): Bloater death burst (D-044) | M | — |
| Special-round warning | announcer line `dogstart` + fog/lighting change — [DECOMP] STRONGLY SUPPORTED (announcer id in `_zm_audio.gsc :: sndannouncer_init`); visuals [HYPOTHESIS] | MISSING | M | S |

### 3.5 Points economy
| Feature | BO3 behaviour | SoB status | Impact | Effort |
|---|---|---|---|---|
| Start points 500 | [DECOMP] STRONGLY SUPPORTED | DONE (D-023) | H | S |
| Hit 10 / kill 50 + location bonus / melee kill 130 | [DECOMP] STRONGLY SUPPORTED — `points-economy.md` | DONE (D-023) | H | S |
| Point rounding (`round_up_score`) | [DECOMP] STRONGLY SUPPORTED | DONE | L | S |
| Down / bleed-out penalties 5 % / 10 % | [DECOMP] STRONGLY SUPPORTED | DONE (D-024) | M | S |
| Double points scalar on every award | [DECOMP] STRONGLY SUPPORTED | DONE (D-043 Bounty) | M | S |
| Points pop-ups | floating +N on hit — [HYPOTHESIS] genre | DONE (`CenterFx.showPoints`) | M | S |
| Late-join points | BO3 hot-join gives points by round — UNKNOWN (not researched) | PARTIAL: late joiners get 500 at any round (`EconomyService` join) | M | S |
| Combo / style bonus | not in BO3 — | DONE (own design, D-047) | L | — |

### 3.6 Barricades
| Feature | BO3 behaviour | SoB status | Impact | Effort |
|---|---|---|---|---|
| Board tearing, one zombie per attack spot | [DECOMP] STRONGLY SUPPORTED; boards per window and tear time UNKNOWN (UQ-020/021) | DONE (D-026, HYPOTHESIS timings) | H | S |
| Repair 1 board / s, 10 pts, capped per round | [DECOMP] STRONGLY SUPPORTED | DONE (D-026) | H | S |
| Reach-through attack (zombie hits you through window) | 50 % chance within 109.8 units — [DECOMP] STRONGLY SUPPORTED | MISSING (`BarricadeService` header: "no zombie attack through the window") | M | S |
| Board-repair perk interaction | contradiction UQ-022 | n/a (no such perk) | L | — |
| Rebuild all (Carpenter) | [DECOMP] STRONGLY SUPPORTED | DONE (D-043 Rebuild) | M | S |
| Upgraded / metal boards | `_zm_pers_upgrades` / map-specific — [DECOMP] existence | MISSING | L | M |

### 3.7 Doors, debris, zones, power
| Feature | BO3 behaviour | SoB status | Impact | Effort |
|---|---|---|---|---|
| Buyable doors / debris that open zones | [DECOMP] STRONGLY SUPPORTED — `_zm_blockers.gsc` | DONE (D-023, MarkerSchema Kind door/debris) | H | S |
| Power switch | turns on perks, Pack-a-Punch, traps, doors — [DECOMP] STRONGLY SUPPORTED (`_zm_power.gsc`, perks wait for `power_on`) | PARTIAL: power slot + `PowerOn` (D-027); Forge needs power; **perks do not** (`PerkConfig.REQUIRE_POWER = false`) | M | S |
| Power-dependent world feedback | lights/machines switch on, announcer/music — [HYPOTHESIS] | MISSING (no lighting change on power found by grep) | M | S |
| Local power / multiple generators | map-specific (e.g. `_zm_power` add_powered_item) — [DECOMP] existence | MISSING | L | M |
| Teleporters / transport (jump pads, trams, zipline) | `_zm_jump_pad.gsc`, map scripts — [DECOMP] existence | MISSING | M | M |

### 3.8 Perks
| Feature | BO3 behaviour | SoB status | Impact | Effort |
|---|---|---|---|---|
| Health perk | 2500, +100 max health — [DECOMP] STRONGLY SUPPORTED | DONE: Iron Vial (D-028) | H | S |
| Revive perk + solo self-revive | 1500 / 500 solo, max 3 solo buys, revive x0.5, 10 s self-revive — [DECOMP] STRONGLY SUPPORTED | DONE (variant: 5 s self-revive, UQ-029) | H | S |
| Reload perk | 3000, speed value engine-side UNKNOWN (UQ-028) | DONE: Quickhands x0.5 HYPOTHESIS | H | S |
| Fire-rate perk | 2000, value UNKNOWN (UQ-028) | DONE: Twin Fang x1.33 HYPOTHESIS | M | S |
| Stamina perk (Stamin-Up) | 2000, `specialty_staminup` — [DECOMP] STRONGLY SUPPORTED (price, specialty); effect values engine-side UNKNOWN | MISSING. Name idea: "Long Stride" | M | S |
| Aim perk (Deadshot) | 1500, `specialty_deadshot` — [DECOMP] STRONGLY SUPPORTED (price); effect engine-side UNKNOWN | MISSING. Name idea: "Steady Eye" | L | S |
| Third weapon perk (Mule Kick) | 4000, weapon limit 3 — [DECOMP] STRONGLY SUPPORTED — `_zm_perk_additionalprimaryweapon.gsc` | MISSING (2 slots, `WeaponFeelConfig.SLOT_COUNT = 2`). Name idea: "Third Hand" | H | M |
| Web perk (Widow's Wine) | 4000; replaces grenades with webbing grenades, melee hits can web (50 %) and slow zombies — [DECOMP] STRONGLY SUPPORTED — `_zm_perk_widows_wine.gsc` | MISSING. Name idea: "Spinner's Kiss" | M | M |
| Reload shock perk (Electric Cherry) | on reload: shock radius 32-128 units and damage 1-1045 scaled by how empty the magazine was, cooldown after repeats; on going down: kills nearby weak zombies — [DECOMP] STRONGLY SUPPORTED; price registered as 10 in the dump (UQ-038) | MISSING. Name idea: "Static Bloom" | M | M |
| Random perk machine (Wunderfizz) | `_zm_perk_random.gsc` — [DECOMP] existence; rules not researched | MISSING. Name idea: "Fortune Still" | M | M |
| Perk limit 4 | [DECOMP] STRONGLY SUPPORTED | DONE (`PerkConfig.LIMIT`) | M | S |
| Perks lost on down | [DECOMP] STRONGLY SUPPORTED | DONE | H | S |
| Machines need power | [DECOMP] STRONGLY SUPPORTED | PARTIAL (off by design, D-027) | M | S |
| Perk jingles / drink animation / bottle | jingle + drink weapon `zombie_perk_bottle_*` — [DECOMP] (bottle weapons) | MISSING (no drink anim, no sound) | M | M |
| Free perk drop | `free_perk` power-up, never in the regular bag (`func_should_never_drop`) — [DECOMP] STRONGLY SUPPORTED | PARTIAL: hexball "Free Sample" gives one (D-062) | L | S |

### 3.9 Weapon upgrade machine (Pack-a-Punch style)
| Feature | BO3 behaviour | SoB status | Impact | Effort |
|---|---|---|---|---|
| Upgrade price | 5000 (1000 during the "bonfire sale" event) — [DECOMP] STRONGLY SUPPORTED — S01 `_zm_pack_a_punch.gsc :: vending_weapon_upgrade_cost` | DONE (own price via `UPGRADE_COST_*`, Blood Forge D-041; values HYPOTHESIS, UQ-031) | H | S |
| Take timer | 15 s to take the upgraded gun (`pack_a_punch.timeout`) — [DECOMP] STRONGLY SUPPORTED — `_zm_pack_a_punch_util.gsc` | PARTIAL: gun is upgraded in hand after 4 s; no take step / timer (`ArmoryService`) | M | S |
| Needs power | [DECOMP] STRONGLY SUPPORTED (powered item) | DONE (`FORGE_NEEDS_POWER`) | M | S |
| Repack / alternate ammo types | upgraded gun can be re-packed for 2500 to roll an elemental ammo type; 5 types: blast furnace, dead wire, fireworks, thunder wall, turned — [DECOMP] STRONGLY SUPPORTED (price + file names `scripts/zm/aats/`); effects not researched | MISSING. Name idea: "Rites" (e.g. "Ember Rite", "Storm Rite") | H | M |
| Upgraded stats | from weapon assets, not scripts — UNKNOWN (UQ-009) | DONE (own: 2x damage, +50 % mag, 2x reserve) | H | S |
| Upgraded camo / sound | [HYPOTHESIS] | PARTIAL: red look + ember strip; no sound | M | S |
| Upgrade quest to unlock machine | some maps (`zm_castle_pap_quest.gsc`) — [DECOMP] existence | MISSING (not needed) | L | M |

### 3.10 Random weapon box (Mystery Box style)
| Feature | BO3 behaviour | SoB status | Impact | Effort |
|---|---|---|---|---|
| Price 950 | default `old_cost` 950 — [DECOMP] STRONGLY SUPPORTED — S01 `_zm_magicbox.gsc` (init) | DONE (own price `BOX_COST_*`; UQ-031) | M | S |
| Cycle / spin | 40 cycles with slowing waits (0.05 -> 0.3 s) — [DECOMP] STRONGLY SUPPORTED — `treasure_chest_weapon_spawn` | DONE (own 4.2 s spin, D-041) | M | S |
| Weighting | uniform shuffle of eligible weapons; maps may add a custom weight function — [DECOMP] STRONGLY SUPPORTED — `treasure_chest_chooseweightedrandomweapon` | PARTIAL (deliberate): rarity weights (D-041) | M | S |
| Never a gun you hold / limited weapons | eligibility + `limited_weapon_below_quota` — [DECOMP] STRONGLY SUPPORTED | PARTIAL: never a held gun; no limited-copies rule (e.g. 1 wonder weapon per team) | L | S |
| Take time | weapon floats back and is removed after 12 s — [DECOMP] STRONGLY SUPPORTED — `timer_til_despawn` | DONE (own 9 s, D-041) | L | S |
| Teddy-bear move chance | no move before 4 uses; uses 4-7: 15 %; first location with >= 8 uses: certain; after a move: 30 % (8-12 uses), 50 % (13+) — [DECOMP] STRONGLY SUPPORTED — `treasure_chest_should_move` | PARTIAL: from 4th roll flat 18 % (D-041) | M | S |
| Refund on move | [HYPOTHESIS] (refund code not traced this session) | DONE (ash idol refund) | M | S |
| Box location light / beacon | [HYPOTHESIS] genre | DONE (PointLight on the active box, `ArmoryService`); no sky beam | M | S |
| Fire-sale event | all box spots active, cost 10, 30 s; only drops after the box has moved once — [DECOMP] STRONGLY SUPPORTED — `_zm_powerup_fire_sale.gsc` | MISSING. Name idea: "Open Reliquary" | M | S |
| Box joke / announcer on move | `boxmove` announcer + player vox — [DECOMP] STRONGLY SUPPORTED (ids exist) | MISSING | L | S |

### 3.11 Wall buys, ammo and weapon inventory
| Feature | BO3 behaviour | SoB status | Impact | Effort |
|---|---|---|---|---|
| Wall weapons with chalk outline | [DECOMP] (`_zm_weapons.gsc` wallbuys) | DONE (D-025, gun model + prompt) | H | S |
| Ammo buy price | ammo cost is a fraction of weapon cost (stock table) — UNKNOWN exact rule (not traced this session) | DONE (50 %, HYPOTHESIS, D-025) | M | S |
| Upgraded ammo price | [HYPOTHESIS] 4500 in BO3 genre knowledge, unsourced | DONE (own 4x) | L | S |
| Weapon slots | 2 primaries, 3 with the extra-weapon perk — [DECOMP] STRONGLY SUPPORTED | PARTIAL: 2 slots, no third | H | M |
| Starting pistol | [HYPOTHESIS] genre | DONE (Ember .38, D-056) | M | S |
| Weapon roster size | dozens of guns per map — [HYPOTHESIS] | PARTIAL: 15 guns + Arc Caster (`WeaponConfig`) | M | M |
| Weapon kits / attachments / camos | BO3 lets players set attachments for some weapons — [HYPOTHESIS] (not researched) | MISSING | L | L |
| Weapon damage / multipliers | in weapon assets — UNKNOWN (UQ-009) | DONE as [ROBLOX] HYPOTHESIS | H | S |

### 3.12 Power-ups
| Feature | BO3 behaviour | SoB status | Impact | Effort |
|---|---|---|---|---|
| Drop cycle (score threshold + 3 %, 4 per round) | [DECOMP] STRONGLY SUPPORTED — `powerups.md` | DONE (D-043) | H | S |
| Max Ammo / Insta-Kill / Double Points / Nuke / Carpenter | [DECOMP] STRONGLY SUPPORTED | DONE: Resupply / Deathtouch / Bounty / Purge / Rebuild | H | S |
| Ground time, blink, grab | 15 s + 40 blinks (26.5 s); 64-unit grab — [DECOMP] STRONGLY SUPPORTED | DONE (radius HYPOTHESIS, UQ-033) | M | S |
| Fire Sale | see 3.10 — [DECOMP] STRONGLY SUPPORTED | MISSING | M | S |
| Death Machine (minigun) | 30 s personal minigun, never with no-drop rule — [DECOMP] STRONGLY SUPPORTED — `_zm_powerup_weapon_minigun.gsc` | MISSING. Name idea: "Grinder" | H | M |
| Bonus points | team: random 100-2400 (1..24 x 100); never in the regular bag — [DECOMP] STRONGLY SUPPORTED — `_zm_powerup_bonus_points_team.gsc` | MISSING. Name idea: "Blood Tithe" | L | S |
| Free perk / empty perk slot | never in the regular bag (special sources) — [DECOMP] STRONGLY SUPPORTED | MISSING as power-up | L | S |
| Announcer call-out per power-up | announcer line per power-up id — [DECOMP] STRONGLY SUPPORTED — `_zm_audio.gsc :: sndannouncer_init` | MISSING (silent) | H | S + voice |
| Power-up HUD timers | [HYPOTHESIS] genre | DONE (`FunHud`) | M | S |
| Last dog / special-round reward drop | Max Ammo on the last dog — [DECOMP] STRONGLY SUPPORTED | MISSING (no special round) | M | S |

### 3.13 GobbleGum-style system (our Hexball machine)
| Feature | BO3 behaviour | SoB status | Impact | Effort |
|---|---|---|---|---|
| Pack chosen before the match | pack of 5 — [COMMUNITY] widely reported; official blog INACCESSIBLE (S81) -> HYPOTHESIS | DONE (D-062, pack of 5) | M | S |
| Machine price per round | 1st 500; 2nd 500 + 1000 x 2^floor(round/10); 3rd = 2nd x 2; 3 per round — [DECOMP] STRONGLY SUPPORTED — S01 `_zm_bgb_machine.gsc` (price function, `bgb_machine_max_uses_per_round = 3`) | PARTIAL: 500 / 1000 / 2000, no round scaling (D-062) | M | S |
| Gum count | 63 gum scripts in `scripts/zm/bgbs/` — [DECOMP] STRONGLY SUPPORTED (file count) | PARTIAL: 8 hexballs | M | M |
| Limit types | activated (player presses a key), time, rounds, event (uses) — [DECOMP] STRONGLY SUPPORTED — `_zm_bgb.gsc :: register` | PARTIAL: instant, rounds, until_used; **no player-activated or timed hexballs** | M | M |
| Machine moves between locations | `_zm_bgb_machine.gsc` has move logic; default "never move" flag — [DECOMP] (not fully read) | MISSING (not needed) | L | S |
| Rarity / meta-currency (classic vs mega, Liquid Divinium) | earned across games, rarer gums — [COMMUNITY] PARTIAL (S82 search snippets) | MISSING. Only if we add ethical progression (backlog #10); never sell randomness for Robux (S66) | M | L |
| Free first gum (dvar) | `scr_firstGumFree` dvar — [DECOMP] | MISSING (n/a) | L | S |

### 3.14 Melee and knife
| Feature | BO3 behaviour | SoB status | Impact | Effort |
|---|---|---|---|---|
| Quick melee on a key | [HYPOTHESIS] genre; damage from weapon asset UNKNOWN | DONE (H, 150 dmg [COMMUNITY] memory HYPOTHESIS, D-066) | H | S |
| Melee lunge | lunge toward target at short range — [HYPOTHESIS] genre, not researched | MISSING | M | S |
| Melee kill points 130 | 50 + 80 — [DECOMP] STRONGLY SUPPORTED | DONE | M | S |
| Buyable melee upgrade (Bowie Knife) | wall-buy melee weapon, default price 3000 — [DECOMP] STRONGLY SUPPORTED — `_zm_weap_bowie.gsc`, `_zm_melee_weapon.gsc` | MISSING. Name idea: "Butcher's Hook" / "Bone Saw" | M | S |
| Melee wonder items (one-inch punch, etc.) | map scripts (`_zm_weap_one_inch_punch.gsc`) — [DECOMP] existence | MISSING | L | M |
| Ballistic knife | `_zm_weap_ballistic_knife.gsc` — [DECOMP] existence | MISSING | L | M |
| Katana-type melee weapon | not in core — | DONE (own: Nightcleaver in `WeaponConfig`) | L | — |

### 3.15 Grenades and tacticals
| Feature | BO3 behaviour | SoB status | Impact | Effort |
|---|---|---|---|---|
| Lethal grenades refill each round | survivors (not downed) set to 2 if under 25 % of max, 3 if under 50 %, else 4 — [DECOMP] STRONGLY SUPPORTED — S01 `_zm.gsc :: award_grenades_for_survivors` | PARTIAL: +2 a round to everyone, max 4 (D-061); BO3 skips downed players and uses a 2/3/4 table | M | S |
| Grenade cooking | hold to cook, explode in hand — [HYPOTHESIS] genre | MISSING (fixed 2 s fuse on throw) | M | S |
| Lure grenade (Monkey Bomb) | thrown lure attracts zombies via points of interest (radius 200 / spacing config) — [DECOMP] STRONGLY SUPPORTED — `_zm_weap_cymbal_monkey.gsc`; box-only item [HYPOTHESIS] | MISSING. Name idea: "Wailing Doll" / "Bell Jar" | H | M |
| Other tacticals (Gersh device, Li'l Arnie, matryoshka) | map/DLC files (`_zm_weap_black_hole_bomb.gsc`, `_zm_weap_octobomb.gsc`, `_zm_weap_nesting_dolls.gsc`) — [DECOMP] existence | MISSING | M | M |
| Sticky grenade (semtex) | `_sticky_grenade.gsc` — [DECOMP] existence | MISSING | L | S |
| Grenade kills points / combo | [DECOMP] kill points same | DONE | L | S |

### 3.16 Equipment, traps, buildables, shields
| Feature | BO3 behaviour | SoB status | Impact | Effort |
|---|---|---|---|---|
| Traps (electric, fire) | buy 1000 default, run, then cooldown; trap kills counted — [DECOMP] STRONGLY SUPPORTED — S01 `_zm_traps.gsc`, `_zm_trap_electric.gsc` (duration/cooldown values not fully read) | MISSING (only player-harming `HazardService` zones). Name idea: "Shock Gate" / "Furnace Vent" | H | M |
| Placeable mines (bouncing betty) | per-player max, refill — [DECOMP] STRONGLY SUPPORTED (files, max-per-player rule) | MISSING. Name idea: "Trip Charge" | M | M |
| Buildables / craftables | collect parts around the map, build at a table — [DECOMP] STRONGLY SUPPORTED (`scripts/zm/craftables/_zm_craftables.gsc`, `_zm_craft_shield.gsc`) | MISSING (The Conduit storm cells are a light version, D-046) | H | M |
| Shield | craftable shield on back/held, blocks damage, can break; rocket-shield variants — [DECOMP] existence (`_zm_weap_riotshield.gsc`, `_zm_weap_rocketshield.gsc`); numbers not read | MISSING. Name idea: "Coffin Lid" / "Barricade Shield" | H | M |
| Turrets / auto-turret | `_zm_auto_turret.gsc` — [DECOMP] existence | MISSING | L | M |
| Hackables, gasmask, jump pads | map equipment — [DECOMP] existence | MISSING | L | M |

### 3.17 Wonder weapons and specialist weapons
| Feature | BO3 behaviour | SoB status | Impact | Effort |
|---|---|---|---|---|
| Wonder weapon per map | ray guns, thunder gun, staffs, bows, etc. (`_zm_weap_*`) — [DECOMP] existence | DONE (own: Arc Caster chain gun, quest reward, D-045) | H | S |
| Wonder weapon in the box | most come from the box with limited copies — [HYPOTHESIS] genre | PARTIAL: Arc Caster quest-only (mythic, no box weight) | M | S |
| Classic ray-gun-type box weapon | `_zm_weap_raygun_mark3.gsc` etc. — [DECOMP] existence | PARTIAL: Lumen Lance (energy) exists in roster | M | S |
| Specialist (hero) weapon | gadget power 0-100, wielded when full (`_zm_hero_weapon.gsc`); per-map heroes (gravity spikes, sword, gauntlet) — [DECOMP] STRONGLY SUPPORTED (power system); charge rule not traced | MISSING. Name idea: "Wrath" meter, e.g. "Grave Spikes" | H | M |
| Wonder-weapon upgraded form | via Pack-a-Punch or quest — [HYPOTHESIS] | DONE (forged Arc Caster +3 jumps) | M | S |

### 3.18 Last stand, revive, bleed-out
| Feature | BO3 behaviour | SoB status | Impact | Effort |
|---|---|---|---|---|
| Downed instead of dying | [DECOMP] STRONGLY SUPPORTED | DONE (D-024) | H | S |
| Pistol while downed | best pistol you own, else the last-stand pistol, given with max ammo; taken away after revive if you did not own it — [DECOMP] STRONGLY SUPPORTED — S01 `_zm_laststand.gsc :: laststand_give_pistol` and surrounding | MISSING (`PlayerStateService`: "no sidearm while downed") | H | M |
| Crawl while downed | slow prone movement — [HYPOTHESIS] genre (prone stance) | MISSING (`LastStandConfig.CRAWL_SPEED = 0`) | M | S |
| Revive 3 s, perk x0.5 | [DECOMP] STRONGLY SUPPORTED | DONE | H | S |
| Revive radius 75 units | [DECOMP] STRONGLY SUPPORTED | DONE (8 studs HYPOTHESIS) | M | S |
| Bleed-out time | engine dvar, UNKNOWN (UQ-015/030) | DONE (30 s HYPOTHESIS) | M | S |
| Solo self-revive | with revive perk only, 10 s — [DECOMP] STRONGLY SUPPORTED | DONE (variant 5 s) | H | S |
| Downed perk interaction (Electric Cherry on down) | [DECOMP] STRONGLY SUPPORTED | MISSING (no perk) | L | S |
| Dead -> spectate -> respawn at round end | [DECOMP] STRONGLY SUPPORTED (respawn) | PARTIAL: respawn DONE; spectate camera MISSING (hint text only in `LastStandHud`) | H | S |
| Revive feedback (icon on HUD/world, progress bar) | [DECOMP] (`primaryprogressbar*` vars in `_zm_laststand.gsc`) | DONE (downed screen, bleed-out bar, D-036) | M | S |

### 3.19 Co-op and social
| Feature | BO3 behaviour | SoB status | Impact | Effort |
|---|---|---|---|---|
| 1-4 players, scaling | count, spawn delay, dog count scale with players — [DECOMP] STRONGLY SUPPORTED | DONE (formulas), never tested with 4 real players | H | M (test) |
| Shared power-ups / team penalties | [DECOMP] STRONGLY SUPPORTED | DONE | M | S |
| Teammate outlines / names / downed icons | [HYPOTHESIS] genre | PARTIAL: downed tag over the player (`PlayerStateService` DownedTag, 200 studs); no teammate outlines | H | S |
| Invite friends / party | console party system — [HYPOTHESIS] | MISSING (no `PromptGameInvite`; backlog #9) | H | S |
| Hot join mid-game | BO3 public matches allow join — [HYPOTHESIS] | PARTIAL: late join works, 500 Blood at any round | M | S |
| Callouts / ping | voice chat; character VO calls out — [HYPOTHESIS] | MISSING (backlog #15) | M | M |
| Weapon trade / drop for teammates | not in BO3 core — | MISSING (fine) | L | — |

### 3.20 HUD and feedback
| Feature | BO3 behaviour | SoB status | Impact | Effort |
|---|---|---|---|---|
| Points list per player | score list for all players — [HYPOTHESIS] genre | PARTIAL: own score; team scores in Roblox player list? (leaderstats only Kills/Downs, D-050) | M | S |
| Round number | [HYPOTHESIS] genre | DONE | M | S |
| Ammo, perks, power-up timers, gum | [HYPOTHESIS] genre | DONE (`GunPanel`, `PerkHud`, `FunHud`, `GumToast`) | M | S |
| Hit markers | [HYPOTHESIS] (BO3 ZM hit markers were added in a patch — unsourced) | DONE (`CenterFx`) | M | S |
| Damage direction | [HYPOTHESIS] | DONE (`HitDirection`) | M | S |
| Minimap | BO3 ZM has no minimap — [HYPOTHESIS] | DONE (own, `Minimap`) | L | — |
| Interaction prompts with price | hint strings — [DECOMP] | DONE (ProximityPrompt) | H | S |
| "Next goal" / objective line | quests show hints only on some maps — [HYPOTHESIS] | PARTIAL (quest line only; backlog #5) | H | M |
| Kill feed / round summary | [HYPOTHESIS] | PARTIAL (combo popups, game-over stats) | L | S |

### 3.21 Audio
| Feature | BO3 behaviour | SoB status | Impact | Effort |
|---|---|---|---|---|
| Gun sounds | per weapon — [HYPOTHESIS] | MISSING in practice: wiring done (D-038), every id empty in `SoundConfig` | H | S (owner upload) |
| Zombie vocals by state | see 3.2 — [DECOMP] STRONGLY SUPPORTED | MISSING | H | S |
| Announcer | power-ups, box move, dog start — [DECOMP] STRONGLY SUPPORTED — `sndannouncer_init` | MISSING. Original voice needed | H | M |
| Music: round start/end, special round, game over, easter-egg song | music state system + `sndmusicsystem_eesetup` (hidden song) — [DECOMP] STRONGLY SUPPORTED | MISSING | H | M |
| Machine jingles (perks, box) | [HYPOTHESIS] | MISSING | M | S |
| Player character VO (kills, low ammo, "no money", oh-shit, etc.) | `_zm_audio.gsc` categories (`kill`, `headshot`, `oh_shit`, ...) — [DECOMP] STRONGLY SUPPORTED | MISSING | M | L |
| Low-health heartbeat | `sndZombieHealth` clientfield — [DECOMP] STRONGLY SUPPORTED | PARTIAL: adrenaline heartbeat pulse only (D-021) | M | S |
| Footsteps, impacts, UI | [HYPOTHESIS] | MISSING in practice (slots exist, ids empty) | H | S |

### 3.22 Easter eggs and side quests
| Feature | BO3 behaviour | SoB status | Impact | Effort |
|---|---|---|---|---|
| Main quest with ending | multi-step map quests and boss fights (`zm_castle_ee.gsc`, `_zm_sidequests.gsc`) — [DECOMP] existence | PARTIAL: The Conduit (3 cells, D-046) + R25 boss | H | L |
| Small side easter eggs (song, collectibles) | hidden song triggers (`sndmusicsystem_eesetup`) — [DECOMP] STRONGLY SUPPORTED | MISSING. Idea: 3 hidden "bleeding hearts" start a track | M | S |
| Quest reward items | wonder weapon upgrades, perma-perks — [HYPOTHESIS] | DONE (Arc Caster) | M | S |
| Per-map secrets in Hollowmere / Zone-7 | — | MISSING (Conduit is map-agnostic) | M | M |

### 3.23 Characters and dialogue
| Feature | BO3 behaviour | SoB status | Impact | Effort |
|---|---|---|---|---|
| 4 named playable characters | per-map crews (`zm_castle_characters.gsc`) — [DECOMP] existence; names branded, do not use | PARTIAL: one generic survivor (D-033) | M | M |
| Character VO and banter | [DECOMP] (`_zm_audio.gsc` dialog) | MISSING | M | L |
| Story delivery (radios, notes) | `_zm_radio.gsc` — [DECOMP] existence | MISSING. Idea: tape recorders / chapel letters in Hollowmere | M | M |

### 3.24 Difficulty and scaling
| Feature | BO3 behaviour | SoB status | Impact | Effort |
|---|---|---|---|---|
| Difficulty modes | BO3 base game: one difficulty (Zombies Chronicles/later added options — unsourced) — [HYPOTHESIS] | MISSING (backlog #16, `Config` says no difficulty) | M | M |
| Player-count scaling | [DECOMP] STRONGLY SUPPORTED | DONE | H | S |
| High-round health cap/overflow | keeps previous value on overflow (UQ-003) | DONE (`ZOMBIE_HEALTH_OVERFLOW_LIMIT`) | L | S |
| Spawn delay floor 0.1 s, round cap 60 | [DECOMP] STRONGLY SUPPORTED | DONE | M | S |

### 3.25 End game
| Feature | BO3 behaviour | SoB status | Impact | Effort |
|---|---|---|---|---|
| Game over on team wipe, 15 s scoreboard | [DECOMP] STRONGLY SUPPORTED (UQ-005) | DONE (D-022, `GameOverScreen`) | H | S |
| End-of-game stats per player | kills, headshots, downs, revives — [HYPOTHESIS] genre | DONE (D-050) | M | S |
| Quest ending / win state | [DECOMP] existence | DONE (own: boss victory + vote, D-040) | H | S |
| Return to lobby / play again | [HYPOTHESIS] | DONE (new game countdown) | M | S |

### 3.26 Stats, progression, challenges
| Feature | BO3 behaviour | SoB status | Impact | Effort |
|---|---|---|---|---|
| Persistent stats | `_zm_stats.gsc` tracks many stats — [DECOMP] STRONGLY SUPPORTED (existence) | MISSING (per-game only, D-050) | H | M |
| XP and rank | Zombies has its own XP progression (S83 snippet) — [COMMUNITY] PARTIAL; level cap and prestige count for Zombies UNKNOWN (UQ-039) | MISSING | H | M |
| Daily challenges / rewards | `_zm_daily_challenges.gsc` — [DECOMP] existence | MISSING | M | M |
| Weapon XP / unlocks | [HYPOTHESIS] | MISSING | M | M |
| Leaderboards (highest round) | [HYPOTHESIS] | MISSING (Roblox OrderedDataStore option) | M | S |
| Achievements / badges | `zm_*_achievements.gsc` — [DECOMP] existence | MISSING (Roblox badges possible) | M | S |
| Persistent upgrades (BO2-style perma-perks) | `_zm_pers_upgrades*.gsc` present in dump — [DECOMP]; whether active in BO3 UNKNOWN | MISSING (low priority) | L | M |

### 3.27 Menus, lobby, matchmaking, modes
| Feature | BO3 behaviour | SoB status | Impact | Effort |
|---|---|---|---|---|
| Solo / co-op | [HYPOTHESIS] | DONE (mode picker, D-062) | H | S |
| Map select | [HYPOTHESIS] | DONE (D-065, first player picks) | H | S |
| Map vote in co-op | [HYPOTHESIS] | MISSING (first player decides) | L | S |
| Loadout (gum pack, start weapon) | [HYPOTHESIS] | PARTIAL: hexball pack only | M | S |
| Other modes (grief/versus, Gauntlet-style challenge runs) | `_zm_game_module.gsc` (BO2 grief heritage), `_zm_turned.gsc` — [DECOMP] existence | MISSING (Versus = SOON, needs design, D-062) | M | L |
| Settings | [HYPOTHESIS] | DONE (volume, FOV, sens, blood, keybinds, saved D-049/D-066) | M | S |
| Private match / custom rules (starting round) | [HYPOTHESIS] | MISSING. Idea: "start at round N" option | M | S |
| Pause in solo | [HYPOTHESIS] genre | MISSING | M | S |

### 3.28 Accessibility and platforms
| Feature | BO3 behaviour | SoB status | Impact | Effort |
|---|---|---|---|---|
| Subtitles for VO | [HYPOTHESIS] | MISSING (no VO yet) | M | S |
| Colour-blind options | [HYPOTHESIS] | PARTIAL: headshot marker uses shape not only colour (`CenterFx`) | M | S |
| Aim assist on gamepad | console aim assist — [HYPOTHESIS] | MISSING (research first, backlog #4) | H | M |
| Mobile / touch controls | n/a in BO3 | PARTIAL: touch ADS toggle, peek buttons; never tested on a phone | H | M |
| Gamepad navigation in menus | [HYPOTHESIS] | PARTIAL (next-steps #16) | M | S |
| Motion/blood reduction | [HYPOTHESIS] | DONE (blood Off/Reduced, hit-stop off) | L | S |

### 3.29 Movement (BO3 Zombies)
| Feature | BO3 behaviour | SoB status | Impact | Effort |
|---|---|---|---|---|
| Sprint, slide, mantle | [HYPOTHESIS] (BO3 ZM removed thrust jump / wall-run of MP — unsourced) | DONE (D-014, D-018, own tuning) | H | S |
| Stamina-limited sprint | sprint duration extended by stamina perk — [HYPOTHESIS] | DONE (stamina bar, D-036) | M | S |
| Lean / peek | not in BO3 | DONE (own, D-042/D-048) | L | — |

## 4. Sources and URLs
- **S01** ate47/bo3-source @ `fe040b1` (https://github.com/ate47/bo3-source). 2026-12-05: tree listing via a blob-less
  shallow clone in the session scratchpad (outside the repo), plus raw fetches (scratchpad, not committed) of
  `_zm_magicbox`, `_zm_pack_a_punch`, `_zm_pack_a_punch_util`, `_zm_perks`, `_zm_perk_deadshot`, `_zm_perk_staminup`,
  `_zm_perk_widows_wine`, `_zm_perk_electric_cherry`, `_zm_perk_additionalprimaryweapon`, `_zm_perk_random`, `_zm_bgb`,
  `_zm_bgb_machine`, `_zm_laststand`, `_zm_playerhealth`, `_zm_melee_weapon`, `_zm_weap_bowie`, `_zm_weapons`,
  `_zm_powerup_fire_sale`, `_zm_powerup_free_perk`, `_zm_powerup_weapon_minigun`, `_zm_powerup_bonus_points_team`,
  `_zm_powerup_empty_perk`, `_zm_traps`, `_zm_trap_electric`, `_zm_weap_cymbal_monkey`, `_zm_hero_weapon`,
  `_zm_weap_riotshield`, `_zm_weap_rocketshield`, `_zm_weap_bouncingbetty`, `_zm_placeable_mine`, `_zm_power`,
  `_zm_audio`, `_zm_stats`, `_zm_daily_challenges`, `_zm_equipment`, `_zm_sidequests`, `_zm_timer`,
  `_zm_weap_ballistic_knife` (read with grep/sed; only the functions named in the tables were actually read).
  Already-local `ext/bo3-source/scripts/zm/_zm.gsc` (`award_grenades_for_survivors`).
- Existing research docs: `research/zombies/*.md`, `research/ai/zombie-ai.md`, `research/economy/points-economy.md`,
  `research/multiplayer/last-stand.md`, `research/game-design/*.md`.
- **S81** callofduty.com "GobbleGum 101" blog — INACCESSIBLE: ECONNRESET twice (2026-12-05).
- **S82** web search snippets on Liquid Divinium / Mega gums (segmentnext, sportskeeda) — PARTIAL, low reliability.
- **S83** Wikipedia "Call of Duty: Black Ops III" + Activision support "Prestige mode" — PARTIAL (search snippets only):
  Zombies has its own XP progression; MP 55 ranks + 10 prestiges + Master Prestige (MP only).
- Not used: Fandom wiki pages (HTTP 402 history, S27).

## 5. Relevant code references
BO3 (S01, paths under `scripts/zm/`): `_zm_magicbox.gsc :: treasure_chest_should_move`, `treasure_chest_weapon_spawn`,
`treasure_chest_chooseweightedrandomweapon`, `timer_til_despawn`; `_zm_pack_a_punch.gsc :: vending_weapon_upgrade_cost`;
`_zm_pack_a_punch_util.gsc` (timeout); `_zm_bgb_machine.gsc` (per-round price function, `bgb_machine_max_uses_per_round`);
`_zm_bgb.gsc :: register`; `_zm_playerhealth.gsc :: playerhealthregen`, `playerinvul`, `healthoverlay`;
`_zm_laststand.gsc :: laststand_give_pistol`; `_zm.gsc :: award_grenades_for_survivors`;
`_zm_perk_electric_cherry.gsc :: electric_cherry_reload_attack`, `electric_cherry_laststand`;
`_zm_perk_widows_wine.gsc` (melee web chance); `_zm_perk_additionalprimaryweapon.gsc` (limit 3);
`_zm_powerup_fire_sale.gsc :: func_should_drop_fire_sale`; `_zm_powerup_bonus_points_team.gsc`;
`_zm_traps.gsc` (default cost); `_zm_audio.gsc :: sndannouncer_init`, `zmbaivox_*`; `_zm_weap_bowie.gsc`.

Pseudocode (our words), box move chance:
```
if uses < 4: never move
else chance = uses + 20
  if never moved and uses >= 8: certain
  if 4 <= uses < 8: 15 %
  if moved before: 8..12 uses -> 30 %, 13+ -> 50 %
```
Gum price for a player's k-th buy this round (k = 0,1,2): k0 = 500; k1 = 500 + 1000 * 2^min(floor(round/10), 10); k2 = k1 * 2.

SoB: `implementation/server/*Service.luau`, `implementation/shared/*Config.luau` as cited per row.

## 6. Verified behaviour
None (no Mod Tools cross-check, no in-game observation). All BO3 rows are at most STRONGLY SUPPORTED.

## 7. Assumptions
- "MISSING" means grep found no code for it on 2026-12-05; a feature could exist under another name.
- Rows marked [HYPOTHESIS] genre knowledge are our own recollection and must be researched before they drive numbers.
- Impact/Effort are judgements for prioritisation, not measured.

## 8. Unknowns
New: UQ-038 (Electric-Cherry-type perk price, dump registers 10), UQ-039 (BO3 Zombies rank/prestige structure),
UQ-040 (stamina / aim perk effect values), UQ-041 (hero-weapon charge rule), UQ-042 (does our build regenerate player
health, and should we adopt the BO3 regen rule), UQ-043 (trap duration/cooldown and electric trap damage),
UQ-044 (shield health / damage blocked). Existing: UQ-009, UQ-011, UQ-015, UQ-020/021, UQ-028, UQ-031, UQ-033, UQ-035, UQ-037.

## 9. Roblox implementation considerations
Prioritised top 25 real next steps (our recommendation; every gameplay build still needs owner approval, CLAUDE.md
rule 8). Ordered by impact first, then by cost and dependencies.

| # | Step | Why (one line) |
|---|---|---|
| 1 | **Sound pass**: get the 45 picked sounds uploaded and wired (guns, impacts, footsteps, zombie vocals by state, round start/end stings, power-up pickups) | The game is silent; audio is the largest fun gap and the wiring already exists (D-038). |
| 2 | **First measured playtest** (solo + 2 clients on Zone-7 and Hollowmere) | Nothing above has been felt by a player; every tuning call depends on it. |
| 3 | **Player health regen + hit invulnerability (BO3 rule) and a decision on bandage/medkit** | Core survival rule now known from S01; regen state of our build is unknown (UQ-042). |
| 4 | **Zombie hit damage tuning** (UQ-011) against regen + 100/200 health | Decides whether rounds feel fair; currently a 25-damage placeholder. |
| 5 | **Pistol while downed + crawl** | Biggest last-stand gap; makes going down a fight instead of a wait. |
| 6 | **Spectate camera for dead players** | Dead players currently stare at nothing until round end. |
| 7 | **Special round: hound night** (researched in `dog-rounds.md`) | The classic BO3 pacing break every 4-6 rounds; research is done. |
| 8 | **Lure grenade (Wailing Doll)** + point-of-interest targeting | A core BO3 tool for escaping and training; needs a small AI hook. |
| 9 | **Third weapon perk + Stamina perk** | Cheapest perk additions with high player value; prices known. |
| 10 | **Perks require power** (turn `REQUIRE_POWER` on for maps with a switch) + power-on world feedback | Restores the BO3 "turn on the power" goal arc. |
| 11 | **Box move rule to BO3 table + Fire-sale power-up** | Both rules now sourced; small change in `ArmoryConfig` / `PowerupConfig`. |
| 12 | **Grinder power-up (minigun) + bonus points** | High-fun, low-cost power-up variety with sourced durations. |
| 13 | **Traps (1000 Blood, cooldown)** on each map | Map interactivity and a crowd-control choice that BO3 maps all have. |
| 14 | **Buildable shield** (parts around the map, build bench) | Adds the buildable loop and a defensive tool; needs design + numbers (UQ-044). |
| 15 | **Forge rites (alternate ammo effects, repack 2500)** | Gives late-game Blood a sink and makes upgraded guns exciting. |
| 16 | **Hexball pricing to BO3 round scaling + player-activated hexballs** | Sourced rule; activated gums are the most fun gum type. |
| 17 | **Specialist meter weapon** (charge by kills, wield when full) | A BO3 pillar that creates power spikes; needs research on charge rule (UQ-041). |
| 18 | **Announcer + music states** (original voice/music) | Readability of power-ups/special rounds and mood; depends on step 1. |
| 19 | **Invite friends + team score list + teammate outlines** | Co-op readability and Roblox growth (backlog #9). |
| 20 | **Persistent stats, highest round leaderboard, badges** | First session-to-session reason to return (audit row 3 = 1/5). |
| 21 | **Onboarding hints + next-goal line** | Non-BO3 players do not know repair/doors/power (backlog #5). |
| 22 | **Crawlers from explosives + more gibs** | Classic BO3 feel; needs crawl animation. |
| 23 | **Melee lunge + buyable melee upgrade (Butcher's Hook, 3000)** | Makes knifing a real strategy early-game. |
| 24 | **Grenade cooking + BO3 per-round refill table** | Small, sourced change to an existing system. |
| 25 | **Mobile/gamepad pass incl. aim-assist research** | Most Roblox players are on phones (S68); untested. |

Later (not in the top 25): Widow's-Wine-type and Electric-Cherry-type perks, random perk machine, mines, mini-boss
mid-game, map-specific secrets and song egg, characters with VO, XP/rank, daily challenges, difficulty modes, Versus.

Trade-offs: steps 7, 13, 14, 17 each add a new system — CLAUDE.md rule 1 asks for one major system at a time with a
dependency plan. Steps 3-6 and 9-12 are small changes to existing services and can go first.
