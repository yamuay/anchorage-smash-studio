"""HERO-ROBOT（1/3）: ロボ「ナカマル」のハイポリとローポリを同じ表から作り、焼く。
使い方: blender -b --factory-startup --python hero_robot_geo.py -- <出力> [res=512] [vox=0.02] [bake=1]
・形の表（design）は今の town13_robot_kit.py と同じ大きさ・位置（オリジナルの形のまま）。ボルト・すじ・吸気口はハイポリだけに置き、ノーマルへ焼く
・ローポリとハイポリは同じ「欠け」（平面で切る）を持つので、輪郭が 1:1 で合う
・左右の部品は UV を共有する（画像のむだをへらす）。焼くのは左だけ
・焼くときは部品ごとにはなして置く（となりの部品に光線が当たらない）。大きな AO だけ、組み立てた形で焼く
座標はロボの体（x = 左が −・y = 上・z = うしろが +）で書き、Blender には (x, -z, y) で置く。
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
KIND = {"orange": 0, "charcoal": 1, "steel": 2, "cream": 3, "amber": 4, "rubber": 5, "eye": 6}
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


PIECES = []  # ローポリのある部品 { owner, kind, make, c, mir, bites, groove, hi:[(kind, make, c)] }


def part(owner, kind, make, c, mir=False, bites=0, bite=0.055, groove=(), worn=1.0):
    """mir = 左だけ書いて右は反対にうつす。bites = 角の大きな欠けの数。groove = すじ [(軸, 位置, 幅, 深さ)]（体の座標）"""
    PIECES.append(dict(owner=owner, kind=kind, make=make, c=Vector(c), mir=mir, bites=bites, bite=bite, groove=groove, worn=worn, hi=[]))


def det(kind, make, c):
    """ハイポリだけの細かい部品（前の part に焼きこむ）"""
    PIECES[-1]["hi"].append((kind, make, Vector(c)))


def bolt(x, y, z, axis="z", r=0.045):
    det("steel", cyl(r, 0.05, axis, bevel=0.01), (x, y, z));


def design():
    # ---- 頭 ----
    part("Head", "orange", ball(0.56, 0.5, 0.57, 24, 13), (0, 4.2, 0.03), groove=[("x", 0, 0.02, 0.014), ("z", 0.16, 0.02, 0.014)])
    for s in (-1, 1):
        for z in (0.06, 0.26): bolt(s * 0.10, 4.2 + 0.495, z, "y", 0.022)
    part("Head", "charcoal", rbox((0.8, 0.44, 0.22), 0.07, 2), (0, 4.02, -0.42), bites=1, bite=0.035)
    for s in (-1, 1):
        for k in range(3): det("rubber", rbox((0.15, 0.028, 0.05), 0.008), (s * 0.24, 3.925 - k * 0.05, -0.525))
        bolt(s * 0.34, 3.86, -0.53, "z", 0.022)
    part("Head", "steel", rbox((0.78, 0.2, 0.06), 0.02), (0, 4.08, -0.515))
    part("Head", "cream", rbox((0.52, 0.09, 0.12), 0.025), (0, 4.36, -0.485), bites=1, bite=0.025)
    part("Head", "cream", cyl(0.2, 0.16, "x", 20, bevel=0.025), (-0.57, 4.1, 0), mir=True)
    for k in range(6):
        a = k * math.pi / 3; bolt(-0.65, 4.1 + 0.145 * math.sin(a), 0.145 * math.cos(a), "x", 0.018)
    part("Head", "steel", cyl(0.1, 0.07, "x", 12, bevel=0.012), (-0.67, 4.1, 0), mir=True)
    det("amber", cyl(0.055, 0.05, "x", bevel=0.01), (-0.69, 4.1, 0))
    part("Head", "steel", cyl(0.032, 0.42, "y", 8), (0.24, 4.84, 0.06))
    for k in range(3): det("rubber", cyl(0.042, 0.03, "y", bevel=0.006), (0.24, 4.72 + k * 0.05, 0.06))
    part("Head", "amber", ball(0.08, seg=12, rings=7), (0.24, 5.07, 0.06))
    part("Head", "rubber", cyl(0.23, 0.3, "y", 16), (0, 3.7, 0), groove=[("y", 3.66, 0.03, 0.02), ("y", 3.74, 0.03, 0.02)])
    part("Head", "charcoal", rbox((0.5, 0.32, 0.1), 0.035), (0, 4.2, 0.55))
    for k in range(4): det("rubber", rbox((0.34, 0.026, 0.05), 0.008), (0, 4.29 - k * 0.06, 0.59))

    # ---- 上の体 ----
    part("UpperTorso", "orange", rbox((2.0, 1.12, 1.15), 0.15, 2, (1.0, 0.94)), (0, 3.07, 0), bites=5, bite=0.09,
         groove=[("x", -0.79, 0.026, 0.02), ("x", 0.79, 0.026, 0.02), ("y", 2.62, 0.026, 0.02), ("z", 0.2, 0.022, 0.016)])
    for s in (-1, 1):
        for y in (3.42, 2.74): bolt(s * 0.85, y, -0.585, "z", 0.034)
        for y in (2.9, 3.05, 3.2): bolt(s * 1.0, y, 0.34, "x", 0.03)
    for k in range(4): det("rubber", rbox((0.92, 0.045, 0.08), 0.015), (0, 2.89 - k * 0.075, -0.58))
    part("UpperTorso", "cream", rbox((1.5, 0.56, 0.18), 0.05), (0, 3.26, -0.6), bites=3, bite=0.05, groove=[("x", -0.45, 0.018, 0.012), ("x", 0.45, 0.018, 0.012)])
    for s in (-1, 1):
        for y in (3.06, 3.46): bolt(s * 0.67, y, -0.69, "z", 0.026)
        for k in range(3): det("charcoal", rbox((0.16, 0.022, 0.04), 0.006), (s * 0.57, 3.2 + k * 0.05, -0.685))
    part("UpperTorso", "steel", cyl(0.27, 0.09, "z", 24, bevel=0.022), (0, 3.24, -0.69))
    for k in range(8):
        a = k * math.pi / 4 + 0.39; bolt(0.238 * math.cos(a), 3.24 + 0.238 * math.sin(a), -0.735, "z", 0.016)
    part("UpperTorso", "charcoal", rbox((1.05, 0.2, 0.85), 0.05), (0, 3.66, 0), bites=1, bite=0.04, groove=[("y", 3.68, 0.022, 0.014)])
    part("UpperTorso", "charcoal", rbox((1.3, 0.95, 0.46), 0.09, 1, (0.94, 0.9)), (0, 3.12, 0.76), bites=3, bite=0.06, groove=[("x", 0.0, 0.022, 0.014), ("y", 3.3, 0.022, 0.014)])
    for s in (-1, 1):
        for k in range(5): det("rubber", rbox((0.36, 0.03, 0.05), 0.008), (s * 0.3, 3.2 - k * 0.06, 0.975))
        for y in (3.42, 2.76): bolt(s * 0.52, y, 0.975, "z", 0.028)
    part("UpperTorso", "steel", cyl(0.13, 0.5, "y", 14, r2=0.1), (-0.38, 2.72, 0.86), mir=True, groove=[("y", 2.62, 0.02, 0.012), ("y", 2.7, 0.02, 0.012), ("y", 2.78, 0.02, 0.012)])
    part("UpperTorso", "charcoal", cyl(0.18, 0.14, "y", 14, r2=0.15, bevel=0.018), (-0.38, 2.42, 0.86), mir=True)
    det("amber", cyl(0.1, 0.03, "y"), (-0.38, 2.352, 0.86))
    part("UpperTorso", "steel", rbox((0.06, 0.5, 0.06), 0.015), (-0.55, 3.25, 1.02), mir=True)
    part("UpperTorso", "steel", rbox((1.16, 0.06, 0.06), 0.015), (0, 3.5, 1.02))
    part("UpperTorso", "cream", rbox((0.18, 0.5, 0.5), 0.04), (-0.98, 3.05, 0), mir=True, bites=1, bite=0.035)
    for k in range(4): det("rubber", rbox((0.05, 0.03, 0.34), 0.008), (-1.065, 3.18 - k * 0.075, 0))

    # ---- こし ----
    part("LowerTorso", "charcoal", rbox((1.4, 0.56, 0.9), 0.09), (0, 2.25, 0), bites=2, bite=0.05)
    part("LowerTorso", "orange", rbox((1.52, 0.15, 0.98), 0.045), (0, 2.46, 0), bites=2, bite=0.04)
    part("LowerTorso", "cream", rbox((0.42, 0.26, 0.12), 0.035), (0, 2.27, -0.47), bites=1, bite=0.03)
    for s in (-1, 1): bolt(s * 0.12, 2.27, -0.53)
    part("LowerTorso", "orange", rbox((0.16, 0.6, 0.72), 0.045), (-0.8, 2.08, 0), mir=True, bites=2, bite=0.05, groove=[("y", 2.12, 0.02, 0.013)])
    for z in (-0.26, 0.26): bolt(-0.88, 1.9, z, "x", 0.03)
    det("cream", rbox((0.03, 0.08, 0.6), 0.01), (-0.88, 2.22, 0))
    part("LowerTorso", "orange", rbox((0.9, 0.5, 0.15), 0.045), (0, 2.08, 0.48), bites=2, bite=0.05, groove=[("x", 0, 0.02, 0.013)])
    for s in (-1, 1): bolt(s * 0.34, 1.92, 0.555, "z", 0.03)

    # ---- うで（左）----
    x = -1.3
    part("LeftUpperArm", "orange", ball(0.46, 0.42, 0.46, 18, 10), (-1.33, 3.38, 0), mir=True, groove=[("z", 0.0, 0.022, 0.014)])
    part("LeftUpperArm", "rubber", cyl(0.22, 0.6, "y", 14), (x, 2.98, 0), mir=True, groove=[("y", 2.8 + k * 0.07, 0.028, 0.018) for k in range(4)])
    part("LeftUpperArm", "orange", rbox((0.82, 0.18, 0.86), 0.06, 1, (0.94, 0.94)), (-1.36, 3.86, 0), mir=True, bites=4, bite=0.06, groove=[("x", -1.62, 0.02, 0.013)])
    for z in (-0.3, 0.3): bolt(-1.08, 3.95, z, "y", 0.03)
    part("LeftUpperArm", "cream", rbox((0.84, 0.07, 0.3), 0.02), (-1.36, 3.96, -0.1), mir=True, bites=1, bite=0.022)
    part("LeftUpperArm", "charcoal", rbox((0.13, 0.5, 0.88), 0.04), (-1.78, 3.5, 0), mir=True, bites=2, bite=0.05, groove=[("z", 0.12, 0.02, 0.013)])
    det("amber", cyl(0.06, 0.05, "x", bevel=0.012), (-1.855, 3.55, -0.2)); det("steel", cyl(0.085, 0.03, "x", bevel=0.008), (-1.848, 3.55, -0.2))
    for y in (3.33, 3.67): bolt(-1.845, y, 0.32, "x", 0.028)
    part("LeftLowerArm", "steel", cyl(0.2, 0.5, "x", 16, bevel=0.02), (x, 2.68, 0), mir=True)
    for s in (-1, 1): det("charcoal", cyl(0.09, 0.03, "x", bevel=0.01), (x + s * 0.25, 2.68, 0))
    part("LeftLowerArm", "charcoal", cyl(0.24, 0.32, "x", 16, bevel=0.02), (x, 2.68, 0), mir=True)
    part("LeftLowerArm", "orange", rbox((0.62, 0.72, 0.64), 0.11, 2, (0.9, 0.9)), (x, 2.3, 0), mir=True, bites=3, bite=0.07, groove=[("y", 2.3, 0.024, 0.016)])
    for k in range(3): det("rubber", rbox((0.4, 0.04, 0.05), 0.01), (x, 2.15 - k * 0.07, 0.31))
    for s in (-1, 1): bolt(x + s * 0.2, 2.46, -0.3, "z", 0.028)
    part("LeftLowerArm", "cream", rbox((0.13, 0.6, 0.52), 0.04), (-1.64, 2.32, 0), mir=True, bites=2, bite=0.045)
    for y in (2.1, 2.54):
        for z in (-0.19, 0.19): bolt(-1.705, y, z, "x", 0.024)
    part("LeftHand", "charcoal", rbox((0.54, 0.42, 0.54), 0.1, 1), (x, 1.75, 0.02), mir=True, bites=1, bite=0.04)
    part("LeftHand", "steel", rbox((0.58, 0.14, 0.2), 0.035), (x, 1.86, -0.24), mir=True, bites=1, bite=0.025)
    for k in range(4):
        part("LeftHand", "steel", rbox((0.118, 0.22, 0.16), 0.03), (x - 0.195 + k * 0.13, 1.64, -0.27), mir=True, groove=[("y", 1.65, 0.018, 0.012)])

    # ---- 足（左）----
    lx = -0.45
    part("LeftUpperLeg", "steel", ball(0.3, seg=14, rings=8), (lx, 1.95, 0), mir=True)
    part("LeftUpperLeg", "rubber", cyl(0.27, 0.78, "y", 14), (lx, 1.55, 0), mir=True, groove=[("y", 1.3 + k * 0.08, 0.03, 0.02) for k in range(6)])
    part("LeftUpperLeg", "orange", rbox((0.52, 0.5, 0.14), 0.04), (lx, 1.5, -0.3), mir=True, bites=2, bite=0.05)
    for s in (-1, 1): bolt(lx + s * 0.18, 1.66, -0.37, "z", 0.026)
    part("LeftLowerLeg", "steel", cyl(0.2, 0.64, "x", 16, bevel=0.02), (lx, 1.22, 0.02), mir=True)
    for s in (-1, 1): det("charcoal", cyl(0.1, 0.03, "x", bevel=0.01), (lx + s * 0.32, 1.22, 0.02))
    part("LeftLowerLeg", "orange", rbox((0.8, 0.84, 0.88), 0.13, 2, (0.86, 0.86)), (lx, 0.74, 0.02), mir=True, bites=4, bite=0.08, groove=[("y", 0.6, 0.024, 0.016), ("z", 0.2, 0.02, 0.014)])
    for y in (0.78, 0.46): bolt(lx - 0.21, y, -0.42, "z", 0.036)
    for y in (0.78, 0.46): bolt(lx + 0.21, y, -0.42, "z", 0.036)
    part("LeftLowerLeg", "cream", rbox((0.5, 0.36, 0.16), 0.045), (lx, 1.02, -0.42), mir=True, bites=2, bite=0.045)
    for s in (-1, 1): bolt(lx + s * 0.18, 1.13, -0.5, "z", 0.024)
    part("LeftLowerLeg", "charcoal", rbox((0.1, 0.4, 0.4), 0.025), (lx - 0.4, 0.72, 0.05), mir=True, bites=1, bite=0.03)
    for k in range(4): det("rubber", rbox((0.04, 0.03, 0.28), 0.008), (lx - 0.45, 0.83 - k * 0.075, 0.05))
    part("LeftLowerLeg", "steel", cyl(0.12, 0.22, "z", 14, r2=0.16, bevel=0.012), (lx, 0.62, 0.5), mir=True)
    det("amber", cyl(0.08, 0.03, "z"), (lx, 0.62, 0.61))
    part("LeftFoot", "charcoal", rbox((0.84, 0.3, 1.2), 0.07, 1, (0.88, 0.9)), (lx, 0.15, -0.12), mir=True, bites=3, bite=0.06)
    part("LeftFoot", "orange", rbox((0.88, 0.22, 0.36), 0.05, 1, (0.93, 0.85)), (lx, 0.115, -0.62), mir=True, bites=3, bite=0.055, groove=[("x", lx, 0.02, 0.013)])
    for s in (-1, 1): bolt(lx + s * 0.25, 0.2, -0.76, "z", 0.026)
    part("LeftFoot", "steel", ball(0.2, seg=12, rings=7), (lx, 0.32, 0), mir=True)
    part("LeftFoot", "orange", rbox((0.72, 0.24, 0.32), 0.05), (lx, 0.16, 0.42), mir=True, bites=2, bite=0.045)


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
    open(os.path.join(OUT, "robot_height_16bit.png"), "wb").write(b"\x89PNG\r\n\x1a\n" + ch(b"IHDR", struct.pack(">IIBBBBB", n, n, 16, 0, 0, 0, 0)) + ch(b"IDAT", zlib.compress(raw, 6)) + ch(b"IEND", b""))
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


def hi_object(name, kind, make, c, bites, groove, rnd, worn, offset, small):
    """1 つの部品のハイポリ。面を細かくしてから、すじ・欠け・16 bit の高さで押し出す"""
    bm = bmesh.new(); make(bm, True); cut(bm, bites)
    ext = [max(v.co[k] for v in bm.verts) - min(v.co[k] for v in bm.verts) for k in range(3)]
    me = bpy.data.meshes.new(name); bmesh.ops.triangulate(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(name, me); SC.collection.objects.link(ob)
    vox = max(0.004, min(VOX, min(ext) / 7, (sum(ext) / 3) / 8))
    m = ob.modifiers.new("r", "REMESH"); m.mode = "VOXEL"; m.voxel_size = vox
    dg = bpy.context.evaluated_depsgraph_get(); me2 = bpy.data.meshes.new_from_object(ob.evaluated_get(dg)); ob.modifiers.clear(); ob.data = me2; bpy.data.meshes.remove(me)
    v, n, e = mesh_np(me2); deg = np.maximum(np.bincount(e.ravel(), minlength=len(v)), 1)
    v = smooth(e, deg, v, 1)
    k = max(2, int(round((0.022 / vox) ** 2 * 2)))
    cur = ((v - smooth(e, deg, v, min(k, 40))) * n).sum(1) / 0.0045  # ＋ = とがった角
    w = v + np.array(c, np.float32); chip = np.zeros(len(v), np.float32); gro = np.zeros(len(v), np.float32); dep = np.zeros(len(v), np.float32)
    for ax, at, wd, dp in groove:
        g = 1 - st(np.abs(w[:, "xyz".index(ax)] - at), wd * 0.45, wd * 0.8); g = g * st(np.abs(n[:, "xyz".index(ax)]), 0.9, 0.6); gro = np.maximum(gro, g); dep -= g * dp
    if kind not in ("amber", "rubber", "eye"):
        area = fbm(w, 1.5, 2, 21)  # よく当たる所とそうでない所
        a = 0.8 * fbm(w, 6, 2, 1) + 0.45 * noise3(w, 22, 5) + 0.25 * noise3(w, 60, 7) + 0.45 * area; edge = st(cur, 0.10, 0.55)
        chip = st(a, 0.24 - 0.12 * worn, 0.32 - 0.12 * worn) * edge * (0.3 if kind == "steel" else 1.0) * (0 if small else 1)
        spot = st(0.75 * noise3(w, 9, 8) + 0.45 * noise3(w, 28, 9) + 0.25 * noise3(w, 75, 10) + 0.7 * area, 0.86, 0.90) * (0 if small else 1)  # 平らな所の傷（かたまって出る）
        chip = np.maximum(chip, spot)
        dep -= chip * (0.011 + 0.007 * noise3(w, 40, 3)) + st(-fbm(w, 2.2, 2, 6), 0.42, 0.8) * 0.010 * (0 if small else 1)
    dep += tri_sample(w, n) * (0.006 if not small else 0.002)
    v2 = v + n * dep[:, None]
    if groove or not small: v2 = v2 + 0.0
    al = (v2 + np.array(c, np.float32))
    pos = np.clip((al - POSMIN) * POSSCALE, 0, 1)
    P = Matrix.Translation(Vector(offset)) @ CONV
    o = np.array(P, np.float32); out = al @ o[:3, :3].T + o[:3, 3]
    me2.vertices.foreach_set("co", out.ravel())
    def attr(nm, col):
        q = np.ones((len(v), 4), np.float32); q[:, :col.shape[1]] = col; me2.color_attributes.new(nm, "FLOAT_COLOR", "POINT").data.foreach_set("color", q.ravel())
    attr("ID", np.stack([np.full(len(v), (KIND[kind] + 0.5) / 8), np.full(len(v), rnd), chip], 1)); attr("POS", pos)
    attr("AUX", np.stack([np.clip(cur * 0.25 + 0.5, 0, 1), gro, np.clip(dep * 20 + 0.5, 0, 1)], 1))
    me2.polygons.foreach_set("use_smooth", np.ones(len(me2.polygons), bool)); me2.update()
    return ob


# ------------------------------------------------ ローポリ ------------------------------------------------
R15 = ["Head", "UpperTorso", "LowerTorso", "LeftUpperArm", "LeftLowerArm", "LeftHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot"]
low = bmesh.new(); lp = low.faces.layers.int.new("piece")
OFF, his, nhi = [], [], 0
for i, p in enumerate(PIECES):
    bm = bmesh.new(); p["make"](bm, False); p["cuts"] = bites_of(i, p, bm); cut(bm, p["cuts"]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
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
        rnd = rr.random(); a = [hi_object("h%d" % i, p["kind"], p["make"], p["c"], p["cuts"], p["groove"], rnd, p["worn"], OFF[i], False)]
        for (kd, mk, c) in p["hi"]: a.append(hi_object("h%d_%d" % (i, len(a)), kd, mk, c, [], (), rr.random(), 0.6, OFF[i], True))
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
    b = SC.render.bake; b.use_selected_to_active = True; b.cage_extrusion = 0.07; b.max_ray_distance = 0.16; b.margin = max(4, RES // 128); b.margin_type = "EXTEND"
    s = SC.render.image_settings; s.file_format, s.color_mode, s.color_depth = "PNG", "RGB", "16"
    def run(kind, sock, smp, sel=True, link=None):
        im = bpy.data.images.new("b_" + kind, RES, RES, alpha=False, float_buffer=True, is_data=True); node.image = im; SC.cycles.samples = smp
        if sock is not None: nt.links.new(sock, em.inputs["Color"])
        bpy.ops.object.bake(type="NORMAL" if kind == "normal" else "EMIT", use_selected_to_active=sel)
        im.save_render(os.path.join(OUT, "robot_%s.png" % kind), scene=SC); bpy.data.images.remove(im); print("BAKED", kind, round(time.time() - T0), flush=True)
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
    if ow.startswith("Left"): parts += [a, assembled(ow.replace("Left", "Right") + "__hero", fm, True)]
    elif fm:
        b_ = assembled("tmp", fm, True); bpy.ops.object.select_all(action="DESELECT"); a.select_set(True); b_.select_set(True); bpy.context.view_layer.objects.active = a; bpy.ops.object.join(); parts.append(a)
    else: parts.append(a)
for ow, mk, c in (("Head", rbox((0.68, 0.13, 0.08), 0.03), (0, 4.08, -0.54)), ("UpperTorso", cyl(0.2, 0.1, "z", 32, bevel=0.02), (0, 3.24, -0.72))):
    bm = bmesh.new(); mk(bm, False); bmesh.ops.transform(bm, matrix=CONV @ Matrix.Translation(Vector(c)), verts=bm.verts); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    m = bpy.data.meshes.new(ow + "__eye"); bm.to_mesh(m); bm.free(); m.uv_layers.new(name="UVMap"); o = bpy.data.objects.new(ow + "__eye", m); SC.collection.objects.link(o); parts.append(o)

if BAKE:  # 大きな AO: 組み立てた左の部品を焼く（右はじゃま者として置く）
    la = assembled("AO", list(me.polygons), False); la.data.materials.append(ml)
    for o in parts:
        o.data.materials.clear(); o.data.materials.append(mh)
        o.hide_render = not (o.name.startswith("Right"))
    ma = bpy.data.materials.new("ao"); ma.use_nodes = True; q = ma.node_tree; e2 = q.nodes.new("ShaderNodeEmission"); a2 = q.nodes.new("ShaderNodeAmbientOcclusion"); a2.samples = 16; a2.inputs["Distance"].default_value = 0.45
    q.links.new(a2.outputs["AO"], e2.inputs["Color"]); q.links.new(e2.outputs[0], next(n for n in q.nodes if n.type == "OUTPUT_MATERIAL").inputs[0]); node = q.nodes.new("ShaderNodeTexImage"); q.nodes.active = node
    la.data.materials.clear(); la.data.materials.append(ma); LOW.hide_render = True
    bpy.ops.object.select_all(action="DESELECT"); la.select_set(True); bpy.context.view_layer.objects.active = la
    run("bigao", None, 12, sel=False); bpy.data.objects.remove(la)
    for o in parts: o.hide_render = False
bpy.data.objects.remove(LOW)
total = 0
for o in parts: o.data.calc_loop_triangles(); total += len(o.data.loop_triangles); o.data.materials.clear()
zs = [v.co.z for o in parts for v in o.data.vertices]
print("PARTS", len(parts), "TRIS", total, "H", round(min(zs), 3), round(max(zs), 3), "sec", round(time.time() - T0))
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "robot_low.blend"))
