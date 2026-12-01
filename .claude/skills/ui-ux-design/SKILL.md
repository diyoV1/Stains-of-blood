---
name: ui-ux-design
description: Design and build Stains of Blood UI — main menu, HUD and transitions — as client-only presentation with a dark fire-and-blood horror art direction, text wireframes approved by the owner first, scale-based layouts and PC/phone testing. Use for any screen, HUD element, menu or UI effect.
---

# UI/UX Design

## Description
How we plan, build and test every screen and HUD element: what the player sees, how it reads under pressure, and the original fire-and-blood look. UI only presents state the server already decided; it never decides game state.

## When to activate
- Adding or changing a screen (main menu, settings, game over), a HUD element (round, points, health, prompts) or a transition.
- Reviewing readability, accessibility or performance of existing UI.
- Any UI visual effect (particles, tweens, screen shake, overlays) or UI sound.

## Step-by-step workflow
1. **List** the screens and HUD elements involved, and for each: what information it shows, its source (which replicated attribute/event), and when it is visible.
2. **Text wireframe** — an ASCII layout per screen at PC (16:9) and phone (portrait-safe landscape) sizes, with element names, anchors, states (idle/hover/pressed/disabled) and the effect + sound for each interaction.
3. **Owner approval** of the wireframe before any code. Record the approval in `project-management/progress.md` (and `decisions.md` if it sets a lasting rule).
4. **Assets** — list every texture, flipbook, font and sound needed in the content registry (skill `content-pipeline`); third-party assets need licence check and owner approval. Use placeholders until approved.
5. **Build** under `implementation/client/` (UI controllers) and `implementation/shared/` (pure layout/format helpers with Lune tests, e.g. points formatting). One `HudController` for in-game HUD; separate controllers for menu screens.
6. **Test** in Studio's Device Emulator: at least one PC resolution and one phone and one tablet profile; mouse, touch and gamepad. Check safe areas, text size, overlap and frame rate with effects on/off.
7. **Hand off** to `qa-engineer` with the wireframe, the attribute/event list it reads and the device test results.

## Relevant references
- Client/server split and replicated state: `architecture/game-systems.md` (client controllers), `architecture/networking.md` (attributes `GameState`, `Points`, `LifeState`).
- Naming: `architecture/roblox-mapping.md` — currency is **Blood** (D-004); other display names are placeholders until Phase 5.
- Assets and licences: skill `content-pipeline`; IP rule: `CLAUDE.md` rules 5–6.
- Roblox Creator docs (check current pages before relying on a detail): ScreenGui, UI layouts and constraints, UIScale, UIStroke/UICorner/UIGradient, TweenService, ParticleEmitter (flipbooks), Fire, PointLight, Atmosphere, Device Emulator, `UserGameSettings.SavedQualityLevel`.

## Technical guidelines
- **Architecture:** UI is client-only presentation. It reads replicated attributes (round number, round state, points, life state) and listens to server one-shot events (hit confirm, announcements). It sends only intents through existing remotes (e.g. Play) and never computes or writes game results. One `HudController` owns the in-game HUD.
- **Structure:** `ScreenGui` per screen; `Frame`s with `UIListLayout`/`UIGridLayout` for groups; `UIAspectRatioConstraint` for fixed-shape items; `UIScale` for global size settings.
- **Sizing:** use **Scale over Offset** for size and position; Offset only for thin details (stroke widths, small paddings). Anchor points set deliberately (e.g. 0.5, 0.5 for centred items).
- **Insets:** set `IgnoreGuiInset` consciously — `true` for full-screen menus/overlays, and keep interactive elements inside the safe area (top bar, phone notches).
- **`ResetOnSpawn = false`** for HUD and menus so they do not rebuild on respawn; reset state explicitly.
- **Layering:** explicit `ZIndex` / `ZIndexBehavior = Sibling`; overlays (vignette, grain) above HUD, menus above overlays.
- **Styling:** `UIStroke`, `UICorner`, `UIGradient` instead of image-baked text where possible.
- **Animation:** `TweenService` for UI motion; tween properties, not per-frame loops, where possible. Cancel running tweens before starting new ones on the same object.
- **UX:** minimal HUD; critical info (round, points, health/down state) at screen edges; large high-contrast text readable in fights; never rely on colour alone (pair red with shape/size/icon, colour-blind-safe palette); touch targets ≥ ~44 px equivalent; full controller navigation (`GuiService.SelectedObject`, selection images).
- **Performance:** cap particle `Rate`s and lifetime; disable or destroy menu effects when gameplay starts; scale effect density with the player's graphics quality; avoid many simultaneous tweens on large hierarchies.

## Art direction
**Mood:** dark, gritty zombie horror with fire and blood — inspired by the *mood* of round-based zombie survival games, but **fully original**. No chalk-mark round tallies, no Treyarch perk icons, logos, fonts or menu layouts.

**Main menu**
- A real **3D backdrop scene** in Workspace (not a `ViewportFrame` — particles do not render in ViewportFrames): fog/`Atmosphere`, burning barrels with `Fire` and `ParticleEmitter`, flickering `PointLight`s, rising embers, and a slow camera drift on a scripted camera.
- **Title** "STAINS OF BLOOD" with an animated hot-metal `UIGradient`, glow (stroke/blurred duplicate), and ember sparks.
- **Buttons ignite on hover**: glow, ember burst, whoosh sound; distinct pressed state.

**HUD**
- Round number **burns in/out** with a short screen shake and a drum hit.
- Floating **"+points" popups**; headshots bigger and red (plus a distinct shape/sound for colour-blind players).
- **Blood vignette** on damage and a heartbeat sound at low health.
- When **downed**: grey-red desaturation and a burning revive ring.
- **Fire-sweep transition** between rounds.

**Hand-crafted feel**
- Hand-tuned particle settings (not defaults); licensed fire/smoke flipbook textures; film grain/scratch overlay; rough, uneven edges.
- **Every effect is paired with a sound.**

**Performance**
- Cap particle rates; disable menu effects during gameplay; respect the player's graphics quality setting.

## Expected deliverables
- Text wireframes per screen (in the task reply or `architecture/ui/<screen>.md`), approved by the owner before building.
- Client controllers under `implementation/client/`, pure helpers + Lune tests under `implementation/shared/` / `tests/unit/`.
- Asset rows (placeholders → approved) in the content registry.
- Device Emulator test notes (PC, phone, tablet; mouse/touch/gamepad) and a QA hand-off.
