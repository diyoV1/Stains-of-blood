---
name: game-feel
description: Research and apply what makes a wave-survival shooter feel intense, satisfying and replayable — tension/release pacing, risk vs reward, movement mastery, juice and feedback, escalating stakes, adrenaline moments — as tunable Roblox features with an ethics rule. Use when designing, tuning or playtesting how the game feels.
---

# Game Feel

## Description
How we find, document and build the "one more round" feeling: rounds that build tension, explode into chaos and give a breather; kills that feel punchy; movement that rewards skill; stakes that climb. Every idea is researched, cited, turned into a tunable feature, and checked in playtests. Fun comes from skill, tension and reward — never from manipulation.

## When to activate
- Designing or tuning any feature whose purpose is feel: hit feedback, round pacing, audio/visual punch, power spikes, drops, clutch moments.
- A playtest reports "boring", "frustrating", "confusing" or "flat".
- Before adding any reward, unlock or progression system (apply the ethics rule).

## Step-by-step workflow
1. **Question** — name the feeling you want and where it is missing (e.g. "kills feel weak", "round 5–10 drags").
2. **Research** — search game-design talks, postmortems and articles (GDC talks on game feel / "juice", designer postmortems, books on game feel, round-based zombie community analysis of why rounds feel tense). For each source: add a row to `research/sources/source-registry.md` with access status; tag claims `[COMMUNITY]` (talks, articles, community analysis) or `[HYPOTHESIS]` (our reasoning) with a confidence label. Never claim a talk says something you only saw in a snippet — record "snippet only".
3. **Document** — write or update `research/game-feel/<topic>.md` (research-doc template): principle, evidence, how other games apply it (described in our own words, no copied content), our proposed feature.
4. **Design the feature** — for each principle: a concrete Roblox feature, its tunables (in Config or a feature config module), a one-line "why it feels good", and its cost (performance, complexity). Gameplay-rule changes go to `roblox-architect`; UI/VFX follow skill `ui-ux-design`; assets follow `content-pipeline`.
5. **Owner approval** before building anything that changes gameplay rules or adds rewards.
6. **Build** via `luau-developer`, with every number tunable and every effect paired with a sound (sound slots may stay placeholders until assets are approved).
7. **Playtest and tune** with the checklist below; record findings and changed values in `project-management/progress.md`.

## Relevant references
- Mechanics baseline: skill `zombies-mechanics`, `research/zombies/round-management.md` (round count, break timer), `research/economy/points-economy.md`, `research/ai/zombie-ai.md` (speed tiers, last-zombie sprint).
- Movement feel: `architecture/movement.md` (D-014). HUD and effects: `implementation/client/Hud/`, skill `ui-ux-design`.
- Sources: `research/sources/source-registry.md`. Findings: `research/game-feel/`.

## Technical guidelines
**Core principles → features (starting points to research and tune):**

| Principle | Example Roblox feature (tunable) | Why it feels good |
|---|---|---|
| Tension and release | Round arc: quiet build-up (sparse spawns, distant groans) → chaos (spawn delay floor, sprinters) → breather (break timer, music drop, round number burn) | Contrast makes the chaos feel bigger and the breather earned |
| Risk vs reward | Headshot and close-range kill bonuses; points for kiting a train; riskier positions near spawns give faster points | Players choose danger for reward — agency, not luck |
| Momentum and mastery | Slide-jump chains, mantle shortcuts, stamina management (D-014); clean routes around the map | Skill expression; players feel themselves improve |
| Feedback / juice | Hit markers, kill confirm sound, small camera kick, brief hit-stop on headshot kills, +points popups, ragdoll impulse, blood vignette | Every action gets an instant, readable response |
| Escalating stakes | Burning round counter, tougher zombies, rarer drops later, power spikes (upgraded weapon, perks) | The number going up *means* something |
| Adrenaline moments | Last-zombie sprint, revive under pressure, clutch escapes through a closing gap, low-health heartbeat | Memorable stories — the reason to play "one more round" |

**Rules for implementation**
- Every feel value is a named tunable; no magic numbers. Keep a "feel preset" table so a playtest can switch presets quickly.
- Hit-stop and screen shake: very short (tens of ms), capped, client-only, respect a reduced-motion / effects-quality setting.
- Feedback must be readable without colour alone and without sound alone (accessibility).
- Server stays authoritative: juice is presentation; rewards (points, drops) are decided on the server.
- Performance: effects scale with graphics quality; cap particles and simultaneous sounds.

**Playtest checklist**
- *Boredom:* long stretches with no threat or decision? → shorten build-up, add spawn pressure, add a goal (door, upgrade).
- *Frustration:* deaths that feel unfair (unseen hits, spawns behind the player, stuck on geometry)? → spawn rules, telegraphing, map fixes.
- *Confusion:* players don't know what to do next or why they died? → HUD clarity, audio cues, signposting.
- *Flat feedback:* kills without punch? → add/strengthen hit marker, sound, impulse, popup.
- Record round reached, time per round, deaths and their causes, and one sentence of player feeling per test.

**Ethics rule (non-negotiable)**
Roblox has many young players. Fun comes from skill, tension and fair reward only:
- No manipulative engagement tricks (fake scarcity, fear-of-missing-out timers, guilt prompts, streak punishment, dark patterns).
- No pay-to-win: purchases never give gameplay power.
- No gambling-style mechanics: no paid random rewards, loot boxes or spin wheels. In-game random weapon boxes paid with earned Blood are a core genre mechanic and stay purely in-game currency, never real money.

## Expected deliverables
- `research/game-feel/<topic>.md` docs with cited sources and confidence labels; source-registry rows.
- Feature proposals: principle → feature → tunables → "why it feels good" → cost, sent to the owner for approval.
- Playtest notes and tuning changes logged in `project-management/progress.md`.
