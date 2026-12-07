"""Ashfall Depot (map id `Ashfall`) greybox generator: the STORY Chapter 3 finale map (D-128), also a normal zombie map.

Original map: a burned-out rail depot and its foundry under a red dusk sky, where every town that dug up something it
shouldn't have shipped it to be burned. No layout, name or landmark from any Treyarch map. In-house primitives only.

Layout (X east, Z south, floor Y = 0, walls 16 tall):

    z  60 +--------------------------------------------------------+  north: foundry windows F1 F2
          |                 zone_foundry (Forge, finale)            |  F4 west / F5 east windows
    z 120 +----D6(power)---------------------------------D7---------+
          | zone_hall     |  zone_boiler (POWER)  |  zone_signal     |  H1 H2 west, S1 S2 east windows
          | (box, perks)  D3                      |  (signal point)  |
    z 200 +----D1---------+----------D4-----------+-------D5--------+
          | zone_platform  D2       zone_yard (freight yard)         |  P3 west, Y3 east windows
          | (START)       |                                          |
    z 260 +--P1------P2---+---------Y1------------------Y2----------+  south: platform + yard windows
          x 0            x 80                   x 140              x 180

Run (repo root):  python -I maps/ashfall/tools/build_greybox.py   (overwrites maps/ashfall/map/)
Check:            lune run tests/tools/validate_map.luau maps/ashfall/map
"""

import json
import math
import os
import shutil

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "map"))
if os.path.isdir(ROOT):
    shutil.rmtree(ROOT)

IDENT = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]  # look -Z (north)
FLIP = [[-1, 0, 0], [0, 1, 0], [0, 0, -1]]  # look +Z (south)
LOOK_E = [[0, 0, -1], [0, 1, 0], [1, 0, 0]]  # look +X
LOOK_W = [[0, 0, 1], [0, 1, 0], [-1, 0, 0]]  # look -X
UPRIGHT = [[0, -1, 0], [1, 0, 0], [0, 0, 1]]  # cylinder axis to world Y


def rgb(r, g, b):
    return [round(r / 255, 4), round(g / 255, 4), round(b / 255, 4)]


BRICK = rgb(92, 64, 54)
BRICK_DARK = rgb(60, 42, 36)
CONCRETE = rgb(104, 98, 92)
SOOT = rgb(40, 34, 32)
IRON = rgb(52, 50, 50)
RUST = rgb(112, 62, 40)
WOOD = rgb(84, 60, 42)
EMBER = rgb(255, 110, 40)
WARM = rgb(255, 214, 170)
SIGNAL_RED = rgb(255, 40, 30)
DECOR = dict(CastShadow=False, CanCollide=False, CanQuery=False, CanTouch=False)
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


def column(name, x, z, h, dia, **kw):
    return part(name, [x, h / 2, z], [h, dia, dia], rot=UPRIGHT, Shape="Cylinder", **kw)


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


H = 16
T = 2


def wall_x(name, x, z0, z1, openings=(), h=H, **kw):
    out, cur, k = [], z0, 0
    for za, zb, top in sorted(openings):
        if za > cur:
            out.append(box(f"{name}_{k}", x - T / 2, x + T / 2, 0, h, cur, za, **kw)); k += 1
        out.append(box(f"{name}_H{k}", x - T / 2, x + T / 2, top, h, za, zb, **kw)); k += 1
        cur = zb
    if cur < z1:
        out.append(box(f"{name}_{k}", x - T / 2, x + T / 2, 0, h, cur, z1, **kw))
    return out


def wall_z(name, z, x0, x1, openings=(), h=H, **kw):
    out, cur, k = [], x0, 0
    for xa, xb, top in sorted(openings):
        if xa > cur:
            out.append(box(f"{name}_{k}", cur, xa, 0, h, z - T / 2, z + T / 2, **kw)); k += 1
        out.append(box(f"{name}_H{k}", xa, xb, top, h, z - T / 2, z + T / 2, **kw)); k += 1
        cur = xb
    if cur < x1:
        out.append(box(f"{name}_{k}", cur, x1, 0, h, z - T / 2, z + T / 2, **kw))
    return out


# ------------------------------------------------------------------------------------------------ windows / doors
# id: (zone, x, z, inside)  inside = direction into the zone
WINDOWS = {
    "BAR-P1": ("zone_platform", 20, 260, "N"),
    "BAR-P2": ("zone_platform", 60, 260, "N"),
    "BAR-P3": ("zone_platform", 0, 230, "E"),
    "BAR-H1": ("zone_hall", 0, 140, "E"),
    "BAR-H2": ("zone_hall", 0, 180, "E"),
    "BAR-Y1": ("zone_yard", 120, 260, "N"),
    "BAR-Y2": ("zone_yard", 160, 260, "N"),
    "BAR-Y3": ("zone_yard", 180, 230, "W"),
    "BAR-S1": ("zone_signal", 180, 150, "W"),
    "BAR-S2": ("zone_signal", 180, 185, "W"),
    "BAR-F1": ("zone_foundry", 30, 60, "S"),
    "BAR-F2": ("zone_foundry", 150, 60, "S"),
    "BAR-F4": ("zone_foundry", 0, 90, "E"),
    "BAR-F5": ("zone_foundry", 180, 90, "W"),
}
DOORS = {
    # id: (kind, zoneA, zoneB, requires, wall axis, centre)
    "D1": ("door", "zone_platform", "zone_hall", "", "z", (40, 200)),
    "D2": ("debris", "zone_platform", "zone_yard", "", "x", (80, 230)),
    "D3": ("door", "zone_hall", "zone_boiler", "", "x", (80, 160)),
    "D4": ("door", "zone_yard", "zone_boiler", "", "z", (110, 200)),
    "D5": ("debris", "zone_yard", "zone_signal", "", "z", (160, 200)),
    "D6": ("door", "zone_hall", "zone_foundry", "power_on", "z", (40, 120)),
    "D7": ("door", "zone_signal", "zone_foundry", "", "z", (160, 120)),
}


def openings_on(axis, const):
    out = []
    for _bid, (_zone, x, z, ins) in WINDOWS.items():
        if axis == "z" and z == const and ins in ("N", "S"):
            out.append((x - 5, x + 5, 8))
        if axis == "x" and x == const and ins in ("E", "W"):
            out.append((z - 5, z + 5, 8))
    for _did, (_k, _a, _b, _r, ax, (cx, cz)) in DOORS.items():
        if ax == axis == "z" and cz == const:
            out.append((cx - 5, cx + 5, 12))
        if ax == axis == "x" and cx == const:
            out.append((cz - 5, cz + 5, 12))
    return out


GEO = []
# ground outside (window spawns stand on it) and zone floors
GEO.append(box("Ground", -90, 270, -1, 0, -30, 330, color=rgb(54, 40, 34), material="Ground"))
FLOORS = [
    ("Floor_Platform", 0, 80, 200, 260, rgb(100, 94, 88), "Concrete"),
    ("Floor_Yard", 80, 180, 200, 260, rgb(70, 60, 52), "Pebble"),
    ("Floor_Hall", 0, 80, 120, 200, rgb(96, 70, 52), "WoodPlanks"),
    ("Floor_Boiler", 80, 140, 120, 200, rgb(70, 68, 66), "DiamondPlate"),
    ("Floor_Signal", 140, 180, 120, 200, rgb(80, 74, 68), "Concrete"),
    ("Floor_Foundry", 0, 180, 60, 120, rgb(58, 50, 46), "Slate"),
]
for name, x0, x1, z0, z1, col, mat in FLOORS:
    GEO.append(box(name, x0, x1, 0, 0.2, z0, z1, color=col, material=mat))
# outer walls
GEO += wall_z("WallN", 60, -1, 181, openings_on("z", 60), h=24, color=BRICK_DARK, material="Brick")
GEO += wall_z("WallS", 260, -1, 181, openings_on("z", 260), color=BRICK, material="Brick")
GEO += wall_x("WallW", 0, 60, 260, openings_on("x", 0), color=BRICK, material="Brick")
GEO += wall_x("WallE", 180, 60, 260, openings_on("x", 180), color=BRICK, material="Brick")
# inner walls
GEO += wall_z("Wall200", 200, 0, 180, openings_on("z", 200), color=CONCRETE)
GEO += wall_z("Wall120", 120, 0, 180, openings_on("z", 120), h=24, color=BRICK_DARK, material="Brick")
GEO += wall_x("Wall80", 80, 120, 260, openings_on("x", 80), color=CONCRETE)
GEO += wall_x("Wall140", 140, 120, 200, (), color=CONCRETE)
# roofs over the hall and the boiler house (the yard, platform and signal point are open to the red sky)
GEO.append(box("Roof_Hall", 0, 80, H, H + 1, 120, 200, color=SOOT, material="CorrodedMetal"))
GEO.append(box("Roof_Boiler", 80, 140, H, H + 1, 120, 200, color=SOOT, material="CorrodedMetal"))
GEO.append(box("Roof_Foundry", 0, 180, 24, 25, 60, 120, color=SOOT, material="CorrodedMetal"))

# ------------------------------------------------------------------------------------------------ set dressing
PROPS = []
# platform: canopy pillars along the south edge (thin: they do not block), benches, a clock
for x in (12, 32, 52, 72):
    PROPS.append(column(f"CanopyPost_{x}", x, 250, 12, 0.8, color=IRON, material="Metal"))
PROPS.append(box("Canopy", 2, 78, 12, 12.5, 244, 256, color=RUST, material="CorrodedMetal", **DECOR))
for x in (22, 46):
    PROPS.append(box(f"Bench_{x}", x - 3, x + 3, 0.2, 1.2, 236, 237.5, color=WOOD, material="WoodPlanks", **LOW))
PROPS.append(part("StationClock", [40, 10, 201.3], [3, 3, 0.4], color=rgb(230, 220, 200), material="SmoothPlastic", **DECOR))
# outside the south wall: the rail line and a burned train (seen through the windows)
for z in (292, 298):
    PROPS.append(box(f"Rail_{z}", -100, 280, 0, 0.4, z - 0.2, z + 0.2, color=IRON, material="Metal", **DECOR))
PROPS.append(box("WreckEngine", 20, 44, 0, 9, 290, 300, color=SOOT, material="CorrodedMetal"))
PROPS.append(box("WreckCar", 51, 79, 0, 8, 290, 300, color=rgb(70, 36, 26), material="CorrodedMetal"))
PROPS.append(box("WreckCar2", 110, 138, 0, 8, 290, 300, color=rgb(60, 32, 24), material="CorrodedMetal"))
# yard: crates and a boxcar (paths kept 12+ wide)
for i, (x, z) in enumerate([(100, 215), (106, 248), (150, 218), (170, 246)]):
    PROPS.append(box(f"Crate_{i}", x - 3, x + 3, 0, 5, z - 3, z + 3, color=WOOD, material="WoodPlanks"))
PROPS.append(box("Boxcar", 120, 146, 0, 8, 228, 236, color=RUST, material="CorrodedMetal"))
# hall: ticket counter and pews
PROPS.append(box("Counter", 4, 28, 0, 3.5, 124, 128, color=WOOD, material="WoodPlanks"))
for z in (150, 165, 180):
    PROPS.append(box(f"Pew_{z}", 16, 34, 0.2, 1.3, z, z + 2, color=WOOD, material="WoodPlanks", **LOW))
    PROPS.append(box(f"Pew2_{z}", 46, 64, 0.2, 1.3, z, z + 2, color=WOOD, material="WoodPlanks", **LOW))
# boiler house: the boiler (the Engine's power line), pipes
PROPS.append(part("Boiler", [110, 5, 160], [12, 10, 12], color=IRON, material="Metal", rot=UPRIGHT, Shape="Cylinder"))
PROPS.append(box("BoilerFire", 104, 116, 1, 4, 153.8, 154.2, color=EMBER, material="Neon", **DECOR))
for x in (90, 130):
    PROPS.append(column(f"Pipe_{x}", x, 125, 16, 1.4, color=RUST, material="Metal"))
# signal point: the signal tower (a mast with three lamps) in the middle, the hold circle stands around it
PROPS.append(column("SignalMast", 160, 160, 22, 1.2, color=IRON, material="Metal"))
for k, y in enumerate((14, 17, 20)):
    PROPS.append(part(f"SignalLamp_{k}", [160, y, 159.2], [1.4, 1.4, 0.6], color=SIGNAL_RED, material="Neon", **DECOR))
# foundry: the furnace (north wall, the story's finale), two crucibles, chains
PROPS.append(box("Furnace", 75, 105, 0, 16, 61, 68, color=SOOT, material="Metal"))
PROPS.append(box("FurnaceMouth", 82, 98, 2, 10, 67.9, 68.3, color=EMBER, material="Neon", **DECOR))
for x in (40, 140):
    PROPS.append(part(f"Crucible_{x}", [x, 3, 85], [6, 7, 7], color=IRON, material="Metal", rot=UPRIGHT, Shape="Cylinder"))
    PROPS.append(part(f"Molten_{x}", [x, 6.1, 85], [0.2, 6, 6], color=EMBER, material="Neon", rot=UPRIGHT, Shape="Cylinder", **DECOR))
for x in (20, 60, 120, 160):
    PROPS.append(box(f"Chain_{x}", x - 0.15, x + 0.15, 12, 24, 100 - 0.15, 100 + 0.15, color=IRON, material="Metal", **DECOR))
# red sky glow far away
PROPS.append(part("RedSun", [90, 60, -200], [60, 60, 60], color=rgb(255, 80, 40), material="Neon", Shape="Ball", **DECOR))

# ------------------------------------------------------------------------------------------------ lights
LIGHTS = []


def lamp(name, pos, color, brightness, rng, shadows=False, size=(0.8, 0.8, 0.8)):
    p = part(name, pos, size, color=color, material="Neon", **DECOR)
    p["children"] = [{"className": "PointLight", "properties": {"Brightness": brightness, "Range": rng,
                                                              "Color": color, "Shadows": shadows}}]
    return p


for x in (12, 32, 52, 72):
    LIGHTS.append(lamp(f"PlatformLamp_{x}", [x, 11.5, 250], rgb(255, 180, 110), 1.4, 22, shadows=x == 32))
for x, z in [(20, 140), (60, 140), (20, 185), (60, 185)]:
    LIGHTS.append(lamp(f"HallLamp_{x}_{z}", [x, 15, z], rgb(255, 200, 150), 1.2, 24, shadows=(x, z) == (20, 140)))
for x, z in [(100, 215), (150, 245), (120, 205)]:
    LIGHTS.append(lamp(f"YardLamp_{x}_{z}", [x, 9, z], rgb(255, 150, 90), 1.6, 30))
LIGHTS.append(lamp("BoilerGlow", [110, 3, 152], EMBER, 2.5, 30, shadows=True))
LIGHTS.append(lamp("BoilerLamp", [95, 15, 190], rgb(255, 210, 160), 1, 22))
LIGHTS.append(lamp("SignalGlow", [160, 17, 158], SIGNAL_RED, 2.5, 40))
LIGHTS.append(lamp("FurnaceGlow", [90, 6, 70], EMBER, 3.5, 60, shadows=True, size=(2, 2, 2)))
for x in (40, 140):
    LIGHTS.append(lamp(f"CrucibleGlow_{x}", [x, 8, 85], EMBER, 1.8, 26))
# warm white over every buyable is added with the slots below

# ------------------------------------------------------------------------------------------------ markers
MARK = dict(material="SmoothPlastic", CanCollide=False, CanTouch=False, CanQuery=False, CastShadow=False, Transparency=0.7)


def marker(name, pos, size, color, tag, attrs, rot=None):
    m = part(name, pos, size, color=color, rot=rot, **MARK)
    if tag:
        m["properties"]["Tags"] = [tag]
    m["attributes"] = attrs
    return m


def flags(*doors):
    return ",".join(f"ash_{d.lower()}_open" for d in doors)


ZONE_BLUE = [0.0, 0.4, 1.0]
zones = [
    marker("zone_platform_V1", [40, 10, 230], [80, 20, 60], ZONE_BLUE, "Zone",
           {"ZoneId": "zone_platform", "IsStartZone": True, "EnableFlag": ""}),
    marker("zone_hall_V1", [40, 10, 160], [80, 20, 80], ZONE_BLUE, "Zone",
           {"ZoneId": "zone_hall", "IsStartZone": False, "EnableFlag": flags("D1", "D3", "D6")}),
    marker("zone_yard_V1", [130, 10, 230], [100, 20, 60], ZONE_BLUE, "Zone",
           {"ZoneId": "zone_yard", "IsStartZone": False, "EnableFlag": flags("D2", "D4", "D5")}),
    marker("zone_boiler_V1", [110, 10, 160], [60, 20, 80], ZONE_BLUE, "Zone",
           {"ZoneId": "zone_boiler", "IsStartZone": False, "EnableFlag": flags("D3", "D4")}),
    marker("zone_signal_V1", [160, 10, 160], [40, 20, 80], ZONE_BLUE, "Zone",
           {"ZoneId": "zone_signal", "IsStartZone": False, "EnableFlag": flags("D5", "D7")}),
    marker("zone_foundry_V1", [90, 12, 90], [180, 24, 60], ZONE_BLUE, "Zone",
           {"ZoneId": "zone_foundry", "IsStartZone": False, "EnableFlag": flags("D6", "D7")}),
]
write("Markers/Zones.model.json", folder(zones))

INSIDE_VEC = {"E": (1, 0), "W": (-1, 0), "S": (0, 1), "N": (0, -1)}
FACING = {"E": LOOK_E, "W": LOOK_W, "S": FLIP, "N": IDENT}

RED = [1.0, 0.15, 0.15]
spawn_defs = []
for bid, (zone, x, z, ins) in WINDOWS.items():
    dx, dz = INSIDE_VEC[ins]
    lx, lz = (0, 1) if dx else (1, 0)
    for k, side in enumerate((-3.5, 3.5)):
        spawn_defs.append((f"ZS-{bid[4:]}{k + 1}", zone, "window", bid, x - dx * 10 + lx * side, z - dz * 10 + lz * side,
                           FACING[ins]))
RISERS = [
    ("ZS-PR1", "zone_platform", 60, 216, IDENT),
    ("ZS-HR1", "zone_hall", 40, 145, FLIP),
    ("ZS-HR2", "zone_hall", 66, 172, LOOK_W),
    ("ZS-YR1", "zone_yard", 132, 214, FLIP),
    ("ZS-YR2", "zone_yard", 158, 236, LOOK_W),
    ("ZS-BR1", "zone_boiler", 96, 186, IDENT),
    ("ZS-BR2", "zone_boiler", 128, 140, FLIP),
    ("ZS-SR1", "zone_signal", 150, 132, FLIP),
    ("ZS-FR1", "zone_foundry", 60, 100, IDENT),
    ("ZS-FR2", "zone_foundry", 120, 100, IDENT),
    ("ZS-FR3", "zone_foundry", 165, 75, LOOK_W),
]
for sid, zone, x, z, rot in RISERS:
    spawn_defs.append((sid, zone, "riser", None, x, z, rot))
spawns = []
for sid, zone, kind, bar, x, z, rot in spawn_defs:
    attrs = {"SpawnId": sid, "ZoneId": zone, "Kind": kind}
    if bar:
        attrs["BarricadeId"] = bar
    spawns.append(marker(sid, [x, 0.5, z], [2, 1, 2], RED, "ZombieSpawn", attrs, rot))
write("Markers/ZombieSpawns.model.json", folder(spawns))

GREEN = [0.1, 0.8, 0.2]
PS_POS = [(14, 222), (14, 230), (14, 238), (22, 230)]
ps = [marker(f"PS-{i}", [x, 0.5, z], [2, 1, 2], GREEN, "PlayerSpawn",
             {"SpawnId": f"PS-{i}", "ZoneId": "zone_platform", "Order": i}, rot=LOOK_E)
      for i, (x, z) in enumerate(PS_POS, start=1)]
write("Markers/PlayerSpawns.model.json", folder(ps))

doors = []
DOOR_LOOK = {"door": (rgb(70, 48, 34), "WoodPlanks"), "debris": (rgb(84, 70, 60), "Slate")}
for did, (kind, za, zb, req, axis, (cx, cz)) in DOORS.items():
    color, mat = DOOR_LOOK[kind]
    if did == "D6":
        color, mat = rgb(60, 14, 16), "CorrodedMetal"
    size = [10, 12, T + 0.5] if axis == "z" else [T + 0.5, 12, 10]
    d = part(did, [cx, 6, cz], size, color=color, material=mat)
    d["properties"]["Tags"] = ["Door"]
    d["attributes"] = {"DoorId": did, "Kind": kind, "ZoneA": za, "ZoneB": zb, "Flag": f"ash_{did.lower()}_open",
                       "OneWay": False, "CostKey": f"DOOR_COST_CHB_{did}"}
    if req:
        d["attributes"]["RequiresFlag"] = req
    doors.append(d)
write("Markers/Doors.model.json", folder(doors))

YELLOW = [1.0, 0.85, 0.0]
WALL_KEY = "WALLBUY_COST_RARITY"
slot_defs = [
    ("WB-P1", "zone_platform", "wallbuy", "wasp_mp", WALL_KEY, [60, 4, 201.5], [5, 4, 1], FLIP),
    ("PK-1", "zone_platform", "perk", "perk_revive", "PERK_COST_REVIVE", [70, 3.5, 210], [4, 7, 3], LOOK_W),
    ("WB-H1", "zone_hall", "wallbuy", "harrow_smg", WALL_KEY, [78.5, 4, 140], [5, 4, 1], LOOK_W),
    ("PK-2", "zone_hall", "perk", "perk_reload", "PERK_COST_RELOAD", [2.5, 3.5, 160], [4, 7, 3], LOOK_E),
    ("BOX-1", "zone_hall", "box", None, "BOX_COST_CHB", [66, 1.5, 123.5], [6, 3, 3], FLIP),
    ("MB-1", "zone_hall", "meleebuy", None, "MELEE_UPGRADE_COST", [78.5, 4, 180], [5, 4, 1], LOOK_W),
    ("MINE-1", "zone_hall", "minebuy", None, "MINE_COST", [78.5, 4, 188], [5, 4, 1], LOOK_W),
    ("WB-Y1", "zone_yard", "wallbuy", "ridgeback_ar", WALL_KEY, [132, 4, 201.5], [5, 4, 1], FLIP),
    ("PK-3", "zone_yard", "perk", "perk_firerate", "PERK_COST_FIRERATE", [177.5, 3.5, 210], [4, 7, 3], LOOK_W),
    ("TR-1", "zone_yard", "trap", None, "TRAP_COST", [100, 4, 232], [10, 8, 10], IDENT),
    ("PWR-1", "zone_boiler", "power", None, "POWER_COST", [110, 4, 121.5], [3, 5, 1], FLIP),
    ("WB-B1", "zone_boiler", "wallbuy", "bastion_ar", WALL_KEY, [82, 4, 136], [5, 4, 1], LOOK_E),
    ("PK-4", "zone_boiler", "perk", "perk_health", "PERK_COST_HEALTH", [137.5, 3.5, 160], [4, 7, 3], LOOK_W),
    ("PK-5", "zone_boiler", "perk", "perk_stamina", "PERK_COST_STAMINA", [92, 3.5, 197.5], [4, 7, 3], IDENT),
    ("PK-6", "zone_signal", "perk", "perk_thirdgun", "PERK_COST_THIRDGUN", [148, 3.5, 122.5], [4, 7, 3], FLIP),
    ("WB-S1", "zone_signal", "wallbuy", "gravel_12", WALL_KEY, [178.5, 4, 167], [5, 4, 1], LOOK_W),
    ("BOX-2", "zone_signal", "box", None, "BOX_COST_CHB", [146, 1.5, 197.5], [6, 3, 3], IDENT),
    ("FORGE-1", "zone_foundry", "upgrade", None, "UPGRADE_COST_CHB", [90, 2.5, 72], [6, 5, 4], FLIP),
    ("PK-7", "zone_foundry", "perk", "perk_shock", "PERK_COST_SHOCK", [70, 3.5, 117.5], [4, 7, 3], IDENT),
    ("PK-8", "zone_foundry", "perk", "perk_silk", "PERK_COST_SILK", [110, 3.5, 117.5], [4, 7, 3], IDENT),
    ("PK-9", "zone_foundry", "perk", "perk_random", "PERK_COST_RANDOM", [2.5, 3.5, 75], [4, 7, 3], LOOK_E),
    ("WB-F1", "zone_foundry", "wallbuy", "quartet_sg", WALL_KEY, [178.5, 4, 75], [5, 4, 1], LOOK_W),
    ("WB-F2", "zone_foundry", "wallbuy", "hushline_pdw", WALL_KEY, [1.5, 4, 105], [5, 4, 1], LOOK_E),
    ("BOX-3", "zone_foundry", "box", None, "BOX_COST_CHB", [130, 1.5, 63.5], [6, 3, 3], FLIP),
]
slots = []
for sid, zone, kind, item, key, pos, size, rot in slot_defs:
    attrs = {"SlotId": sid, "ZoneId": zone, "Kind": kind, "CostKey": key}
    if item:
        attrs["ItemId"] = item
    slots.append(marker(sid, pos, size, YELLOW, "InteractSlot", attrs, rot))
    if kind in ("wallbuy", "perk", "box", "power", "upgrade"):
        LIGHTS.append(lamp(f"BuyLight_{sid}", [pos[0], 9, pos[2]], WARM, 0.8, 12, size=(0.3, 0.3, 0.3)))
write("Markers/InteractSlots.model.json", folder(slots))

HZ_ORANGE = [1.0, 0.47, 0.12]
hazards = [marker("HZ-F1", [90, 4, 72], [32, 8, 6], HZ_ORANGE, "Hazard",
                  {"HazardId": "HZ-F1", "Kind": "fire", "ZoneId": "zone_foundry"})]
# the hazard strip sits in front of the furnace mouth, behind the Forge; keep the Forge reachable from the south
hazards[0]["properties"]["CFrame"]["CFrame"]["position"] = [90, 4, 66]
hazards[0]["properties"]["Size"] = [16, 8, 2]
write("Markers/Hazards.model.json", folder(hazards))

INSIDE = {"E": (IDENT, (1, 0)), "W": (FLIP, (-1, 0)), "S": (LOOK_E, (0, 1)), "N": (LOOK_W, (0, -1))}


def barricade(bid, zone, cx, cz, inside):
    rot, (dx, dz) = INSIDE[inside]
    frame_id = "ash_" + bid.lower().replace("-", "_") + "_frame"
    frame = part("Frame", [cx, 4, cz], [5, 8, 10], color=[1.0, 0.55, 0.0], material="SmoothPlastic", rot=rot,
                 CanCollide=False, CanTouch=False, CanQuery=False, CastShadow=False, Transparency=0.7)
    frame["id"] = frame_id
    ident = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]
    frame["children"] = [
        {"name": "RepairPoint", "className": "Attachment", "properties": {"CFrame": {"CFrame": {"position": [7.5, -1, 0], "orientation": ident}}}},
        {"name": "AttackSpot1", "className": "Attachment", "properties": {"CFrame": {"CFrame": {"position": [-5.5, -1, 0], "orientation": ident}}}},
        {"name": "AttackSpot2", "className": "Attachment", "properties": {"CFrame": {"CFrame": {"position": [-5.5, -1, -4], "orientation": ident}}}},
        {"name": "AttackSpot3", "className": "Attachment", "properties": {"CFrame": {"CFrame": {"position": [-5.5, -1, 4], "orientation": ident}}}},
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
    return {"className": "Model", "properties": {"Tags": ["Barricade"]},
            "attributes": {"BarricadeId": bid, "ZoneId": zone, "Rojo_Target_PrimaryPart": frame_id},
            "children": children}


for bid, (zone, x, z, ins) in WINDOWS.items():
    model = barricade(bid, zone, x, z, ins)
    write(f"Markers/{bid}/init.meta.json", {"className": "Model", "properties": model["properties"],
                                             "attributes": model["attributes"]})
    for child in model["children"]:
        write(f"Markers/{bid}/{child['name']}.model.json", {k: v for k, v in child.items() if k != "name"})

write("SpawnLocation.model.json", {
    "className": "SpawnLocation",
    "properties": {
        "Anchored": True, "CanCollide": False, "CanTouch": False, "CanQuery": False, "Transparency": 1,
        "Neutral": True, "Duration": 0, "Size": [6, 0.2, 6],
        "CFrame": {"CFrame": {"position": [16, 0.3, 230], "orientation": LOOK_E}},
    },
})
write("Geometry.model.json", folder(GEO))
write("Props.model.json", folder(PROPS))
write("Lights.model.json", folder(LIGHTS))
write("init.meta.json", {"attributes": {"MapId": "Ashfall"}})
n_parts = len(GEO) + len(PROPS) + len(LIGHTS)
print(f"wrote {ROOT}: {len(GEO)} geometry, {len(PROPS)} props, {len(LIGHTS)} lights, {len(zones)} zones, "
      f"{len(spawns)} spawns, {len(doors)} doors, {len(WINDOWS)} barricades, {len(slots)} slots ({n_parts} parts)")
