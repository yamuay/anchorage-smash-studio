"""HERO-HANIWA（1/3）: 街の大はにわのハイポリとローポリを同じ表から作り、焼く。
使い方: blender -b --factory-startup --python hero_haniwa_geo.py -- <出力> [res=512] [vox=0.02] [bake=1]
・大きさと関節の位置は client/TownGiants.luau の partsFor・PIVOTS と同じ（size 1 = 高さ 70 studs。ここでは 1/14 の大きさで作る）
・本物のはにわの写真を 8 方向から見て、土の作り方だけを学んだ（はけ目・ひも作りのおび・まるい穴・黒いこげ・欠け）。
  参考: ColBase（https://colbase.nich.go.jp/collection_items/tnm/J-21428）。写真の画素は使っていない。上げた手やみずらなど、その作品だけの形はまねない
・体（legL・armL・body・head）は全部の種類で同じ形。かざり（岩の肩・こけ・かみなりの輪・かんむり・大王のおび）だけ足す
"""
import json, math, os, random, sys, time
import bpy, bmesh
import numpy as np
from mathutils import Matrix, Vector

A = sys.argv[sys.argv.index("--") + 1:]
OUT = os.path.abspath(A[0]); OPT = dict(a.split("=") for a in A[1:])
RES, VOX, BAKE = int(OPT.get("res", 512)), float(OPT.get("vox", 0.02)), OPT.get("bake", "1") == "1"
os.makedirs(OUT, exist_ok=True)
T0 = time.time()
KIND = {"main": 0, "trim": 1, "hole": 2, "rock": 3, "moss": 4, "crown": 5, "ring": 6}
U = 1 / 14
CONV = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
bpy.ops.wm.read_factory_settings(use_empty=True)
SC = bpy.context.scene

# ------------------------------------------------ 形（lo = ローポリ・hi = ハイポリ） ------------------------------------------------
def rbox(size, bevel=0.06, seg=1, taper=None):
    """角を落とした箱。taper = (上の x の倍率, 上の z の倍率)"""
    def make(bm, hi):
        bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
        if taper:
            for v in bm.verts:
                if v.co.y > 0: v.co.x *= taper[0]; v.co.z *= taper[1]
        b = min(bevel, min(size) * 0.45)
        if b > 0:
            bmesh.ops.bevel(bm, geom=list(bm.edges), offset=b, segments=4 if hi else seg, profile=0.5, affect="EDGES", clamp_overlap=True)
    return make


def cyl(r, length, axis="y", seg=16, r2=None, bevel=0.0):
    def make(bm, hi):
        bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=64 if hi else seg, radius1=r, radius2=r if r2 is None else r2, depth=length)
        if bevel:
            caps = [e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) < 1e-6]
            bmesh.ops.bevel(bm, geom=caps, offset=bevel, segments=3 if hi else 1, profile=0.5, affect="EDGES", clamp_overlap=True)
        if axis == "y": bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(-90), 3, "X"), verts=bm.verts)
        elif axis == "x": bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(90), 3, "Y"), verts=bm.verts)
    return make


def ball(rx, ry=None, rz=None, seg=16, rings=9):
    def make(bm, hi):
        bmesh.ops.create_uvsphere(bm, u_segments=96 if hi else seg, v_segments=48 if hi else rings, radius=1.0)
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(-90), 3, "X"), verts=bm.verts)
        bmesh.ops.scale(bm, vec=Vector((rx, ry or rx, rz or rx)), verts=bm.verts)
    return make


def lathe(prof, seg, bevel=0):
    """断面 [(高さ y, 半径 r)]（studs）を回した形。ハイポリは断面をなめらかにつなぐ"""
    def make(bm, hi):
        pr = prof; n = 160 if hi else seg
        if hi:
            t = np.linspace(0, len(pr) - 1, (len(pr) - 1) * 10 + 1); i = np.minimum(t.astype(int), len(pr) - 2); f = t - i; g = f * f * (3 - 2 * f) * 0.5 + f * 0.5
            a = np.array(pr, float); pr = [tuple(q) for q in a[i] + (a[i + 1] - a[i]) * g[:, None]]
        rings = []
        for y, rad in pr:
            if rad < 0.05: rings.append([bm.verts.new((0, y * U, 0))])
            else: rings.append([bm.verts.new((rad * U * math.sin(2 * math.pi * k / n), y * U, rad * U * math.cos(2 * math.pi * k / n))) for k in range(n)])
        for a, b in zip(rings, rings[1:]):
            for k in range(n):
                q = [a[k % len(a)], a[(k + 1) % len(a)], b[(k + 1) % len(b)], b[k % len(b)]]; q = list(dict.fromkeys(q))
                if len(q) > 2: bm.faces.new(q)
        for e in (rings[0], rings[-1]):
            if len(e) > 2: bm.faces.new(e)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return make


PIECES = []
def part(owner, kind, make, c, mir=False, bites=0, bite=0.055, groove=(), worn=1.0, trim=None, holes=(), lump=0.5):
    """trim = [(下, 上)] この高さは trim の色。holes = [(x, y, z, 半径, 深さ)]（studs）。c は studs"""
    PIECES.append(dict(owner=owner, kind=kind, make=make, c=Vector(c) * U, mir=mir, bites=bites, bite=bite, groove=groove, worn=worn, trim=trim or [], holes=holes, lump=lump, hi=[]))


def det(kind, make, c):
    """ハイポリだけの細かい部品（前の part に焼きこむ）"""
    PIECES[-1]["hi"].append((kind, make, Vector(c)))


B = lambda x, y, z: (x * U, y * U, z * U)


def design():
    part("legL", "trim", lathe([(0, 5.4), (0.3, 6.3), (1.6, 6.5), (2.5, 5.7), (9, 5.4), (16, 5.2)], 16), (-7.5, 0, 0), mir=True, bites=2, bite=0.10)
    part("body", "main", lathe([(15, 16.4), (15.3, 18.2), (17.2, 18.6), (18.4, 17.3), (22, 16.0), (28.3, 15.0), (28.9, 16.2), (30.1, 16.5), (31.2, 16.1), (31.8, 15.0), (38, 15.1), (43, 14.6), (45.4, 13.0), (46.6, 9.0)], 26), (0, 0, 0),
         bites=3, bite=0.09, trim=[(28.5, 31.6)], holes=[(-16, 23.4, 0, 2.3, 0.13), (16, 23.4, 0, 2.3, 0.13)])
    part("head", "main", lathe([(45.8, 10.0), (46.4, 11.2), (48.0, 11.5), (49.2, 10.9), (55, 11.1), (61, 10.8), (65, 9.3), (68, 6.2), (69.5, 3.0), (70, 0)], 24), (0, 0, 0),
         holes=[(-4.7, 57, -10, 2.0, 0.14), (4.7, 57, -10, 2.0, 0.14), (0, 50.6, -11, 2.0, 0.14)])
    part("head", "main", ball(1.25 * U, 1.35 * U, 1.3 * U, 12, 7), (0, 54.6, -11.2), lump=0.2)  # 鼻すじ
    part("head", "main", cyl(2.0 * U, 1.8 * U, "x", 12, r2=1.6 * U, bevel=0.03), (-11.3, 54.6, 0.6), mir=True, lump=0.2)  # 耳
    part("armL", "main", lathe([(17.4, 0), (17.7, 2.2), (19.2, 3.8), (21.4, 4.1), (23.6, 3.6), (25.2, 3.0), (25.9, 3.6), (27.0, 3.6), (27.6, 3.0), (34, 3.1), (39.5, 3.6), (41.6, 2.8), (42.4, 0)], 12), (-18.5, 0, 0), mir=True, trim=[(0, 24.6)])
    part("armL", "trim", rbox(B(1.7, 3.6, 1.8), 0.05, 1), (-17.2, 21.6, -3.6), mir=True, lump=0.2)  # 親指
    # かざり
    part("stoneBody", "rock", rbox(B(11.5, 7.5, 12.5), 0.14, 1, (0.78, 0.8)), (-13, 45, 0), mir=True, bites=6, bite=0.17, lump=1.6)
    part("stoneHead", "moss", lathe([(64.6, 8.6), (65.2, 9.9), (66.4, 9.9), (69.2, 6.9), (70.9, 3.2), (71.4, 0)], 14), (0, 0, 0), lump=2.2)
    part("thunderBody", "ring", lathe([(36.9, 15.0), (37.3, 15.9), (38.7, 15.9), (39.1, 15.0)], 24), (0, 0, 0), lump=0.2)
    part("kingBody", "trim", lathe([(21.4, 16.2), (22, 17.2), (26, 16.6), (26.6, 15.6)], 26), (0, 0, 0), lump=0.4)
    for k in range(7):
        a = (k - 3) * 0.42; PIECES[-1]["hi"].append(("crown", ball(0.075, 0.075, 0.05), Vector((17.1 * math.sin(a), 24, -17.1 * math.cos(a))) * U))
    part("kingHead", "crown", lathe([(65.6, 9.6), (66, 10.3), (67, 10.4), (70.2, 10.2), (71, 10.0), (71, 8.8), (68, 8.2)], 20), (0, 0, 0), lump=0.15)
    for k in range(10):
        a = k * math.pi / 5; PIECES[-1]["hi"].append(("trim" if k % 2 else "crown", ball(0.06, 0.06, 0.06), Vector((10.3 * math.sin(a), 68.6, -10.3 * math.cos(a))) * U))
    for i in range(5):
        a = i / 5 * 2 * math.pi
        part("kingHead", "crown", rbox(B(3.4, 7.4, 3.0), 0.05, 1, (0.45, 0.45)), (math.sin(a) * 9.0, 73.4, math.cos(a) * 9.0), lump=0.1, bites=1 if i in (1, 3) else 0, bite=0.05)


design()

# ------------------------------------------------ 計算の道具 ------------------------------------------------
LAT = np.random.default_rng(11).random((64, 64, 64)).astype(np.float32)


def noise3(p, f, seed=0):
    """3D の値ノイズ（-1〜1）"""
    q = p * f + seed * 17.31; i = np.floor(q).astype(int); t = q - i; t = t * t * (3 - 2 * t); o = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = np.abs(1 - dx - t[:, 0]) * np.abs(1 - dy - t[:, 1]) * np.abs(1 - dz - t[:, 2])
                o = o + w * LAT[(i[:, 0] + dx) & 63, (i[:, 1] + dy) & 63, (i[:, 2] + dz) & 63]
    return (o * 2 - 1).astype(np.float32)


def fbm(p, f, n=3, seed=0):
    a, s, k = 0, 0, 1.0
    for i in range(n): a = a + noise3(p, f * 2 ** i, seed + i) * k; s += k; k *= 0.5
    return a / s


def height16():
    """16 bit の高さの画像: 塗り面のゆず肌＋へこみ＋細い引っかき傷。PNG 16 bit で残して読みもどす"""
    import struct, zlib
    n = 1024; r = np.random.default_rng(4)
    def sp(b, lo):
        f = np.fft.fft2(r.standard_normal((n, n))); k = np.hypot(np.fft.fftfreq(n)[:, None], np.fft.fftfreq(n)[None]) * n; k[0, 0] = 1
        a = np.fft.ifft2(f / k ** b * (k > lo)).real; return a / a.std()
    a = 0.5 * sp(1.0, 24) + 0.8 * sp(1.9, 3)
    yy, xx = np.mgrid[0:n, 0:n]
    for _ in range(46):
        x, y, ang, L = r.uniform(0, n), r.uniform(0, n), r.uniform(0, math.pi), r.uniform(30, 170)
        dx, dy = (xx - x + n / 2) % n - n / 2, (yy - y + n / 2) % n - n / 2
        u, v = dx * math.cos(ang) + dy * math.sin(ang), -dx * math.sin(ang) + dy * math.cos(ang)
        a -= np.exp(-(v / 1.3) ** 2) * np.clip(1 - np.abs(u) / L, 0, 1) * 2.2
    a = np.clip((a + 5) / 10, 0, 1); d = (a * 65535).astype(">u2")
    raw = b"".join(b"\0" + d[i].tobytes() for i in range(n)); ch = lambda t, b: struct.pack(">I", len(b)) + t + b + struct.pack(">I", zlib.crc32(t + b))
    open(os.path.join(OUT, "haniwa_height_16bit.png"), "wb").write(b"\x89PNG\r\n\x1a\n" + ch(b"IHDR", struct.pack(">IIBBBBB", n, n, 16, 0, 0, 0, 0)) + ch(b"IDAT", zlib.compress(raw, 6)) + ch(b"IEND", b""))
    return d.astype(np.float32) / 65535 - 0.5


H16 = height16()


def tri_sample(p, nrm, scale=0.45):
    n = H16.shape[0]; w = np.abs(nrm) ** 4; w /= w.sum(1, keepdims=True) + 1e-9; o = 0
    for a, (u, v) in enumerate(((1, 2), (0, 2), (0, 1))):
        x, y = p[:, u] * scale * n, p[:, v] * scale * n; i, j = np.floor(x).astype(int), np.floor(y).astype(int); s, t = x - i, y - j
        g = lambda di, dj: H16[(j + dj) % n, (i + di) % n]
        o = o + w[:, a] * ((g(0, 0) * (1 - s) + g(1, 0) * s) * (1 - t) + (g(0, 1) * (1 - s) + g(1, 1) * s) * t)
    return o


def bites_of(i, p, bm):
    """角の大きな欠けを決める（体の座標・部品の中心が原点）。ハイとローで同じ平面を使う"""
    r = random.Random(900 + i); vs = [v.co.copy() for v in bm.verts]; out = []
    lo = Vector([min(v[k] for v in vs) for k in range(3)]); hi = Vector([max(v[k] for v in vs) for k in range(3)])
    for k in range(p["bites"]):
        d = Vector([r.choice((-1, 1)) * r.uniform(0.5, 1) for _ in range(3)]).normalized()
        if r.random() < 0.55:  # 角ではなく、辺のとちゅうの欠け
            pass
        reach = max(v.dot(d) for v in vs)
        out.append((d, reach - p["bite"] * r.uniform(0.35, 0.8)))
    return out


def cut(bm, bites):
    for d, h in bites:
        g = list(bm.verts) + list(bm.edges) + list(bm.faces)
        res = bmesh.ops.bisect_plane(bm, geom=g, plane_co=d * h, plane_no=d, clear_outer=True)
        ed = [e for e in res["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
        if ed: bmesh.ops.contextual_create(bm, geom=ed)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0015)


def warp(w, k):
    """手で作った土のゆがみ（低い周波数だけ。ハイとローで同じ値なので 1:1 で合う）"""
    return np.stack([noise3(w, 1.1, 41 + a) * 0.030 + noise3(w, 2.6, 51 + a) * 0.014 for a in range(3)], 1) * k


def mesh_np(me):
    n = len(me.vertices); v = np.empty(n * 3, np.float32); me.vertices.foreach_get("co", v)
    e = np.empty(len(me.edges) * 2, np.int32); me.edges.foreach_get("vertices", e)
    m = np.empty(n * 3, np.float32); me.vertex_normals.foreach_get("vector", m)
    return v.reshape(-1, 3), m.reshape(-1, 3), e.reshape(-1, 2)


def smooth(e, deg, a, k):
    for _ in range(k):
        s = np.zeros_like(a)
        if a.ndim == 2:
            for c in range(a.shape[1]): s[:, c] = np.bincount(e[:, 0], a[e[:, 1], c], len(a)) + np.bincount(e[:, 1], a[e[:, 0], c], len(a))
            a = 0.5 * a + 0.5 * s / deg[:, None]
        else:
            s = np.bincount(e[:, 0], a[e[:, 1]], len(a)) + np.bincount(e[:, 1], a[e[:, 0]], len(a)); a = (0.5 * a + 0.5 * s / deg).astype(np.float32)
    return a


st = lambda a, lo, hi: np.clip((a - lo) / (hi - lo), 0, 1)
POSMIN, POSSCALE = np.array([-2.2, -0.2, -1.4], np.float32), 1 / 5.6


def hi_object(name, kind, make, c, bites, p, rnd, offset, small):
    bm = bmesh.new(); make(bm, True); cut(bm, bites)
    ext = [max(v.co[k] for v in bm.verts) - min(v.co[k] for v in bm.verts) for k in range(3)]
    me = bpy.data.meshes.new(name); bmesh.ops.triangulate(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(name, me); SC.collection.objects.link(ob)
    vox = max(0.004, min(VOX, min(ext) / 7, (sum(ext) / 3) / 8))
    m = ob.modifiers.new("r", "REMESH"); m.mode = "VOXEL"; m.voxel_size = vox
    dg = bpy.context.evaluated_depsgraph_get(); me2 = bpy.data.meshes.new_from_object(ob.evaluated_get(dg)); ob.modifiers.clear(); ob.data = me2; bpy.data.meshes.remove(me)
    v, n, e = mesh_np(me2); deg = np.maximum(np.bincount(e.ravel(), minlength=len(v)), 1)
    v = smooth(e, deg, v, 1); v0 = v.copy()
    k = max(2, int(round((0.022 / vox) ** 2 * 2)))
    cur = ((v - smooth(e, deg, v, min(k, 40))) * n).sum(1) / 0.0045  # ＋ = とがった角
    w = v + np.array(c, np.float32); chip = np.zeros(len(v), np.float32); dep = np.zeros(len(v), np.float32); idk = np.full(len(v), KIND[kind], np.float32); crack = np.zeros(len(v), np.float32)
    if not small:
        for lo_, hi_ in p["trim"]: idk[(w[:, 1] > lo_ * U) & (w[:, 1] < hi_ * U)] = KIND["trim"]
        clay = kind in ("main", "trim")
        area = fbm(w, 1.5, 2, 21); a = 0.8 * fbm(w, 6, 2, 1) + 0.45 * noise3(w, 22, 5) + 0.25 * noise3(w, 60, 7) + 0.45 * area
        chip = st(a, 0.16, 0.24) * st(cur, 0.12, 0.6) * (0 if kind in ("crown", "ring", "moss") else 1)
        spot = st(0.75 * noise3(w, 7, 8) + 0.45 * noise3(w, 25, 9) + 0.25 * noise3(w, 70, 10) + 0.6 * area, 0.84, 0.88) * (1 if clay or kind == "rock" else 0)
        chip = np.maximum(chip, spot)
        if clay:
            q = w * np.array([1, 0.05, 1], np.float32) + noise3(w, 1.3, 31)[:, None] * 0.05  # はけ目（たてのすじ。所どころ消えている）
            dep += (noise3(q, 34, 32) * 0.6 + noise3(q, 75, 33) * 0.4) * 0.0075 * st(fbm(w, 1.8, 2, 34), -0.45, 0.25)
            dep += noise3(w * np.array([0.35, 1, 0.35], np.float32), 7.5, 35) * 0.0065  # ひも作りの段
            dep += -st(noise3(w, 4.2, 36), 0.55, 0.9) * 0.008  # 指のあと
        if clay or kind == "rock":
            cr = np.abs(fbm(w, 2.3, 3, 37)); crack = st(0.016 - cr, 0.0, 0.010) * st(noise3(w, 0.9, 38), 0.12, 0.35); dep -= crack * 0.014
        if kind == "rock": dep += fbm(w, 5, 4, 39) * 0.035
        if kind == "moss": dep += np.abs(noise3(w, 13, 40)) * 0.035 + np.abs(noise3(w, 38, 41)) * 0.016
        dep -= chip * (0.014 + 0.008 * noise3(w, 40, 3))
        for hx, hy, hz, hr, hd in p["holes"]:
            ax = 0 if abs(hx) > 12 else 2; o_ = 2 if ax == 0 else 0  # 穴の向き（横 or 前）
            d_ = np.hypot(w[:, o_] - (hz if ax == 0 else hx) * U, (w[:, 1] - hy * U) * 0.94) / (hr * U) + noise3(w, 5, 44) * 0.03
            side = np.sign((hx if ax == 0 else hz)) * n[:, ax] > 0.15
            m_ = (1 - st(d_, 0.90, 1.0)) * side; dep = dep * (1 - m_) - m_ * hd; idk[(d_ < 0.99) & side] = KIND["hole"]; chip *= 1 - m_
            dep += np.exp(-((d_ - 1.12) / 0.09) ** 2) * side * 0.012  # 穴のふちの盛り上がり
        dep += tri_sample(w, n) * 0.008
    v2 = v + n * dep[:, None]
    if not small: v2 = v2 + warp(v0 + np.array(c, np.float32), p["lump"])
    gro = crack
    al = (v2 + np.array(c, np.float32))
    pos = np.clip((al - POSMIN) * POSSCALE, 0, 1)
    P = Matrix.Translation(Vector(offset)) @ CONV
    o = np.array(P, np.float32); out = al @ o[:3, :3].T + o[:3, 3]
    me2.vertices.foreach_set("co", out.ravel())
    def attr(nm, col):
        q = np.ones((len(v), 4), np.float32); q[:, :col.shape[1]] = col; me2.color_attributes.new(nm, "FLOAT_COLOR", "POINT").data.foreach_set("color", q.ravel())
    attr("ID", np.stack([(idk + 0.5) / 8, np.full(len(v), rnd), chip], 1)); attr("POS", pos)
    attr("AUX", np.stack([np.clip(cur * 0.25 + 0.5, 0, 1), gro, np.clip(dep * 20 + 0.5, 0, 1)], 1))
    me2.polygons.foreach_set("use_smooth", np.ones(len(me2.polygons), bool)); me2.update()
    return ob


# ------------------------------------------------ ローポリ ------------------------------------------------
BASE = ["legL", "armL", "body", "head"]
R15 = BASE + ["stoneBody", "stoneHead", "thunderBody", "kingBody", "kingHead"]
low = bmesh.new(); lp = low.faces.layers.int.new("piece")
OFF, his, nhi = [], [], 0
for i, p in enumerate(PIECES):
    bm = bmesh.new(); p["make"](bm, False); p["cuts"] = bites_of(i, p, bm); cut(bm, p["cuts"]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    q_ = np.array([v.co for v in bm.verts], np.float32); q_ = q_ + warp(q_ + np.array(p["c"], np.float32), p["lump"])
    for v, z_ in zip(bm.verts, q_): v.co = z_
    off = Vector(((i % 9) * 4.0, (i // 9) * 4.0, 20.0)); OFF.append(off)
    P = Matrix.Translation(off) @ CONV @ Matrix.Translation(p["c"])
    vs = [low.verts.new(P @ v.co) for v in bm.verts]; bm.verts.index_update()
    for f in bm.faces:
        nf = low.faces.new([vs[v.index] for v in f.verts]); nf[lp] = i; nf.smooth = True
    bm.free()
low.normal_update()
for e in low.edges:
    if len(e.link_faces) == 2 and e.calc_face_angle(0) > math.radians(62): e.smooth = False; e.seam = True
me = bpy.data.meshes.new("LOW"); low.to_mesh(me); low.free()
LOW = bpy.data.objects.new("LOW", me); SC.collection.objects.link(LOW)
bpy.context.view_layer.objects.active = LOW; LOW.select_set(True)
bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.0, area_weight=0.3, correct_aspect=False, scale_to_bounds=False)
bpy.ops.uv.select_all(action="SELECT"); bpy.ops.uv.average_islands_scale(); bpy.ops.uv.pack_islands(rotate=True, margin_method="FRACTION", margin=0.0022, shape_method="CONCAVE")
bpy.ops.object.mode_set(mode="OBJECT")
wn = LOW.modifiers.new("wn", "WEIGHTED_NORMAL"); wn.keep_sharp = True; wn.weight = 60
bpy.ops.object.modifier_apply(modifier="wn")
me = LOW.data; me.calc_loop_triangles()
piece = np.empty(len(me.polygons), np.int32); me.attributes["piece"].data.foreach_get("value", piece)
mir = np.array([p["mir"] for p in PIECES]); tr = np.array([len(p.vertices) - 2 for p in me.polygons]); tot = int((tr * (1 + mir[piece])).sum())
uv = np.empty(len(me.loops) * 2, np.float32); me.uv_layers[0].data.foreach_get("uv", uv); uv = uv.reshape(-1, 2)
ua = sum(abs(sum(uv[a][0] * uv[b][1] - uv[b][0] * uv[a][1] for a, b in zip(list(q.loop_indices), list(q.loop_indices)[1:] + [q.loop_start]))) / 2 for q in me.polygons)
ar = sum(q.area for q in me.polygons)
info = dict(pieces=len(PIECES), tris=tot, uv_use=round(float(ua), 3), px_per_stud_2048=round(math.sqrt(ua / ar) * 2048, 1))
print("LOW", info, flush=True)
json.dump(dict(info=info, owner=[p["owner"] for p in PIECES], mir=[p["mir"] for p in PIECES], off=[list(o) for o in OFF], kind=[p["kind"] for p in PIECES]), open(os.path.join(OUT, "low.json"), "w"))
assert tot <= 10000, tot

# ------------------------------------------------ ハイポリと焼き ------------------------------------------------
if BAKE:
    rr = random.Random(5); idx = 0
    for i, p in enumerate(PIECES):
        rnd = rr.random(); a = [hi_object("h%d" % i, p["kind"], p["make"], p["c"], p["cuts"], p, rnd, OFF[i], False)]
        for (kd, mk, c) in p["hi"]: a.append(hi_object("h%d_%d" % (i, len(a)), kd, mk, c, [], p, rr.random(), OFF[i], True))
        his.append(a); nhi += sum(len(o.data.polygons) for o in a)
    print("HI faces", nhi, "sec", round(time.time() - T0), flush=True)
    SC.render.engine = "CYCLES"; SC.cycles.device = "CPU"; SC.render.threads_mode = "FIXED"; SC.render.threads = int(OPT.get("threads", 8)); SC.view_settings.view_transform = "Raw"
    ml = bpy.data.materials.new("low"); ml.use_nodes = True; me.materials.clear(); me.materials.append(ml); node = ml.node_tree.nodes.new("ShaderNodeTexImage"); ml.node_tree.nodes.active = node
    mh = bpy.data.materials.new("hi"); mh.use_nodes = True; nt = mh.node_tree; N = nt.nodes.new
    outn = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL"); em = N("ShaderNodeEmission"); nt.links.new(em.outputs[0], outn.inputs[0])
    def at(nm): q = N("ShaderNodeAttribute"); q.attribute_name = nm; return q.outputs["Color"]
    ao = N("ShaderNodeAmbientOcclusion"); ao.samples = 8; ao.inputs["Distance"].default_value = 0.10
    th = N("ShaderNodeAmbientOcclusion"); th.samples = 6; th.inside = True; th.inputs["Distance"].default_value = 0.12
    geo = N("ShaderNodeNewGeometry"); mad = N("ShaderNodeVectorMath"); mad.operation = "MULTIPLY_ADD"; mad.inputs[1].default_value = (0.5,) * 3; mad.inputs[2].default_value = (0.5,) * 3; nt.links.new(geo.outputs["Normal"], mad.inputs[0])
    for a in his:
        for o in a: o.data.materials.clear(); o.data.materials.append(mh)
    bpy.ops.object.select_all(action="DESELECT")
    for a in his:
        for o in a: o.select_set(True)
    HI = his[0][0]; bpy.context.view_layer.objects.active = HI; bpy.ops.object.join(); his = [[HI]]  # 1 つにまとめる（光線の計算が部品の数だけふえない）
    print("JOINED", len(HI.data.polygons), round(time.time() - T0), flush=True)
    LOW.select_set(True); bpy.context.view_layer.objects.active = LOW
    b = SC.render.bake; b.use_selected_to_active = True; b.cage_extrusion = 0.08; b.max_ray_distance = 0.30; b.margin = max(4, RES // 128); b.margin_type = "EXTEND"
    s = SC.render.image_settings; s.file_format, s.color_mode, s.color_depth = "PNG", "RGB", "16"
    def run(kind, sock, smp, sel=True, link=None):
        im = bpy.data.images.new("b_" + kind, RES, RES, alpha=False, float_buffer=True, is_data=True); node.image = im; SC.cycles.samples = smp
        if sock is not None: nt.links.new(sock, em.inputs["Color"])
        bpy.ops.object.bake(type="NORMAL" if kind == "normal" else "EMIT", use_selected_to_active=sel)
        im.save_render(os.path.join(OUT, "haniwa_%s.png" % kind), scene=SC); bpy.data.images.remove(im); print("BAKED", kind, round(time.time() - T0), flush=True)
    run("normal", None, 4); run("id", at("ID"), 1); run("pos", at("POS"), 1); run("aux", at("AUX"), 2); run("wn", mad.outputs[0], 1)
    run("ao", ao.outputs["AO"], int(OPT.get("aos", 12))); run("thick", th.outputs["AO"], 6)
    for a in his:
        for o in a: d = o.data; bpy.data.objects.remove(o); bpy.data.meshes.remove(d)

# ---- 組み立てた形（左右をうつす・部品ごとの MeshPart） ----
def assembled(name, faces, mirror):
    bm = bmesh.new(); uvl = bm.loops.layers.uv.new("UVMap"); mp = {}; nrm = []
    for q in faces:
        o = OFF[piece[q.index]]; ls = list(q.loop_indices)
        if mirror: ls = ls[::-1]
        vs = []
        for l in ls:
            vi = me.loops[l].vertex_index
            if vi not in mp:
                c = me.vertices[vi].co - o; mp[vi] = bm.verts.new((-c.x, c.y, c.z) if mirror else c)
            vs.append(mp[vi])
        f = bm.faces.new(vs); f.smooth = True
        for lp_, l in zip(f.loops, ls): lp_[uvl].uv = uv[l]; n = me.corner_normals[l].vector; nrm.append((-n.x, n.y, n.z) if mirror else tuple(n))
    m = bpy.data.meshes.new(name); bm.to_mesh(m); bm.free(); m.normals_split_custom_set(nrm)
    ob = bpy.data.objects.new(name, m); SC.collection.objects.link(ob); return ob


parts = []
for ow in R15:
    fs = [q for q in me.polygons if PIECES[piece[q.index]]["owner"] == ow]
    a = assembled(ow + "__hero", fs, False)
    fm = [q for q in fs if PIECES[piece[q.index]]["mir"]]
    if ow in ("legL", "armL"): parts += [a, assembled(ow.replace("L", "R") + "__hero", fm, True)]
    elif fm:
        b_ = assembled("tmp", fm, True); bpy.ops.object.select_all(action="DESELECT"); a.select_set(True); b_.select_set(True); bpy.context.view_layer.objects.active = a; bpy.ops.object.join(); parts.append(a)
    else: parts.append(a)
if BAKE:  # 大きな AO: 組み立てた左の部品を焼く（右はじゃま者として置く）
    ma = bpy.data.materials.new("ao"); ma.use_nodes = True; q = ma.node_tree; e2 = q.nodes.new("ShaderNodeEmission"); a2 = q.nodes.new("ShaderNodeAmbientOcclusion"); a2.samples = 16; a2.inputs["Distance"].default_value = 0.6
    q.links.new(a2.outputs["AO"], e2.inputs["Color"]); q.links.new(e2.outputs[0], next(n for n in q.nodes if n.type == "OUTPUT_MATERIAL").inputs[0]); node = q.nodes.new("ShaderNodeTexImage"); q.nodes.active = node; LOW.hide_render = True
    for tag, base in (("bigao", True), ("bigao2", False)):  # 体だけ → かざり（体のかげを受ける）
        la = assembled("AO", [z for z in me.polygons if (PIECES[piece[z.index]]["owner"] in BASE) == base], False); la.data.materials.append(ma)
        for o in parts:
            nm = o.name.split("__")[0]; o.data.materials.clear(); o.data.materials.append(ma); o.hide_render = not (nm in ("legR", "armR") if base else nm in BASE + ["legR", "armR"])
        bpy.ops.object.select_all(action="DESELECT"); la.select_set(True); bpy.context.view_layer.objects.active = la
        run(tag, None, 12, sel=False); bpy.data.objects.remove(la)
    for o in parts: o.hide_render = False
bpy.data.objects.remove(LOW)
total = 0
for o in parts: o.data.calc_loop_triangles(); total += len(o.data.loop_triangles); o.data.materials.clear()
zs = [v.co.z for o in parts for v in o.data.vertices]
print("PARTS", len(parts), "TRIS", total, "H", round(min(zs), 3), round(max(zs), 3), "sec", round(time.time() - T0))
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "haniwa_low.blend"))
