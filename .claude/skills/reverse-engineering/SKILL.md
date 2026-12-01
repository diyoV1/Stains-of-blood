---
name: reverse-engineering
description: Legal-scope workflow for answering BO3 questions that scripts and docs cannot — asset data, engine defaults, file formats — using only files the owner legitimately owns, with reproducible, documented methods. Use only after Mod Tools data and documentation have been checked.
---

# Reverse Engineering

## Description
A controlled, last-resort process for data that lives outside GSC (weapon/AI assets, engine dvars, compiled formats), with strict legal boundaries and reproducibility.

## When to activate
- A value is read from the engine or an asset and is not set in any script (e.g. `player_lastStandBleedoutTime`, weapon headshot multipliers).
- A data format must be understood to extract a mechanic value.
- **Not** when Mod Tools (APE, GDT files, `share/raw`) or community docs already expose it.

## Step-by-step workflow
1. State the question and its UQ ID; explain why scripts/docs can't answer it.
2. Run the legal-scope check (`templates/finding.md` header). Stop if any answer is "no".
3. Try, in order: Mod Tools data → community documentation → existing community tools → static analysis of an owned local file.
4. Record environment: tool + version, file name/size/hash, OS.
5. Perform the least invasive method; capture evidence (screenshots/notes, never the files).
6. Repeat or cross-check before raising confidence above HYPOTHESIS.
7. Write the finding; hand result to `bo3-researcher` to update docs and the UQ.

## Relevant references
- Ghidra (open source, Linux-native): https://github.com/NationalSecurityAgency/ghidra
- IDA (commercial/free tiers); ReClass.NET (Windows; offline, authorised use only).
- Community T7 tools to evaluate (registry S30–S31): Atian COD Tools https://github.com/ate47/atian-cod-tools; Cerberus (Scobalula). Check licence and legality before use.
- BO3 Mod Tools: Radiant, APE, linker, `share/raw` (Windows). Linux/Proton support UNKNOWN (UQ-018).
- Scope rules: `reverse-engineering/README.md`.

## Technical guidelines
- Allowed: static inspection of owned local files; Mod Tools' own editors; documented community tools within their licences.
- Forbidden: DRM/anti-cheat/access-control bypass, online services, memory manipulation of online play, committing binaries/extracted assets/script copies.
- Reproducibility over cleverness: a finding the owner can't repeat stays HYPOTHESIS.
- Keep findings descriptive (structure, field meaning, values) in our own words.

## Expected deliverables
- `reverse-engineering/findings/<topic>.md` from `templates/finding.md`.
- Caller summary: question · result · confidence · reproduction steps · UQ updated.
