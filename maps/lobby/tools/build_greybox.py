"""Write maps/lobby/hub/Hub.model.json: the D-117 lobby hub greybox (original design, ~80x80 studs).
Dark chapel courtyard: slate floor, cobblestone walls, four torch posts, the Map Table in the middle, the glowing
Gate pad (stand on it = READY) on the north side, a Quick Play board and an invite board.
Run from the repo root:  python -I maps/lobby/tools/build_greybox.py
"""
import json, os

I = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]


def part(name, size, pos, color, material="Slate", cls="Part", extra=None, children=None):
    p = {"Anchored": True, "Size": size,
         "CFrame": {"CFrame": {"position": pos, "orientation": I}},
         "Color": color, "Material": material, "TopSurface": "Smooth", "BottomSurface": "Smooth"}
    if extra:
        p.update(extra)
    d = {"name": name, "className": cls, "properties": p}
    if children:
        d["children"] = children
    return d


def fire():
    return [{"name": "Fire", "className": "Fire", "properties": {"Size": 4, "Heat": 6,
             "Color": [0.9, 0.35, 0.1], "SecondaryColor": [0.5, 0.05, 0.05]}},
            {"name": "Light", "className": "PointLight", "properties": {"Range": 22, "Brightness": 2.2,
             "Color": [1, 0.5, 0.25], "Shadows": True}}]


kids = [
    part("Floor", [84, 2, 84], [0, -1, 0], [0.22, 0.2, 0.2]),
    part("Wall_N", [84, 16, 4], [0, 8, -42], [0.33, 0.3, 0.3], "Cobblestone"),
    part("Wall_S", [84, 16, 4], [0, 8, 42], [0.33, 0.3, 0.3], "Cobblestone"),
    part("Wall_E", [4, 16, 84], [42, 8, 0], [0.33, 0.3, 0.3], "Cobblestone"),
    part("Wall_W", [4, 16, 84], [-42, 8, 0], [0.33, 0.3, 0.3], "Cobblestone"),
    # Map Table: the leader's pick shows on its sign (LobbyHubFx writes the text)
    part("MapTable", [12, 3, 8], [0, 1.5, 0], [0.25, 0.14, 0.1], "Wood", extra={"CanCollide": True}),
    part("MapTableSign", [12, 5, 0.6], [0, 6, -4.5], [0.08, 0.05, 0.05], "Wood"),
    # Gate pad: stand on it = READY (PartyService checks distance on the server)
    part("GatePad", [14, 0.4, 8], [0, 0.2, -34], [0.6, 0.08, 0.06], "Neon", extra={"CanCollide": False}),
    part("GateArch_L", [2, 14, 2], [-8, 7, -38], [0.3, 0.27, 0.27], "Cobblestone"),
    part("GateArch_R", [2, 14, 2], [8, 7, -38], [0.3, 0.27, 0.27], "Cobblestone"),
    part("GateArch_Top", [18, 2, 2], [0, 15, -38], [0.3, 0.27, 0.27], "Cobblestone"),
    part("QuickPlayBoard", [10, 7, 0.6], [-38, 5, 0], [0.1, 0.06, 0.06], "Wood"),
    part("InviteBoard", [10, 7, 0.6], [38, 5, 0], [0.1, 0.06, 0.06], "Wood"),
    {"name": "Spawn", "className": "SpawnLocation", "properties": {
        "Anchored": True, "Size": [10, 1, 10], "Transparency": 1, "CanCollide": False, "Neutral": True,
        "Duration": 0, "CFrame": {"CFrame": {"position": [0, 0.5, 24], "orientation": I}}}},
]
for i, (x, z) in enumerate([(-30, -30), (30, -30), (-30, 30), (30, 30)]):
    kids.append(part(f"TorchPost{i + 1}", [1.5, 8, 1.5], [x, 4, z], [0.15, 0.1, 0.08], "Wood"))
    kids.append(part(f"TorchFire{i + 1}", [1.2, 1.2, 1.2], [x, 8.6, z], [0.9, 0.4, 0.1], "Neon",
                     extra={"CanCollide": False}, children=fire()))

root = os.path.join(os.path.dirname(__file__), "..", "hub")
os.makedirs(root, exist_ok=True)
with open(os.path.join(root, "Hub.model.json"), "w", encoding="utf-8", newline="\n") as f:
    json.dump({"className": "Folder", "children": kids}, f, indent=1)
print("wrote maps/lobby/hub/Hub.model.json with", len(kids), "parts")
