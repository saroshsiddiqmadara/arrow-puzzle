from PIL import Image, ImageDraw
import os, shutil

SRC = "cut"
OUT = "../arrow_puzzle/assets/mascots"
os.makedirs(OUT, exist_ok=True)

# world index -> (source file stem, label)
assign = {
    0: ("a_coral", "First Steps"),
    1: ("a_sage", "Paper Garden"),
    2: ("gi_3f63", "Ink Wells"),
    3: ("gi_83c2", "Heart Chamber"),
    4: ("gi_7a67", "Bone Vault"),
    5: ("ji_4a92", "Crown Hall"),
    6: ("gi_9a9a", "Star Atlas"),
    7: ("images_1148", "Deep Fold"),
    8: ("ji_1b23", "Labyrinth"),
    9: ("ji_1248", "Grand Finale"),
}

def find(sources, stem):
    for s in sources:
        if os.path.basename(s).startswith(stem):
            return s
    return None

sources = [os.path.join(SRC, f) for f in os.listdir(SRC)]
extra = ["a_coral.png"]

def head_center_x(im, by0, bh):
    """x of the widest opaque run in the top band of the subject."""
    band = im.crop((0, by0, im.width, by0 + int(bh * 0.22)))
    a = band.split()[3]
    px = a.load()
    cols = [0] * band.width
    for yy in range(0, band.height, 2):
        for xx in range(band.width):
            if px[xx, yy] > 60:
                cols[xx] += 1
    best, best_run, run_start, cur = 0, (0, 0), None, 0
    for x, c in enumerate(cols):
        if c > 0:
            if run_start is None:
                run_start = x
            cur += c
        else:
            if run_start is not None and cur > best:
                best, best_run = cur, (run_start, x)
            run_start, cur = None, 0
    if run_start is not None and cur > best:
        best, best_run = cur, (run_start, len(cols))
    if best == 0:
        return im.width // 2, 0
    a0, a1 = best_run
    return (a0 + a1) // 2, (a1 - a0)

for idx, (stem, label) in assign.items():
    path = find(sources, stem)
    if stem in ("a_coral", "a_sage") and os.path.exists(stem + ".png"):
        path = stem + ".png"
    if not path:
        print("MISSING", idx, stem); continue
    im = Image.open(path).convert("RGBA")
    bx0, by0, bx1, by1 = im.split()[3].getbbox()
    bh = by1 - by0
    hx, hw = head_center_x(im, by0, bh)

    # portrait: square, head + shoulders, 512
    side = int(min(max(hw * 1.35, bh * 0.30), bh * 0.42))
    top = by0 - int(bh * 0.03)
    box = (hx - side // 2, top, hx - side // 2 + side, top + side)
    port = im.crop(box).resize((512, 512), Image.LANCZOS)
    port.save(os.path.join(OUT, f"w{idx}_portrait.png"))

    # body: fit into 900 tall, keep alpha
    scale = 900 / im.height
    body = im.resize((int(im.width * scale), 900), Image.LANCZOS)
    bb = body.split()[3].getbbox()
    body = body.crop(bb)
    body.save(os.path.join(OUT, f"w{idx}_body.png"))
    print(idx, label, os.path.basename(path), "portrait from", box, "->", port.size, "body", body.size)
