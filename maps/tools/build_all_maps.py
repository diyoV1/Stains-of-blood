"""Build maps/all-maps.project.json: one place with every map in ServerStorage.Maps (D-065, owner: map select).

Each map becomes ServerStorage.Maps.<Id> = Folder {Map, LightingFx (the map's lighting children), LightingProps
(StringValue: JSON of its Lighting properties)} with DisplayName / Blurb / Order attributes. The server's MapSelect
moves the chosen one into Workspace.Map at game start. Run from the repo root:

    python -I maps/tools/build_all_maps.py
    rojo build maps/all-maps.project.json -o builds/all-maps.rbxlx
"""
import json
import os

MAPS = [
    # (id, folder, display name, blurb, order)
    ("Hollowmere", "hollowmere", "Hollowmere",
     "A fog-bound chapel on a hill and the bone tunnels under it. Dark, tight, and loud with bells.", 1),
    ("Zone7", "chernobyl", "Zone-7",
     "A dead power plant behind the fence. Radiation, fire and long open yards.", 2),
    ("Ashfall", "ashfall", "Ashfall Depot",
     "A burned rail depot and its foundry under a red sky. The story ends here.", 3),
    ("TestArena", "test-arena", "Test Arena",
     "The small practice yard. Every machine close together; good for trying things out.", 4),
    ("ThePit", "the-pit", "The Pit (PvP)",
     "Versus: every player for themselves. First to 20 kills in a torch-lit stone pit.", 5),
    ("CinderWorks", "cinder-works", "Cinder Works (PvP)",
     "Versus: three lanes through a dead smelter, with a walkway over the middle.", 6),
    ("DrownedCourt", "drowned-court", "Drowned Court (PvP)",
     "Versus: a flooded graveyard cloister under a cold moon.", 7),
]
MODES = {"ThePit": "Deathmatch", "CinderWorks": "Deathmatch", "DrownedCourt": "Deathmatch"}  # D-090: maps that run another game mode (default: zombies)

root = os.path.join(os.path.dirname(__file__), "..")

# Rojo reference ids ("id" in *.model.json) must be unique across every map in the one place, or Rojo links
# references (e.g. a barricade's PrimaryPart) to the wrong map's part. Stop the build when two maps share one.
import re
seen = {}
for map_id, folder, *_ in MAPS:
    for dirpath, _dirs, files in os.walk(os.path.join(root, folder, "map")):
        for name in files:
            if name.endswith(".json"):
                with open(os.path.join(dirpath, name), encoding="utf-8") as fh:
                    text = fh.read()
                for rid in re.findall(r'"id":\s*"([^"]+)"', text):
                    if rid in seen and seen[rid] != map_id:
                        raise SystemExit(f"duplicate Rojo id '{rid}' in {seen[rid]} and {map_id}: prefix it in that map's generator")
                    seen[rid] = map_id
maps_node = {"$className": "Folder"}
for map_id, folder, name, blurb, order in MAPS:
    with open(os.path.join(root, folder, "lighting.project.json"), encoding="utf-8") as fh:
        light = json.load(fh)["tree"]
    props = dict(light.get("$properties", {}))
    props.pop("Technology", None)  # not settable from scripts; the place uses Future (below)
    fx = {"$className": "Folder"}
    for key, child in light.items():
        if not key.startswith("$"):
            fx[key] = child
    maps_node[map_id] = {
        "$className": "Folder",
        "$attributes": {"DisplayName": name, "Blurb": blurb, "Order": order,
                        **({"Mode": MODES[map_id]} if map_id in MODES else {})},
        "Map": {"$path": f"{folder}/map"},
        "LightingFx": fx,
        "LightingProps": {"$className": "StringValue", "$properties": {"Value": json.dumps(props)}},
    }

project = {
    "name": "stains-of-blood+all-maps",
    "tree": {
        "$path": "../default.project.json",
        "ServerStorage": {"$className": "ServerStorage", "Maps": maps_node},
        "Lighting": {"$className": "Lighting", "$properties": {"Technology": "Future", "ClockTime": 0, "Brightness": 0}},
    },
}
out = os.path.join(root, "all-maps.project.json")
with open(out, "w", encoding="utf-8", newline="\n") as f:
    json.dump(project, f, indent=2)
    f.write("\n")
print("wrote", os.path.normpath(out), "with", len(MAPS), "maps")
