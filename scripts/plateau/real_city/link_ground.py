"""EXPAND-AREAS-003: 国土地理院 DEM5A・DEM10B → 各地区 500 m 四方の地面の試作（OBJ、Git 対象外）。

python scripts/plateau/real_city/link_ground.py build/centres.json build/tiles build/ground
未取得のタイルは URL を表示して止める。原点は各地区の中心の標高、X 東・Y 上・Z 南、単位 m。
"""
import argparse
from functools import lru_cache
import json
import math
from pathlib import Path

import numpy as np
from PIL import Image

from parse import KX, KY

TILE_SIZE = 256
HALF = 250
STEP = 10


@lru_cache(maxsize=4)
def read_tile(folder, zoom, x, y):
    path = folder / f"{x}_{y}.png"
    if not path.is_file():
        kind = "dem5a_png" if zoom == 15 else "dem_png"
        raise FileNotFoundError(
            f"{path} ← https://cyberjapandata.gsi.go.jp/xyz/{kind}/{zoom}/{x}/{y}.png"
        )
    with Image.open(path) as image:
        if image.size != (TILE_SIZE, TILE_SIZE):
            raise ValueError(f"{path}: 標高タイルの寸法がちがう")
        rgb = np.asarray(image.convert("RGB"), dtype=np.int32)
    # dem.py と同じ、符号あり 24 bit の cm。欠測は海抜 0 m と区別する。
    packed = rgb @ np.array([65536, 256, 1], dtype=np.int32)
    height = np.where(packed < 2**23, packed, packed - 2**24) * 0.01
    height[packed == 2**23] = np.nan
    return height


def elevation(folder, lat, lon, zoom):
    # 画素の中心に合わせる。タイル境界でも隣のタイルから補間する。
    pixels = TILE_SIZE * 2**zoom
    u = (lon + 180) / 360 * pixels - 0.5
    v = (1 - math.asinh(math.tan(math.radians(lat))) / math.pi) / 2 * pixels - 0.5
    x, y = math.floor(u), math.floor(v)
    total = weight = 0
    for i in (x, x + 1):
        for j in (y, y + 1):
            tile = read_tile(folder, zoom, i // TILE_SIZE, j // TILE_SIZE)
            h = tile[j % TILE_SIZE, i % TILE_SIZE]
            if math.isfinite(h):
                w = (1 - abs(u - i)) * (1 - abs(v - j))
                total += w * h
                weight += w
    return total / weight if weight else None


def mesh(point, folder):
    lines = ["# 国土地理院 標高タイル DEM5A・DEM10B を加工して作成"]
    indices = {}
    heights = []
    axis = range(-HALF, HALF + 1, STEP)
    for z in axis:
        for x in axis:
            lat, lon = point["lat"] - z / KY, point["lon"] + x / KX
            h = elevation(folder, lat, lon, 15)
            if h is None:
                h = elevation(folder, lat, lon, 14)
            if h is None:
                continue
            heights.append(h)
            indices[x, z] = len(heights)
            lines.append(f'v {x} {h - point["elevation"]:.3f} {z}')
    triangles = 0
    for z in axis[:-1]:
        for x in axis[:-1]:
            corners = [(x, z), (x, z + STEP), (x + STEP, z + STEP), (x + STEP, z)]
            face = [indices[p] for p in corners if p in indices]
            # 右手系で上向き。欠測をまたいで川や海をふさがない。
            for i in range(2, len(face)):
                lines.append(f"f {face[0]} {face[i-1]} {face[i]}")
                triangles += 1
    if not triangles or (0, 0) not in indices:
        raise ValueError("中心の標高か面が無い")
    print(f"{triangles} triangles, {len(axis)**2-len(heights)} missing, {min(heights):.1f}..{max(heights):.1f} m")
    return "\n".join(lines) + "\n"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("centres", type=Path)
    parser.add_argument("tiles", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    points = json.loads(args.centres.read_text(encoding="utf-8"))
    args.output.mkdir(parents=True, exist_ok=True)
    for name, point in points.items():
        if not name.isascii() or not name.isalnum():
            raise ValueError(name)
        print(name, end=" ")
        data = mesh(point, args.tiles)
        (args.output / f"{name}.obj").write_text(data, encoding="utf-8")


if __name__ == "__main__":
    main()
