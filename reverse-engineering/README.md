# Reverse engineering

> Status: no RE performed yet. So far every question has been answerable from scripts.

## Scope and rules
- Only files the owner legitimately owns or is authorised to inspect.
- No DRM, anti-cheat, access-control or online-protection bypass; nothing that touches online services.
- Never commit extracted assets, binaries, or script copies. Write findings in our own words (`templates/finding.md`).
- RE is the **last resort**: first check Mod Tools data (APE/GDT, `share/raw`), then community docs.

## Folders
- `file-formats/` — notes on formats (weapon/AI assets, fastfiles, compiled script bytecode) — empty.
- `binaries/` — notes about executables (never the executables) — empty.
- `findings/` — one file per finding — empty.

## Candidate questions for RE (only if Mod Tools can't answer)
| UQ | Question | Better first step |
|---|---|---|
| UQ-015 | Default `player_lastStandBleedoutTime` | Observation (stopwatch) or Mod Tools config files |
| UQ-009 | Weapon damage / headshot multipliers | Mod Tools APE weapon assets |
| UQ-011 | Zombie melee damage & cadence | Mod Tools AI archetype assets / observation |

## Tools (to evaluate, see source registry S30–S32)
Ghidra (Linux-native), IDA, ReClass.NET (Windows; offline/authorised only), Atian COD Tools, Cerberus. Record versions in every finding.
