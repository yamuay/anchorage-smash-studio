"""TOWN-LM100 west 組: 油山・背振山・能古島・玄界島の標高の格子を作る（AWS Terrain Tiles の terrarium・ズーム 14）。
python3 docs/proposals/town_lm100/west/dem_west.py → 同じフォルダの dem_west.json（lm100_west_kit.py が読む）。
標高 = (R*256 + G + B/256) - 32768 m。海は 0 以下。格子は北が上（行 0 = 北）・東が右。"""
import io, json, math, os, urllib.request
import numpy as np
from PIL import Image

Z = 14
AREAS = {  # 名前: (南, 北, 西, 東, 列, 行)
    "aburayama": (33.495, 33.545, 130.335, 130.395, 44, 40),
    "sefuri": (33.415, 33.460, 130.335, 130.400, 44, 36),
    "nokonoshima": (33.605, 33.650, 130.285, 130.320, 32, 40),
    "genkaijima": (33.680, 33.695, 130.224, 130.243, 32, 28),
}
cache = {}

def tile(x, y):
    if (x, y) not in cache:
        url = "https://s3.amazonaws.com/elevation-tiles-prod/terrarium/%d/%d/%d.png" % (Z, x, y)
        a = np.asarray(Image.open(io.BytesIO(urllib.request.urlopen(url, timeout=30).read())).convert("RGB")).astype(float)
        cache[(x, y)] = a[..., 0] * 256 + a[..., 1] + a[..., 2] / 256 - 32768
    return cache[(x, y)]

def elev(lat, lon):
    n = 2 ** Z
    fx = (lon + 180) / 360 * n
    fy = (1 - math.asinh(math.tan(math.radians(lat))) / math.pi) / 2 * n
    tx, ty = int(fx), int(fy)
    px, py = (fx - tx) * 256, (fy - ty) * 256
    i, j = min(int(py), 255), min(int(px), 255)
    return float(tile(tx, ty)[i, j])

out = {"_comment": "AWS Terrain Tiles（terrarium・z14）から dem_west.py が作った標高 m。行 0 = 北・列 0 = 西。", "areas": {}}
for name, (s, nn, w, e, nx, ny) in AREAS.items():
    g = [[round(elev(nn - (nn - s) * r / (ny - 1), w + (e - w) * c / (nx - 1)), 1) for c in range(nx)] for r in range(ny)]
    km_x = (e - w) * 111.32 * math.cos(math.radians((s + nn) / 2))
    km_y = (nn - s) * 110.57
    mx = max(max(r) for r in g)
    out["areas"][name] = {"bbox": [s, nn, w, e], "km": [round(km_x, 3), round(km_y, 3)], "max_m": mx, "grid": g}
    print(name, "max", mx, "km", round(km_x, 2), round(km_y, 2))
json.dump(out, open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "dem_west.json"), "w"), separators=(",", ":"))
