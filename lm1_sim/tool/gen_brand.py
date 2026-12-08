#!/usr/bin/env python3
"""JB Golf brand pipeline (single source of truth).

1. Extracts the ball from assets/golfball_user.png (circle fitted to the
   ball's shaded rim).
2. Composes the mark: the ball with a soft vignette, no lettering.
3. Saves assets/jb_ball.png (in-app logo, transparent) and the launcher
   icons: the ball resting on a true-to-scale wooden golf tee, on a
   solid dark-green rounded tile.
"""
from PIL import Image, ImageDraw, ImageFilter, ImageFont
import numpy as np
import os

ASSETS = "assets"
RES = "android/app/src/main/res"
TILE = (30, 65, 50)  # dark golf green, solid


def extract_ball():
    im = Image.open(os.path.join(ASSETS, "golfball_user.png")).convert("RGB")
    w, h = im.size
    gray = np.array(im).astype(int).mean(axis=2)
    dark = gray < 215

    best = (0, 0, 0)
    for y in range(h):
        xs = np.where(dark[y])[0]
        if len(xs) > 1 and xs[-1] - xs[0] > best[0]:
            best = (xs[-1] - xs[0], xs[0], y)
    chord, xl, y_chord = best
    cx = xl + chord / 2
    r = chord / 2
    ys = np.where(dark[:, int(cx)])[0]
    cy = ys[ys > y_chord][-1] - r

    S = 4
    big = Image.new("L", (w * S, h * S), 0)
    ImageDraw.Draw(big).ellipse(
        [(cx - r) * S, (cy - r) * S, (cx + r) * S, (cy + r) * S], fill=255)
    mask = big.resize((w, h), Image.LANCZOS)
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    out.paste(im, (0, 0), mask)
    m = int(r * 0.02)
    return out.crop((int(cx - r - m), int(cy - r - m),
                     int(cx + r + m), int(cy + r + m)))


def vignette(ball):
    """Darken the ball's rim slightly so it reads as a sphere."""
    side = ball.size[0]
    yy, xx = np.mgrid[0:side, 0:side]
    nx = (xx - side / 2) / (side / 2)
    ny = (yy - side / 2) / (side / 2)
    dist = np.sqrt(nx ** 2 + ny ** 2)
    v = np.clip(1 - 0.42 * np.clip((dist - 0.55) / 0.5, 0, 1) ** 1.6, 0, 1)
    arr = np.array(ball).astype(float)
    arr[:, :, :3] *= v[:, :, None]
    return Image.fromarray(arr.clip(0, 255).astype(np.uint8), "RGBA")




def compose_mark():
    """The ball alone, no lettering (transparent background)."""
    return vignette(extract_ball()).resize((512, 512), Image.LANCZOS)


def rounded_tile(size, radius_frac=0.22):
    tile = Image.new("RGBA", (size, size), TILE + (255,))
    S4 = size * 4
    mask = Image.new("L", (S4, S4), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        [0, 0, S4 - 1, S4 - 1], radius=int(size * radius_frac * 4), fill=255)
    mask = mask.resize((size, size), Image.LANCZOS)
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out.paste(tile, (0, 0), mask)
    return out, mask


TEE_LIGHT = (247, 232, 184)
TEE_DARK = (201, 172, 108)
TEE_SHADOW = (120, 98, 56)


def tee_mark(n, ball_d):
    """A realistic golf tee, drawn to true proportions in an n x n box.

    [ball_d] is the ball's diameter in pixels. A real tee's cup is about
    0.46 of the ball's width, its shaft about 0.24, and about one ball
    diameter of it shows below the ball. The cup's center sits at the top
    of the box (y = 0.06 n). Light falls from the upper left.
    """
    img = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    cx = n / 2

    cup_w = ball_d * 0.46
    stem_w = ball_d * 0.24
    tip_w = ball_d * 0.15
    cup_cy = n * 0.06
    shoulder_y = cup_cy + ball_d * 0.22
    tip_y = cup_cy + ball_d * 1.0

    # Silhouette: half-width sampled down the shaft with a smooth taper.
    def half_width(y):
        if y <= shoulder_y:
            t = (y - cup_cy) / max(1.0, shoulder_y - cup_cy)
            t = min(1.0, max(0.0, t))
            # Shoulder rounds in quickly from the cup width.
            e = t * t * (3 - 2 * t)
            return (cup_w + (stem_w - cup_w) * e) / 2
        t = (y - shoulder_y) / max(1.0, tip_y - shoulder_y)
        t = min(1.0, max(0.0, t))
        e = t * t * (3 - 2 * t)
        return (stem_w + (tip_w - stem_w) * e) / 2

    mask = Image.new("L", (n, n), 0)
    md = ImageDraw.Draw(mask)
    steps = 160
    left, right = [], []
    for i in range(steps + 1):
        y = cup_cy + (tip_y - cup_cy) * i / steps
        w = half_width(y)
        left.append((cx - w, y))
        right.append((cx + w, y))
    poly = left + right[::-1]
    md.polygon(poly, fill=255)
    # Cup: a shallow ellipse at the top, slightly wider than the shaft.
    md.ellipse([cx - cup_w / 2, cup_cy - ball_d * 0.03,
                cx + cup_w / 2, cup_cy + ball_d * 0.07], fill=255)
    # Rounded tip.
    md.ellipse([cx - tip_w / 2, tip_y - tip_w * 0.5,
                cx + tip_w / 2, tip_y + tip_w * 0.5], fill=255)

    m = np.array(mask).astype(float) / 255.0
    yy, xx = np.mgrid[0:n, 0:n].astype(float)

    # Base wood color: light from the upper left, darker to the right,
    # and darker again toward the tip.
    across = np.clip((xx - (cx - stem_w / 2)) / stem_w, 0, 1)
    down = np.clip((yy - cup_cy) / (tip_y - cup_cy), 0, 1)
    shade = 0.55 * across + 0.30 * down
    base = np.zeros((n, n, 3))
    for c in range(3):
        base[:, :, c] = TEE_LIGHT[c] * (1 - shade) + TEE_DARK[c] * shade

    # Soft highlight streak down the lit side.
    streak = np.exp(-((xx - (cx - stem_w * 0.22)) ** 2) / (2 * (stem_w * 0.10) ** 2))
    streak *= np.clip(1 - down, 0, 1)
    for c in range(3):
        base[:, :, c] += (255 - base[:, :, c]) * 0.35 * streak

    # Contact shadow inside the cup, cast by the ball.
    cup_shadow = Image.new("L", (n, n), 0)
    ImageDraw.Draw(cup_shadow).ellipse(
        [cx - cup_w * 0.46, cup_cy - ball_d * 0.01,
         cx + cup_w * 0.46, cup_cy + ball_d * 0.10], fill=210)
    cup_shadow = cup_shadow.filter(ImageFilter.GaussianBlur(ball_d * 0.035))
    cs = np.array(cup_shadow).astype(float) / 255.0 * m
    for c in range(3):
        base[:, :, c] = base[:, :, c] * (1 - 0.55 * cs) + TEE_SHADOW[c] * 0.55 * cs

    # Rim light along the left edge so the silhouette reads.
    edge = np.array(mask.filter(ImageFilter.FIND_EDGES)).astype(float) / 255.0
    edge *= np.clip(1 - across, 0, 1)
    for c in range(3):
        base[:, :, c] += (255 - base[:, :, c]) * 0.25 * np.clip(edge, 0, 1)

    out = np.dstack([base.clip(0, 255), m * 255]).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def launcher(mark, size):
    """Ball resting on a wooden golf tee, on a solid dark-green tile."""
    SS = 4  # supersample the whole icon
    n = size * SS
    tile, tile_mask = rounded_tile(n)

    ball_r = n * 0.21
    ball_d = ball_r * 2
    cx = n / 2
    ball_cy = n * 0.32

    tee = tee_mark(n, ball_d)
    # Align the tee's cup just under the ball.
    tee_offset_y = int(ball_cy + ball_r * 0.80 - n * 0.06)

    # Cast shadow of tee + ball on the grass: offset down and right,
    # blurred, in a darker green.
    shadow = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.ellipse([cx - ball_r * 0.9, ball_cy + ball_r * 0.55,
                cx + ball_r * 1.25, ball_cy + ball_r * 1.45], fill=(0, 0, 0, 90))
    sd.rounded_rectangle([cx - ball_d * 0.05, tee_offset_y + ball_d * 0.2,
                          cx + ball_d * 0.16, tee_offset_y + ball_d * 0.95],
                         radius=ball_d * 0.06, fill=(0, 0, 0, 70))
    shadow = shadow.filter(ImageFilter.GaussianBlur(n * 0.02))
    tile.alpha_composite(shadow)

    tile.alpha_composite(tee, (0, tee_offset_y))

    b = mark.resize((int(ball_r * 2), int(ball_r * 2)), Image.LANCZOS)
    tile.alpha_composite(b, (int(cx - ball_r), int(ball_cy - ball_r)))

    out = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    out.paste(tile, (0, 0), tile_mask)
    return out.resize((size, size), Image.LANCZOS)


mark = compose_mark()
mark.save(os.path.join(ASSETS, "jb_ball.png"))
print("  asset: assets/jb_ball.png")

for density, size in {"mdpi": 48, "hdpi": 72, "xhdpi": 96,
                      "xxhdpi": 144, "xxxhdpi": 192}.items():
    out = os.path.join(RES, f"mipmap-{density}")
    os.makedirs(out, exist_ok=True)
    launcher(mark, size).save(os.path.join(out, "ic_launcher.png"))
    print(f"  {density}: {size}x{size}")
print("Done.")
