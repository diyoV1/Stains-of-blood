# The Pit — PvP deathmatch map (D-090)

Original greybox. A sunken stone courtyard at night, 96 × 96 studs, walls 18 high, lit by 8 torch braziers.

```
 N wall ───────────────────────────────
 | S5    B       P5       B          S2|
 |   P1                          P2    |
 |        L      crates      L         |
 B           ╭─ well ─╮                B
 P7  crates  │  (gaps) │  crates     P8
 B           ╰────────╯                B
 |        L      crates      L         |
 |   P3                          P4    |
 | S3    B       P6       B          S4|
 ───────────────────────────────────────
 S = spawn (8: corners + one per side), P = torch pillar, B = buttress, L = L-shaped chest-high wall
```

- Centre: a broken well (6 low wall blocks, 2 gaps), which everyone crosses.
- Middle ring: 4 L-walls (4.5 high) and 4 crate stacks with a barrel. They break the diagonals.
- Edge: pillars and buttresses so no full-length sight line runs along a wall.
- Rebuild: `python -I maps/the-pit/tools/build_greybox.py`, then `python -I maps/tools/build_all_maps.py`.
