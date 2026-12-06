"""Offline zombie route / stuck-spot check for a Rojo greybox map folder (level-designer tool, no Studio needed).

Reads every *.model.json / init.meta.json under <map>, rasterises the collidable parts that a zombie body would touch
into a 0.5-stud top-down grid, and reports the places where a scaled zombie (D-032: ZombieBodyConfig.SCALE 1.18, about
5.9 studs tall and about 4.7 studs across the arms) gets stuck although the pathfinder thinks it fits
(Config.ZOMBIE_PATH_AGENT_RADIUS 2, ZOMBIE_PATH_AGENT_HEIGHT 5).

Checks (all geometric, [ROBLOX] HYPOTHESIS models of the engine; they do not replace an owner playtest):
  1. spawn clearance   every ZombieSpawn / PlayerSpawn has >= BODY_R studs of free floor around it
  2. head snags        collidable parts over open floor with their bottom between AGENT_H and BODY_H: the pathfinder
                       walks under them, a scaled zombie hits its head
  3. low snags         collidable floor clutter 0.3-1.6 tall that a zombie steering straight at a player walks into
                       (ZombieAIService direct-steers with line of sight; no jump in that mode)
  4. pinch points      floor the pathfinder accepts (clearance >= AGENT_R) but a scaled zombie does not (< BODY_R)
  5. reachability      every zombie spawn reaches a player spawn with all doors open, for a BODY_R-sized body
  6. window lanes      straight lines spawn -> attack spots -> repair point (the scripted window entry has no path)
  7. pocket escape     a crude "steer straight at the player and slide along walls" walk from every free cell of each
                       barricade pocket toward several player-side targets: what share of starts reach the inside.
                       This is the fallback a window zombie uses when its entry times out (no path exists through a
                       barricade: Costs.Barricade = math.huge), so a pocket that traps it ends in the 12 s stuck despawn.

Usage (repo root):  python -I maps/tools/route_check.py maps/test-arena/map
                    python -I maps/tools/route_check.py maps/chernobyl/map
Set RC_DEBUG=<BarricadeId> to print the start/target pairs that stay stuck in check 7.
Exit code 1 if a hard failure (spawn clearance, head snag, unreachable spawn, blocked window lane) is found.
"""

import json
import math
import os
import sys
from collections import deque

RES = 0.5  # studs per cell
AGENT_R = 2.0  # Config.ZOMBIE_PATH_AGENT_RADIUS
AGENT_H = 5.0  # Config.ZOMBIE_PATH_AGENT_HEIGHT
BODY_R = 2.4  # half of ~4.72 (R6 arm span 4 x SCALE 1.18), D-032
BODY_H = 6.2  # 5 x 1.18 = 5.9 plus spawn lift margin
FLOOR_TOP = 0.3  # parts whose top is below this are floor
LOW_TOP = 1.6  # plan rule: low cover <= 1.5
IGNORED_GROUPS = {"PlayerBlocker"}  # zombies do not collide with it (MapMarkers collision groups)
PART_CLASSES = {"Part", "SpawnLocation", "WedgePart", "TrussPart", "MeshPart", "UnionOperation"}


def load_nodes(map_dir):
    """Yield (node, tags_of_ancestors) for every instance node in the folder."""
    out = []

    def visit(node, inherited):
        tags = list((node.get("properties") or {}).get("Tags") or [])
        out.append((node, inherited + tags))
        for c in node.get("children") or []:
            visit(c, inherited + tags)

    for root, _dirs, files in os.walk(map_dir):
        meta_tags = []
        meta = os.path.join(root, "init.meta.json")
        if os.path.exists(meta):
            with open(meta, encoding="utf-8") as f:
                m = json.load(f)
            meta_tags = list((m.get("properties") or {}).get("Tags") or [])
            out.append(({"name": os.path.basename(root), **m}, meta_tags))
        for fn in files:
            if fn.endswith(".model.json"):
                with open(os.path.join(root, fn), encoding="utf-8") as f:
                    node = json.load(f)
                node.setdefault("name", fn[: -len(".model.json")])
                visit(node, meta_tags)
    return out


def corners(p):
    props = p["properties"]
    cf = props["CFrame"]["CFrame"]
    pos, rot = cf["position"], cf["orientation"]
    sx, sy, sz = props["Size"]
    pts = []
    for a in (-0.5, 0.5):
        for b in (-0.5, 0.5):
            for c in (-0.5, 0.5):
                lx, ly, lz = a * sx, b * sy, c * sz
                pts.append(tuple(pos[i] + rot[i][0] * lx + rot[i][1] * ly + rot[i][2] * lz for i in range(3)))
    return pts


def hull(points):
    pts = sorted(set((round(x, 4), round(z, 4)) for x, z in points))
    if len(pts) <= 2:
        return pts

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])

    lower, upper = [], []
    for p in pts:
        while len(lower) >= 2 and cross(lower[-2], lower[-1], p) <= 0:
            lower.pop()
        lower.append(p)
    for p in reversed(pts):
        while len(upper) >= 2 and cross(upper[-2], upper[-1], p) <= 0:
            upper.pop()
        upper.append(p)
    return lower[:-1] + upper[:-1]


def inside(poly, x, z):
    n = len(poly)
    if n < 3:
        return False
    sign = 0
    for i in range(n):
        x0, z0 = poly[i]
        x1, z1 = poly[(i + 1) % n]
        c = (x1 - x0) * (z - z0) - (z1 - z0) * (x - x0)
        if abs(c) < 1e-9:
            continue
        s = 1 if c > 0 else -1
        if sign == 0:
            sign = s
        elif s != sign:
            return False
    return True


class Grid:
    def __init__(self, x0, x1, z0, z1):
        self.x0, self.z0 = x0, z0
        self.nx, self.nz = int((x1 - x0) / RES) + 1, int((z1 - z0) / RES) + 1
        self.blocked = bytearray(self.nx * self.nz)

    def idx(self, x, z):
        i, k = int((x - self.x0) / RES), int((z - self.z0) / RES)
        if 0 <= i < self.nx and 0 <= k < self.nz:
            return k * self.nx + i
        return None

    def centre(self, n):
        return self.x0 + (n % self.nx + 0.5) * RES, self.z0 + (n // self.nx + 0.5) * RES

    def fill(self, poly):
        xs, zs = [p[0] for p in poly], [p[1] for p in poly]
        i0, i1 = max(0, int((min(xs) - self.x0) / RES)), min(self.nx - 1, int((max(xs) - self.x0) / RES))
        k0, k1 = max(0, int((min(zs) - self.z0) / RES)), min(self.nz - 1, int((max(zs) - self.z0) / RES))
        for k in range(k0, k1 + 1):
            z = self.z0 + (k + 0.5) * RES
            row = k * self.nx
            for i in range(i0, i1 + 1):
                if inside(poly, self.x0 + (i + 0.5) * RES, z):
                    self.blocked[row + i] = 1

    def distance(self):
        """Exact Euclidean distance (studs) from each cell centre to the nearest blocked cell centre
        (Felzenszwalb & Huttenlocher two-pass squared-distance transform)."""
        INF = 1e18
        nx, nz = self.nx, self.nz
        f = [0.0 if b else INF for b in self.blocked]

        def edt1(vals):
            n = len(vals)
            d = [0.0] * n
            v = [0] * n
            zb = [0.0] * (n + 1)
            k = 0
            v[0] = 0
            zb[0], zb[1] = -INF, INF
            for q in range(1, n):
                if vals[q] >= INF:
                    continue
                if vals[v[k]] >= INF:
                    v[k] = q
                    continue
                while True:
                    s_ = ((vals[q] + q * q) - (vals[v[k]] + v[k] * v[k])) / (2 * q - 2 * v[k])
                    if s_ <= zb[k] and k > 0:
                        k -= 1
                        continue
                    break
                if s_ <= zb[k]:
                    v[k] = q
                    zb[k + 1] = INF
                    continue
                k += 1
                v[k] = q
                zb[k] = s_
                zb[k + 1] = INF
            if vals[v[0]] >= INF:
                return [INF] * n
            k = 0
            for q in range(n):
                while zb[k + 1] < q:
                    k += 1
                d[q] = (q - v[k]) ** 2 + vals[v[k]]
            return d

        for k in range(nz):
            row = f[k * nx:(k + 1) * nx]
            f[k * nx:(k + 1) * nx] = edt1(row)
        for i in range(nx):
            col = f[i::nx]
            f[i::nx] = edt1(col)
        return [math.sqrt(v) * RES if v < INF else 1e9 for v in f]


def main(map_dir):
    nodes = load_nodes(map_dir)
    solids, markers, frames = [], [], {}
    floor_cells = []
    for node, tags in nodes:
        cls = node.get("className")
        props = node.get("properties") or {}
        attrs = node.get("attributes") or {}
        if "ZombieSpawn" in props.get("Tags", []) or "PlayerSpawn" in props.get("Tags", []):
            markers.append(node)
        if attrs.get("BarricadeId") and node.get("className") == "Model":
            frames.setdefault(attrs["BarricadeId"], {})["model"] = node
        if cls not in PART_CLASSES or "CFrame" not in props:
            continue
        name = node.get("name", "?")
        if name == "Frame" and node.get("id"):
            frames.setdefault(node["id"], {})["frame"] = node
        pts = corners(node)
        ys = [p[1] for p in pts]
        bottom, top = min(ys), max(ys)
        poly = hull([(p[0], p[2]) for p in pts])
        if top <= FLOOR_TOP and top >= -1.5 and props.get("CanCollide", True) is not False:
            floor_cells.append(poly)
        if props.get("CanCollide", True) is False:
            continue
        if props.get("CollisionGroup") in IGNORED_GROUPS:
            continue
        if top <= FLOOR_TOP or bottom >= BODY_H:
            continue
        solids.append({"name": name, "poly": poly, "bottom": bottom, "top": top, "door": "Door" in props.get("Tags", [])})

    xs = [p[0] for s in solids for p in s["poly"]] + [p[0] for f in floor_cells for p in f]
    zs = [p[1] for s in solids for p in s["poly"]] + [p[1] for f in floor_cells for p in f]
    big = [f for f in floor_cells if (max(p[0] for p in f) - min(p[0] for p in f)) > 400]
    if big:  # a huge ground slab: limit the grid to the other parts
        xs = [p[0] for s in solids for p in s["poly"]]
        zs = [p[1] for s in solids for p in s["poly"]]
    grid = Grid(min(xs) - 5, max(xs) + 5, min(zs) - 5, max(zs) + 5)
    # no floor = blocked (cells outside every floor part)
    floor = bytearray(grid.nx * grid.nz)
    fg = Grid(grid.x0, grid.x0 + (grid.nx - 1) * RES, grid.z0, grid.z0 + (grid.nz - 1) * RES)
    for f in floor_cells:
        fg.fill(f)
    floor = fg.blocked
    for n in range(len(floor)):
        if not floor[n]:
            grid.blocked[n] = 1
    head, low = [], []
    for s in solids:
        if s["door"]:
            continue  # all doors open for the route check
        if AGENT_H - 0.01 <= s["bottom"] < BODY_H and s["bottom"] > FLOOR_TOP:
            head.append(s)
            continue  # filled after the others, to see if anything walkable is under it
        grid.fill(s["poly"])
        if s["top"] <= LOW_TOP and s["bottom"] <= FLOOR_TOP + 0.5:
            low.append(s)
    real_head = []
    for s in head:
        probe = Grid(grid.x0, grid.x0 + (grid.nx - 1) * RES, grid.z0, grid.z0 + (grid.nz - 1) * RES)
        probe.fill(s["poly"])
        if any(probe.blocked[n] and not grid.blocked[n] for n in range(len(probe.blocked))):
            real_head.append(s)
    for s in head:
        grid.fill(s["poly"])
    head = real_head
    dist = grid.distance()
    fails = 0

    def clear_at(x, z):
        n = grid.idx(x, z)
        return dist[n] if n is not None else 0.0

    print(f"map {map_dir}: grid {grid.nx} x {grid.nz} cells at {RES} studs, {len(solids)} collidable parts")
    # 1. spawn clearance
    print("\n[1] spawn clearance (need >= %.1f)" % BODY_R)
    bad = 0
    for m in markers:
        pos = m["properties"]["CFrame"]["CFrame"]["position"]
        c = clear_at(pos[0], pos[2])
        if c < BODY_R:
            bad += 1
            print(f"  FAIL {m['name']:<8} at ({pos[0]}, {pos[2]}) clearance {c:.1f}")
    print(f"  {len(markers) - bad}/{len(markers)} ok")
    fails += bad
    # 2. head snags
    print("\n[2] head snags (collidable bottom between %.1f and %.1f)" % (AGENT_H, BODY_H))
    for s in head:
        print(f"  FAIL {s['name']} bottom {s['bottom']:.2f}")
    print(f"  {len(head)} found")
    fails += len(head)
    # 3. low snags
    print("\n[3] low floor clutter a straight-steering zombie can walk into (top <= %.1f, collidable)" % LOW_TOP)
    for s in low:
        print(f"  warn {s['name']} top {s['top']:.2f}")
    print(f"  {len(low)} found")
    # 4/5. reachability + pinch points
    zombie_ok = bytearray(1 if (not grid.blocked[n] and dist[n] >= BODY_R) else 0 for n in range(len(dist)))
    agent_ok = bytearray(1 if (not grid.blocked[n] and dist[n] >= AGENT_R) else 0 for n in range(len(dist)))

    def flood(ok, start):
        seen = bytearray(len(ok))
        if start is None or not ok[start]:
            return seen
        q = deque([start])
        seen[start] = 1
        nx = grid.nx
        while q:
            n = q.popleft()
            i = n % nx
            for m in (n - 1 if i > 0 else -1, n + 1 if i < nx - 1 else -1, n - nx, n + nx):
                if 0 <= m < len(ok) and ok[m] and not seen[m]:
                    seen[m] = 1
                    q.append(m)
        return seen

    def nearest_ok(ok, x, z, r=3.0):
        best, bd = None, 1e9
        steps = int(r / RES)
        for dk in range(-steps, steps + 1):
            for di in range(-steps, steps + 1):
                n = grid.idx(x + di * RES, z + dk * RES)
                if n is not None and ok[n]:
                    d = di * di + dk * dk
                    if d < bd:
                        best, bd = n, d
        return best

    pspawns = [m for m in markers if "PlayerSpawn" in m["properties"]["Tags"]]
    ps = pspawns[0]["properties"]["CFrame"]["CFrame"]["position"]
    body_area = flood(zombie_ok, nearest_ok(zombie_ok, ps[0], ps[2]))
    agent_area = flood(agent_ok, nearest_ok(agent_ok, ps[0], ps[2]))
    print("\n[5] reachability to the player spawns, all doors open, body radius %.1f" % BODY_R)
    bad = 0
    for m in markers:
        if "ZombieSpawn" not in m["properties"]["Tags"]:
            continue
        pos = m["properties"]["CFrame"]["CFrame"]["position"]
        n = nearest_ok(zombie_ok, pos[0], pos[2])
        if n is None or not body_area[n]:
            bad += 1
            print(f"  FAIL {m['name']} at ({pos[0]}, {pos[2]}) cannot reach the player spawns")
    print(f"  {bad} unreachable")
    fails += bad
    print("\n[4] pinch points: pathfinder-walkable but too tight for a scaled zombie (passage width %.1f-%.1f)" % (2 * AGENT_R, 2 * BODY_R))
    pinch = bytearray(1 if (agent_area[n] and not zombie_ok[n]) else 0 for n in range(len(dist)))
    # a gap cell lies in a passage whose free width (blocked-to-blocked along one of 4 directions) is wide enough for
    # the pathfinder (>= 2 x AGENT_R) but narrower than the scaled body (< 2 x BODY_R); the band along a single wall
    # is not a gap (the far side is open)
    gap = bytearray(len(pinch))
    nx = grid.nx
    limit = int(2 * BODY_R / RES) + 2
    for n in range(len(pinch)):
        if not pinch[n]:
            continue
        i, k = n % nx, n // nx
        for di, dk in ((1, 0), (0, 1), (1, 1), (1, -1)):
            step = RES * (math.sqrt(2) if di and dk else 1)
            sides = []
            for sgn in (1, -1):
                hit = None
                for s_ in range(1, limit + 1):
                    ii, kk = i + sgn * di * s_, k + sgn * dk * s_
                    if not (0 <= ii < nx and 0 <= kk < grid.nz) or grid.blocked[kk * nx + ii]:
                        hit = s_ * step
                        break
                sides.append(hit)
            if sides[0] is not None and sides[1] is not None:
                width = sides[0] + sides[1] - step
                if 2 * AGENT_R <= width < 2 * BODY_R:
                    gap[n] = 1
                    break
    seen = bytearray(len(gap))
    clusters = []
    for n in range(len(gap)):
        if gap[n] and not seen[n]:
            comp = []
            q = deque([n])
            seen[n] = 1
            while q:
                c = q.popleft()
                comp.append(c)
                i = c % nx
                for m in (c - 1 if i > 0 else -1, c + 1 if i < nx - 1 else -1, c - nx, c + nx):
                    if 0 <= m < len(gap) and gap[m] and not seen[m]:
                        seen[m] = 1
                        q.append(m)
            if len(comp) >= 2:
                cx = sum(grid.centre(c)[0] for c in comp) / len(comp)
                cz = sum(grid.centre(c)[1] for c in comp) / len(comp)
                clusters.append((cx, cz, len(comp), min(dist[c] for c in comp)))
    for cx, cz, size, mn in sorted(clusters):
        print(f"  warn pinch near ({cx:.0f}, {cz:.0f}): {size} cells, min clearance {mn:.1f}")
    print(f"  {len(clusters)} found")
    # 6. window lanes
    print("\n[6] window entry lanes (straight MoveTo, clearance >= %.1f along the line)" % AGENT_R)
    bars = {}
    for key, v in frames.items():
        if "model" in v:
            bars[key] = v["model"]
    frame_by_id = {k: v["frame"] for k, v in frames.items() if "frame" in v}
    bad = 0
    for m in markers:
        attrs = m.get("attributes") or {}
        bid = attrs.get("BarricadeId")
        if not bid:
            continue
        model = bars.get(bid)
        if model is None:
            continue
        frame = frame_by_id.get(model["attributes"].get("Rojo_Target_PrimaryPart"))
        if frame is None:
            continue
        cf = frame["properties"]["CFrame"]["CFrame"]
        fp, fr = cf["position"], cf["orientation"]
        # D-085: attachments are saved as CFrame (Roblox ignores a saved Position); older files used Position.
        att = {}
        for c in frame.get("children", []):
            props = c.get("properties", {})
            if "CFrame" in props:
                att[c["name"]] = props["CFrame"]["CFrame"]["position"]
            elif "Position" in props:
                att[c["name"]] = props["Position"]

        def world(l):
            return tuple(fp[i] + fr[i][0] * l[0] + fr[i][1] * l[1] + fr[i][2] * l[2] for i in range(3))

        rp = world(att["RepairPoint"])
        sp = m["properties"]["CFrame"]["CFrame"]["position"]
        for sname in ("AttackSpot1", "AttackSpot2", "AttackSpot3"):
            if sname not in att:
                continue
            ap = world(att[sname])
            for (ax, az), (bx, bz), leg in (((sp[0], sp[2]), (ap[0], ap[2]), "spawn->" + sname),
                                            ((ap[0], ap[2]), (rp[0], rp[2]), sname + "->repair")):
                L = math.hypot(bx - ax, bz - az)
                steps = max(1, int(L / RES))
                worst = min(clear_at(ax + (bx - ax) * t / steps, az + (bz - az) * t / steps) for t in range(steps + 1))
                if worst < AGENT_R:
                    bad += 1
                    print(f"  FAIL {m['name']} {leg}: min clearance {worst:.1f}")
    print(f"  {bad} blocked legs")
    fails += bad
    # 7. pocket escape (direct steering with wall slide)
    print("\n[7] pocket escape: straight-at-the-player walk with wall sliding, from every free pocket cell")
    for bid, model in sorted(bars.items()):
        frame = frame_by_id.get(model["attributes"].get("Rojo_Target_PrimaryPart"))
        if frame is None:
            continue
        cf = frame["properties"]["CFrame"]["CFrame"]
        fp, fr = cf["position"], cf["orientation"]
        inx, inz = fr[0][0], fr[2][0]  # local +X = inside
        lx, lz = fr[0][2], fr[2][2]  # local +Z = along the window
        # player-side targets: 12 / 25 studs inside, spread along the wall
        targets = [(fp[0] + inx * d + lx * o, fp[2] + inz * d + lz * o) for d in (12, 25) for o in (-14, -6, 0, 6, 14)]
        targets = [t for t in targets if clear_at(*t) > 0.5]
        # pocket cells: flood from the linked spawns over body-walkable floor, never crossing to the inside of the wall
        linked = [m for m in markers if (m.get("attributes") or {}).get("BarricadeId") == bid]
        region = set()
        q = deque()
        for m in linked:
            pos = m["properties"]["CFrame"]["CFrame"]["position"]
            n = nearest_ok(zombie_ok, pos[0], pos[2])
            if n is not None and n not in region:
                region.add(n)
                q.append(n)
        while q:
            c = q.popleft()
            i = c % nx
            for mm in (c - 1 if i > 0 else -1, c + 1 if i < nx - 1 else -1, c - nx, c + nx):
                if 0 <= mm < len(zombie_ok) and zombie_ok[mm] and mm not in region:
                    x, z = grid.centre(mm)
                    if (x - fp[0]) * inx + (z - fp[2]) * inz < -1 and math.hypot(x - fp[0], z - fp[2]) < 40:
                        region.add(mm)
                        q.append(mm)
        starts = [grid.centre(c) for c in region if (c % nx) % 4 == 0 and (c // nx) % 4 == 0]
        ok = total = 0
        for sx0, sz0 in starts:
            for tx, tz in targets:
                total += 1
                if slide_walk(clear_at, sx0, sz0, tx, tz, fp, inx, inz):
                    ok += 1
                elif os.environ.get("RC_DEBUG") == bid:
                    print(f"    stuck: from ({sx0:.1f}, {sz0:.1f}) toward ({tx:.1f}, {tz:.1f})")
        if total:
            share = ok / total
            flag = "ok  " if share >= 0.9 else "WARN"
            print(f"  {flag} {bid}: {ok}/{total} start/target pairs get through ({share:.0%})")
    print(f"\nhard failures: {fails}")
    return 1 if fails else 0


GRID_TOL = 0.3  # absorbs the 0.5-stud raster error of the clearance field (cell-centre distances)


def slide_walk(clear_at, x, z, tx, tz, fp, inx, inz, step=0.5, max_steps=500):
    """Point body (radius BODY_R) steering straight at (tx, tz), like ZombieAIService's direct steering. When the next
    step is blocked it slides: the wish is projected onto the wall tangent (normal = gradient of the clearance field);
    if the wish is within ~15 degrees of the wall normal, or the projection points back into another wall (a concave
    corner), the body stops. Success = it crosses to the inside of the barricade wall (> 3 studs past the frame)."""
    r = BODY_R - GRID_TOL
    for _ in range(max_steps):
        if (x - fp[0]) * inx + (z - fp[2]) * inz > 3:
            return True
        wx, wz = tx - x, tz - z
        L = math.hypot(wx, wz)
        if L < 1:
            return True
        wx, wz = wx / L, wz / L
        if clear_at(x + wx * step, z + wz * step) >= r:
            x, z = x + wx * step, z + wz * step
            continue
        h = 0.5
        gx = clear_at(x + h, z) - clear_at(x - h, z)
        gz = clear_at(x, z + h) - clear_at(x, z - h)
        g = math.hypot(gx, gz)
        if g < 1e-6:
            return False
        nx_, nz_ = gx / g, gz / g
        dot = wx * nx_ + wz * nz_
        tx_, tz_ = wx - dot * nx_, wz - dot * nz_
        t = math.hypot(tx_, tz_)
        if t < 0.26:
            return False  # pushing (almost) straight into the wall: no slide
        tx_, tz_ = tx_ / t, tz_ / t
        moved = False
        here = clear_at(x, z)
        for st in (step, step / 2, step / 4):
            push = max(0.0, r + 0.1 - here)
            nxp, nzp = x + tx_ * st + nx_ * push, z + tz_ * st + nz_ * push
            # a slide may run along the clearance iso-line: accept it if it does not get tighter than where we are
            if clear_at(nxp, nzp) >= min(r, here) - 0.05:
                x, z, moved = nxp, nzp, True
                break
        if not moved:
            return False
    return False


if __name__ == "__main__":
    if len(sys.argv) != 2:
        print("usage: python -I maps/tools/route_check.py <map folder>")
        sys.exit(2)
    sys.exit(main(sys.argv[1]))
