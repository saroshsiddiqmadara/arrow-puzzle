from PIL import Image, ImageDraw

names = ["a_coral.png", "a_sage.png", "a_slate.png", "a_violet.png"]
labels = ["First Steps", "Paper Garden", "Bone Vault", "Star Atlas"]
accents = [(224,102,63), (79,138,109), (91,107,124), (122,92,168)]
CARD = (28,31,40,255)

W, H = 200, 300
pad = 20
sheet = Image.new("RGBA", (len(names)*(W+pad)+pad, H+pad*2), (18,20,26,255))
d = ImageDraw.Draw(sheet)
R = 74

for i,(n,lab,acc) in enumerate(zip(names, labels, accents)):
    x = pad + i*(W+pad)
    d.rounded_rectangle([x, pad, x+W, pad+H], 24, fill=CARD, outline=(55,60,75,255), width=2)
    cx, cy = x+W//2, pad+96
    d.ellipse([cx-R, cy-R, cx+R, cy+R], fill=acc+(70,), outline=acc+(255,), width=3)

    im = Image.open(n).convert("RGBA")
    a = im.split()[3]
    bx0, by0, bx1, by1 = a.getbbox()
    bw, bh = bx1-bx0, by1-by0
    # head centre: mean x of opaque pixels in the top slice of the subject
    top = im.crop((0, by0, im.width, by0+int(bh*0.18)))
    px = top.split()[3].load()
    xs, wsum = 0, 0
    for yy in range(top.height):
        for xx in range(0, top.width, 3):
            v = px[xx, yy]
            if v > 40:
                xs += xx; wsum += 1
    hx = (int(xs/wsum) if wsum else (bx0+bx1)//2) + int(bh*0.05)
    side = int(bh*0.34)
    hy = by0 - int(bh*0.02)
    crop = im.crop((hx-side//2, hy, hx+side//2, hy+side)).resize((2*R, 2*R), Image.LANCZOS)

    bg = Image.new("RGBA", (2*R, 2*R), CARD)
    bg.alpha_composite(crop)

    mask = Image.new("L", (2*R, 2*R), 0)
    ImageDraw.Draw(mask).ellipse([0,0,2*R-1,2*R-1], fill=255)
    sheet.paste(bg, (cx-R, cy-R), mask)

    d.text((x+16, pad+H-34), lab, fill=(230,232,240,255))
    d.text((x+16, pad+H-16), "ready", fill=(120,200,150,255))

sheet.save("contact_sheet.png")
print("ok")
