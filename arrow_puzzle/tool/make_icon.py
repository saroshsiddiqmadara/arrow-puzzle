"""Play Store icon for Arrow Girls: Beauty Puzzle.

Two variants, both built from the game's own palette:
  A  warm paper background, ink arrows, one coral arrow escaping (default)
  B  deep ink background, paper arrows, coral escape (bolder on white store pages)

Rendered at 4x and downsampled so edges stay clean at every launcher size.
Run: python3 tool/make_icon.py
"""

from PIL import Image, ImageDraw
import math
import os

PAPER = (247, 243, 235)
INK = (31, 42, 68)
ACCENT = (224, 102, 63)

SS = 4


def arrow_polygon(cx, cy, angle, length, thickness, head_len_ratio=0.40,
                  head_width_ratio=1.90):
    head = length * head_len_ratio
    half_t = thickness / 2
    half_h = thickness * head_width_ratio / 2
    local = [
        (-length / 2, -half_t),
        (length / 2 - head, -half_t),
        (length / 2 - head, -half_h),
        (length / 2, 0),
        (length / 2 - head, half_h),
        (length / 2 - head, half_t),
        (-length / 2, half_t),
    ]
    a = math.radians(angle)
    ca, sa = math.cos(a), math.sin(a)
    return [(cx + x * ca - y * sa, cy + x * sa + y * ca) for x, y in local]


def draw_arrow(d, cx, cy, angle, length, thickness, color):
    d.polygon(arrow_polygon(cx, cy, angle, length, thickness), fill=color)
    r = thickness / 2
    a = math.radians(angle)
    tx = cx - math.cos(a) * length / 2
    ty = cy - math.sin(a) * length / 2
    d.ellipse([tx - r, ty - r, tx + r, ty + r], fill=color)


def draw_icon(size, variant="paper"):
    w = size * SS
    if variant == "paper":
        bg, fg = PAPER, INK
    else:
        bg, fg = INK, PAPER
    img = Image.new("RGBA", (w, w), bg + (255,))
    d = ImageDraw.Draw(img)
    cx = cy = w / 2

    pitch = 0.255 * w
    length = 0.150 * w
    thick = 0.0345 * w

    grid = [
        (-1, -1, 90), (0, -1, 180), (1, -1, 0),
        (-1, 0, 90), (1, 0, 270),
        (-1, 1, 180), (0, 1, 90), (1, 1, 0),
    ]
    for gx, gy, ang in grid:
        draw_arrow(d, cx + gx * pitch, cy + gy * pitch, ang, length, thick, fg)

    # the coral arrow breaking out of the lock, up and to the right
    big_len = 0.360 * w
    big_thick = 0.0665 * w
    draw_arrow(d, cx - 0.010 * w, cy + 0.010 * w, -45, big_len, big_thick, ACCENT)

    return img.resize((size, size), Image.LANCZOS)


def main():
    out_dir = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "store", "assets")
    os.makedirs(out_dir, exist_ok=True)

    a = draw_icon(512, "paper")
    a.convert("RGB").save(os.path.join(out_dir, "icon-512.png"), optimize=True)
    b = draw_icon(512, "ink")
    b.convert("RGB").save(os.path.join(out_dir, "icon-512-ink.png"), optimize=True)

    # 1024 masters for future crops and for the web favicon pipeline
    draw_icon(1024, "paper").convert("RGB").save(os.path.join(out_dir, "icon-1024.png"), optimize=True)
    draw_icon(1024, "ink").convert("RGB").save(os.path.join(out_dir, "icon-1024-ink.png"), optimize=True)

    # legibility sheet: how each variant looks at real launcher sizes
    sizes = [48, 72, 96, 144]
    pad = 16
    sheet_w = pad + sum(s + pad for s in sizes)
    sheet = Image.new("RGB", (sheet_w, 144 + 2 * pad), "white")
    x = pad
    for s in sizes:
        prev = draw_icon(s, "paper").convert("RGB")
        sheet.paste(prev, (x, pad))
        x += s + pad
    print("wrote store/assets/icon-512{,-ink}.png, icon-1024{,-ink}.png")


if __name__ == "__main__":
    main()
