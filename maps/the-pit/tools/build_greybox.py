"""Greybox builder for The Pit (D-090 PvP free-for-all map). Original layout, no reference to any shipped map.

A sunken stone courtyard at night, 96 x 96 studs, walls 18 high. Cover in three rings:
  centre   a broken well (8 low wall blocks around a 10-stud hole floor) — the fight everyone crosses
  middle   four L-shaped low walls (chest high, 4.5) and four crate stacks between them
  edge     pillars with torches along the walls, short buttresses that break the long sight lines
Eight spawns (DMSpawns) sit at the corners and the middle of each side, facing the centre.

Run from the repo root:  python -I maps/the-pit/tools/build_greybox.py
"""
import json
import math
import os

ROOT = os.path.join(os.path.dirname(__file__), "..")
SIZE = 96
WALL_H = 18

IDENT = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]


def yaw(deg):
    r = math.radians(deg)
    c, s = round(math.cos(r), 6), round(math.sin(r), 6)
    return [[c, 0, s], [0, 1, 0], [-s, 0, c]]


def part(name, size, pos, color, material, cls="Part", rot=None, extra=None, children=None):
    p = {
        "name": name,
        "className": cls,
        "properties": {
            "Anchored": True,
            "Size": [round(v, 3) for v in size],
            "CFrame": {"CFrame": {"position": [round(v, 3) for v in pos], "orientation": rot or IDENT}},
            "Color": color,
            "Material": material,
            "TopSurface": "Smooth",
            "BottomSurface": "Smooth",
        },
    }
    if extra:
        p["properties"].update(extra)
    if children:
        p["children"] = children
    return p


STONE = [0.36, 0.33, 0.32]
DARK = [0.22, 0.2, 0.2]
FLOOR = [0.28, 0.25, 0.24]
WOOD = [0.4, 0.28, 0.18]
RUST = [0.45, 0.22, 0.14]

geo = []
half = SIZE / 2
geo.append(part("Floor", [SIZE + 10, 2, SIZE + 10], [half, -1, half], FLOOR, "Slate"))
# perimeter
for name, size, pos in [
    ("Wall_N", [SIZE + 10, WALL_H, 5], [half, WALL_H / 2, -2.5]),
    ("Wall_S", [SIZE + 10, WALL_H, 5], [half, WALL_H / 2, SIZE + 2.5]),
    ("Wall_W", [5, WALL_H, SIZE], [-2.5, WALL_H / 2, half]),
    ("Wall_E", [5, WALL_H, SIZE], [SIZE + 2.5, WALL_H / 2, half]),
]:
    geo.append(part(name, size, pos, STONE, "Cobblestone"))

# centre: broken well, 8 blocks on a ring of radius 7, two left out as gaps
for i in range(8):
    if i in (1, 5):
        continue  # gaps you can run through
    a = i * 45
    r = math.radians(a)
    x, z = half + 7 * math.cos(r), half + 7 * math.sin(r)
    geo.append(part(f"Well_{i}", [5.4, 3.6 if i % 2 else 4.6, 2], [x, (3.6 if i % 2 else 4.6) / 2, z], DARK,
                    "Cobblestone", rot=yaw(-a + 90)))
geo.append(part("Well_Floor", [10, 0.2, 10], [half, 0.1, half], [0.12, 0.1, 0.1], "Slate"))

# middle ring: four L walls (chest high) rotated around the centre
for k in range(4):
    a = k * 90
    r = math.radians(a)

    def rot_pt(dx, dz):
        return half + dx * math.cos(r) - dz * math.sin(r), half + dx * math.sin(r) + dz * math.cos(r)

    x1, z1 = rot_pt(20, 14)
    geo.append(part(f"LWall_{k}_A", [12, 4.5, 2], [x1, 2.25, z1], STONE, "Brick", rot=yaw(-a)))
    x2, z2 = rot_pt(25, 9)
    geo.append(part(f"LWall_{k}_B", [2, 4.5, 10], [x2, 2.25, z2], STONE, "Brick", rot=yaw(-a)))
    # crate stack between two L walls (on the diagonal-free axis)
    cx, cz = rot_pt(0, 22)
    geo.append(part(f"Crate_{k}_1", [5, 5, 5], [cx - 2, 2.5, cz], WOOD, "WoodPlanks"))
    geo.append(part(f"Crate_{k}_2", [4, 4, 4], [cx + 2.6, 2, cz + 0.6], WOOD, "WoodPlanks", rot=yaw(20)))
    geo.append(part(f"Crate_{k}_3", [4, 4, 4], [cx - 1.6, 7, cz + 0.3], WOOD, "WoodPlanks", rot=yaw(-12)))
    # rusted barrel beside it
    geo.append(part(f"Barrel_{k}", [4.2, 2.6, 2.6], [cx + 5.5, 2.1, cz - 2.5], RUST, "CorrodedMetal", cls="Part",
                    rot=[[0, -1, 0], [1, 0, 0], [0, 0, 1]], extra={"Shape": "Cylinder"}))

# edge: pillars with torches and buttresses
torch_i = 0
for x, z in [(12, 12), (SIZE - 12, 12), (12, SIZE - 12), (SIZE - 12, SIZE - 12),
             (half, 8), (half, SIZE - 8), (8, half), (SIZE - 8, half)]:
    torch_i += 1
    light = {
        "name": "Torch",
        "className": "PointLight",
        "properties": {"Color": [1, 0.55, 0.25], "Range": 26, "Brightness": 2.2, "Shadows": True},
    }
    fire = {"name": "Fire", "className": "Fire", "properties": {"Size": 3, "Heat": 6}}
    geo.append(part(f"Pillar_{torch_i}", [3, 12, 3], [x, 6, z], STONE, "Cobblestone"))
    geo.append(part(f"Brazier_{torch_i}", [2.6, 0.8, 2.6], [x, 12.4, z], [0.15, 0.12, 0.1], "Metal",
                    children=[light, fire]))
for name, pos, size in [
    ("Buttress_N1", [30, 5, 2], [3, 10, 4]), ("Buttress_N2", [66, 5, 2], [3, 10, 4]),
    ("Buttress_S1", [30, 5, SIZE - 2], [3, 10, 4]), ("Buttress_S2", [66, 5, SIZE - 2], [3, 10, 4]),
    ("Buttress_W1", [2, 5, 30], [4, 10, 3]), ("Buttress_W2", [2, 5, 66], [4, 10, 3]),
    ("Buttress_E1", [SIZE - 2, 5, 30], [4, 10, 3]), ("Buttress_E2", [SIZE - 2, 5, 66], [4, 10, 3]),
]:
    geo.append(part(name, size, pos, DARK, "Cobblestone"))

spawns = []
for i, (x, z) in enumerate([(6, 6), (SIZE - 6, 6), (6, SIZE - 6), (SIZE - 6, SIZE - 6),
                            (half - 14, 5), (half + 14, SIZE - 5), (5, half + 14), (SIZE - 5, half - 14)], 1):
    a = math.degrees(math.atan2(half - x, half - z))  # face the centre
    spawns.append(part(f"Spawn_{i}", [4, 1, 4], [x, 0.5, z], [0.8, 0.1, 0.1], "Neon", rot=yaw(a),
                       extra={"CanCollide": False, "Transparency": 0.5}))

os.makedirs(os.path.join(ROOT, "map"), exist_ok=True)
for fname, node in [
    ("Geometry.model.json", {"className": "Folder", "children": geo}),
    ("DMSpawns.model.json", {"className": "Folder", "children": spawns}),
]:
    with open(os.path.join(ROOT, "map", fname), "w", encoding="utf-8", newline="\n") as f:
        json.dump(node, f, indent=1)
        f.write("\n")

lighting = {
    "name": "the-pit-lighting",
    "tree": {
        "$className": "Lighting",
        "$properties": {
            "Brightness": 0.6, "ClockTime": 0.5, "Ambient": [0.16, 0.12, 0.12],
            "OutdoorAmbient": [0.22, 0.17, 0.17], "EnvironmentDiffuseScale": 0.3,
            "EnvironmentSpecularScale": 0.2, "GlobalShadows": True, "ExposureCompensation": 0.3,
        },
        "Atmosphere": {"$className": "Atmosphere", "$properties": {
            "Density": 0.35, "Offset": 0.1, "Color": [0.3, 0.2, 0.2], "Decay": [0.15, 0.08, 0.08],
            "Glare": 0, "Haze": 2}},
        "ColorCorrection": {"$className": "ColorCorrectionEffect", "$properties": {
            "Saturation": -0.2, "Contrast": 0.15, "TintColor": [1, 0.9, 0.86]}},
    },
}
with open(os.path.join(ROOT, "lighting.project.json"), "w", encoding="utf-8", newline="\n") as f:
    json.dump(lighting, f, indent=2)
    f.write("\n")
print("The Pit:", len(geo), "geometry parts,", len(spawns), "spawns")
