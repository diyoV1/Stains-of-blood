# Weapon roster v1 (run item 4) — AUTO-DECIDED (owner to review)

Seven original guns, one per class. All names, makers and logos are ours (no real brands, no Treyarch names).
Every stat is a **[ROBLOX] HYPOTHESIS** balance placeholder — BO3 gun stats are still UNKNOWN (UQ-009). Source of truth:
`implementation/shared/WeaponConfig.luau`; sounds: `implementation/shared/SoundConfig.luau` (empty ids until imported).

## Balance target

Zombie health per round from `research/zombies/zombie-health.md` ([DECOMP] STRONGLY SUPPORTED): R1 150 · R5 550 ·
R10 1045 · R15 1679. Goal: the starter pistol and SMG fall off around R6–8, rifles / LMG / DMR carry to ~R12–15, the
heavy wildcard a bit further; past that the Blood Forge upgrade (not built) takes over, like the BO3 loop of upgrading.
Points: a damaging hit is +10, so fast guns and the shotgun (+10 per damaging pellet) earn more per zombie — same as any
per-hit economy; watch it in playtests.

## Table (generated from WeaponConfig, close range, body shots)

| Gun | Maker | Class | Wall price | Dmg x pellets | RPM | Mag/Reserve | Reload | Head x | Body shots R1 / R5 / R10 / R15 | TTK R10 (s) |
|---|---|---|---|---|---|---|---|---|---|---|
| Cinder P9 | Ashgrove Arms | pistol | 500 (starter) | 35 x 1 | 420 | 10/60 | 1.5 s | 2.0 | 5 / 16 / 30 / 48 | 4.14 |
| Harrow SMG | Ashgrove Arms | smg | 1000 | 24 x 1 | 780 | 32/192 | 1.8 s | 2.0 | 7 / 23 / 44 / 70 | 3.31 |
| Bastion AR | Kestrel Defence Works | rifle | 1400 | 38 x 1 | 560 | 30/180 | 2.1 s | 2.0 | 4 / 15 / 28 / 45 | 2.89 |
| Gravel 12 | Ironmoor Ordnance | shotgun | 1250 | 24 x 8 | 75 | 6/48 | 2.8 s | 1.5 | 1 / 3 / 6 / 9 | 4.00 |
| Bulwark LMG | Kestrel Defence Works | lmg | 2500 | 42 x 1 | 650 | 100/400 | 5.2 s | 1.8 | 4 / 14 / 25 / 40 | 2.22 |
| Warden DMR | Ironmoor Ordnance | marksman | 1500 | 95 x 1 | 260 | 10/70 | 2.4 s | 2.5 | 2 / 6 / 11 / 18 | 2.31 |
| Thresher RX | Red Vane Heavy Industries | heavy | box only | 34 x 1 | 1100 | 150/450 | 6.0 s | 1.5 | 5 / 17 / 31 / 50 | 2.09 (+0.45 spin-up) |

Feel per class: SMG light sideways shake; AR steady vertical climb; shotgun 4° kick + pump sound, steep falloff
(full damage to 8 studs, 25 % at 30); LMG slow handling (0.38 s ADS, 5.2 s reload) and settling recoil; DMR big single
kicks, 2.5× headshots; rotary 0.45 s spin-up (client), huge mag, 6 s reload.

## How it is built

- Shotgun pellets: `WeaponMath.pelletDirs(dir, def, shotId)` — fixed two-ring pattern rotated per shot id; the client
  draws and the server resolves the same directions; one combined HitConfirm (`bestHitKind`).
- Spin-up: client-only gate (the server's token bucket still caps fire rate).
- Models: in-house part models with class silhouettes (pump + tube, box mag + bipod, 6-barrel cluster + drum).
- Maker logos: original SVGs in `content/weapons/logos/`; upload as Decals and paste ids into `WeaponConfig.MAKERS[*].LOGO`.
- Wall prices: maps set real costs with Config cost keys; `WALL_PRICE` is the suggestion. Test arena WB-4..6 added for
  the new guns (Thresher on a debug slot until the Reliquary box exists).

## Open

UQ-009 (real BO3 stats), the Reliquary box and Blood Forge services, per-gun animation assets, playtest tuning.
