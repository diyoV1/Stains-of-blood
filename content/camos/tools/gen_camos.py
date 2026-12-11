"""Generates the Stains of Blood camo textures (D-108): original, procedural, seamless (tileable) PNGs.

Every pattern is built from periodic noise (FFT-filtered white noise wraps around by construction) or wrap-around
Voronoi cells, so each image tiles without seams on a gun. Output: content/camos/png/<index>_<slug>.png (512 x 512)
and content/camos/sheet.png (a contact sheet for review). Our own art: no third-party images are used.

Run: python -I content/camos/tools/gen_camos.py
"""

import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

N = 512
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "png")


# ---------------------------------------------------------------------------------------------------- noise tools
def fbm(seed, scale=8.0, power=2.0, aniso=(1.0, 1.0)):
    """Periodic fractal noise in 0..1. scale ~ feature count across the tile, power = spectral falloff."""
    rng = np.random.default_rng(seed)
    white = rng.standard_normal((N, N))
    fy = np.fft.fftfreq(N)[:, None] * N / aniso[1]
    fx = np.fft.fftfreq(N)[None, :] * N / aniso[0]
    f = np.sqrt(fx * fx + fy * fy)
    f[0, 0] = 1
    amp = 1.0 / (1.0 + (f / scale) ** power)
    amp /= np.maximum(f, 1) ** 0.5
    amp[0, 0] = 0
    out = np.real(np.fft.ifft2(np.fft.fft2(white) * amp))
    out -= out.min()
    return out / out.max()


def band(seed, scale):
    """Noise with mostly one feature size (blobs)."""
    rng = np.random.default_rng(seed)
    white = rng.standard_normal((N, N))
    fy = np.fft.fftfreq(N)[:, None] * N
    fx = np.fft.fftfreq(N)[None, :] * N
    f = np.sqrt(fx * fx + fy * fy)
    amp = np.exp(-((f - scale) ** 2) / (2 * (scale * 0.5) ** 2))
    amp[0, 0] = 0
    out = np.real(np.fft.ifft2(np.fft.fft2(white) * amp))
    out -= out.min()
    return out / out.max()


def voronoi(seed, cells, jitter=1.0):
    """Wrap-around Voronoi: (F1 distance, F2 - F1 edge distance, cell id), distances in pixels."""
    rng = np.random.default_rng(seed)
    pts = rng.random((cells, 2)) * N
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    d = np.empty((cells, N, N), np.float32)
    for i, (px, py) in enumerate(pts):
        dx = np.abs(xx - px)
        dx = np.minimum(dx, N - dx)
        dy = np.abs(yy - py)
        dy = np.minimum(dy, N - dy)
        d[i] = np.sqrt(dx * dx + dy * dy)
    order = np.argpartition(d, 1, axis=0)[:2]
    f1 = np.take_along_axis(d, order[0:1], 0)[0]
    f2 = np.take_along_axis(d, order[1:2], 0)[0]
    swap = f2 < f1
    f1, f2 = np.where(swap, f2, f1), np.where(swap, f1, f2)
    ids = np.where(swap, order[1], order[0])
    other = np.where(swap, order[0], order[1])

    def delta(idx):
        dx = xx - pts[idx, 0]
        dy = yy - pts[idx, 1]
        dx = (dx + N / 2) % N - N / 2
        dy = (dy + N / 2) % N - N / 2
        return dx, dy

    ax, ay = delta(ids)
    bx, by = delta(other)
    gap = np.sqrt((ax - bx) ** 2 + (ay - by) ** 2)
    edge = (f2 * f2 - f1 * f1) / (2 * np.maximum(gap, 1e-3))  # true distance to the cell border
    return f1, edge, ids


def warp(img, seed, amount):
    """Domain warp with periodic noise (wraps)."""
    wx = (fbm(seed, 4) - 0.5) * amount
    wy = (fbm(seed + 1, 4) - 0.5) * amount
    yy, xx = np.mgrid[0:N, 0:N]
    sx = (xx + wx).astype(int) % N
    sy = (yy + wy).astype(int) % N
    return img[sy, sx]


def hexrgb(h):
    h = h.lstrip("#")
    return np.array([int(h[i : i + 2], 16) for i in (0, 2, 4)], np.float32)


def layers(masks, colors):
    """Paint: colors[0] is the base, colors[i] fills where masks[i-1] is true (later on top)."""
    out = np.zeros((N, N, 3), np.float32)
    out[:] = hexrgb(colors[0])
    for m, c in zip(masks, colors[1:]):
        out[m] = hexrgb(c)
    return out


def lerp3(t, a, b):
    t = np.clip(t, 0, 1)[..., None]
    return hexrgb(a) * (1 - t) + hexrgb(b) * t


def ramp(t, stops):
    """Colour ramp: stops = [(pos, hex), ...]."""
    t = np.clip(t, 0, 1)
    out = np.zeros((N, N, 3), np.float32)
    for (p0, c0), (p1, c1) in zip(stops[:-1], stops[1:]):
        m = (t >= p0) & (t <= p1)
        u = ((t - p0) / max(p1 - p0, 1e-6))[m][..., None]
        out[m] = hexrgb(c0) * (1 - u) + hexrgb(c1) * u
    return out


def grain(img, seed, amount=10):
    g = (fbm(seed, 120, 1.0) - 0.5) * amount
    return img + g[..., None]


def shade(img, seed, amount=0.18):
    """Large soft light / wear variation."""
    s = 1 + (fbm(seed, 3) - 0.5) * amount * 2
    return img * s[..., None]


def pixelate(img, block):
    small = img[::block, ::block]
    return np.repeat(np.repeat(small, block, 0), block, 1)[:N, :N]


def scratches(img, seed, count=60, color="#d8d2c8", alpha=0.35):
    rng = np.random.default_rng(seed)
    pil = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8))
    over = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    d = ImageDraw.Draw(over)
    c = tuple(int(x) for x in hexrgb(color))
    for _ in range(count):
        x, y = rng.random(2) * N
        a = rng.random() * math.pi
        ln = 8 + rng.random() * 40
        for ox in (-N, 0, N):
            for oy in (-N, 0, N):
                d.line(
                    [(x + ox, y + oy), (x + ox + math.cos(a) * ln, y + oy + math.sin(a) * ln)],
                    fill=c + (int(255 * alpha * rng.random()),),
                    width=1,
                )
    pil = Image.alpha_composite(pil.convert("RGBA"), over).convert("RGB")
    return np.asarray(pil).astype(np.float32)


# ---------------------------------------------------------------------------------------------------- pattern kinds
def p_blotch(seed, colors, scale=5, cut=(0.45, 0.55, 0.62)):
    """Woodland-style: stacked thresholded blobs."""
    masks = []
    for i, c in enumerate(cut):
        n = warp(fbm(seed + i * 7, scale + i), seed + 50 + i, 30)
        masks.append(n > c)
    return layers(masks, colors)


def p_digital(seed, colors, scale=6, block=16, cut=(0.45, 0.55, 0.62)):
    masks = []
    for i, c in enumerate(cut):
        n = fbm(seed + i * 7, scale + i * 2)
        n = pixelate(n, block)
        masks.append(n > c)
    return layers(masks, colors)


def p_tiger(seed, colors, freq=9, cut=0.62):
    yy, xx = np.mgrid[0:N, 0:N] / N
    t = np.sin(2 * math.pi * (xx * freq) + (fbm(seed, 4) - 0.5) * 9)
    t = (t + 1) / 2
    stripes = (t * fbm(seed + 3, 10, 1.2)) > cut * 0.55
    second = (t > 0.85) & (fbm(seed + 9, 6) > 0.5)
    return layers([stripes, second], colors)


def p_hex(seed, colors, cells=8):
    # flat-top hex grid that tiles: cell size chosen to divide N
    s = N / cells
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    h = s * math.sqrt(3) / 2
    rows = np.round(N / h)
    h = N / rows
    r = yy / h
    q = (xx - (np.floor(r) % 2) * s / 2) / s
    cx = (np.floor(q) + 0.5) * s + (np.floor(r) % 2) * s / 2
    cy = (np.floor(r) + 0.5) * h
    d = np.maximum(np.abs(xx - cx) / (s / 2), np.abs(yy - cy) / (h / 2))
    rng = np.random.default_rng(seed)
    pick = rng.integers(0, 3, (int(rows) + 2, cells + 2))
    ci = pick[np.floor(r).astype(int) % pick.shape[0], np.floor(q).astype(int) % pick.shape[1]]
    out = np.zeros((N, N, 3), np.float32)
    for k in range(3):
        out[ci == k] = hexrgb(colors[k])
    out[d > 0.86] = hexrgb(colors[3])
    return out


def p_carbon(seed, colors, weave=24):
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    cell = N / weave
    u = (xx / cell) % 2
    v = (yy / cell) % 2
    checker = ((np.floor(xx / cell) + np.floor(yy / cell)) % 2) == 0
    fiber = np.where(checker, np.sin(xx * math.pi * 2 / (cell / 3)), np.sin(yy * math.pi * 2 / (cell / 3)))
    sheen = np.where(checker, np.sin(v * math.pi), np.sin(u * math.pi))
    t = 0.35 + 0.25 * fiber * 0.3 + 0.4 * sheen
    return lerp3(t, colors[0], colors[1])


def p_marble(seed, colors, freq=3, turb=6):
    yy, xx = np.mgrid[0:N, 0:N] / N
    t = np.sin(2 * math.pi * (xx * freq + yy * freq) + fbm(seed, 6, 1.6) * turb)
    vein = np.abs(t) ** 0.25
    img = lerp3(vein, colors[1], colors[0])
    fine = np.abs(np.sin(2 * math.pi * (xx * freq * 2) + fbm(seed + 5, 10, 1.4) * turb * 1.5)) ** 0.15
    return img * (0.75 + 0.25 * fine[..., None])


def p_cracks(seed, colors, cells=40, glow=6.0):
    """Lava / magma: dark plates, glowing cracks (colors: plate, crack hot, crack core)."""
    _, edge, _ = voronoi(seed, cells)
    edge = warp(edge, seed + 1, 12)
    glow *= 0.9  # true border distance: keep the glow narrow (the field steps far from a border)
    hot = np.exp(-edge / glow)
    core = np.exp(-edge / (glow * 0.35))
    plate = lerp3(fbm(seed + 2, 12, 1.4), colors[0], "#000000") * 0.9 + hexrgb(colors[0]) * 0.1
    img = plate * (1 - hot[..., None]) + hexrgb(colors[1]) * hot[..., None]
    return img * (1 - core[..., None]) + hexrgb(colors[2]) * core[..., None]


def p_cells(seed, colors, cells=60):
    """Scales / plates: per-cell colour with dark seams."""
    f1, edge, ids = voronoi(seed, cells)
    rng = np.random.default_rng(seed)
    t = rng.random(cells)[ids]
    img = lerp3(t, colors[0], colors[1])
    bevel = np.clip(edge / 7, 0, 1) ** 0.6  # tiles darken toward their seams (a bevel), flat in the middle
    img *= (0.62 + 0.38 * bevel)[..., None]
    img[edge < 1.6] = hexrgb(colors[2])
    return img


def p_damascus(seed, colors, freq=14):
    yy, xx = np.mgrid[0:N, 0:N] / N
    w = fbm(seed, 3, 1.8) * 5 + fbm(seed + 1, 8) * 1.5
    t = (np.sin(2 * math.pi * (yy * freq) + w * 6) + 1) / 2
    return lerp3(t ** 1.5, colors[0], colors[1])


def p_brushed(seed, colors, streak=0.25):
    """Brushed metal (colors: dark, light)."""
    n = fbm(seed, 160, 1.0, aniso=(40.0, 1.0))
    n2 = fbm(seed + 1, 3)
    t = 0.45 + (n - 0.5) * streak * 2 + (n2 - 0.5) * 0.25
    return lerp3(t, colors[0], colors[1])


def p_speckle(seed, colors, scale=60):
    n = fbm(seed, scale, 1.2)
    img = lerp3(fbm(seed + 1, 6), colors[0], colors[1])
    img[n > 0.72] = hexrgb(colors[2])
    img[n < 0.22] = hexrgb(colors[3])
    return img


def p_rust(seed, colors):
    n = warp(fbm(seed, 10, 1.5), seed + 1, 25)
    img = ramp(n, [(0, colors[0]), (0.45, colors[1]), (0.7, colors[2]), (1, colors[3])])
    pits = fbm(seed + 3, 90, 1.0) > 0.78
    img[pits] *= 0.55
    return img


def p_splatter(seed, colors, count=90):
    img = shade(np.zeros((N, N, 3)) + hexrgb(colors[0]), seed, 0.15)
    rng = np.random.default_rng(seed)
    pil = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8))
    d = ImageDraw.Draw(pil)
    for _ in range(count):
        x, y = rng.random(2) * N
        r = 2 + rng.random() ** 3 * 26
        c = colors[1 + int(rng.random() * (len(colors) - 1))]
        col = tuple(int(v) for v in hexrgb(c))
        for ox in (-N, 0, N):
            for oy in (-N, 0, N):
                d.ellipse([x + ox - r, y + oy - r, x + ox + r, y + oy + r], fill=col)
                for _ in range(3):
                    a = rng.random() * math.tau
                    l = r * (1.5 + rng.random() * 2)
                    rr = r * 0.25
                    ex, ey = x + ox + math.cos(a) * l, y + oy + math.sin(a) * l
                    d.ellipse([ex - rr, ey - rr, ex + rr, ey + rr], fill=col)
    return np.asarray(pil).astype(np.float32)


def p_engraved(seed, colors):
    """Silver / Gold: polished brushed metal, engraved scrollwork (iso-lines of warped noise), a soft sheen."""
    img = p_brushed(seed, colors[:2], 0.12)
    n = warp(fbm(seed + 3, 3, 2.2), seed + 4, 30)
    lines = np.abs(((n * 7) % 1) - 0.5)
    engraved = lines < 0.035
    fill = (n * 7 % 2) < 1
    img[engraved] = img[engraved] * 0.45
    img[fill & ~engraved] = img[fill & ~engraved] * 1.06
    yy, xx = np.mgrid[0:N, 0:N] / N
    sheen = np.exp(-(((xx + yy) % 1 - 0.5) ** 2) / 0.02)  # diagonal light band (tiles)
    return img + hexrgb(colors[2]) * 0.35 * sheen[..., None]


def p_galaxy(seed):
    """Ultra: deep space nebula, star dust and bright stars (tiles)."""
    neb = warp(fbm(seed, 5, 1.6), seed + 1, 60)
    neb2 = warp(fbm(seed + 2, 9, 1.4), seed + 3, 40)
    img = ramp(neb, [(0, "#02010a"), (0.45, "#0b0630"), (0.62, "#3a1080"), (0.8, "#a030c8"), (1, "#ff7ae0")])
    img += ramp(neb2, [(0, "#000000"), (0.6, "#000000"), (0.85, "#1440a0"), (1, "#40c0ff")]) * 0.8
    rng = np.random.default_rng(seed)
    dust = fbm(seed + 4, 200, 0.6)
    img[dust > 0.8] += 60
    pil = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8))
    d = ImageDraw.Draw(pil)
    for _ in range(260):
        x, y = rng.random(2) * N
        r = rng.random() ** 6 * 3.2 + 0.4
        b = int(180 + rng.random() * 75)
        col = (b, b, 255) if rng.random() < 0.5 else (255, b, 255)
        d.ellipse([x - r, y - r, x + r, y + r], fill=col)
        if r > 2:
            d.line([(x - r * 4, y), (x + r * 4, y)], fill=col, width=1)
            d.line([(x, y - r * 4), (x, y + r * 4)], fill=col, width=1)
    return np.asarray(pil).astype(np.float32)


def p_devil(seed):
    """Devil: obsidian-black plates, molten blood-red veins, ember sparks, scorched edges (tiles)."""
    _, edge, ids = voronoi(seed, 18)
    edge = warp(edge, seed + 1, 18)
    _, edge2, _ = voronoi(seed + 5, 90)
    rng = np.random.default_rng(seed)
    base_t = fbm(seed + 2, 14, 1.3)
    img = ramp(base_t, [(0, "#050102"), (0.5, "#140306"), (1, "#2a0508")])
    scorch = np.exp(-edge / 12)
    img = img * (1 - scorch[..., None] * 0.6) + hexrgb("#5a0a04") * scorch[..., None] * 0.6
    hot = np.exp(-edge / 5)
    core = np.exp(-edge / 2)
    img = img * (1 - hot[..., None]) + hexrgb("#ff1a0a") * hot[..., None]
    img = img * (1 - core[..., None]) + hexrgb("#ffb070") * core[..., None]
    fine = np.exp(-edge2 / 2) * (fbm(seed + 6, 6) > 0.55)
    img = img * (1 - fine[..., None] * 0.8) + hexrgb("#c01008") * fine[..., None] * 0.8
    pil = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8))
    d = ImageDraw.Draw(pil)
    # burnt-in infernal rings: a glowing double ring with thorns (our own mark, no religious symbol)
    glow = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    g = ImageDraw.Draw(glow)
    for _ in range(3):
        cx, cy = rng.random(2) * N
        r = 34 + rng.random() * 26
        for ox in (-N, 0, N):
            for oy in (-N, 0, N):
                x, y = cx + ox, cy + oy
                g.ellipse([x - r, y - r, x + r, y + r], outline=(255, 40, 10, 200), width=3)
                g.ellipse([x - r * 0.78, y - r * 0.78, x + r * 0.78, y + r * 0.78], outline=(255, 90, 30, 150), width=2)
                for k in range(12):
                    a = k * math.tau / 12
                    g.line([(x + math.cos(a) * r, y + math.sin(a) * r), (x + math.cos(a) * r * 1.22, y + math.sin(a) * r * 1.22)], fill=(255, 30, 10, 180), width=3)
    pil = Image.alpha_composite(pil.convert("RGBA"), glow).convert("RGB")
    d = ImageDraw.Draw(pil)
    for _ in range(140):
        x, y = rng.random(2) * N
        r = rng.random() ** 4 * 2.2 + 0.5
        col = (255, int(60 + rng.random() * 140), 20)
        d.ellipse([x - r, y - r, x + r, y + r], fill=col)
    return np.asarray(pil).astype(np.float32)


def p_satan(seed):
    """Satan's Blood (D-140): wet blood running over charred flesh, hellfire veins, dark drips (tiles)."""
    flesh = warp(fbm(seed, 10, 1.5), seed + 1, 50)
    img = ramp(flesh, [(0, "#020000"), (0.45, "#180204"), (0.75, "#3c0408"), (1, "#6a0a0c")])
    _, edge, _ = voronoi(seed + 2, 30)
    edge = warp(edge, seed + 3, 34)
    img = img * (1 - np.exp(-edge / 7)[..., None]) + hexrgb("#c80a04") * np.exp(-edge / 7)[..., None]
    core = np.exp(-edge / 1.6)
    img = img * (1 - core[..., None]) + hexrgb("#ffb040") * core[..., None]
    # blood: thick vertical runs with a wet highlight on the left edge
    run = fbm(seed + 4, 3, 3.0, (4.0, 1.0))
    run = warp(run, seed + 5, 30)
    wet = np.clip((run - 0.52) * 9, 0, 1)
    blood = ramp(fbm(seed + 6, 20, 1.4), [(0, "#5a0004"), (1, "#a80208")])
    img = img * (1 - wet[..., None] * 0.92) + blood * wet[..., None] * 0.92
    shine = np.clip((wet - np.roll(wet, 4, axis=1)) * 1.2, 0, 1) * wet
    img = img + hexrgb("#ff8a80") * (shine * 0.5)[..., None]
    return img


# ---------------------------------------------------------------------------------------------------- the camo list
# Must match CamoConfig.CAMOS order (6 tracks x 9, then Silver, Gold, Ultra, Devil). (slug, painter)
def camo_list():
    S = 0
    L = []

    def add(slug, fn):
        nonlocal S
        S += 1
        L.append((slug, (lambda s=S * 101, f=fn: f(s))))

    # Decay (kills)
    add("rust", lambda s: scratches(p_rust(s, ["#3a1a0c", "#7a3414", "#b0581c", "#d08a40"]), s, 40))
    add("bone", lambda s: shade(grain(p_marble(s, ["#ece2cc", "#b8a88a"], 2, 3), s, 8), s))
    add("ash", lambda s: grain(p_blotch(s, ["#5a5856", "#3c3a39", "#77736e", "#262524"], 6), s, 12))
    add("moss", lambda s: grain(p_blotch(s, ["#3c4a22", "#55682a", "#24301a", "#7a8a3a"], 5), s, 14))
    add("bog", lambda s: grain(p_blotch(s, ["#4a3a26", "#2e2418", "#6a5434", "#3a4a2a"], 4), s, 12))
    add("tar", lambda s: shade(p_marble(s, ["#0c0b0a", "#2a2620"], 2, 9), s, 0.3))
    add("kiln_clay", lambda s: grain(p_cells(s, ["#a85434", "#c8744a", "#4a2214"], 45), s, 10))
    add("grave_dirt", lambda s: grain(p_speckle(s, ["#4a3828", "#2c2018", "#7a6a58", "#18100a"]), s, 16))
    add("coffin_oak", lambda s: grain(p_damascus(s, ["#2a160c", "#6a4026"], 22), s, 10))
    # Stone (headshots)
    add("tomb_marble", lambda s: grain(p_marble(s, ["#f2f0ec", "#7a7a80"], 3, 7), s, 5))
    add("red_granite", lambda s: grain(p_speckle(s, ["#8a4a44", "#a86058", "#e0c0b0", "#2a1414"], 80), s, 10))
    add("basalt", lambda s: grain(p_cells(s, ["#2a2a2c", "#3a3a3e", "#101012"], 70), s, 8))
    add("desert_grave", lambda s: grain(p_blotch(s, ["#c8a878", "#a88458", "#e0c89a", "#7a5a3a"], 4), s, 10))
    add("blue_slate", lambda s: grain(p_damascus(s, ["#2c3a4c", "#5a6e88"], 9), s, 8))
    add("crypt_cobble", lambda s: grain(p_cells(s, ["#6a6660", "#8a857c", "#2a2826"], 30), s, 14))
    add("river_pebble", lambda s: grain(p_cells(s, ["#7a7468", "#a89e8c", "#4a463e"], 90), s, 8))
    add("old_road", lambda s: grain(p_speckle(s, ["#4a4a4e", "#5a5a5e", "#9a9aa0", "#222224"], 120), s, 12))
    add("obsidian", lambda s: p_marble(s, ["#020203", "#3a3448"], 4, 10))
    # Beast (special kills)
    add("tanned_hide", lambda s: grain(p_blotch(s, ["#8a5a32", "#6a4224", "#a8784a", "#4a2c16"], 7), s, 18))
    add("stitched_skin", lambda s: grain(p_cells(s, ["#c8a088", "#b08a72", "#5a1414"], 14), s, 10))
    add("scale", lambda s: grain(p_cells(s, ["#2a4a26", "#4a7a3a", "#0e1a0c"], 140), s, 8))
    add("venom", lambda s: p_cracks(s, ["#0a1a0a", "#2a8a20", "#a0ff60"], 30, 5))
    add("bile", lambda s: grain(p_blotch(s, ["#8a9020", "#5a6010", "#b8c040", "#3a3a08"], 6), s, 14))
    add("acid", lambda s: p_digital(s, ["#1a2410", "#5aa018", "#8ae020", "#c0ff40"], 6, 16))
    add("ironhide", lambda s: scratches(p_hex(s, ["#5a5c62", "#6a6c72", "#4a4c52", "#1a1a1c"], 10), s, 80))
    add("crawler", lambda s: grain(p_tiger(s, ["#2a2628", "#0e0c0e", "#4a2020"], 7), s, 10))
    add("hound", lambda s: p_tiger(s, ["#1a1414", "#d86a18", "#f0a040"], 11))
    # Fire (multi-kills)
    add("ember", lambda s: p_cracks(s, ["#1a0804", "#c83a0a", "#ffb040"], 50, 5))
    add("cinder", lambda s: grain(p_speckle(s, ["#1e1a18", "#2a2420", "#e06018", "#0a0808"], 90), s, 10))
    add("char", lambda s: grain(p_cells(s, ["#141212", "#221e1c", "#050404"], 40), s, 6))
    add("flame", lambda s: ramp(warp(fbm(s, 6, 1.6), s, 80), [(0, "#3a0400"), (0.4, "#c02000"), (0.65, "#ff7a00"), (0.85, "#ffd040"), (1, "#fff6c0")]))
    add("smoke", lambda s: ramp(warp(fbm(s, 4, 1.5), s, 60), [(0, "#1a1a1c"), (0.5, "#5a5a5e"), (1, "#b0b0b4")]))
    add("brimstone", lambda s: grain(p_cells(s, ["#c0a020", "#e0c440", "#5a4a08"], 55), s, 12))
    add("magma", lambda s: p_cracks(s, ["#140202", "#ff2a00", "#ffe080"], 35, 8))
    add("furnace_brick", lambda s: grain(p_cells(s, ["#8a3a24", "#a84a2c", "#2a1008"], 26), s, 14))
    add("forge_steel", lambda s: p_damascus(s, ["#4a2a1a", "#e09050"], 18))
    # Blood (close kills)
    add("blood", lambda s: p_splatter(s, ["#3a0406", "#8a0a10", "#b01018", "#600008"]))
    add("clot", lambda s: grain(p_blotch(s, ["#4a0408", "#2a0204", "#7a0a10", "#140102"], 7), s, 12))
    add("vein", lambda s: p_cracks(s, ["#5a0a10", "#2a3aa0", "#6a80ff"], 25, 3))
    add("gore", lambda s: p_digital(s, ["#3a0406", "#7a0a10", "#a01418", "#e0c0b0"], 7, 8))
    add("butcher_tile", lambda s: p_splatter(s, ["#e4e0d8", "#8a0a10", "#b01018"], 40))
    add("scab", lambda s: grain(p_speckle(s, ["#5a2a20", "#7a3a2a", "#a0503a", "#200806"], 50), s, 14))
    add("flesh", lambda s: grain(p_marble(s, ["#d09080", "#8a3a3a"], 3, 6), s, 8))
    add("bruise", lambda s: grain(p_blotch(s, ["#4a2a5a", "#2a1a3a", "#6a7a3a", "#8a3a4a"], 5), s, 12))
    add("crimson", lambda s: p_damascus(s, ["#3a0006", "#e0102a"], 16))
    # Cold (long kills)
    add("frost", lambda s: p_cracks(s, ["#a8c8e0", "#e8f4ff", "#ffffff"], 60, 3))
    add("glacier", lambda s: ramp(warp(fbm(s, 5, 1.5), s, 50), [(0, "#0a2a4a"), (0.5, "#3a7ab0"), (0.8, "#a0d8f0"), (1, "#ffffff")]))
    add("snowfall", lambda s: p_digital(s, ["#e8ecf0", "#b0bcc8", "#7a8898", "#ffffff"], 6, 16))
    add("salt", lambda s: grain(p_cells(s, ["#d8d4cc", "#eeeae2", "#9a948a"], 80), s, 8))
    add("steel", lambda s: p_brushed(s, ["#5a5e66", "#b8bcc4"]))
    add("gunmetal", lambda s: p_carbon(s, ["#141518", "#4a4e56"], 24))
    add("night", lambda s: p_digital(s, ["#10141e", "#1e2638", "#2c3650", "#06080c"], 6, 12))
    add("ghost", lambda s: ramp(warp(fbm(s, 4, 1.5), s, 70), [(0, "#c0c8d0"), (0.5, "#e8eef4"), (0.8, "#ffffff"), (1, "#d0e8ff")]))
    add("moonlight", lambda s: grain(p_marble(s, ["#c8d0e0", "#5a6a8a"], 2, 8), s, 6))
    # Mastery
    add("silver", lambda s: p_engraved(s, ["#7a8088", "#f4f8ff", "#ffffff"]))
    add("gold", lambda s: p_engraved(s, ["#7a4a08", "#ffd860", "#fff0b0"]))
    add("ultra", p_galaxy)
    add("devil", p_devil)
    return L


def main():
    os.makedirs(OUT, exist_ok=True)
    items = camo_list()
    want = int(sys.argv[1]) if len(sys.argv) > 1 else None
    thumbs = []
    for i, (slug, fn) in enumerate(items, 1):
        if want and i != want:
            continue
        img = np.clip(fn(), 0, 255).astype(np.uint8)
        pil = Image.fromarray(img)
        pil.save(os.path.join(OUT, f"{i:02d}_{slug}.png"), optimize=True)
        thumbs.append((i, slug, pil))
    if want is None or want == 65:  # D-140: the story skin sits after the five elemental camos (59-64 use no image)
        Image.fromarray(np.clip(p_satan(666), 0, 255).astype(np.uint8)).save(os.path.join(OUT, "65_satans_blood.png"))
    if want:
        return
    # contact sheet: 2x2 tiles of each (shows seams) in an 8-wide grid
    cell, cols = 160, 8
    rows = math.ceil(len(thumbs) / cols)
    sheet = Image.new("RGB", (cols * cell, rows * (cell + 18)), (10, 8, 8))
    d = ImageDraw.Draw(sheet)
    for k, (i, slug, pil) in enumerate(thumbs):
        t = pil.resize((cell // 2, cell // 2))
        tile = Image.new("RGB", (cell, cell))
        for ox in (0, cell // 2):
            for oy in (0, cell // 2):
                tile.paste(t, (ox, oy))
        x, y = (k % cols) * cell, (k // cols) * (cell + 18)
        sheet.paste(tile, (x, y))
        d.text((x + 3, y + cell + 2), f"{i} {slug}", fill=(220, 200, 190))
    sheet.save(os.path.join(HERE, "..", "sheet.png"))
    print(f"{len(thumbs)} camos -> {OUT}")


if __name__ == "__main__":
    main()
