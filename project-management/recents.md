# Recents — what to do next

Newest session on top. Each entry lists the date and PC, what was done, and **what to do next**. `/recent` reads this file.
Claude adds an entry at the end of every session (before the last commit). Keep about the last 10 entries and delete older ones.

---

## 2026-12-11 — main PC: sound, Satan's Blood, zombies, story co-op + saves, achievements, spectate (D-140)

**Done (all committed, NOT pushed):** cutscene sounds and spoken voices (`FoleyConfig`, `CutsceneSound`); Satan's Blood
skin; zombie wounds (`ZombieLookConfig.wounds`, `NPCService.applyWounds`, ribs mesh 110871136866169); story save points
per player (`StoryConfig.packSave`, profile Save1..4, menu CONTINUE / START OVER / INVITE, `#4n` = start over);
32 achievements (`ProfileConfig.BADGES`, `AchievementPanel`, `AchievementToast`); spectate views (`SpectateConfig`).

**Next:**
1. Owner: 2-player test of story co-op: save, quit, come back, continue; watch a friend with the new spectate views (F / Q / E).
2. Listen to the cutscene voices; say which characters need a different voice (`FoleyConfig.VOICES`).
3. Make the badges on the Creator Dashboard and put their ids in `ProfileConfig.BADGES` (`id = 0` now).
4. Leftovers: translate Chapter 4 strings, 24-zombie performance with wounds, phone / controller check.

**Notes:** voices use the engine's text-to-speech quota (about 6 lines a minute per player); a line without a voice
still shows as text. Saves only work in the published game (no DataStore in local Studio files).

---

## 2026-12-11 — main PC: chapter locks + final Chapter 4 (D-138, D-139)

**Done (all committed, NOT pushed):** D-138 (arcade mode, third person, secret song, gunsmith by class, translations,
Triad blade, crawl polish). D-139: chapters unlock in order (you, the owner, can open all of them) and the final chapter:
the last zombie bites you, you turn, you fight your friends with claws, become a boss with 3 powers, then choose how it ends.
Ground floors are now thick: bodies could fall through them when the game lagged.

**Next:**
1. Owner: play Chapter 4 start to finish without skipping, then in 2 to 4 player co-op. Say what feels off.
2. Look check: new guns, Twin Irons, new perks / hexballs, Soul Seals on Zone-7 and Ashfall.
3. 24-zombie performance, phone and controller test.
4. Translate the Chapter 4 strings (`maps/tools/make_translations.py`).

**Notes:** a grey Studio 3D view just means the window is minimised. `git fsck` shows 2 missing trees in old unreferenced
history; main is intact. Waiting on the owner: publish + API access, place / pass / badge ids, boss and zombie model link,
2 to 4 player test, sound review, "push".

---

## 2026-12-10 — main PC: "do everything that's missing" (D-129 to D-137)

**Done (all committed, NOT pushed):** safe saves, story v3 + music, rewards and comfort settings, live events / codes /
prestige / map vote, team deathmatch, Cinder Works and Drowned Court, lobby join, first-night guide, and D-137: Grave Gun
turret, Blood Gates (teleporters), Bone Springs, 4 guns (Longnail, Mourner, Gospel, Cinder Maw), Twin Irons, 2 perks,
4 hexballs, 2 Forge rites, Silk Pouch, Soul Seals on Zone-7 and Ashfall, Hunter Sight glow.

**Next:**
1. Restart Studio (its 3D view went black, also outside the game), then look at D-137 in a match. Only checked so far:
   tests pass, the extras spawn on Ashfall, a jump pad launches the player. Not checked: gates, turret, rites, guns, Twin Irons look.
2. Arcade mode: 4th preset in `DifficultyConfig`; on GameStarted call `InteractionService.devOpenAll/devPowerOn`
   (not in story); keep arcade off the highest-round leaderboard (`ProfileService.endGame`).
3. Third person toggle: new client module; move the camera back at RenderPriority.Last, restore it on PreSimulation, so
   aiming code is untouched; hide the gun with ViewmodelHide, show the character; off in Versus.
4. Secret song: 3 hidden items per map, a "secret" layer in `MusicConfig.LAYERS`.
5. GUNSMITH (`CamoPanel`): gun list grouped by class, bigger on phones. Translations. Menu character colours. Crawl polish.
6. Docs: D-137 sounds in `content/asset-register.md` section 8 (9116335315, 9125989548, 9120710896) and the D-133 ones; `progress.md`.

**Notes:** waiting on the owner: publish + API access, place / pass / badge ids, boss and zombie model link, "push".

---

## 2026-12-07 (late night) — main PC: story mode v2

**Done (owner asked for health bars + a real story mode; chose "new final map" + "3D cutscenes"):**
- Zombie health bars over every zombie (green to red, damage trail, special / elite names).
- D-128 STORY v2: 11 in-engine cutscenes (prologue "The First Bell" 1911, openings + endings of all 3 chapters) with
  characters, your party's avatars as the squad, subtitles, letterbox, title cards, hold SPACE / B / SKIP to vote skip.
- New missions in every chapter: switches against the clock, hold a zone, carry an object, hunt a named elite.
  Blood paid per mission, +15 % XP per extra friend, new titles and banners for chapters 2 and 3.
- NEW MAP **Ashfall Depot** (6 zones) with **Chapter 3 "The Last Heartbeat"** and 6 lore pieces. Also playable as
  normal zombies. Marker check OK, route check 0 hard failures. 623 tests pass.

**Next (needs Studio):** rebuild + open `builds/all-maps.rbxlx` (Rojo Connect), PLAY > STORY > Chapter 1: watch the
prologue (does the camera frame the actors? are the subtitles readable?), then Chapter 3 on Ashfall. Tell me what
looks off and I'll tune positions / timings. Owner items unchanged (sounds, publish, ids, 2-player test, store page).

**Notes:** cutscenes have no voice or music yet (sounds are an owner item); the only sound is a placeholder ping.
Not seen in Studio yet.

---

## 2026-12-07 (night, last) — main PC

**Done (owner: "do what you can do"; all pre-approved, each its own commit, 615 tests pass):**
- LOCKER BLADES fix: the katana is raised with its flat side to the camera, blade skins glow from every angle.
- PvP: zombie HUD hidden (minimap, round banner, Blood); kill feed shows killer [GUN ✛] victim.
- D-123 ping to mark: J / middle mouse / D-pad right / touch "Ping"; hold = HELP.
- D-124 rescue / extraction ending: Rescue Radio at spawn from round 15 (2500 Blood), 2 min, board at the landing zone.
- D-125 lore: 15 notes / tapes / radios (Hollowmere 6, Zone-7 6, Test Arena 3), saved, kept in the phone's MESSAGES.
- D-126 STORY Chapter 2 "The Beating Core" on Zone-7 (menu card is open now).
- D-127 map special zombies: Grave Robber (Hollowmere, steals Blood) and Hot One (Zone-7, radiation).

**Next (needs you or Studio on a zombie map):**
1. Click Connect in Rojo, open `builds/all-maps.rbxlx` (rebuild it first), play Hollowmere + Zone-7. Try: ping, the
   radio at round 15 (owner panel F8 can skip rounds), a lore piece, a Grave Robber / Hot One, STORY Chapter 2.
2. Then I can do the Studio passes: phone + controller, performance with 24 zombies, balance.
3. Owner items: sounds (ID verification), publish, badge / pass ids, 2-player test, store page.

**Notes:** nothing seen in Studio for D-123..D-127 (Studio had only the lobby open). Git prints a harmless
"bad tree object" from background maintenance after each commit; history is complete.

---

## 2026-12-07 (night, later) — main PC

**Done (D-122, APPROVED by owner pre-approval):**
- Real attachment models: 11 Sketchfab models (CC BY 4.0) uploaded and approved; every sight, muzzle device, grip,
  laser and the bayonet now uses a real mesh (`AttachmentModels.luau`), with the old part shapes as a fallback.
- 6 new attachments with their own behaviour (58 total): Cold Eye thermal scope, Ironwork + Flip Glass switch sight
  (key N), Gravestand bipod, Gutting Blade bayonet, Blind Light dazzler, Cinder Rounds burn. Subsonic dropped.
- Credits screen, asset register 6h, asset hand-off rows; 606 tests pass.

**Next:**
1. Open GUNSMITH and a zombie run and LOOK at the attachments: if a sight faces backwards, flip its `fwd` in
   `AttachmentModels.LOOKS` (Studio's 3D view stopped drawing for me, so I could only check positions by numbers).
2. Try thermal (aim with Cold Eye), N to switch sight, crouch-fire with the bipod, knife with the bayonet, burn and glare.
3. Phone profile pass of GUNSMITH; re-check the socket dots.
4. Still open: "holy dictionary" meaning, pass ids, second place ids, say "push".

**Notes:** Rojo was disconnected after the place reopened (click Connect in Studio).

---

## 2026-12-07 (late night) — main PC

**Done (D-120 cosmetics v2 + D-121 gunsmith, both APPROVED by owner pre-approval):**
- Infernal Codex (12 demon pages + final "Morning Star" set, INFERNAL rarity, earned by stats), aura extras (wings,
  horns, crown, halo, chains, cracks, eyes, flies), kill FX for every player (server KillFxService, 10 styles),
  blade skins on the katana (first and third person), R15 two-handed preview rigs.
- LOCKER v2: animated effect tiles, CODEX tab, CALM / STREAK / PRESSURE hold, WALK + WASD, FULL / CLOSE / FEET,
  zoom, a kill FX dummy. Checked in Studio.
- Attachments v2: 52 attachments, 9 slots, 5 per gun (scopes: Flip Glass, Hunter Sight, Long Glass, Gallows Glass,
  Grave Glass; reflex: Pinpoint, Ghost Ring, Ember Dot, Holo Cross), each with its own 3D part.
- GUNSMITH > ATTACHMENTS rebuilt like the research layout: slot cards around the gun with threads, MODS n/5, 8 stat
  bars, focus view with try-on, ▲/▼ deltas, pros / cons. Checked in Studio (EQUIP works).

**Next:**
- Owner playtest: LOCKER and GUNSMITH by hand; say if the gun is too small in the overview or the cards crowd it.
- Phone profile check of GUNSMITH (Device Emulator).
- Phase-2 attachments (thermal, canted, bipod, bayonet, dazzler, incendiary, subsonic) need design.
- Still open: pass ids, second place ids, say "push".

**Notes:** "holy dictionary" was read as the public-domain *Dictionnaire Infernal* (demon names only) — owner to
confirm. 600+ Lune tests pass (605).

## 2026-12-07 (night) — main PC

**Done (D-119 APPROVED: lineup, MAIN GUN show-off + Versus start, LOCKER try-on of everything):**
- MAIN GUN: saved in the cosmetics DataStore (`mg`), remote `SetMainGun` (server checks it is a real base gun),
  attribute `MainGun` (default Bastion AR). GUNSMITH has **SET AS MAIN** (shows "★ MAIN GUN"). Free-for-all starts you
  with it if it is a regular gun (`DeathmatchConfig.MAIN_GUN_OK`; wonder guns / launchers / blade → random gun as
  before). Zombies keep the pistol.
- `AvatarRig` (client): your real avatar, idle, holding your main gun (camo + attachments), aura, banner plaque
  (name, emblem, title, rank, READY).
- HOME lineup: 4 pads (8 for Versus parties) in the menu scene; you + party (lobby) or the server's players;
  empty pads say "+ INVITE". Menu camera sways less so the lineup stays framed.
- LOCKER 3D preview: you on a lit stage left of the panel; click any item (locked too) to try it on; STREAK ▶ plays
  the aura flare + pressure burst; drag to turn. Menu shades hide while it shows.
- Fix: menu camera overrides now move the camera Focus too (stage lights were computed at the far menu scene: the
  LOCKER and gunsmith stages were nearly black).
- All checked in Studio (lobby place, solo). 597 unit tests pass.

**Next:**
1. Owner: look at HOME, LOCKER and SET AS MAIN; say if the lineup spacing / LOCKER light feels right.
2. Multi-client lineup test (2+ players, party READY states) in Studio.
3. Attachments v2 step 1 (~50 attachments, 8 slots, 5 per gun).
4. Cosmetics leftovers: BladeFx + blade slash preview, kill FX + preview, plaque click → profile card.
5. Owner: passes, second place ids, and "push" when ready (main is many commits ahead of GitHub).

**Notes:** imported gun models still log "Failed to upload TexturePack (Asset 6/12/13)" when built (also in matches);
stripping their SurfaceAppearance would silence it but may change their look — owner's call.

---

## 2026-12-07 (evening) — main PC

**Done:**
- Lobby: P screens free the mouse (owner report).
- Camos: GOAT "stuck" fixed (owner's equipped camo now shows as worn; `CamoConfig.logic.worn(stats, owner)`).
  Slow camo load: the real cause was the Sketchfab element pieces' broken SurfaceAppearance maps (rbxassetid://6/12/13)
  re-failing on every copy; they are stripped once at load (Studio check: 0 left, 0 new warnings in 15 s). Fire piece
  kept at full 192 parts (owner preferred the look). Image preload now 3 fast batches.
- **Cosmetics D-118 APPROVED** (MYTHIC 400–1000 R$): research `research/roblox/cosmetics-monetization.md` (passes,
  live ownership, IP; S96–S99); `CosmeticsConfig` (30 items) + tests; `CosmeticsService` (own DataStore, equip, sigils
  from rounds / rank-ups / victories, live pass checks); `AuraFx` (3 stages from Streak / StreakAt); LOCKER menu button
  + `LockerPanel`. Studio check (lobby place): owner owns 30, equip aura → aura built, streak 6 → 11 burst ran, no errors.
- **Attachments v2 APPROVED** (owner: "layout ok"): `architecture/attachments-v2.md`, not built yet.
- 595 unit tests pass.

**Next:**
1. Attachments v2 step 1: ~50 attachments, 8 slots, 5 per gun (+ tests, old 18 ids kept).
2. Cosmetics: BladeFx (katana skins), kill FX, titles/emblems on name tags, more banners; boss/daily sigils.
3. Owner: create the 4 passes (or allow Claude via Open Cloud) and the second place for the lobby; give the ids.
4. Owner: look at the LOCKER + an aura in the lobby; say if the aura is too strong / weak.

---

## 2026-12-07 (afternoon) — main PC

**Done:**
- This PC was 3 commits behind GitHub; pulled. `git fsck` shows 2 missing trees only in unreachable old objects
  (every commit is readable); the background repack warning is harmless.
- **Lobby D-117 APPROVED with the owner's menu flow** ("use the two" = 3D hub + menu screens): PLAY → CREATE SERVER /
  JOIN A SERVER / QUICK PLAY, YOUR SERVER screen with FILL WITH RANDOMS. The memory-store queue became an open-servers list.
- Built: `LobbyConfig`, `PartyLogic`, `MatchTicket` (+ `tests/unit/Lobby.spec.luau`, 584 tests pass); match side
  (`MapSelect` reads the lobby ticket, `ReturnService` + BACK TO LOBBY button); lobby place (`maps/lobby/`, hub greybox,
  `builds/lobby.rbxlx`); `server/lobby/` PartyService, LaunchService, OpenServersService; `client/Lobby/` LobbyScreens,
  LobbyHud (SERVER (P) button, party outlines, Map Table sign, Gate pad = READY).
- NOT tested in Studio yet (Studio was in Play on the published place 130274274006062; not touched).

**Next:**
1. Owner: add a second place to the experience (universe 10782013290) for the Lobby (or the Match), tell Claude which
   place id is which; Claude fills `LobbyConfig.LOBBY_PLACE_ID` / `MATCH_PLACE_ID`.
2. Studio test of `builds/lobby.rbxlx` with 2-3 local players: create, invite-less join via FILL list, ready, kick, START message.
3. Cosmetics request (owner 2026-12-07): more profile cosmetics to grind, kill auras (black-purple / black-red energy,
   "pressure" effect), themed swords with their own trail / kill burst / sound, Robux cosmetic skins. Original designs
   only (no Zoro / Bleach / Goku names or copies). Research → design → owner approval first.

## 2026-12-07 (morning) — main PC

**Done:**
- Git fetch was failing (SSL certificate error); fixed with `git config --global http.sslBackend schannel`. Local `main`
  matches GitHub (camos `8e0dbdb`, Soul Seals `194563a`, latest `5741ca8`).
- Rojo: a Rojo 7.7.1 server was already running on port 34872 serving `default.project.json` (code only); left it running.
  Roblox Studio MCP did not connect this session, so Claude could not restart the playtest.
- Re-ran `build_all_maps.py` (no changes) and built **`builds/tests-done.rbxlx`** (all 4 maps, ~4.8 MB). Note: `.rbxlx` is
  git-ignored, so it lives only on this PC.
- **Lobby system: research + design written, NOT built.** Owner chose the full lobby (separate Lobby place) with a 3D lobby
  room. Docs: `research/roblox/lobby-and-matchmaking.md`, `architecture/lobby.md`; decision **D-117 PROPOSED**; sources
  S88–S95; questions UQ-047 (teleport limits), UQ-048 (Roblox native party).
  Plan: invite friends → they land in your lobby server and join your party → leader picks mode / map / difficulty at the
  Map Table → all READY → START sends the party to a private (reserved) match server; Quick Match = memory-store queue
  across lobby servers (start when full or after 40 s); BACK TO LOBBY at game end. The game becomes two places (Lobby +
  Match = today's all-maps game), which changes D-065.

**Next:**
1. Owner: **approve `architecture/lobby.md`** (or ask for changes) and answer: party size 4 zombies / 8 PvP? Quick Match
   wait 40 s? BACK TO LOBBY + play again at game end?
2. Owner: **publish the experience**, add a second place (Match), give Claude both place ids (teleports need one published
   experience, also for Studio Test / Team Test).
3. After approval, build in order: PartyLogic + MatchTicket + tests → match side (MatchJoin, ReturnService) → lobby hub
   greybox → party + invites (Studio-testable) → START teleport → Quick Match → QA of every new remote.
4. Otherwise the "next 20 steps" below still stand; recommended first: a full playtest of `builds/tests-done.rbxlx`.

---

## 2026-12-07 (early morning) — main PC

**Done:**
- Committed the elemental camos left uncommitted on this PC (Event Horizon, Fire Heart, Deep Tide, Radiance, Thunderhead).
- The UI overhaul (#1, #2) was already built and committed as D-116.
- **#3 Glide Stock:** aiming now slows you down (rifle 60%, SMG 70%, pistol 80%, LMG 50% of walk speed, field
  `ADS_MOVE_MULT`). Glide Stock (stock slot, 120 kills, not pistols) multiplies that by 1.4. Measured in Studio: 16 at the hip,
  9.6 aiming, 13.4 aiming with the stock.
- **#4 Punch Rounds:** magazine slot, 200 kills, not shotguns. Bullets go through one zombie; the one behind takes 75%
  (`DamageService.resolvePiercing`, zombies mode only; walls stop it). Studio check: a 4-round burst got 2 kills on 150 HP
  zombies (impossible without piercing). A clean side-by-side test was not possible (anchored zombies get recycled by the spawner).

**Next: THE NEXT 20 STEPS** (owner asked 2026-12-07; say "continue" to start at step 1)

*To build (Claude):*
1. Twin Zoom attachment: a second zoom level, toggled while aiming
2. Hunter Sight attachment: zombies inside the sight glow (client only)
3. Twin Pistols attachment: two pistols, alternating fire, no aiming, double spare ammo (biggest job)
4. Ping to mark plus outlines on teammates
5. Boss playtest and tuning
6. Phone and controller pass
7. Performance pass
8. Tutorial hints
9. Hide the zombie HUD in PvP
10. Kill feed icon box

*To check in a real match (owner, or Claude in Studio):*
11. Glide Stock and Punch Rounds feel (is 60% aiming walk speed too slow?)
12. Soul Seals: rooms 2-5, the warden's pulse, co-op
13. GOAT camo, elemental camos, camo tracers, kill bursts
14. Wonder weapon models
15. Blood rite final boss in a full run
16. Grave Charge mines, held-F window repair, perk numbers, aim assist feel

*Waiting on the owner:*
17. 2-player PvP hit test
18. Publish the place (saving and leaderboard), then badge ids
19. Real phone and controller test
20. Full playtest of `builds/all-maps.rbxlx`, and listen to the new sounds

**Notes:** git prints "bad tree object" during background cleanup. All branches and stashes check out fine
(`git fsck`: only unused leftover objects are broken). Safe to ignore.

---

## 2026-12-06 (late night) — second PC

**Done:** sounds (#21 on the 25 list, first pass). Every sound slot now has a sound from Roblox's free licensed library
(ProSoundEffects): all guns by class, reloads, bolt, raise, dry click, shells, hit / headshot / kill ticks, impacts by
surface, explosions, boss roar / slam, menu, footsteps, breathing, adrenaline, phone. Each pick was measured in Studio (one
clean shot, punchy, short); silent starts are skipped (`SoundConfig.START`). Tested: gun sounds load and play, no load errors.
The owner's Epidemic Sound key was NOT used (licence); owner should revoke it.

**Next:**
1. Owner: listen in a match and name any sound that feels wrong.
2. DONE (same night): wired zombie groans (client, random near zombie) and attack snarls (server), player hurt, buy,
   in-game UI clicks, round bell, game-over gong, victory sting, box open / jingle / leave, forge run (`GameSounds`,
   ArmoryService, NPCService). Seen in a Studio match. Footsteps / landing stay Roblox's default sounds (no doubles).
   Not wired: ZOMBIE_HIT (bullet hits already use the flesh impact).
3. #1 UI overhaul mockups: DRAFTED (menu, gunsmith, PC HUD, phone HUD, with background glows) on the design canvas
   https://claude.ai/artifact/HSCwgoXNQobKZN76EeYyvv . Waiting for owner approval or changes, then #2 build.
4. Then the rest of the 25 list below.

## 2026-12-06 (night) — second PC

**Done:**
- **Soul Seals mission (D-114, Hollowmere).** From round 8, five glowing floor seals wake in five zones. Walk near one and it shows on the phone. Hold E to break it:
  - everyone is pulled into that seal's soul room (dark blue / dark red / crimson / purple / black);
  - 3 waves, then a big warden with a ground pulse;
  - it drops the seal's item: Drowned Lantern, Wrath Heart, Cradle Child (zombie baby), Hex Doll or Void Skull (Sketchfab, CC BY, Approved);
  - take it with E and the team goes home.
- **Soul Altar.** With all five items, the Soul Altar rises at the start. Hold E: every player gets a floating Soul Companion that shoots zombies, and the profile saves SoulSeals = 1 (GOAT camo with rank 60).
- **Owner panel (F8):** new SOUL SEAL TRIAL and SOUL ALTAR (ALL 5) buttons.
- **Fixed:** owner KILL ALL did nothing before. It works now.
- Tested in Studio: seal 1 from start to finish, the altar, the summon and the companion shooting.

**Next: THE 25 LIST** (owner 2026-12-06; say "continue" to start at #1, or pick a number)

*To build (Claude):*
1. UI overhaul: mockups for owner approval (main menu, gunsmith, HUD)
2. UI overhaul: build it once approved
3. Glide Stock attachment
4. Punch Rounds attachment (shoot through zombies)
5. Twin Zoom attachment
6. Hunter/Heat sight attachment
7. Twin Pistols attachment
8. Ping to mark and teammate outlines
9. Boss playtest and tuning
10. Phone and controller pass
11. Performance pass
12. Tutorial hints
13. Hide the zombie HUD in PvP
14. Kill feed icon box

*To check in a real match:*
15. Soul Seals: rooms 2-5, the warden's pulse, co-op
16. GOAT camo, camo tracers, kill bursts
17. Wonder weapon models
18. Blood rite final boss in a full run
19. Grave Charge mines, held-F window repair, perk numbers, aim assist feel

*Waiting on the owner:*
20. 2-player PvP hit test
21. Sounds — DONE (all slots filled and wired 2026-12-06); owner listen-check left
22. Publish the place (saving and leaderboard)
23. Badge ids
24. Real phone and controller test
25. Full playtest of `builds/all-maps.rbxlx`

**Soul Seals check details:**
1. **Owner play check:** break a seal yourself (or use F8 > SOUL SEAL TRIAL). Check:
   - room lighting, warden size and pulse;
   - the item models for seals 2-5 (only the lantern was seen);
   - whether the waves are too easy or too hard.
2. Owner check from the last session: GOAT, tracers, kill bursts, the wonder weapon models.
3. UI overhaul mockups. Attachments that need new systems.

**Notes:** players can't stand on the room altar in a scripted test, so the item can be taken from 15 studs.

## 2026-12-06 (evening) — second PC

**Done:**
- **Gunsmith attachments:** click an attachment to see it on the gun, even while locked. Then use the button:
  - EQUIP / SWAP IN / REMOVE;
  - LOCKED x/y KILLS, or KIT FULL, when it can't be added.
  - Rows fit 4 attachments now.
- **Owner menus:** your account sees every camo, attachment and banner as unlocked.
- **Wonder weapon models** (Sketchfab, CC BY, Approved):
  - Arc Caster = "Electric Rifle";
  - Bone Lance = "Bio-Raygun" (bloody, organic);
  - Isotope Launcher = "Makeshift Metal Plasma Launcher";
  - credits added.
- **GOAT camo (D-113):** camo 59. Finish Soul Seals and reach rank 60 to unlock it on every gun; the owner always has it. Every mastery effect at once, in gold, violet and crimson.
- **Camo tracers and kill bursts (D-113):** for Silver, Gold, Ultra, Devil and GOAT:
  - coloured tracers with sparks;
  - kills freeze, glow, then burst (frost / gold sparks / violet pop / hellfire / GOAT all-in-one).

**Next:**
1. **Owner check in a match:** GOAT on your guns, the tracers and the kill bursts, and the three new wonder weapon models. Studio's 3D view was blank for part of this session, so I couldn't take pictures.
2. **Soul Seals mission** on Hollowmere: design doc first, then build. When the mission is done it must call `ProfileService.addStat(player, "SoulSeals", 1)` (that unlocks GOAT).
3. UI overhaul mockups. Attachments that need new systems.

**Notes:**
- Git cleanup still fails on 2 old broken commits kept only in the reflog (no branch uses them). Fix (you run it): `! git reflog expire --expire-unreachable=now --all && git gc --prune=now`.

---

## 2026-12-06 (later) — second PC

**Done:**
- **Owner tools (D-111):** your account (and anyone playing in Studio) has every camo, attachment and banner unlocked. In a match, **F8** opens the OWNER panel:
  - +50,000 points, open all doors, power on, kill all, heal, god mode;
  - jump to a round (5–50) and give any weapon;
  - teleport next to any mission target the phone knows.
- **Flashlight levels (D-112):** tap V = on/off. **Hold V for 1.2 s** = buy a brighter light:
  - Work Light 1,000; Flood Light 2,500; Sun Lamp 5,000;
  - each level lights farther and adds a glow around you;
  - tested: the hold bought level 1.
- **Camos load faster:** all camo images now download in the background while you are in the menu.
- **"Ladder" mission:** the Coffin Lid shield and the Saint's Bones both work in tests. The likely problem was no feedback, so the shield now shows every step on screen, and its bench prompt says how many parts are missing.
- **Attachment research** done (`research/weapons/attachments.md`). Two new attachments added: **Snap Grip** (faster aim) and **Heavy Rounds** (harder headshots).

**Next (rest of your last request, in this order):**
1. Attachment preview before unlocking, with UNLOCK/EQUIP buttons in GUNSMITH.
2. Sketchfab models for the Arc Caster, Bone Lance and Isotope Launcher.
3. GOAT legendary camo with heavy effects and tracers (needs the Soul mission done plus rank 60; the owner always has it).
4. **Soul Seals (SS)** mission on Hollowmere: 5 secret aura rooms, each with a mini-boss and an item; all 5 items summon a floating soul gunner.
5. UI overhaul mockups for your approval.
6. Attachments that need new systems: Glide Stock, Punch Rounds, Twin Zoom, Hunter Sight, Twin Pistols.

**Notes:**
- If the "ladder" mission still fails, say what the ladder looked like and where it was. There is no item called "ladder" in the code.
- Git cleanup prints "bad tree object" after commits. The history is fine (every branch reads OK); two unused leftover objects are missing. `git gc --prune=now` should clear it. Not run yet; ask first.

---

## 2026-12-06 — second PC (the one with the API keys)

**Done:**
- Fixed: guns stopped doing damage after the Grinder or last stand. Fixed: the camo preview gun was hidden behind the menu.
- Phone: you now pick which mission to track (wonder weapon, shield, story, rite).
- New Sketchfab models for the starter pistol, LMG, DMR, rotary gun, knife and grenade. 58 camo textures uploaded (all Approved).
- Profile with 14 normal and 7 animated legendary banners, shown on the scoreboards and the PvP kill card (D-109).
- Gun attachments (D-110): CAMOS is now GUNSMITH with an ATTACHMENTS tab. 14 attachments unlock from kills with each gun, up to 3 per gun.

**Next:**
1. **Owner playtest:**
   - the Grinder fix;
   - the new guns, knife and grenade in your hands;
   - the phone mission pick;
   - equipping a banner;
   - camos in a match;
   - attachments: get 25+ kills with a gun, then add a Pinpoint Sight.
2. Tune the attachment numbers and the kill costs after playing. The attachment parts are simple placeholder blocks; real models could come later.
3. The wonder weapons (Arc Caster, Bone Lance, Isotope Launcher) still use code-built models.
4. Older list: PvP map work, flashlight button, shooting through windows, hold-F repair and its animation (see memory "pending work").

**Notes:**
- A changed kit only applies the next time you get the gun (a wall buy, the box, or a new match).
- One unit test was already failing before this work and is not from it: "MovementConfig > keeps debug off...".

---

## 2026-12-06 — main PC (no API keys here)

**Done:** tracker phone (D-104), camo ladder of 58 camos (D-105), 3D camo preview (D-106), Story mode Chapter 1 "The Hollow
Bell" (D-107), 58 generated camo textures plus camo rework part 1 (D-108). All pushed to GitHub (`831d9f4`).

**Next (on the other PC, which has the keys):**
1. `git pull`, then check that `ROBLOX_API_KEY` and `SKETCHFAB_API_TOKEN` are set.
2. **D-108 part 2, camo textures:**
   - Upload the 58 images in `content/camos/png/`.
   - Fill `IDS` in `implementation/shared/CamoTextures.luau`. If a Decal id does not work as a Texture, look up the real image id with InsertService when the game starts.
3. **D-108 part 2, guns:**
   - Find better Sketchfab gun models and show them to the owner.
   - Upload them with their textures working.
   - Record every asset in `content/asset-register.md`.
4. **Check in game:** rebuild `builds/all-maps.rbxlx`. Check the camos in game and in the CAMOS gunsmith preview, plus the phone and Story mode. None of this has been checked in Studio yet.
5. **Next feature:** ask the owner which big one comes next (list in `project-management/next-10-steps.md`): Chapter 2 on Zone-7, escape ending, lore collectibles, ping wheel, friends and spectating, or map bosses.

**Notes:**
- Pushing from the main PC fails with an SSL certificate error. Fix it with `git config --global http.sslBackend schannel`.
- The Roblox Studio MCP timed out all session.
