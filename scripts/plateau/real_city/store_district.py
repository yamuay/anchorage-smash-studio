"""PLATEAU 福岡市 2024 の建築物・交通モデルをジム中心の半径1kmで切り出す。
python store_district.py build/centres.json build/buildings.parquet build build/ground
(c) Project PLATEAU / MLIT, CC BY 4.0. 生成データは検証用の写しだけに入れる。
"""
import argparse
from collections import defaultdict
import json
import math
from pathlib import Path
import subprocess

import duckdb
import numpy as np
from shapely import from_wkb, union_all
from shapely.geometry import Polygon, Point, box
from shapely.ops import transform

from link_town import layers

N = 2**16
RADIUS = 1000
TILE_URL = ("https://assets.cms.plateau.reearth.io/assets/91/5013bc-268b-4415-b4e9-10565975ae49/"
            "40130_fukuoka-shi_city_2024_citygml_2_op_tran_mvt_lod1/16/{x}/{y}.mvt")


def projection(point):
    lat, lon = point["lat"], point["lon"]
    sine = math.sin(math.radians(lat))
    k = 1 - 0.00669438 * sine**2
    east = math.pi / 180 * 6378137 * math.cos(math.radians(lat)) / math.sqrt(k)
    south = math.pi / 180 * 6378137 * (1 - 0.00669438) / k**1.5

    def project(x, y, *_):
        return (np.asarray(x) - lon) * east, (lat - np.asarray(y)) * south

    def tile(x, z):
        angle = math.radians(lat - z / south)
        return (int((lon + x / east + 180) * N / 360),
                int((1 - math.asinh(math.tan(angle)) / math.pi) * N / 2))

    return project, tile


def streets(folder, project, tile, download):
    west, north = tile(-RADIUS, -RADIUS)
    east, south = tile(RADIUS, RADIUS)
    fragments = defaultdict(list)
    for i in range(west, east + 1):
        for j in range(north, south + 1):
            path = folder / f"{i}_{j}.mvt"
            if not path.is_file():
                url = TILE_URL.format(x=i, y=j)
                if not download:
                    raise FileNotFoundError(url)
                tmp = path.with_suffix(".tmp")
                subprocess.run(["curl", "-fsSL", "--retry", "2", url, "-o", str(tmp)], check=True)
                if not layers(tmp, ["Road"])["Road"]:
                    raise ValueError(url)
                tmp.replace(path)
            for props, rings in layers(path, ["Road"])["Road"]:
                surface = Polygon()
                for ring in rings:
                    if len(ring) < 3:
                        continue
                    lon = (i + ring[:, 0]) * 360 / N - 180
                    lat = np.degrees(np.arctan(np.sinh(np.pi * (1 - 2 * (j + ring[:, 1]) / N))))
                    shape = Polygon(np.column_stack(project(lon, lat))).buffer(0)
                    surface = surface.symmetric_difference(shape)
                fragments[props["gml_id"]].append(surface)
    for parts in fragments.values():
        yield union_all(parts)


def rectangles(shape, depth=0):
    """長い曲がり道やL字の建物を短い外接矩形に分ける。"""
    if shape.is_empty or shape.area < 2:
        return
    if shape.geom_type != "Polygon":
        for piece in getattr(shape, "geoms", []):
            yield from rectangles(piece, depth)
        return
    rect = shape.minimum_rotated_rectangle
    corners = np.array(rect.exterior.coords[:3])
    dx, dz = corners[1] - corners[0]
    width, length = math.hypot(dx, dz), math.hypot(*(corners[2] - corners[1]))
    if min(width, length) < 0.45:
        return
    if depth < 5 and max(width, length) > 10 and shape.area < 0.76 * rect.area:
        x0, z0, x1, z1 = shape.bounds
        if x1 - x0 > z1 - z0:
            first = box(x0, z0, (x0 + x1) / 2, z1)
        else:
            first = box(x0, z0, x1, (z0 + z1) / 2)
        yield from rectangles(shape.intersection(first), depth + 1)
        yield from rectangles(shape.difference(first), depth + 1)
        return
    x, z = rect.centroid.coords[0]
    yield x, z, width, length, math.degrees(math.atan2(-dz, dx))


def generate(point, buildings, folder, download=False):
    project, tile = projection(point)
    disk = Point(0, 0).buffer(RADIUS, quad_segs=128)
    cells = defaultdict(list)

    def add(shape, height):
        for x, z, w, d, angle in rectangles(shape):
            # 既存の店舗パックと、外周の接続口の歩行帯を保護する。
            if height and max(abs(x), abs(z)) + math.hypot(w, d) / 2 > 993:
                continue
            cells[math.floor(x / 90), math.floor(z / 90)].append(
                [round(v, 2) for v in (x, z, w, d, height, angle)])

    query = """select geometry, coalesce(measuredHeight, height) from read_parquet(?)
               where abs(centroid_lat-?) < 0.011 and abs(centroid_lon-?) < 0.013"""
    for raw, height in duckdb.execute(query, [str(buildings), point["lat"], point["lon"]]).fetchall():
        if raw and height and 0.5 <= height <= 500:
            footprint = transform(project, from_wkb(raw)).buffer(0)
            if disk.covers(footprint.centroid):
                add(footprint.intersection(disk), height)
    for road in streets(folder, project, tile, download):
        if disk.intersects(road):
            add(road.intersection(disk), 0)
    return list(cells.values())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for key in ("centres", "buildings", "tiles", "output"):
        parser.add_argument(key, type=Path)
    parser.add_argument("--download", action="store_true", help="Fetch missing PLATEAU road tiles")
    args = parser.parse_args()
    args.tiles.mkdir(parents=True, exist_ok=True)
    args.output.mkdir(parents=True, exist_ok=True)
    points = json.loads(args.centres.read_bytes())
    results = {}
    for name in ("ohashi", "arae"):
        cells = generate(points[name], args.buildings, args.tiles, args.download)
        count = sum(row[4] > 0 for cell in cells for row in cell)
        total = sum(map(len, cells))
        assert 0 < count < total
        print(name, len(cells), count, total - count, flush=True)
        results[name] = cells
    for name, cells in results.items():
        path = args.output / f"{name}_district.json"
        temporary = path.with_suffix(".tmp")
        temporary.write_text(json.dumps(cells, separators=(",", ":")), encoding="utf8")
        temporary.replace(path)


if __name__ == "__main__":
    main()
