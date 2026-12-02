"""Zone-7 (internal id `chernobyl`) prototype-slice greybox generator.

Writes Rojo `.model.json` files under maps/chernobyl/map/ from the APPROVED paper plan (maps/chernobyl/plan.md, D-017),
section 13 prototype slice: zone_checkpoint (start) + zone_street + zone_admin, doors D1-D3, D4/D5 as sealed walls.
Also writes the lighting (plan section 9, step 9) and the detail props (plan section 10, step 10).

Everything is in-house Roblox primitives (D-016). Coordinates are the plan's studs: X east, Z south, Y up, floor Y = 0.
Rotation matrices are rows (Rojo `orientation`); LookVector = -(third column).

Run:  python -I maps/chernobyl/tools/build_greybox.py   (from the repo root; overwrites maps/chernobyl/map/)
"""

import json
import math
import os
import shutil

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "map"))
if os.path.isdir(ROOT):
    shutil.rmtree(ROOT)  # generated output only: everything under map/ is rebuilt from this script

# --- rotations (rows) --------------------------------------------------------------------------------------------
IDENT = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]  # look -Z (north)
FLIP = [[-1, 0, 0], [0, 1, 0], [0, 0, -1]]  # look +Z (south)
LOOK_E = [[0, 0, -1], [0, 1, 0], [1, 0, 0]]  # look +X (east)
LOOK_W = [[0, 0, 1], [0, 1, 0], [-1, 0, 0]]  # look -X (west)


def yaw(deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return [[round(c, 6), 0, round(s, 6)], [0, 1, 0], [round(-s, 6), 0, round(c, 6)]]


# --- colours / materials -----------------------------------------------------------------------------------------
def rgb(r, g, b):
    return [round(r / 255, 4), round(g / 255, 4), round(b / 255, 4)]


CONCRETE = rgb(120, 124, 128)
CONCRETE_DARK = rgb(84, 88, 94)
ASPHALT = rgb(52, 54, 58)
BRICK = rgb(110, 92, 84)
METAL = rgb(92, 98, 104)
RUST = rgb(120, 78, 54)
WOOD = rgb(140, 115, 90)
SEALED = rgb(60, 50, 46)
FENCE = rgb(100, 104, 100)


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


def folder(children):
    return {"className": "Folder", "children": children}


def write(rel, data):
    path = os.path.join(ROOT, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", newline="\n", encoding="utf-8") as f:
        json.dump(data, f, indent=2)
        f.write("\n")


def wall_x(name, x, z0, z1, h, t, openings=(), **kw):
    """Wall along Z at constant X (thickness t in X). openings: (za, zb, top) gaps from the floor."""
    out, cur, k = [], z0, 0
    for za, zb, top in sorted(openings):
        if za > cur:
            out.append(box(f"{name}_{k}", x - t / 2, x + t / 2, 0, h, cur, za, **kw)); k += 1
        if top < h:
            out.append(box(f"{name}_H{k}", x - t / 2, x + t / 2, top, h, za, zb, **kw)); k += 1
        cur = zb
    if cur < z1:
        out.append(box(f"{name}_{k}", x - t / 2, x + t / 2, 0, h, cur, z1, **kw))
    return out


def wall_z(name, z, x0, x1, h, t, openings=(), **kw):
    """Wall along X at constant Z (thickness t in Z). openings: (xa, xb, top)."""
    out, cur, k = [], x0, 0
    for xa, xb, top in sorted(openings):
        if xa > cur:
            out.append(box(f"{name}_{k}", cur, xa, 0, h, z - t / 2, z + t / 2, **kw)); k += 1
        if top < h:
            out.append(box(f"{name}_H{k}", xa, xb, top, h, z - t / 2, z + t / 2, **kw)); k += 1
        cur = xb
    if cur < x1:
        out.append(box(f"{name}_{k}", cur, x1, 0, h, z - t / 2, z + t / 2, **kw))
    return out


# ================================================================================================================
# 1. GEOMETRY (greybox, step 6)
# ================================================================================================================
G = []
# ground + zone floors (top of zone floors at Y 0; base ground slightly lower so nothing z-fights)
G.append(box("Ground", 20, 300, -1.05, -0.05, 160, 420, color=rgb(58, 60, 56), material="Ground"))
G.append(box("Floor_Checkpoint", 100, 260, -0.2, 0, 340, 400, color=CONCRETE, material="Concrete"))
G.append(box("Floor_Street", 160, 260, -0.2, 0, 180, 340, color=ASPHALT, material="Asphalt"))
G.append(box("Floor_Admin", 60, 160, -0.2, 0, 200, 340, color=rgb(96, 92, 88), material="Slate"))

# --- checkpoint perimeter fence (12 tall) ---
FENCE_KW = dict(color=FENCE, material="DiamondPlate")
G += wall_z("Fence_Checkpoint_S", 400, 100, 260, 12, 2, **FENCE_KW)
G += wall_x("Fence_Checkpoint_W", 100, 340, 400, 12, 2, openings=[(360, 370, 8)], **FENCE_KW)  # BAR-G1
G += wall_x("Booth_Checkpoint_E", 260, 340, 400, 12, 2, openings=[(365, 375, 8)], **FENCE_KW)  # BAR-G2
G += wall_z("Fence_Street_S", 340, 160, 260, 12, 2, openings=[(205, 215, 12)], **FENCE_KW)  # D1 (debris)

# --- guard hut (loop obstacle, 20 x 14, 12 tall) ---
G.append(box("GuardHut", 160, 180, 0, 12, 363, 377, color=rgb(132, 120, 98), material="Brick"))
G.append(box("GuardHut_Roof", 158, 182, 12, 13, 361, 379, color=RUST, material="CorrodedMetal"))

# --- street facades (24 tall) ---
FACADE = dict(color=BRICK, material="Brick")
G += wall_x("Facade_Street_E", 260, 180, 340, 24, 4, openings=[(315, 325, 8)], **FACADE)  # BAR-S1
G += wall_z("Facade_Street_N", 180, 160, 260, 24, 4, **FACADE)
G += wall_x("Facade_Street_W", 160, 180, 200, 24, 4, **FACADE)
G.append(box("Sealed_D4", 257.9, 258.2, 0, 12, 225, 235, color=SEALED, material="CorrodedMetal"))  # D4 locked (not in slice)
# vehicle median block (≥ 6 tall so nobody mantles it; dressed as wrecks in the detail pass)
G.append(box("Median_Core", 203, 217, 0, 7, 222, 298, color=rgb(70, 66, 60), material="CorrodedMetal", Transparency=1))
G.append(box("Median_Rubble", 204, 216, 0, 1.2, 223, 297, color=rgb(78, 74, 66), material="Slate"))

# --- admin building (indoor, ceiling 18) ---
ADMIN = dict(color=CONCRETE_DARK, material="Concrete")
G += wall_x("Admin_W", 60, 200, 340, 18, 4, openings=[(245, 255, 8), (305, 315, 8)], **ADMIN)  # BAR-A1, BAR-A2
G += wall_z("Admin_N", 200, 60, 160, 18, 4, **ADMIN)
G.append(box("Sealed_D5", 100, 120, 0, 12, 201.9, 202.2, color=SEALED, material="CorrodedMetal"))  # D5 locked
G += wall_x("Admin_E", 160, 200, 340, 18, 4, openings=[(250, 260, 12)], **ADMIN)  # D3
G += wall_z("Admin_S", 340, 60, 160, 18, 4, openings=[(115, 125, 12)], **ADMIN)  # D2
G.append(box("Admin_Roof", 58, 162, 18, 19, 198, 342, color=CONCRETE_DARK, material="Concrete"))
G.append(box("Admin_Core", 96, 136, 0, 18, 240, 300, color=rgb(104, 100, 96), material="Concrete"))  # stair/records core
# records room (side room, fire hazard HZ-F1): south wall with a doorway, east wall solid
G += wall_z("Records_S", 222, 60, 84, 18, 2, openings=[(70, 78, 10)], **ADMIN)
G += wall_x("Records_E", 84, 200, 222, 18, 2, **ADMIN)

# --- zombie spawn pockets (behind each barricade, zombies only) ---
POCKET = dict(color=rgb(70, 72, 70), material="Concrete")


def pocket(name, x0, x1, z0, z1, open_side):
    """Three walls + roof around a pocket; open_side is the side that touches the barricade wall."""
    out = []
    h = 12
    if open_side != "W":
        out.append(box(f"{name}_W", x0 - 1, x0, 0, h, z0, z1, **POCKET))
    if open_side != "E":
        out.append(box(f"{name}_E", x1, x1 + 1, 0, h, z0, z1, **POCKET))
    out.append(box(f"{name}_N", x0 - 1, x1 + 1, 0, h, z0 - 1, z0, **POCKET))
    out.append(box(f"{name}_S", x0 - 1, x1 + 1, 0, h, z1, z1 + 1, **POCKET))
    out.append(box(f"{name}_Roof", x0 - 1, x1 + 1, h, h + 1, z0 - 1, z1 + 1, **POCKET))
    return out


G += pocket("Pocket_G1", 82, 99, 352, 380, "E")
G += pocket("Pocket_G2", 261, 280, 358, 384, "W")
G += pocket("Pocket_S1", 262, 282, 304, 336, "W")
G += pocket("Pocket_A1", 40, 58, 238, 266, "E")
G += pocket("Pocket_A2", 40, 58, 296, 322, "E")

write("Geometry.model.json", folder(G))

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
zones = [
    marker("zone_checkpoint_V1", [180, 10, 370], [160, 20, 60], ZONE_BLUE, "Zone",
           {"ZoneId": "zone_checkpoint", "IsStartZone": True, "EnableFlag": ""}),
    marker("zone_street_V1", [210, 15, 260], [100, 30, 160], ZONE_BLUE, "Zone",
           {"ZoneId": "zone_street", "IsStartZone": False, "EnableFlag": "chb_d1_open,chb_d3_open"}),
    marker("zone_admin_V1", [110, 9, 270], [100, 18, 140], ZONE_BLUE, "Zone",
           {"ZoneId": "zone_admin", "IsStartZone": False, "EnableFlag": "chb_d2_open,chb_d3_open"}),
]
write("Markers/Zones.model.json", folder(zones))

RED = [1.0, 0.15, 0.15]
spawn_defs = [
    # id, zone, kind, barricade, x, z, facing
    ("ZS-G1", "zone_checkpoint", "window", "BAR-G1", 90, 358, LOOK_E),
    ("ZS-G2", "zone_checkpoint", "window", "BAR-G1", 90, 375, LOOK_E),
    ("ZS-G3", "zone_checkpoint", "window", "BAR-G2", 272, 372, LOOK_W),
    ("ZS-G4", "zone_checkpoint", "riser", None, 125, 385, IDENT),
    ("ZS-S1", "zone_street", "window", "BAR-S1", 272, 313, LOOK_W),
    ("ZS-S2", "zone_street", "window", "BAR-S1", 272, 328, LOOK_W),
    ("ZS-S3", "zone_street", "riser", None, 180, 230, IDENT),
    ("ZS-S4", "zone_street", "riser", None, 250, 220, IDENT),
    ("ZS-A1", "zone_admin", "window", "BAR-A1", 48, 245, LOOK_E),
    ("ZS-A2", "zone_admin", "window", "BAR-A1", 48, 258, LOOK_E),
    ("ZS-A3", "zone_admin", "window", "BAR-A2", 48, 310, LOOK_E),
    ("ZS-A4", "zone_admin", "riser", None, 120, 215, IDENT),
]
spawns = []
for sid, zone, kind, bar, x, z, rot in spawn_defs:
    attrs = {"SpawnId": sid, "ZoneId": zone, "Kind": kind}
    if bar:
        attrs["BarricadeId"] = bar
    spawns.append(marker(sid, [x, 0.5, z], [2, 1, 2], RED, "ZombieSpawn", attrs, rot))
write("Markers/ZombieSpawns.model.json", folder(spawns))

GREEN = [0.1, 0.8, 0.2]
ps = [
    marker(f"PS-{i}", [x, 0.5, z], [2, 1, 2], GREEN, "PlayerSpawn", {"SpawnId": f"PS-{i}", "ZoneId": "zone_checkpoint", "Order": i})
    for i, (x, z) in enumerate([(220, 390), (232, 390), (244, 390), (232, 380)], start=1)
]
write("Markers/PlayerSpawns.model.json", folder(ps))

# doors are the visible blocking parts themselves (like the test arena's DOOR-1)
doors = []
for did, kind, za, zb, flag, key, pos, size, color, mat in [
    ("D1", "debris", "zone_checkpoint", "zone_street", "chb_d1_open", "DOOR_COST_CHB_D1", [210, 6, 340], [10, 12, 3], rgb(96, 84, 72), "Slate"),
    ("D2", "door", "zone_checkpoint", "zone_admin", "chb_d2_open", "DOOR_COST_CHB_D2", [120, 6, 340], [10, 12, 4.5], rgb(80, 86, 92), "DiamondPlate"),
    ("D3", "door", "zone_street", "zone_admin", "chb_d3_open", "DOOR_COST_CHB_D3", [160, 6, 255], [4.5, 12, 10], rgb(80, 86, 92), "DiamondPlate"),
]:
    d = part(did, pos, size, color=color, material=mat)
    d["properties"]["Tags"] = ["Door"]
    d["attributes"] = {"DoorId": did, "Kind": kind, "ZoneA": za, "ZoneB": zb, "Flag": flag, "OneWay": False, "CostKey": key}
    doors.append(d)
write("Markers/Doors.model.json", folder(doors))

YELLOW = [1.0, 0.85, 0.0]
slots = []
for sid, zone, kind, item, key, pos, size, rot in [
    ("WB-G1", "zone_checkpoint", "wallbuy", "harrow_smg", "WALLBUY_COST_CHB_G1", [170, 4, 377.5], [5, 4, 1], FLIP),
    ("WB-S1", "zone_street", "wallbuy", "bastion_ar", "WALLBUY_COST_CHB_S1", [257.5, 4, 290], [5, 4, 1], LOOK_W),
    ("WB-A1", "zone_admin", "wallbuy", "warden_dmr", "WALLBUY_COST_CHB_A1", [80, 4, 337.5], [5, 4, 1], IDENT),
    ("PK-1", "zone_checkpoint", "perk", "perk_revive", "PERK_COST_REVIVE", [195, 3.5, 397], [4, 7, 3], IDENT),
    ("PK-2", "zone_street", "perk", "perk_reload", "PERK_COST_RELOAD", [256.5, 3.5, 270], [4, 7, 3], LOOK_W),
    ("PK-3", "zone_admin", "perk", "perk_firerate", "PERK_COST_FIRERATE", [150, 3.5, 203.5], [4, 7, 3], FLIP),
    ("BOX-1", "zone_street", "box", None, "BOX_COST_CHB", [166, 1.5, 300], [3, 3, 6], LOOK_E),
    ("BOX-2", "zone_admin", "box", None, "BOX_COST_CHB", [140, 1.5, 214], [6, 3, 3], FLIP),
]:
    attrs = {"SlotId": sid, "ZoneId": zone, "Kind": kind, "CostKey": key}
    if item:
        attrs["ItemId"] = item
    slots.append(marker(sid, pos, size, YELLOW, "InteractSlot", attrs, rot))
write("Markers/InteractSlots.model.json", folder(slots))

hazards = [
    marker("HZ-R1", [233, 4, 198], [16, 8, 16], [0.27, 1.0, 0.7], "Hazard", {"HazardId": "HZ-R1", "Kind": "radiation", "ZoneId": "zone_street"}),
    marker("HZ-F1", [72, 4, 211], [20, 8, 18], [1.0, 0.47, 0.12], "Hazard", {"HazardId": "HZ-F1", "Kind": "fire", "ZoneId": "zone_admin"}),
]
write("Markers/Hazards.model.json", folder(hazards))


def barricade(bid, zone, cx, cz, inside_east):
    """Same parts and local layout as the test arena BAR-1: inside = local +X."""
    rot = IDENT if inside_east else FLIP
    sgn = 1 if inside_east else -1
    frame_id = bid.lower().replace("-", "_") + "_frame"
    frame = part("Frame", [cx, 4, cz], [5, 8, 10], color=[1.0, 0.55, 0.0], material="SmoothPlastic", rot=rot,
                 CanCollide=False, CanTouch=False, CanQuery=False, CastShadow=False, Transparency=0.7)
    frame["id"] = frame_id
    frame["children"] = [
        {"name": "RepairPoint", "className": "Attachment", "properties": {"Position": [7.5, -1, 0]}},
        {"name": "AttackSpot1", "className": "Attachment", "properties": {"Position": [-5.5, -1, 0]}},
        {"name": "AttackSpot2", "className": "Attachment", "properties": {"Position": [-5.5, -1, -4]}},
        {"name": "AttackSpot3", "className": "Attachment", "properties": {"Position": [-5.5, -1, 4]}},
    ]
    children = [frame]
    for i, y in enumerate([0.8, 2.1, 3.4, 4.7, 6.0, 7.3], start=1):
        children.append(part(f"Board{i}", [cx - sgn * 1.5, y, cz], [0.4, 0.8, 11], color=rgb(140, 115, 90),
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


for bid, zone, cx, cz, east in [
    ("BAR-G1", "zone_checkpoint", 100, 365, True),
    ("BAR-G2", "zone_checkpoint", 260, 370, False),
    ("BAR-S1", "zone_street", 260, 320, False),
    ("BAR-A1", "zone_admin", 60, 250, True),
    ("BAR-A2", "zone_admin", 60, 310, True),
]:
    # One folder per barricade like the test arena (init.meta.json + one file per child): Rojo resolves the
    # Rojo_Target_PrimaryPart reference in this layout (checked in the built place; the single-file form did not).
    model = barricade(bid, zone, cx, cz, east)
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
        "CFrame": {"CFrame": {"position": [232, 0.1, 386], "orientation": IDENT}},
    },
})

# ================================================================================================================
# 3. LIGHTS (step 9, plan section 9.2: slice budget checkpoint 6/2, street 8/2, admin 10/2)
# ================================================================================================================
L = []
COLD = rgb(200, 215, 235)
WARM = rgb(255, 235, 200)


def lamp(name, pos, size, color, light_class, props, glow=True):
    p = part(name, pos, size, color=color, material="Neon" if glow else "Metal",
             CanCollide=False, CanQuery=False, CanTouch=False, CastShadow=False)
    p["children"] = [{"name": light_class, "className": light_class, "properties": props}]
    return p


# checkpoint: 2 floodlights on poles (shadowed), 1 warm hut lamp
for i, (x, z) in enumerate([(112, 348), (250, 392)], start=1):
    L.append(box(f"Flood_Pole_{i}", x - 0.4, x + 0.4, 0, 16, z - 0.4, z + 0.4, color=METAL, material="Metal"))
    L.append(lamp(f"Flood_{i}", [x, 16.5, z], [2.5, 1.2, 1.5], COLD, "SpotLight",
                  {"Brightness": 3, "Range": 60, "Angle": 70, "Face": "Bottom", "Color": COLD, "Shadows": True}))
L.append(lamp("Hut_Lamp", [170, 11, 378.2], [1.2, 0.6, 0.6], WARM, "PointLight",
              {"Brightness": 1.2, "Range": 18, "Color": WARM, "Shadows": False}))
# street: 3 lamps (one is the flicker candidate, static in greybox), green leak glow at HZ-R1
for i, (x, z) in enumerate([(166, 220), (254, 260), (166, 320)], start=1):
    L.append(box(f"StreetLamp_Pole_{i}", x - 0.3, x + 0.3, 0, 14, z - 0.3, z + 0.3, color=METAL, material="Metal"))
    L.append(lamp(f"StreetLamp_{i}", [x, 14.3, z], [1.6, 0.6, 1.6], rgb(230, 225, 200), "SpotLight",
                  {"Brightness": 2, "Range": 40, "Angle": 80, "Face": "Bottom", "Color": rgb(230, 225, 200),
                   "Shadows": i == 2}))
L.append(lamp("Leak_Glow_HZR1", [233, 1.2, 198], [1.5, 1.5, 1.5], rgb(70, 255, 180), "PointLight",
              {"Brightness": 2, "Range": 22, "Color": rgb(70, 255, 180), "Shadows": False}))
# admin: ceiling panels (half dead), fire light HZ-F1, exit sign glow
for i, (x, z, alive) in enumerate([(78, 230, True), (148, 230, False), (78, 320, True), (148, 320, True),
                                   (116, 220, True), (116, 320, False)], start=1):
    p = lamp(f"Ceiling_{i}", [x, 17.8, z], [4, 0.3, 2], rgb(220, 230, 235) if alive else rgb(60, 62, 64),
             "SurfaceLight", {"Brightness": 1.4 if alive else 0, "Range": 22, "Face": "Bottom",
                              "Color": rgb(220, 230, 235), "Shadows": i == 1}, glow=alive)
    L.append(p)
L.append(lamp("Fire_Glow_HZF1", [72, 2, 211], [1, 1, 1], rgb(255, 120, 30), "PointLight",
              {"Brightness": 2.5, "Range": 26, "Color": rgb(255, 120, 30), "Shadows": True}))
L.append(lamp("ExitSign_D2", [120, 13, 337.8], [3, 1, 0.3], rgb(90, 230, 120), "PointLight",
              {"Brightness": 0.6, "Range": 8, "Color": rgb(90, 230, 120), "Shadows": False}))
# warm white over every interactable (plan section 8: buyables are warm, hazards are green/orange)
for sid, (x, y, z) in [("WB-G1", (170, 7.5, 378.6)), ("WB-S1", (256.4, 7.5, 290)), ("WB-A1", (80, 7.5, 336.4)),
                       ("PK-1", (195, 8.5, 395)), ("PK-2", (254.5, 8.5, 270)), ("PK-3", (150, 8.5, 205.5))]:
    L.append(lamp(f"Buy_Light_{sid}", [x, y, z], [1.2, 0.3, 0.3], WARM, "PointLight",
                  {"Brightness": 0.8, "Range": 9, "Color": WARM, "Shadows": False}))
write("Lights.model.json", folder(L))

# ================================================================================================================
# 4. DETAIL PROPS (step 10, plan section 10; part-built, low counts, CastShadow off on clutter)
# ================================================================================================================
P = []
CLUTTER = dict(CastShadow=False)


def car(name, x, z, rot_deg, color, wrecked=True):
    r = yaw(rot_deg)
    c, s = math.cos(math.radians(rot_deg)), math.sin(math.radians(rot_deg))
    out = [part(f"{name}_Body", [x, 1.6, z], [6, 2.4, 12], color=color, material="CorrodedMetal" if wrecked else "Metal", rot=r)]
    # cabin a little toward the back (local +Z)
    out.append(part(f"{name}_Cabin", [x + 1.5 * s, 3.6, z + 1.5 * c], [5.4, 1.8, 6], color=rgb(40, 44, 48),
                    material="Glass" if not wrecked else "CorrodedMetal", rot=r, Transparency=0.2 if not wrecked else 0))
    return out


# median: wrecked cars stacked on the median core (core stays the collision; cars dress it)
for i, z in enumerate(range(228, 296, 14)):
    P += car(f"MedianCar_{i}", 210, z, 8 if i % 2 else -6, [rgb(96, 70, 56), rgb(70, 84, 92), rgb(88, 92, 70)][i % 3])
    P.append(part(f"MedianCarTop_{i}", [210 + (1 if i % 2 else -1), 6.2, z + 2], [5.5, 1.6, 10],
                  color=rgb(78, 72, 66), material="CorrodedMetal", rot=yaw(20 if i % 2 else -15)))
# crashed army truck with a leaking cask (HZ-R1)
P.append(part("ArmyTruck_Bed", [231, 3, 190], [8, 6, 16], color=rgb(70, 82, 58), material="CorrodedMetal", rot=yaw(25)))
P.append(part("ArmyTruck_Cab", [235, 3.5, 181], [7, 7, 6], color=rgb(66, 78, 54), material="CorrodedMetal", rot=yaw(25)))
cask = part("Cask_Leaking", [233, 1.2, 198], [2.4, 2.4, 2.4], color=rgb(200, 190, 60), material="Metal",
            Shape="Cylinder", rot=[[0, -1, 0], [1, 0, 0], [0, 0, 1]])
cask["children"] = [{"name": "Leak", "className": "ParticleEmitter",
                     "properties": {"Rate": 6, "Color": {"ColorSequence": {"keypoints": [
                         {"time": 0, "color": rgb(70, 255, 180)}, {"time": 1, "color": rgb(70, 255, 180)}]}},
                         "LightEmission": 0.6, "Speed": {"NumberRange": [0.5, 1.5]},
                         "Lifetime": {"NumberRange": [2, 4]}}}]
P.append(cask)
# bus shelter and dead trees on the street
P.append(box("BusShelter_Roof", 164, 176, 8, 8.4, 296, 306, color=METAL, material="CorrodedMetal"))
P.append(box("BusShelter_Back", 162, 163, 0, 8, 296, 306, color=METAL, material="CorrodedMetal"))
for i, (x, z) in enumerate([(180, 200), (244, 236), (180, 322)]):
    P.append(part(f"DeadTree_{i}_Trunk", [x, 5, z], [1.2, 10, 1.2], color=rgb(60, 48, 40), material="Wood", **CLUTTER))
    P.append(part(f"DeadTree_{i}_Branch", [x + 1.5, 8.5, z], [4, 0.6, 0.6], color=rgb(60, 48, 40), material="Wood",
                  rot=yaw(30 * i), **CLUTTER))
# shopfronts: dark window strips on the east facade (decor only)
for i, z in enumerate([200, 240, 280]):
    P.append(box(f"Shopfront_{i}", 257.7, 258, 1, 7, z, z + 14, color=rgb(28, 32, 36), material="Glass", Transparency=0.3, **CLUTTER))
# checkpoint: boom barriers, sandbags (≤ 1.5 tall), dead bus against the south fence, restricted sign
P.append(box("Boom_Post_D1", 199, 200, 0, 3.5, 343, 344, color=rgb(200, 200, 200), material="Metal"))
P.append(part("Boom_Arm_D1", [204, 3.2, 344.5], [12, 0.4, 0.4], color=rgb(230, 60, 50), material="SmoothPlastic", rot=yaw(-8), CanCollide=False))
for i, (x, z) in enumerate([(140, 352), (152, 352), (196, 360), (228, 366), (240, 366)]):
    P.append(box(f"Sandbags_{i}", x - 4, x + 4, 0, 1.4, z - 1, z + 1, color=rgb(150, 136, 104), material="Fabric"))
P.append(box("DeadBus_Body", 118, 150, 0.5, 9, 391, 398, color=rgb(150, 120, 60), material="CorrodedMetal"))
P.append(box("DeadBus_Windows", 120, 148, 5, 8, 390.9, 391.1, color=rgb(30, 34, 38), material="Glass", Transparency=0.3, **CLUTTER))
sign = box("Sign_Restricted", 200, 220, 8, 11.5, 341.2, 341.6, color=rgb(220, 200, 60), material="SmoothPlastic", CanCollide=False)
sign["children"] = [{"name": "Text", "className": "SurfaceGui", "properties": {"Face": "Back"}, "children": [
    {"name": "Label", "className": "TextLabel", "properties": {
        "Size": {"UDim2": [[1, 0], [1, 0]]}, "BackgroundTransparency": 1, "Text": "RESTRICTED ZONE-7",
        "TextScaled": True, "Font": "GothamBlack", "TextColor3": [0.1, 0.08, 0.06]}}]}]
P.append(sign)
# admin: desks, cabinets, toppled furniture, records shelves around the fire
for i, (x, z, r) in enumerate([(70, 290, 0), (84, 290, 90), (146, 236, 15), (150, 312, 0), (72, 330, 0), (142, 326, -20)]):
    # low cover stays <= 1.5 tall (plan section 11: no player-only ledges)
    P.append(part(f"Desk_{i}", [x, 0.7, z], [6, 1.4, 3], color=WOOD, material="Wood", rot=yaw(r), **CLUTTER))
for i, (x, z) in enumerate([(62, 270), (62, 280), (158, 300), (158, 310)]):
    P.append(box(f"Cabinet_{i}", x - 1, x + 1, 0, 6, z - 1.5, z + 1.5, color=METAL, material="Metal", **CLUTTER))
for i, x in enumerate([64, 70, 76]):
    shelf = box(f"RecordsShelf_{i}", x - 1, x + 1, 0, 7, 202, 208, color=rgb(90, 70, 50), material="Wood", **CLUTTER)
    P.append(shelf)
fire = part("Fire_HZF1", [72, 0.5, 212], [10, 1, 8], color=rgb(40, 30, 24), material="Slate", CanCollide=False)
fire["children"] = [{"name": "Fire", "className": "Fire", "properties": {"Size": 9, "Heat": 12,
                     "Color": rgb(255, 120, 30), "SecondaryColor": rgb(255, 60, 20)}}]
P.append(fire)
# oil drums / toxic barrels scattered
for i, (x, z, col) in enumerate([(108, 356, RUST), (252, 346, RUST), (168, 186, rgb(200, 190, 60)), (226, 202, rgb(200, 190, 60)),
                                 (150, 290, RUST), (66, 230, RUST)]):
    # toppled (lying) so they stay under the 1.5-stud low-cover limit
    P.append(part(f"Drum_{i}", [x, 0.7, z], [3.2, 1.4, 1.4], color=col, material="Metal", Shape="Cylinder",
                  rot=yaw(35 * i), **CLUTTER))
# overhead power line poles along the street
for i, z in enumerate([190, 250, 310]):
    P.append(box(f"PowerPole_{i}", 256, 257, 0, 22, z, z + 1, color=rgb(80, 64, 50), material="Wood"))
# backdrop: stacked cooling-tower rings north-east (outside the play space)
for i in range(6):
    w = 60 - abs(i - 3) * 6
    P.append(part(f"CoolingTower_Ring_{i}", [330, 6 + i * 12, 150], [12, w, w], color=rgb(150, 150, 146),
                  material="Concrete", Shape="Cylinder", rot=[[0, -1, 0], [1, 0, 0], [0, 0, 1]], CanCollide=False, **CLUTTER))
write("Props.model.json", folder(P))

count = sum(len(x) for x in (G, L, P)) + len(zones) + len(spawns) + len(ps) + len(doors) + len(slots) + len(hazards) + 5 * 9
print(f"wrote {ROOT}: ~{count} parts (geometry {len(G)}, lights {len(L)}, props {len(P)})")
