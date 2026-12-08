"""Store art v2 (owner 2026-12-08: "dont look like a zombie game"): Roblox-style blocky zombies (green skin, glowing red
eyes, torn bloody clothes, arms out) charging a survivor who is shooting, under a red moon. Original art from code.
Run:  python -I content/tools/store_art_v2.py <output folder>
"""
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

sys.path.insert(0, os.path.dirname(__file__))
from make_store_art import gradient, radial, to_img, glow_text, vignette, grain, TITLE_FONT, SUB_FONT  # noqa: E402

OUT = sys.argv[1] if len(sys.argv) > 1 else "."
FOG = np.array((70, 22, 20), dtype=np.float32)


def shade(c, k):
    return tuple(int(max(0, min(255, v * k))) for v in c)


def fogged(c, f):
    return tuple(int(c[i] * (1 - f) + FOG[i] * f) for i in range(3))


def box3d(d, x0, y0, w, h, dep, color, f=0.0):
    """Front face (x0, y0, w, h) plus a right side face and a top face going back-right by `dep`."""
    ox, oy = dep * 0.55, -dep * 0.35
    front, side, top = fogged(color, f), fogged(shade(color, 0.62), f), fogged(shade(color, 1.18), f)
    d.polygon([(x0 + w, y0), (x0 + w + ox, y0 + oy), (x0 + w + ox, y0 + h + oy), (x0 + w, y0 + h)], fill=side)
    d.polygon([(x0, y0), (x0 + ox, y0 + oy), (x0 + w + ox, y0 + oy), (x0 + w, y0)], fill=top)
    d.rectangle([x0, y0, x0 + w, y0 + h], fill=front)


def zombie(img, d, glow, x, ground, u, rng, f=0.0, lunge=0.0):
    skin = rng.choice([(104, 150, 74), (120, 160, 90), (96, 130, 70), (130, 150, 96)])
    shirt = rng.choice([(70, 90, 130), (110, 84, 60), (190, 190, 180), (60, 70, 60), (130, 40, 40)])
    pants = rng.choice([(40, 50, 90), (50, 44, 40), (30, 30, 34)])
    blood = (120, 8, 10)
    step = rng.uniform(-0.4, 0.4)
    dep = u * 0.9
    # back leg, back arm (darker, behind)
    box3d(d, x - u * 0.1 + step * u, ground - 2 * u, u, 2 * u, dep, shade(pants, 0.75), f)
    sy = ground - 4 * u + lunge * u * 0.3
    box3d(d, x - u * 2.6 - lunge * u, sy + u * 0.35, u * 2.0, u * 0.85, dep, shade(skin, 0.75), f)
    # front leg
    box3d(d, x - u - step * u, ground - 2 * u, u, 2 * u, dep, pants, f)
    # torso with torn hem and blood
    box3d(d, x - u, sy, 2 * u, 2 * u, dep, shirt, f)
    for _ in range(4):
        bx, by, br = x + rng.uniform(-0.8, 0.6) * u, sy + rng.uniform(0.2, 1.7) * u, rng.uniform(0.12, 0.35) * u
        d.ellipse([bx - br, by - br, bx + br, by + br], fill=fogged(blood, f))
    for k in range(5):  # torn hem: skin showing in jagged bites
        tx = x - u + (k + 0.5) * 0.4 * u
        d.polygon([(tx - 0.16 * u, sy + 2 * u), (tx + 0.16 * u, sy + 2 * u), (tx, sy + 2 * u - rng.uniform(0.2, 0.5) * u)],
                  fill=fogged(skin, f))
    # head (slightly tilted forward = shifted left)
    hx, hy = x - u * 0.62 - lunge * u * 0.2, sy - 1.25 * u
    box3d(d, hx, hy, 1.25 * u, 1.25 * u, dep * 0.9, skin, f)
    # eyes: glowing red, mouth: dark gash with teeth
    for ex in (hx + 0.2 * u, hx + 0.72 * u):
        d.rectangle([ex, hy + 0.35 * u, ex + 0.24 * u, hy + 0.55 * u], fill=(255, 40, 30))
        gd = ImageDraw.Draw(glow)
        r = 0.32 * u
        gd.ellipse([ex + 0.12 * u - r, hy + 0.45 * u - r, ex + 0.12 * u + r, hy + 0.45 * u + r], fill=(255, 30, 20))
    d.rectangle([hx + 0.25 * u, hy + 0.78 * u, hx + 1.0 * u, hy + 1.05 * u], fill=fogged((40, 6, 6), f))
    for k in range(4):
        tx = hx + 0.3 * u + k * 0.18 * u
        d.rectangle([tx, hy + 0.78 * u, tx + 0.09 * u, hy + 0.88 * u], fill=fogged((220, 210, 170), f))
    d.ellipse([hx + 0.85 * u, hy + 0.1 * u, hx + 1.15 * u, hy + 0.35 * u], fill=fogged(blood, f))
    # front arm reaching
    box3d(d, x - u * 2.9 - lunge * u, sy + u * 0.05, u * 2.3, u * 0.85, dep, skin, f)
    hand_x = x - u * 2.9 - lunge * u
    for k in range(3):
        d.rectangle([hand_x - 0.32 * u, sy + u * (0.08 + k * 0.27), hand_x, sy + u * (0.22 + k * 0.27)], fill=fogged(skin, f))
    d.rectangle([x - u * 1.8, sy + 0.05 * u, x - u * 1.3, sy + 0.9 * u], fill=fogged(shade(shirt, 0.9), f))  # sleeve rag


def survivor(d, glow, x, ground, u):
    skin, vest, pants = (230, 190, 150), (34, 36, 40), (50, 56, 70)
    dep = u * 0.9
    box3d(d, x - u, ground - 2 * u, u, 2 * u, dep, pants)
    box3d(d, x + 0.1 * u, ground - 2 * u, u, 2 * u, dep, shade(pants, 0.85))
    sy = ground - 4 * u
    box3d(d, x - u, sy, 2.1 * u, 2 * u, dep, vest)
    d.rectangle([x - 0.7 * u, sy + 0.3 * u, x + 0.9 * u, sy + 0.9 * u], fill=(60, 64, 50))  # pouches
    box3d(d, x - 0.55 * u, sy - 1.25 * u, 1.25 * u, 1.25 * u, dep * 0.9, skin)
    d.rectangle([x - 0.6 * u, sy - 1.32 * u, x + 0.75 * u, sy - 0.98 * u], fill=(30, 30, 30))  # cap
    d.rectangle([x + 0.25 * u, sy - 0.85 * u, x + 0.45 * u, sy - 0.68 * u], fill=(20, 20, 20))  # eye
    # arms forward holding the rifle
    box3d(d, x + 0.6 * u, sy + 0.35 * u, 1.9 * u, 0.8 * u, dep, skin)
    gx, gy = x + 1.2 * u, sy + 0.3 * u
    d.rectangle([gx, gy, gx + 3.2 * u, gy + 0.42 * u], fill=(24, 24, 26))
    d.rectangle([gx + 0.5 * u, gy + 0.42 * u, gx + 0.9 * u, gy + 1.0 * u], fill=(24, 24, 26))
    d.rectangle([gx - 0.6 * u, gy + 0.1 * u, gx, gy + 0.6 * u], fill=(60, 40, 28))
    mx, my = gx + 3.2 * u, gy + 0.2 * u
    return mx, my


def thumbnail(path):
    W, H = 1920, 1080
    rng = random.Random(11)
    sky = gradient(W, H, [(0, (10, 2, 4)), (0.4, (60, 8, 10)), (0.68, (150, 40, 24)), (0.7, (40, 12, 10)), (1, (12, 4, 4))])
    sky += radial(W, H, 1350, 300, 700, (255, 50, 30), 0.7, 1.8)
    img = to_img(sky)
    d = ImageDraw.Draw(img)
    d.ellipse([1240, 190, 1460, 410], fill=(255, 90, 60))  # red moon
    d.ellipse([1300, 230, 1340, 260], fill=(230, 70, 50))
    ground = int(H * 0.69)
    far = (36, 10, 10)
    # dead trees + graves + fence on the horizon
    for tx in (80, 400, 1700, 1860):
        d.rectangle([tx - 8, ground - 260, tx + 8, ground], fill=far)
        for k in range(4):
            a = rng.uniform(-2.4, -0.7)
            d.line([(tx, ground - 120 - k * 35), (tx + math.cos(a) * 90, ground - 120 - k * 35 + math.sin(a) * 60)], fill=far, width=6)
    for k in range(30):
        gx = rng.uniform(0, W)
        d.rectangle([gx - 10, ground - 34, gx + 10, ground], fill=(50, 14, 12))
    img = img.filter(ImageFilter.GaussianBlur(1.5))
    d = ImageDraw.Draw(img)
    d.rectangle([0, ground, W, H], fill=(26, 10, 8))
    glow = Image.new("RGB", (W, H), (0, 0, 0))
    # the horde: far rows first (small, foggy), near ones big
    rows = [(18, 14, ground + 40, 0.75, 700, W + 40), (10, 24, ground + 120, 0.45, 820, W + 60),
            (6, 42, ground + 240, 0.2, 860, W + 80)]
    for n, u, gy, f, xa, xb in rows:
        for i in range(n):
            zombie(img, d, glow, rng.uniform(xa, xb), gy + rng.uniform(-12, 12), u * rng.uniform(0.9, 1.1), rng, f)
    # hero zombie lunging out of the right edge
    zombie(img, d, glow, 1640, H + 60, 92, random.Random(3), 0.0, lunge=0.6)
    # survivor on the left, shooting
    mx, my = survivor(d, glow, 330, H - 40, 62)
    # flashlight cone + tracers + muzzle flash
    cone = Image.new("RGB", (W, H), (0, 0, 0))
    cd = ImageDraw.Draw(cone)
    cd.polygon([(mx, my), (1500, my - 260), (1500, my + 200)], fill=(90, 80, 60))
    img = to_img(np.asarray(img, dtype=np.float32) + np.asarray(cone.filter(ImageFilter.GaussianBlur(30)), dtype=np.float32) * 0.35)
    d = ImageDraw.Draw(img)
    for k, (tx, ty) in enumerate([(1180, my - 60), (1420, my + 40), (980, my - 20)]):
        d.line([(mx + 40, my), (tx, ty)], fill=(255, 230, 150), width=4 - k)
        for _ in range(14):  # blood burst at the hit
            r = rng.uniform(3, 11)
            bx, by = tx + rng.uniform(-40, 40), ty + rng.uniform(-30, 30)
            d.ellipse([bx - r, by - r, bx + r, by + r], fill=(170, 10, 12))
    gd = ImageDraw.Draw(glow)
    gd.ellipse([mx - 60, my - 60, mx + 90, my + 60], fill=(255, 200, 90))
    pts = []
    for k in range(16):
        a = k / 16 * math.pi * 2
        r = 70 if k % 2 == 0 else 26
        pts.append((mx + 20 + math.cos(a) * r * 1.4, my + math.sin(a) * r))
    d.polygon(pts, fill=(255, 230, 140))
    img = to_img(np.asarray(img, dtype=np.float32) + np.asarray(glow.filter(ImageFilter.GaussianBlur(10)), dtype=np.float32) * 1.3)
    # title
    big = ImageFont.truetype(TITLE_FONT, 210)
    glow_text(img, "STAINS OF BLOOD", big, (W / 2, 150), (255, 236, 220), (200, 14, 16), (255, 40, 20), 24, 7)
    d = ImageDraw.Draw(img)
    sub = ImageFont.truetype(SUB_FONT, 54)
    tag = "ZOMBIE SURVIVAL  •  STORY  •  CO-OP"
    w = d.textlength(tag, font=sub)
    d.rectangle([W / 2 - w / 2 - 28, 268, W / 2 + w / 2 + 28, 345], fill=(10, 2, 2))
    d.text((W / 2 - w / 2, 276), tag, font=sub, fill=(255, 210, 190))
    badge = ImageFont.truetype(TITLE_FONT, 70)
    a, b = "SURVIVE ", "THE HORDE"
    wa, wb = d.textlength(a, font=badge), d.textlength(b, font=badge)
    bx = W - wa - wb - 110
    d.rounded_rectangle([bx, 60 + 880, bx + wa + wb + 60, 60 + 990], radius=16, fill=(170, 10, 14), outline=(255, 120, 90), width=4)
    d.text((bx + 30, 950), a, font=badge, fill=(255, 240, 230))
    d.text((bx + 30 + wa, 950), b, font=badge, fill=(255, 215, 110))
    img = vignette(img, 0.6)
    grain(img, 6).save(path)


def icon(path):
    S = 512
    rng = random.Random(4)
    bg = gradient(S, S, [(0, (40, 6, 6)), (1, (8, 2, 2))])
    bg += radial(S, S, S / 2, S / 2, 330, (255, 40, 20), 0.8, 1.6)
    img = to_img(bg)
    d = ImageDraw.Draw(img)
    glow = Image.new("RGB", (S, S), (0, 0, 0))
    # a big blocky zombie head, 3/4 view
    skin = (108, 152, 78)
    box3d(d, 96, 70, 280, 280, 120, skin)
    gd = ImageDraw.Draw(glow)
    for ex in (140, 270):
        d.rectangle([ex, 160, ex + 64, 205], fill=(255, 40, 30))
        gd.ellipse([ex - 22, 146, ex + 86, 220], fill=(220, 20, 10))
        d.rectangle([ex + 24, 172, ex + 40, 192], fill=(255, 220, 200))
    d.rectangle([150, 250, 330, 310], fill=(40, 6, 6))
    for k in range(6):
        d.rectangle([158 + k * 29, 250, 172 + k * 29, 272], fill=(225, 215, 175))
        d.rectangle([164 + k * 29, 292, 176 + k * 29, 310], fill=(225, 215, 175))
    for _ in range(9):  # wounds and blood
        r = rng.uniform(8, 22)
        x, y = rng.uniform(110, 360), rng.uniform(80, 340)
        if 140 < x < 340 and 150 < y < 315:
            continue
        d.ellipse([x - r, y - r, x + r, y + r], fill=(130, 10, 12))
    for _ in range(5):
        dx = rng.uniform(160, 320)
        ln = rng.uniform(30, 70)
        d.rounded_rectangle([dx - 6, 305, dx + 6, 305 + ln], radius=6, fill=(160, 8, 10))
    img = to_img(np.asarray(img, dtype=np.float32) + np.asarray(glow.filter(ImageFilter.GaussianBlur(14)), dtype=np.float32) * 0.9)
    f = ImageFont.truetype(TITLE_FONT, 74)
    glow_text(img, "STAINS OF BLOOD", f, (S / 2, S * 0.88), (255, 236, 220), (200, 14, 16), (255, 40, 20), 12, 5)
    vignette(img, 0.5).save(path)


thumbnail(os.path.join(OUT, "thumbnail_1920x1080.png"))
icon(os.path.join(OUT, "icon_512.png"))
print("wrote", OUT)
