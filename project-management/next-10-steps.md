# Next 20 steps (updated 2026-12-04)

(File name kept so old links work.) Owner asked for "the next 20 steps" on 2026-12-03. ✅ = done today by Claude.
Earlier today: fun pack D-043..D-048 (power-ups, special zombies, Arc Caster, The Conduit, combos, visible lean).

## Done today (no owner action needed)
1. ✅ **Settings kept after rejoining** (D-049): DataStore, validated on the server. Works once the place is published
   (or Studio > Game Settings > Security > "Enable Studio Access to API Services"). Checked in Studio: bad values are
   cleaned by the server (volume 99 → 1, unknown keys dropped); without DataStore access it warns once and carries on.
2. ✅ **Peek Hold / Toggle setting** (D-049), new row in Settings. Checked: panel fits with 11 rows.
3. ✅ **Peek on phone**: two round `<` `>` buttons next to the other action buttons (touch-only devices). NOT checked on
   a phone: try Studio's Device emulator.
4. ✅ **Slower walk while leaning** (x0.8 at full lean, `PeekConfig.LEAN_SPEED_MULT`).
5. ✅ **Game stats** (D-050): kills, headshots, revives, downs, Blood earned on the game-over card; Kills / Downs in
   the player list (Tab). Checked in Studio.

## Done 2026-12-04
- ✅ **All 10 guns on Sketchfab models** (D-052), loaded by asset id at server start, no manual import. Credits in game.
- ✅ **Gun animations** (D-054): real magazine / bolt parts, shell-by-shell pump reload, pump after each shot, break-open,
  rocket load, cell swap, katana draw + slash, left hand on the magazine / pump. Checked as stills in Studio, not yet by
  playing a full reload in a round.
- ✅ **#8 / #14 Round 1 waits for PLAY** (D-053). Checked in Studio with the real PLAY button.
- ✅ **#17 Credits screen** (D-055). Checked in Studio (open, list, BACK).
- ✅ **Starter revolver Ember .38** (D-056): 1 shot round 1, 2 shots round 2. **Head pop + death animation + zombie eyes**
  (D-057). **Round fixes** from research (D-058). **Stuck zombies + map onboarding pass** (D-059). Playtest all of these.
- Research audit + design backlog: `project-management/game-audit.md`, `project-management/design-backlog.md`.

## Owner (needs you)
6. **Play Zone-7** instead of the test arena: `rojo build maps/chernobyl/game+chernobyl.project.json -o zone7.rbxlx`.
   Note what feels bad.
7. **Studio bug list**: peek (Q / E, now also Toggle), guns, rocket, katana, box, forge, boss
   (`BossConfig.FINAL_ROUND = 2`), power-ups, Storm Cells (hold **F**), Arc Caster, Sprinters / Bloaters / Ironhides,
   combo popups, 2-client lean (Test > Clients and Servers). Write `tests/reports/playtest-2026-12-xx.md` or send a list.
8. ✅ (done, D-053) **Debug autostart**: with `DEBUG_AUTOSTART_ROUND` on, the round starts while you are still in the main menu, so an
   idle player gets downed behind the menu (the game-over card then shows on top of the menu). Turn it off for normal
   play, or tell me to start round 1 only after the first player presses PLAY.
9. **Sounds**: the 45 picked files are NOT on this PC (sounds folder empty; they were on the old D: drive). Copy them
   over, or tell Claude to re-download them from the sources in `content/asset-register.md` (needs ffmpeg to trim;
   Open Cloud audio may be capped at 10 uploads a month). Guns are done (D-052).
10. **Zombie look**: Avatar Setup on `zombie_walker`, walk / attack animations; send its licence link.
11. **Boss model**: a legal CC0 / CC-BY model for The Foreman.
12. **Publish a private test place** (needed for DataStore settings and a real multi-player test).

## Claude next (no owner input needed)
13. ✅ (fixed, D-059, needs a playtest) **Stuck zombies in the test arena** ("stuck for 12 s" in round 1): trace the path / spawn that traps them.
14. ✅ (done, D-053) **Start round 1 after PLAY** (if you say yes in step 8): RoundService waits for the first player to leave the menu.
15. **Keybind change in Settings**: rebind peek, interact (F), sprint, crouch, reload; saved with D-049.
16. **Gamepad pass**: check every prompt / menu works with a controller (D-pad peek already works).
17. ✅ (done, D-055) **Credits screen** listing every CC-BY asset from `content/` (required by the licences before publishing).
18. **Sound wiring** for box / forge / boss / power-ups / Arc Caster once step 9 gives ids.

## Together
19. **Map redo or second map** from step 6 feedback (tell me the vibe: city, lab, forest, prison...).
20. **4-player test + performance** (24 zombies, frame rate) and the content-rating questionnaire before publishing.
