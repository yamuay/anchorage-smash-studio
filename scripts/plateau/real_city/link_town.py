"""EXPAND-AREAS-003: 国土地理院最適化ベクトルタイル → 4 地区 500 m 四方の道と建物の表（JSON、Git 対象外）。

python scripts/plateau/real_city/link_town.py build/centres.json build/vector build/ground [--limit 700]
未取得のタイルは URL をまとめて表示して止める。原点は各地区の中心、X 東・Z 南。link_ground.py の OBJ と同じ向き。
表の数は 0.1 m・0.1 度の整数。建物の高さは元のデータに無いので、種別と広さからの目安。
"""
import argparse
import gzip
import json
import math
from pathlib import Path
import struct

import numpy as np

from parse import KX, KY

AREAS = ("kasugaCity", "nakagawaCity", "itoshimaCity", "kasuyaDistrict")
ZOOM = 16
HALF = 250
URL = "https://cyberjapandata.gsi.go.jp/xyz/optimal_bvmap-v1"
# 幅員の区分 → 車道の幅 m（区分のまん中あたり）
WIDTHS = {"3m未満": 2.5, "3m-5.5m未満": 4.5, "5.5m-13m未満": 8, "13m-19.5m未満": 15, "19.5m以上": 20}
TUNNELS = (2704, 2714, 2724)
PATHS = (2731, 2732)


def varint(data, at):
    value = shift = 0
    while True:
        byte = data[at]
        at += 1
        value |= (byte & 127) << shift
        if byte < 128:
            return value, at
        shift += 7


def fields(data):
    at = 0
    while at < len(data):
        key, at = varint(data, at)
        kind = key & 7
        if kind == 0:
            value, at = varint(data, at)
        elif kind in (1, 5):
            size = 8 if kind == 1 else 4
            value, at = data[at:at + size], at + size
        elif kind == 2:
            size, at = varint(data, at)
            value, at = data[at:at + size], at + size
            if len(value) != size:
                raise ValueError("タイルが途中で切れている")
        else:
            raise ValueError("ベクトルタイルの形がちがう")
        yield key >> 3, value


def packed(data):
    at, out = 0, []
    while at < len(data):
        value, at = varint(data, at)
        out.append(value)
    return out


def zigzag(value):
    return (value >> 1) ^ -(value & 1)


def scalar(data):
    for number, value in fields(data):
        if number == 1:
            return value.decode("utf-8")
        if number in (2, 3):
            return struct.unpack("<f" if number == 2 else "<d", value)[0]
        if number == 6:
            return zigzag(value)
        return value - 2**64 if number == 4 and value >= 2**63 else value
    return None


def geometry(data):
    commands, lines, x, y, at = packed(data), [], 0, 0, 0
    while at < len(commands):
        command, count = commands[at] & 7, commands[at] >> 3
        at += 1
        if command == 7:
            continue
        for _ in range(count):
            x, y = x + zigzag(commands[at]), y + zigzag(commands[at + 1])
            at += 2
            if command == 1:
                lines.append([])
            lines[-1].append((x, y))
    return lines


def layers(path, wanted):
    """名前 → [(属性, 線の列)]。座標はタイルの左上が 0、右下が 1。"""
    data = path.read_bytes()
    if data[:2] == b"\x1f\x8b":
        data = gzip.decompress(data)
    out = {name: [] for name in wanted}
    for number, layer in fields(data):
        if number != 3:
            continue
        name, keys, values, features, extent = None, [], [], [], 4096
        for part, value in fields(layer):
            if part == 1:
                name = value.decode("utf-8")
            elif part == 2:
                features.append(value)
            elif part == 3:
                keys.append(value.decode("utf-8"))
            elif part == 4:
                values.append(scalar(value))
            elif part == 5:
                extent = value
        if name not in wanted:
            continue
        for feature in features:
            row = dict(fields(feature))
            tags = packed(row.get(2, b""))
            props = {keys[k]: values[v] for k, v in zip(tags[::2], tags[1::2])}
            lines = [np.array(line, dtype=float) / extent for line in geometry(row.get(4, b""))]
            out[name].append((props, lines))
    return out


def clip(a, b, x0, x1, z0, z1):
    """四角の中に残る区間（Liang–Barsky）。"""
    lo, hi = 0.0, 1.0
    for p, d, low, high in ((a[0], b[0] - a[0], x0, x1), (a[1], b[1] - a[1], z0, z1)):
        if abs(d) < 1e-12:
            if p < low or p > high:
                return None
            continue
        s, t = (low - p) / d, (high - p) / d
        lo, hi = max(lo, min(s, t)), min(hi, max(s, t))
    if lo >= hi:
        return None
    a, b = np.asarray(a), np.asarray(b)
    return a + (b - a) * lo, a + (b - a) * hi


def clipped(line, x0, x1, z0, z1):
    """折れ線を四角で切る。外へ出た所で分ける。"""
    out = []
    for a, b in zip(line[:-1], line[1:]):
        part = clip(a, b, x0, x1, z0, z1)
        if part is None:
            continue
        if out and np.hypot(*(out[-1][-1] - part[0])) < 1e-9:
            out[-1].append(part[1])
        else:
            out.append(list(part))
    return [np.array(points) for points in out]


def simplify(line, tolerance):
    if len(line) < 3:
        return line
    a, b = line[0], line[-1]
    along = b - a
    length = np.hypot(*along)
    offset = line - a
    if length < 1e-9:
        away = np.hypot(offset[:, 0], offset[:, 1])
    else:
        away = np.abs(offset[:, 0] * along[1] - offset[:, 1] * along[0]) / length
    i = int(np.argmax(away))
    if away[i] <= tolerance or i in (0, len(line) - 1):
        return np.array([a, b]) if away[i] <= tolerance else line
    return np.vstack((simplify(line[:i + 1], tolerance)[:-1], simplify(line[i:], tolerance)))


def shoelace(points):
    nxt = np.roll(points, -1, axis=0)
    return np.sum(points[:, 0] * nxt[:, 1] - nxt[:, 0] * points[:, 1]) / 2


def in_tile(ring):
    """多角形をタイル (0..1) で切る（Sutherland–Hodgman）。タイルの余白の分は、となりのタイルが持つ。"""
    for axis, edge, keep in ((0, 0, 1), (0, 1, -1), (1, 0, 1), (1, 1, -1)):
        out = []
        for a, b in zip(ring, np.roll(ring, -1, axis=0)):
            da, db = (a[axis] - edge) * keep, (b[axis] - edge) * keep
            if da >= 0:
                out.append(a)
            if (da > 0 and db < 0) or (da < 0 and db > 0):
                cut = a + (b - a) * da / (da - db)
                cut[axis] = edge
                out.append(cut)
        if len(out) < 3:
            return None
        ring = np.array(out)
    return ring


def joined(pieces):
    """タイルの境目で切れた同じ種別の建物を、1 つにもどす。"""
    parent = list(range(len(pieces)))

    def root(i):
        while parent[i] != i:
            i = parent[i]
        return i

    borders = {}
    for i, piece in enumerate(pieces):
        for key, side, lo, hi in piece["borders"]:
            for j, other, lo2, hi2 in borders.setdefault((piece["code"], key), []):
                if side != other and min(hi, hi2) - max(lo, lo2) > 0.3:
                    parent[root(i)] = root(j)
            borders[piece["code"], key].append((i, side, lo, hi))
    groups = {}
    for i, piece in enumerate(pieces):
        groups.setdefault(root(i), []).append(piece)
    return [(group[0]["code"], np.vstack([p["points"] for p in group]), np.vstack([p["edges"] for p in group]),
             sum(p["area"] for p in group)) for group in groups.values()]


def rectangle(points, edges, area):
    """いちばん小さい外接の箱 (x, z, 幅, 奥行き, 角度) と、箱のうち建物がうめる割合。"""
    edges = edges[np.hypot(edges[:, 0], edges[:, 1]) > 0.05]
    if len(edges) < 2 or area < 1:
        return None
    # Roblox の yaw: 箱の X 軸は (cos, -sin)、Z 軸は (sin, cos)
    yaw = np.arctan2(-edges[:, 1], edges[:, 0])
    c, s = np.cos(yaw), np.sin(yaw)
    along = np.outer(points[:, 0], c) - np.outer(points[:, 1], s)
    across = np.outer(points[:, 0], s) + np.outer(points[:, 1], c)
    w, d = np.ptp(along, axis=0), np.ptp(across, axis=0)
    i = int(np.argmin(w * d))
    u = (along[:, i].min() + along[:, i].max()) / 2
    v = (across[:, i].min() + across[:, i].max()) / 2
    x, z = u * c[i] + v * s[i], -u * s[i] + v * c[i]
    return [x, z, w[i], d[i], yaw[i]], area / (w[i] * d[i]), area


def local(box, p):
    c, s = math.cos(box[4]), math.sin(box[4])
    dx, dz = p[0] - box[0], p[1] - box[1]
    return dx * c - dz * s, dx * s + dz * c


def reach(box, road):
    """箱と道のまん中の線の近さ。重なれば 0。"""
    a, b = local(box, road[:2]), local(box, road[2:4])
    hw, hd = box[2] / 2, box[3] / 2
    if clip(a, b, -hw, hw, -hd, hd) is not None:
        return 0.0
    best = min(math.hypot(max(abs(p[0]) - hw, 0), max(abs(p[1]) - hd, 0)) for p in (a, b))
    dx, dz = b[0] - a[0], b[1] - a[1]
    for cx in (-hw, hw):
        for cz in (-hd, hd):
            t = ((cx - a[0]) * dx + (cz - a[1]) * dz) / max(dx * dx + dz * dz, 1e-12)
            t = min(max(t, 0), 1)
            best = min(best, math.hypot(a[0] + dx * t - cx, a[1] + dz * t - cz))
    return best


def centre_distance(roads, box):
    a, d = roads[:, :2], roads[:, 2:4] - roads[:, :2]
    offset = np.array(box[:2]) - a
    t = np.clip((offset * d).sum(axis=1) / np.maximum((d * d).sum(axis=1), 1e-12), 0, 1)
    return np.hypot(*(offset - d * t[:, None]).T)


def margin(width):
    # 広い道は歩道の分、せまい道は路側線の外まで
    return width / 2 + (2.2 if width >= 8 else 0.5)


def corner_gaps(roads):
    """道の両はしで、歩道と路側線を止める長さ。向きのちがう道と出会う所だけ、その道の幅の半分＋1 m。"""
    ends = {}
    for i, road in enumerate(roads):
        for k in (0, 1):
            out = np.array(road[2:4]) - road[:2]
            out = (out if k == 0 else -out) / np.hypot(*out)
            ends.setdefault((round(road[2 * k], 1), round(road[2 * k + 1], 1)), []).append((i, out, road[4]))
    gaps = [[0.0, 0.0] for _ in roads]
    for i, road in enumerate(roads):
        for k in (0, 1):
            here = ends[round(road[2 * k], 1), round(road[2 * k + 1], 1)]
            mine = next(out for j, out, _ in here if j == i)
            others = [width for j, out, width in here if j != i and abs(mine @ out) < 0.94]
            gaps[i][k] = max(others, default=-2) / 2 + 1
    return gaps


def height_of(code, area, x, z):
    vary = (int(abs(x) * 10) * 31 + int(abs(z) * 10) * 17) % 7 / 6
    if code == 3103:
        return 36 + 9 * vary, 2
    if code == 3102:
        return 3.2 * (3 + round(min(area / 400, 3) + vary)), 2
    if area < 25:
        return 2.8, 1
    return 6 + 1.4 * vary, 2 if area >= 300 else 1


def water_strips(rings):
    """Use even-odd crossings to retain islands in 8 m strips."""
    for z in range(-246, 250, 8):
        crossings = []
        for ring in rings:
            for (x0, z0), (x1, z1) in zip(ring, np.roll(ring, -1, axis=0)):
                if (z0 <= z < z1) or (z1 <= z < z0):
                    crossings.append(x0 + (x1 - x0) * (z - z0) / (z1 - z0))
        crossings.sort()
        for left, right in zip(crossings[::2], crossings[1::2]):
            yield np.array([left, z]), np.array([right, z])


def town(point, folder, limit):
    n = 2**ZOOM

    def tile_of(lat, lon):
        u = (lon + 180) / 360 * n
        v = (1 - math.asinh(math.tan(math.radians(lat))) / math.pi) / 2 * n
        return math.floor(u), math.floor(v)

    west, north = tile_of(point["lat"] + HALF / KY, point["lon"] - HALF / KX)
    east, south = tile_of(point["lat"] - HALF / KY, point["lon"] + HALF / KX)
    tiles = [(x, y) for x in range(west, east + 1) for y in range(north, south + 1)]
    missing = [f"{URL}/{ZOOM}/{x}/{y}.pbf → {folder / f'{x}_{y}.pbf'}" for x, y in tiles if not (folder / f"{x}_{y}.pbf").is_file()]
    if missing:
        return missing, None

    features = []
    roads, pieces, skipped = [], [], 0
    for x, y in tiles:
        def metres(line):
            lon = (x + line[:, 0]) / n * 360 - 180
            lat = np.degrees(np.arctan(np.sinh(math.pi * (1 - 2 * (y + line[:, 1]) / n))))
            return np.column_stack(((lon - point["lon"]) * KX, -(lat - point["lat"]) * KY))

        data = layers(folder / f"{x}_{y}.pbf", ("RdCL", "BldA", "WA", "RvrCL", "RailCL"))
        bounds = metres(np.array([[0, 0], [1, 1]]))
        for layer, width, kind in (("WA", 8, 1), ("RvrCL", 2, 2), ("RailCL", 3, 3)):
            for props, lines in data[layer]:
                if layer == "RvrCL" and int(props.get("vt_code") or 0) == 5322:
                    continue
                if layer == "RailCL" and props.get("vt_railstate") != "通常部":
                    continue
                paths = water_strips([metres(ring) for ring in lines]) if layer == "WA" else lines
                for line in paths:
                    projected = line if layer == "WA" else metres(line)
                    for inside in clipped(projected, bounds[0, 0], bounds[1, 0], bounds[0, 1], bounds[1, 1]):
                        for part in clipped(inside, -HALF, HALF, -HALF, HALF):
                            path = simplify(part, 1.2)
                            for a, b in zip(path[:-1], path[1:]):
                                if math.hypot(*(b - a)) >= 1:
                                    features.append([*a, *b, width, kind])
        for props, lines in data["RdCL"]:
            code = int(props.get("vt_code") or 0)
            # 高速道路の高架やトンネルを、地面の道として敷かない
            if code in TUNNELS or props.get("vt_motorway") == 1:
                skipped += 1
                continue
            width = 2.0 if code in PATHS else WIDTHS.get(props.get("vt_rnkwidth"), 4.5)
            for line in lines:
                if len(line) < 2:
                    continue
                # となりのタイルの余白と二重にならないよう、タイルの中だけを使う
                for inside in clipped(line, 0, 1, 0, 1):
                    for piece in clipped(metres(inside), -HALF, HALF, -HALF, HALF):
                        piece = simplify(piece, 0.5)
                        for a, b in zip(piece[:-1], piece[1:]):
                            if math.hypot(*(b - a)) >= 1:
                                roads.append([*a, *b, width])
        for props, rings in data["BldA"]:
            code = int(props.get("vt_code") or 0)
            if code not in (3101, 3102, 3103):
                continue  # 壁の無い屋根だけの建物は置かない
            sign = 0
            for ring in rings:
                if len(ring) < 3:
                    continue
                turn = np.sign(shoelace(ring))
                sign = sign or turn
                if turn != sign:
                    continue  # 中庭の穴
                ring = in_tile(ring)
                if ring is None or abs(shoelace(ring)) < 1e-9:
                    continue
                points = metres(ring)
                cut = np.zeros(len(ring), dtype=bool)
                borders = []
                for axis, number in ((0, x), (1, y)):
                    for edge in (0, 1):
                        on = ring[:, axis] == edge
                        cut |= on & np.roll(on, -1)  # 切り口の辺は、向きを決めるのに使わない
                        if on.sum() >= 2:
                            along = points[on, 1 - axis]
                            borders.append(((axis, number + edge, y if axis == 0 else x), edge, along.min(), along.max()))
                pieces.append({"code": code, "points": points, "edges": (np.roll(points, -1, axis=0) - points)[~cut],
                               "area": abs(shoelace(points)), "borders": borders})

    found = []
    for code, points, edges, area in joined(pieces):
        shape = rectangle(points, edges, area)
        if shape and min(shape[0][2:4]) >= 2 and area >= 12:
            found.append((code, *shape))
    if not roads:
        raise ValueError("道が 1 本も無い")
    boxes, dropped, lines_of = [], 0, np.array(roads)
    found.sort(key=lambda row: -row[3])
    for code, box, fill, area in found:
        # 凹んだ形は、広さがだいたい同じになるよう箱をちぢめる
        scale = math.sqrt(min(max(fill, 0.5), 1))
        box[2:4] = box[2] * scale, box[3] * scale
        if max(abs(box[0]), abs(box[1])) + math.hypot(box[2], box[3]) / 2 > HALF - 1:
            dropped += 1
            continue
        if any(abs(u) < other[2] / 2 and abs(v) < other[3] / 2
               for other, *_ in boxes for u, v in [local(other, box)]):
            dropped += 1  # 大きい建物の箱の中に入った
            continue
        # 中心からの近さで、くわしく調べる道をしぼる
        away = centre_distance(lines_of, box)
        near = [roads[i] for i in np.flatnonzero(away < math.hypot(*box[2:4]) / 2 + 13)]
        size = box[2:4]
        for shrink in (1, 0.85, 0.7, None):
            if shrink is None:
                break
            box[2:4] = size[0] * shrink, size[1] * shrink
            if all(reach(box, road) >= margin(road[4]) for road in near):
                break
        if shrink is None or min(box[2:4]) < 2:
            dropped += 1
            continue
        nearest = min(near, key=lambda road: reach(box, road)) if near else roads[int(np.argmin(away))]
        front = reach(box, nearest)
        # X 軸の + 側を、いちばん近い道へ向ける
        a, b = np.array(local(box, nearest[:2])), np.array(local(box, nearest[2:4]))
        t = np.clip(-a @ (b - a) / max((b - a) @ (b - a), 1e-12), 0, 1)
        to = a + (b - a) * t
        if abs(to[0]) - box[2] / 2 >= abs(to[1]) - box[3] / 2:
            box[4] += 0 if to[0] >= 0 else math.pi
        else:
            box[2:4] = box[3], box[2]
            box[4] -= math.pi / 2 if to[1] >= 0 else -math.pi / 2
        height, kind = height_of(code, area, box[0], box[1])
        boxes.append((box, height, kind, front))
    # 道から見える建物を先に残す
    boxes.sort(key=lambda row: row[3])
    hidden = max(0, len(boxes) - limit)
    boxes = boxes[:limit]
    if not boxes:
        raise ValueError("建物が 1 つも無い")

    def tenth(value):
        return int(round(value * 10))

    data = {
        "features": [[*(tenth(v) for v in f[:5]), f[5]] for f in features],
        "roads": [[tenth(v) for v in (*road, *gap)] for road, gap in zip(roads, corner_gaps(roads))],
        "buildings": [[*(tenth(v) for v in box[:4]), tenth(height), tenth(math.degrees(box[4]) % 360), kind]
                      for box, height, kind, _ in boxes],
    }
    print(f"{len(roads)} roads ({skipped} skipped), {len(boxes)} buildings ({dropped} dropped, {hidden} over the limit)")
    return [], data


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("centres", type=Path)
    parser.add_argument("tiles", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--limit", type=int, default=700, help="1 地区の建物の数の上限（モバイルの負荷）")
    args = parser.parse_args()
    points = json.loads(args.centres.read_text(encoding="utf-8"))
    args.output.mkdir(parents=True, exist_ok=True)
    wanted = []
    for name in AREAS:
        print(name, end=" ", flush=True)
        missing, data = town(points[name], args.tiles, args.limit)
        if missing:
            print(len(missing), "tiles missing")
            wanted += missing
            continue
        (args.output / f"{name}_town.json").write_text(json.dumps(data, separators=(",", ":")), encoding="utf-8")
    if wanted:
        raise SystemExit("次のタイルを置いてから、もう一度:\n" + "\n".join(dict.fromkeys(wanted)))


if __name__ == "__main__":
    main()
