import urllib.request, os
from PIL import Image

BASE = "https://images-ng.pixai.art/{p}/orig/{id}"
items = [
 ("gi","83c293fe-a0b7-4fef-a85e-33ca6be3c5eb"),
 ("gi","3f63f230-b707-4286-baf5-9d182707b244"),
 ("gi","9a9a871e-ed67-4593-8f51-563eddc2242c"),
 ("gi","f07beaba-f818-46c9-b97f-da841ceab936"),
 ("gi","4c192725-c5a4-46f0-b228-3551d933aec7"),
 ("gi","13de26bc-2600-4828-bed3-488f560ff9ee"),
 ("gi","7a676877-9db4-4e66-aed9-4cc1d5b571bd"),
 ("ji","12488683-d2ca-4adc-bfef-f4cc633f0c48"),
 ("ji","1b238d36-d91a-47b9-a4b8-8768438d1f8f"),
 ("ji","f528e514-4d97-4c05-892b-ddaa550c8e95"),
 ("ji","4a92a0e8-084b-4a5a-944e-c05346028ac1"),
 ("ji","b7497f5f-477c-4e36-93b9-b2d32796e0d1"),
 ("ji","3578492b-4d2b-4924-8c37-ba754be1e581"),
 ("images","1148507a-d42b-4c2a-a67b-f857e2db9c18"),
 ("images","cae61b41-fea9-4c65-aa39-c13d11e60e9f"),
 ("images","13686207-f2a2-4092-b6a4-323bd66d440b"),
 ("images","e8dc80b5-37c9-4bea-9edb-b1bb9b9bad85"),
 ("images","b8c68da8-6f6d-4473-808e-933bee5152d3"),
 ("images","b536dff0-e016-46ab-8623-64454b59c1e2"),
 ("images","35318931-a389-41e1-815f-3d8b547f07e7"),
]

os.makedirs("raw", exist_ok=True)
ok = 0
for p, i in items:
    url = BASE.format(p=p, id=i)
    dst = f"raw/{p}_{i}.webp"
    try:
        req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
        with urllib.request.urlopen(req, timeout=30) as r, open(dst, "wb") as f:
            f.write(r.read())
        im = Image.open(dst); im.load()
        im.convert("RGBA").save(dst.replace(".webp", ".png"))
        ok += 1
        print("ok", p, i, im.size)
    except Exception as e:
        print("fail", p, i, e)
print("downloaded", ok)
