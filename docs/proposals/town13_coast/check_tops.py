"""TOWN-037: Town13Coast.luau の歩ける当たり（box・ramp・roof・芥屋の柱の段）の上面と、メッシュの上面の高さをくらべる。
使い方: python docs/proposals/town13_coast/check_tops.py （pip の bpy）。ずれが 0.35 studs をこえたら NG を出して止まる"""
import os, re, runpy, sys, tempfile, math
REPO = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
sys.argv = [sys.argv[0], "--", tempfile.mkdtemp()]
os.environ.setdefault("COAST_LIMIT", "99999")
runpy.run_path(os.path.join(REPO, "assets/blender/town13_coast_kit.py"), run_name="__coast__")
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
BASE = {"t13c_futami": (300.0, -4.0), "t13c_keya": (326.0, 0.0), "t13c_shiraito": (330.0, 190.0),
        "t13c_miyajidake": (-262.0, 0.0), "t13c_munakata": (-262.0, 175.0)}
trees = []
for n, (bx, bz) in BASE.items():
    ob = bpy.data.objects[n]
    me = ob.data
    vs = [Vector((v.co.x + bx, v.co.y + bz, v.co.z)) for v in me.vertices]
    trees.append(BVHTree.FromPolygons(vs, [tuple(p.vertices) for p in me.polygons]))
def surf(x, y, top):
    """top+1.2 から下へ。いちばん近い面の高さ（top-2 まで）"""
    best = None
    for t in trees:
        z = top + 1.2
        while z > top - 2.0:
            hit = t.ray_cast(Vector((x, y, z)), Vector((0, 0, -1)), z - (top - 2.0))
            if hit[0] is None:
                break
            if best is None or abs(hit[0].z - top) < abs(best - top):
                best = hit[0].z
            z = hit[0].z - 1e-3
    return best
src = open(os.path.join(REPO, "src/server/Town13Coast.luau"), encoding="utf-8").read()
SEABED = -2.2
items = []
for m in re.finditer(r'\tbox\("(\w+)", ([-\d.]+), ([-\d.]+), (SEABED|[-\d.]+), ([-\d.]+), ([-\d.]+), ([-\d.]+)', src):
    n = m.group(1); x0, x1 = float(m.group(2)), float(m.group(3)); top = float(m.group(5)); z0, z1 = float(m.group(6)), float(m.group(7))
    items.append((n, lambda u, v, x0=x0, x1=x1, z0=z0, z1=z1, top=top: (x0 + (x1 - x0) * u, z0 + (z1 - z0) * v, top)))
for k, h in enumerate([2.2, 4.4, 6.6, 8.8, 11], start=1):
    zc = 12 + 1.6 * (6 - k) - 0.8
    items.append(("Keya_Step%d" % k, lambda u, v, zc=zc, h=h: (329.7 + 5.8 * u, zc - 0.8 + 1.6 * v, h)))
for m in re.finditer(r'\tramp\("(\w+)", \{ ([-\d.]+), ([-\d.]+), ([-\d.]+) \}, \{ ([-\d.]+), ([-\d.]+), ([-\d.]+) \}, ([-\d.]+)', src):
    n = m.group(1); ax, ah, az, bx_, bh, bz_, w = map(float, m.groups()[1:])
    items.append((n, lambda u, v, ax=ax, ah=ah, az=az, bh=bh, bz_=bz_, w=w: (ax - w / 2 + w * u, az + (bz_ - az) * v, ah + (bh - ah) * v)))
for m in re.finditer(r'\troof\("(\w+)", ([-\d.]+), ([-\d.]+), ([-\d.]+), ([-\d.]+), ([-\d.]+), ([-\d.]+), ([-\d.]+)\)', src):
    n = m.group(1); x, w, zf, zr, zb, y0, y1 = map(float, m.groups()[1:])
    for tag, za in (("F", zf), ("B", zb)):
        items.append((n + tag, lambda u, v, x=x, w=w, za=za, zr=zr, y0=y0, y1=y1: (x - w / 2 + w * u, za + (zr - za) * v, y0 + (y1 - y0) * v)))
bad = 0
for n, f in items:
    worst = []
    for i in range(7):
        for j in range(7):
            u, v = 0.08 + 0.84 * i / 6, 0.08 + 0.84 * j / 6
            x, y, top = f(u, v)
            s = surf(x, y, top)
            d = None if s is None else s - top
            worst.append((abs(d) if d is not None else 9, d, round(x, 1), round(y, 1)))
    worst.sort(reverse=True)
    w = worst[0]
    flag = "NG" if w[0] > 0.35 else "ok"
    bad += flag == "NG"
    miss = sum(1 for q in worst if q[1] is None)
    print("%-22s %s  worst d=%s at (%s, %s)  none=%d" % (n, flag, None if w[1] is None else round(w[1], 2), w[2], w[3], miss))
print("NG", bad)
assert bad == 0, "当たりとメッシュの上面がずれている所がある"
