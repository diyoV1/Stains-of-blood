"""Store art for Stains of Blood: game thumbnail (1920x1080) and icon (512x512), drawn from code (original art, no
assets, no third-party images). Owner request 2026-12-08: "a thumbnail for a good game that brings players".

Run:  python -I content/tools/make_store_art.py <output folder>
Writes thumbnail_1920x1080.png, thumbnail_story_1920x1080.png and icon_512.png.
"""
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = sys.argv[1] if len(sys.argv) > 1 else "."
os.makedirs(OUT, exist_ok=True)
FONTS = "C:/Windows/Fonts/"
TITLE_FONT = FONTS + "impact.ttf"
SUB_FONT = FONTS + "bahnschrift.ttf"


def gradient(w, h, stops):
    """Vertical gradient: stops = [(y share, (r, g, b)), ...]."""
    ys = np.linspace(0, 1, h)
    img = np.zeros((h, w, 3), dtype=np.float32)
    for c in range(3):
        col = np.interp(ys, [s for s, _ in stops], [rgb[c] for _, rgb in stops])
        img[:, :, c] = col[:, None]
    return img


def radial(w, h, cx, cy, r, color, strength=1.0, power=2.0):
    yy, xx = np.mgrid[0:h, 0:w]
    d = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2) / r
    a = np.clip(1 - d, 0, 1) ** power * strength
    return a[:, :, None] * np.array(color, dtype=np.float32)[None, None, :]


def to_img(arr):
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGB")


def zombie(draw, x, ground, h, color, rng, lean=None):
    """A shambling figure: arms forward, head down, ragged."""
    s = h / 100
    lean = rng.uniform(-8, 14) if lean is None else lean
    hip = (x, ground - 48 * s)
    sh = (x + lean * s, ground - 82 * s)
    # legs
    step = rng.uniform(6, 16)
    for dx in (-step, step * 0.6):
        draw.line([hip, (x + dx * s, ground)], fill=color, width=int(11 * s))
    # torso
    draw.line([hip, sh], fill=color, width=int(20 * s))
    draw.polygon([(sh[0] - 13 * s, sh[1]), (sh[0] + 13 * s, sh[1]), (hip[0] + 11 * s, hip[1] + 6 * s),
                  (hip[0] - 12 * s, hip[1] + 4 * s)], fill=color)
    # head (drooping)
    hx, hy = sh[0] + 5 * s, sh[1] - 9 * s
    draw.ellipse([hx - 7 * s, hy - 8 * s, hx + 7 * s, hy + 8 * s], fill=color)
    # arms reaching forward (toward the viewer's left / right at random)
    d = rng.choice((-1, 1))
    for k, up in enumerate((0, 6)):
        ax = sh[0] + d * (34 + rng.uniform(-6, 6)) * s
        ay = sh[1] + (6 + up + rng.uniform(-4, 8)) * s
        draw.line([(sh[0] + d * 6 * s, sh[1] + 4 * s), (ax, ay)], fill=color, width=int(8 * s))
        for f in range(3):
            draw.line([(ax, ay), (ax + d * 6 * s, ay + (f - 1) * 3 * s)], fill=color, width=max(1, int(2.5 * s)))


def heart(draw, cx, cy, size, fill):
    pts = []
    for i in range(200):
        t = i / 200 * 2 * math.pi
        x = 16 * math.sin(t) ** 3
        y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
        pts.append((cx + x * size / 32, cy - y * size / 32))
    draw.polygon(pts, fill=fill)


def glow_text(base, text, font, center, fill_top, fill_bottom, glow_color, glow_radius, outline=6, drips=True):
    w, h = base.size
    layer = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(layer)
    bbox = d.textbbox((0, 0), text, font=font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    x, y = center[0] - tw / 2 - bbox[0], center[1] - th / 2 - bbox[1]
    d.text((x, y), text, font=font, fill=255)
    # glow
    glow = layer.filter(ImageFilter.GaussianBlur(glow_radius))
    glow_rgb = Image.new("RGB", (w, h), glow_color)
    base.paste(glow_rgb, (0, 0), glow.point(lambda v: min(255, int(v * 1.8))))
    # dark outline
    edge = layer.filter(ImageFilter.MaxFilter(outline * 2 + 1))
    base.paste(Image.new("RGB", (w, h), (12, 2, 2)), (0, 0), edge)
    # gradient fill (hot metal: pale top, blood bottom) with a few cracks
    grad = to_img(gradient(w, h, [(0, fill_top), ((y + th * 0.25) / h, fill_top), ((y + th) / h, fill_bottom), (1, fill_bottom)]))
    mask = layer.copy()
    md = ImageDraw.Draw(mask)
    rng = random.Random(7)
    for _ in range(int(tw / 40)):
        cx = x + rng.uniform(0, tw)
        cy = y + rng.uniform(th * 0.1, th * 0.9)
        pts = [(cx, cy)]
        for _ in range(4):
            cx += rng.uniform(-14, 14)
            cy += rng.uniform(-10, 10)
            pts.append((cx, cy))
        md.line(pts, fill=0, width=2)
    base.paste(grad, (0, 0), mask)
    # drips under the letters
    dd = ImageDraw.Draw(base)
    for _ in range(int(tw / 70) if drips else 0):
        dx = x + rng.uniform(tw * 0.03, tw * 0.97)
        top = y + th * 0.92
        ln = rng.uniform(th * 0.12, th * 0.5)
        wd = rng.uniform(5, 11)
        dd.rounded_rectangle([dx - wd / 2, top, dx + wd / 2, top + ln], radius=wd / 2, fill=fill_bottom)
        dd.ellipse([dx - wd * 0.8, top + ln - wd * 0.6, dx + wd * 0.8, top + ln + wd], fill=fill_bottom)
    return (x, y, tw, th)


def embers(img, n, rng, area):
    layer = Image.new("RGB", img.size, (0, 0, 0))
    d = ImageDraw.Draw(layer)
    x0, y0, x1, y1 = area
    for _ in range(n):
        x, y = rng.uniform(x0, x1), rng.uniform(y0, y1)
        r = rng.uniform(1.2, 4.2)
        c = (255, rng.randint(90, 180), rng.randint(20, 60))
        d.ellipse([x - r, y - r, x + r, y + r], fill=c)
    glow = layer.filter(ImageFilter.GaussianBlur(3))
    arr = np.asarray(img, dtype=np.float32) + np.asarray(glow, dtype=np.float32) * 1.4 + np.asarray(layer, dtype=np.float32) * 0.8
    return to_img(arr)


def vignette(img, strength=0.75):
    w, h = img.size
    yy, xx = np.mgrid[0:h, 0:w]
    d = np.sqrt(((xx - w / 2) / (w / 2)) ** 2 + ((yy - h / 2) / (h / 2)) ** 2)
    m = 1 - np.clip((d - 0.55) / 0.9, 0, 1) * strength
    return to_img(np.asarray(img, dtype=np.float32) * m[:, :, None])


def grain(img, amount=10, seed=3):
    rs = np.random.RandomState(seed)
    arr = np.asarray(img, dtype=np.float32)
    n = rs.normal(0, amount, arr.shape[:2])[:, :, None]
    return to_img(arr + n)


# ------------------------------------------------------------------------------------------------ thumbnail
def thumbnail(path, variant="main"):
    W, H = 1920, 1080
    rng = random.Random(42 if variant == "main" else 9)
    sky = gradient(W, H, [(0, (18, 2, 4)), (0.35, (70, 6, 8)), (0.62, (190, 50, 18)), (0.7, (255, 120, 40)),
                          (0.72, (60, 14, 10)), (1, (8, 2, 2))])
    # the Heart in the sky: a big pulsing glow
    hx, hy = (960, 600) if variant == "main" else (960, 420)
    sky += radial(W, H, hx, hy, 620, (255, 40, 20), 0.85, 1.6)
    sky += radial(W, H, hx, hy, 260, (255, 150, 80), 0.7, 2.2)
    img = to_img(sky)
    d = ImageDraw.Draw(img)
    # skyline silhouettes
    far = (34, 6, 6)
    ground = int(H * 0.71)
    d.polygon([(0, ground), (0, ground - 60), (300, ground - 110), (620, ground - 70), (900, ground - 120),
               (1300, ground - 80), (1600, ground - 130), (1920, ground - 70), (1920, ground)], fill=(48, 10, 8))
    # bell tower (left)
    d.rectangle([180, ground - 380, 250, ground], fill=far)
    d.polygon([(170, ground - 380), (260, ground - 380), (215, ground - 470)], fill=far)
    d.ellipse([196, ground - 350, 234, ground - 312], fill=(255, 60, 40))
    # cooling towers (middle)
    for cx, wd, ht in ((720, 150, 300), (880, 130, 260)):
        d.polygon([(cx - wd / 2, ground), (cx - wd * 0.33, ground - ht * 0.6), (cx - wd * 0.4, ground - ht),
                   (cx + wd * 0.4, ground - ht), (cx + wd * 0.33, ground - ht * 0.6), (cx + wd / 2, ground)], fill=far)
    # foundry + chimneys (right)
    d.rectangle([1450, ground - 220, 1820, ground], fill=far)
    for cx in (1500, 1600, 1760):
        d.rectangle([cx - 20, ground - 420, cx + 20, ground - 220], fill=far)
    img = img.filter(ImageFilter.GaussianBlur(1.2))
    # the Heart itself
    hl = Image.new("RGB", (W, H), (0, 0, 0))
    hd = ImageDraw.Draw(hl)
    heart(hd, hx, hy, 300, (255, 40, 30))
    img = to_img(np.asarray(img, dtype=np.float32) + np.asarray(hl.filter(ImageFilter.GaussianBlur(40)), dtype=np.float32) * 1.3)
    d = ImageDraw.Draw(img)
    heart(d, hx, hy, 230, (150, 6, 10))
    heart(d, hx - 10, hy - 12, 165, (205, 18, 20))
    for k in range(6):  # veins
        a = k / 6 * math.pi * 2 + 0.3
        pts = [(hx, hy)]
        x, y = hx, hy
        for _ in range(5):
            x += math.cos(a) * 24 + rng.uniform(-6, 6)
            y += math.sin(a) * 18 + rng.uniform(-6, 6)
            pts.append((x, y))
        d.line(pts, fill=(255, 120, 90), width=3)
    # fog band
    fog = np.zeros((H, W, 3), dtype=np.float32)
    fog += radial(W, H, W / 2, ground + 30, 1500, (160, 60, 40), 0.35, 1.0)
    img = to_img(np.asarray(img, dtype=np.float32) + fog)
    # the horde: three depth rows, far ones dim red, near ones black with a red rim
    d = ImageDraw.Draw(img)
    for row, (count, hmin, hmax, base_y, col) in enumerate((
            (26, 70, 100, ground + 30, (40, 8, 8)),
            (14, 150, 210, ground + 150, (22, 4, 4)),
            (7, 320, 430, H + 20, (6, 1, 1)))):
        for i in range(count):
            x = (i + rng.uniform(0.1, 0.9)) * W / count
            if row == 2 and 640 < x < 1280:
                continue  # keep the centre clear for the title
            zombie(d, x, base_y + rng.uniform(-10, 10), rng.uniform(hmin, hmax), col, rng)
    # rim light on the near row (red edge on the side facing the Heart)
    img = embers(img, 170, rng, (0, 0, W, H))
    # blood splatter across the bottom corners
    d = ImageDraw.Draw(img)
    for _ in range(14):  # a few dark drips from the top edge
        cx = rng.uniform(0, W)
        ln = rng.uniform(20, 90)
        wd = rng.uniform(6, 14)
        d.rounded_rectangle([cx - wd / 2, -10, cx + wd / 2, ln], radius=wd / 2, fill=(90, 4, 6))
        d.ellipse([cx - wd * 0.8, ln - wd * 0.6, cx + wd * 0.8, ln + wd], fill=(90, 4, 6))
    # title
    big = ImageFont.truetype(TITLE_FONT, 250)
    sub = ImageFont.truetype(SUB_FONT, 58)
    title_y = 230 if variant == "main" else 820
    glow_text(img, "STAINS OF BLOOD", big, (W / 2, title_y), (255, 236, 220), (200, 14, 16), (255, 40, 20), 26, 7)
    d = ImageDraw.Draw(img)
    tag = "ZOMBIES  •  3-CHAPTER STORY  •  CO-OP  •  PVP" if variant == "main" else "THE STORY: 3 CHAPTERS • CUTSCENES • BOSSES"
    bbox = d.textbbox((0, 0), tag, font=sub)
    tx = W / 2 - (bbox[2] - bbox[0]) / 2
    ty = title_y + 150
    d.rectangle([tx - 30, ty - 12, tx + (bbox[2] - bbox[0]) + 30, ty + (bbox[3] - bbox[1]) + 26], fill=(10, 2, 2))
    d.text((tx, ty), tag, font=sub, fill=(255, 210, 190))
    if variant == "main":
        badge = ImageFont.truetype(TITLE_FONT, 74)
        a, b = "PLAY WITH ", "FRIENDS"
        wa = d.textlength(a, font=badge)
        wb = d.textlength(b, font=badge)
        d.rounded_rectangle([60, 920, 60 + wa + wb + 70, 1035], radius=18, fill=(170, 10, 14), outline=(255, 120, 90), width=4)
        d.text((95, 930), a, font=badge, fill=(255, 240, 230))
        d.text((95 + wa, 930), b, font=badge, fill=(255, 215, 110))
    img = vignette(img, 0.7)
    img = grain(img, 7)
    img.save(path)


# ------------------------------------------------------------------------------------------------ icon
def icon(path):
    S = 512
    rng = random.Random(5)
    bg = gradient(S, S, [(0, (40, 4, 6)), (1, (8, 1, 2))])
    bg += radial(S, S, S / 2, S * 0.42, 300, (255, 40, 20), 0.9, 1.6)
    img = to_img(bg)
    hl = Image.new("RGB", (S, S), (0, 0, 0))
    heart(ImageDraw.Draw(hl), S / 2, S * 0.42, 300, (255, 40, 30))
    img = to_img(np.asarray(img, dtype=np.float32) + np.asarray(hl.filter(ImageFilter.GaussianBlur(26)), dtype=np.float32))
    d = ImageDraw.Draw(img)
    heart(d, S / 2, S * 0.42, 250, (140, 6, 10))
    heart(d, S / 2 - 10, S * 0.42 - 12, 180, (210, 20, 22))
    # a crack through the heart (it split in two)
    x, y = S / 2 + 4, S * 0.42 - 120
    pts = [(x, y)]
    while y < S * 0.42 + 110:
        x += rng.uniform(-16, 16)
        y += rng.uniform(18, 30)
        pts.append((x, y))
    d.line(pts, fill=(20, 2, 2), width=9)
    # drips
    for _ in range(7):
        dx = S / 2 + rng.uniform(-90, 90)
        top = S * 0.42 + rng.uniform(40, 90)
        ln = rng.uniform(30, 90)
        d.rounded_rectangle([dx - 6, top, dx + 6, top + ln], radius=6, fill=(170, 8, 12))
    img = embers(img, 40, rng, (0, 0, S, S))
    f = ImageFont.truetype(TITLE_FONT, 84)
    glow_text(img, "STAINS", f, (S / 2, S * 0.80), (255, 236, 220), (200, 14, 16), (255, 40, 20), 14, 5)
    f2 = ImageFont.truetype(TITLE_FONT, 64)
    glow_text(img, "OF BLOOD", f2, (S / 2, S * 0.92), (255, 236, 220), (200, 14, 16), (255, 40, 20), 12, 4)
    img = vignette(img, 0.55)
    img.save(path)


if __name__ == "__main__":
    thumbnail(os.path.join(OUT, "thumbnail_1920x1080.png"), "main")
    thumbnail(os.path.join(OUT, "thumbnail_story_1920x1080.png"), "story")
    icon(os.path.join(OUT, "icon_512.png"))
    print("wrote", OUT)
