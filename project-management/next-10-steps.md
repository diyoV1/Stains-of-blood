# Next 10 steps (after the 2026-12-02 autonomous run)

In dependency order. Each step: goal · deliverables · how you test it · risk. Everything from the run is UNVERIFIED in
Studio, so step 1 comes first and decides how much of steps 2–10 changes.

## 1. Studio playtest of the whole run (owner)
- **Goal:** find what breaks in the real engine before building more.
- **Deliverables:** a short bug list (`tests/reports/playtest-2026-12-xx.md`): invisible zombies gone? F7 counter numbers;
  hitboxes / push-off; placeholder survivor; 7 guns incl. shotgun pellets and rotary spin-up; reactions / limp / blood
  per setting; downed + game-over screens; Zone-7 all zones and doors; frame rate.
- **Test:** test arena then Zone-7, solo, then 2-client local server (Studio Test → Clients and Servers).
- **Risk:** medium — R6 joint axes for limp / knockback and Model:ScaleTo on the zombie rig are untested.

## 2. Import audio (owner + Claude)
- **Goal:** the game makes sound.
- **Deliverables:** upload the chosen files from `content/asset-register.md` (rename files with real gun names first),
  paste ids into `SoundConfig` (weapons, impacts, kills, UI) and the menu / movement / adrenaline sound slots; mix pass.
- **Test:** each gun: fire indoor/outdoor, reload stages, empty, switch; impacts on metal/wood/concrete; kill vs headshot kill.
- **Risk:** low — upload quota (100 / 30 days unverified); CC-BY credits must be shown in-game (step 9).

## 3. Survivor model + first-person arms (owner + Claude)
- **Goal:** realistic look instead of the placeholder.
- **Deliverables:** import one survivor (`content/character-import.md`), R15 check, `ViewmodelArms`; fix third-person gun
  weld / arm pose for R15.
- **Test:** spawn, revive, last stand, third-person gun seen by a second client; viewmodel arms reach the grips.
- **Risk:** medium — rigging / Avatar Setup quality; stylised CC0 models may not look "realistic" enough.

## 4. Reliquary box service (random weapon box)
- **Goal:** box slots on Zone-7 work; Thresher RX leaves the debug wall slot.
- **Deliverables:** research doc (BO3 box odds / move rules, [DECOMP]), design in `architecture/`, `BoxService`, weights
  config, tests.
- **Test:** unit tests on odds; Studio: buy, cycle, take, box moves.
- **Risk:** medium — needs research first (CLAUDE.md rule 1).

## 5. Blood Forge (weapon upgrade)
- **Goal:** late-round progression the roster table expects past ~R15.
- **Deliverables:** research doc, upgraded stats per gun, `UpgradeService` on the FORGE-1 slot (power required), HUD tag.
- **Test:** damage table vs zombie health R15–R30; Studio upgrade flow.
- **Risk:** medium — balance.

## 6. Zone-7 QA + pathing pass
- **Goal:** the full map plays fair.
- **Deliverables:** plan §16 checks: every spawn reaches every zone, no player-only ledges, open-spawn pen not enterable,
  pond / turbine lanes ≥ path agent width with 1.18× zombies (agent height 5 → maybe 6); fixes in `build_greybox.py`.
- **Test:** qa-engineer route checks + playtest each zone with 24 zombies.
- **Risk:** medium — scaled zombies vs doorways.

## 7. Settings persistence + device pass
- **Goal:** settings survive rejoin; UI works on phone / tablet / gamepad.
- **Deliverables:** DataStore-backed settings (or client `UserSettings`-free fallback), Device Emulator notes.
- **Test:** change, rejoin, values kept; emulator PC / phone / tablet; full gamepad navigation of the 10-row panel.
- **Risk:** low.

## 8. Zombie art + animation
- **Goal:** zombies look like the rest of the art direction.
- **Deliverables:** CC0 zombie model (Quaternius / Kenney, register) or in-house R6 mesh look; flinch / attack
  animations; hitboxes re-fitted to the mesh.
- **Test:** F7 counter, hit locations by part, ragdoll copy still works.
- **Risk:** medium — R6 vs R15 rig for zombies (D-005).

## 9. Credits + content-rating questionnaire
- **Goal:** legally and policy-clean publish.
- **Deliverables:** in-game credits screen from the register's Credits section; Roblox Maturity & Compliance
  questionnaire answered for **Moderate** (realistic blood: light; violence: moderate); decide on Restricted or not.
- **Test:** credits visible from the main menu; questionnaire result matches `FxSettings.TARGET_LABEL`.
- **Risk:** low — but publishing unrated restricts play.

## 10. Multiplayer + performance benchmark
- **Goal:** 4 players, 24 zombies, full effects at a playable frame rate on phones.
- **Deliverables:** finish the D-005 benchmark matrix (T7/T8), measure blood / impact caps, lag-compensation stats
  (WeaponService claim-miss rate > 5 % → build rewind).
- **Test:** 4-client local server + one real phone; MicroProfiler captures.
- **Risk:** high — client FPS issue seen in M1 (35.8 avg) is still unexplained.
