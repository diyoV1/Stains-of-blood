"""Hollowmere (internal id `hollowmere`) greybox generator.

Writes Rojo `.model.json` files under maps/hollowmere/map/ from the paper plan (maps/hollowmere/plan.md, PROPOSED).
Original map: a fog-bound hill chapel, its cloister, scriptorium and bell tower, built over an ossuary where a fictional
order (the Choir of the Hollow Bell) woke something under the floor. No layout, name or landmark from any Treyarch map.

Built: 7 zones (zone_lychyard start, zone_nave, zone_cloister, zone_scriptorium, zone_belfry = power, zone_ossuary,
zone_sanctum = Blood Forge), doors D1-D8 (D8 needs `power_on`), 14 barricades, 30 zombie spawns, 4 player spawns,
interact slots (7 wall guns, 4 perks, 4 Reliquary, power, Forge), 1 fire hazard, 2 "gum" slots (see GUM below),
horror lighting, detail props, occult sigils built from parts, sound-emitter placeholders.

Everything is in-house Roblox primitives (D-016). Coordinates: X east, Z south, Y up, floor Y = 0.
Rotation matrices are rows (Rojo `orientation`); LookVector = -(third column); local +X = first column.

Run:  python -I maps/hollowmere/tools/build_greybox.py   (from the repo root; overwrites maps/hollowmere/map/)
"""

import json
import math
import os
import re
import shutil
from collections import defaultdict

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "map"))
REPO = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
if os.path.isdir(ROOT):
    shutil.rmtree(ROOT)  # generated output only: everything under map/ is rebuilt from this script

ZONES = ["Shared", "Yard", "Nave", "Cloister", "Scriptorium", "Belfry", "Ossuary", "Sanctum"]
ZONE_OF = {"zone_lychyard": "Yard", "zone_nave": "Nave", "zone_cloister": "Cloister", "zone_scriptorium": "Scriptorium",
           "zone_belfry": "Belfry", "zone_ossuary": "Ossuary", "zone_sanctum": "Sanctum"}

# --- cost keys (plan section 6.6) ---------------------------------------------------------------------------------
# Config.luau is code (implementation/, not ours to edit). Until the map's own keys exist there, the map borrows the
# Zone-7 keys with the same progression; the moment `DOOR_COST_HLM_D1` etc. are added, a re-run switches to them.
with open(os.path.join(REPO, "implementation", "shared", "Config.luau"), encoding="utf-8") as _f:
    CONFIG_TEXT = _f.read()
with open(os.path.join(REPO, "implementation", "shared", "MarkerSchema.luau"), encoding="utf-8") as _f:
    SCHEMA_TEXT = _f.read()


def config_has(key):
    return re.search(r"^\s*" + re.escape(key) + r"\s*=\s*[-\d.]", CONFIG_TEXT, re.M) is not None


def cost_key(own, fallback):
    return own if config_has(own) else fallback


DOOR_KEY = {f"D{i}": cost_key(f"DOOR_COST_HLM_D{i}", f"DOOR_COST_CHB_D{i}") for i in range(1, 9)}
BOX_KEY = cost_key("BOX_COST_HLM", "BOX_COST_CHB")
FORGE_KEY = cost_key("UPGRADE_COST_HLM", "UPGRADE_COST_CHB")
WALL_KEY = "WALLBUY_COST_RARITY"  # D-039: wall guns are priced by rarity tier (WeaponConfig.RARITY)
# "gum" = perk-gum vending machine, implemented in parallel by another session. MarkerSchema (D-027) only knows
# wallbuy/perk/box/power/upgrade, so a tagged gum slot would fail validation. Until the schema lists `gum = true` and
# Config has a gum cost key, GUM-1/GUM-2 are written as UNTAGGED stub parts in Markers/PendingSlots (same attributes an
# InteractSlot would carry). Re-run this script after the schema change and they become real InteractSlot markers.
GUM_KEY_CANDIDATES = ["GUM_COST_HLM", "GUM_COST", "GUM_MACHINE_COST"]
GUM_KEY = next((k for k in GUM_KEY_CANDIDATES if config_has(k)), "GUM_COST_HLM")
GUM_TAGGED = re.search(r"\bgum\s*=\s*true", SCHEMA_TEXT) is not None and config_has(GUM_KEY)

# --- rotations (rows) --------------------------------------------------------------------------------------------
IDENT = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]  # look -Z (north)
FLIP = [[-1, 0, 0], [0, 1, 0], [0, 0, -1]]  # look +Z (south)
LOOK_E = [[0, 0, -1], [0, 1, 0], [1, 0, 0]]  # look +X (east)
LOOK_W = [[0, 0, 1], [0, 1, 0], [-1, 0, 0]]  # look -X (west)
UPRIGHT = [[0, -1, 0], [1, 0, 0], [0, 0, 1]]  # cylinder axis (local X) turned to world Y
ALONG_Z = [[0, 0, -1], [0, 1, 0], [1, 0, 0]]  # cylinder axis (local X) turned to world Z


def yaw(deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return [[round(c, 6), 0, round(s, 6)], [0, 1, 0], [round(-s, 6), 0, round(c, 6)]]


def roll(deg):
    """Rotation about world Z (local +X tilts up toward +Y for positive deg)."""
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return [[round(c, 6), round(-s, 6), 0], [round(s, 6), round(c, 6), 0], [0, 0, 1]]


def pitch(deg):
    """Rotation about world X."""
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return [[1, 0, 0], [0, round(c, 6), round(-s, 6)], [0, round(s, 6), round(c, 6)]]


def matmul(a, b):
    return [[round(sum(a[i][k] * b[k][j] for k in range(3)), 6) for j in range(3)] for i in range(3)]


# --- colours / materials (plan section 8: colour script) --------------------------------------------------------
def rgb(r, g, b):
    return [round(r / 255, 4), round(g / 255, 4), round(b / 255, 4)]


STONE = rgb(98, 96, 92)
STONE_DARK = rgb(64, 62, 60)
STONE_PALE = rgb(132, 128, 120)
FLAGSTONE = rgb(72, 70, 68)
MOSS = rgb(52, 62, 46)
EARTH = rgb(46, 40, 34)
WOOD = rgb(92, 66, 46)
WOOD_DARK = rgb(56, 40, 30)
IRON = rgb(48, 48, 50)
RUST = rgb(104, 64, 44)
BONE = rgb(196, 184, 156)
BLOOD = rgb(92, 6, 8)  # dried blood (matte)
BLOOD_WET = rgb(130, 10, 12)  # fresh blood (slight reflectance)
SIGIL_RED = rgb(255, 28, 36)  # occult glow: the colour of danger and of the Choir
EMBER = rgb(255, 110, 40)  # candle / brazier / engine
CANDLE = rgb(255, 176, 96)
MOON = rgb(120, 140, 175)
WARM = rgb(255, 235, 200)  # interactable warm white (buyables only)
GLASS_RED = rgb(120, 20, 24)
GLASS_AMBER = rgb(140, 90, 30)
CLUTTER = dict(CastShadow=False)
# Floor clutter <= 1.5 tall has no collision (Zone-7 section 13c rule): a straight-steering zombie never jumps.
LOW = dict(CastShadow=False, CanCollide=False)
DECOR = dict(CastShadow=False, CanCollide=False, CanQuery=False, CanTouch=False)


def part(name, pos, size, color=STONE, material="Slate", rot=None, **props):
    p = {
        "Anchored": True,
        "Size": [round(v, 3) for v in size],
        "CFrame": {"CFrame": {"position": [round(v, 3) for v in pos], "orientation": rot or IDENT}},
        "Color": color,
        "Material": material,
    }
    p.update(props)
    return {"name": name, "className": "Part", "properties": p}


def box(name, x0, x1, y0, y1, z0, z1, **kw):
    return part(name, [(x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2], [x1 - x0, y1 - y0, z1 - z0], **kw)


def cyl(name, pos, length, dia, axis="X", **kw):
    rot = {"X": IDENT, "Y": UPRIGHT, "Z": ALONG_Z}[axis]
    return part(name, pos, [length, dia, dia], rot=rot, Shape="Cylinder", **kw)


def ball(name, pos, dia, **kw):
    return part(name, pos, [dia, dia, dia], Shape="Ball", **kw)


def folder(children, name=None):
    f = {"className": "Folder", "children": children}
    if name:
        f["name"] = name
    return f


def write(rel, data):
    path = os.path.join(ROOT, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", newline="\n", encoding="utf-8") as f:
        json.dump(data, f, indent=2)
        f.write("\n")


def wall_x(name, x, z0, z1, h, t, openings=(), y0=0, **kw):
    """Wall along Z at constant X (thickness t in X). openings: (za, zb, top) gaps from the floor."""
    out, cur, k = [], z0, 0
    for za, zb, top in sorted(openings):
        if za > cur:
            out.append(box(f"{name}_{k}", x - t / 2, x + t / 2, y0, h, cur, za, **kw)); k += 1
        if top < h:
            out.append(box(f"{name}_H{k}", x - t / 2, x + t / 2, top, h, za, zb, **kw)); k += 1
        cur = zb
    if cur < z1:
        out.append(box(f"{name}_{k}", x - t / 2, x + t / 2, y0, h, cur, z1, **kw))
    return out


def wall_z(name, z, x0, x1, h, t, openings=(), y0=0, **kw):
    """Wall along X at constant Z (thickness t in Z). openings: (xa, xb, top)."""
    out, cur, k = [], x0, 0
    for xa, xb, top in sorted(openings):
        if xa > cur:
            out.append(box(f"{name}_{k}", cur, xa, y0, h, z - t / 2, z + t / 2, **kw)); k += 1
        if top < h:
            out.append(box(f"{name}_H{k}", xa, xb, top, h, z - t / 2, z + t / 2, **kw)); k += 1
        cur = xb
    if cur < x1:
        out.append(box(f"{name}_{k}", cur, x1, y0, h, z - t / 2, z + t / 2, **kw))
    return out


# --- part-built occult sigil ("the Hollow Bell": ring, upward triangle, small inner ring = the bell mouth, three tines
# out of the ring at the triangle corners). Our own design, not any game's symbol. Flat on the floor or on a Z wall. --
def seg_floor(name, a, b, y, w, color, material="Neon", **kw):
    dx, dz = b[0] - a[0], b[1] - a[1]
    length = math.hypot(dx, dz)
    return part(name, [(a[0] + b[0]) / 2, y, (a[1] + b[1]) / 2], [length + w * 0.6, 0.06, w], color=color,
                material=material, rot=yaw(math.degrees(math.atan2(-dz, dx))), **DECOR, **kw)


def seg_wall(name, a, b, z, w, color, material="Neon", **kw):
    """Segment in the X-Y plane of a wall at constant Z (a, b are (x, y))."""
    dx, dy = b[0] - a[0], b[1] - a[1]
    length = math.hypot(dx, dy)
    return part(name, [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2, z], [length + w * 0.6, w, 0.12], color=color,
                material=material, rot=roll(math.degrees(math.atan2(dy, dx))), **DECOR, **kw)


def sigil_points(r, n=18, tri_on=True, inner_on=True):
    ring = [(r * math.cos(2 * math.pi * k / n), r * math.sin(2 * math.pi * k / n)) for k in range(n)]
    tri = [(r * math.cos(math.radians(a)), r * math.sin(math.radians(a))) for a in (-90, 30, 150)]
    inner = [(0.28 * r * math.cos(2 * math.pi * k / 8), 0.28 * r * math.sin(2 * math.pi * k / 8)) for k in range(8)]
    tines = [((r * math.cos(math.radians(a)), r * math.sin(math.radians(a))),
              (1.3 * r * math.cos(math.radians(a)), 1.3 * r * math.sin(math.radians(a)))) for a in (-90, 30, 150)]
    lines = [(ring[k], ring[(k + 1) % n]) for k in range(n)]
    if tri_on:
        lines += [(tri[k], tri[(k + 1) % 3]) for k in range(3)]
    if inner_on:
        lines += [(inner[k], inner[(k + 1) % 8]) for k in range(8)]
    lines += tines
    return lines


def sigil_floor(prefix, cx, cz, r, color=SIGIL_RED, w=0.5, material="Neon", y=0.04, n=18, tri_on=True, inner_on=True):
    # floor: the triangle points north (-Z) toward the altar / forge
    return [seg_floor(f"{prefix}_{i}", (cx + a[0], cz + a[1]), (cx + b[0], cz + b[1]), y, w, color, material)
            for i, (a, b) in enumerate(sigil_points(r, n, tri_on, inner_on))]


def sigil_wall(prefix, cx, cy, z, r, color=SIGIL_RED, w=0.5, material="Neon", n=18):
    # wall: (x, -y) so the triangle points up
    return [seg_wall(f"{prefix}_{i}", (cx + a[0], cy - a[1]), (cx + b[0], cy - b[1]), z, w, color, material)
            for i, (a, b) in enumerate(sigil_points(r, n))]


GEO = defaultdict(list)
LIT = defaultdict(list)
PROP = defaultdict(list)
SFX = defaultdict(list)

# ================================================================================================================
# 1. GEOMETRY (greybox)
# ================================================================================================================
GEO["Shared"].append(box("Ground", 20, 480, -1.05, -0.05, -40, 420, color=EARTH, material="Ground"))

POCKET = dict(color=rgb(58, 56, 54), material="Slate")


def pocket(name, x0, x1, z0, z1, open_side, h=12):
    """Walls + roof around a zombie-only spawn pocket; open_side (N/S/E/W) touches the barricade wall."""
    out = []
    if open_side != "W":
        out.append(box(f"{name}_W", x0 - 1, x0, 0, h, z0, z1, **POCKET))
    if open_side != "E":
        out.append(box(f"{name}_E", x1, x1 + 1, 0, h, z0, z1, **POCKET))
    if open_side != "N":
        out.append(box(f"{name}_N", x0 - 1, x1 + 1, 0, h, z0 - 1, z0, **POCKET))
    if open_side != "S":
        out.append(box(f"{name}_S", x0 - 1, x1 + 1, 0, h, z1, z1 + 1, **POCKET))
    out.append(box(f"{name}_Roof", x0 - 1, x1 + 1, h, h + 1, z0 - 1, z1 + 1, **POCKET))
    return out


# ---------------------------------------------------------------------------------------------------------------
# 1a. LYCH YARD (start) — walled graveyard, X 100-200, Z 300-380, open sky, walls 14 tall (plan 5.1)
# ---------------------------------------------------------------------------------------------------------------
g = GEO["Yard"]
YARD_WALL = dict(color=STONE, material="Cobblestone")
g.append(box("Floor_Yard", 100, 200, -0.2, 0, 300, 380, color=rgb(54, 52, 44), material="Ground"))
g += wall_z("Yard_N", 300, 100, 118, 14, 2, **YARD_WALL)  # X 118-202 is the nave front (built with the nave)
g += wall_x("Yard_E", 200, 300, 380, 14, 2, openings=[(312, 322, 12), (355, 365, 8)], **YARD_WALL)  # D1, BAR-Y2
g += wall_x("Yard_W", 100, 300, 380, 14, 2, openings=[(330, 340, 8)], **YARD_WALL)  # BAR-Y1
g += wall_z("Yard_S", 380, 100, 200, 14, 2, **YARD_WALL)  # sealed lychgate (dressing in props)
# mausoleum = loop obstacle (26 x 16, 14 tall); north lane 17, west lane 21, south / east lanes wide
MAUS = (122, 148, 318, 334)
g.append(box("Mausoleum", MAUS[0], MAUS[1], 0, 14, MAUS[2], MAUS[3], color=STONE_PALE, material="Marble"))
g.append(box("Mausoleum_Cornice", MAUS[0] - 1, MAUS[1] + 1, 14, 15, MAUS[2] - 1, MAUS[3] + 1, color=STONE, material="Marble"))
g.append(part("Mausoleum_Roof_W", [128.5, 17.2, 326], [14.5, 1, 18], color=STONE_DARK, material="Slate", rot=roll(22)))
g.append(part("Mausoleum_Roof_E", [141.5, 17.2, 326], [14.5, 1, 18], color=STONE_DARK, material="Slate", rot=roll(-22)))

# ---------------------------------------------------------------------------------------------------------------
# 1b. CHAPEL NAVE — X 120-200, Z 160-300, ceiling 36 (plan 5.2)
# ---------------------------------------------------------------------------------------------------------------
g = GEO["Nave"]
NAVE = dict(color=STONE, material="Slate")
g.append(box("Floor_Nave", 120, 200, -0.2, 0, 160, 300, color=FLAGSTONE, material="Slate"))
g += wall_z("Nave_S", 300, 118, 202, 36, 4, openings=[(155, 165, 12)], **NAVE)  # D2 (front doors)
g += wall_x("Nave_W", 120, 162, 298, 36, 4, openings=[(190, 200, 8), (270, 280, 8)], **NAVE)  # BAR-N2, BAR-N1
g += wall_x("Nave_E", 200, 162, 298, 36, 4, openings=[(245, 255, 12)], **NAVE)  # D3 (also the ossuary's west wall Z 162-200)
g += wall_z("Nave_N", 160, 118, 202, 36, 4, openings=[(180, 190, 12)], **NAVE)  # D5
g.append(box("Nave_Ceiling", 118, 202, 36, 37, 158, 302, color=STONE_DARK, material="Slate"))
# pitched roof (exterior silhouette in the fog)
g.append(part("Nave_Roof_W", [139, 46.5, 230], [46.5, 1, 146], color=rgb(44, 44, 48), material="Slate", rot=roll(25.5)))
g.append(part("Nave_Roof_E", [181, 46.5, 230], [46.5, 1, 146], color=rgb(44, 44, 48), material="Slate", rot=roll(-25.5)))
g.append(box("Nave_Gable_S", 130, 190, 37, 52, 299, 301, **NAVE))
# choir screen = loop obstacle (30 x 60, 8 tall); lanes 19 each side between it and the wall pillars
CHOIR = (145, 175, 200, 260)
g.append(box("Choir_Screen", CHOIR[0], CHOIR[1], 0, 8, CHOIR[2], CHOIR[3], color=WOOD_DARK, material="Wood"))
# wall pillars 4 x 4, floor to ceiling, flush with the walls (no gap a zombie could enter, none within 6 of an opening)
NAVE_PILLARS = [("W", z) for z in (172, 215, 240, 288)] + [("E", z) for z in (172, 215, 288)]
for side, z in NAVE_PILLARS:
    x0 = 122 if side == "W" else 194
    g.append(box(f"Pillar_{side}{z}", x0, x0 + 4, 0, 36, z - 2, z + 2, color=STONE_PALE, material="Slate"))
# high altar (7 tall: above mantle range) + reredos up the north wall
g.append(box("HighAltar", 145, 165, 0, 7, 162, 168, color=STONE_PALE, material="Marble"))
g.append(box("Reredos", 143, 167, 7, 30, 162, 163.5, color=WOOD_DARK, material="Wood"))
g += pocket("Pocket_N1", 100, 118, 261, 289, "E")
g += pocket("Pocket_N2", 100, 118, 181, 209, "E")

# ---------------------------------------------------------------------------------------------------------------
# 1c. CLOISTER — X 200-320, Z 200-340, open garden + covered arcade (plan 5.3)
# ---------------------------------------------------------------------------------------------------------------
g = GEO["Cloister"]
CLO = dict(color=STONE, material="Cobblestone")
g.append(box("Floor_Cloister", 202, 320, -0.2, 0, 200, 340, color=FLAGSTONE, material="Cobblestone"))
g += wall_z("Cloister_S", 340, 200, 322, 14, 2, openings=[(245, 255, 8), (295, 305, 8)], **CLO)  # BAR-C1, BAR-C2
g += wall_x("Cloister_E", 320, 200, 340, 20, 4, openings=[(260, 270, 12)], **CLO)  # D4 (scriptorium west wall)
g += wall_z("Cloister_N", 200, 202, 318, 14, 4, **CLO)  # ossuary south wall
# garden enclosure = loop obstacle (48 x 68, 7 tall); lanes 34 all round
GARDEN = (236, 284, 236, 304)
g.append(box("Garden_Wall", GARDEN[0], GARDEN[1], 0, 7, GARDEN[2], GARDEN[3], color=STONE_DARK, material="Cobblestone"))
g.append(box("Garden_Soil", GARDEN[0] + 1, GARDEN[1] - 1, 7, 7.4, GARDEN[2] + 1, GARDEN[3] - 1, color=MOSS, material="LeafyGrass"))
# arcade: columns on a ring 12 in from the walls, no column within 9 of a door / window centre line
ARC_X0, ARC_X1, ARC_Z0, ARC_Z1 = 214, 306, 214, 326
cols = []
for z in range(ARC_Z0, ARC_Z1 + 1, 14):
    if abs(z - 250) > 9:
        cols.append((ARC_X0, z))
    if abs(z - 265) > 9:
        cols.append((ARC_X1, z))
for x in range(ARC_X0 + 14, ARC_X1, 16):
    cols.append((x, ARC_Z0))
    if abs(x - 250) > 9 and abs(x - 300) > 9:
        cols.append((x, ARC_Z1))
for i, (x, z) in enumerate(cols):
    g.append(box(f"Arcade_Col_{i}", x - 1, x + 1, 0, 12, z - 1, z + 1, color=STONE_PALE, material="Slate"))
ARC_ROOF = dict(color=rgb(50, 48, 50), material="Slate")
g.append(box("Arcade_Roof_W", 202, 215, 12, 12.6, 202, 339, **ARC_ROOF))
g.append(box("Arcade_Roof_E", 305, 318, 12, 12.6, 202, 339, **ARC_ROOF))
g.append(box("Arcade_Roof_N", 215, 305, 12, 12.6, 202, 215, **ARC_ROOF))
g.append(box("Arcade_Roof_S", 215, 305, 12, 12.6, 325, 339, **ARC_ROOF))

# ---------------------------------------------------------------------------------------------------------------
# 1d. SCRIPTORIUM — X 320-420, Z 200-320, ceiling 20 (plan 5.4)
# ---------------------------------------------------------------------------------------------------------------
g = GEO["Scriptorium"]
SCR = dict(color=rgb(86, 80, 74), material="Slate")
g.append(box("Floor_Scriptorium", 322, 420, -0.2, 0, 200, 320, color=rgb(70, 54, 42), material="WoodPlanks"))
g += wall_z("Scriptorium_N", 200, 318, 422, 20, 4, openings=[(360, 370, 12)], **SCR)  # D6
g += wall_x("Scriptorium_E", 420, 202, 318, 20, 4, openings=[(225, 235, 8), (285, 295, 8)], **SCR)  # BAR-S1, BAR-S2
g += wall_z("Scriptorium_S", 320, 318, 422, 20, 4, **SCR)
g.append(box("Scriptorium_Ceiling", 318, 422, 20, 21, 198, 322, color=WOOD_DARK, material="Wood"))
# two shelf stacks = figure-eight loop (50 x 16, 9 tall); lanes 23-30
SHELVES = [("A", 345, 395, 232, 248), ("B", 345, 395, 272, 288)]
for nm, x0, x1, z0, z1 in SHELVES:
    g.append(box(f"Shelf_{nm}", x0, x1, 0, 9, z0, z1, color=WOOD_DARK, material="Wood"))
g += pocket("Pocket_S1", 422, 440, 216, 244, "W")
g += pocket("Pocket_S2", 422, 440, 276, 304, "W")

# ---------------------------------------------------------------------------------------------------------------
# 1e. BELL TOWER (power) — X 120-200, Z 100-160, open to Y 60 (plan 5.5)
# ---------------------------------------------------------------------------------------------------------------
g = GEO["Belfry"]
BEL = dict(color=STONE, material="Slate")
g.append(box("Floor_Belfry", 120, 200, -0.2, 0, 100, 160, color=FLAGSTONE, material="Slate"))
g += wall_x("Belfry_W", 120, 98, 162, 60, 4, openings=[(125, 135, 8)], **BEL)  # BAR-B1
g += wall_z("Belfry_N", 100, 122, 198, 60, 4, openings=[(135, 145, 8)], **BEL)  # BAR-B2
g += wall_x("Belfry_E", 200, 98, 162, 60, 4, openings=[(125, 135, 12)], **BEL)  # D7
g.append(box("Belfry_S_Upper", 118, 202, 36, 60, 158, 162, **BEL))  # above the nave's north wall
g.append(box("Belfry_Roof", 116, 204, 60, 61, 96, 164, color=STONE_DARK, material="Slate"))
# spire: three shrinking tiers + a needle (backdrop landmark above the fog)
for i, (w, y0, y1) in enumerate([(80, 61, 66), (56, 66, 72), (34, 72, 80)]):
    g.append(box(f"Spire_Tier_{i}", 160 - w / 2, 160 + w / 2, y0, y1, 130 - w / 2 * 0.75, 130 + w / 2 * 0.75,
                 color=rgb(40, 40, 44), material="Slate"))
g.append(box("Spire_Needle", 158, 162, 80, 110, 128, 132, color=rgb(36, 36, 40), material="Slate"))
# bell engine = loop obstacle (24 x 18, 8 tall); lanes 26 / 18 / 20
ENGINE = (148, 172, 120, 138)
g.append(box("BellEngine", ENGINE[0], ENGINE[1], 0, 8, ENGINE[2], ENGINE[3], color=IRON, material="CorrodedMetal"))
g += pocket("Pocket_B1", 100, 118, 116, 144, "E")
g += pocket("Pocket_B2", 126, 154, 80, 98, "S")

# ---------------------------------------------------------------------------------------------------------------
# 1f. OSSUARY — X 200-400, Z 100-200, ceiling 12; three bone piers make a grid of 18-20 wide tunnels (plan 5.6)
# ---------------------------------------------------------------------------------------------------------------
g = GEO["Ossuary"]
OSS = dict(color=rgb(78, 72, 64), material="Slate")
g.append(box("Floor_Ossuary", 202, 400, -0.2, 0, 100, 200, color=rgb(58, 52, 46), material="Slate"))
g += wall_z("Ossuary_N", 100, 202, 402, 12, 4, openings=[(293, 307, 12)], **OSS)  # D8 (14 wide)
g += wall_x("Ossuary_E", 400, 102, 198, 12, 4, openings=[(120, 130, 8), (170, 180, 8)], **OSS)  # BAR-K1, BAR-K2
g.append(box("Ossuary_Ceiling", 198, 402, 12, 13, 98, 202, color=rgb(52, 48, 44), material="Slate"))
PIERS = [("A", 220, 260), ("B", 278, 322), ("C", 340, 380)]
PIER_Z0, PIER_Z1 = 122, 180
for nm, x0, x1 in PIERS:
    g.append(box(f"Pier_{nm}", x0, x1, 0, 12, PIER_Z0, PIER_Z1, color=rgb(86, 78, 68), material="Slate"))
g += pocket("Pocket_K1", 402, 420, 111, 139, "W")
g += pocket("Pocket_K2", 402, 420, 161, 189, "W")

# ---------------------------------------------------------------------------------------------------------------
# 1g. HOLLOW SANCTUM (Blood Forge) — X 220-380, Z 0-100, ceiling 40; the bell pit X 280-320, Z 30-70 (plan 5.7)
# ---------------------------------------------------------------------------------------------------------------
g = GEO["Sanctum"]
SAN = dict(color=rgb(70, 62, 60), material="Basalt")
PX0, PX1, PZ0, PZ1 = 280, 320, 30, 70
g.append(box("Floor_Sanctum_W", 222, PX0, -0.2, 0, 2, 98, color=rgb(48, 42, 42), material="Basalt"))
g.append(box("Floor_Sanctum_E", PX1, 378, -0.2, 0, 2, 98, color=rgb(48, 42, 42), material="Basalt"))
g.append(box("Floor_Sanctum_N", PX0, PX1, -0.2, 0, 2, PZ0, color=rgb(48, 42, 42), material="Basalt"))
g.append(box("Floor_Sanctum_S", PX0, PX1, -0.2, 0, PZ1, 98, color=rgb(48, 42, 42), material="Basalt"))
g += wall_x("Sanctum_W", 220, -2, 102, 40, 4, openings=[(40, 50, 8)], **SAN)  # BAR-R1
g += wall_x("Sanctum_E", 380, -2, 102, 40, 4, openings=[(35, 45, 8)], **SAN)  # BAR-R2
g += wall_z("Sanctum_N", 0, 222, 378, 40, 4, **SAN)
g.append(box("Sanctum_S_Upper", 218, 382, 12, 40, 98, 102, **SAN))  # above the ossuary's north wall
g.append(box("Sanctum_Roof", 216, 384, 40, 41, -4, 104, color=rgb(38, 34, 34), material="Basalt"))
# the bell pit (14 deep) with a blood-red glowing floor
PIT_WALL = dict(color=rgb(40, 34, 34), material="Basalt")
g.append(box("Pit_Wall_N", PX0, PX1, -14, -0.2, PZ0 - 1, PZ0, **PIT_WALL))
g.append(box("Pit_Wall_S", PX0, PX1, -14, -0.2, PZ1, PZ1 + 1, **PIT_WALL))
g.append(box("Pit_Wall_W", PX0 - 1, PX0, -14, -0.2, PZ0, PZ1, **PIT_WALL))
g.append(box("Pit_Wall_E", PX1, PX1 + 1, -14, -0.2, PZ0, PZ1, **PIT_WALL))
g.append(box("Pit_Bottom", PX0, PX1, -15, -14, PZ0, PZ1, color=rgb(150, 10, 14), material="Neon"))
# iron railing 7 tall (>= 6: nobody mantles it), half see-through so the glow reads
RAIL = dict(color=IRON, material="DiamondPlate", Transparency=0.5)
g.append(box("PitRail_N", PX0 - 2.5, PX1 + 2.5, 0, 7, PZ0 - 2.5, PZ0 - 1.5, **RAIL))
g.append(box("PitRail_S", PX0 - 2.5, PX1 + 2.5, 0, 7, PZ1 + 1.5, PZ1 + 2.5, **RAIL))
g.append(box("PitRail_W", PX0 - 2.5, PX0 - 1.5, 0, 7, PZ0 - 1.5, PZ1 + 1.5, **RAIL))
g.append(box("PitRail_E", PX1 + 1.5, PX1 + 2.5, 0, 7, PZ0 - 1.5, PZ1 + 1.5, **RAIL))
# four pillars (6 x 6) well clear of the rail and walls (no 4-5 stud gaps)
SAN_PILLARS = [(240, 15), (360, 15), (240, 85), (360, 85)]
for i, (x, z) in enumerate(SAN_PILLARS):
    g.append(box(f"Sanctum_Pillar_{i}", x - 3, x + 3, 0, 40, z - 3, z + 3, color=rgb(60, 52, 50), material="Basalt"))
g += pocket("Pocket_R1", 200, 218, 31, 59, "E")
g += pocket("Pocket_R2", 382, 400, 26, 54, "W")

# yard pockets (written here so all window pockets sit together in the table below)
GEO["Yard"] += pocket("Pocket_Y1", 81, 99, 321, 349, "E", h=12)
GEO["Yard"] += pocket("Pocket_Y2", 201, 219, 346, 374, "W", h=12)
GEO["Cloister"] += pocket("Pocket_C1", 236, 264, 341, 359, "N", h=12)
GEO["Cloister"] += pocket("Pocket_C2", 286, 314, 341, 359, "N", h=12)
GEO["Ossuary"] += []  # pockets K1/K2 above

# ---------------------------------------------------------------------------------------------------------------
# 1h. WINDOW POCKET FUNNELS (Zone-7 section 13c method): angled walls from the window jambs to the back of the pocket
# so a window zombie that falls back to chase slides into the opening instead of pinning in a corner.
# ---------------------------------------------------------------------------------------------------------------
# bid: (zone, wall centre x, z, inside side, wall thickness, pocket interior (x0, x1, z0, z1), pocket height, bucket)
WINDOWS = {
    "BAR-Y1": ("zone_lychyard", 100, 335, "E", 2, (81, 99, 321, 349), 12, "Yard"),
    "BAR-Y2": ("zone_lychyard", 200, 360, "W", 2, (201, 219, 346, 374), 12, "Yard"),
    "BAR-N1": ("zone_nave", 120, 275, "E", 4, (100, 118, 261, 289), 12, "Nave"),
    "BAR-N2": ("zone_nave", 120, 195, "E", 4, (100, 118, 181, 209), 12, "Nave"),
    "BAR-C1": ("zone_cloister", 250, 340, "N", 2, (236, 264, 341, 359), 12, "Cloister"),
    "BAR-C2": ("zone_cloister", 300, 340, "N", 2, (286, 314, 341, 359), 12, "Cloister"),
    "BAR-S1": ("zone_scriptorium", 420, 230, "W", 4, (422, 440, 216, 244), 12, "Scriptorium"),
    "BAR-S2": ("zone_scriptorium", 420, 290, "W", 4, (422, 440, 276, 304), 12, "Scriptorium"),
    "BAR-B1": ("zone_belfry", 120, 130, "E", 4, (100, 118, 116, 144), 12, "Belfry"),
    "BAR-B2": ("zone_belfry", 140, 100, "S", 4, (126, 154, 80, 98), 12, "Belfry"),
    "BAR-K1": ("zone_ossuary", 400, 125, "W", 4, (402, 420, 111, 139), 12, "Ossuary"),
    "BAR-K2": ("zone_ossuary", 400, 175, "W", 4, (402, 420, 161, 189), 12, "Ossuary"),
    "BAR-R1": ("zone_sanctum", 220, 45, "E", 4, (200, 218, 31, 59), 12, "Sanctum"),
    "BAR-R2": ("zone_sanctum", 380, 40, "W", 4, (382, 400, 26, 54), 12, "Sanctum"),
}
INSIDE_VEC = {"E": (1, 0), "W": (-1, 0), "S": (0, 1), "N": (0, -1)}
SPAWN_FACING = {"E": LOOK_E, "W": LOOK_W, "S": FLIP, "N": IDENT}
FUNNEL_SLOPE = 7 / 15
WINDOW_HALF = 5  # every window opening is 10 wide


def _window_frame(bid):
    _zone, cx, cz, ins, t, box_, h, _bucket = WINDOWS[bid]
    dx, dz = INSIDE_VEC[ins]
    lx, lz = (0, 1) if dx else (1, 0)
    return cx - dx * t / 2, cz - dz * t / 2, -dx, -dz, lx, lz, box_, h


def funnel_parts(bid):
    fx, fz, ox, oz, lx, lz, (x0, x1, z0, z1), h = _window_frame(bid)
    out = []
    for k, sg in enumerate((1, -1)):
        jx, jz = fx + lx * sg * WINDOW_HALF, fz + lz * sg * WINDOW_HALF
        ux, uz = ox + lx * sg * FUNNEL_SLOPE, oz + lz * sg * FUNNEL_SLOPE
        n = math.hypot(ux, uz)
        ux, uz = ux / n, uz / n
        exits = []
        for u, j, lo, hi in ((ux, jx, x0, x1), (uz, jz, z0, z1)):
            if u > 1e-9:
                exits.append((hi - j) / u)
            elif u < -1e-9:
                exits.append((lo - j) / u)
        length = min(exits) + 1.0
        nx_, nz_ = -uz, ux
        if nx_ * lx * sg + nz_ * lz * sg < 0:
            nx_, nz_ = uz, -ux
        th = 1.0
        out.append(part(f"Funnel_{bid}_{k + 1}", [jx + ux * length / 2 + nx_ * th / 2, h / 2, jz + uz * length / 2 + nz_ * th / 2],
                        [length, h, th], rot=yaw(math.degrees(math.atan2(-uz, ux))), **POCKET))
    return out


def window_spawn(bid, k, n, depth=10, spread=3.5):
    fx, fz, ox, oz, lx, lz, _box, _h = _window_frame(bid)
    side = 0 if n == 1 else (-spread if k == 0 else spread)
    return fx + ox * depth + lx * side, fz + oz * depth + lz * side, SPAWN_FACING[WINDOWS[bid][3]]


for _bid, _w in WINDOWS.items():
    GEO[_w[7]] += funnel_parts(_bid)

# ================================================================================================================
# 2. MARKERS (architecture/map-markers.md + D-027)
# ================================================================================================================
MARK = dict(material="SmoothPlastic", CanCollide=False, CanTouch=False, CanQuery=False, CastShadow=False, Transparency=0.7)


def marker(name, pos, size, color, tag, attrs, rot=None):
    m = part(name, pos, size, color=color, rot=rot, **MARK)
    if tag:
        m["properties"]["Tags"] = [tag]
    m["attributes"] = attrs
    return m


def flags(*doors):
    return ",".join(f"hlm_{d.lower()}_open" for d in doors)


ZONE_BLUE = [0.0, 0.4, 1.0]
zones = [
    marker("zone_lychyard_V1", [150, 10, 340], [100, 20, 80], ZONE_BLUE, "Zone",
           {"ZoneId": "zone_lychyard", "IsStartZone": True, "EnableFlag": ""}),
    marker("zone_nave_V1", [160, 18, 230], [80, 36, 140], ZONE_BLUE, "Zone",
           {"ZoneId": "zone_nave", "IsStartZone": False, "EnableFlag": flags("D2", "D3", "D5")}),
    marker("zone_cloister_V1", [260, 10, 270], [120, 20, 140], ZONE_BLUE, "Zone",
           {"ZoneId": "zone_cloister", "IsStartZone": False, "EnableFlag": flags("D1", "D3", "D4")}),
    marker("zone_scriptorium_V1", [370, 10, 260], [100, 20, 120], ZONE_BLUE, "Zone",
           {"ZoneId": "zone_scriptorium", "IsStartZone": False, "EnableFlag": flags("D4", "D6")}),
    marker("zone_belfry_V1", [160, 15, 130], [80, 30, 60], ZONE_BLUE, "Zone",
           {"ZoneId": "zone_belfry", "IsStartZone": False, "EnableFlag": flags("D5", "D7")}),
    marker("zone_ossuary_V1", [300, 6, 150], [200, 12, 100], ZONE_BLUE, "Zone",
           {"ZoneId": "zone_ossuary", "IsStartZone": False, "EnableFlag": flags("D6", "D7", "D8")}),
    marker("zone_sanctum_V1", [300, 20, 50], [160, 40, 100], ZONE_BLUE, "Zone",
           {"ZoneId": "zone_sanctum", "IsStartZone": False, "EnableFlag": flags("D8")}),
]
write("Markers/Zones.model.json", folder(zones))

RED = [1.0, 0.15, 0.15]
spawn_defs = [
    # id, zone, kind, barricade, x, z, facing — window spawns on the window axis 10 behind the wall (window_spawn)
    ("ZS-Y1", "zone_lychyard", "window", "BAR-Y1", *window_spawn("BAR-Y1", 0, 1)),
    # onboarding: half the start-zone spawns use BAR-Y2, the window every player spawn looks at
    ("ZS-Y2", "zone_lychyard", "window", "BAR-Y2", *window_spawn("BAR-Y2", 0, 2)),
    ("ZS-Y3", "zone_lychyard", "window", "BAR-Y2", *window_spawn("BAR-Y2", 1, 2)),
    ("ZS-Y4", "zone_lychyard", "riser", None, 184, 370, LOOK_W),
    ("ZS-N1", "zone_nave", "window", "BAR-N1", *window_spawn("BAR-N1", 0, 2)),
    ("ZS-N2", "zone_nave", "window", "BAR-N1", *window_spawn("BAR-N1", 1, 2)),
    ("ZS-N3", "zone_nave", "window", "BAR-N2", *window_spawn("BAR-N2", 0, 1)),
    ("ZS-N4", "zone_nave", "riser", None, 135, 228, IDENT),
    ("ZS-C1", "zone_cloister", "window", "BAR-C1", *window_spawn("BAR-C1", 0, 1)),
    ("ZS-C2", "zone_cloister", "window", "BAR-C2", *window_spawn("BAR-C2", 0, 2)),
    ("ZS-C3", "zone_cloister", "window", "BAR-C2", *window_spawn("BAR-C2", 1, 2)),
    ("ZS-C4", "zone_cloister", "riser", None, 225, 225, FLIP),
    ("ZS-C5", "zone_cloister", "riser", None, 296, 230, FLIP),
    ("ZS-S1", "zone_scriptorium", "window", "BAR-S1", *window_spawn("BAR-S1", 0, 2)),
    ("ZS-S2", "zone_scriptorium", "window", "BAR-S1", *window_spawn("BAR-S1", 1, 2)),
    ("ZS-S3", "zone_scriptorium", "window", "BAR-S2", *window_spawn("BAR-S2", 0, 1)),
    ("ZS-S4", "zone_scriptorium", "riser", None, 370, 260, LOOK_W),
    ("ZS-B1", "zone_belfry", "window", "BAR-B1", *window_spawn("BAR-B1", 0, 1)),
    ("ZS-B2", "zone_belfry", "window", "BAR-B2", *window_spawn("BAR-B2", 0, 1)),
    ("ZS-B3", "zone_belfry", "riser", None, 190, 112, LOOK_W),
    ("ZS-K1", "zone_ossuary", "window", "BAR-K1", *window_spawn("BAR-K1", 0, 2)),
    ("ZS-K2", "zone_ossuary", "window", "BAR-K1", *window_spawn("BAR-K1", 1, 2)),
    ("ZS-K3", "zone_ossuary", "window", "BAR-K2", *window_spawn("BAR-K2", 0, 1)),
    ("ZS-K4", "zone_ossuary", "riser", None, 269, 190, IDENT),
    ("ZS-K5", "zone_ossuary", "riser", None, 331, 111, FLIP),
    ("ZS-R1", "zone_sanctum", "window", "BAR-R1", *window_spawn("BAR-R1", 0, 2)),
    ("ZS-R2", "zone_sanctum", "window", "BAR-R1", *window_spawn("BAR-R1", 1, 2)),
    ("ZS-R3", "zone_sanctum", "window", "BAR-R2", *window_spawn("BAR-R2", 0, 1)),
    ("ZS-R4", "zone_sanctum", "riser", None, 232, 60, LOOK_E),
    ("ZS-R5", "zone_sanctum", "riser", None, 368, 62, LOOK_W),
]
spawns = []
for sid, zone, kind, bar, x, z, rot in spawn_defs:
    attrs = {"SpawnId": sid, "ZoneId": zone, "Kind": kind}
    if bar:
        attrs["BarricadeId"] = bar
    spawns.append(marker(sid, [x, 0.5, z], [2, 1, 2], RED, "ZombieSpawn", attrs, rot))
write("Markers/ZombieSpawns.model.json", folder(spawns))

# Onboarding (Zone-7 section 13c method): every player spawn looks at the middle between D1 (left) and BAR-Y2 (right) on
# the yard's east wall; WB-Y1 sits between them under a warm light, so one screen holds door, wall gun and window.
GREEN = [0.1, 0.8, 0.2]
D1_POINT, BAR_Y2_POINT, WB_Y1_POINT = (200, 317), (200, 360), (199, 340)
PS_POS = [(114, 350), (114, 358), (114, 366), (114, 374)]


def spawn_view(x, z):
    def bearing(px, pz):  # degrees east of north
        return math.degrees(math.atan2(px - x, -(pz - z)))
    return yaw(-round((bearing(*D1_POINT) + bearing(*BAR_Y2_POINT)) / 2, 1))


def seg_hits_box(a, b, bx):
    """2D segment a->b against an axis-aligned box (x0, x1, z0, z1) (sampled)."""
    for k in range(201):
        t = k / 200
        x, z = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
        if bx[0] <= x <= bx[1] and bx[2] <= z <= bx[3]:
            return True
    return False


# sightline guard: the mausoleum and the yew must not hide any lesson from any spawn
YEW = (172, 372)
for _p in PS_POS:
    for _tgt in (D1_POINT, BAR_Y2_POINT, WB_Y1_POINT):
        assert not seg_hits_box(_p, _tgt, MAUS), f"mausoleum blocks {_p} -> {_tgt}"
        assert not seg_hits_box(_p, _tgt, (YEW[0] - 2, YEW[0] + 2, YEW[1] - 2, YEW[1] + 2)), f"yew blocks {_p} -> {_tgt}"

SPAWN_VIEW = spawn_view(114, 362)
ps = [
    marker(f"PS-{i}", [x, 0.5, z], [2, 1, 2], GREEN, "PlayerSpawn", {"SpawnId": f"PS-{i}", "ZoneId": "zone_lychyard", "Order": i},
           rot=spawn_view(x, z))
    for i, (x, z) in enumerate(PS_POS, start=1)
]
write("Markers/PlayerSpawns.model.json", folder(ps))

DOOR_OAK = rgb(70, 48, 34)
DEBRIS = rgb(84, 78, 70)
# doors are the visible blocking parts; child parts hide with them (InteractionService.collectParts)
door_defs = [
    ("D1", "debris", "zone_lychyard", "zone_cloister", "", [200, 6, 317], [3, 12, 10], DEBRIS, "Slate"),
    ("D2", "door", "zone_lychyard", "zone_nave", "", [160, 6, 300], [10, 12, 4.5], DOOR_OAK, "WoodPlanks"),
    ("D3", "door", "zone_nave", "zone_cloister", "", [200, 6, 250], [4.5, 12, 10], DOOR_OAK, "WoodPlanks"),
    ("D4", "door", "zone_cloister", "zone_scriptorium", "", [320, 6, 265], [4.5, 12, 10], DOOR_OAK, "WoodPlanks"),
    ("D5", "door", "zone_nave", "zone_belfry", "", [185, 6, 160], [10, 12, 4.5], IRON, "DiamondPlate"),
    ("D6", "debris", "zone_scriptorium", "zone_ossuary", "", [365, 6, 200], [10, 12, 4.5], rgb(110, 100, 84), "Slate"),
    ("D7", "door", "zone_belfry", "zone_ossuary", "", [200, 6, 130], [4.5, 12, 10], IRON, "DiamondPlate"),
    ("D8", "door", "zone_ossuary", "zone_sanctum", "power_on", [300, 6, 100], [14, 12, 4.5], rgb(60, 14, 16), "CorrodedMetal"),
]
doors = []
for did, kind, za, zb, req, pos, size, color, mat in door_defs:
    d = part(did, pos, size, color=color, material=mat)
    d["properties"]["Tags"] = ["Door"]
    d["attributes"] = {"DoorId": did, "Kind": kind, "ZoneA": za, "ZoneB": zb, "Flag": f"hlm_{did.lower()}_open",
                       "OneWay": False, "CostKey": DOOR_KEY[did]}
    if req:
        d["attributes"]["RequiresFlag"] = req
    doors.append(d)
NC = dict(CanCollide=False, CastShadow=False)
# D1: a toppled hearse cart and coffin pile (reads "a pile you clear")
doors[0]["children"] = [
    part("D1_Coffin_1", [197.6, 1.2, 315], [2.4, 2.4, 7], color=WOOD_DARK, material="WoodPlanks", rot=yaw(18), **NC),
    part("D1_Coffin_2", [197.8, 3.4, 319], [2.2, 2.2, 6.5], color=WOOD, material="WoodPlanks", rot=matmul(yaw(-12), roll(14)), **NC),
    cyl("D1_CartWheel", [197.4, 2.6, 321.5], 0.5, 5, color=WOOD_DARK, material="Wood", **NC),
    part("D1_Beam", [197.7, 6.5, 317], [0.8, 0.8, 11], color=WOOD_DARK, material="Wood", rot=pitch(30), **NC),
    box("D1_Stripe", 197.9, 198.2, 11.2, 11.8, 312, 322, color=BLOOD, material="SmoothPlastic", **NC),
]
# D2: two oak leaves + iron straps
doors[1]["children"] = [
    box("D2_Seam", 159.8, 160.2, 0, 12, 297.6, 302.4, color=rgb(30, 22, 16), material="Wood", **NC),
    box("D2_Strap_1", 155, 165, 3, 3.5, 297.6, 302.4, color=IRON, material="Metal", **NC),
    box("D2_Strap_2", 155, 165, 8.5, 9, 297.6, 302.4, color=IRON, material="Metal", **NC),
]
# D6: collapsed bone-and-stone fall from the scriptorium floor
doors[5]["children"] = [
    part("D6_Slab_1", [362, 3, 201.8], [6, 1, 8], color=STONE_PALE, material="Slate", rot=matmul(yaw(10), roll(35)), **NC),
    part("D6_Slab_2", [368, 2.2, 202.2], [5, 1, 6], color=STONE, material="Slate", rot=matmul(yaw(-20), roll(-28)), **NC),
    ball("D6_Skull_1", [361, 0.6, 203], 1.1, color=BONE, material="Limestone", **NC),
    ball("D6_Skull_2", [369.5, 0.6, 203.4], 1.0, color=BONE, material="Limestone", **NC),
]
# D8: black iron gate with a red sigil seam (needs the bell engine = power)
doors[7]["children"] = [
    box("D8_Seam", 299.8, 300.2, 0, 12, 97.6, 102.4, color=SIGIL_RED, material="Neon", **NC),
    box("D8_Top", 293, 307, 11.4, 12, 97.6, 102.4, color=SIGIL_RED, material="Neon", **NC),
] + [box(f"D8_Bar_{k}", x - 0.25, x + 0.25, 0, 12, 102.3, 102.7, color=IRON, material="Metal", **NC)
     for k, x in enumerate((294.5, 297, 303, 305.5))]
write("Markers/Doors.model.json", folder(doors))

YELLOW = [1.0, 0.85, 0.0]
# (slot, zone, kind, item, cost key, pos, size, facing) — wall guns use existing WeaponConfig ids (rarity-priced, D-039)
slot_defs = [
    ("WB-Y1", "zone_lychyard", "wallbuy", "wasp_mp", WALL_KEY, [198.5, 4, 340], [5, 4, 1], LOOK_W),
    ("WB-N1", "zone_nave", "wallbuy", "harrow_smg", WALL_KEY, [122.5, 4, 228], [5, 4, 1], LOOK_E),
    ("WB-C1", "zone_cloister", "wallbuy", "ridgeback_ar", WALL_KEY, [202.5, 4, 282], [5, 4, 1], LOOK_E),
    ("WB-C2", "zone_cloister", "wallbuy", "gravel_12", WALL_KEY, [240, 4, 202.5], [5, 4, 1], FLIP),
    ("WB-S1", "zone_scriptorium", "wallbuy", "hushline_pdw", WALL_KEY, [370, 4, 317.5], [5, 4, 1], IDENT),
    ("WB-B1", "zone_belfry", "wallbuy", "bastion_ar", WALL_KEY, [122.5, 4, 152], [5, 4, 1], LOOK_E),
    ("WB-K1", "zone_ossuary", "wallbuy", "quartet_sg", WALL_KEY, [300, 4, 180.5], [5, 4, 1], FLIP),
    ("PK-1", "zone_nave", "perk", "perk_revive", "PERK_COST_REVIVE", [196.5, 3.5, 268], [4, 7, 3], LOOK_W),
    ("PK-2", "zone_cloister", "perk", "perk_reload", "PERK_COST_RELOAD", [316.5, 3.5, 300], [4, 7, 3], LOOK_W),
    ("PK-3", "zone_scriptorium", "perk", "perk_firerate", "PERK_COST_FIRERATE", [400, 3.5, 203.5], [4, 7, 3], FLIP),
    ("PK-4", "zone_belfry", "perk", "perk_health", "PERK_COST_HEALTH", [135, 3.5, 156.5], [4, 7, 3], IDENT),
    # 2026-12-05 gap step 9: stamina + third-gun perks, beside the existing machines (spots checked free of geometry)
    ("PK-5", "zone_belfry", "perk", "perk_stamina", "PERK_COST_STAMINA", [141, 3.5, 156.5], [4, 7, 3], IDENT),
    ("PK-6", "zone_scriptorium", "perk", "perk_thirdgun", "PERK_COST_THIRDGUN", [394, 3.5, 203.5], [4, 7, 3], FLIP),
    # D-087 (2026-12-05): Static Coil, Black Silk, Bone Dice — beside existing machines on the same walls
    ("PK-7", "zone_belfry", "perk", "perk_shock", "PERK_COST_SHOCK", [147, 3.5, 156.5], [4, 7, 3], IDENT),
    ("PK-8", "zone_scriptorium", "perk", "perk_silk", "PERK_COST_SILK", [388, 3.5, 203.5], [4, 7, 3], FLIP),
    ("PK-9", "zone_cloister", "perk", "perk_random", "PERK_COST_RANDOM", [284, 3.5, 203.5], [4, 7, 3], FLIP),
    ("BOX-1", "zone_nave", "box", None, BOX_KEY, [132, 1.5, 165.5], [6, 3, 3], FLIP),
    ("BOX-2", "zone_cloister", "box", None, BOX_KEY, [260, 1.5, 305.5], [6, 3, 3], FLIP),
    ("BOX-3", "zone_scriptorium", "box", None, BOX_KEY, [323.5, 1.5, 300], [3, 3, 6], LOOK_E),
    ("BOX-4", "zone_ossuary", "box", None, BOX_KEY, [240, 1.5, 103.5], [6, 3, 3], FLIP),
    ("PWR-1", "zone_belfry", "power", None, "POWER_COST", [185, 4, 102.5], [3, 5, 1], FLIP),
    ("FORGE-1", "zone_sanctum", "upgrade", None, FORGE_KEY, [300, 2.5, 4], [6, 5, 4], FLIP),
    # 2026-12-05 gap steps 13/14/23: trap, shield parts + bench, knife upgrade (spots checked free of geometry)
    ("TR-1", "zone_nave", "trap", None, "TRAP_COST", [140, 4, 260], [10, 8, 10], IDENT),
    ("SP-1", "zone_lychyard", "part", "shield_part_1", "SHIELD_PART_COST", [165, 1, 330], [2, 2, 2], IDENT),
    ("SP-2", "zone_cloister", "part", "shield_part_2", "SHIELD_PART_COST", [230, 1, 300], [2, 2, 2], IDENT),
    ("SP-3", "zone_scriptorium", "part", "shield_part_3", "SHIELD_PART_COST", [370, 1, 250], [2, 2, 2], IDENT),
    ("BENCH-1", "zone_lychyard", "bench", None, "SHIELD_PART_COST", [150, 2, 330], [5, 4, 3], IDENT),
    ("MB-1", "zone_nave", "meleebuy", None, "MELEE_UPGRADE_COST", [122.5, 4, 236], [5, 4, 1], LOOK_E),
    ("MINE-1", "zone_nave", "minebuy", None, "MINE_COST", [122.5, 4, 229], [5, 4, 1], LOOK_E),  # D-091
]
GUM_DEFS = [
    ("GUM-1", "zone_cloister", "gum", None, GUM_KEY, [290, 3.5, 203.5], [4, 7, 3], FLIP),
    ("GUM-2", "zone_ossuary", "gum", None, GUM_KEY, [360, 3.5, 103.5], [4, 7, 3], FLIP),
]
if GUM_TAGGED:
    slot_defs += GUM_DEFS
slots = []
for sid, zone, kind, item, key, pos, size, rot in slot_defs:
    attrs = {"SlotId": sid, "ZoneId": zone, "Kind": kind, "CostKey": key}
    if item:
        attrs["ItemId"] = item
    slots.append(marker(sid, pos, size, YELLOW, "InteractSlot", attrs, rot))
write("Markers/InteractSlots.model.json", folder(slots))
pending = []
if not GUM_TAGGED:
    for sid, zone, kind, _item, key, pos, size, rot in GUM_DEFS:
        stub = marker(sid, pos, size, YELLOW, None, {"SlotId": sid, "ZoneId": zone, "Kind": kind, "CostKey": key}, rot)
        stub["properties"]["Transparency"] = 1  # untagged: MapMarkers does not hide it, so it starts hidden
        pending.append(stub)
    write("Markers/PendingSlots.model.json", folder(pending))

HZ_ORANGE = [1.0, 0.47, 0.12]
hazards = [
    # "fire" kind (HazardConfig): the cursed flames licking up from the bell pit; one block around the pit = a ~3.5-stud
    # strip outside the railing (the inside is the pit); lanes outside stay >= 21 wide
    marker("HZ-F1", [300, 4, 50], [52, 8, 52], HZ_ORANGE, "Hazard", {"HazardId": "HZ-F1", "Kind": "fire", "ZoneId": "zone_sanctum"}),
]
write("Markers/Hazards.model.json", folder(hazards))

INSIDE = {"E": (IDENT, (1, 0)), "W": (FLIP, (-1, 0)), "S": (LOOK_E, (0, 1)), "N": (LOOK_W, (0, -1))}


def barricade(bid, zone, cx, cz, inside):
    """Same parts and local layout as the test arena BAR-1 and Zone-7: inside = local +X."""
    rot, (dx, dz) = INSIDE[inside]
    frame_id = "hlm_" + bid.lower().replace("-", "_") + "_frame"  # map-prefixed: ids must be unique across maps (all-maps place)
    frame = part("Frame", [cx, 4, cz], [5, 8, 10], color=[1.0, 0.55, 0.0], material="SmoothPlastic", rot=rot,
                 CanCollide=False, CanTouch=False, CanQuery=False, CastShadow=False, Transparency=0.7)
    frame["id"] = frame_id
    frame["children"] = [
        {"name": "RepairPoint", "className": "Attachment", "properties": {"CFrame": {"CFrame": {"position": [7.5, -1, 0], "orientation": [[1, 0, 0], [0, 1, 0], [0, 0, 1]]}}}},
        {"name": "AttackSpot1", "className": "Attachment", "properties": {"CFrame": {"CFrame": {"position": [-5.5, -1, 0], "orientation": [[1, 0, 0], [0, 1, 0], [0, 0, 1]]}}}},
        {"name": "AttackSpot2", "className": "Attachment", "properties": {"CFrame": {"CFrame": {"position": [-5.5, -1, -4], "orientation": [[1, 0, 0], [0, 1, 0], [0, 0, 1]]}}}},
        {"name": "AttackSpot3", "className": "Attachment", "properties": {"CFrame": {"CFrame": {"position": [-5.5, -1, 4], "orientation": [[1, 0, 0], [0, 1, 0], [0, 0, 1]]}}}},
    ]
    children = [frame]
    for i, y in enumerate([0.8, 2.1, 3.4, 4.7, 6.0, 7.3], start=1):
        children.append(part(f"Board{i}", [cx - dx * 1.5 if dx else cx, y, cz - dz * 1.5 if dz else cz], [0.4, 0.8, 11],
                             color=rgb(110, 88, 66), material="WoodPlanks", rot=rot, CanCollide=False))
    blocker = part("PlayerBlocker", [cx, 4, cz], [5, 8, 10], color=[0.5, 0.5, 0.5], material="SmoothPlastic", rot=rot,
                   CanCollide=True, CanTouch=False, CanQuery=False, CastShadow=False, Transparency=1,
                   CollisionGroup="PlayerBlocker")
    blocker["children"] = [{"name": "PathfindingModifier", "className": "PathfindingModifier",
                            "properties": {"Label": "Barricade", "PassThrough": False}}]
    children.append(blocker)
    return {
        "className": "Model",
        "properties": {"Tags": ["Barricade"]},
        "attributes": {"BarricadeId": bid, "ZoneId": zone, "Rojo_Target_PrimaryPart": frame_id},
        "children": children,
    }


BARRICADES = [(bid, w[0], w[1], w[2], w[3]) for bid, w in WINDOWS.items()]
for bid, zone, cx, cz, inside in BARRICADES:
    # one folder per barricade (init.meta.json + one file per child): Rojo resolves Rojo_Target_PrimaryPart here
    model = barricade(bid, zone, cx, cz, inside)
    write(f"Markers/{bid}/init.meta.json", {"className": "Model", "properties": model["properties"],
                                             "attributes": model["attributes"]})
    for child in model["children"]:
        body = {k: v for k, v in child.items() if k != "name"}
        write(f"Markers/{bid}/{child['name']}.model.json", body)

write("SpawnLocation.model.json", {
    "className": "SpawnLocation",
    "properties": {
        "Anchored": True, "CanCollide": False, "CanTouch": False, "CanQuery": False, "Transparency": 1,
        "Neutral": True, "Duration": 0, "Size": [6, 0.2, 6],
        "CFrame": {"CFrame": {"position": [114, 0.1, 362], "orientation": SPAWN_VIEW}},
    },
})

# ================================================================================================================
# 3. LIGHTS (plan section 9.2 budgets). Static in the greybox; parts carrying a `Flicker` attribute are the wish list
# for a client presentation script (plan section 9.3): "candle" (slow warm wobble), "dying" (rare short dropouts,
# never > 0.3 s dark), "pulse" (slow red breathing, 3-5 s period).
# ================================================================================================================


def lamp(name, pos, size, color, light_class, props, glow=True, shape=None, flicker=None):
    extra = {"Shape": shape} if shape else {}
    p = part(name, pos, size, color=color, material="Neon" if glow else "Metal",
             CanCollide=False, CanQuery=False, CanTouch=False, CastShadow=False, **extra)
    p["children"] = [{"name": light_class, "className": light_class, "properties": props}]
    if flicker:
        p["attributes"] = {"Flicker": flicker}
    return p


def point(brightness, rng, color, shadows=False):
    return {"Brightness": brightness, "Range": rng, "Color": color, "Shadows": shadows}


def spot(brightness, rng, angle, color, face="Bottom", shadows=False):
    return {"Brightness": brightness, "Range": rng, "Angle": angle, "Face": face, "Color": color, "Shadows": shadows}


def fire(size=5, heat=8, color=EMBER, secondary=rgb(200, 30, 20)):
    return {"name": "Fire", "className": "Fire", "properties": {"Size": size, "Heat": heat, "Color": color,
                                                                 "SecondaryColor": secondary}}


def motes(color, rate=5, speed=(0.3, 1.2), size=0.25, name="Motes", life=(3, 6)):
    """Built-in ParticleEmitter, default texture (no asset id)."""
    return {"name": name, "className": "ParticleEmitter", "properties": {
        "Rate": rate, "LightEmission": 0.7,
        "Color": {"ColorSequence": {"keypoints": [{"time": 0, "color": color}, {"time": 1, "color": color}]}},
        "Size": {"NumberSequence": {"keypoints": [{"time": 0, "value": size, "envelope": 0},
                                                  {"time": 1, "value": 0, "envelope": 0}]}},
        "Speed": {"NumberRange": list(speed)}, "Lifetime": {"NumberRange": list(life)},
        "SpreadAngle": [40, 40], "Acceleration": [0, 0.6, 0]}}


def mist(color=rgb(150, 140, 140), rate=3, up=0.6):
    """Low ground mist: big, slow, very transparent puffs (built-in texture)."""
    return {"name": "Mist", "className": "ParticleEmitter", "properties": {
        "Rate": rate, "LightEmission": 0, "Drag": 0.5,
        "Color": {"ColorSequence": {"keypoints": [{"time": 0, "color": color}, {"time": 1, "color": color}]}},
        "Size": {"NumberSequence": {"keypoints": [{"time": 0, "value": 6, "envelope": 0},
                                                  {"time": 1, "value": 14, "envelope": 0}]}},
        "Transparency": {"NumberSequence": {"keypoints": [{"time": 0, "value": 1, "envelope": 0},
                                                          {"time": 0.3, "value": 0.86, "envelope": 0},
                                                          {"time": 1, "value": 1, "envelope": 0}]}},
        "Speed": {"NumberRange": [up * 0.5, up]}, "Lifetime": {"NumberRange": [8, 12]},
        "SpreadAngle": [80, 10], "RotSpeed": {"NumberRange": [-8, 8]}}}


# --- lych yard (7 / 2): cold moon flood, warm lesson lights on D1 and BAR-Y2, red grave lanterns ---
l = LIT["Yard"]
l.append(box("MoonPole", 103.6, 104.4, 0, 20, 315.6, 316.4, color=IRON, material="Metal"))
l.append(lamp("Moon_Flood", [105, 20.5, 317], [2.4, 1, 1.4], MOON, "SpotLight", spot(2.2, 80, 75, MOON, shadows=True), glow=False))
l.append(lamp("Lamp_D1", [198.2, 14.6, 317], [0.8, 0.6, 3], WARM, "PointLight", point(1.5, 22, WARM)))
l.append(lamp("Lamp_BAR-Y2", [198.4, 9.8, 360], [0.6, 0.4, 3], WARM, "PointLight", point(1.3, 16, WARM)))
for i, (x, z) in enumerate([(104, 377), (176, 304)]):  # grave lanterns on short posts (posts non-colliding)
    l.append(box(f"GraveLantern_Post_{i}", x - 0.2, x + 0.2, 0, 4, z - 0.2, z + 0.2, color=IRON, material="Metal", **DECOR))
    l.append(lamp(f"GraveLantern_{i}", [x, 4.5, z], [0.8, 1, 0.8], SIGIL_RED, "PointLight", point(1.2, 16, SIGIL_RED, shadows=i == 1),
                  flicker="candle"))
# --- nave (9 / 2): altar candles, floor sigil glow, moonlight through the clerestory, a dying lamp by the doors ---
l = LIT["Nave"]
for i, x in enumerate([148, 162]):
    l.append(lamp(f"AltarCandles_{i}", [x, 8.6, 165], [0.6, 0.6, 0.6], CANDLE, "PointLight", point(1.6, 22, EMBER, shadows=i == 0),
                  shape="Ball", flicker="candle"))
l.append(lamp("Sigil_Glow_Nave", [155, 0.5, 184], [1, 0.2, 1], SIGIL_RED, "PointLight", point(1.8, 24, SIGIL_RED), flicker="pulse"))
for i, z in enumerate([210, 270]):
    l.append(lamp(f"Clerestory_Moon_{i}", [196, 32, z], [0.6, 6, 4], MOON, "SpotLight",
                  {"Brightness": 1.6, "Range": 50, "Angle": 45, "Face": "Left", "Color": MOON, "Shadows": i == 0}, glow=False))
l.append(lamp("DoorLamp_D2_Inside", [160, 14.5, 297.4], [1.2, 1.2, 1.2], CANDLE, "PointLight", point(1, 18, CANDLE),
              shape="Ball", flicker="dying"))
# --- cloister (4 + buy lights / 2): a fake moon over the garden, the well's red glow, two arcade lanterns ---
l = LIT["Cloister"]
l.append(lamp("Moon_Cloister", [260, 44, 270], [3, 0.4, 3], MOON, "SpotLight", spot(1.4, 70, 70, MOON, shadows=True), glow=False))
l.append(lamp("Well_Glow", [260, 8.2, 270], [2, 0.3, 2], SIGIL_RED, "PointLight", point(2.4, 26, SIGIL_RED, shadows=True),
              flicker="pulse"))
for i, (x, z) in enumerate([(214, 305), (306, 235)]):  # alive lanterns (between arcade columns); two more hang dead (props)
    l.append(box(f"ArcadeLantern_Chain_{i}", x - 0.08, x + 0.08, 10, 12, z - 0.08, z + 0.08, color=IRON, material="Metal", **DECOR))
    l.append(lamp(f"ArcadeLantern_{i}", [x, 9.4, z], [0.9, 1.2, 0.9], CANDLE, "PointLight", point(1.2, 18, CANDLE),
                  flicker="candle" if i == 0 else "dying"))
# --- scriptorium (4 + buy / 2): green-shaded reading lamps, a moon shaft, red emergency glow over D6 ---
l = LIT["Scriptorium"]
for i, (x, z) in enumerate([(335, 260), (405, 260)]):
    l.append(box(f"ReadingLamp_Cord_{i}", x - 0.06, x + 0.06, 10, 20, z - 0.06, z + 0.06, color=IRON, material="Metal", **DECOR))
    l.append(lamp(f"ReadingLamp_{i}", [x, 9.6, z], [2, 0.6, 2], rgb(120, 150, 110), "SpotLight",
                  spot(1.8, 30, 90, rgb(230, 220, 190), shadows=i == 0), flicker="dying" if i else None))
l.append(lamp("Moon_Scriptorium", [370, 19.5, 300], [3, 0.4, 3], MOON, "SpotLight", spot(1.2, 40, 60, MOON, shadows=True), glow=False))
l.append(lamp("Ember_D6", [365, 13.4, 202.6], [3, 0.4, 0.4], SIGIL_RED, "PointLight", point(1, 14, SIGIL_RED), flicker="pulse"))
# --- belfry (3 + buy / 2): the bell engine's furnace mouth, a red up-light on the bell, the power lever's lamp ---
l = LIT["Belfry"]
l.append(lamp("Engine_Furnace", [160, 2.5, 138.3], [6, 2, 0.4], EMBER, "PointLight", point(2.4, 26, EMBER, shadows=True),
              flicker="candle"))
l.append(lamp("Bell_Uplight", [160, 8.3, 129], [3, 0.3, 3], SIGIL_RED, "SpotLight", spot(3, 40, 40, SIGIL_RED, face="Top", shadows=True),
              flicker="pulse"))
# --- ossuary (5 + buy / 1): candle niches in the bone piers, the red sigil at D8 ---
l = LIT["Ossuary"]
NICHES = [(240, 120), (300, 182), (360, 120), (203.4, 160)]  # candle clusters at pier faces / the west wall
for i, (x, z) in enumerate(NICHES):
    l.append(lamp(f"NicheCandles_{i}", [x, 2.4, z], [0.5, 0.5, 0.5], CANDLE, "PointLight",
                  point(1.2, 18, EMBER, shadows=i == 0), shape="Ball", flicker="candle"))
l.append(lamp("Sigil_Glow_D8", [300, 0.5, 112], [1, 0.2, 1], SIGIL_RED, "PointLight", point(1.6, 20, SIGIL_RED), flicker="pulse"))
# --- sanctum (6 + buy / 2): the pit's red glare, the wall sigil, two braziers ---
l = LIT["Sanctum"]
l.append(lamp("Pit_Glow", [300, -8, 50], [2, 2, 2], SIGIL_RED, "PointLight", point(4, 60, SIGIL_RED, shadows=True), flicker="pulse"))
l.append(lamp("Pit_Beam", [300, -13.8, 50], [8, 0.2, 8], SIGIL_RED, "SurfaceLight",
              {"Brightness": 3, "Range": 50, "Face": "Top", "Angle": 50, "Color": SIGIL_RED, "Shadows": False}))
l.append(lamp("WallSigil_Glow", [300, 24, 3], [1, 1, 1], SIGIL_RED, "PointLight", point(2, 30, SIGIL_RED), flicker="pulse"))
for i, (x, z) in enumerate([(240, 15), (360, 15)]):
    l.append(lamp(f"Brazier_Glow_{i}", [x, 9.5, z + 3.6], [1, 1, 1], EMBER, "PointLight", point(2, 28, EMBER, shadows=i == 0),
                  shape="Ball", flicker="candle"))
# --- warm white over every buyable (colour script: buyables warm white, danger red / ember) ---
BUY_LIGHTS = [
    ("Yard", "WB-Y1", (198.6, 7.5, 340)), ("Nave", "WB-N1", (122.4, 7.5, 228)), ("Nave", "PK-1", (197.6, 8.5, 268)),
    ("Nave", "BOX-1", (132, 7.5, 163)), ("Cloister", "WB-C1", (202.4, 7.5, 282)), ("Cloister", "WB-C2", (240, 7.5, 202.4)),
    ("Cloister", "PK-2", (317.6, 8.5, 300)), ("Cloister", "BOX-2", (260, 7.6, 304.6)), ("Cloister", "GUM-1", (290, 8.5, 202.4)),
    ("Scriptorium", "WB-S1", (370, 7.5, 317.6)), ("Scriptorium", "PK-3", (400, 8.5, 202.4)), ("Scriptorium", "BOX-3", (322.4, 7.5, 300)),
    ("Belfry", "WB-B1", (122.4, 7.5, 152)), ("Belfry", "PK-4", (135, 8.5, 157.6)), ("Belfry", "PWR-1", (185, 8, 102.4)),
    ("Ossuary", "WB-K1", (300, 7.5, 180.6)), ("Ossuary", "BOX-4", (240, 7.5, 102.4)), ("Ossuary", "GUM-2", (360, 8.5, 102.4)),
    ("Sanctum", "FORGE-1", (300, 9, 2.4)),
]
for zone, sid, (x, y, z) in BUY_LIGHTS:
    LIT[zone].append(lamp(f"Buy_Light_{sid}", [x, y, z], [1.2, 0.3, 0.3], WARM, "PointLight", point(0.8, 9, WARM)))

# ================================================================================================================
# 4. DETAIL PROPS. Rule: anything a player can reach is <= 1.5 or >= 6 tall when collidable; nothing collidable in a
# window approach or a door mouth; hanging decor never collides (no head snags).
# ================================================================================================================
SIGN_BG = rgb(40, 34, 30)
SIGN_INK = rgb(220, 200, 170)


def sign(name, x0, x1, y0, y1, z0, z1, text, face, bg=SIGN_BG, ink=SIGN_INK):
    """Flat non-colliding sign; `face` is the SurfaceGui face toward the reader (Front -Z, Back +Z, Right +X, Left -X)."""
    s_ = box(name, x0, x1, y0, y1, z0, z1, color=bg, material="Wood", **DECOR)
    s_["children"] = [{"name": "Text", "className": "SurfaceGui", "properties": {"Face": face}, "children": [
        {"name": "Label", "className": "TextLabel", "properties": {
            "Size": {"UDim2": [[1, 0], [1, 0]]}, "BackgroundTransparency": 1, "Text": text,
            "TextScaled": True, "Font": "Garamond", "TextColor3": ink}}]}]
    return s_


def headstone(name, x, z, h=2.6, deg=0, lean=0, color=STONE_PALE):
    r = matmul(yaw(deg), roll(lean)) if lean else yaw(deg)
    return part(name, [x, h / 2 - 0.2, z], [2.2, h, 0.6], color=color, material="Slate", rot=r, **DECOR)


def smear(name, x, z, w, d, deg=0, wet=False, y=0.03):
    return part(name, [x, y, z], [w, 0.05, d], color=BLOOD_WET if wet else BLOOD, material="SmoothPlastic", rot=yaw(deg),
                Reflectance=0.12 if wet else 0, **DECOR)


def wall_smear_x(name, x, y, z, w, h):
    return box(name, x - 0.05, x + 0.05, y - h / 2, y + h / 2, z - w / 2, z + w / 2, color=BLOOD, material="SmoothPlastic", **DECOR)


def wall_smear_z(name, x, y, z, w, h):
    return box(name, x - w / 2, x + w / 2, y - h / 2, y + h / 2, z - 0.05, z + 0.05, color=BLOOD, material="SmoothPlastic", **DECOR)


def candles(prefix, x, z, y=0, n=5, r=0.9, seed=0):
    out = []
    for k in range(n):
        a = 2 * math.pi * k / n + seed
        h = 0.6 + ((k * 37 + seed * 11) % 5) * 0.18
        cx, cz = x + r * math.cos(a), z + r * math.sin(a)
        out.append(cyl(f"{prefix}_Wax_{k}", [cx, y + h / 2, cz], h, 0.3, axis="Y", color=rgb(220, 210, 180), material="SmoothPlastic", **DECOR))
        out.append(part(f"{prefix}_Flame_{k}", [cx, y + h + 0.12, cz], [0.12, 0.22, 0.12], color=CANDLE, material="Neon", **DECOR))
    return out


def bones(prefix, x, z, n=4, seed=0):
    out = []
    for k in range(n):
        a = (seed * 53 + k * 97) % 360
        out.append(cyl(f"{prefix}_Bone_{k}", [x + math.cos(math.radians(a)) * 0.9, 0.18, z + math.sin(math.radians(a)) * 0.9],
                       1.8, 0.3, color=BONE, material="Limestone", **DECOR))
        out[-1]["properties"]["CFrame"]["CFrame"]["orientation"] = yaw(a)
    out.append(ball(f"{prefix}_Skull", [x, 0.45, z], 0.9, color=BONE, material="Limestone", **DECOR))
    return out


def dead_tree(prefix, x, z, h=14, dia=1.6, branches=4, seed=0, collide=True):
    out = [cyl(f"{prefix}_Trunk", [x, h / 2, z], h, dia, axis="Y", color=rgb(40, 34, 30), material="Wood",
               **({} if collide else DECOR))]
    for k in range(branches):
        a = seed * 40 + k * (360 / branches)
        y = h * (0.55 + 0.1 * (k % 3))
        L = 4 + (k % 2) * 2
        dx, dz = math.cos(math.radians(a)), math.sin(math.radians(a))
        out.append(part(f"{prefix}_Branch_{k}", [x + dx * L / 2, y + 1, z + dz * L / 2], [L, 0.5, 0.5], color=rgb(40, 34, 30),
                        material="Wood", rot=matmul(yaw(-a), roll(25)), **DECOR))
    return out


# --- lych yard ---
p = PROP["Yard"]
# sealed lychgate on the south wall: posts, a little roof, closed iron bars
p.append(box("Lychgate_PostW", 141, 143, 0, 16, 381, 384, color=STONE_DARK, material="Cobblestone"))
p.append(box("Lychgate_PostE", 157, 159, 0, 16, 381, 384, color=STONE_DARK, material="Cobblestone"))
p.append(part("Lychgate_Roof_W", [146, 17.5, 382], [10, 0.6, 6], color=rgb(40, 38, 40), material="Slate", rot=roll(28), **CLUTTER))
p.append(part("Lychgate_Roof_E", [154, 17.5, 382], [10, 0.6, 6], color=rgb(40, 38, 40), material="Slate", rot=roll(-28), **CLUTTER))
for k, x in enumerate(range(144, 157, 2)):
    p.append(box(f"Lychgate_Bar_{k}", x - 0.15, x + 0.15, 0, 13, 378.7, 379, color=IRON, material="Metal", **DECOR))
# headstones (non-colliding: taller than the low-cover limit), some leaning, in loose rows away from the spawn sightlines
STONES = [(130, 345, 0, 0), (138, 346, 5, 8), (146, 345, -4, 0), (154, 346, 0, -10), (170, 342, 3, 0),
          (128, 376, 0, 0), (136, 377, 0, 12), (176, 380 - 4, 0, -6), (186, 304, 0, 0), (110, 312, 90, 0),
          (110, 322, 90, 14), (192, 330, 90, 0), (188, 346, 90, -9), (124, 360, 0, 0), (160, 360, 6, 6), (168, 352, -8, 0)]
for i, (x, z, d, lean) in enumerate(STONES):
    p.append(headstone(f"Headstone_{i}", x, z, 2.2 + (i % 3) * 0.4, d, lean, color=STONE_PALE if i % 2 else STONE))
    if i % 3 == 0:
        p.append(box(f"Grave_Mound_{i}", x - 1.6, x + 1.6, 0, 0.35, z + 0.6, z + 6, color=EARTH, material="Ground", **DECOR))
# obelisks >= 6 tall (collidable, out of every lesson sightline and lane middle)
for i, (x, z) in enumerate([(110, 310), (192, 377)]):
    p.append(box(f"Obelisk_{i}_Base", x - 1.6, x + 1.6, 0, 1.2, z - 1.6, z + 1.6, color=STONE, material="Slate", **LOW))
    p.append(box(f"Obelisk_{i}_Shaft", x - 1, x + 1, 0, 9, z - 1, z + 1, color=STONE_PALE, material="Marble"))
# the yew (dead), with a noose-free bare crown; trunk collides (thick, >= 6)
p += dead_tree("Yew", YEW[0], YEW[1], h=18, dia=3, branches=6, seed=2)
# mausoleum dressing: iron door, blood sigil on it, candles at its step, wreath
p.append(box("Mausoleum_Door", 131, 139, 0, 9, 334, 334.3, color=IRON, material="CorrodedMetal", **DECOR))
p += sigil_wall("Mausoleum_Sigil", 135, 5, 334.4, 2.6, color=BLOOD, w=0.3, material="SmoothPlastic", n=12)
p += candles("Mausoleum_Candles", 128, 336.5, n=5, seed=1)
# blood trail from BAR-Y2 toward D1 (silent wayfinding: "they came from there, it goes on there")
for i, (x, z, w, d, deg) in enumerate([(193, 358, 1.6, 0.8, 20), (190, 352, 1.2, 0.7, 70), (191, 345, 1.8, 0.6, 85),
                                        (193, 336, 1.0, 0.8, 100), (195, 328, 1.6, 0.9, 110), (197, 321, 2.2, 1.2, 95)]):
    p.append(smear(f"BloodTrail_{i}", x, z, w, d, deg, wet=i % 2 == 0))
p.append(wall_smear_x("BloodHand_D1", 199.0, 5.5, 324.5, 0.9, 1.1))
p.append(wall_smear_x("BloodHand_BARY2", 199.0, 4.6, 354.0, 0.8, 1.2))
# outside the walls: dead trees and a leaning iron fence in the fog
for i, (x, z) in enumerate([(90, 300), (86, 360), (214, 392), (130, 396), (60, 330)]):
    p += dead_tree(f"OutsideTree_{i}", x, z, h=16 + (i % 3) * 3, dia=1.4, branches=4, seed=i, collide=False)
p.append(sign("Sign_D1", 198.7, 199, 12.2, 13.9, 311, 323, "CLOISTER", "Left"))
p.append(sign("Sign_D2", 153, 167, 13, 15.5, 302, 302.3, "CHAPEL NAVE", "Back"))

# --- nave ---
p = PROP["Nave"]
# pews (low, non-colliding) south of the choir screen, both sides of the centre aisle
for r in range(6):
    z = 268 + r * 5
    for side, (x0, x1) in enumerate([(128, 153), (167, 192)]):
        p.append(box(f"Pew_{r}_{side}", x0, x1, 0, 1.4, z, z + 1.6, color=WOOD, material="Wood", **LOW))
        p.append(box(f"PewBack_{r}_{side}", x0, x1, 1.4, 3.2, z + 1.4, z + 1.7, color=WOOD, material="Wood", **DECOR))
# two pews thrown over (debris)
p.append(part("Pew_Thrown_0", [182, 0.7, 240], [14, 1.4, 1.6], color=WOOD, material="Wood", rot=yaw(32), **LOW))
p.append(part("Pew_Thrown_1", [134, 0.7, 262], [12, 1.4, 1.6], color=WOOD, material="Wood", rot=yaw(-24), **LOW))
# choir screen dressing: carved rail and finials on top (above 8: unreachable)
p.append(box("Choir_Rail", CHOIR[0] - 0.3, CHOIR[1] + 0.3, 8, 8.6, CHOIR[2] - 0.3, CHOIR[3] + 0.3, color=WOOD, material="Wood", **CLUTTER))
for i, (x, z) in enumerate([(CHOIR[0], CHOIR[2]), (CHOIR[1], CHOIR[2]), (CHOIR[0], CHOIR[3]), (CHOIR[1], CHOIR[3])]):
    p.append(cyl(f"Choir_Finial_{i}", [x, 10, z], 3, 0.8, axis="Y", color=WOOD, material="Wood", **DECOR))
# altar: cloth, candles, the reredos sigil (red neon), bloodied altar top
p.append(box("Altar_Cloth", 145.2, 164.8, 6.9, 7.05, 162.2, 167.8, color=rgb(70, 10, 12), material="Fabric", **DECOR))
p += candles("Altar_CandlesL", 148, 165, y=7.05, n=4, r=0.7, seed=2)
p += candles("Altar_CandlesR", 162, 165, y=7.05, n=4, r=0.7, seed=3)
p += sigil_wall("Reredos_Sigil", 155, 20, 163.6, 6.5)
# floor sigil in front of the altar + candles at its three tines
p += sigil_floor("Nave_Sigil", 155, 184, 9)
for k, a in enumerate((-90, 30, 150)):
    p += candles(f"Nave_SigilCandles_{k}", 155 + 11.7 * math.cos(math.radians(a)), 184 + 11.7 * math.sin(math.radians(a)), n=3, seed=k)
p.append(smear("Nave_Blood_0", 151, 181, 3.2, 1.6, 15, wet=True))
p.append(smear("Nave_Blood_1", 160, 190, 2.2, 1.0, -40))
# fallen chandelier (non-colliding wreck, under a dangling chain)
p.append(cyl("Chandelier_Ring", [183, 0.4, 228], 0.6, 7, axis="Y", color=IRON, material="CorrodedMetal", **DECOR))
for k in range(6):
    a = k * 60
    p.append(part(f"Chandelier_Arm_{k}", [183 + 2.2 * math.cos(math.radians(a)), 0.5, 228 + 2.2 * math.sin(math.radians(a))],
                  [3, 0.25, 0.25], color=IRON, material="CorrodedMetal", rot=yaw(-a), **DECOR))
p.append(box("Chandelier_Chain", 182.9, 183.1, 14, 36, 227.9, 228.1, color=IRON, material="Metal", **DECOR))
# clerestory windows (stained glass, dark red / amber) high on both side walls
for i, z in enumerate([185, 210, 235, 270]):
    for side, x in enumerate([122.05, 197.95]):
        p.append(box(f"Clerestory_{i}_{side}", x - 0.15, x + 0.15, 18, 30, z - 3, z + 3,
                     color=GLASS_RED if (i + side) % 2 else GLASS_AMBER, material="Glass", Transparency=0.35, **DECOR))
# organ pipes above the doors (decor, south wall inner face)
for k in range(9):
    x = 148 + k * 3
    h = 8 + (4 - abs(k - 4)) * 2.5
    p.append(cyl(f"OrganPipe_{k}", [x, 16 + h / 2, 297.2], h, 1.4, axis="Y", color=rgb(120, 104, 70), material="Metal", **DECOR))
# broken candle stands near the walls, papers, bones
for i, (x, z) in enumerate([(128, 180), (192, 196), (130, 290)]):
    p.append(part(f"CandleStand_Fallen_{i}", [x, 0.25, z], [5, 0.4, 0.4], color=IRON, material="Metal", rot=yaw(40 * i + 15), **DECOR))
p += bones("Nave_Bones_0", 137, 268, seed=1)
p += bones("Nave_Bones_1", 186, 205, seed=2)
p.append(wall_smear_x("Nave_BloodHand_N1", 122.05 + 0.1, 4.5, 266, 0.8, 1.2))
p.append(sign("Sign_D3_Nave", 197.7, 198, 13, 15.5, 244, 256, "CLOISTER", "Left"))
p.append(sign("Sign_D5_Nave", 179, 191, 13, 15.5, 162, 162.3, "BELL TOWER", "Back"))

# --- cloister ---
p = PROP["Cloister"]
# garden: dead tree, the well (red glow inside), a headless statue, mossy graves on top (all unreachable, 7 up)
p += dead_tree("Garden_Tree", 248, 252, h=16, dia=1.8, branches=5, seed=4, collide=False)
for k in range(8):
    a = k * 45
    p.append(part(f"Well_Stone_{k}", [260 + 2.4 * math.cos(math.radians(a)), 8.2, 270 + 2.4 * math.sin(math.radians(a))],
                  [2, 1.6, 0.8], color=STONE, material="Cobblestone", rot=yaw(-a - 90), **DECOR))
well = cyl("Well_Mouth", [260, 7.5, 270], 0.2, 3.8, axis="Y", color=rgb(120, 8, 10), material="Neon", **DECOR)
well["children"] = [motes(SIGIL_RED, rate=4, speed=(0.5, 1.5), size=0.3, name="Embers")]
p.append(well)
p.append(box("Statue_Plinth", 266, 272, 7.4, 9, 288, 294, color=STONE, material="Marble", **DECOR))
p.append(box("Statue_Body", 267.6, 270.4, 9, 15, 289.6, 292.4, color=STONE_PALE, material="Marble", **DECOR))
p.append(part("Statue_Wing_L", [266.5, 13.5, 291], [0.4, 5, 3], color=STONE_PALE, material="Marble", rot=yaw(25), **DECOR))
p.append(part("Statue_Wing_R", [271.5, 13.5, 291], [0.4, 5, 3], color=STONE_PALE, material="Marble", rot=yaw(-25), **DECOR))
for i, (x, z) in enumerate([(244, 290), (276, 250), (250, 296)]):
    p.append(headstone(f"Garden_Headstone_{i}", x, z, 2.4, 10 * i, 6 - 6 * i))
    p[-1]["properties"]["CFrame"]["CFrame"]["position"][1] += 7.4
# dead arcade lanterns (no light) and a fallen one
for i, (x, z) in enumerate([(306, 319), (214, 221)]):
    p.append(box(f"DeadLantern_{i}_Chain", x - 0.08, x + 0.08, 10, 12, z - 0.08, z + 0.08, color=IRON, material="Metal", **DECOR))
    p.append(box(f"DeadLantern_{i}", x - 0.45, x + 0.45, 8.8, 10, z - 0.45, z + 0.45, color=rgb(40, 36, 34), material="Glass", **DECOR))
p.append(part("FallenLantern", [230, 0.4, 330], [0.9, 0.8, 1.2], color=rgb(40, 36, 34), material="Glass", rot=yaw(30), **DECOR))
# blood: drag marks from BAR-C1 toward the arcade, hand prints on the garden wall
for i, (x, z, deg) in enumerate([(250, 330, 90), (248, 322, 80), (244, 314, 60), (238, 309, 40)]):
    p.append(smear(f"Cloister_Drag_{i}", x, z, 3.2, 0.9, deg, wet=i == 0))
p.append(wall_smear_z("Cloister_BloodHand_0", 262, 4.8, 304.05, 0.9, 1.1))
p.append(wall_smear_x("Cloister_BloodHand_1", 284.05, 5.2, 262, 0.8, 1.3))
p += bones("Cloister_Bones_0", 296, 214, seed=3)
p += bones("Cloister_Bones_1", 226, 296, seed=5)
# ground mist in the garden lanes (built-in particles)
for i, (x, z) in enumerate([(220, 270), (300, 270)]):
    m = box(f"Mist_Cloister_{i}", x - 1, x + 1, 0, 0.2, z - 1, z + 1, color=EARTH, material="SmoothPlastic", Transparency=1, **DECOR)
    m["children"] = [mist()]
    p.append(m)
p.append(sign("Sign_D1_Cloister", 201, 201.3, 12.2, 13.9, 311, 323, "LYCH YARD", "Right"))
p.append(sign("Sign_D3_Cloister", 202, 202.3, 13, 15.5, 244, 256, "CHAPEL NAVE", "Right"))
p.append(sign("Sign_D4", 317.7, 318, 13, 15.5, 259, 271, "SCRIPTORIUM", "Left"))
# gum slot alcoves (dark backing plate; the vending machine itself is built by its service)
p.append(box("GumAlcove_1", 287, 293, 0, 8, 202, 202.3, color=rgb(30, 26, 26), material="Wood", **DECOR))

# --- scriptorium ---
p = PROP["Scriptorium"]
# book spines on both long faces of each shelf stack (flat, non-colliding)
BOOK_COLS = [rgb(90, 30, 26), rgb(50, 60, 40), rgb(70, 54, 30), rgb(40, 40, 60)]
for nm, x0, x1, z0, z1 in SHELVES:
    for side, z in enumerate([z0 - 0.05, z1 + 0.05]):
        for k, y in enumerate([1.2, 3.4, 5.6, 7.8]):
            p.append(box(f"Books_{nm}_{side}_{k}", x0 + 0.5, x1 - 0.5, y, y + 1.6, z - 0.05, z + 0.05,
                         color=BOOK_COLS[(k + side) % 4], material="Fabric", **DECOR))
# upper gallery along the north wall (decor, 12 up, no stairs)
for k, (x0, x1) in enumerate([(322, 354), (376, 418)]):  # gap over D6 so its sign stays readable
    p.append(box(f"Gallery_Deck_{k}", x0, x1, 11.7, 12, 202, 207, color=WOOD_DARK, material="WoodPlanks"))
    p.append(box(f"Gallery_Rail_{k}", x0, x1, 14.6, 15, 206.6, 207, color=WOOD, material="Wood", **DECOR))
# writing desks (low), lectern (low), papers, toppled ink, a ritual circle of books
for i, (x, z, r) in enumerate([(332, 220, 0), (408, 300, 90), (333, 305, 15), (405, 214, -10)]):
    p.append(part(f"Desk_{i}", [x, 0.7, z], [6, 1.4, 3], color=WOOD, material="Wood", rot=yaw(r), **LOW))
for i, (x, z, r) in enumerate([(360, 258, 10), (382, 262, 70), (340, 290, 40), (398, 225, 120), (352, 214, 0), (375, 306, 80)]):
    p.append(part(f"Papers_{i}", [x, 0.03, z], [3, 0.05, 2], color=rgb(196, 186, 160), material="SmoothPlastic", rot=yaw(r), **DECOR))
p += sigil_floor("Scriptorium_Sigil", 370, 260, 4.5, color=BLOOD, w=0.3, material="SmoothPlastic", n=14)
for k in range(6):
    a = k * 60 + 15
    p.append(part(f"Ritual_Book_{k}", [370 + 6.2 * math.cos(math.radians(a)), 0.25, 260 + 6.2 * math.sin(math.radians(a))],
                  [1.4, 0.5, 1.0], color=BOOK_COLS[k % 4], material="Fabric", rot=yaw(-a), **DECOR))
p.append(wall_smear_z("Scriptorium_Writing", 370, 9, 317.95, 12, 0.6))  # a smeared line of "writing" over WB-S1
p += bones("Scriptorium_Bones", 410, 262, seed=6)
p.append(sign("Sign_D4_Scriptorium", 322, 322.3, 13, 15.5, 259, 271, "CLOISTER", "Right"))
p.append(sign("Sign_D6", 359, 371, 13.8, 16, 202, 202.3, "OSSUARY", "Back"))

# --- bell tower ---
p = PROP["Belfry"]
# the bell (hung high, unreachable), headframe beams, rope (non-colliding)
p.append(cyl("Bell_Body", [160, 36, 129], 12, 12, axis="Y", color=rgb(90, 70, 40), material="Metal", **CLUTTER))
p.append(cyl("Bell_Lip", [160, 30.4, 129], 1.2, 14.5, axis="Y", color=rgb(80, 62, 36), material="Metal", **CLUTTER))
p.append(cyl("Bell_Crown", [160, 43, 129], 2, 5, axis="Y", color=rgb(70, 56, 34), material="Metal", **CLUTTER))
p.append(ball("Bell_Clapper", [160, 31, 129], 2.6, color=IRON, material="Metal", **DECOR))
for i, z in enumerate([125, 133]):
    p.append(box(f"Headframe_{i}", 122, 198, 44, 46, z - 1, z + 1, color=WOOD_DARK, material="Wood", **CLUTTER))
p.append(box("Bell_Rope", 163.8, 164.2, 9, 30, 128.8, 129.2, color=rgb(120, 96, 64), material="Fabric", **DECOR))
p += sigil_wall("Bell_Sigil", 160, 36, 135.1, 4.5, color=BLOOD, w=0.3, material="SmoothPlastic", n=12)
# bell engine dressing: flywheel, pistons, the furnace mouth, pipes up to the bell
p.append(cyl("Engine_Flywheel", [151, 12, 129], 1.2, 9, color=IRON, material="CorrodedMetal", **CLUTTER))
for i, x in enumerate([158, 164]):
    p.append(cyl(f"Engine_Piston_{i}", [x, 10.5, 129], 5, 2, axis="Y", color=RUST, material="CorrodedMetal", **CLUTTER))
p.append(box("Engine_FurnaceMouth", 156, 164, 1, 4, 138, 138.2, color=rgb(30, 20, 16), material="Metal", **DECOR))
p.append(cyl("Engine_Flue", [170, 25, 122], 34, 1.6, axis="Y", color=RUST, material="CorrodedMetal", **CLUTTER))
# stair fragments climbing the tower walls (decor; first tread 11 up, no route)
for k in range(10):
    y = 11 + k * 3.6
    p.append(box(f"TowerStair_{k}", 122, 127, y - 0.4, y, 106 + k * 5, 110 + k * 5, color=WOOD_DARK, material="WoodPlanks", **CLUTTER))
# power lever panel behind PWR-1
p.append(box("PowerPanel", 181, 189, 1, 10, 102, 102.6, color=rgb(58, 52, 44), material="CorrodedMetal"))
p.append(box("PowerPanel_Stripe", 181, 189, 9.4, 10, 102.6, 102.7, color=SIGIL_RED, material="Neon", **DECOR))
p.append(part("PowerLever", [185, 5.5, 103.4], [0.5, 4, 0.5], color=SIGIL_RED, material="Metal", rot=pitch(-25), **DECOR))
p.append(sign("Sign_PWR1", 181, 189, 11, 13, 102.6, 102.9, "BELL ENGINE", "Back"))
p.append(sign("Sign_D5_Belfry", 179, 191, 13, 15.5, 157.7, 158, "CHAPEL NAVE", "Front"))
p.append(sign("Sign_D7", 197.7, 198, 13, 15.5, 124, 136, "OSSUARY", "Left"))
# soot, bones, blood under the bell
p.append(smear("Belfry_Blood_0", 160, 116, 4, 2, 20, wet=True))
p += bones("Belfry_Bones_0", 128, 104, seed=7)
p.append(part("Coal_Pile", [176, 0.5, 147], [5, 1, 4], color=rgb(26, 24, 24), material="Slate", rot=yaw(20), **LOW))

# --- ossuary ---
p = PROP["Ossuary"]
# skull rows set into the pier faces (flush, non-colliding) + bone stacks under them
for nm, x0, x1 in PIERS:
    for side, z in enumerate([PIER_Z0 - 0.2, PIER_Z1 + 0.2]):
        for k, x in enumerate([x0 + 4 + j * ((x1 - x0 - 8) / 5) for j in range(6)]):
            p.append(ball(f"Skull_{nm}_{side}_{k}", [x, 6.5 + (k % 2) * 2.2, z], 1.0, color=BONE, material="Limestone", **DECOR))
        p.append(box(f"BoneShelf_{nm}_{side}", x0 + 1, x1 - 1, 4.6, 5.0, z - 0.4, z + 0.4, color=BONE, material="Limestone", **DECOR))
# bone heaps on the floor (low, non-colliding)
for i, (x, z) in enumerate([(210, 110), (390, 190), (270, 112), (330, 190), (210, 190), (390, 110)]):
    p += bones(f"Oss_Bones_{i}", x, z, n=5, seed=i + 10)
# floor sigil before D8 and blood on the gate threshold
p += sigil_floor("Ossuary_Sigil", 300, 111, 6)
p.append(smear("Oss_Blood_D8", 300, 104, 6, 2.5, 0, wet=True))
p.append(smear("Oss_Blood_1", 268, 150, 2.4, 1.4, 30))
p.append(smear("Oss_Blood_2", 389, 150, 1.8, 3.0, 0, wet=True))
# drip puddles + candle clusters in the niches (the lit ones carry a light in LIT)
for i, (x, z) in enumerate(NICHES):
    p += candles(f"Niche_Candles_{i}", x, z, n=4, r=0.6, seed=i)
p.append(sign("Sign_D6_Ossuary", 372, 380, 7, 9.5, 197.7, 198, "SCRIPTORIUM", "Front"))
p.append(sign("Sign_D7_Ossuary", 202, 202.3, 7, 9.5, 137, 145, "BELL TOWER", "Right"))
p.append(sign("Sign_D8", 309, 323, 7, 9.5, 102, 102.3, "SANCTUM - POWER REQUIRED", "Back", bg=rgb(90, 12, 14), ink=[1, 0.9, 0.85]))
p.append(box("GumAlcove_2", 357, 363, 0, 8, 102, 102.3, color=rgb(30, 26, 26), material="Wood", **DECOR))
# hanging cobweb strands / roots from the ceiling (above 7, non-colliding)
for i, (x, z) in enumerate([(230, 110), (270, 190), (350, 112), (395, 160), (211, 140)]):
    p.append(box(f"Roots_{i}", x - 0.1, x + 0.1, 8, 12, z - 0.1, z + 0.1, color=rgb(60, 50, 40), material="Wood", **DECOR))

# --- sanctum ---
p = PROP["Sanctum"]
# the big wall sigil over the Forge (red neon) and a ring of sigils on the floor round the pit
p += sigil_wall("Sanctum_WallSigil", 300, 24, 2.1, 10, w=0.7)
p += sigil_floor("Sanctum_FloorSigil", 300, 50, 36, w=0.8, n=28, tri_on=False, inner_on=False)  # ring + tines: nothing floats over the pit
# pit dressing: chains from the roof into the pit, embers rising
for i, (x, z) in enumerate([(286, 36), (314, 36), (286, 64), (314, 64), (300, 50)]):
    p.append(box(f"PitChain_{i}", x - 0.12, x + 0.12, -10, 40, z - 0.12, z + 0.12, color=IRON, material="Metal", **DECOR))
emb = box("Pit_Embers", PX0 + 4, PX1 - 4, -12, -11, PZ0 + 4, PZ1 - 4, color=SIGIL_RED, material="SmoothPlastic", Transparency=1, **DECOR)
emb["children"] = [motes(SIGIL_RED, rate=14, speed=(3, 6), size=0.35, name="Embers", life=(3, 5))]
p.append(emb)
for i, (x, z) in enumerate([(290, 40), (310, 60), (300, 45)]):
    f_ = box(f"Pit_Fire_{i}", x - 2, x + 2, -14, -13, z - 2, z + 2, color=SIGIL_RED, material="SmoothPlastic", Transparency=1, **DECOR)
    f_["children"] = [fire(8, 12, color=rgb(255, 40, 30), secondary=rgb(120, 0, 10))]
    p.append(f_)
# braziers on the two north pillars (bowls 9 up), the Forge plinth backing, hanging cages
for i, (x, z) in enumerate([(240, 15), (360, 15)]):
    bowl = cyl(f"Brazier_{i}", [x, 9, z + 3.6], 1, 3, axis="Y", color=IRON, material="CorrodedMetal", **DECOR)
    bowl["children"] = [fire(4, 6)]
    p.append(bowl)
p.append(box("Forge_Backing", 294, 306, 0, 10, 2, 2.4, color=rgb(36, 30, 30), material="Basalt", **DECOR))
for i, (x, z) in enumerate([(255, 50), (345, 50)]):
    p.append(box(f"Cage_{i}_Chain", x - 0.1, x + 0.1, 24, 40, z - 0.1, z + 0.1, color=IRON, material="Metal", **DECOR))
    for k, (dx, dz) in enumerate([(-1.2, -1.2), (1.2, -1.2), (-1.2, 1.2), (1.2, 1.2)]):
        p.append(box(f"Cage_{i}_Bar_{k}", x + dx - 0.1, x + dx + 0.1, 17, 24, z + dz - 0.1, z + dz + 0.1, color=IRON, material="Metal", **DECOR))
    p += [dict(b, name=f"Cage_{i}_{b['name']}") for b in bones(f"CageBones", x, z, n=2, seed=i)]
    for b in p[-3:]:
        b["properties"]["CFrame"]["CFrame"]["position"][1] += 17.2
# blood pools, hand-drawn tally marks on the walls (the order counting the nights)
p.append(smear("Sanctum_Pool_0", 262, 30, 5, 3, 25, wet=True))
p.append(smear("Sanctum_Pool_1", 340, 82, 4, 2.4, -15, wet=True))
for k in range(7):
    p.append(box(f"Tally_W_{k}", 221.95 + 0.1 - 0.05, 222.1, 6, 9, 70 + k * 0.9, 70.3 + k * 0.9, color=BLOOD, material="SmoothPlastic", **DECOR))
p.append(part("Tally_W_Strike", [222.05, 7.5, 73.1], [0.1, 0.3, 7.5], color=BLOOD, material="SmoothPlastic", rot=pitch(20), **DECOR))
p += bones("Sanctum_Bones_0", 232, 92, seed=12)
p += bones("Sanctum_Bones_1", 370, 8, seed=13)
p.append(sign("Sign_D8_Sanctum", 293, 307, 13, 15.5, 97.7, 98, "OSSUARY", "Front"))

# --- backdrop (shared): a ruined boundary wall and leaning crosses outside the yard, seen through the fog ---
p = PROP["Shared"]
for i, (x, z, deg) in enumerate([(70, 300, 8), (60, 360, -12), (230, 400, 5), (100, 410, 15), (40, 250, -6)]):
    p.append(part(f"Cross_{i}_Post", [x, 4, z], [0.8, 8, 0.8], color=STONE_DARK, material="Slate", rot=roll(deg), **DECOR))
    p.append(part(f"Cross_{i}_Arm", [x, 6, z], [3.6, 0.7, 0.7], color=STONE_DARK, material="Slate", rot=roll(deg), **DECOR))
for i, (x0, x1, z0, z1, h) in enumerate([(30, 70, 286, 288, 5), (36, 38, 288, 340, 4), (180, 240, 404, 406, 6)]):
    p.append(box(f"RuinWall_{i}", x0, x1, 0, h, z0, z1, color=STONE_DARK, material="Cobblestone", **DECOR))
mist_y = box("Mist_Yard", 149, 151, 0, 0.2, 339, 341, color=EARTH, material="SmoothPlastic", Transparency=1, **DECOR)
mist_y["children"] = [mist(rate=4)]
PROP["Yard"].append(mist_y)

# ================================================================================================================
# 5. SOUND-EMITTER PLACEHOLDERS (no Sound instances, no asset ids: sounds are deferred, owner decision). Invisible,
# non-colliding parts; attributes say what a future ambience script should play there (plan section 9.4).
# ================================================================================================================


def sfx(name, pos, cue, radius, volume=0.5, loop=True):
    s_ = box(name, pos[0] - 0.5, pos[0] + 0.5, pos[1] - 0.5, pos[1] + 0.5, pos[2] - 0.5, pos[2] + 0.5, color=[0.6, 0.2, 1.0],
             material="SmoothPlastic", Transparency=1, **DECOR)
    s_["attributes"] = {"SoundCue": cue, "Radius": radius, "Volume": volume, "Loop": loop}
    return s_


SFX["Yard"] += [sfx("SFX_Wind_Yard", (150, 12, 340), "wind_graveyard_loop", 90, 0.4),
                sfx("SFX_Gate_Creak", (150, 6, 378), "iron_gate_creak_random", 30, 0.5, False)]
SFX["Nave"] += [sfx("SFX_Organ_Drone", (160, 24, 296), "organ_drone_low_loop", 80, 0.35),
                sfx("SFX_Whisper_Altar", (155, 4, 184), "choir_whisper_loop", 30, 0.4)]
SFX["Cloister"] += [sfx("SFX_Well_Breath", (260, 6, 270), "deep_breathing_well_loop", 35, 0.45)]
SFX["Scriptorium"] += [sfx("SFX_Pages", (370, 4, 260), "pages_turning_random", 30, 0.35, False)]
SFX["Belfry"] += [sfx("SFX_Bell_Toll", (160, 36, 129), "bell_toll_distant_round_start", 400, 0.8, False),
                  sfx("SFX_Engine_Idle", (160, 4, 129), "engine_idle_after_power_loop", 40, 0.5)]
SFX["Ossuary"] += [sfx("SFX_Drips", (300, 10, 150), "water_drips_loop", 60, 0.4),
                   sfx("SFX_Bone_Rattle", (230, 3, 150), "bone_rattle_random", 25, 0.4, False)]
SFX["Sanctum"] += [sfx("SFX_Pit_Choir", (300, -6, 50), "reversed_choir_pit_loop", 70, 0.6),
                   sfx("SFX_Pit_Heartbeat", (300, -10, 50), "slow_heartbeat_loop", 45, 0.5)]

# ================================================================================================================
# 6. WRITE + COUNT
# ================================================================================================================
PART_CLASSES = {"Part", "MeshPart", "UnionOperation", "WedgePart", "TrussPart", "SpawnLocation"}
LIGHT_CLASSES = {"PointLight", "SpotLight", "SurfaceLight"}


def walk(node, acc):
    cls = node.get("className")
    if cls in PART_CLASSES:
        acc["parts"] += 1
    if cls in LIGHT_CLASSES:
        acc["lights"] += 1
        if node.get("properties", {}).get("Shadows"):
            acc["shadow"] += 1
    if cls in ("ParticleEmitter", "Fire"):
        acc["fx"] += 1
    for c in node.get("children", []):
        walk(c, acc)


def tree(bucket):
    return folder([folder(bucket[z], z) for z in ZONES if bucket[z]])


for fname, bucket in [("Geometry", GEO), ("Lights", LIT), ("Props", PROP), ("Sounds", SFX)]:
    write(f"{fname}.model.json", tree(bucket))

# Budget guard (plan section 12): fail loudly if a zone goes over its light / shadow budget.
LIGHT_BUDGET = {"Yard": (8, 2), "Nave": (10, 2), "Cloister": (10, 2), "Scriptorium": (8, 2), "Belfry": (8, 2),
                "Ossuary": (10, 1), "Sanctum": (8, 2), "Shared": (0, 0)}
stats = {z: defaultdict(int) for z in ZONES}
for bucket in (GEO, LIT, PROP, SFX):
    for z in ZONES:
        for n in bucket[z]:
            walk(n, stats[z])
for group in (zones, spawns, doors, slots, hazards, pending):
    for m in group:
        zid = m["attributes"].get("ZoneId") or m["attributes"].get("ZoneA")
        walk(m, stats[ZONE_OF[zid]])
for z in ps:
    walk(z, stats["Yard"])
for bid, zone, *_ in BARRICADES:
    stats[ZONE_OF[zone]]["parts"] += 8  # Frame + 6 boards + PlayerBlocker
total = defaultdict(int)
print(f"wrote {ROOT}")
print(f"  cost keys: doors {DOOR_KEY['D1'].rsplit('_', 1)[0]}_*, box {BOX_KEY}, forge {FORGE_KEY}, wall guns {WALL_KEY}")
print(f"  gum slots: {'InteractSlot (Kind gum, ' + GUM_KEY + ')' if GUM_TAGGED else 'UNTAGGED stubs in Markers/PendingSlots (schema has no gum kind yet)'}")
print(f"  {'zone':<12}{'parts':>6}{'lights':>8}{'shadow':>8}{'fx':>5}")
over = []
for z in ZONES:
    s = stats[z]
    for k in ("parts", "lights", "shadow", "fx"):
        total[k] += s[k]
    lb, sb = LIGHT_BUDGET[z]
    if s["lights"] > lb or s["shadow"] > sb:
        over.append(f"{z} {s['lights']}/{s['shadow']} > {lb}/{sb}")
    print(f"  {z:<12}{s['parts']:>6}{s['lights']:>8}{s['shadow']:>8}{s['fx']:>5}")
print(f"  {'TOTAL':<12}{total['parts']:>6}{total['lights']:>8}{total['shadow']:>8}{total['fx']:>5}")
if over:
    raise SystemExit("light budget exceeded: " + "; ".join(over))
