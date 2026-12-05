from PIL import Image, ImageDraw
import glob, os

files = sorted(glob.glob("cut/*.png"))
CARD = (28,31,40,255)
R = 52
COLS = 7
W = 132; H = 190
pad = 14
rows = (len(files)+COLS-1)//COLS
sheet = Image.new("RGBA", (COLS*(W+pad)+pad, rows*(H+pad)+pad), (16,18,24,255))
d = ImageDraw.Draw(sheet)

for idx, f in enumerate(files):
    c, r = idx % COLS, idx // COLS
    x = pad + c*(W+pad); y = pad + r*(H+pad)
    d.rounded_rectangle([x, y, x+W, y+H], 20, fill=CARD, outline=(52,57,70,255), width=2)
    cx, cy = x+W//2, y+70
    im = Image.open(f).convert("RGBA")
    a = im.split()[3]
    bx0, by0, bx1, by1 = a.getbbox()
    bw, bh = bx1-bx0, by1-by0
    top = im.crop((0, by0, im.width, by0+int(bh*0.18)))
    px = top.split()[3].load()
    xs = ws = 0
    for yy in range(0, top.height, 2):
        for xx in range(0, top.width, 4):
            if px[xx, yy] > 40:
                xs += xx; ws += 1
    hx = (int(xs/ws) if ws else (bx0+bx1)//2) + int(bh*0.05)
    side = int(bh*0.34)
    crop = im.crop((hx-side//2, by0-int(bh*0.02), hx+side//2, by0-int(bh*0.02)+side)).resize((2*R,2*R), Image.LANCZOS)
    bg = Image.new("RGBA", (2*R,2*R), CARD); bg.alpha_composite(crop)
    mask = Image.new("L", (2*R,2*R), 0); ImageDraw.Draw(mask).ellipse([0,0,2*R-1,2*R-1], fill=255)
    sheet.paste(bg, (cx-R, cy-R), mask)
    d.text((x+12, y+H-30), os.path.basename(f)[:6], fill=(200,205,215,255))
    d.text((x+12, y+H-14), f"{idx+1:02d}", fill=(120,200,150,255))

sheet.save("all20.png")
print("ok", len(files), sheet.size)
