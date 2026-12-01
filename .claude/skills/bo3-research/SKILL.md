---
name: bo3-research
description: Research a Black Ops III Zombies mechanic with tagged sources and confidence labels, without rediscovering documented facts or inventing missing ones. Use before documenting or designing any BO3-derived mechanic, when a claim lacks a source, or when sources disagree.
---

# BO3 Research

## Description
The standard procedure for establishing what is known about a BO3 mechanic, from which kind of source, at what confidence. Output feeds `research/` docs, the source registry and the unresolved-questions log.

## When to activate
- Starting any new mechanic (before design or code).
- A doc claim has no source, or only a weak `[COMMUNITY]` one.
- Two sources disagree, or a test result contradicts a documented value.

## Step-by-step workflow
1. **Check existing knowledge:** `research/`, `research/sources/source-registry.md`, `project-management/unresolved-questions.md`, the `zombies-mechanics` skill.
2. **Search in priority order:**
   1. Stock scripts — owner's Mod Tools `share/raw/scripts` `[MODTOOLS]`, else decompiled dump in `ext/` `[DECOMP]`.
   2. Mod Tools / Modme documentation.
   3. Community analysis with derivations (calculators, write-ups) `[COMMUNITY]`.
   4. Repeatable in-game observation `[STOCK]` (owner performs, method written down first).
3. **Access honestly:** mark each source `ACCESSED (date)`, `PARTIAL`, `INACCESSIBLE: reason`, or `NOT YET CHECKED` in the registry.
4. **Cross-check:** look for an independent source for every key number.
5. **Grade** with the CLAUDE.md labels (see guidelines).
6. **Write the doc** from `templates/research-doc.md` — all 9 sections.
7. **Log** every contradiction and UNKNOWN as a UQ entry.
8. If a formula is involved, request a reference-model function from `gsc-analyst`.

## Relevant references
- Decompiled stock scripts: https://github.com/ate47/bo3-source (registry S01). Clone shallow + blob-filtered into `ext/`: `git clone --depth 1 --filter=blob:none --no-checkout <url> ext/bo3-source` then `git checkout HEAD -- <paths>`.
- Modme wiki https://wiki.modme.co (source: https://github.com/dtzxporter/modmewiki); forum archive https://github.com/dtzxporter/ModmeForum.
- Community GSC: https://github.com/Resxt/T7-Scripts, https://github.com/func-vehicle/zm_bgb_machine.
- Cross-check data: https://www.zombacus.com, https://jackhanke.github.io/posts/zombies.
- Full list with access status: `research/sources/source-registry.md`.

## Technical guidelines
- Confidence policy: `[DECOMP]` + independent agreement = STRONGLY SUPPORTED. VERIFIED only after a Mod Tools `share/raw` match or repeatable observation. Never upgrade silently; note the reason in the doc.
- Confirm the source is about **BO3 (T7)**; WaW/BO1/BO2/BO4 values differ (caps, resets, insta-kill rounds).
- Record *defaults* and name the override hooks maps can use.
- Treat `/# … #/` blocks as developer-only (not retail).
- Known unreliable sources are flagged in the registry (S24, S25) — do not cite them as evidence.
- Never paste script bodies or long quotes; paraphrase and cite path + function.

## Expected deliverables
- Research doc (9 sections) in the correct `research/<area>/` folder.
- Registry rows added/updated.
- UQ entries for contradictions/unknowns.
- Caller summary: subject · findings with `[ORIGIN] CONFIDENCE S##` · contradictions · top unknowns · next hand-off.
