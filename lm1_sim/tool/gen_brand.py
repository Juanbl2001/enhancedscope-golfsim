#!/usr/bin/env python3
"""JB Golf brand pipeline (single source of truth).

1. Extracts the ball from assets/golfball_user.png (circle fitted to the
   ball's shaded rim).
2. Composes the mark: the ball with a soft vignette, and "JB" in Poppins
   ExtraBold LETTERPRESSED into the surface (inner shadow above, light
   highlight below) so it reads as stamped, not pasted on.
3. Saves assets/jb_ball.png (in-app logo, transparent) and the launcher
   icons (ball on a dark-green rounded tile with a drop shadow).
"""
from PIL import Image, ImageDraw, ImageFilter, ImageFont
import numpy as np
import os

FONT = "assets/fonts/Poppins-ExtraBold.ttf"  # SIL OFL
INK = (35, 43, 26)
ASSETS = "assets"
RES = "android/app/src/main/res"
TILE_TOP = (30, 37, 27)
TILE_BOTTOM = (12, 16, 10)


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


def letterpress(ball):
    """Stamp 'JB' into the ball: shadow above, highlight below, ink on top."""
    side = ball.size[0]
    font = ImageFont.truetype(FONT, int(side * 0.30))
    mask = Image.new("L", (side, side), 0)
    d = ImageDraw.Draw(mask)
    tb = d.textbbox((0, 0), "JB", font=font)
    tw, th = tb[2] - tb[0], tb[3] - tb[1]
    tx, ty = side / 2 - tw / 2 - tb[0], side / 2 - th / 2 - tb[1]
    d.text((tx, ty), "JB", font=font, fill=255)

    out = ball.copy()
    px = np.array(out).astype(float)

    def blend(layer_mask, color, alpha):
        nonlocal px
        a = (np.array(layer_mask).astype(float) / 255.0) * alpha
        for c in range(3):
            px[:, :, c] = px[:, :, c] * (1 - a) + color[c] * a

    # Soft dark inner shadow, shifted UP (the stamp's upper wall).
    shadow = Image.new("L", (side, side), 0)
    shadow.paste(mask, (0, -int(side * 0.006)))
    shadow = shadow.filter(ImageFilter.GaussianBlur(side * 0.006))
    blend(shadow, (40, 40, 30), 0.55)

    # Light highlight, shifted DOWN (light catches the lower lip).
    hi = Image.new("L", (side, side), 0)
    hi.paste(mask, (0, int(side * 0.006)))
    hi = hi.filter(ImageFilter.GaussianBlur(side * 0.004))
    blend(hi, (255, 253, 240), 0.75)

    # The ink itself, slightly softened so it follows the surface.
    ink = mask.filter(ImageFilter.GaussianBlur(side * 0.0015))
    blend(ink, INK, 0.96)

    return Image.fromarray(px.clip(0, 255).astype(np.uint8), "RGBA")


def compose_mark():
    mark = letterpress(vignette(extract_ball()))
    return mark.resize((512, 512), Image.LANCZOS)


def rounded_tile(size, radius_frac=0.22):
    tile = Image.new("RGBA", (size, size))
    grad = Image.new("RGBA", (size, size))
    gd = ImageDraw.Draw(grad)
    for y in range(size):
        t = y / size
        col = tuple(int(TILE_TOP[c] * (1 - t) + TILE_BOTTOM[c] * t)
                    for c in range(3)) + (255,)
        gd.line([(0, y), (size, y)], fill=col)
    mask = Image.new("L", (size, S4 := size * 4), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        [0, 0, S4 - 1, S4 - 1], radius=int(size * radius_frac * 4), fill=255)
    mask = mask.resize((size, size), Image.LANCZOS)
    tile.paste(grad, (0, 0), mask)
    return tile, mask


def launcher(mark, size):
    tile, tile_mask = rounded_tile(size)
    # Drop shadow under the ball.
    ball_r = size * 0.33
    cx = cy = size / 2
    shadow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).ellipse(
        [cx - ball_r * 0.95, cy - ball_r * 0.85 + size * 0.05,
         cx + ball_r * 0.95, cy + ball_r * 0.95 + size * 0.05],
        fill=(0, 0, 0, 110))
    shadow = shadow.filter(ImageFilter.GaussianBlur(size * 0.03))
    tile.alpha_composite(shadow)

    b = mark.resize((int(ball_r * 2), int(ball_r * 2)), Image.LANCZOS)
    tile.alpha_composite(b, (int(cx - ball_r), int(cy - ball_r)))

    # Clip everything to the rounded tile.
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out.paste(tile, (0, 0), tile_mask)
    return out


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
