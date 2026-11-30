"""Draw the store art for Arrow Puzzle from the game's own palette.

No external art: the icon is the game's motif — a tidy grid of ink arrows with
one coral arrow breaking out. Rendered at 4x and downsampled so the edges stay
clean at launcher sizes.
"""

from PIL import Image, ImageDraw, ImageFont
import math
import os

PAPER = (247, 243, 235)
PAPER_DEEP = (239, 232, 219)
INK = (31, 42, 68)
INK_SOFT = (72, 83, 107)
ACCENT = (224, 102, 63)
GOLD = (232, 178, 60)

SS = 4  # supersampling


def arrow_polygon(cx, cy, angle, length, thickness, head_len_ratio=0.42,
                  head_width_ratio=1.95):
    """An arrow pointing along +x, rotated by `angle` degrees (screen coords:
    positive = clockwise, so -45 points up-right)."""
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


def draw_arrow(draw, cx, cy, angle, length, thickness, color):
    draw.polygon(arrow_polygon(cx, cy, angle, length, thickness), fill=color)
    # rounded tail
    r = thickness / 2
    a = math.radians(angle)
    tx = cx - math.cos(a) * length / 2
    ty = cy - math.sin(a) * length / 2
    draw.ellipse([tx - r, ty - r, tx + r, ty + r], fill=color)


def draw_icon(size, art_scale=1.0, background=PAPER, transparent=False):
    w = size * SS
    img = Image.new("RGBA", (w, w), (0, 0, 0, 0) if transparent else background + (255,))
    d = ImageDraw.Draw(img)
    cx, cy = w / 2, w / 2
    pitch = 0.219 * w * art_scale
    length = 0.118 * w * art_scale
    thick = 0.0265 * w * art_scale

    grid = [
        (-1, -1, 90), (0, -1, 180), (1, -1, 0),
        (-1, 0, 90), (1, 0, 270),
        (-1, 1, 180), (0, 1, 90), (1, 1, 0),
    ]
    for gx, gy, ang in grid:
        draw_arrow(d, cx + gx * pitch, cy + gy * pitch, ang, length, thick, INK)

    # the coral escape, from the middle out through the top-right
    big_len = 0.30 * w * art_scale
    big_thick = 0.052 * w * art_scale
    draw_arrow(d, cx - 0.012 * w * art_scale, cy + 0.012 * w * art_scale,
               -45, big_len, big_thick, ACCENT)
    return img.resize((size, size), Image.LANCZOS)


def fit_font(d, text, path, size, max_width, floor=24):
    """Largest size at or below `size` whose rendering fits max_width."""
    while size > floor:
        font = ImageFont.truetype(path, size)
        if d.textlength(text, font=font) <= max_width:
            return font
        size -= 2
    return ImageFont.truetype(path, floor)


def feature_graphic():
    W, H = 1024, 500
    img = Image.new("RGB", (W * SS, H * SS), PAPER)
    d = ImageDraw.Draw(img)
    w, h = W * SS, H * SS
    font_path = "/System/Library/Fonts/Supplemental/Arial Rounded Bold.ttf"

    d.rounded_rectangle([int(0.045 * w), int(0.13 * h), int(0.44 * w), int(0.87 * h)],
                        radius=int(0.045 * w), fill=PAPER_DEEP)

    cx, cy = 0.243 * w, 0.5 * h
    pitch = 0.085 * w
    length = 0.049 * w
    thick = 0.0115 * w
    for gx, gy, ang in [(-1, -1, 90), (0, -1, 180), (-1, 0, 270), (1, 0, 90), (0, 1, 0)]:
        draw_arrow(d, cx + gx * pitch, cy + gy * pitch, ang, length, thick, INK)
    draw_arrow(d, cx + 0.004 * w, cy + 0.004 * w, -45, 0.125 * w, 0.023 * w, ACCENT)

    x = 0.49 * w
    right = 0.955 * w
    max_w = right - x

    title_a = fit_font(d, "ARROW GIRLS", font_path, int(0.140 * w), max_w)
    title_b = fit_font(d, "BEAUTY PUZZLE", font_path, int(0.140 * w), max_w)
    sub = fit_font(d, "Clear every arrow. One board, one winner.", font_path, int(0.043 * w), max_w)
    chip_font = ImageFont.truetype(font_path, int(0.034 * w))

    d.text((x, 0.33 * h), "ARROW GIRLS", font=title_a, fill=INK, anchor="ls")
    d.text((x, 0.51 * h), "BEAUTY PUZZLE", font=title_b, fill=ACCENT, anchor="ls")
    d.text((x, 0.63 * h), "Clear every arrow. One board, one winner.",
           font=sub, fill=INK_SOFT, anchor="ls")

    label = "1,000 levels  /  daily  /  1v1"
    bbox = d.textbbox((0, 0), label, font=chip_font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    pad_x, pad_y = 0.024 * w, 0.020 * h
    top = 0.70 * h
    d.rounded_rectangle([x, top, x + tw + 2 * pad_x, top + th + 2 * pad_y],
                        radius=int(0.018 * w), fill=(255, 253, 249),
                        outline=PAPER_DEEP, width=SS * 2)
    d.text((x + pad_x - bbox[0], top + pad_y - bbox[1]), label, font=chip_font, fill=INK_SOFT)

    return img.resize((W, H), Image.LANCZOS)


if __name__ == "__main__":
    os.makedirs("assets/icon", exist_ok=True)
    os.makedirs("store/assets", exist_ok=True)

    # The shipped icon is the character art (store/assets/icon-source.jpg, built
    # by tool/make_icon.py). The arrow mark stays available as an alternate but
    # must not overwrite assets/icon/ or store/assets/icon-512.png.
    icon = draw_icon(1024, art_scale=1.1)
    icon.convert("RGB").resize((512, 512), Image.LANCZOS).save("store/assets/icon-512-arrows.png")

    feature_graphic().save("store/assets/feature-graphic.png")
    print("wrote store/assets/feature-graphic.png and icon-512-arrows.png")
