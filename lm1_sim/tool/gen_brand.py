#!/usr/bin/env python3
"""JB Golf brand pipeline (single source of truth).

1. Extracts the ball from assets/golfball_user.png (circular mask from the
   ball's shaded rim: widest chord + bottom edge -> circle fit).
2. Composes the mark: ball + "JB" in Poppins ExtraBold (SIL OFL, free for
   commercial use).
3. Saves assets/jb_ball.png (in-app logo) and all launcher mipmaps.
"""
from PIL import Image, ImageDraw, ImageFont
import numpy as np
import os

INK = (35, 43, 26, 255)
BG = (14, 18, 13, 255)  # launcher field
FONT = "assets/fonts/Poppins-ExtraBold.ttf"  # SIL OFL
ASSETS = "assets"
RES = "android/app/src/main/res"


def extract_ball():
    im = Image.open(os.path.join(ASSETS, "golfball_user.png")).convert("RGB")
    w, h = im.size
    arr = np.array(im).astype(int)
    gray = arr.mean(axis=2)
    dark = gray < 215  # ball rim is shaded; checkerboard is 230/255

    # Widest horizontal chord = diameter; center column's bottom edge
    # fixes the vertical center (top rim is too bright to detect).
    best = (0, 0, 0)
    for y in range(h):
        xs = np.where(dark[y])[0]
        if len(xs) > 1 and xs[-1] - xs[0] > best[0]:
            best = (xs[-1] - xs[0], xs[0], y)
    chord, xl, y_chord = best
    cx = xl + chord / 2
    r = chord / 2
    ys = np.where(dark[:, int(cx)])[0]
    y_bottom = ys[ys > y_chord][-1]
    cy = y_bottom - r

    S = 4  # supersample for a smooth edge
    big = Image.new("L", (w * S, h * S), 0)
    ImageDraw.Draw(big).ellipse(
        [(cx - r) * S, (cy - r) * S, (cx + r) * S, (cy + r) * S], fill=255)
    mask = big.resize((w, h), Image.LANCZOS)

    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    out.paste(im, (0, 0), mask)

    margin = int(r * 0.04)
    out = out.crop((int(cx - r - margin), int(cy - r - margin),
                    int(cx + r + margin), int(cy + r + margin)))
    return out


def compose_mark():
    out = extract_ball()
    side = out.size[0]
    ink = INK
    font = ImageFont.truetype(FONT, int(side * 0.33))
    d = ImageDraw.Draw(out)
    tb = d.textbbox((0, 0), "JB", font=font)
    tw, th = tb[2] - tb[0], tb[3] - tb[1]
    tx = side / 2 - tw / 2 - tb[0]
    ty = side / 2 - th / 2 - tb[1]
    d.text((tx + side * 0.006, ty + side * 0.008), "JB", font=font,
           fill=ink[:3] + (60,))
    d.text((tx, ty), "JB", font=font, fill=ink)
    return out.resize((512, 512), Image.LANCZOS)


mark = compose_mark()
mark.save(os.path.join(ASSETS, "jb_ball.png"))
print("  asset: assets/jb_ball.png")

for density, size in {"mdpi": 48, "hdpi": 72, "xhdpi": 96,
                      "xxhdpi": 144, "xxxhdpi": 192}.items():
    icon = Image.new("RGBA", (size, size), BG)
    m = mark.resize((size, size), Image.LANCZOS)
    icon.alpha_composite(m)
    out = os.path.join(RES, f"mipmap-{density}")
    os.makedirs(out, exist_ok=True)
    icon.save(os.path.join(out, "ic_launcher.png"))
    print(f"  {density}: {size}x{size}")

print("Done.")
