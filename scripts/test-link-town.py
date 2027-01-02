"""EXPAND-AREAS-003: link_town.py の確かめ（作り物のベクトルタイルで。地図のデータは使わない）。

動かし方: python scripts/test-link-town.py [表を残すフォルダ]（NumPy が要る）
"""
import importlib.util
import json
import math
import pathlib
import struct
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
TOOLS = ROOT / "scripts" / "plateau" / "real_city"
sys.path.insert(0, str(TOOLS))
spec = importlib.util.spec_from_file_location("link_town", TOOLS / "link_town.py")
lt = importlib.util.module_from_spec(spec)
spec.loader.exec_module(lt)

# 実在の地区ではない、原点から少しはなれた点
POINT = {"lat": 33.55, "lon": 130.45, "elevation": 10}
N = 2**lt.ZOOM


def check(ok, text):
    if not ok:
        raise SystemExit("FAIL: " + text)
    print("ok  " + text)


def varint(v):
    out = b""
    while True:
        b, v = v & 127, v >> 7
        out += bytes([b | (128 if v else 0)])
        if not v:
            return out


def field(number, data):
    if isinstance(data, int):
        return varint(number << 3) + varint(data)
    return varint(number << 3 | 2) + varint(len(data)) + data


def geom(line, closed):
    zz = lambda v: v << 1 if v >= 0 else (-v << 1) - 1
    out, x, y = [], 0, 0
    for i, (px, py) in enumerate(line):
        if i == 0:
            out.append(1 | 1 << 3)
        elif i == 1:
            out.append(2 | (len(line) - 1) << 3)
        out += [zz(px - x), zz(py - y)]
        x, y = px, py
    if closed:
        out.append(7 | 1 << 3)
    return b"".join(map(varint, out))


def layer(name, rows, closed):
    keys, values, body = [], [], b""
    for props, line in rows:
        tags = b""
        for k, v in props.items():
            if k not in keys:
                keys.append(k)
            if v not in values:
                values.append(v)
            tags += varint(keys.index(k)) + varint(values.index(v))
        body += field(2, field(2, tags) + field(3, 3 if closed else 2) + field(4, geom(line, closed)))
    for k in keys:
        body += field(3, k.encode())
    for v in values:
        body += field(4, field(1, v.encode()) if isinstance(v, str) else field(5, v))
    return field(3, field(15, 2) + field(1, name.encode()) + body + field(5, 4096))


def pixel(x, z):
    """地区の m → 世界の画素（ズーム 16・4096 きざみ）"""
    lat, lon = POINT["lat"] - z / lt.KY, POINT["lon"] + x / lt.KX
    u = (lon + 180) / 360 * N
    v = (1 - math.asinh(math.tan(math.radians(lat))) / math.pi) / 2 * N
    return u * 4096, v * 4096


def box(x, z, w, d, yaw):
    c, s = math.cos(yaw), math.sin(yaw)
    return [(x + u * w / 2 * c + v * d / 2 * s, z - u * w / 2 * s + v * d / 2 * c) for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))]


def cut(line, pad):
    """余白のふちで切った多角形（タイルの座標・画素）"""
    for axis, edge, keep in ((0, -pad, 1), (0, 4096 + pad, -1), (1, -pad, 1), (1, 4096 + pad, -1)):
        out = []
        for a, b in zip(line, line[1:] + line[:1]):
            da, db = (a[axis] - edge) * keep, (b[axis] - edge) * keep
            if da >= 0:
                out.append(a)
            if da * db < 0:
                t = da / (da - db)
                out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
        line = out
        if len(line) < 3:
            return None
    return line


def write(folder, roads, houses):
    """タイルのふち 64 画素の余白も入れて重複させ、"whole" の無い建物は余白のふちで切る"""
    rows = {}
    for kind, items in (("RdCL", roads), ("BldA", houses)):
        for props, line in items:
            world = [pixel(*p) for p in line]
            us, vs = [p[0] / 4096 for p in world], [p[1] / 4096 for p in world]
            pad = 64 / 4096
            for tx in range(math.floor(min(us) - pad), math.floor(max(us) + pad) + 1):
                for ty in range(math.floor(min(vs) - pad), math.floor(max(vs) + pad) + 1):
                    local = [(u - tx * 4096, v - ty * 4096) for u, v in world]
                    if kind == "BldA" and not props.get("whole"):
                        local = cut(local, 64)
                        if not local:
                            continue
                    local = [(round(u), round(v)) for u, v in local]
                    rows.setdefault((tx, ty), {"RdCL": [], "BldA": []})[kind].append((props, local))
    for (tx, ty), data in rows.items():
        raw = layer("RdCL", data["RdCL"], False) + layer("BldA", data["BldA"], True) + layer("WA", [], True)
        (folder / f"{tx}_{ty}.pbf").write_bytes(raw)


def sample():
    road = lambda width, *line, **more: ({"vt_code": 2701, "vt_rnkwidth": width, "vt_motorway": 0, **more}, list(line))
    roads, houses = [], []
    for i in range(-3, 4):  # 少し回した格子の町
        c, s = math.cos(0.3), math.sin(0.3)
        turn = lambda x, z: (x * c + z * s, -x * s + z * c)
        width = "5.5m-13m未満" if i % 3 == 0 else "3m-5.5m未満"
        for j in range(-4, 4):
            roads.append(road(width, turn(i * 80 + 20, j * 80), turn(i * 80 + 20, j * 80 + 80)))
            roads.append(road(width, turn(j * 80 + 20, i * 80), turn(j * 80 + 100, i * 80)))
    roads.append(road("19.5m以上", (-400, -300), (-100, -100), (-99, -99.9), (400, 120)))
    roads.append(road("13m-19.5m未満", (-300, 200), (300, 200), vt_motorway=1))
    roads.append(road("3m未満", (-300, 240), (300, 240), vt_code=2704))
    for i in range(-24, 25):
        for j in range(-24, 25):
            x, z = i * 10 + (j % 3), j * 10 + (i % 2) * 2
            code = 3102 if (i * 7 + j) % 31 == 0 else 3101
            houses.append(({"vt_code": code, **({"whole": 1} if i % 2 else {})}, box(x, z, 7.5, 6.5, 0.3 + 0.02 * (i % 5))))
    houses.append(({"vt_code": 3103}, box(140, -150, 30, 22, 1.1)))
    houses.append(({"vt_code": 3111}, box(-205, 207, 9, 9, 0)))
    return roads, houses


def main():
    keep = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else None
    with tempfile.TemporaryDirectory() as d:
        folder = pathlib.Path(d)
        missing, data = lt.town(POINT, folder, 700)
        check(data is None and 1 <= len(missing) <= 9 and all(".pbf" in m for m in missing), "タイルが無い時は URL を並べて止まる")
        roads, houses = sample()
        write(folder, roads, houses)
        missing, data = lt.town(POINT, folder, 700)
        check(not missing, "タイルを読める")
    # タイルの角と辺をまたぐ長いビル。切れたままでも 1 つにもどる
    u, v = pixel(0, 0)
    x, z = (math.ceil(u / 4096) * 4096 - u), (math.ceil(v / 4096) * 4096 - v)
    m = (pixel(100, 0)[0] - u) / 100
    x, z = x / m, z / m
    x, z = x - (x > 200) * 4096 / m, z - (z > 200) * 4096 / m
    for whole in (0, 1):
        for cx, cz, yaw in ((x, z, 0.4), (x + 5, z + 60, 0), (x - 60, z - 4, 1.2)):
            with tempfile.TemporaryDirectory() as d:
                folder = pathlib.Path(d)
                write(folder, [({"vt_code": 2701, "vt_rnkwidth": "3m未満"}, [(-248, -248), (248, -248)]),
                               ({"vt_code": 2701, "vt_rnkwidth": "3m未満"}, [(-248, 248), (248, 248)])],
                      [({"vt_code": 3102, "whole": whole}, box(cx, cz, 60, 18, yaw))])
                for tx in range(int(u // 4096) - 1, int(u // 4096) + 2):
                    for ty in range(int(v // 4096) - 1, int(v // 4096) + 2):
                        path = folder / f"{tx}_{ty}.pbf"
                        if not path.exists():
                            path.write_bytes(layer("WA", [], True))
                one = lt.town(POINT, folder, 700)[1]["buildings"]
            size = sorted((one[0][2] / 10, one[0][3] / 10))
            check(len(one) == 1 and abs(size[0] - 18) < 0.5 and abs(size[1] - 60) < 0.5
                  and math.hypot(one[0][0] / 10 - cx, one[0][1] / 10 - cz) < 0.5, f"境目のビルが 1 つにもどる（{size}）")
    R = [[v / 10 for v in r] for r in data["roads"]]
    B = [[b[0] / 10, b[1] / 10, b[2] / 10, b[3] / 10, math.radians(b[5] / 10)] for b in data["buildings"]]
    check(all(isinstance(v, int) for r in data["roads"] + data["buildings"] for v in r), "数はすべて整数")
    check(all(max(map(abs, r[:4])) <= 250 for r in R), "道は 500 m 四方の中")
    check(all(max(abs(x) + math.hypot(w, d) / 2 - 250, abs(z) + math.hypot(w, d) / 2 - 250) <= 0.2 for x, z, w, d, _ in B), "建物は 500 m 四方の中")
    check(len(B) <= 700 and len(B) > 300, f"建物の数は上限まで（{len(B)}）")
    check(all(lt.reach(b, r) >= r[4] / 2 + 0.3 for b in B for r in R), "建物が道にかからない")
    check(not any(r[1] == r[3] == 200 for r in R) and not any(r[1] == r[3] == 240 for r in R), "高速道路とトンネルは敷かない")
    wide = sum(math.hypot(r[2] - r[0], r[3] - r[1]) for r in R if r[4] == 20)
    want = math.hypot(150, 100) + math.hypot(349, 153.9)
    check(abs(wide - want) < 4, f"タイルの境目で道が二重にならない・切れない（{wide:.0f} m / {want:.0f} m）")
    faces = 0
    for box_ in B:
        near = min(R, key=lambda r: lt.reach(box_, r))
        p, q = lt.local(box_, near[:2]), lt.local(box_, near[2:4])
        dx, dz = q[0] - p[0], q[1] - p[1]
        t = min(max(-(p[0] * dx + p[1] * dz) / (dx * dx + dz * dz), 0), 1)
        x, z = p[0] + dx * t, p[1] + dz * t
        faces += x - box_[2] / 2 >= abs(z) - box_[3] / 2 - 0.3
    check(faces >= len(B) * 0.98, f"建物の正面（+X）がいちばん近い道を向く（{faces}/{len(B)}）")
    raw = json.dumps(data, separators=(",", ":"))
    check(len(raw) < 60000, f"表の大きさ {len(raw)} バイト")
    if keep:
        keep.mkdir(parents=True, exist_ok=True)
        for name in lt.AREAS:
            (keep / f"{name}_town.json").write_text(raw, encoding="utf-8")


if __name__ == "__main__":
    main()
