# Perks (core four)

> Status: DRAFT · Last updated: 2026-12-02 · Author/agent: main session (step 8, owner "do all of them")
> Overall confidence: STRONGLY SUPPORTED for prices, limit, health bonus, loss on down (decompiled scripts); UNKNOWN for the reload / fire-rate speed values (engine-side).

## 1. Subject
The four standard BO3 zombies perks that the Zone-7 plan uses: health (Juggernog), revive (Quick Revive), reload (Speed Cola) and fire rate (Double Tap 2.0). Default script behaviour; maps can override.
In our game they are **Iron Vial, Second Wind, Quickhands, Twin Fang** (`architecture/roblox-mapping.md`, D-004).

## 2. Explanation
A perk machine sells one perk for points. A player can hold a limited number of perks. Perks are lost when the player goes down. In BO3 the machines only work once the map's power is on. The health perk raises max health; the revive perk makes reviving faster and, in solo, lets the player revive themselves a limited number of times; the reload and fire-rate perks are engine "specialties" whose exact speed-ups are not in the scripts.

## 3. Evidence
| Claim | Origin | Confidence | Source |
|---|---|---|---|
| Health perk price 2500 | [DECOMP] | STRONGLY SUPPORTED | S01 `_zm_perk_juggernaut.gsc :: enable_juggernaut_perk_for_level` |
| Health perk adds `zombie_perk_juggernaut_health` = 100 to max health (`maxhealth + 100`); an upgraded variable of 150 exists | [DECOMP] | STRONGLY SUPPORTED | S01 `_zm_perk_juggernaut.gsc :: init_juggernaut`; `_zm_perks.gsc :: perk_set_max_health_if_jugg` |
| Base player health 100 | [DECOMP] | STRONGLY SUPPORTED | last-stand.md (S01 defaults) |
| Revive perk price: 1500 co-op, 500 solo | [DECOMP] | STRONGLY SUPPORTED | S01 `_zm_perk_quick_revive.gsc :: revive_cost_override` |
| Solo: each purchase gives one self-revive life; at most 3 purchases (`solo_lives_given >= 3`) | [DECOMP] | STRONGLY SUPPORTED | S01 `_zm_perk_quick_revive.gsc :: give_quick_revive_perk` |
| Revive time halved with the revive perk | [DECOMP] | STRONGLY SUPPORTED | last-stand.md (`revive_get_revive_time`) |
| Reload perk price 3000, specialty `specialty_fastreload` | [DECOMP] | STRONGLY SUPPORTED | S01 `_zm_perk_sleight_of_hand.gsc` |
| Fire-rate perk price 2000, specialty `specialty_doubletap2` | [DECOMP] | STRONGLY SUPPORTED | S01 `_zm_perk_doubletap2.gsc` |
| Reload-speed and fire-rate multipliers are not set in these scripts (engine specialties) | [DECOMP] | STRONGLY SUPPORTED (absence in the files read); values UNKNOWN | S01 same files |
| Perk limit 4 (`level.perk_purchase_limit = 4`) | [DECOMP] | STRONGLY SUPPORTED | S01 `_zm_perks.gsc :: init` |
| Machines wait for a `<perk>_power_on` notify before selling | [DECOMP] | STRONGLY SUPPORTED | S01 `_zm_perks.gsc :: vending_trigger_think`, `perk_machine_think` |
| Cannot buy while in last stand | [DECOMP] | STRONGLY SUPPORTED | S01 `_zm_perks.gsc :: vending_trigger_can_player_use` |
| Perks are removed on "player_downed" / death unless a retain rule applies | [DECOMP] | STRONGLY SUPPORTED | S01 `_zm_perks.gsc :: perk_think` |

## 4. Sources and URLs
- S01 ate47/bo3-source @ `fe040b1`, fetched 2026-12-02 (raw.githubusercontent.com, read via a summarising fetch tool — quotes above are short and were checked against the tool's verbatim excerpts): `scripts/zm/_zm_perk_juggernaut.gsc`, `_zm_perk_quick_revive.gsc`, `_zm_perk_sleight_of_hand.gsc`, `_zm_perk_doubletap2.gsc`, `_zm_perks.gsc`. Not copied into the repo.
- `can_player_purchase_perk` (how the limit is enforced) was not in the files read → UNKNOWN detail.

## 5. Relevant code references
- `_zm_perks.gsc :: perk_set_max_health_if_jugg` — new max = current max + jugg bonus (other branches for upgrades / "health_reboot").
- `_zm_perk_quick_revive.gsc :: revive_cost_override`, `give_quick_revive_perk`.
- `_zm_perks.gsc :: perk_think`, `vending_trigger_think`, `vending_trigger_can_player_use`.

## 6. Verified behaviour
None yet (S02 Mod Tools copy not checked; no in-game observation).

## 7. Assumptions
- Max health with the health perk = 100 + 100 = 200 (from the default branch only).
- Solo self-revive duration is not researched; we use 5 s (HYPOTHESIS).

## 8. Unknowns
- Reload-speed and fire-rate multipliers (engine specialty values) — new UQ.
- Whether Double Tap 2.0 also fires extra bullets (not in the scripts read).
- Solo self-revive duration.

## 9. Roblox implementation considerations
- `PerkService` (D-028): machines from InteractSlot `perk` markers, price from the slot's CostKey (Config `PERK_COST_*`).
- Effects as server-written Player attributes (`ReloadMult`, `FireRateMult`, `ReviveTimeMult`, `Perks`) that WeaponService validates against and the client uses for timing; health through `Humanoid.MaxHealth`.
- Power requirement off for now (`PerkConfig.REQUIRE_POWER = false`, D-027) so the prototype slice works without the control room.
- Revive hold time is a client-side ProximityPrompt duration; the server cannot time it exactly (accepted trade-off, same as all prompts).
