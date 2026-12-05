"""Zone-7 (internal id `chernobyl`) greybox generator.

Writes Rojo `.model.json` files under maps/chernobyl/map/ from the APPROVED paper plan (maps/chernobyl/plan.md, D-017).
Built: all seven zones of plan sections 5/6 — zone_checkpoint (start), zone_street, zone_admin (D-030 slice) plus
zone_pond, zone_turbine, zone_control (power) and zone_core (Blood Forge) — doors D1-D8, 11 barricades, 29 zombie
spawns, 16 interact slots, 5 hazards. Also writes the lighting (plan section 9) and the detail props (plan section 10).

Everything is in-house Roblox primitives (D-016). Coordinates are the plan's studs: X east, Z south, Y up, floor Y = 0.
Rotation matrices are rows (Rojo `orientation`); LookVector = -(third column); local +X = first column.
Geometry, Lights and Props are split into one sub-folder per zone so the part budget (plan section 12) can be counted.

Run:  python -I maps/chernobyl/tools/build_greybox.py   (from the repo root; overwrites maps/chernobyl/map/)
"""

import json
import math
import os
import shutil
from collections import defaultdict

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "map"))
if os.path.isdir(ROOT):
    shutil.rmtree(ROOT)  # generated output only: everything under map/ is rebuilt from this script

ZONES = ["Shared", "Checkpoint", "Street", "Admin", "Pond", "Turbine", "Control", "Core"]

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
    """Rotation about world Z (tilts a part sideways)."""
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return [[round(c, 6), round(-s, 6), 0], [round(s, 6), round(c, 6), 0], [0, 0, 1]]


def pitch(deg):
    """Rotation about world X."""
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return [[1, 0, 0], [0, round(c, 6), round(-s, 6)], [0, round(s, 6), round(c, 6)]]


# --- colours / materials -----------------------------------------------------------------------------------------
def rgb(r, g, b):
    return [round(r / 255, 4), round(g / 255, 4), round(b / 255, 4)]


CONCRETE = rgb(120, 124, 128)
CONCRETE_DARK = rgb(84, 88, 94)
ASPHALT = rgb(52, 54, 58)
BRICK = rgb(110, 92, 84)
METAL = rgb(92, 98, 104)
RUST = rgb(120, 78, 54)
RUST_DARK = rgb(88, 58, 42)
WOOD = rgb(140, 115, 90)
SEALED = rgb(60, 50, 46)
FENCE = rgb(100, 104, 100)
STEEL_BLUE = rgb(70, 84, 96)
PIPE_GREEN = rgb(72, 92, 78)
HAZARD_YELLOW = rgb(200, 180, 60)
RAD_GREEN = rgb(70, 255, 180)  # plan section 8: radiation cyan-green
REACTOR_CYAN = rgb(0, 220, 255)  # plan section 8: reactor cyan
ALARM_RED = rgb(255, 40, 30)  # plan section 8: alarm red
FIRE_ORANGE = rgb(255, 120, 30)  # plan section 8: fire orange
COLD = rgb(200, 215, 235)
WARM = rgb(255, 235, 200)  # plan section 8: interactable warm white
MOON = rgb(140, 160, 190)
CLUTTER = dict(CastShadow=False)
# Floor clutter <= 1.5 tall: no collision (2026-12-04 stuck pass). A zombie that steers straight at a player it can see
# (ZombieAIService direct steering, no jump) stalls against a 1.4-stud drum or sandbag and is despawned after 12 s;
# a 4-stud gap between two of them is wide enough for the pathfinder (agent radius 2) but not for a 1.18-scaled zombie
# (~4.7 across, D-032). Visual only until the architect agrees a "players-only" collision group (plan section 13c).
LOW = dict(CastShadow=False, CanCollide=False)


def part(name, pos, size, color=CONCRETE, material="Concrete", rot=None, **props):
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


GEO = defaultdict(list)
LIT = defaultdict(list)
PROP = defaultdict(list)

# ================================================================================================================
# 1. GEOMETRY (greybox)
# ================================================================================================================
# ground under the whole map + backdrop; zone floors sit on top (top of zone floors at Y 0)
GEO["Shared"].append(box("Ground", -20, 560, -1.05, -0.05, -60, 440, color=rgb(58, 60, 56), material="Ground"))

# --- zombie spawn pockets (behind each barricade, zombies only) ---
POCKET = dict(color=rgb(70, 72, 70), material="Concrete")


def pocket(name, x0, x1, z0, z1, open_side, h=12):
    """Walls + roof around a pocket; open_side (N/S/E/W) is the side that touches the barricade wall."""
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
# 1a. CHECKPOINT (start) — unchanged from the D-030 slice
# ---------------------------------------------------------------------------------------------------------------
g = GEO["Checkpoint"]
g.append(box("Floor_Checkpoint", 100, 260, -0.2, 0, 340, 400, color=CONCRETE, material="Concrete"))
FENCE_KW = dict(color=FENCE, material="DiamondPlate")
g += wall_z("Fence_Checkpoint_S", 400, 100, 260, 12, 2, **FENCE_KW)
g += wall_x("Fence_Checkpoint_W", 100, 340, 400, 12, 2, openings=[(360, 370, 8)], **FENCE_KW)  # BAR-G1
g += wall_x("Booth_Checkpoint_E", 260, 340, 400, 12, 2, openings=[(365, 375, 8)], **FENCE_KW)  # BAR-G2
g += wall_z("Fence_Street_S", 340, 160, 260, 12, 2, openings=[(205, 215, 12)], **FENCE_KW)  # D1 (debris)
g.append(box("GuardHut", 160, 180, 0, 12, 363, 377, color=rgb(132, 120, 98), material="Brick"))
g.append(box("GuardHut_Roof", 158, 182, 12, 13, 361, 379, color=RUST, material="CorrodedMetal"))
g += pocket("Pocket_G1", 82, 99, 352, 380, "E")
g += pocket("Pocket_G2", 261, 280, 358, 384, "W")

# ---------------------------------------------------------------------------------------------------------------
# 1b. STREET — D4 is now a real opening (was Sealed_D4 in the slice)
# ---------------------------------------------------------------------------------------------------------------
g = GEO["Street"]
g.append(box("Floor_Street", 160, 260, -0.2, 0, 180, 340, color=ASPHALT, material="Asphalt"))
FACADE = dict(color=BRICK, material="Brick")
g += wall_x("Facade_Street_E", 260, 180, 340, 24, 4, openings=[(225, 235, 12), (315, 325, 8)], **FACADE)  # D4, BAR-S1
g += wall_z("Facade_Street_N", 180, 160, 260, 24, 4, **FACADE)
g += wall_x("Facade_Street_W", 160, 180, 200, 24, 4, **FACADE)
# vehicle median block (>= 6 tall so nobody mantles it; dressed as wrecks in the detail pass)
g.append(box("Median_Core", 203, 217, 0, 7, 222, 298, color=rgb(70, 66, 60), material="CorrodedMetal", Transparency=1))
g.append(box("Median_Rubble", 204, 216, 0, 1.2, 223, 297, color=rgb(78, 74, 66), material="Slate"))
g += pocket("Pocket_S1", 262, 282, 304, 336, "W")

# ---------------------------------------------------------------------------------------------------------------
# 1c. ADMIN — D5 corridor is now built (was Sealed_D5 in the slice)
# ---------------------------------------------------------------------------------------------------------------
g = GEO["Admin"]
g.append(box("Floor_Admin", 60, 160, -0.2, 0, 200, 340, color=rgb(96, 92, 88), material="Slate"))
ADMIN = dict(color=CONCRETE_DARK, material="Concrete")
g += wall_x("Admin_W", 60, 200, 340, 18, 4, openings=[(245, 255, 8), (305, 315, 8)], **ADMIN)  # BAR-A1, BAR-A2
g += wall_z("Admin_N", 200, 60, 160, 18, 4, openings=[(105, 115, 12)], **ADMIN)  # D5 corridor mouth
g += wall_x("Admin_E", 160, 200, 340, 18, 4, openings=[(250, 260, 12)], **ADMIN)  # D3
g += wall_z("Admin_S", 340, 60, 160, 18, 4, openings=[(115, 125, 12)], **ADMIN)  # D2
g.append(box("Admin_Roof", 58, 162, 18, 19, 198, 342, color=CONCRETE_DARK, material="Concrete"))
g.append(box("Admin_Core", 96, 136, 0, 18, 240, 300, color=rgb(104, 100, 96), material="Concrete"))
g += wall_z("Records_S", 222, 60, 84, 18, 2, openings=[(70, 78, 10)], **ADMIN)
g += wall_x("Records_E", 84, 200, 222, 18, 2, **ADMIN)
# D5 service corridor: interior X 105-115, Z 182-198 (part of zone_admin, plan 5.3)
g.append(box("Floor_Corridor_D5", 103, 117, -0.2, 0, 178, 202, color=rgb(80, 80, 78), material="Concrete"))
g.append(box("Corridor_D5_W", 103, 105, 0, 14, 182, 198, **ADMIN))
g.append(box("Corridor_D5_E", 115, 117, 0, 14, 182, 198, **ADMIN))
g.append(box("Corridor_D5_Roof", 103, 117, 14, 15, 182, 198, **ADMIN))
g += pocket("Pocket_A1", 40, 58, 238, 266, "E")
g += pocket("Pocket_A2", 40, 58, 296, 322, "E")

# ---------------------------------------------------------------------------------------------------------------
# 1d. TURBINE HALL — X 40-260, Z 100-180, ceiling 40 (plan 5.5)
# ---------------------------------------------------------------------------------------------------------------
g = GEO["Turbine"]
HALL = dict(color=rgb(96, 100, 104), material="Concrete")
g.append(box("Floor_Turbine", 40, 260, -0.2, 0, 100, 180, color=rgb(88, 90, 92), material="Concrete"))
g += wall_x("Turbine_W", 40, 100, 180, 40, 4, openings=[(135, 145, 8)], **HALL)  # BAR-T1
g += wall_x("Turbine_E", 260, 100, 180, 40, 4, openings=[(135, 145, 12)], **HALL)  # D6
g += wall_z("Turbine_S", 180, 40, 160, 40, 4, openings=[(65, 75, 8), (105, 115, 12)], **HALL)  # BAR-T2, D5
g.append(box("Turbine_S_Upper", 158, 262, 24, 40, 178, 182, **HALL))  # above the street facade
g += wall_z("Turbine_N", 100, 40, 260, 40, 4, openings=[(70, 80, 12)], **HALL)  # D7; shared with control/core
# roof with three skylight strips (moon shafts, plan 5.5)
for i, (x0, x1) in enumerate([(38, 90), (102, 140), (152, 190), (202, 262)]):
    g.append(box(f"Turbine_Roof_{i}", x0, x1, 40, 41, 98, 182, **HALL))
for i, (x0, x1) in enumerate([(90, 102), (140, 152), (190, 202)]):
    g.append(box(f"Turbine_Skylight_{i}", x0, x1, 40.2, 40.8, 98, 182, color=rgb(150, 170, 190), material="Glass",
                 Transparency=0.6, CastShadow=False))
# turbine row = loop obstacle (140 x 40): solid plinth >= 6 tall + three casings
g.append(box("Turbine_Plinth", 80, 220, 0, 8, 122, 158, color=rgb(110, 112, 110), material="Concrete"))
for i, x in enumerate([100, 150, 200]):
    g.append(cyl(f"Turbine_Casing_{i}", [x, 21, 140], 36, 26, color=PIPE_GREEN, material="Metal"))
for i, x in enumerate([125, 175]):
    g.append(box(f"Turbine_Coupling_{i}", x - 7, x + 7, 8, 20, 130, 150, color=STEEL_BLUE, material="CorrodedMetal"))
g += pocket("Pocket_T1", 20, 38, 122, 158, "E")
g += pocket("Pocket_T2", 60, 80, 182, 198, "N")

# ---------------------------------------------------------------------------------------------------------------
# 1e. CONTROL ROOM — X 40-120, Z 20-100, ceiling 16 (plan 5.6)
# ---------------------------------------------------------------------------------------------------------------
g = GEO["Control"]
CTRL = dict(color=rgb(78, 82, 88), material="Concrete")
g.append(box("Floor_Control", 40, 120, -0.2, 0, 20, 100, color=rgb(70, 74, 72), material="Slate"))
g += wall_x("Control_W", 40, 20, 100, 16, 4, **CTRL)
g += wall_z("Control_N", 20, 40, 120, 16, 4, openings=[(75, 85, 8)], **CTRL)  # BAR-K1
g.append(box("Control_Roof", 38, 122, 16, 17, 18, 102, **CTRL))
# console island (30 x 12) = loop obstacle, >= 6 tall
g.append(box("Console_Island", 65, 95, 0, 7, 54, 66, color=rgb(64, 70, 74), material="Metal"))
g += pocket("Pocket_K1", 62, 98, 2, 18, "S")

# ---------------------------------------------------------------------------------------------------------------
# 1f. REACTOR CORE — X 120-260, Z 0-100, ceiling 50; shaft X 172-208, Z 24-76 (plan 5.7, revised)
# ---------------------------------------------------------------------------------------------------------------
g = GEO["Core"]
CORE = dict(color=rgb(90, 94, 98), material="Concrete")
GRATE = dict(color=rgb(84, 88, 90), material="DiamondPlate")
SX0, SX1, SZ0, SZ1 = 172, 208, 24, 76  # shaft (not walkable)
g.append(box("Floor_Core_W", 120, SX0, -0.2, 0, 0, 100, **GRATE))
g.append(box("Floor_Core_E", SX1, 260, -0.2, 0, 0, 100, **GRATE))
g.append(box("Floor_Core_N", SX0, SX1, -0.2, 0, 0, SZ0, **GRATE))
g.append(box("Floor_Core_S", SX0, SX1, -0.2, 0, SZ1, 100, **GRATE))
g += wall_x("Core_W", 120, 0, 100, 50, 4, openings=[(43, 57, 14)], **CORE)  # D8 (14 wide)
g += wall_z("Core_N", 0, 120, 260, 50, 4, openings=[(135, 145, 8)], **CORE)  # BAR-R2
g += wall_x("Core_E", 260, 0, 100, 50, 4, openings=[(35, 45, 8)], **CORE)  # BAR-R1
g.append(box("Core_S_Upper", 118, 262, 40, 50, 98, 102, **CORE))  # turbine north wall is 40 tall
g.append(box("Core_Roof", 118, 262, 50, 51, -2, 102, **CORE))
# shaft pit (16 deep) with glowing bottom
g.append(box("Shaft_Wall_N", SX0, SX1, -16, -0.2, SZ0 - 1, SZ0, color=rgb(60, 66, 70), material="Concrete"))
g.append(box("Shaft_Wall_S", SX0, SX1, -16, -0.2, SZ1, SZ1 + 1, color=rgb(60, 66, 70), material="Concrete"))
g.append(box("Shaft_Wall_W", SX0 - 1, SX0, -16, -0.2, SZ0, SZ1, color=rgb(60, 66, 70), material="Concrete"))
g.append(box("Shaft_Wall_E", SX1, SX1 + 1, -16, -0.2, SZ0, SZ1, color=rgb(60, 66, 70), material="Concrete"))
g.append(box("Shaft_Bottom", SX0, SX1, -17, -16, SZ0, SZ1, color=REACTOR_CYAN, material="Neon"))
# shaft fence, 7 tall (>= 6: nobody mantles it), translucent so the glow reads
SHAFT_FENCE = dict(color=rgb(70, 78, 82), material="DiamondPlate", Transparency=0.45)
g.append(box("ShaftFence_N", SX0 - 2.5, SX1 + 2.5, 0, 7, SZ0 - 2.5, SZ0 - 1.5, **SHAFT_FENCE))
g.append(box("ShaftFence_S", SX0 - 2.5, SX1 + 2.5, 0, 7, SZ1 + 1.5, SZ1 + 2.5, **SHAFT_FENCE))
g.append(box("ShaftFence_W", SX0 - 2.5, SX0 - 1.5, 0, 7, SZ0 - 1.5, SZ1 + 1.5, **SHAFT_FENCE))
g.append(box("ShaftFence_E", SX1 + 1.5, SX1 + 2.5, 0, 7, SZ0 - 1.5, SZ1 + 1.5, **SHAFT_FENCE))
g += pocket("Pocket_R1", 262, 282, 24, 56, "W")
g += pocket("Pocket_R2", 126, 154, -18, -2, "S")

# ---------------------------------------------------------------------------------------------------------------
# 1g. COOLING POND — X 260-420, Z 80-300; water X 300-380, Z 120-260 (plan 5.4)
# ---------------------------------------------------------------------------------------------------------------
g = GEO["Pond"]
BANK = dict(color=rgb(104, 108, 104), material="Concrete")
WX0, WX1, WZ0, WZ1 = 300, 380, 120, 260
g.append(box("Bank_W", 262, WX0, -0.2, 0, 80, 300, **BANK))
g.append(box("Bank_E", WX1, 420, -0.2, 0, 80, 300, **BANK))
g.append(box("Bank_N", WX0, WX1, -0.2, 0, 80, WZ0, **BANK))
g.append(box("Bank_S", WX0, WX1, -0.2, 0, WZ1, 300, **BANK))
for nm, args in [("N", (WX0, WX1, -6, -0.2, WZ0, WZ0 + 1)), ("S", (WX0, WX1, -6, -0.2, WZ1 - 1, WZ1)),
                 ("W", (WX0, WX0 + 1, -6, -0.2, WZ0, WZ1)), ("E", (WX1 - 1, WX1, -6, -0.2, WZ0, WZ1))]:
    g.append(box(f"PondEdge_{nm}", *args, color=rgb(80, 84, 80), material="Slate"))
g.append(box("PondBed", WX0, WX1, -7, -6, WZ0, WZ1, color=rgb(40, 46, 40), material="Mud"))
g.append(box("PondWater", WX0 + 1, WX1 - 1, -3.2, -2.8, WZ0 + 1, WZ1 - 1, color=rgb(40, 66, 62), material="Glass",
             Transparency=0.25, Reflectance=0.15, CanCollide=False, CastShadow=False))
# invisible blocker along the water edge (14 tall) so nobody steps over the low rail into the pond
BLOCK = dict(color=[0.5, 0.5, 0.5], material="SmoothPlastic", Transparency=1, CastShadow=False, CanQuery=False)
g.append(box("PondBlocker_N", WX0 - 0.5, WX1 + 0.5, 0, 14, WZ0 - 0.5, WZ0 + 0.5, **BLOCK))
g.append(box("PondBlocker_S", WX0 - 0.5, WX1 + 0.5, 0, 14, WZ1 - 0.5, WZ1 + 0.5, **BLOCK))
g.append(box("PondBlocker_W", WX0 - 0.5, WX0 + 0.5, 0, 14, WZ0, WZ1, **BLOCK))
g.append(box("PondBlocker_E", WX1 - 0.5, WX1 + 0.5, 0, 14, WZ0, WZ1, **BLOCK))
# perimeter fences (12 tall); the west side is the street facade / turbine / core walls
g += wall_z("Fence_Pond_N", 80, 262, 420, 12, 2, openings=[(335, 345, 8)], **FENCE_KW)  # BAR-P1 (pump house)
g += wall_x("Fence_Pond_E", 420, 80, 300, 12, 2, openings=[(195, 205, 12)], **FENCE_KW)  # east breach (ZS-P5, open)
g += wall_z("Fence_Pond_S", 300, 262, 422, 12, 2, **FENCE_KW)
# pump house = BAR-P1 spawn pocket (zombies only), 14 tall with a pitched roof
g += pocket("PumpHouse", 320, 360, 62, 79, "S", h=14)
g.append(part("PumpHouse_RoofPitch", [340, 16.5, 70.5], [44, 1, 14], color=RUST, material="CorrodedMetal", rot=pitch(-12)))
g += pocket("Pocket_P5", 421, 440, 185, 215, "W")

# ---------------------------------------------------------------------------------------------------------------
# 1h. WINDOW POCKET FUNNELS (2026-12-04 stuck pass, plan section 13c)
# A window zombie whose scripted entry times out falls back to chase, but no path leads out of a pocket (the
# barricade's PathfindingModifier costs math.huge), so it steers straight at the player and slides along the walls.
# In a square pocket it ends in a corner beside the window and is despawned after 12 s. Two angled walls from the
# window jambs to the back of the pocket turn every corner into a slope that slides the body into the opening.
# ---------------------------------------------------------------------------------------------------------------
# bid: (zone, wall centre x, z, inside side, wall thickness, pocket interior (x0, x1, z0, z1), pocket height, bucket)
WINDOWS = {
    "BAR-G1": ("zone_checkpoint", 100, 365, "E", 2, (82, 99, 352, 380), 12, "Checkpoint"),
    "BAR-G2": ("zone_checkpoint", 260, 370, "W", 2, (261, 280, 358, 384), 12, "Checkpoint"),
    "BAR-S1": ("zone_street", 260, 320, "W", 4, (262, 282, 304, 336), 12, "Street"),
    "BAR-A1": ("zone_admin", 60, 250, "E", 4, (40, 58, 238, 266), 12, "Admin"),
    "BAR-A2": ("zone_admin", 60, 310, "E", 4, (40, 58, 296, 322), 12, "Admin"),
    "BAR-P1": ("zone_pond", 340, 80, "S", 2, (320, 360, 62, 79), 14, "Pond"),
    "BAR-T1": ("zone_turbine", 40, 140, "E", 4, (20, 38, 122, 158), 12, "Turbine"),
    "BAR-T2": ("zone_turbine", 70, 180, "N", 4, (60, 80, 182, 198), 12, "Turbine"),
    "BAR-K1": ("zone_control", 80, 20, "S", 4, (62, 98, 2, 18), 12, "Control"),
    "BAR-R1": ("zone_core", 260, 40, "W", 4, (262, 282, 24, 56), 12, "Core"),
    "BAR-R2": ("zone_core", 140, 0, "S", 4, (126, 154, -18, -2), 12, "Core"),
}
INSIDE_VEC = {"E": (1, 0), "W": (-1, 0), "S": (0, 1), "N": (0, -1)}
SPAWN_FACING = {"E": LOOK_E, "W": LOOK_W, "S": FLIP, "N": IDENT}
FUNNEL_SLOPE = 7 / 15  # sideways per stud of depth (~25 degrees off the wall normal); keeps attack spots 2.6+ clear
WINDOW_HALF = 5  # every window opening is 10 wide


def _window_frame(bid):
    _zone, cx, cz, ins, t, box_, h, _bucket = WINDOWS[bid]
    dx, dz = INSIDE_VEC[ins]
    lx, lz = (0, 1) if dx else (1, 0)
    return cx - dx * t / 2, cz - dz * t / 2, -dx, -dz, lx, lz, box_, h  # outer face centre, outward, lateral


def funnel_parts(bid):
    fx, fz, ox, oz, lx, lz, (x0, x1, z0, z1), h = _window_frame(bid)
    out = []
    for k, sg in enumerate((1, -1)):
        jx, jz = fx + lx * sg * WINDOW_HALF, fz + lz * sg * WINDOW_HALF  # jamb corner on the pocket side
        ux, uz = ox + lx * sg * FUNNEL_SLOPE, oz + lz * sg * FUNNEL_SLOPE
        n = math.hypot(ux, uz)
        ux, uz = ux / n, uz / n
        exits = []
        for u, j, lo, hi in ((ux, jx, x0, x1), (uz, jz, z0, z1)):
            if u > 1e-9:
                exits.append((hi - j) / u)
            elif u < -1e-9:
                exits.append((lo - j) / u)
        length = min(exits) + 1.0  # bury the end in the pocket wall
        nx_, nz_ = -uz, ux  # normal pointing away from the window centre line
        if nx_ * lx * sg + nz_ * lz * sg < 0:
            nx_, nz_ = uz, -ux
        th = 1.0
        out.append(part(f"Funnel_{bid}_{k + 1}", [jx + ux * length / 2 + nx_ * th / 2, h / 2, jz + uz * length / 2 + nz_ * th / 2],
                        [length, h, th], rot=yaw(math.degrees(math.atan2(-uz, ux))), **POCKET))
    return out


def window_spawn(bid, k, n, depth=10, spread=3.5):
    """k-th of n spawns behind a window: on the window axis, `depth` studs behind the outer face, +-spread sideways."""
    fx, fz, ox, oz, lx, lz, _box, _h = _window_frame(bid)
    side = 0 if n == 1 else (-spread if k == 0 else spread)
    return fx + ox * depth + lx * side, fz + oz * depth + lz * side, SPAWN_FACING[WINDOWS[bid][3]]


for _bid, _w in WINDOWS.items():
    GEO[_w[7]] += funnel_parts(_bid)

# ================================================================================================================
# 2. MARKERS (map-markers.md + D-027)
# ================================================================================================================
MARK = dict(material="SmoothPlastic", CanCollide=False, CanTouch=False, CanQuery=False, CastShadow=False, Transparency=0.7)


def marker(name, pos, size, color, tag, attrs, rot=None):
    m = part(name, pos, size, color=color, rot=rot, **MARK)
    m["properties"]["Tags"] = [tag]
    m["attributes"] = attrs
    return m


ZONE_BLUE = [0.0, 0.4, 1.0]
# EnableFlag = comma list of every door flag that opens into the zone (D-027 answer 1)
zones = [
    marker("zone_checkpoint_V1", [180, 10, 370], [160, 20, 60], ZONE_BLUE, "Zone",
           {"ZoneId": "zone_checkpoint", "IsStartZone": True, "EnableFlag": ""}),
    marker("zone_street_V1", [210, 15, 260], [100, 30, 160], ZONE_BLUE, "Zone",
           {"ZoneId": "zone_street", "IsStartZone": False, "EnableFlag": "chb_d1_open,chb_d3_open,chb_d4_open"}),
    marker("zone_admin_V1", [110, 9, 270], [100, 18, 140], ZONE_BLUE, "Zone",
           {"ZoneId": "zone_admin", "IsStartZone": False, "EnableFlag": "chb_d2_open,chb_d3_open,chb_d5_open"}),
    marker("zone_admin_V2", [110, 7, 190], [10, 14, 20], ZONE_BLUE, "Zone",
           {"ZoneId": "zone_admin", "IsStartZone": False, "EnableFlag": "chb_d2_open,chb_d3_open,chb_d5_open"}),
    marker("zone_pond_V1", [340, 15, 190], [160, 30, 220], ZONE_BLUE, "Zone",
           {"ZoneId": "zone_pond", "IsStartZone": False, "EnableFlag": "chb_d4_open,chb_d6_open"}),
    marker("zone_turbine_V1", [150, 20, 140], [220, 40, 80], ZONE_BLUE, "Zone",
           {"ZoneId": "zone_turbine", "IsStartZone": False, "EnableFlag": "chb_d5_open,chb_d6_open,chb_d7_open"}),
    marker("zone_control_V1", [80, 8, 60], [80, 16, 80], ZONE_BLUE, "Zone",
           {"ZoneId": "zone_control", "IsStartZone": False, "EnableFlag": "chb_d7_open,chb_d8_open"}),
    marker("zone_core_V1", [190, 25, 50], [140, 50, 100], ZONE_BLUE, "Zone",
           {"ZoneId": "zone_core", "IsStartZone": False, "EnableFlag": "chb_d8_open"}),
]
write("Markers/Zones.model.json", folder(zones))

RED = [1.0, 0.15, 0.15]
# window spawns sit on the window axis 10 studs behind it (inside the funnel), see window_spawn
spawn_defs = [
    # id, zone, kind, barricade, x, z, facing
    ("ZS-G1", "zone_checkpoint", "window", "BAR-G1", *window_spawn("BAR-G1", 0, 1)),
    # ZS-G2 moved from BAR-G1 to BAR-G2 (2026-12-04 onboarding): half of the start-zone spawns now come through the
    # window the player sees from the spawn, so the first repair is learned there
    ("ZS-G2", "zone_checkpoint", "window", "BAR-G2", *window_spawn("BAR-G2", 0, 2)),
    ("ZS-G3", "zone_checkpoint", "window", "BAR-G2", *window_spawn("BAR-G2", 1, 2)),
    ("ZS-G4", "zone_checkpoint", "riser", None, 125, 385, IDENT),
    ("ZS-S1", "zone_street", "window", "BAR-S1", *window_spawn("BAR-S1", 0, 2)),
    ("ZS-S2", "zone_street", "window", "BAR-S1", *window_spawn("BAR-S1", 1, 2)),
    ("ZS-S3", "zone_street", "riser", None, 180, 230, IDENT),
    ("ZS-S4", "zone_street", "riser", None, 250, 220, IDENT),
    ("ZS-A1", "zone_admin", "window", "BAR-A1", *window_spawn("BAR-A1", 0, 2)),
    ("ZS-A2", "zone_admin", "window", "BAR-A1", *window_spawn("BAR-A1", 1, 2)),
    ("ZS-A3", "zone_admin", "window", "BAR-A2", *window_spawn("BAR-A2", 0, 1)),
    ("ZS-A4", "zone_admin", "riser", None, 120, 215, IDENT),
    ("ZS-P1", "zone_pond", "window", "BAR-P1", *window_spawn("BAR-P1", 0, 2)),
    ("ZS-P2", "zone_pond", "window", "BAR-P1", *window_spawn("BAR-P1", 1, 2)),
    ("ZS-P3", "zone_pond", "riser", None, 285, 270, IDENT),
    ("ZS-P4", "zone_pond", "riser", None, 400, 110, LOOK_W),
    ("ZS-P5", "zone_pond", "open", None, 432, 200, LOOK_W),
    ("ZS-T1", "zone_turbine", "window", "BAR-T1", *window_spawn("BAR-T1", 0, 2)),
    ("ZS-T2", "zone_turbine", "window", "BAR-T1", *window_spawn("BAR-T1", 1, 2)),
    ("ZS-T3", "zone_turbine", "window", "BAR-T2", *window_spawn("BAR-T2", 0, 1)),
    ("ZS-T4", "zone_turbine", "riser", None, 160, 110, FLIP),
    ("ZS-K1", "zone_control", "window", "BAR-K1", *window_spawn("BAR-K1", 0, 2)),
    ("ZS-K2", "zone_control", "window", "BAR-K1", *window_spawn("BAR-K1", 1, 2)),
    ("ZS-K3", "zone_control", "riser", None, 50, 90, IDENT),
    ("ZS-R1", "zone_core", "window", "BAR-R1", *window_spawn("BAR-R1", 0, 2)),
    ("ZS-R2", "zone_core", "window", "BAR-R1", *window_spawn("BAR-R1", 1, 2)),
    ("ZS-R3", "zone_core", "window", "BAR-R2", *window_spawn("BAR-R2", 0, 1)),
    ("ZS-R4", "zone_core", "riser", None, 128, 72, LOOK_E),
    ("ZS-R5", "zone_core", "riser", None, 245, 85, LOOK_W),
]
spawns = []
for sid, zone, kind, bar, x, z, rot in spawn_defs:
    attrs = {"SpawnId": sid, "ZoneId": zone, "Kind": kind}
    if bar:
        attrs["BarricadeId"] = bar
    spawns.append(marker(sid, [x, 0.5, z], [2, 1, 2], RED, "ZombieSpawn", attrs, rot))
write("Markers/ZombieSpawns.model.json", folder(spawns))

GREEN = [0.1, 0.8, 0.2]
# Onboarding (2026-12-04, research/game-design/onboarding-first-five-minutes.md): every player spawn looks at the middle
# between the D1 debris (left) and the BAR-G2 window (right), so the first screen holds the first door + sign, the first
# wall gun WB-G1 under a warm light (between them, on the north fence) and the window where round-1 zombies climb in.
# The two ends are at most ~39 degrees off centre: inside a 70-degree vertical FOV (about +-51 degrees across at 16:9).
# PS-4 moved beside the row so it does not stand in front of PS-2.
D1_POINT, BAR_G2_POINT = (210, 340), (260, 370)


def spawn_view(x, z):
    def bearing(px, pz):  # degrees east of north
        return math.degrees(math.atan2(px - x, -(pz - z)))
    return yaw(-round((bearing(*D1_POINT) + bearing(*BAR_G2_POINT)) / 2, 1))


SPAWN_VIEW = spawn_view(232, 386)
ps = [
    marker(f"PS-{i}", [x, 0.5, z], [2, 1, 2], GREEN, "PlayerSpawn", {"SpawnId": f"PS-{i}", "ZoneId": "zone_checkpoint", "Order": i},
           rot=spawn_view(x, z))
    for i, (x, z) in enumerate([(220, 390), (232, 390), (244, 390), (208, 390)], start=1)
]
write("Markers/PlayerSpawns.model.json", folder(ps))

DOOR_GREY = rgb(80, 86, 92)
DEBRIS = rgb(96, 84, 72)
# doors are the visible blocking parts themselves; child parts hide with them (InteractionService.collectParts)
door_defs = [
    ("D1", "debris", "zone_checkpoint", "zone_street", "", [210, 6, 340], [10, 12, 3], DEBRIS, "Slate"),
    ("D2", "door", "zone_checkpoint", "zone_admin", "", [120, 6, 340], [10, 12, 4.5], DOOR_GREY, "DiamondPlate"),
    ("D3", "door", "zone_street", "zone_admin", "", [160, 6, 255], [4.5, 12, 10], DOOR_GREY, "DiamondPlate"),
    ("D4", "door", "zone_street", "zone_pond", "", [260, 6, 230], [4.5, 12, 10], FENCE, "DiamondPlate"),
    ("D5", "door", "zone_admin", "zone_turbine", "", [110, 6, 180], [10, 12, 4.5], DOOR_GREY, "DiamondPlate"),
    ("D6", "debris", "zone_pond", "zone_turbine", "", [260, 6, 140], [4.5, 12, 10], RUST_DARK, "CorrodedMetal"),
    ("D7", "door", "zone_turbine", "zone_control", "", [75, 6, 100], [10, 12, 4.5], STEEL_BLUE, "DiamondPlate"),
    ("D8", "door", "zone_control", "zone_core", "power_on", [120, 7, 50], [4.5, 14, 14], rgb(110, 40, 36), "DiamondPlate"),
]
doors = []
for did, kind, za, zb, req, pos, size, color, mat in door_defs:
    d = part(did, pos, size, color=color, material=mat)
    d["properties"]["Tags"] = ["Door"]
    flag = f"chb_{did.lower()}_open"
    d["attributes"] = {"DoorId": did, "Kind": kind, "ZoneA": za, "ZoneB": zb, "Flag": flag, "OneWay": False,
                       "CostKey": f"DOOR_COST_CHB_{did}"}
    if req:
        d["attributes"]["RequiresFlag"] = req
    doors.append(d)
# door dressing (children hide/unhide with the door, so they never block the opening once bought)
doors[5]["children"] = [  # D6 collapsed pipe rack
    cyl("FallenPipe_1", [260, 3, 140], 12, 2.2, axis="Z", color=RUST, material="CorrodedMetal"),
]
doors[5]["children"].append(part("FallenRack", [260, 8, 138], [3, 0.6, 12], color=METAL, material="CorrodedMetal", rot=roll(20)))
doors[0]["children"] = [  # D1 debris (onboarding 2026-12-04): read as "a pile you clear", not a wall
    part("D1_Chunk_1", [207.5, 1.5, 342.2], [4, 3, 2.5], color=rgb(110, 104, 96), material="Slate", rot=yaw(12), CanCollide=False),
    part("D1_Chunk_2", [213, 1, 342], [3, 2, 2], color=rgb(96, 90, 84), material="Slate", rot=yaw(-20), CanCollide=False),
    part("D1_Plank_1", [209, 5, 342.1], [0.4, 9, 1.2], color=WOOD, material="WoodPlanks", rot=roll(28), CanCollide=False),
    part("D1_Plank_2", [212.5, 4.5, 342.3], [0.4, 8, 1.2], color=WOOD, material="WoodPlanks", rot=roll(-35), CanCollide=False),
    box("D1_Stripe", 205, 215, 11.3, 12, 341.5, 341.8, color=HAZARD_YELLOW, material="SmoothPlastic", CanCollide=False),
]
doors[7]["children"] = [  # D8 blast door: alarm-red frame stripes (plan section 8)
    box("D8_Stripe_Top", 117.6, 122.4, 13.4, 14, 43, 57, color=ALARM_RED, material="Neon", CanCollide=False),
    box("D8_Seam", 117.6, 122.4, 0, 14, 49.8, 50.2, color=rgb(40, 30, 30), material="Metal", CanCollide=False),
]
write("Markers/Doors.model.json", folder(doors))

YELLOW = [1.0, 0.85, 0.0]
slot_defs = [
    # onboarding: on the north fence straight ahead of the spawn (was the guard hut's south wall, out of view)
    ("WB-G1", "zone_checkpoint", "wallbuy", "harrow_smg", "WALLBUY_COST_CHB_G1", [236, 4, 341.5], [5, 4, 1], FLIP),
    ("WB-S1", "zone_street", "wallbuy", "bastion_ar", "WALLBUY_COST_CHB_S1", [257.5, 4, 290], [5, 4, 1], LOOK_W),
    ("WB-A1", "zone_admin", "wallbuy", "warden_dmr", "WALLBUY_COST_CHB_A1", [80, 4, 337.5], [5, 4, 1], IDENT),
    ("WB-P1", "zone_pond", "wallbuy", "gravel_12", "WALLBUY_COST_CHB_P1", [310, 4, 81.5], [5, 4, 1], FLIP),
    ("WB-T1", "zone_turbine", "wallbuy", "bulwark_lmg", "WALLBUY_COST_CHB_T1", [42.5, 4, 115], [5, 4, 1], LOOK_E),
    ("WB-K1", "zone_control", "wallbuy", "thresher_rx", "WALLBUY_COST_CHB_K1", [95, 4, 97.5], [5, 4, 1], IDENT),
    ("PK-1", "zone_checkpoint", "perk", "perk_revive", "PERK_COST_REVIVE", [195, 3.5, 397], [4, 7, 3], IDENT),
    ("PK-2", "zone_street", "perk", "perk_reload", "PERK_COST_RELOAD", [256.5, 3.5, 270], [4, 7, 3], LOOK_W),
    ("PK-3", "zone_admin", "perk", "perk_firerate", "PERK_COST_FIRERATE", [150, 3.5, 203.5], [4, 7, 3], FLIP),
    ("PK-4", "zone_turbine", "perk", "perk_health", "PERK_COST_HEALTH", [130, 3.5, 176.5], [4, 7, 3], IDENT),
    # 2026-12-05 gap step 9: stamina + third-gun perks, beside the existing machines (spots checked free of geometry)
    ("PK-5", "zone_turbine", "perk", "perk_stamina", "PERK_COST_STAMINA", [136, 3.5, 176.5], [4, 7, 3], IDENT),
    ("PK-6", "zone_admin", "perk", "perk_thirdgun", "PERK_COST_THIRDGUN", [144, 3.5, 203.5], [4, 7, 3], FLIP),
    # D-087 (2026-12-05): Static Coil, Black Silk, Bone Dice — beside existing machines on the same walls
    ("PK-7", "zone_turbine", "perk", "perk_shock", "PERK_COST_SHOCK", [142, 3.5, 176.5], [4, 7, 3], IDENT),
    ("PK-8", "zone_admin", "perk", "perk_silk", "PERK_COST_SILK", [138, 3.5, 203.5], [4, 7, 3], FLIP),
    ("PK-9", "zone_street", "perk", "perk_random", "PERK_COST_RANDOM", [256.5, 3.5, 276], [4, 7, 3], LOOK_W),
    ("BOX-1", "zone_street", "box", None, "BOX_COST_CHB", [166, 1.5, 300], [3, 3, 6], LOOK_E),
    ("BOX-2", "zone_admin", "box", None, "BOX_COST_CHB", [140, 1.5, 214], [6, 3, 3], FLIP),
    ("BOX-3", "zone_pond", "box", None, "BOX_COST_CHB", [417, 1.5, 160], [6, 3, 3], LOOK_W),
    ("BOX-4", "zone_turbine", "box", None, "BOX_COST_CHB", [200, 1.5, 103.5], [6, 3, 3], FLIP),
    ("PWR-1", "zone_control", "power", None, "POWER_COST", [105, 4, 22.5], [3, 5, 1], FLIP),
    ("FORGE-1", "zone_core", "upgrade", None, "UPGRADE_COST_CHB", [140, 2.5, 96], [6, 5, 4], IDENT),
    # 2026-12-05 gap steps 13/14/23: trap, shield parts + bench, knife upgrade (spots checked free of geometry)
    ("TR-1", "zone_street", "trap", None, "TRAP_COST", [190, 4, 300], [10, 8, 10], IDENT),
    ("SP-1", "zone_checkpoint", "part", "shield_part_1", "SHIELD_PART_COST", [200, 1, 370], [2, 2, 2], IDENT),
    ("SP-2", "zone_admin", "part", "shield_part_2", "SHIELD_PART_COST", [90, 1, 230], [2, 2, 2], IDENT),
    ("SP-3", "zone_pond", "part", "shield_part_3", "SHIELD_PART_COST", [340, 1, 190], [2, 2, 2], IDENT),
    ("BENCH-1", "zone_checkpoint", "bench", None, "SHIELD_PART_COST", [180, 2, 350], [5, 4, 3], IDENT),
    ("MB-1", "zone_admin", "meleebuy", None, "MELEE_UPGRADE_COST", [88, 4, 337.5], [5, 4, 1], IDENT),
    ("MINE-1", "zone_admin", "minebuy", None, "MINE_COST", [95, 4, 337.5], [5, 4, 1], IDENT),  # D-091
]
slots = []
for sid, zone, kind, item, key, pos, size, rot in slot_defs:
    attrs = {"SlotId": sid, "ZoneId": zone, "Kind": kind, "CostKey": key}
    if item:
        attrs["ItemId"] = item
    slots.append(marker(sid, pos, size, YELLOW, "InteractSlot", attrs, rot))
write("Markers/InteractSlots.model.json", folder(slots))

HZ_GREEN = [0.27, 1.0, 0.7]
HZ_ORANGE = [1.0, 0.47, 0.12]
hazards = [
    marker("HZ-R1", [233, 4, 198], [16, 8, 16], HZ_GREEN, "Hazard", {"HazardId": "HZ-R1", "Kind": "radiation", "ZoneId": "zone_street"}),
    marker("HZ-F1", [72, 4, 211], [20, 8, 18], HZ_ORANGE, "Hazard", {"HazardId": "HZ-F1", "Kind": "fire", "ZoneId": "zone_admin"}),
    # pond south-east bank corner, 24 x 20; safe lanes 16 (east bank) and 20 (south bank) stay open
    marker("HZ-R2", [408, 4, 290], [24, 8, 20], HZ_GREEN, "Hazard", {"HazardId": "HZ-R2", "Kind": "radiation", "ZoneId": "zone_pond"}),
    # oil fire strip along the east end of the turbine row, 8 x 30; east lane keeps 32 clear
    marker("HZ-F2", [224, 4, 140], [8, 8, 30], HZ_ORANGE, "Hazard", {"HazardId": "HZ-F2", "Kind": "fire", "ZoneId": "zone_turbine"}),
    # one block around the shaft = a ~4-stud strip outside the fence (the inside is the pit); ring lanes stay >= 18
    marker("HZ-R3", [190, 4, 50], [48, 8, 64], HZ_GREEN, "Hazard", {"HazardId": "HZ-R3", "Kind": "radiation", "ZoneId": "zone_core"}),
]
write("Markers/Hazards.model.json", folder(hazards))

# inside direction -> (rotation whose local +X points inside, world unit vector of local +X)
INSIDE = {"E": (IDENT, (1, 0)), "W": (FLIP, (-1, 0)), "S": (LOOK_E, (0, 1)), "N": (LOOK_W, (0, -1))}


def barricade(bid, zone, cx, cz, inside):
    """Same parts and local layout as the test arena BAR-1: inside = local +X."""
    rot, (dx, dz) = INSIDE[inside]
    frame_id = bid.lower().replace("-", "_") + "_frame"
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
        children.append(part(f"Board{i}", [cx - dx * 1.5 if dx else cx, y, cz - dz * 1.5 if dz else cz], [0.4, 0.8, 11], color=rgb(140, 115, 90),
                             material="WoodPlanks", rot=rot, CanCollide=False))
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
    # One folder per barricade like the test arena (init.meta.json + one file per child): Rojo resolves the
    # Rojo_Target_PrimaryPart reference in this layout (checked in the built place; the single-file form did not).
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
        "CFrame": {"CFrame": {"position": [232, 0.1, 386], "orientation": SPAWN_VIEW}},
    },
})

# ================================================================================================================
# 3. LIGHTS (plan section 9.2 budgets: lights / shadowed per zone)
# ================================================================================================================


def lamp(name, pos, size, color, light_class, props, glow=True, shape=None):
    extra = {"Shape": shape} if shape else {}
    p = part(name, pos, size, color=color, material="Neon" if glow else "Metal",
             CanCollide=False, CanQuery=False, CanTouch=False, CastShadow=False, **extra)
    p["children"] = [{"name": light_class, "className": light_class, "properties": props}]
    return p


def point(brightness, rng, color, shadows=False):
    return {"Brightness": brightness, "Range": rng, "Color": color, "Shadows": shadows}


def steam(rate=8, color=rgb(200, 205, 210), up=6):
    """Built-in ParticleEmitter with the default texture (no asset id)."""
    return {"name": "Steam", "className": "ParticleEmitter", "properties": {
        "Rate": rate, "LightEmission": 0.05, "Drag": 1.5,
        "Color": {"ColorSequence": {"keypoints": [{"time": 0, "color": color}, {"time": 1, "color": color}]}},
        "Size": {"NumberSequence": {"keypoints": [{"time": 0, "value": 1, "envelope": 0},
                                                  {"time": 1, "value": 6, "envelope": 0}]}},
        "Transparency": {"NumberSequence": {"keypoints": [{"time": 0, "value": 0.55, "envelope": 0},
                                                          {"time": 1, "value": 1, "envelope": 0}]}},
        "Speed": {"NumberRange": [up * 0.6, up]}, "Lifetime": {"NumberRange": [2, 3.5]},
        "Acceleration": [0, 1.5, 0], "SpreadAngle": [12, 12], "RotSpeed": {"NumberRange": [-20, 20]}}}


def fire(size=8, heat=10):
    return {"name": "Fire", "className": "Fire", "properties": {"Size": size, "Heat": heat,
                                                                 "Color": FIRE_ORANGE, "SecondaryColor": rgb(255, 60, 20)}}


def glow_particles(color, rate=6, speed=(0.5, 1.5)):
    return {"name": "Glow", "className": "ParticleEmitter", "properties": {
        "Rate": rate, "LightEmission": 0.6,
        "Color": {"ColorSequence": {"keypoints": [{"time": 0, "color": color}, {"time": 1, "color": color}]}},
        "Speed": {"NumberRange": list(speed)}, "Lifetime": {"NumberRange": [2, 4]}}}


# --- checkpoint: 2 floodlights on poles (shadowed), 1 warm hut lamp (D-030) ---
l = LIT["Checkpoint"]
for i, (x, z) in enumerate([(112, 348), (250, 392)], start=1):
    l.append(box(f"Flood_Pole_{i}", x - 0.4, x + 0.4, 0, 16, z - 0.4, z + 0.4, color=METAL, material="Metal"))
    l.append(lamp(f"Flood_{i}", [x, 16.5, z], [2.5, 1.2, 1.5], COLD, "SpotLight",
                  {"Brightness": 3, "Range": 60, "Angle": 70, "Face": "Bottom", "Color": COLD, "Shadows": True}))
# onboarding (2026-12-04): the hut lamp lit WB-G1's old spot; it now marks the first door (D1, warm = buyable) and a
# second warm lamp marks the first window to repair (BAR-G2). Checkpoint stays at 6 lights / 2 shadowed.
l.append(lamp("Door_Lamp_D1", [210, 13.2, 342], [3, 0.4, 0.6], WARM, "PointLight", point(1.4, 20, WARM)))
l.append(lamp("Window_Lamp_BAR-G2", [258.6, 9.6, 370], [0.6, 0.4, 3], WARM, "PointLight", point(1.2, 16, WARM)))
# --- street: 3 lamps, green leak glow at HZ-R1 ---
l = LIT["Street"]
for i, (x, z) in enumerate([(166, 220), (254, 260), (166, 320)], start=1):
    l.append(box(f"StreetLamp_Pole_{i}", x - 0.3, x + 0.3, 0, 14, z - 0.3, z + 0.3, color=METAL, material="Metal"))
    l.append(lamp(f"StreetLamp_{i}", [x, 14.3, z], [1.6, 0.6, 1.6], rgb(230, 225, 200), "SpotLight",
                  {"Brightness": 2, "Range": 40, "Angle": 80, "Face": "Bottom", "Color": rgb(230, 225, 200),
                   "Shadows": i in (1, 2)}))  # lamp 1 shadowed since 2026-12-04 (budget 8 / 2)
l.append(lamp("Leak_Glow_HZR1", [233, 1.2, 198], [1.5, 1.5, 1.5], RAD_GREEN, "PointLight", point(2, 22, RAD_GREEN)))
# --- admin: ceiling panels (half dead), fire light HZ-F1, exit sign glow ---
l = LIT["Admin"]
for i, (x, z, alive) in enumerate([(78, 230, True), (148, 230, False), (78, 320, True), (148, 320, True),
                                   (116, 220, True), (116, 320, False)], start=1):
    if not alive:  # dead panel: no light instance (does not count against the budget)
        l.append(part(f"Ceiling_{i}", [x, 17.8, z], [4, 0.3, 2], color=rgb(60, 62, 64), material="Metal",
                      CanCollide=False, CanQuery=False, CanTouch=False, CastShadow=False))
        continue
    l.append(lamp(f"Ceiling_{i}", [x, 17.8, z], [4, 0.3, 2], rgb(220, 230, 235), "SurfaceLight",
                  {"Brightness": 1.4, "Range": 22, "Face": "Bottom", "Color": rgb(220, 230, 235), "Shadows": i == 1}))
l.append(lamp("Fire_Glow_HZF1", [72, 2, 211], [1, 1, 1], FIRE_ORANGE, "PointLight", point(2.5, 26, FIRE_ORANGE, True)))
l.append(lamp("ExitSign_D2", [120, 13, 337.8], [3, 1, 0.3], rgb(90, 230, 120), "PointLight", point(0.6, 8, rgb(90, 230, 120))))
l.append(lamp("Corridor_D5_Lamp", [110, 13.7, 190], [2, 0.3, 1], rgb(220, 230, 235), "SurfaceLight",
              {"Brightness": 1, "Range": 14, "Face": "Bottom", "Color": rgb(220, 230, 235), "Shadows": False}))
# --- pond (8 / 1): pump-house lamps, cyan-green glow on HZ-R2, red tower beacons, bank lamps ---
l = LIT["Pond"]
l.append(lamp("PumpHouse_Lamp_1", [326, 10, 81.6], [1.6, 0.6, 1], WARM, "SpotLight",
              {"Brightness": 2.2, "Range": 40, "Angle": 90, "Face": "Bottom", "Color": rgb(230, 225, 200), "Shadows": True}))
l.append(lamp("PumpHouse_Lamp_2", [354, 10, 81.6], [1.6, 0.6, 1], WARM, "SpotLight",
              {"Brightness": 1.6, "Range": 36, "Angle": 90, "Face": "Bottom", "Color": rgb(230, 225, 200), "Shadows": False}))
l.append(lamp("Leak_Glow_HZR2", [410, 1, 292], [1.5, 1.5, 1.5], RAD_GREEN, "PointLight", point(2.4, 26, RAD_GREEN)))
for i, (x, z) in enumerate([(282, 190), (400, 240)], start=1):
    l.append(box(f"BankLamp_Pole_{i}", x - 0.3, x + 0.3, 0, 14, z - 0.3, z + 0.3, color=METAL, material="Metal"))
    l.append(lamp(f"BankLamp_{i}", [x, 14.3, z], [1.6, 0.6, 1.6], COLD, "SpotLight",
                  {"Brightness": 1.8, "Range": 40, "Angle": 85, "Face": "Bottom", "Color": COLD, "Shadows": False}))
for i, (x, z, y) in enumerate([(480, 20, 74), (520, 170, 62)], start=1):
    l.append(lamp(f"TowerBeacon_{i}", [x, y, z], [2, 2, 2], ALARM_RED, "PointLight", point(1.5, 30, ALARM_RED)))
# --- turbine (10 / 3): moon shafts through skylights, HZ-F2 fire, cyan pipe leaks ---
l = LIT["Turbine"]
for i, x in enumerate([96, 146, 196]):
    l.append(lamp(f"MoonShaft_{i}", [x, 39.5, 140], [4, 0.4, 4], MOON, "SpotLight",
                  {"Brightness": 1.6, "Range": 60, "Angle": 50, "Face": "Bottom", "Color": MOON, "Shadows": i != 1},
                  glow=False))
l.append(lamp("Fire_Glow_HZF2", [226, 2.5, 140], [1, 1, 1], FIRE_ORANGE, "PointLight", point(3, 30, FIRE_ORANGE, True)))
for i, (x, z) in enumerate([(70, 104), (180, 176)]):
    leak = lamp(f"PipeLeak_{i}", [x, 13, z], [1.2, 1.2, 1.2], REACTOR_CYAN, "PointLight", point(1.6, 16, REACTOR_CYAN))
    leak["children"].append(steam(rate=6, color=rgb(170, 230, 235), up=4))
    l.append(leak)
l.append(lamp("HallLamp_W", [60, 20, 140], [3, 0.4, 3], rgb(220, 225, 230), "SpotLight",
              {"Brightness": 1.5, "Range": 40, "Angle": 90, "Face": "Bottom", "Color": rgb(220, 225, 230), "Shadows": False}))
l.append(lamp("HallLamp_E", [240, 20, 120], [3, 0.4, 3], rgb(220, 225, 230), "SpotLight",
              {"Brightness": 1.2, "Range": 40, "Angle": 90, "Face": "Bottom", "Color": rgb(220, 225, 230), "Shadows": False}))
# --- control (8 / 2): red alarm beacons (static until the power presentation script exists), cyan panels ---
l = LIT["Control"]
for i, (x, z) in enumerate([(44, 40), (116, 30), (60, 96)]):
    l.append(lamp(f"Alarm_K{i + 1}", [x, 14, z], [1.4, 1.4, 1.4], ALARM_RED, "PointLight", point(1.4, 22, ALARM_RED),
                  shape="Ball"))
for i, z in enumerate([42, 78]):
    l.append(lamp(f"PanelGlow_{i}", [42.3, 5, z], [0.4, 2.5, 10], REACTOR_CYAN, "SurfaceLight",
                  {"Brightness": 0.8, "Range": 14, "Face": "Right", "Color": REACTOR_CYAN, "Shadows": False}))
l.append(lamp("Control_KeyLight", [80, 15.7, 50], [4, 0.3, 4], rgb(210, 220, 230), "SpotLight",
              {"Brightness": 2.2, "Range": 40, "Angle": 100, "Face": "Bottom", "Color": rgb(210, 220, 230), "Shadows": True}))
# --- core (10 / 2): shaft glow, red alarm sweeps, coolant glow ---
l = LIT["Core"]
l.append(lamp("Shaft_Glow", [190, -8, 50], [2, 2, 2], REACTOR_CYAN, "PointLight", point(4, 60, REACTOR_CYAN, True)))
l.append(lamp("Shaft_Beam", [190, -15.8, 50], [8, 0.2, 8], REACTOR_CYAN, "SurfaceLight",
              {"Brightness": 3, "Range": 60, "Face": "Top", "Angle": 60, "Color": REACTOR_CYAN, "Shadows": False}))
for i, (x, z) in enumerate([(122.4, 20), (257.6, 80), (190, 2.4), (230, 97.6)]):
    l.append(lamp(f"Alarm_R{i + 1}", [x, 22, z], [1.4, 1.4, 1.4], ALARM_RED, "PointLight", point(1.6, 34, ALARM_RED),
                  shape="Ball"))
for i, (x, z) in enumerate([(128, 72), (245, 85)]):
    l.append(lamp(f"Coolant_Glow_{i}", [x, 0.08, z], [6, 0.1, 3], REACTOR_CYAN, "PointLight", point(1, 12, REACTOR_CYAN)))
l.append(lamp("Core_KeyLight", [190, 49.5, 90], [4, 0.4, 4], rgb(200, 220, 235), "SpotLight",
              {"Brightness": 1.6, "Range": 60, "Angle": 70, "Face": "Bottom", "Color": rgb(200, 220, 235), "Shadows": True}))
# --- warm white over every interactable (plan section 8: buyables are warm, hazards are green/orange) ---
BUY_LIGHTS = [
    ("Checkpoint", "WB-G1", (236, 7.5, 342.6)), ("Street", "WB-S1", (256.4, 7.5, 290)), ("Admin", "WB-A1", (80, 7.5, 336.4)),
    ("Checkpoint", "PK-1", (195, 8.5, 395)), ("Street", "PK-2", (254.5, 8.5, 270)), ("Admin", "PK-3", (150, 8.5, 205.5)),
    ("Pond", "WB-P1", (310, 7.5, 82.6)), ("Turbine", "WB-T1", (43.6, 7.5, 115)), ("Control", "WB-K1", (95, 7.5, 96.4)),
    ("Turbine", "PK-4", (130, 8.5, 174.5)), ("Core", "FORGE-1", (140, 9, 93)), ("Control", "PWR-1", (105, 8, 23.6)),
    # 2026-12-04 lighting pass: the Reliquary slots in street and admin get their warm light (pond / turbine are at
    # their light budget; their box slots rely on the hall / bank lamps)
    ("Street", "BOX-1", (166, 7.6, 300)), ("Admin", "BOX-2", (140, 17.6, 214)),
]
for zone, sid, (x, y, z) in BUY_LIGHTS:
    LIT[zone].append(lamp(f"Buy_Light_{sid}", [x, y, z], [1.2, 0.3, 0.3], WARM, "PointLight", point(0.8, 9, WARM)))

# ================================================================================================================
# 4. DETAIL PROPS (plan section 10; part-built, CastShadow off on clutter).
#    Rule (plan section 11): anything a player can reach is <= 1.5 or >= 6 tall; nothing in a window/pocket mouth.
# ================================================================================================================


def car(name, x, z, rot_deg, color, wrecked=True):
    r = yaw(rot_deg)
    c, s = math.cos(math.radians(rot_deg)), math.sin(math.radians(rot_deg))
    out = [part(f"{name}_Body", [x, 1.6, z], [6, 2.4, 12], color=color, material="CorrodedMetal" if wrecked else "Metal", rot=r)]
    out.append(part(f"{name}_Cabin", [x + 1.5 * s, 3.6, z + 1.5 * c], [5.4, 1.8, 6], color=rgb(40, 44, 48),
                    material="Glass" if not wrecked else "CorrodedMetal", rot=r, Transparency=0.2 if not wrecked else 0))
    return out


def drum(name, x, z, color, deg=0):
    """Toppled drum: lies on its side so it stays under the 1.5-stud low-cover limit."""
    return part(name, [x, 0.7, z], [3.2, 1.4, 1.4], color=color, material="Metal", Shape="Cylinder", rot=yaw(deg), **LOW)


def rubble(name, x, z, w, d, deg, h=1.2, color=rgb(96, 94, 90)):
    return part(name, [x, h / 2, z], [w, h, d], color=color, material="Slate", rot=yaw(deg), **LOW)


def panel_bank(name, x0, x1, z, face, color=rgb(60, 66, 70)):
    """Wall-mounted control panel strip: desk 1.5 tall (low cover) + a monitor wall above it, both on the wall.
    face: +1 = the panel faces +Z (wall on the north side), -1 = faces -Z."""
    out = [box(f"{name}_Desk", x0, x1, 0, 1.5, z if face > 0 else z - 3, z + 3 if face > 0 else z, color=color, material="Metal")]
    wz0, wz1 = (z, z + 1) if face > 0 else (z - 1, z)
    out.append(box(f"{name}_Screens", x0, x1, 7, 11, wz0, wz1, color=rgb(28, 34, 38), material="Glass", Transparency=0.1, **CLUTTER))
    out.append(box(f"{name}_Buttons", x0 + 1, x1 - 1, 1.5, 1.7, (z + 0.5) if face > 0 else (z - 2.5), (z + 2) if face > 0 else (z - 1),
                   color=rgb(40, 120, 110), material="Neon", CanCollide=False, **CLUTTER))
    return out


def catwalk(name, x0, x1, z0, z1, y, posts_along="X", step=24):
    """Decorative overhead catwalk (no stairs: unreachable, plan 5.5 'decoration only in v1')."""
    out = [box(f"{name}_Deck", x0, x1, y - 0.3, y, z0, z1, color=rgb(80, 84, 86), material="DiamondPlate", CastShadow=True)]
    if posts_along == "X":
        zr = z1 - 0.2
        out.append(box(f"{name}_Rail", x0, x1, y + 3.3, y + 3.6, zr - 0.15, zr + 0.15, color=HAZARD_YELLOW, material="Metal", **CLUTTER))
        out.append(box(f"{name}_MidRail", x0, x1, y + 1.6, y + 1.8, zr - 0.1, zr + 0.1, color=METAL, material="Metal", **CLUTTER))
        for k, x in enumerate(range(int(x0) + 2, int(x1), step)):
            out.append(box(f"{name}_Post_{k}", x - 0.15, x + 0.15, y, y + 3.6, zr - 0.15, zr + 0.15, color=METAL, material="Metal", **CLUTTER))
    else:
        xr = x0 + 0.2
        out.append(box(f"{name}_Rail", xr - 0.15, xr + 0.15, y + 3.3, y + 3.6, z0, z1, color=HAZARD_YELLOW, material="Metal", **CLUTTER))
        out.append(box(f"{name}_MidRail", xr - 0.1, xr + 0.1, y + 1.6, y + 1.8, z0, z1, color=METAL, material="Metal", **CLUTTER))
        for k, z in enumerate(range(int(z0) + 2, int(z1), step)):
            out.append(box(f"{name}_Post_{k}", xr - 0.15, xr + 0.15, y, y + 3.6, z - 0.15, z + 0.15, color=METAL, material="Metal", **CLUTTER))
    return out


# --- checkpoint (D-030) ---
p = PROP["Checkpoint"]
p.append(box("Boom_Post_D1", 199, 200, 0, 3.5, 343, 344, color=rgb(200, 200, 200), material="Metal", CanCollide=False))
p.append(part("Boom_Arm_D1", [204, 3.2, 344.5], [12, 0.4, 0.4], color=rgb(230, 60, 50), material="SmoothPlastic", rot=yaw(-8), CanCollide=False))
# sandbags 3 / 4 moved out of the spawn -> wall gun walk line (2026-12-04); all sandbags are LOW (no collision)
for i, (x, z) in enumerate([(140, 352), (152, 352), (196, 360), (214, 368), (250, 352)]):
    p.append(box(f"Sandbags_{i}", x - 4, x + 4, 0, 1.4, z - 1, z + 1, color=rgb(150, 136, 104), material="Fabric", **LOW))
p.append(box("DeadBus_Body", 118, 150, 0.5, 9, 391, 398, color=rgb(150, 120, 60), material="CorrodedMetal"))
p.append(box("DeadBus_Windows", 120, 148, 5, 8, 390.9, 391.1, color=rgb(30, 34, 38), material="Glass", Transparency=0.3, **LOW))
sign = box("Sign_Restricted", 200, 220, 8, 11.5, 341.2, 341.6, color=rgb(220, 200, 60), material="SmoothPlastic", CanCollide=False)
sign["children"] = [{"name": "Text", "className": "SurfaceGui", "properties": {"Face": "Back"}, "children": [
    {"name": "Label", "className": "TextLabel", "properties": {
        "Size": {"UDim2": [[1, 0], [1, 0]]}, "BackgroundTransparency": 1, "Text": "RESTRICTED ZONE-7",
        "TextScaled": True, "Font": "GothamBlack", "TextColor3": [0.1, 0.08, 0.06]}}]}]
p.append(sign)
p.append(drum("Drum_0", 108, 356, RUST, 0))
p.append(drum("Drum_1", 252, 346, RUST, 35))

# --- street (D-030) ---
p = PROP["Street"]
for i, z in enumerate(range(228, 296, 14)):
    p += car(f"MedianCar_{i}", 210, z, 8 if i % 2 else -6, [rgb(96, 70, 56), rgb(70, 84, 92), rgb(88, 92, 70)][i % 3])
    p.append(part(f"MedianCarTop_{i}", [210 + (1 if i % 2 else -1), 6.2, z + 2], [5.5, 1.6, 10],
                  color=rgb(78, 72, 66), material="CorrodedMetal", rot=yaw(20 if i % 2 else -15)))
p.append(part("ArmyTruck_Bed", [231, 3, 190], [8, 6, 16], color=rgb(70, 82, 58), material="CorrodedMetal", rot=yaw(25)))
p.append(part("ArmyTruck_Cab", [235, 3.5, 181], [7, 7, 6], color=rgb(66, 78, 54), material="CorrodedMetal", rot=yaw(25)))
cask = part("Cask_Leaking", [233, 1.2, 198], [2.4, 2.4, 2.4], color=rgb(200, 190, 60), material="Metal",
            Shape="Cylinder", rot=UPRIGHT, CanCollide=False)  # inside HZ-R1; not a ledge
cask["children"] = [dict(glow_particles(RAD_GREEN), name="Leak")]
p.append(cask)
p.append(box("BusShelter_Roof", 164, 176, 8, 8.4, 296, 306, color=METAL, material="CorrodedMetal"))
p.append(box("BusShelter_Back", 162, 163, 0, 8, 296, 306, color=METAL, material="CorrodedMetal"))
for i, (x, z) in enumerate([(180, 200), (244, 236), (180, 322)]):
    p.append(part(f"DeadTree_{i}_Trunk", [x, 5, z], [1.2, 10, 1.2], color=rgb(60, 48, 40), material="Wood", **CLUTTER))
    p.append(part(f"DeadTree_{i}_Branch", [x + 1.5, 8.5, z], [4, 0.6, 0.6], color=rgb(60, 48, 40), material="Wood",
                  rot=yaw(30 * i), **CLUTTER))
for i, z in enumerate([196, 240, 280]):
    p.append(box(f"Shopfront_{i}", 257.7, 258, 1, 7, z, z + 14, color=rgb(28, 32, 36), material="Glass", Transparency=0.3, **CLUTTER))
for i, z in enumerate([190, 250, 310]):
    p.append(box(f"PowerPole_{i}", 256, 257, 0, 22, z, z + 1, color=rgb(80, 64, 50), material="Wood"))
p.append(drum("Drum_2", 168, 186, HAZARD_YELLOW, 70))
p.append(drum("Drum_3", 226, 202, HAZARD_YELLOW, 105))
# D4 fence gate dressing: gate posts outside the opening + a radiation warning plate over it
p.append(box("Gate_D4_PostN", 257.5, 262.5, 0, 16, 223, 225, color=FENCE, material="Metal"))
p.append(box("Gate_D4_PostS", 257.5, 262.5, 0, 16, 235, 237, color=FENCE, material="Metal"))
p.append(box("Gate_D4_Header", 257.5, 262.5, 12, 14, 225, 235, color=HAZARD_YELLOW, material="SmoothPlastic", **CLUTTER))

# --- admin (D-030) ---
p = PROP["Admin"]
for i, (x, z, r) in enumerate([(70, 290, 0), (84, 290, 90), (146, 236, 15), (150, 312, 0), (72, 330, 0), (142, 326, -20)]):
    p.append(part(f"Desk_{i}", [x, 0.7, z], [6, 1.4, 3], color=WOOD, material="Wood", rot=yaw(r), **LOW))
for i, (x, z) in enumerate([(62, 270), (62, 280), (158, 300), (158, 310)]):
    p.append(box(f"Cabinet_{i}", x - 1, x + 1, 0, 6, z - 1.5, z + 1.5, color=METAL, material="Metal", **CLUTTER))
for i, x in enumerate([64, 72, 80]):  # gaps 6 (were 4: path fits, a scaled zombie does not)
    p.append(box(f"RecordsShelf_{i}", x - 1, x + 1, 0, 7, 202, 208, color=rgb(90, 70, 50), material="Wood", **CLUTTER))
fire_a = part("Fire_HZF1", [72, 0.5, 212], [10, 1, 8], color=rgb(40, 30, 24), material="Slate", CanCollide=False)
fire_a["children"] = [fire(9, 12)]
p.append(fire_a)
p.append(drum("Drum_4", 150, 290, RUST, 140))
p.append(drum("Drum_5", 66, 230, RUST, 175))
# D5 corridor: overhead pipes + a stencil plate at the turbine end
p.append(cyl("Corridor_Pipe_1", [106.2, 12.5, 190], 16, 1.2, axis="Z", color=PIPE_GREEN, material="Metal", **CLUTTER))
p.append(cyl("Corridor_Pipe_2", [113.8, 12.5, 190], 16, 1.2, axis="Z", color=RUST, material="CorrodedMetal", **CLUTTER))

# --- turbine hall ---
p = PROP["Turbine"]
p += catwalk("Catwalk_N", 42, 258, 102, 108, 22, "X")
p += catwalk("Catwalk_S", 42, 258, 172, 178, 22, "X")
for i, x in enumerate([60, 120, 180, 240]):  # catwalk brackets (high on the wall, unreachable)
    p.append(part(f"Bracket_N_{i}", [x, 20.5, 104], [0.6, 0.6, 5], color=METAL, material="Metal", rot=pitch(30), **CLUTTER))
    p.append(part(f"Bracket_S_{i}", [x, 20.5, 176], [0.6, 0.6, 5], color=METAL, material="Metal", rot=pitch(-30), **CLUTTER))
# wall pipe runs (>= 10 above the floor: no ledges)
for i, (y, col) in enumerate([(12, PIPE_GREEN), (14.5, RUST), (17, STEEL_BLUE)]):
    p.append(cyl(f"WallPipe_N_{i}", [150, y, 103.2], 216, 1.6, color=col, material="CorrodedMetal" if col == RUST else "Metal", **CLUTTER))
    p.append(cyl(f"WallPipe_S_{i}", [150, y, 176.8], 216, 1.6, color=col, material="CorrodedMetal" if col == RUST else "Metal", **CLUTTER))
# vertical risers from floor to roof against the walls (poles, not ledges) + valve wheels above mantle height
for i, (x, z) in enumerate([(90, 103), (170, 103), (90, 177), (210, 177)]):
    p.append(cyl(f"Riser_{i}", [x, 20, z], 40, 2, axis="Y", color=PIPE_GREEN, material="Metal"))
    p.append(cyl(f"Valve_{i}", [x, 7, z + (1.2 if z < 140 else -1.2)], 0.3, 2.6, axis="Z", color=ALARM_RED, material="Metal", **LOW))  # head height
# turbine casings: exhaust ducts from the casings up into the roof, flanges, gauge plates on the plinth
for i, x in enumerate([100, 150, 200]):
    p.append(cyl(f"Exhaust_{i}", [x, 37, 140], 8, 6, axis="Y", color=STEEL_BLUE, material="CorrodedMetal"))
    p.append(cyl(f"Flange_{i}a", [x - 18.3, 21, 140], 0.8, 27.5, color=METAL, material="Metal", **CLUTTER))
    p.append(cyl(f"Flange_{i}b", [x + 18.3, 21, 140], 0.8, 27.5, color=METAL, material="Metal", **CLUTTER))
    p.append(box(f"Gauge_{i}", x - 3, x + 3, 3, 6, 121.6, 122, color=rgb(36, 40, 44), material="Glass", **CLUTTER))
# overhead crane: bridge on rails across the hall, trolley, hook (all above 14)
p.append(box("Crane_Rail_N", 42, 258, 33, 34, 102, 104, color=METAL, material="Metal", **CLUTTER))
p.append(box("Crane_Rail_S", 42, 258, 33, 34, 176, 178, color=METAL, material="Metal", **CLUTTER))
p.append(box("Crane_Bridge", 192, 198, 34, 37, 102, 178, color=HAZARD_YELLOW, material="Metal"))
p.append(box("Crane_Trolley", 190, 200, 31, 34, 112, 120, color=rgb(70, 70, 60), material="Metal", **CLUTTER))
p.append(box("Crane_Cable", 194.8, 195.2, 16, 31, 115.8, 116.2, color=rgb(30, 30, 30), material="Metal", **CLUTTER))
p.append(box("Crane_Hook", 194, 196, 14, 16, 115, 117, color=rgb(60, 60, 60), material="Metal", **CLUTTER))
# west end: control panels on the wall (desk 1.5, screens above head)
p += panel_bank("TurbinePanel_W", 44, 66, 102, +1)
# floor grate (ZS-T4), oil slick + fire on HZ-F2, toppled drums, low debris
p.append(box("FloorGrate_T4", 157, 163, 0, 0.06, 107, 113, color=rgb(50, 54, 56), material="DiamondPlate", **CLUTTER))
slick = box("OilSlick_HZF2", 220.5, 227.5, 0, 0.08, 126, 154, color=rgb(24, 20, 18), material="Slate", CanCollide=False, **CLUTTER)
p.append(slick)
for i, z in enumerate([130, 140, 150]):
    f = part(f"Fire_HZF2_{i}", [224, 0.5, z], [6, 1, 8], color=rgb(40, 30, 24), material="Slate", CanCollide=False, Transparency=1)
    f["children"] = [fire(8, 14)]
    p.append(f)
p.append(drum("Drum_T0", 223, 134, RUST, 20))
p.append(drum("Drum_T1", 225, 147, RUST, 80))
p.append(drum("Drum_T2", 250, 104.5, RUST, 0))
p.append(drum("Drum_T3", 48, 176, HAZARD_YELLOW, 90))
for i, (x, z, w, d, r) in enumerate([(60, 106, 4, 3, 10), (236, 175, 5, 3, -20), (130, 104, 3, 2, 45), (210, 106, 4, 2, 0)]):
    p.append(rubble(f"Debris_T{i}", x, z, w, d, r))
# broken skylight panes on the floor (flat)
for i, (x, z) in enumerate([(146, 112), (96, 168)]):
    p.append(part(f"FallenGlass_{i}", [x, 0.05, z], [6, 0.1, 4], color=rgb(150, 170, 190), material="Glass",
                  Transparency=0.5, rot=yaw(25 * (i + 1)), CanCollide=False, **CLUTTER))
# cracked observation window of the core, seen from the hall (decor on the north wall, both faces)
p.append(box("ObsWindow_Hall", 170, 210, 22, 30, 102, 102.2, color=rgb(60, 140, 160), material="Glass", Transparency=0.3, **CLUTTER))

# --- control room ---
p = PROP["Control"]
for i, (z0, z1) in enumerate([(30, 54), (66, 90)]):  # west wall banks (desk 1.5 + screens above head)
    p.append(box(f"Panel_W{i}_Desk", 42, 45, 0, 1.5, z0, z1, color=rgb(60, 66, 70), material="Metal"))
    p.append(box(f"Panel_W{i}_Screens", 42, 43, 7, 11, z0, z1, color=rgb(28, 34, 38), material="Glass", Transparency=0.1, **CLUTTER))
    p.append(box(f"Panel_W{i}_Buttons", 43, 44.5, 1.5, 1.7, z0 + 1, z1 - 1, color=rgb(40, 120, 110), material="Neon", CanCollide=False, **CLUTTER))
p += panel_bank("Panel_N", 44, 66, 22, +1)
# console island dressing: slanted desk tops, CRT row (dead), button strips on the long sides
for i, (z, deg) in enumerate([(53.4, 20), (66.6, -20)]):
    p.append(part(f"Console_Slope_{i}", [80, 5.5, z], [30, 0.4, 2.4], color=rgb(50, 56, 60), material="Metal", rot=pitch(deg), **CLUTTER))
    p.append(box(f"Console_Buttons_{i}", 67, 93, 3, 3.3, z - 0.15, z + 0.15, color=rgb(230, 205, 140) if i else rgb(60, 200, 170),
                 material="Neon", CanCollide=False, **CLUTTER))
for i, x in enumerate([70, 76, 82, 88]):
    p.append(box(f"CRT_{i}", x - 2, x + 2, 7, 10, 58, 62, color=rgb(36, 38, 40), material="SmoothPlastic", **CLUTTER))
# power panel + lever (the PWR-1 marker sits in front of it)
p.append(box("PowerPanel", 101, 109, 1, 10, 22, 22.6, color=rgb(70, 74, 60), material="CorrodedMetal"))
p.append(box("PowerPanel_Stripe", 101, 109, 9.4, 10, 22.6, 22.7, color=ALARM_RED, material="Neon", **CLUTTER))
p.append(part("PowerLever", [105, 5.5, 23.4], [0.5, 4, 0.5], color=ALARM_RED, material="Metal", rot=pitch(-25), CanCollide=False, **CLUTTER))
# cable trench (ZS-K3), toppled chairs, papers, ceiling ducts
p.append(box("CableTrench", 46, 54, 0, 0.06, 80, 98, color=rgb(30, 32, 30), material="DiamondPlate", **CLUTTER))
for i, (x, z, r) in enumerate([(56, 44, 30), (102, 70, 110), (88, 84, 200), (60, 72, 75)]):
    p.append(part(f"ChairToppled_{i}", [x, 0.6, z], [2.2, 1.2, 3.2], color=rgb(60, 50, 44), material="Fabric", rot=yaw(r), **LOW))
for i, (x, z, r) in enumerate([(70, 40, 10), (100, 50, 60), (52, 60, 120), (96, 88, 0)]):
    p.append(part(f"Papers_{i}", [x, 0.03, z], [3, 0.05, 2], color=rgb(200, 196, 180), material="SmoothPlastic", rot=yaw(r),
                  CanCollide=False, **CLUTTER))
p.append(box("Duct_Ceiling", 44, 118, 13, 15, 36, 40, color=METAL, material="Metal", **CLUTTER))
p.append(cyl("CeilingPipe_K", [80, 14.5, 96], 76, 1.2, color=PIPE_GREEN, material="Metal", **CLUTTER))

# --- reactor core ---
p = PROP["Core"]
# fuel rods glowing in the pit + a broken lid hanging over the shaft
for i, (x, z) in enumerate([(180, 34), (200, 34), (180, 50), (200, 50), (190, 42), (190, 60), (180, 66), (200, 66)]):
    p.append(cyl(f"FuelRod_{i}", [x, -11, z], 10, 2.4, axis="Y", color=REACTOR_CYAN, material="Neon", **CLUTTER))
for i, (x, z, a) in enumerate([(182, 40, 18), (198, 58, -24), (188, 70, 10)]):
    p.append(part(f"LidPlate_{i}", [x, 36 + i * 2, z], [14, 1, 12], color=rgb(80, 84, 80), material="CorrodedMetal",
                  rot=[[1, 0, 0], [0, round(math.cos(math.radians(a)), 6), round(-math.sin(math.radians(a)), 6)],
                       [0, round(math.sin(math.radians(a)), 6), round(math.cos(math.radians(a)), 6)]], **CLUTTER))
p.append(box("Shaft_WarnStripe_N", SX0 - 2.5, SX1 + 2.5, 7, 7.3, SZ0 - 2.5, SZ0 - 1.5, color=RAD_GREEN, material="Neon", **CLUTTER))
p.append(box("Shaft_WarnStripe_S", SX0 - 2.5, SX1 + 2.5, 7, 7.3, SZ1 + 1.5, SZ1 + 2.5, color=RAD_GREEN, material="Neon", **CLUTTER))
glowp = box("Shaft_Particles", SX0 + 4, SX1 - 4, -10, -9, SZ0 + 4, SZ1 - 4, color=REACTOR_CYAN, material="SmoothPlastic",
            Transparency=1, CanCollide=False, **CLUTTER)
glowp["children"] = [glow_particles(REACTOR_CYAN, rate=12, speed=(2, 5))]
p.append(glowp)
# coolant pipes: corner risers + horizontal runs to the shaft (above 24)
for i, (x, z) in enumerate([(255, 5), (255, 95), (124, 96), (124, 4)]):
    p.append(cyl(f"Coolant_Riser_{i}", [x, 25, z], 50, 5, axis="Y", color=STEEL_BLUE, material="CorrodedMetal"))
p.append(cyl("Coolant_Run_N", [232, 28, 5], 46, 3, color=STEEL_BLUE, material="CorrodedMetal", **CLUTTER))
p.append(cyl("Coolant_Run_E", [255, 28, 50], 90, 3, axis="Z", color=STEEL_BLUE, material="CorrodedMetal", **CLUTTER))
vent = cyl("Coolant_Vent", [255, 27, 50], 3, 3.4, color=RUST, material="CorrodedMetal", **CLUTTER)
vent["children"] = [steam(rate=10, up=5)]
p.append(vent)
vent2 = cyl("Coolant_Vent_2", [124, 30, 96], 3, 6, axis="Y", color=RUST, material="CorrodedMetal", **CLUTTER)
vent2["children"] = [steam(rate=8, up=5)]
p.append(vent2)
# catwalks at 24 along the north and east walls + a bridge over the shaft (unreachable decor)
p += catwalk("Core_Catwalk_N", 124, 256, 2, 8, 24, "X", step=22)
p += catwalk("Core_Catwalk_E", 252, 258, 8, 98, 24, "Z", step=22)
p.append(box("Core_Bridge", 186, 194, 23.7, 24, 8, 92, color=rgb(80, 84, 86), material="DiamondPlate"))
# coolant channels (riser spawns ZS-R4 / ZS-R5) as dark floor grates
p.append(box("CoolantChannel_R4", 125, 131, 0, 0.06, 66, 78, color=rgb(30, 40, 44), material="DiamondPlate", **CLUTTER))
p.append(box("CoolantChannel_R5", 239, 251, 0, 0.06, 82, 88, color=rgb(30, 40, 44), material="DiamondPlate", **CLUTTER))
# observation window (core side), monitoring desk, debris, toppled casks
p.append(box("ObsWindow_Core", 170, 210, 22, 30, 97.8, 98, color=rgb(60, 140, 160), material="Glass", Transparency=0.3, **CLUTTER))
p += panel_bank("Core_Monitor", 220, 244, 98, -1)
for i, (x, z, w, d, r) in enumerate([(150, 30, 5, 3, 20), (236, 66, 4, 4, -35), (156, 70, 3, 2, 60), (244, 12, 4, 2, 10)]):
    p.append(rubble(f"Debris_R{i}", x, z, w, d, r))
p.append(drum("Cask_R0", 132, 40, HAZARD_YELLOW, 90))
p.append(drum("Cask_R1", 248, 60, HAZARD_YELLOW, 15))

# --- cooling pond ---
p = PROP["Pond"]
# low rail along the water (inside the invisible blocker footprint)
for nm, args in [("N", (WX0, WX1, 3.2, 3.5, WZ0 - 0.15, WZ0 + 0.15)), ("S", (WX0, WX1, 3.2, 3.5, WZ1 - 0.15, WZ1 + 0.15)),
                 ("W", (WX0 - 0.15, WX0 + 0.15, 3.2, 3.5, WZ0, WZ1)), ("E", (WX1 - 0.15, WX1 + 0.15, 3.2, 3.5, WZ0, WZ1))]:
    p.append(box(f"PondRail_{nm}", *args, color=rgb(110, 112, 104), material="Metal", **CLUTTER))
for k, x in enumerate(range(WX0, WX1 + 1, 20)):
    p.append(box(f"RailPost_N{k}", x - 0.15, x + 0.15, 0, 3.5, WZ0 - 0.15, WZ0 + 0.15, color=METAL, material="Metal", **CLUTTER))
    p.append(box(f"RailPost_S{k}", x - 0.15, x + 0.15, 0, 3.5, WZ1 - 0.15, WZ1 + 0.15, color=METAL, material="Metal", **CLUTTER))
for k, z in enumerate(range(WZ0 + 20, WZ1, 20)):
    p.append(box(f"RailPost_W{k}", WX0 - 0.15, WX0 + 0.15, 0, 3.5, z - 0.15, z + 0.15, color=METAL, material="Metal", **CLUTTER))
    p.append(box(f"RailPost_E{k}", WX1 - 0.15, WX1 + 0.15, 0, 3.5, z - 0.15, z + 0.15, color=METAL, material="Metal", **CLUTTER))
# spray nozzles in the water (rusty stand pipes with T-heads)
for i, (x, z) in enumerate([(320, 150), (340, 150), (360, 150), (320, 230), (340, 230), (360, 230)]):
    p.append(cyl(f"Nozzle_{i}", [x, 0, z], 6, 0.8, axis="Y", color=RUST, material="CorrodedMetal", **CLUTTER))
    p.append(cyl(f"NozzleHead_{i}", [x, 3, z], 3, 0.6, color=RUST, material="CorrodedMetal", **CLUTTER))
# sunken boat (half under water)
p.append(part("SunkenBoat_Hull", [352, -2.5, 196], [7, 3, 18], color=rgb(60, 70, 66), material="CorrodedMetal",
              rot=[[0.9397, -0.342, 0], [0.342, 0.9397, 0], [0, 0, 1]], **CLUTTER))
p.append(part("SunkenBoat_Cabin", [351, 0.5, 199], [4, 3, 5], color=rgb(150, 150, 140), material="CorrodedMetal",
              rot=[[0.9397, -0.342, 0], [0.342, 0.9397, 0], [0, 0, 1]], **CLUTTER))
# intake pipes from the pump house into the pond, half sunk in the north bank (top at 1.2: low cover only)
for i, x in enumerate([326, 354]):
    # no collision: with the pond blocker they boxed in the BAR-P1 exit (route check 2026-12-04)
    p.append(cyl(f"IntakePipe_{i}", [x, 0, 100], 40, 2.4, axis="Z", color=RUST, material="CorrodedMetal", **LOW))
p.append(box("PumpHouse_Sign", 330, 350, 10, 12, 81.1, 81.3, color=HAZARD_YELLOW, material="SmoothPlastic", **CLUTTER))
# HZ-R2: toppled casks + a glowing puddle + particles in the south-east corner
for i, (x, z, d) in enumerate([(404, 286, 20), (412, 294, 100), (416, 284, 60)]):
    p.append(part(f"Cask_P{i}", [x, 0.7, z], [3, 1.4, 1.4], color=HAZARD_YELLOW, material="Metal", Shape="Cylinder", rot=yaw(d), **LOW))
puddle = box("RadPuddle_HZR2", 400, 418, 0, 0.06, 282, 298, color=rgb(40, 150, 110), material="Neon", Transparency=0.4,
             CanCollide=False, **CLUTTER)
puddle["children"] = [glow_particles(RAD_GREEN, rate=8)]
p.append(puddle)
# east breach: bent fence panels outside, rubble low
p.append(part("Breach_Panel_1", [423, 3, 192], [0.4, 6, 8], color=FENCE, material="DiamondPlate", rot=roll(35), CanCollide=False, **CLUTTER))
p.append(part("Breach_Panel_2", [424, 2, 209], [0.4, 6, 7], color=FENCE, material="DiamondPlate", rot=roll(-50), CanCollide=False, **CLUTTER))
p.append(rubble("Breach_Rubble", 428, 200, 6, 4, 15, 0.8))
# banks: dead trees, curbs (low), drums, a lamp-post base
for i, (x, z) in enumerate([(275, 120), (405, 250), (285, 296)]):
    p.append(part(f"DeadTree_P{i}_Trunk", [x, 6, z], [1.4, 12, 1.4], color=rgb(60, 48, 40), material="Wood", **CLUTTER))
    p.append(part(f"DeadTree_P{i}_Branch", [x - 1.5, 9.5, z], [5, 0.6, 0.6], color=rgb(60, 48, 40), material="Wood",
                  rot=yaw(50 * i + 10), **CLUTTER))
for i, (x, z, r) in enumerate([(280, 150, 90), (395, 140, 90), (340, 280, 0)]):
    p.append(part(f"Curb_{i}", [x, 0.6, z], [10, 1.2, 1.6], color=rgb(130, 130, 124), material="Concrete", rot=yaw(r), **LOW))
p.append(drum("Drum_P0", 270, 90, RUST, 30))
p.append(drum("Drum_P1", 414, 100, RUST, 100))

# --- 2026-12-04 detail pass: wayfinding / warning signs (in-game text, no image assets), wires, barbed wire, posters ---
SIGN_BG = rgb(220, 200, 60)
SIGN_INK = [0.1, 0.08, 0.06]


def sign(name, x0, x1, y0, y1, z0, z1, text, face, bg=SIGN_BG, ink=SIGN_INK):
    """Flat non-colliding sign; `face` is the SurfaceGui face that looks at the reader (Front -Z, Back +Z, Right +X,
    Left -X). Original wording only (CLAUDE.md rule 6)."""
    s_ = box(name, x0, x1, y0, y1, z0, z1, color=bg, material="SmoothPlastic", CanCollide=False, CanQuery=False, **CLUTTER)
    s_["children"] = [{"name": "Text", "className": "SurfaceGui", "properties": {"Face": face}, "children": [
        {"name": "Label", "className": "TextLabel", "properties": {
            "Size": {"UDim2": [[1, 0], [1, 0]]}, "BackgroundTransparency": 1, "Text": text,
            "TextScaled": True, "Font": "GothamBlack", "TextColor3": ink}}]}]
    return s_


# door signs on the side a player first reaches (readable doors: where does this lead?)
PROP["Checkpoint"].append(sign("Sign_D2", 113, 127, 13, 15.5, 342, 342.3, "ADMIN BLOCK", "Back"))
PROP["Street"].append(sign("Sign_D3", 162, 162.3, 13, 15.5, 248, 262, "ADMIN BLOCK", "Right"))
PROP["Admin"].append(sign("Sign_D3_Admin", 157.7, 158, 13, 15.5, 248, 262, "TOWN STREET", "Left"))
PROP["Street"].append(sign("Sign_D4", 257.7, 258, 15, 17.5, 225, 235, "COOLING POND", "Left"))
PROP["Admin"].append(sign("Sign_D5", 103, 117, 13, 15.5, 202, 202.3, "TURBINE HALL", "Back"))
PROP["Pond"].append(sign("Sign_D6", 262, 262.3, 13, 15.5, 133, 147, "TURBINE HALL", "Right"))
PROP["Turbine"].append(sign("Sign_D7", 81, 88.5, 6, 8.5, 102, 102.3, "CONTROL ROOM", "Back"))
PROP["Control"].append(sign("Sign_D8", 117.7, 118, 14.2, 15.8, 42, 58, "REACTOR - POWER REQUIRED", "Left",
                            bg=rgb(150, 36, 30), ink=[1, 0.92, 0.85]))
# hazard warnings (cyan-green = danger, plan section 8) and the power panel
RAD_SIGN = dict(bg=rgb(40, 46, 44), ink=RAD_GREEN)
PROP["Street"].append(sign("Sign_HZR1", 226, 240, 7, 9.5, 182, 182.3, "DANGER  RADIATION", "Back", **RAD_SIGN))
PROP["Pond"].append(sign("Sign_HZR2", 400, 414, 6, 8.5, 298.7, 299, "DANGER  RADIATION", "Front", **RAD_SIGN))
PROP["Control"].append(sign("Sign_PWR1", 101, 109, 11, 13, 22.6, 22.9, "MAIN POWER", "Back"))
# checkpoint: barbed wire on the fence tops, a gantry carrying the D1 lamp
for nm, args in [("S", (100, 260, 12.3, 12.6, 399.6, 399.9)), ("W", (100.1, 100.4, 12.3, 12.6, 340, 400)),
                 ("E", (259.6, 259.9, 12.3, 12.6, 340, 400))]:
    PROP["Checkpoint"].append(box(f"BarbedWire_{nm}", *args, color=rgb(70, 70, 66), material="Metal", CanCollide=False, **CLUTTER))
PROP["Checkpoint"].append(box("D1_Gantry", 198, 222, 12, 12.6, 341.6, 342.4, color=METAL, material="Metal", CanCollide=False, **CLUTTER))
# street: cross-arms and two overhead wire spans on the power poles (plan section 10 "power pole + wires")
for i, z in enumerate([190, 250, 310]):
    PROP["Street"].append(box(f"PowerPole_Arm_{i}", 253, 260, 20.5, 21, z, z + 1, color=rgb(80, 64, 50), material="Wood", **CLUTTER))
for i, (za, zb) in enumerate([(190.5, 250.5), (250.5, 310.5)]):
    for k, x in enumerate([254, 259]):
        PROP["Street"].append(box(f"Wire_{i}_{k}", x - 0.06, x + 0.06, 20.9, 21.02, za, zb, color=rgb(20, 20, 20),
                                  material="SmoothPlastic", CanCollide=False, **CLUTTER))
# admin: three original posters on the core walls (plain shapes, no slogans)
for i, (x0, x1, z0, z1, face, col) in enumerate([(95.7, 96, 262, 268, "Left", rgb(140, 40, 34)),
                                                    (136, 136.3, 270, 276, "Right", rgb(40, 70, 110)),
                                                    (112, 118, 300, 300.3, "Back", rgb(150, 120, 40))]):
    poster = box(f"Poster_{i}", x0, x1, 5, 10, z0, z1, color=col, material="SmoothPlastic", CanCollide=False, **CLUTTER)
    poster["children"] = [{"name": "Art", "className": "SurfaceGui", "properties": {"Face": face}, "children": [
        {"name": "Emblem", "className": "Frame", "properties": {
            "Size": {"UDim2": [[0.5, 0], [0.4, 0]]}, "Position": {"UDim2": [[0.25, 0], [0.2, 0]]},
            "BackgroundColor3": [0.92, 0.88, 0.8], "BorderSizePixel": 0}}]}]
    PROP["Admin"].append(poster)

# --- backdrop: two cooling towers north-east, outside the play space (moved off the new pond) ---
p = PROP["Shared"]
for t, (cx, cz) in enumerate([(480, 20), (520, 170)]):
    rings = 6 if t == 0 else 5
    for i in range(rings):
        w = 60 - abs(i - 3) * 6
        p.append(part(f"CoolingTower{t}_Ring_{i}", [cx, 6 + i * 12, cz], [12, w, w], color=rgb(150, 150, 146),
                      material="Concrete", Shape="Cylinder", rot=UPRIGHT, CanCollide=False, **CLUTTER))

# ================================================================================================================
# 5. WRITE + COUNT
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


for fname, bucket in [("Geometry", GEO), ("Lights", LIT), ("Props", PROP)]:
    write(f"{fname}.model.json", tree(bucket))

ZONE_OF = {"zone_checkpoint": "Checkpoint", "zone_street": "Street", "zone_admin": "Admin", "zone_pond": "Pond",
           "zone_turbine": "Turbine", "zone_control": "Control", "zone_core": "Core"}
stats = {z: defaultdict(int) for z in ZONES}
for bucket in (GEO, LIT, PROP):
    for z in ZONES:
        for n in bucket[z]:
            walk(n, stats[z])
for group in (zones, spawns, doors, slots, hazards):
    for m in group:
        zid = m["attributes"].get("ZoneId") or m["attributes"].get("ZoneA")
        walk(m, stats[ZONE_OF[zid]])
for z in ps:
    walk(z, stats["Checkpoint"])
for bid, zone, *_ in BARRICADES:
    stats[ZONE_OF[zone]]["parts"] += 8  # Frame + 6 boards + PlayerBlocker
total = defaultdict(int)
print(f"wrote {ROOT}")
print(f"  {'zone':<11}{'parts':>6}{'lights':>8}{'shadow':>8}{'fx':>5}")
for z in ZONES:
    s = stats[z]
    for k in ("parts", "lights", "shadow", "fx"):
        total[k] += s[k]
    print(f"  {z:<11}{s['parts']:>6}{s['lights']:>8}{s['shadow']:>8}{s['fx']:>5}")
print(f"  {'TOTAL':<11}{total['parts']:>6}{total['lights']:>8}{total['shadow']:>8}{total['fx']:>5}")
