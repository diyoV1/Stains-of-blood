"""Greybox builder for the two D-135 PvP maps: Cinder Works and Drowned Court. Original layouts.

    python -I maps/tools/pvp_greybox.py

Both are point-symmetric (every piece is placed twice, turned 180 degrees about the centre), so neither team's side
is better. x runs along the length, z across.
"""
import json
import math
import os

ROOT = os.path.join(os.path.dirname(__file__), "..")


def rot(deg):
    r = math.radians(deg)
    c, s = round(math.cos(r), 6), round(math.sin(r), 6)
    return [[c, 0, s], [0, 1, 0], [-s, 0, c]]


class Map:
    def __init__(self, w, d):
        self.w, self.d, self.geo, self.spawns = w, d, [], []

    def one(self, name, size, pos, color, mat, deg=0, cls="Part", extra=None, children=None, orient=None):
        p = {"name": name, "className": cls, "properties": {
            "Anchored": True, "Size": [round(v, 3) for v in size],
            "CFrame": {"CFrame": {"position": [round(v, 3) for v in pos], "orientation": orient or rot(deg)}},
            "Color": color, "Material": mat, "TopSurface": "Smooth", "BottomSurface": "Smooth"}}
        if extra:
            p["properties"].update(extra)
        if children:
            p["children"] = children
        self.geo.append(p)

    def two(self, name, size, pos, color, mat, deg=0, **kw):
        x, y, z = pos
        self.one(name + "_A", size, pos, color, mat, deg, **kw)
        self.one(name + "_B", size, [self.w - x, y, self.d - z], color, mat, deg + 180, **kw)

    def spawn(self, x, z):
        for px, pz in ((x, z), (self.w - x, self.d - z)):
            a = math.degrees(math.atan2(px - self.w / 2, pz - self.d / 2))  # front (-Z) faces the centre
            self.spawns.append({"name": f"Spawn_{len(self.spawns) + 1}", "className": "Part", "properties": {
                "Anchored": True, "CanCollide": False, "Transparency": 0.5, "Size": [4, 1, 4],
                "CFrame": {"CFrame": {"position": [px, 0.5, pz], "orientation": rot(a)}},
                "Color": [0.8, 0.1, 0.1], "Material": "Neon"}})

    def box(self, h, color, mat, floor, fmat):
        w, d = self.w, self.d
        self.one("Floor", [w + 10, 2, d + 10], [w / 2, -1, d / 2], floor, fmat)
        for n, s, p in (("N", [w + 10, h, 4], [w / 2, h / 2, -2]), ("S", [w + 10, h, 4], [w / 2, h / 2, d + 2]),
                        ("W", [4, h, d], [-2, h / 2, d / 2]), ("E", [4, h, d], [w + 2, h / 2, d / 2])):
            self.one("Wall_" + n, s, p, color, mat)

    def save(self, folder, lighting):
        out = os.path.join(ROOT, folder, "map")
        os.makedirs(out, exist_ok=True)
        for f, kids in (("Geometry", self.geo), ("DMSpawns", self.spawns)):
            with open(os.path.join(out, f + ".model.json"), "w", encoding="utf-8", newline="\n") as fh:
                json.dump({"className": "Folder", "children": kids}, fh, indent=1)
                fh.write("\n")
        with open(os.path.join(ROOT, folder, "lighting.project.json"), "w", encoding="utf-8", newline="\n") as fh:
            json.dump(lighting, fh, indent=2)
            fh.write("\n")
        print(folder, len(self.geo), "parts", len(self.spawns), "spawns")


def light(color, rng, bright):
    return {"name": "Light", "className": "PointLight",
            "properties": {"Color": color, "Range": rng, "Brightness": bright, "Shadows": True}}


def fire(size):
    return {"name": "Fire", "className": "Fire", "properties": {"Size": size, "Heat": 6}}


def mood(name, amb, out, bright, expo, acolor, decay, density, tint, sat):
    return {"name": name + "-lighting", "tree": {
        "$className": "Lighting",
        "$properties": {"Brightness": bright, "ClockTime": 0.5, "Ambient": amb, "OutdoorAmbient": out,
                        "EnvironmentDiffuseScale": 0.3, "EnvironmentSpecularScale": 0.4, "GlobalShadows": True,
                        "ExposureCompensation": expo},
        "Atmosphere": {"$className": "Atmosphere", "$properties": {
            "Density": density, "Offset": 0.1, "Color": acolor, "Decay": decay, "Glare": 0, "Haze": 2}},
        "ColorCorrection": {"$className": "ColorCorrectionEffect", "$properties": {
            "Saturation": sat, "Contrast": 0.15, "TintColor": tint}},
    }}


# ------------------------------------------------------------------ Cinder Works: 132 x 84, three lanes + a walkway
m = Map(132, 84)
BRICK, IRON, RUST, DARK = [0.3, 0.27, 0.25], [0.24, 0.24, 0.26], [0.45, 0.24, 0.14], [0.16, 0.15, 0.15]
m.box(26, BRICK, "Brick", [0.22, 0.2, 0.19], "Concrete")
# lane walls: long blocks with gaps, between the middle lane and each side lane
m.two("LaneWall_1", [24, 12, 3], [26, 6, 28], BRICK, "Brick")
m.two("LaneWall_2", [20, 12, 3], [66, 6, 28], BRICK, "Brick")
m.two("LaneWall_3", [24, 12, 3], [106, 6, 28], BRICK, "Brick")
# the walkway over the middle: deck, rails, a ramp at each end
m.one("Deck", [44, 1, 10], [66, 9, 42], IRON, "DiamondPlate")
for s in (-1, 1):
    for x in (54, 78):
        m.one(f"Rail_{s}_{x}", [18, 2.6, 0.5], [x, 10.8, 42 + s * 4.8], RUST, "CorrodedMetal")
ang = math.atan2(9.5, 22)
c, s = math.cos(ang), math.sin(ang)
run = math.hypot(22, 9.5)
m.one("Ramp_A", [run, 1, 10], [33, 4.4, 42], IRON, "DiamondPlate", orient=[[c, -s, 0], [s, c, 0], [0, 0, 1]])
m.one("Ramp_B", [run, 1, 10], [99, 4.4, 42], IRON, "DiamondPlate", orient=[[c, s, 0], [-s, c, 0], [0, 0, 1]])
# the furnace under the deck: lit, blocks the straight view down the middle
m.one("Furnace", [10, 8.4, 6], [66, 4.2, 42], DARK, "Metal")
for z, k in ((38.8, "N"), (45.2, "S")):
    m.one("Mouth_" + k, [5, 4, 0.5], [66, 3, z], [1, 0.4, 0.1], "Neon",
          children=[light([1, 0.45, 0.15], 34, 3)])
for x in (48, 84):
    for z in (38, 46):
        m.one(f"Post_{x}_{z}", [1.6, 8.5, 1.6], [x, 4.25, z], IRON, "Metal")
# side lanes: containers, crates, pipes
m.two("Container_1", [16, 8, 7], [44, 4, 12], [0.4, 0.15, 0.12], "CorrodedMetal", 12)
m.two("Container_2", [16, 8, 7], [82, 4, 17], [0.16, 0.24, 0.28], "CorrodedMetal", -8)
m.two("Crate_1", [5, 5, 5], [62, 2.5, 8], RUST, "WoodPlanks", 15)
m.two("Crate_2", [5, 5, 5], [66, 2.5, 13], RUST, "WoodPlanks", -20)
m.two("Crate_3", [4, 4, 4], [63, 7, 9.5], RUST, "WoodPlanks", 40)
m.two("Low_1", [10, 4.2, 2], [20, 2.1, 14], DARK, "Concrete", 90)
m.two("Low_2", [10, 4.2, 2], [104, 2.1, 10], DARK, "Concrete")
m.two("Ladle", [7, 7, 7], [20, 3.5, 34], RUST, "Metal", 45)
m.two("Low_3", [8, 4.2, 2], [42, 2.1, 35], DARK, "Concrete", 30)
m.two("SpawnWall", [2, 8, 22], [12, 4, 22], BRICK, "Brick")
m.two("SpawnWall2", [2, 8, 14], [12, 4, 63], BRICK, "Brick")
for i, x in enumerate((20, 66, 112)):
    m.two(f"Lamp_{i}", [6, 0.6, 1.4], [x, 20, 14], [1, 0.75, 0.5], "Neon",
          children=[light([1, 0.82, 0.62], 40, 1.3)], extra={"CanCollide": False})
for i, (x, z) in enumerate(((5, 12), (5, 30), (5, 44), (5, 58), (5, 74), (36, 6), (70, 22), (100, 34))):
    m.spawn(x, z)
m.save("cinder-works", mood("cinder-works", [0.3, 0.24, 0.2], [0.34, 0.26, 0.22], 1.2, 0.5,
                            [0.34, 0.26, 0.22], [0.14, 0.08, 0.06], 0.3, [1, 0.97, 0.93], -0.15))

# ------------------------------------------------------------------ Drowned Court: 104 x 104, a cloister and a pool
m = Map(104, 104)
STONE, MOSS, DK, WATER = [0.38, 0.4, 0.42], [0.24, 0.3, 0.24], [0.2, 0.22, 0.24], [0.1, 0.22, 0.28]
m.box(20, STONE, "Cobblestone", [0.2, 0.24, 0.22], "Slate")
m.one("Pool", [40, 0.5, 40], [52, 0.1, 52], WATER, "Glass", extra={"Transparency": 0.25, "Reflectance": 0.15, "CanCollide": False})
# the altar island in the pool
m.one("Altar_Base", [16, 1.6, 16], [52, 0.8, 52], DK, "Slate", 45)
m.one("Altar", [6, 4.5, 3], [52, 3.8, 52], STONE, "Marble")
m.one("Altar_Glow", [1.4, 1.4, 1.4], [52, 8.5, 52], [0.4, 0.8, 1], "Neon", extra={"CanCollide": False, "Shape": "Ball"},
      children=[light([0.45, 0.75, 1], 44, 2.4)])
# the cloister: arches of pillars and roof round the pool, open at the corners
for k in range(4):
    a = math.radians(k * 90)
    ca, sa = math.cos(a), math.sin(a)

    def at(dx, dz):
        return 52 + dx * ca - dz * sa, 52 + dx * sa + dz * ca

    for i, dx in enumerate((-16, -5.5, 5.5, 16)):
        x, z = at(dx, 26)
        m.one(f"Pillar_{k}_{i}", [3, 12, 3], [x, 6, z], STONE, "Cobblestone", k * 90)
    x, z = at(0, 29.5)
    m.one(f"Roof_{k}", [38, 1.4, 10], [x, 12.7, z], DK, "Slate", -k * 90)
    for i, dx in enumerate((-10.7, 10.7)):
        x, z = at(dx, 26)
        m.one(f"Sill_{k}_{i}", [7.5, 4, 2], [x, 2, z], STONE, "Cobblestone", -k * 90)
    x, z = at(0, 36.5)
    m.one(f"Inner_{k}", [14, 9, 2.5], [x, 4.5, z], STONE, "Cobblestone", -k * 90)
    # graveyard corner: tombs, a dead tree, a lantern
    for i, (dx, dz, w_, h_, d_) in enumerate(((33, 33, 8, 4.4, 4), (43, 30, 4, 6, 2), (30, 43, 4, 6, 2), (22, 41, 5, 4.2, 3),
                                              (41, 20, 3, 4.2, 5))):
        x, z = at(dx, dz)
        m.one(f"Tomb_{k}_{i}", [w_, h_, d_], [x, h_ / 2, z], MOSS if i % 2 else STONE, "Slate", -k * 90 + i * 17)
    x, z = at(38, 38)
    m.one(f"Tree_{k}", [2, 15, 2], [x, 7.5, z], [0.16, 0.12, 0.1], "Wood", 30)
    x, z = at(27, 27)
    m.one(f"Lantern_{k}", [1.2, 1.8, 1.2], [x, 9, z], [1, 0.75, 0.4], "Neon",
          children=[light([1, 0.65, 0.35], 34, 2.2)], extra={"CanCollide": False})
    m.one(f"LanternPost_{k}", [0.8, 8.2, 0.8], [x, 4.1, z], DK, "Metal")
for x, z in ((8, 8), (96, 8), (26, 6), (6, 30), (52, 6), (6, 70)):
    m.spawn(x, z)
m.save("drowned-court", mood("drowned-court", [0.22, 0.27, 0.32], [0.26, 0.32, 0.38], 1.4, 0.5,
                             [0.2, 0.3, 0.36], [0.06, 0.12, 0.16], 0.36, [0.86, 0.95, 1], -0.15))
