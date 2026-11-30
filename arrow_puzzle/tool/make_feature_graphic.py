"""Play Store feature graphic (1024x500) built from the character icon art.

Character on the right, blurred-and-darkened crop of the same art behind it,
title on the left in cream + pink. Kept clear of the outer ~56px because Play
crops this asset in some placements.

Run: python3 tool/make_feature_graphic.py
"""

from PIL import Image, ImageDraw, ImageFilter, ImageFont
import os

W, H = 1024, 500
CREAM = (250, 246, 238)
PINK = (255, 79, 163)
PURPLE_DEEP = (42, 0, 84)
PURPLE = (75, 0, 145)

FONT = "/System/Library/Fonts/Supplemental/Arial Rounded Bold.ttf"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def fit_font(d, text, size, max_width, floor=14):
    while size > floor:
        f = ImageFont.truetype(FONT, size)
        if d.textlength(text, font=f) <= max_width:
            return f
        size -= 1
    return ImageFont.truetype(FONT, floor)


def vertical_gradient(size, top, bottom):
    w, h = size
    img = Image.new("RGB", (1, h))
    px = img.load()
    for y in range(h):
        t = y / max(1, h - 1)
        px[0, y] = tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3))
    return img.resize((w, h), Image.BILINEAR)


def main():
    art = Image.open(os.path.join(ROOT, "store/assets/icon-source.jpg")).convert("RGB")
    art = art.resize((1024, 1024), Image.LANCZOS)

    # backdrop: the art itself, blown up, blurred and pushed dark
    bg = art.resize((int(1024 * 500 / 500), 500), Image.LANCZOS)
    bw, bh = bg.size
    bg = bg.crop(((bw - W) // 2, 0, (bw - W) // 2 + W, H)).filter(ImageFilter.GaussianBlur(34))
    shade = Image.new("RGB", (W, H), PURPLE_DEEP)
    bg = Image.blend(bg, shade, 0.55)
    bg = Image.blend(bg, vertical_gradient((W, H), PURPLE, PURPLE_DEEP), 0.35)
    canvas = bg.convert("RGBA")

    # character plate on the right, full height
    plate_w = H
    plate = art.resize((plate_w, H), Image.LANCZOS).convert("RGBA")

    # soft edge so the plate melts into the backdrop instead of a hard seam
    mask = Image.new("L", (plate_w, H), 255)
    md = ImageDraw.Draw(mask)
    fade = 90
    for i in range(fade):
        md.line([(i, 0), (i, H)], fill=int(255 * (i / fade) ** 1.4))
    plate.putalpha(mask)
    canvas.alpha_composite(plate, (W - plate_w, 0))

    d = ImageDraw.Draw(canvas)
    left = 58
    max_w = W - plate_w - left + 10

    f1 = fit_font(d, "ARROW GIRLS", 78, max_w - 24)
    f2 = fit_font(d, "BEAUTY PUZZLE", 52, max_w - 24)
    f3 = fit_font(d, "A calm arrow puzzle", 26, max_w)

    y = 132
    d.text((left, y), "ARROW GIRLS", font=f1, fill=CREAM, anchor="ls")
    d.text((left, y + 62), "BEAUTY PUZZLE", font=f2, fill=PINK, anchor="ls")
    d.text((left, y + 108), "A calm arrow puzzle", font=f3, fill=(238, 226, 247), anchor="ls")

    # chip: the selling points
    chip_font = ImageFont.truetype(FONT, 22)
    label = "1,000 LEVELS   |   DAILY   |   1v1"
    tw = d.textlength(label, font=chip_font)
    pad_x, pad_y = 18, 11
    bx, by = left, y + 140
    d.rounded_rectangle([bx, by, bx + tw + pad_x * 2, by + 22 + pad_y * 2],
                        radius=17, outline=(255, 190, 220, 200), width=2)
    d.text((bx + pad_x, by + pad_y - 2), label, font=chip_font, fill=(255, 226, 240))

    out = canvas.convert("RGB")
    out.save(os.path.join(ROOT, "store/assets/feature-graphic.png"), optimize=True)
    print("wrote store/assets/feature-graphic.png", out.size)


if __name__ == "__main__":
    main()
