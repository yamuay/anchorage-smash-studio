"""GYM-REAL-001: ジムの用具と設備を、実物らしい形と質感にする（メッシュと画像をこのスクリプトで 0 から作る）。

オーナー 2026-12-04「ジム内の用具や設備のクオリティが低いので実物のようにブラッシュアップしてください。」

作る物（ロゴ・文字・実在の商品の写しなし。寸法は今のプロップと図面に合わせた）:
- サンドバッグ: 長いムエタイ用の革のバッグ（縦の縫い目・上下の補強・打つ所のすれ）、上のベルト 4 本、D リング、
  輪の 1 つずつが見える鎖 4 本、より戻し（スイベル）、上の短い鎖とフック。鎖の上の端は今と同じ 2.55m
- サンドバッグのフレーム: 角パイプの H 形（柱・はり・足・ななめの支え・三角の補強板・足の板とボルト・吊るす目玉）。
  図面の大きさ（柱から柱 3.63m）で作る（Roblox 側で伸ばさない）
- リング: 丸いコーナーポスト（上のふた・下のつば）、コーナーパッド（たての長いクッション）、ロープ 3 段（テープを巻いた質感）、
  ロープをたばねるベルト。マット・台座・ふちは今のまま（試合の床と当たりを変えない）
- ロッカー: 扉ごとの箱（当たりは今と同じ大きさ）＋ガラリ（すき間）・取っ手のくぼみの画像、取っ手と番号札の金具
- ベンチ: 木の板 3 枚と、鉄の脚
- テレビ: うすいふち・画面・壁の金具
- 小物（ReplicatedStorage.Assets.GymKit）: キックミット（タイパッド）、パンチングミット、すね当て、ダンベル、
  丸いす、観葉植物、サボテン、壁の扇風機、壁の時計、ラウンドタイマー、給水機
  （棚のグローブは、装備のグローブ（Assets.Gear）を小さくして使う）

使い方（pip の bpy 5.3 か Blender 4.x/5.x）:
    python -c "import runpy, sys; sys.argv=['x','--']; runpy.run_path('assets/blender/gym_kit.py', run_name='__main__')"
    --preview をつけると見本の絵（Cycles・CPU）も描く。出力フォルダを書くと、そこへ全部書く
出力:
    meshes/gym/gym_kit.fbx     メッシュ全部（名前 = <組>__<部品>。組は TEMPLATES）。原点 = 各組の底の中心（ジムの床）
    meshes/gym/gym_kit.json    部品ごとの三角形・Roblox での中心と大きさ（studs）・SHA-256・画像の一覧
    textures/gym/kit/*.png     512×512。<質感>_color / _normal / _rough
    textures/gym/kit/preview_*.png  見本の絵（--preview のとき）
向き: Blender の (x, y, z) = Roblox の (x, z, -y)（装備のメッシュで確かめた向き）。設計の向き: +x = 東、-y = 南（Roblox +Z）、+z = 上。
単位: m（書き出しで 1/28 = studs × 0.01）。
"""
import hashlib
import json
import math
import os
import sys

import bpy  # bmesh・numpy より先に（pip の bpy）
import bmesh
import numpy as np
from mathutils import Matrix, Vector
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PREVIEW = "--preview" in ARGS
ARGS = [a for a in ARGS if not a.startswith("--")]
if ARGS:
    MESH_OUT = TEX_OUT = os.path.abspath(ARGS[0])
else:
    MESH_OUT = os.path.normpath(os.path.join(HERE, "..", "meshes", "gym"))
    TEX_OUT = os.path.normpath(os.path.join(HERE, "..", "textures", "gym", "kit"))
os.makedirs(MESH_OUT, exist_ok=True)
os.makedirs(TEX_OUT, exist_ok=True)

MPS = 0.28  # 1 stud = 0.28 m
TAU = 2 * math.pi
RES = 512
SS = 2
rng = np.random.default_rng(20261204)

# 組（Roblox の見本の名前）→ 何に使うか。GymProps の組は ReplicatedStorage.Assets.GymProps の同じ名前を置きかえる・足す
TEMPLATES = {
    "sandbag": "GymProps（全部を置きかえる）",
    "sandbag_frame": "GymProps（全部を置きかえる・図面の大きさ）",
    "ring": "GymProps（ポスト・パッド・ロープだけ置きかえる。マット・台座・ふちは今のまま）",
    "locker_block": "GymProps（全部を置きかえる）",
    "bench": "GymProps（全部を置きかえる）",
    "monitor": "GymProps（全部を置きかえる）",
    "ThaiPad": "GymKit", "FocusMitt": "GymKit", "ShinGuard": "GymKit", "Dumbbell": "GymKit",
    "Stool": "GymKit", "Plant": "GymKit", "Cactus": "GymKit", "WallFan": "GymKit",
    "Clock": "GymKit", "Timer": "GymKit", "WaterServer": "GymKit",
}


# ============================================================================
# 形の道具（bmesh に足していく）
# ============================================================================
def rot_to(direction):
    """Z 軸を direction へ向ける回転"""
    d = Vector(direction).normalized()
    return d.to_track_quat("Z", "Y").to_matrix().to_4x4()


def add_cube(bm, center, size, bevel=0.0, seg=2, rot=None):
    m = Matrix.Translation(center) @ (rot or Matrix.Identity(4)) @ Matrix.Diagonal((size[0], size[1], size[2], 1))
    verts = bmesh.ops.create_cube(bm, size=1.0, matrix=m)["verts"]
    if bevel > 0:
        edges = list({e for v in verts for e in v.link_edges})
        bmesh.ops.bevel(bm, geom=edges, offset=bevel, offset_type="OFFSET", segments=seg, profile=0.5,
                        affect="EDGES", clamp_overlap=True)
    return verts


def add_cyl(bm, p0, p1, r, seg=16, r1=None, cap=True):
    p0, p1 = Vector(p0), Vector(p1)
    L = (p1 - p0).length
    m = Matrix.Translation((p0 + p1) / 2) @ rot_to(p1 - p0)
    return bmesh.ops.create_cone(bm, cap_ends=cap, cap_tris=False, segments=seg, radius1=r,
                                 radius2=(r if r1 is None else r1), depth=L, matrix=m)["verts"]


def add_sphere(bm, center, radii, useg=16, vseg=10):
    m = Matrix.Translation(center) @ Matrix.Diagonal((radii[0], radii[1], radii[2], 1))
    return bmesh.ops.create_uvsphere(bm, u_segments=useg, v_segments=vseg, radius=1.0, matrix=m)["verts"]


def add_loft(bm, rings, cap0=True, cap1=True, closed=True):
    """rings = [[Vector, ...], ...]（同じ数の点）。closed = 輪（最後と最初をつなぐ）"""
    vs = [[bm.verts.new(p) for p in ring] for ring in rings]
    n = len(rings[0])
    m = n if closed else n - 1
    for a, b in zip(vs[:-1], vs[1:]):
        for i in range(m):
            j = (i + 1) % n
            bm.faces.new((a[i], a[j], b[j], b[i]))
    if cap0 and closed:
        bm.faces.new(list(reversed(vs[0])))
    if cap1 and closed:
        bm.faces.new(vs[-1])
    return vs


def add_tube(bm, path, r, seg=10, closed_path=False, caps=True):
    """path に沿った丸い管（path は Vector の列）"""
    rings = []
    N = len(path)
    for k in range(N):
        if closed_path:
            t = (path[(k + 1) % N] - path[(k - 1) % N])
        else:
            t = path[min(k + 1, N - 1)] - path[max(k - 1, 0)]
        t.normalize()
        ref = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
        a = t.cross(ref).normalized()
        b = t.cross(a).normalized()
        rings.append([path[k] + (a * math.cos(TAU * i / seg) + b * math.sin(TAU * i / seg)) * r for i in range(seg)])
    if closed_path:
        rings.append(rings[0])
        vs = [[bm.verts.new(p) for p in ring] for ring in rings[:-1]]
        vs.append(vs[0])
        for a, b in zip(vs[:-1], vs[1:]):
            for i in range(seg):
                j = (i + 1) % seg
                bm.faces.new((a[i], a[j], b[j], b[i]))
        return
    add_loft(bm, rings, caps, caps)


def add_torus(bm, center, R, r, normal, seg=16, tseg=6, stretch=0.0):
    """輪（stretch > 0 なら、まん中をのばした鎖の輪＝長円）。normal = 輪の面の向き"""
    n = Vector(normal).normalized()
    ref = Vector((0, 0, 1)) if abs(n.z) < 0.9 else Vector((1, 0, 0))
    a = n.cross(ref).normalized()
    b = n.cross(a).normalized()
    path = []
    for i in range(seg):
        t = TAU * i / seg
        x, y = math.cos(t) * R, math.sin(t) * R
        x += math.copysign(stretch / 2, x) if abs(math.cos(t)) > 1e-6 else 0
        path.append(Vector(center) + a * x + b * y)
    add_tube(bm, path, r, tseg, closed_path=True)


def lathe(bm, profile, seg=24, center=(0, 0, 0)):
    """profile = [(半径, 高さ), ...]（下から上）。半径 0 の点はふたの中心"""
    c = Vector(center)
    rings = []
    for (r, z) in profile:
        rings.append([c + Vector((math.cos(TAU * i / seg) * max(r, 1e-4), math.sin(TAU * i / seg) * max(r, 1e-4), z))
                      for i in range(seg)])
    add_loft(bm, rings, True, True)


def rounded_rect_ring(w, d, r, z, n=4, center=(0, 0)):
    """角の丸い長方形の輪（xy）"""
    pts = []
    cx, cy = center
    hw, hd = w / 2 - r, d / 2 - r
    for (sx, sy, a0) in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        for k in range(n + 1):
            a = math.radians(a0 + 90 * k / n)
            pts.append(Vector((cx + sx * hw + math.cos(a) * r, cy + sy * hd + math.sin(a) * r, z)))
    return pts


# ============================================================================
# UV と仕上げ
# ============================================================================
def uv_project(me, fn):
    uv = me.uv_layers.new(name="UVMap") if not me.uv_layers else me.uv_layers[0]
    for poly in me.polygons:
        n = poly.normal
        c = poly.center
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            uv.data[li].uv = fn(co, n, c)


def uv_box(scale, origin=(0, 0, 0)):
    """面の向きごとにまっすぐ投げる。scale = 画像 1 枚ぶんの大きさ（m）"""
    o = Vector(origin)

    def fn(co, n, c):
        p = co - o
        ax = max(range(3), key=lambda i: abs(n[i]))
        if ax == 2:
            u, v = p.x, p.y
        elif ax == 0:
            u, v = p.y, p.z
        else:
            u, v = p.x, p.z
        return (u / scale, v / scale)
    return fn


def uv_cyl(axis_center, z0, z1, around=1.0, cap_scale=None, v_range=(0.0, 1.0)):
    """たての軸のまわり（u = 角度・v = 高さ）。上下の面（ふた）は cap_scale でまっすぐ投げる"""
    cx, cy = axis_center
    va, vb = v_range

    def fn(co, n, c):
        if cap_scale and abs(n.z) > 0.8:
            # ふた: 画像の下のはしの無地の帯（v_img 0.96〜1.0）の、縫い目のない所へ小さく投げる
            return (0.125 + (co.x - cx) * cap_scale, 0.02 + (co.y - cy) * cap_scale * 0.1)
        ca = math.atan2(c.y - cy, c.x - cx)
        a = math.atan2(co.y - cy, co.x - cx)
        while a - ca > math.pi:
            a -= TAU
        while a - ca < -math.pi:
            a += TAU
        t = (co.z - z0) / max(1e-9, z1 - z0)
        # 画像の上（v_img 0）= 上の端。UV の v は下から
        return ((a / TAU + 0.5) * around, 1.0 - (va + (1 - t) * (vb - va)))
    return fn


def uv_along(axis, around_scale, along_scale):
    """横向きの管（ロープ）: u = まわり、v = 長さ方向（m / along_scale）"""
    def fn(co, n, c):
        if axis == "x":
            a = math.atan2(n.z, n.y)
            return ((a / TAU + 0.5) * around_scale, co.x / along_scale)
        a = math.atan2(n.z, n.x)
        return ((a / TAU + 0.5) * around_scale, co.y / along_scale)
    return fn


OBJECTS = {}  # FBX の名前 → object
PARTS = {}  # FBX の名前 → {"template", "part", "surface"}


def finish(template, part, bm, uvfn=None, smooth=0.6, surface=None):
    """bmesh を object にする（面の向きをそろえ、三角に分け、UV を付け、なめらかさを決める）"""
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.triangulate(bm, faces=bm.faces, quad_method="BEAUTY", ngon_method="EAR_CLIP")
    name = "%s__%s" % (template, part)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    if uvfn:
        uv_project(me, uvfn)
    else:
        uv_project(me, uv_box(1.0))
    for p in me.polygons:
        p.use_smooth = True
    try:
        me.set_sharp_from_angle(angle=smooth)
    except Exception:
        pass
    me.validate()
    me.update()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    OBJECTS[name] = ob
    PARTS[name] = {"template": template, "part": part, "surface": surface}
    return ob


# ============================================================================
# サンドバッグ（原点 = 床の中心・鎖の上の端 2.55m）
# ============================================================================
BAG = {"z0": 0.40, "z1": 1.90, "r": 0.175}
CHAIN_TOP = 2.55


def bag_radius(z):
    z0, z1, r = BAG["z0"], BAG["z1"], BAG["r"]
    t = (z - z0) / (z1 - z0)
    r = r * (1 + 0.035 * math.sin(math.pi * min(1, max(0, (t - 0.05) / 0.9))) - 0.015 * t)  # 中が少しふくらみ、上へ少し細い（中身が下にたまる）
    # 上下のふちを丸める
    e0 = min(1.0, (z - z0) / 0.05)
    e1 = min(1.0, (z1 - z) / 0.035)
    k0 = math.sqrt(max(0.0, 1 - (1 - e0) ** 2))
    k1 = math.sqrt(max(0.0, 1 - (1 - e1) ** 2))
    return r * (0.78 + 0.22 * k0) * (0.86 + 0.14 * k1)


def build_sandbag():
    T = "sandbag"
    z0, z1 = BAG["z0"], BAG["z1"]
    seg = 32
    zs = [z0, z0 + 0.004, z0 + 0.012, z0 + 0.025, z0 + 0.045, z0 + 0.07]
    zs += [z0 + 0.07 + (z1 - 0.06 - z0 - 0.07) * k / 14 for k in range(1, 15)]
    zs += [z1 - 0.035, z1 - 0.018, z1 - 0.007, z1]
    bm = bmesh.new()
    rings = []
    for z in zs:
        r = bag_radius(z)
        rings.append([Vector((math.cos(TAU * i / seg) * r, math.sin(TAU * i / seg) * r, z)) for i in range(seg)])
    add_loft(bm, rings, True, True)
    finish(T, "Bag", bm, uv_cyl((0, 0), z0, z1, cap_scale=0.3, v_range=(0.03, 0.93)), smooth=1.2, surface="bag")

    # 上のベルト 4 本（ふちから D リングへ）と、上のふちを巻く帯
    bm = bmesh.new()
    belt = []
    for k in range(seg):
        a = TAU * k / seg
        belt.append((a, bag_radius(z1 - 0.07)))
    rings = []
    for (dz, dr) in ((-0.10, 0.0005), (-0.10, 0.0055), (-0.04, 0.0055), (-0.04, 0.0005), (-0.10, 0.0005)):
        z = z1 + dz
        rr = bag_radius(z1 - 0.07)
        rings.append([Vector((math.cos(a) * (rr + dr), math.sin(a) * (rr + dr), z)) for (a, _) in belt])
    rings[-1] = rings[0]
    vs = [[bm.verts.new(p) for p in ring] for ring in rings[:-1]]
    vs.append(vs[0])
    for a1, b1 in zip(vs[:-1], vs[1:]):
        for i in range(seg):
            j = (i + 1) % seg
            bm.faces.new((a1[i], a1[j], b1[j], b1[i]))
    for k in range(4):
        a = math.radians(45 + 90 * k)
        d = Vector((math.cos(a), math.sin(a), 0))
        side = Vector((-d.y, d.x, 0))
        p_low = d * (bag_radius(z1 - 0.04) + 0.006) + Vector((0, 0, z1 - 0.10))
        p_top = d * 0.115 + Vector((0, 0, z1 + 0.10))
        L = (p_top - p_low).length
        up = (p_top - p_low).normalized()
        m = Matrix((side, up.cross(side).normalized(), up)).transposed().to_4x4()
        add_cube(bm, (p_low + p_top) / 2, (0.038, 0.005, L), rot=m)
    finish(T, "Bag_Straps", bm, uv_box(0.12), smooth=0.4, surface="webbing")

    # 金具: D リング・鎖 4 本・より戻し・上の鎖・フック
    bm = bmesh.new()
    swivel = Vector((0, 0, 2.30))
    for k in range(4):
        a = math.radians(45 + 90 * k)
        d = Vector((math.cos(a), math.sin(a), 0))
        ring_c = d * 0.112 + Vector((0, 0, z1 + 0.125))
        add_torus(bm, ring_c, 0.020, 0.0045, Vector((-d.y, d.x, 0)), seg=12, tseg=5)
        # 鎖: D リングの上からより戻しの下へ
        p0 = ring_c + Vector((0, 0, 0.02))
        p1 = swivel + d * 0.012 - Vector((0, 0, 0.012))
        L = (p1 - p0).length
        pitch = 0.047
        n = max(2, int(round(L / pitch)))
        u = (p1 - p0).normalized()
        for j in range(n):
            c = p0 + u * (L * (j + 0.5) / n)
            side = u.cross(Vector((0, 0, 1)))
            if side.length < 1e-6:
                side = Vector((1, 0, 0))
            side.normalize()
            nrm = side if j % 2 == 0 else u.cross(side).normalized()
            chain_link(bm, c, u, nrm)
    # より戻し（スイベル）
    add_cyl(bm, swivel + Vector((0, 0, -0.012)), swivel + Vector((0, 0, 0.035)), 0.012, seg=10)
    add_torus(bm, swivel + Vector((0, 0, -0.012)), 0.016, 0.004, (0, 0, 1), seg=12, tseg=5)
    # 上の鎖 → フック（2.55m）
    top0 = swivel + Vector((0, 0, 0.045))
    top1 = Vector((0, 0, CHAIN_TOP - 0.035))
    L = (top1 - top0).length
    n = max(2, int(round(L / 0.047)))
    for j in range(n):
        c = top0 + Vector((0, 0, L * (j + 0.5) / n))
        chain_link(bm, c, Vector((0, 0, 1)), Vector((1, 0, 0)) if j % 2 == 0 else Vector((0, 1, 0)))
    # S フック（上の目玉にかかる）
    hook = [Vector((0.0, 0, CHAIN_TOP - 0.035))]
    for i in range(13):
        t = math.pi * i / 12
        hook.append(Vector((0.012 - math.cos(t) * 0.012, 0, CHAIN_TOP - 0.035 + 0.003 + math.sin(t) * 0.012 + 0.012 * i / 12)))
    add_tube(bm, hook, 0.004, 6)
    finish(T, "Chain", bm, uv_box(0.1), smooth=1.0)


def chain_link(bm, center, along, normal):
    """長円の鎖の輪（長い向き = along・輪の面の向き = normal）"""
    a = along.normalized()
    n = normal.normalized()
    b = n.cross(a).normalized()
    R, straight, r = 0.012, 0.026, 0.0045
    path = []
    seg = 12
    for i in range(seg):
        t = TAU * i / seg
        x, y = math.cos(t) * R, math.sin(t) * R
        y += math.copysign(straight / 2, y) if abs(math.sin(t)) > 1e-6 else 0
        path.append(center + b * x + a * y)
    add_tube(bm, path, r, 5, closed_path=True)


# ============================================================================
# サンドバッグのフレーム（原点 = 床の中心・柱は ±1.815m（3.63m / 2）・はりは x の向き）
# ============================================================================
FRAME = {"post_x": 1.815, "top": 2.60, "beam_h": 0.10, "tube": 0.08, "foot": 0.55, "hang_x": 0.946}


def build_frame():
    T = "sandbag_frame"
    F = FRAME
    t = F["tube"]
    for i, sx in enumerate((1, -1)):
        bm = bmesh.new()
        add_cube(bm, (sx * F["post_x"], 0, F["top"] / 2), (t, t, F["top"]), bevel=0.006, seg=2)
        finish(T, "Frame_Post_%d" % i, bm, uv_box(0.6), smooth=0.9, surface="steel")
    bm = bmesh.new()
    # はり（上）
    beam_len = 2 * F["post_x"] + t + 0.06
    add_cube(bm, (0, 0, F["top"] + F["beam_h"] / 2), (beam_len, 0.06, F["beam_h"]), bevel=0.006)
    for sx in (1, -1):
        x = sx * F["post_x"]
        # 足（前後）
        add_cube(bm, (x, 0, t / 2), (t, 2 * F["foot"], t), bevel=0.006)
        # ななめの支え（柱から足の先へ）
        for sy in (1, -1):
            p0 = Vector((x, 0, 0.62))
            p1 = Vector((x, sy * (F["foot"] - 0.10), t))
            d = p1 - p0
            m = rot_to(d)
            add_cube(bm, (p0 + p1) / 2, (0.05, 0.05, d.length - 0.02), bevel=0.004, rot=m)
    finish(T, "Frame_Rest", bm, uv_box(0.6), smooth=0.9, surface="steel")

    bm = bmesh.new()
    for sx in (1, -1):
        x = sx * F["post_x"]
        # 三角の補強板（柱とはりの角・前後の面）
        for sy in (1, -1):
            y = sy * (0.03 + 0.004)
            tri = [Vector((x - sx * 0.04, y, F["top"])), Vector((x - sx * 0.30, y, F["top"])), Vector((x - sx * 0.04, y, F["top"] - 0.26))]
            thick = Vector((0, sy * 0.008, 0))
            rings = [[p for p in tri], [p + thick for p in tri]]
            add_loft(bm, rings, True, True)
            add_cyl(bm, (x - sx * 0.10, y, F["top"] - 0.06), (x - sx * 0.10, y + sy * 0.014, F["top"] - 0.06), 0.009, seg=6)
        # 足の板とボルト（足の両はし）
        for sy in (1, -1):
            y = sy * (F["foot"] - 0.07)
            add_cube(bm, (x, y, 0.005), (0.16, 0.14, 0.01), bevel=0.002, seg=1)
            for bx in (-0.055, 0.055):
                for by in (-0.045, 0.045):
                    add_cyl(bm, (x + bx, y + by, 0.01), (x + bx, y + by, 0.022), 0.008, seg=6)
            # 足のはしのふた（黒い樹脂）
            add_cube(bm, (x, sy * (F["foot"] + 0.004), t / 2), (t - 0.004, 0.008, t - 0.004), bevel=0.002, seg=1)
        # 柱の上のふた
        add_cube(bm, (x, 0, F["top"] + F["beam_h"] + 0.004), (t + 0.01, 0.07, 0.008), bevel=0.002, seg=1)
    # 吊るす目玉（はりの下・バッグの真上）
    for sx in (1, -1):
        x = sx * F["hang_x"]
        add_cube(bm, (x, 0, F["top"] - 0.006), (0.10, 0.07, 0.012), bevel=0.002, seg=1)
        add_torus(bm, Vector((x, 0, CHAIN_TOP + 0.012 + 0.016)), 0.016, 0.005, (0, 1, 0), seg=12, tseg=5)
        add_cyl(bm, (x, 0, CHAIN_TOP + 0.04), (x, 0, F["top"] - 0.012), 0.006, seg=8)
    finish(T, "Frame_Plates", bm, uv_box(0.6), smooth=0.9, surface="steel")


# ============================================================================
# リング（ポスト・パッド・ロープ・ベルト）。ここだけ「伸ばす前」の座標（ゲームでは水平に 1/√2 倍される・GymPlan.PROPS）。
# 部品は、1m より長い辺が 1 方向だけになるように分ける（ポストとパッドは動くだけで形は変わらない・ロープは長さだけ変わる）
# ============================================================================
RING = {"post": 3.062, "rope_z": (0.82, 1.13, 1.45), "rope_r": 0.022, "rope_end": 2.86, "spacer_x": 1.02}
CORNERS = {"NE": (1, 1), "NW": (-1, 1), "SE": (1, -1), "SW": (-1, -1)}  # 設計の向き: +x = 東・+y = 北
PAD_COLORS = {"NW": "Red", "SE": "Blue", "NE": "White_1", "SW": "White_2"}  # 赤 = 北西・青 = 南東（ring_v2 の名前どおり）


def build_ring():
    T = "ring"
    R = RING
    for cn, (sx, sy) in CORNERS.items():
        x, y = sx * R["post"], sy * R["post"]
        bm = bmesh.new()
        lathe(bm, [(0.0, 0.47), (0.095, 0.47), (0.095, 0.485), (0.07, 0.49), (0.055, 0.50), (0.055, 1.57),
                   (0.065, 1.575), (0.068, 1.59), (0.064, 1.605), (0.04, 1.612), (0.0, 1.613)], seg=20, center=(x, y, 0))
        # ロープをとめる金具（パッドのかげ・3 段）
        d = Vector((-sx, -sy, 0)).normalized()
        for z in R["rope_z"]:
            add_cyl(bm, Vector((x, y, z)) + d * 0.05, Vector((x, y, z)) + d * 0.13, 0.012, seg=8)
        finish(T, "Ring_Post_" + cn, bm, uv_box(0.5), smooth=0.8, surface="steel")
        # コーナーパッド（たてに長いクッション・リングの中を向く）
        bm = bmesh.new()
        c = Vector((x, y, 0)) + d * 0.135
        z0, z1 = 0.70, 1.56
        w, dep = 0.25, 0.15
        rings = []
        prof = []  # (高さ, 太さの割合)。上下のふちを丸める
        for k in range(6):
            a = math.radians(90 * k / 5)
            prof.append((z0 + 0.05 * (1 - math.cos(a)), 0.70 + 0.30 * math.sin(a)))
        prof += [(z0 + 0.05 + (z1 - z0 - 0.10) * k / 6, 1.0 + 0.03 * math.sin(math.pi * k / 6)) for k in range(1, 6)]
        for k in range(6):
            a = math.radians(90 * k / 5)
            prof.append((z1 - 0.05 + 0.05 * math.sin(a), 0.70 + 0.30 * math.cos(a)))
        side = Vector((-d.y, d.x, 0))
        for (z, k) in prof:
            ring = rounded_rect_ring(w * k, dep * (0.9 + 0.1 * k), 0.06 * k, 0.0, n=4)
            rings.append([c + side * p.x + d * p.y + Vector((0, 0, z)) for p in ring])
        add_loft(bm, rings, True, True)
        finish(T, "Ring_Pad_" + PAD_COLORS[cn], bm, uv_box(0.35), smooth=1.2, surface="leather")
    # ロープ（辺ごと・3 段）とベルト
    for side, (axis, s) in {"N": ("x", 1), "S": ("x", -1), "E": ("y", 1), "W": ("y", -1)}.items():
        bm = bmesh.new()
        off = s * R["post"]
        for z in R["rope_z"]:
            if axis == "x":
                p0, p1 = Vector((-R["rope_end"], off, z)), Vector((R["rope_end"], off, z))
            else:
                p0, p1 = Vector((off, -R["rope_end"], z)), Vector((off, R["rope_end"], z))
            # たわみ（まん中で 1.5cm 下がる）
            path = [p0.lerp(p1, k / 8) - Vector((0, 0, 0.015 * math.sin(math.pi * k / 8))) for k in range(9)]
            add_tube(bm, path, R["rope_r"], 12)
        finish(T, "Ring_Rope_" + side, bm, uv_along(axis, 1.0, 0.45), smooth=1.2, surface="rope")
        bm = bmesh.new()
        for a in (-R["spacer_x"], R["spacer_x"]):
            zmid = (R["rope_z"][0] + R["rope_z"][-1]) / 2 - 0.012
            h = R["rope_z"][-1] - R["rope_z"][0] + 0.07
            if axis == "x":
                add_cube(bm, (a, off - s * 0.0, zmid), (0.05, 0.056, h), bevel=0.01, seg=2)
            else:
                add_cube(bm, (off, a, zmid), (0.056, 0.05, h), bevel=0.01, seg=2)
        finish(T, "Ring_Spacer_" + side, bm, uv_box(0.12), smooth=0.5, surface="webbing")


# ============================================================================
# ロッカー（6 つの扉の箱は、今と同じ大きさ・当たり用。前 = +x（東））
# ============================================================================
LOCKER = {"depth": 0.448, "w": 0.28, "pitch": 0.308, "h": 0.896, "rows": 2, "cols": 3}


def build_locker():
    T = "locker_block"
    L = LOCKER
    hd = L["depth"] / 2

    def door_uv(y0, z0):
        def fn(co, n, c):
            if n.x > 0.8:  # 扉の面 = 画像全体（u = 左から右へ: 前から見て左 = 北 = +y）
                return ((y0 + L["w"] / 2 - co.y) / L["w"], (co.z - z0) / L["h"])
            return (0.08 + (co.y - y0) * 0.02, 0.5 + (co.z - z0) * 0.02)  # ほかの面 = 画像の無地の所
        return fn

    for i in range(L["cols"]):
        y = (i - 1) * L["pitch"]
        for j in range(L["rows"]):
            z0 = j * L["h"]
            bm = bmesh.new()
            add_cube(bm, (0, y, z0 + L["h"] / 2), (L["depth"], L["w"], L["h"] - 0.004), bevel=0.004, seg=1)
            finish(T, "Locker_%d_%d" % (i, j), bm, door_uv(y, z0), smooth=0.5, surface="locker")
    bm = bmesh.new()
    for i in range(L["cols"]):
        y = (i - 1) * L["pitch"]
        for j in range(L["rows"]):
            z0 = j * L["h"]
            # 取っ手（扉の右がわ = 南 = -y）
            hy = y - L["w"] / 2 + 0.045
            add_cube(bm, (hd + 0.012, hy, z0 + L["h"] * 0.52), (0.012, 0.022, 0.13), bevel=0.004, seg=2)
            for dz in (-0.055, 0.055):
                add_cube(bm, (hd + 0.005, hy, z0 + L["h"] * 0.52 + dz), (0.01, 0.016, 0.016))
            # かぎ穴
            add_cyl(bm, (hd, hy, z0 + L["h"] * 0.40), (hd + 0.006, hy, z0 + L["h"] * 0.40), 0.009, seg=10)
            # 番号札（文字なしの板）
            add_cube(bm, (hd + 0.002, y, z0 + L["h"] - 0.10), (0.004, 0.07, 0.032), bevel=0.001, seg=1)
    # 下の台（はばき）と上のふた
    width = L["pitch"] * 2 + L["w"]
    add_cube(bm, (0.01, 0, -0.0), (L["depth"] - 0.03, width - 0.01, 0.002))
    add_cube(bm, (0, 0, L["h"] * 2 + 0.008), (L["depth"] + 0.01, width + 0.012, 0.016), bevel=0.003, seg=1)
    finish(T, "LockerTrim", bm, uv_box(0.3), smooth=0.6, surface=None)


# ============================================================================
# ベンチ（木の板 3 枚＋鉄の脚。外わくは今と同じ: 奥行き 0.34m・長さ 1.18m・高さ 0.448m）
# ============================================================================
def build_bench():
    T = "bench"
    bm = bmesh.new()
    for x in (-0.113, 0.0, 0.113):
        add_cube(bm, (x, 0, 0.424), (0.104, 1.176, 0.044), bevel=0.008, seg=2)
    finish(T, "Bench_Top", bm, uv_box(0.6), smooth=0.8, surface="wood")
    for i, y in enumerate((-0.50, 0.50)):
        bm = bmesh.new()
        tube = 0.032
        for x in (-0.13, 0.13):
            add_cube(bm, (x, y, 0.20), (tube, tube, 0.40), bevel=0.004)
        add_cube(bm, (0, y, 0.385), (0.30, tube, tube), bevel=0.004)  # 板の下の横棒
        add_cube(bm, (0, y, 0.03), (0.30, tube, 0.022), bevel=0.004)  # 足もとの横棒
        for x in (-0.13, 0.13):
            add_cube(bm, (x, y, 0.004), (0.045, 0.05, 0.008), bevel=0.002, seg=1)  # ゴムの足
        finish(T, "Bench_Leg_%d" % i, bm, uv_box(0.5), smooth=0.8, surface="steel")


# ============================================================================
# テレビ（原点 = 下の中心。画面 = 南（-y）。幅 1.0m・高さ 0.59m）
# ============================================================================
def build_monitor():
    T = "monitor"
    bm = bmesh.new()
    rings = []
    for (y, k) in ((0.018, 0.96), (0.012, 1.0), (-0.012, 1.0), (-0.018, 0.995)):
        rings.append([Vector((p.x, y, p.y)) for p in rounded_rect_ring(1.0 * k, 0.59 * k, 0.012, 0, n=3, center=(0, 0.295))])
    add_loft(bm, rings, True, True)
    # 背中の箱（うすいふくらみ）と壁の金具
    add_cube(bm, (0, 0.035, 0.30), (0.56, 0.035, 0.34), bevel=0.01, seg=2)
    add_cube(bm, (0, 0.06, 0.30), (0.30, 0.02, 0.22), bevel=0.003, seg=1)
    finish(T, "Monitor_Bezel", bm, uv_box(0.5), smooth=0.7)
    bm = bmesh.new()
    add_cube(bm, (0, -0.0185, 0.297), (0.975, 0.002, 0.555))
    finish(T, "Monitor_Screen", bm, uv_box(1.0), smooth=0.3)


# ============================================================================
# 小物（Assets.GymKit）。原点 = 置く所の底の中心（壁の物は、壁の面の中心）。前 = 南（-y）
# ============================================================================
def build_thai_pad():
    """キックミット（タイパッド）: 平らに置いた形。長い向き = y。打つ面 = 上（+z）。うら（下）に取っ手とベルト"""
    T = "ThaiPad"
    bm = bmesh.new()
    L, W, H = 0.40, 0.21, 0.085
    rings = []
    zs = [0.0, 0.006, 0.02, 0.04, 0.06, 0.075, 0.083, H]
    for z in zs:
        t = z / H
        k = 0.86 + 0.14 * math.sin(math.pi * min(1, t * 1.25)) if t < 0.8 else 0.86 + 0.14 * math.cos(math.pi / 2 * (t - 0.8) / 0.2)
        ring = rounded_rect_ring(W * k, L * k, 0.07 * k, z, n=5)
        # 打つ面は少しそる（両はしが上がる）
        rings.append([Vector((p.x, p.y, p.z + 0.012 * (p.y / (L / 2)) ** 2 * t)) for p in ring])
    add_loft(bm, rings, True, True)
    finish(T, "Pad", bm, uv_box(0.3), smooth=1.2, surface="leather")
    bm = bmesh.new()
    # ふちのパイピング（白）
    ring = rounded_rect_ring(W * 0.99, L * 0.99, 0.07, 0.045, n=5)
    add_tube(bm, ring, 0.0055, 6, closed_path=True)
    finish(T, "Piping", bm, uv_box(0.3), smooth=1.2, surface="leather")
    bm = bmesh.new()
    # うらのベルト 2 本と取っ手
    for y in (-0.08, 0.06):
        add_cube(bm, (0, y, -0.004), (W * 0.96, 0.045, 0.008), bevel=0.002, seg=1)
    add_cube(bm, (0, 0.15, -0.012), (0.10, 0.03, 0.02), bevel=0.008, seg=2)
    finish(T, "Straps", bm, uv_box(0.12), smooth=0.5, surface="webbing")


def build_focus_mitt():
    """パンチングミット: 平らに置いた形（打つ面 = 上）。丸い皿のふくらみ"""
    T = "FocusMitt"
    bm = bmesh.new()
    rings = []
    for k in range(9):
        t = k / 8
        z = 0.075 * math.sin(math.pi / 2 * t) if t < 1 else 0.075
        s = math.cos(math.pi / 2 * t) ** 0.6 if k < 8 else 0.0
        s = max(s, 0.001)
        rings.append([Vector((math.cos(TAU * i / 20) * 0.115 * s, math.sin(TAU * i / 20) * 0.135 * s, 0.02 + z)) for i in range(20)])
    rings.insert(0, [Vector((math.cos(TAU * i / 20) * 0.112, math.sin(TAU * i / 20) * 0.132, 0.0)) for i in range(20)])
    add_loft(bm, rings, True, True)
    finish(T, "Pad", bm, uv_box(0.25), smooth=1.3, surface="leather")
    bm = bmesh.new()
    # まん中の的（うすい円）
    lathe(bm, [(0.0, 0.0), (0.045, 0.0), (0.045, 0.003), (0.0, 0.003)], seg=20, center=(0, 0, 0.093))
    finish(T, "Target", bm, uv_box(0.25), smooth=0.4, surface="leather")


def build_shin_guard():
    """すね当て: 平らに置いた形（すねの側 = 上）。たて = y。足の甲の部分つき"""
    T = "ShinGuard"
    bm = bmesh.new()
    rings = []
    N = 11
    for k in range(N + 1):
        t = k / N
        y = -0.20 + 0.40 * t
        w = 0.11 * (0.85 + 0.15 * math.sin(math.pi * t)) * (1.15 if t < 0.2 else 1.0)
        pts = []
        for i in range(16):
            a = math.pi * i / 15  # 半円の断面（すねを包む形）
            pts.append(Vector((math.cos(a) * w, y, 0.012 + math.sin(a) * 0.05)))
        for i in range(15, -1, -1):
            a = math.pi * i / 15
            pts.append(Vector((math.cos(a) * (w - 0.025), y, 0.012 + math.sin(a) * 0.028)))
        rings.append(pts)
    add_loft(bm, rings, True, True)
    finish(T, "Shell", bm, uv_box(0.3), smooth=1.0, surface="leather")
    bm = bmesh.new()
    for y in (-0.10, 0.08):
        add_cube(bm, (0, y, 0.006), (0.25, 0.04, 0.012), bevel=0.003, seg=1)
    finish(T, "Straps", bm, uv_box(0.12), smooth=0.5, surface="webbing")


def build_dumbbell():
    """ダンベル（ネオプレンのコーティング・六角の頭）。横に寝かせた形・長い向き = x"""
    T = "Dumbbell"
    bm = bmesh.new()
    for sx in (1, -1):
        rings = []
        for (x, k) in ((0.045, 0.82), (0.05, 1.0), (0.095, 1.0), (0.10, 0.82)):
            rings.append([Vector((sx * x, math.cos(TAU * i / 6 + math.pi / 6) * 0.042 * k, 0.042 + math.sin(TAU * i / 6 + math.pi / 6) * 0.042 * k)) for i in range(6)])
        add_loft(bm, rings, True, True)
    finish(T, "Heads", bm, uv_box(0.2), smooth=0.4)
    bm = bmesh.new()
    add_cyl(bm, (-0.05, 0, 0.042), (0.05, 0, 0.042), 0.014, seg=10)
    finish(T, "Grip", bm, uv_box(0.2), smooth=1.0)


def build_stool():
    T = "Stool"
    bm = bmesh.new()
    lathe(bm, [(0.0, 0.0), (0.2, 0.0), (0.2, 0.012), (0.17, 0.022), (0.04, 0.03), (0.0, 0.03)], seg=28)
    add_cyl(bm, (0, 0, 0.03), (0, 0, 0.66), 0.024, seg=12)
    add_torus(bm, Vector((0, 0, 0.30)), 0.15, 0.009, (0, 0, 1), seg=24, tseg=6)
    for k in range(3):
        a = TAU * k / 3
        add_cyl(bm, (0, 0, 0.30), (math.cos(a) * 0.15, math.sin(a) * 0.15, 0.30), 0.006, seg=6)
    lathe(bm, [(0.0, 0.64), (0.06, 0.64), (0.07, 0.66), (0.0, 0.66)], seg=16)
    finish(T, "Frame", bm, uv_box(0.4), smooth=0.8, surface="steel")
    bm = bmesh.new()
    lathe(bm, [(0.0, 0.66), (0.17, 0.66), (0.185, 0.67), (0.19, 0.69), (0.185, 0.71), (0.17, 0.72), (0.12, 0.725), (0.0, 0.726)], seg=28)
    finish(T, "Seat", bm, uv_box(0.3), smooth=1.2, surface="leather")


def build_plant():
    """観葉植物（ゴムの木のような大きい葉）。高さ約 1.4m"""
    T = "Plant"
    bm = bmesh.new()
    lathe(bm, [(0.0, 0.0), (0.15, 0.0), (0.17, 0.02), (0.20, 0.34), (0.215, 0.36), (0.215, 0.38), (0.19, 0.38), (0.18, 0.35), (0.0, 0.35)], seg=28)
    finish(T, "Pot", bm, uv_box(0.4), smooth=0.9)
    bm = bmesh.new()
    lathe(bm, [(0.0, 0.33), (0.18, 0.33), (0.18, 0.345), (0.0, 0.345)], seg=20)  # 土
    finish(T, "Soil", bm, uv_box(0.4), smooth=0.5)
    bm = bmesh.new()
    stems = [((0, 0, 0.34), (0.02, 0.01, 1.30)), ((0.01, 0, 0.6), (0.22, 0.10, 1.05)), ((-0.01, 0, 0.7), (-0.20, -0.08, 1.15))]
    for p0, p1 in stems:
        add_cyl(bm, p0, p1, 0.012, seg=6, r1=0.007)
    finish(T, "Stem", bm, uv_box(0.4), smooth=1.0)
    bm = bmesh.new()
    r = np.random.default_rng(7)
    leaves = []
    for (p0, p1) in stems:
        p0, p1 = Vector(p0), Vector(p1)
        for k in range(14 if p1.z > 1.2 else 10):
            t = 0.2 + 0.8 * k / 13
            base = p0.lerp(p1, min(1.0, t))
            a = r.random() * TAU
            leaves.append((base, a, 0.20 + 0.08 * r.random(), 0.15 + 0.5 * r.random()))
    for (base, a, size, lift) in leaves:
        d = Vector((math.cos(a), math.sin(a), lift)).normalized()
        side = Vector((-math.sin(a), math.cos(a), 0))
        nrm = d.cross(side).normalized()
        rings_top, rings_bot = [], []
        for j in range(7):
            t = j / 6
            wdt = size * 0.42 * math.sin(math.pi * t) ** 0.8
            droop = -0.25 * size * t * t
            c = base + d * (size * t) + Vector((0, 0, droop))
            curl = 0.12 * wdt
            pts_t = [c + side * (wdt * s) + nrm * (curl * (1 - s * s)) for s in (-1, -0.5, 0, 0.5, 1)]
            rings_top.append(pts_t)
        # 厚み 3mm の葉（両面が見える）
        top = [[bm.verts.new(p + nrm * 0.0015) for p in row] for row in rings_top]
        bot = [[bm.verts.new(p - nrm * 0.0015) for p in row] for row in rings_top]
        for a1, b1 in zip(top[:-1], top[1:]):
            for i in range(4):
                bm.faces.new((a1[i], a1[i + 1], b1[i + 1], b1[i]))
        for a1, b1 in zip(bot[:-1], bot[1:]):
            for i in range(4):
                bm.faces.new((a1[i], b1[i], b1[i + 1], a1[i + 1]))
        for j in range(6):
            bm.faces.new((top[j][0], top[j + 1][0], bot[j + 1][0], bot[j][0]))
            bm.faces.new((top[j][4], bot[j][4], bot[j + 1][4], top[j + 1][4]))
    finish(T, "Leaves", bm, uv_box(0.3), smooth=1.0)


def build_cactus():
    """はしらサボテン（8 つのうね・うで 2 本）と鉄の鉢。高さ 1.7m"""
    T = "Cactus"
    bm = bmesh.new()
    lathe(bm, [(0.0, 0.0), (0.13, 0.0), (0.16, 0.30), (0.17, 0.31), (0.0, 0.31)], seg=24)
    finish(T, "Pot", bm, uv_box(0.4), smooth=0.9, surface="steel")
    bm = bmesh.new()

    def column(p0, p1, r0, ribs=8, segs=10, bend=None):
        rings = []
        for k in range(segs + 1):
            t = k / segs
            c = Vector(p0).lerp(Vector(p1), t)
            if bend:
                c = c + Vector(bend) * math.sin(math.pi / 2 * t)
            top = 1.0 if t < 0.85 else max(0.0, math.cos(math.pi / 2 * min(1.0, (t - 0.85) / 0.15))) ** 0.5
            rr = r0 * max(0.08, top)
            pts = []
            for i in range(ribs * 2):
                a = TAU * i / (ribs * 2)
                k2 = 1.0 if i % 2 == 0 else 0.86
                pts.append(c + Vector((math.cos(a) * rr * k2, math.sin(a) * rr * k2, 0)))
            rings.append(pts)
        add_loft(bm, rings, True, True)

    column((0, 0, 0.28), (0, 0, 1.70), 0.075)
    column((-0.12, 0, 0.62), (-0.14, 0, 1.18), 0.05, segs=8)
    column((0.12, 0, 0.75), (0.13, 0, 1.05), 0.045, segs=8)
    # うでの付け根（横向き）
    add_cyl(bm, (-0.03, 0, 0.66), (-0.13, 0, 0.66), 0.045, seg=12)
    add_cyl(bm, (0.03, 0, 0.78), (0.12, 0, 0.78), 0.04, seg=12)
    finish(T, "Body", bm, uv_box(0.3), smooth=0.5)


def build_wall_fan():
    """壁の扇風機（原点 = 壁の面・前 = 南 -y・回らない）"""
    T = "WallFan"
    bm = bmesh.new()
    add_cube(bm, (0, -0.01, 0), (0.10, 0.02, 0.14), bevel=0.01, seg=2)  # 壁の板
    add_cyl(bm, (0, -0.02, 0.0), (0, -0.12, -0.02), 0.018, seg=10)  # うで
    lathe_y(bm, [(0.0, -0.10), (0.055, -0.10), (0.065, -0.14), (0.06, -0.20), (0.035, -0.215), (0.0, -0.215)], seg=16, center=(0, 0, -0.03))
    finish(T, "Body", bm, uv_box(0.3), smooth=0.8)
    bm = bmesh.new()
    cy = -0.27
    for (y, r) in ((cy - 0.04, 0.20), (cy, 0.215), (cy + 0.04, 0.20)):
        add_torus(bm, Vector((0, y, -0.03)), r, 0.003, (0, 1, 0), seg=32, tseg=4)
    for k in range(16):
        a = TAU * k / 16
        pts = [Vector((math.cos(a) * rr, y, -0.03 + math.sin(a) * rr)) for (y, rr) in ((cy - 0.07, 0.02), (cy - 0.06, 0.12), (cy - 0.04, 0.20), (cy, 0.215), (cy + 0.04, 0.20), (cy + 0.06, 0.08))]
        add_tube(bm, pts, 0.0022, 4)
    add_cyl(bm, (0, cy - 0.075, -0.03), (0, cy - 0.06, -0.03), 0.03, seg=12)
    finish(T, "Cage", bm, uv_box(0.3), smooth=0.8)
    bm = bmesh.new()
    for k in range(3):
        a = TAU * k / 3
        blade = []
        for j in range(6):
            t = j / 5
            rr = 0.03 + 0.15 * t
            w = 0.35 * math.sin(math.pi * (0.15 + 0.85 * t)) + 0.15
            blade.append((rr, w))
        top = []
        for (rr, w) in blade:
            row = []
            for s in (-1, 0, 1):
                ang = a + s * w * 0.5
                row.append(Vector((math.cos(ang) * rr, cy + 0.01 * s, -0.03 + math.sin(ang) * rr)))
            top.append(row)
        vt = [[bm.verts.new(p + Vector((0, -0.002, 0))) for p in row] for row in top]
        vb = [[bm.verts.new(p + Vector((0, 0.002, 0))) for p in row] for row in top]
        for a1, b1 in zip(vt[:-1], vt[1:]):
            for i in range(2):
                bm.faces.new((a1[i], a1[i + 1], b1[i + 1], b1[i]))
        for a1, b1 in zip(vb[:-1], vb[1:]):
            for i in range(2):
                bm.faces.new((a1[i], b1[i], b1[i + 1], a1[i + 1]))
        for j in range(5):
            bm.faces.new((vt[j][0], vb[j][0], vb[j + 1][0], vt[j + 1][0]))
            bm.faces.new((vt[j][2], vt[j + 1][2], vb[j + 1][2], vb[j][2]))
        bm.faces.new((vt[-1][0], vt[-1][1], vt[-1][2], vb[-1][2], vb[-1][1], vb[-1][0]))
    add_cyl(bm, (0, cy - 0.02, -0.03), (0, cy + 0.02, -0.03), 0.035, seg=12)
    finish(T, "Blades", bm, uv_box(0.3), smooth=0.6)


def lathe_y(bm, profile, seg=16, center=(0, 0, 0)):
    """y 軸のまわりの回転体（profile = [(半径, y)]）"""
    c = Vector(center)
    rings = []
    for (r, y) in profile:
        rings.append([c + Vector((math.cos(TAU * i / seg) * max(r, 1e-4), y, math.sin(TAU * i / seg) * max(r, 1e-4))) for i in range(seg)])
    add_loft(bm, rings, True, True)


def build_clock():
    """壁の時計（原点 = 壁の面の中心・前 = 南 -y・直径 0.42m）。10 時 10 分で止まっている"""
    T = "Clock"
    R = 0.21
    bm = bmesh.new()
    lathe_y(bm, [(0.0, 0.0), (R, 0.0), (R + 0.004, -0.01), (R + 0.002, -0.045), (R - 0.012, -0.05), (R - 0.016, -0.038), (R - 0.016, -0.006), (0.0, -0.006)], seg=40)
    finish(T, "Rim", bm, uv_box(0.3), smooth=0.8)
    bm = bmesh.new()
    lathe_y(bm, [(0.0, -0.006), (R - 0.016, -0.006), (R - 0.016, -0.008), (0.0, -0.008)], seg=40)
    finish(T, "Face", bm, uv_box(0.42, origin=(-0.21, 0, -0.21)), smooth=0.3)
    bm = bmesh.new()
    for k in range(60):
        a = TAU * k / 60
        big = k % 5 == 0
        L = 0.03 if big else 0.012
        w = 0.008 if big else 0.003
        rr = R - 0.03 - L / 2
        m = Matrix.Rotation(-a, 4, "Y")
        add_cube(bm, (math.sin(a) * rr, -0.0095, math.cos(a) * rr), (w, 0.002, L), rot=m)
    # 針（短い = 10 時・長い = 2 時・秒針 = 赤は別の部品にしない）
    for (ang, L, w) in ((-60, 0.10, 0.012), (60, 0.15, 0.008)):
        a = math.radians(ang)
        m = Matrix.Rotation(-a, 4, "Y")
        add_cube(bm, (math.sin(a) * L / 2 * 0.8, -0.012 - (0.002 if L > 0.12 else 0), math.cos(a) * L / 2 * 0.8), (w, 0.002, L), rot=m)
    add_cyl(bm, (0, -0.009, 0), (0, -0.016, 0), 0.008, seg=10)
    finish(T, "Marks", bm, uv_box(0.3), smooth=0.3)


def build_timer():
    """ラウンドタイマー（原点 = 壁の面の中心・前 = 南 -y）。数字は Roblox の SurfaceGui（Screen の部品）"""
    T = "Timer"
    bm = bmesh.new()
    rings = []
    for (y, k) in ((0.0, 1.0), (-0.06, 1.0), (-0.068, 0.985), (-0.07, 0.96)):
        rings.append([Vector((p.x, y, p.y)) for p in rounded_rect_ring(0.42 * k, 0.17 * k, 0.025, 0, n=4)])
    add_loft(bm, rings, True, True)
    # ランプ 3 つ（右はし）
    for k in range(3):
        add_cyl(bm, (0.17, -0.07, 0.045 - k * 0.045), (0.17, -0.076, 0.045 - k * 0.045), 0.012, seg=10)
    finish(T, "Box", bm, uv_box(0.3), smooth=0.7)
    bm = bmesh.new()
    add_cube(bm, (-0.025, -0.0705, 0.0), (0.29, 0.002, 0.12))
    finish(T, "Screen", bm, uv_box(0.3), smooth=0.3)


def build_water_server():
    """給水機（ウォーターサーバー）。床置き・前 = 南（-y）。高さ 1.3m（ボトルこみ）。幅 0.32m"""
    T = "WaterServer"
    bm = bmesh.new()
    rings = []
    for (z, k) in ((0.0, 0.97), (0.01, 1.0), (0.98, 1.0), (1.0, 0.97)):
        rings.append([Vector((p.x, p.y, z)) for p in rounded_rect_ring(0.32 * k, 0.33 * k, 0.04, 0, n=4)])
    add_loft(bm, rings, True, True)
    # 水を受けるくぼみの上のひさし
    add_cube(bm, (0, -0.15, 0.80), (0.24, 0.06, 0.03), bevel=0.01, seg=2)
    finish(T, "Body", bm, uv_box(0.4), smooth=0.8)
    bm = bmesh.new()
    add_cube(bm, (0, -0.145, 0.58), (0.22, 0.05, 0.22), bevel=0.01, seg=2)  # くぼみ（色の濃い面）
    add_cube(bm, (0, -0.16, 0.48), (0.22, 0.07, 0.02), bevel=0.005, seg=1)  # 受け皿
    finish(T, "Recess", bm, uv_box(0.4), smooth=0.5)
    bm = bmesh.new()
    for sx in (-0.05, 0.05):
        add_cube(bm, (sx, -0.17, 0.74), (0.035, 0.04, 0.035), bevel=0.008, seg=2)
        add_cyl(bm, (sx, -0.17, 0.72), (sx, -0.17, 0.70), 0.007, seg=8)
    finish(T, "Taps", bm, uv_box(0.3), smooth=0.8)
    bm = bmesh.new()
    prof = [(0.0, 1.0), (0.04, 1.0), (0.04, 1.03), (0.06, 1.05), (0.13, 1.08)]
    for k in range(5):
        z = 1.08 + 0.04 * k
        prof.append((0.135 if k % 2 == 0 else 0.128, z + 0.02))
    prof += [(0.135, 1.27), (0.12, 1.30), (0.0, 1.31)]
    lathe(bm, prof, seg=24)
    finish(T, "Bottle", bm, uv_box(0.3), smooth=1.2)


def build_all():
    build_sandbag()
    build_frame()
    build_ring()
    build_locker()
    build_bench()
    build_monitor()
    build_thai_pad()
    build_focus_mitt()
    build_shin_guard()
    build_dumbbell()
    build_stool()
    build_plant()
    build_cactus()
    build_wall_fan()
    build_clock()
    build_timer()
    build_water_server()


# ============================================================================
# 画像（numpy・横も縦もつながる＝くり返して貼れる。bag と locker だけはつながらない 1 枚の絵）
# ============================================================================
def tnoise(n, cells, seed):
    """横も縦もつながる値ノイズ"""
    r = np.random.default_rng(seed)
    g = r.random((cells, cells))
    t = np.arange(n) * cells / n
    i0 = np.floor(t).astype(int)
    f = t - i0
    f = f * f * (3 - 2 * f)
    i1 = (i0 + 1) % cells
    a = g[i0][:, i0]
    b = g[i0][:, i1]
    c = g[i1][:, i0]
    d = g[i1][:, i1]
    fx, fy = f[None, :], f[:, None]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def tfbm(n, cells, octaves, seed):
    out, amp, tot = np.zeros((n, n)), 1.0, 0.0
    for o in range(octaves):
        out += amp * tnoise(n, cells * 2 ** o, seed + o)
        tot += amp
        amp *= 0.5
    return out / tot


def cells_grain(n, count, seed):
    """革のしぼ（小さな丸いでこぼこ）。横も縦もつながる"""
    r = np.random.default_rng(seed)
    pts = r.random((count, 2))
    yy, xx = np.mgrid[0:n, 0:n] / n
    d1 = np.full((n, n), 9.0)
    for (px, py) in pts:
        dx = np.abs(xx - px)
        dx = np.minimum(dx, 1 - dx)
        dy = np.abs(yy - py)
        dy = np.minimum(dy, 1 - dy)
        d1 = np.minimum(d1, dx * dx + dy * dy)
    d1 = np.sqrt(d1) * math.sqrt(count)
    return np.clip(1 - d1 * 1.1, 0, 1)


def normal_map(hgt, strength):
    dx = (np.roll(hgt, -1, axis=1) - np.roll(hgt, 1, axis=1)) * 0.5
    dy = (np.roll(hgt, -1, axis=0) - np.roll(hgt, 1, axis=0)) * 0.5
    nx, ny, nz = -dx * strength, dy * strength, np.ones_like(hgt)
    l = np.sqrt(nx * nx + ny * ny + nz * nz)
    n = np.stack([nx / l, ny / l, nz / l], axis=-1)
    return ((n * 0.5 + 0.5) * 255).clip(0, 255).astype(np.uint8)


def save(name, arr, mode):
    if mode == "RGB":
        im = Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8), "RGB")
    elif mode == "N":
        im = Image.fromarray(arr, "RGB")
    else:
        im = Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8), "L")
    im = im.resize((RES, RES), Image.LANCZOS)
    path = os.path.join(TEX_OUT, name + ".png")
    im.save(path, optimize=True)
    return path


def gray_rgb(g, tint=(1.0, 1.0, 1.0)):
    return np.stack([g * tint[0], g * tint[1], g * tint[2]], axis=-1)


def save_opaque(name, rgb):
    img = np.concatenate([np.clip(rgb, 0, 1), np.ones(rgb.shape[:2] + (1,))], axis=-1)
    im = Image.fromarray((img * 255).astype(np.uint8), "RGBA").resize((RES, RES), Image.LANCZOS)
    path = os.path.join(TEX_OUT, name + ".png")
    im.save(path, optimize=True)
    return path


def save_overlay(name, col, ref=0.9):
    """色の画像を「上にかさねる絵」にする（Roblox の SurfaceAppearance.AlphaMode = Overlay）。
    透明な所 = MeshPart.Color（ゲームの中で色を変えられる）。col（灰色・ref が部品の色そのまま）より暗い所 = 黒をうすく、明るい所 = 白をうすく重ねる"""
    d = (ref - col) / ref
    dark = np.clip(d, 0, 1)
    light = np.clip(-d, 0, 1)
    rgb = np.where((dark > 0)[..., None], np.array([0.04, 0.035, 0.03]), np.array([1.0, 1.0, 1.0]))
    alpha = np.clip(np.maximum(dark * 1.5, light * 1.0), 0, 1)
    img = np.concatenate([rgb, alpha[..., None]], axis=-1)
    im = Image.fromarray((img * 255).clip(0, 255).astype(np.uint8), "RGBA").resize((RES, RES), Image.LANCZOS)
    path = os.path.join(TEX_OUT, name + ".png")
    im.save(path, optimize=True)
    return path


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def tex_leather():
    n = RES * SS
    grain = cells_grain(n, 900, 11) * 0.7 + tfbm(n, 16, 4, 12) * 0.3
    hgt = grain
    col = 0.90 + (tfbm(n, 6, 3, 13) - 0.5) * 0.08 - (1 - grain) * 0.05
    rough = 0.52 + (1 - grain) * 0.18 + (tfbm(n, 8, 3, 14) - 0.5) * 0.1
    return {"color": save_overlay("leather_color", col, 0.9), "normal": save("leather_normal", normal_map(hgt, 9.0), "N"),
            "rough": save("leather_rough", rough, "L")}


def tex_bag():
    """サンドバッグの革（u = まわり・v = 上から下）。縦の縫い目 4 本・上下の補強の帯・打つ所のすれ"""
    n = RES * SS
    yy, xx = np.mgrid[0:n, 0:n] / n
    grain = cells_grain(n, 2600, 21) * 0.7 + tfbm(n, 24, 4, 22) * 0.3
    hgt = grain * 0.6
    col = 0.88 + (tfbm(n, 8, 3, 23) - 0.5) * 0.08
    rough = 0.5 + (1 - grain) * 0.15
    # 縦の縫い目（u = 0・0.25・0.5・0.75）: みぞと、両がわの縫い目の点
    for u0 in (0.0, 0.25, 0.5, 0.75):
        du = np.abs(((xx - u0 + 0.5) % 1.0) - 0.5)
        groove = 1 - smoothstep(0.0, 0.006, du)
        hgt -= groove * 0.9
        col -= groove * 0.10
        for side in (-1, 1):
            d = np.abs(du - 0.012)
            stitch = (1 - smoothstep(0.0, 0.0028, d)) * (np.sin(yy * TAU * 260) > 0.2)
            hgt += stitch * 0.35 * (du > 0.006)
            col -= stitch * 0.04
    # 上と下の補強の帯（v 0.03〜0.12 と 0.84〜0.93 = 体の上下のはし）
    for (v0, v1) in ((0.03, 0.115), (0.845, 0.93)):
        edge = np.minimum(np.abs(yy - v0), np.abs(yy - v1))
        seam = 1 - smoothstep(0.0, 0.0035, edge)
        hgt -= seam * 0.8
        band = ((yy > v0) & (yy < v1)).astype(float)
        hgt += band * 0.15
        for vv in (v0 + 0.008, v1 - 0.008):
            stitch = (1 - smoothstep(0.0, 0.0025, np.abs(yy - vv))) * (np.sin(xx * TAU * 340) > 0.2)
            hgt += stitch * 0.3
            col -= stitch * 0.04
    # 打つ所のすれ（高さのまん中・まわり全部。少し明るく・つるつる）
    wear = np.exp(-((yy - 0.48) / 0.16) ** 2) * (0.6 + 0.4 * tfbm(n, 6, 3, 24))
    col += wear * 0.035
    rough -= wear * 0.18
    # 下のふた（v 0.96〜1.0）は無地の革
    return {"color": save_overlay("bag_color", np.clip(col, 0, 1), 0.88), "normal": save("bag_normal", normal_map(hgt, 14.0), "N"),
            "rough": save("bag_rough", np.clip(rough, 0.2, 1), "L")}


def tex_steel():
    """粉の焼きつけ塗装の鉄（ゆずはだ）"""
    n = RES * SS
    peel = tfbm(n, 32, 4, 31)
    col = 0.93 + (tfbm(n, 4, 3, 32) - 0.5) * 0.04
    rough = 0.42 + (peel - 0.5) * 0.12
    return {"color": save_overlay("steel_color", col, 0.93), "normal": save("steel_normal", normal_map(peel, 3.0), "N"),
            "rough": save("steel_rough", rough, "L")}


def tex_webbing():
    """ナイロンのベルト（綾織り）"""
    n = RES * SS
    yy, xx = np.mgrid[0:n, 0:n] / n
    weave = 0.5 + 0.5 * np.sin(TAU * (xx * 48 + yy * 16))
    weave = weave * 0.8 + tfbm(n, 32, 2, 41) * 0.2
    col = 0.86 + (weave - 0.5) * 0.12
    rough = 0.78 + (weave - 0.5) * 0.08
    return {"color": save_overlay("webbing_color", col, 0.86), "normal": save("webbing_normal", normal_map(weave, 5.0), "N"),
            "rough": save("webbing_rough", rough, "L")}


def tex_rope():
    """ロープ（ビニールのテープをらせんに巻いた形）。u = まわり 1 周・v = 長さ 0.45m"""
    n = RES * SS
    yy, xx = np.mgrid[0:n, 0:n] / n
    wraps = 12
    t = (xx + yy * wraps) % 1.0
    ridge = smoothstep(0.0, 0.04, t) * (1 - smoothstep(0.93, 1.0, t))
    hgt = ridge * 0.8 + tfbm(n, 24, 3, 51) * 0.2
    col = 0.90 - (1 - ridge) * 0.12 + (tfbm(n, 6, 3, 52) - 0.5) * 0.05
    rough = 0.45 + (1 - ridge) * 0.25
    return {"color": save_overlay("rope_color", col, 0.9), "normal": save("rope_normal", normal_map(hgt, 2.5), "N"),
            "rough": save("rope_rough", rough, "L")}


def tex_wood():
    """明るい木（板の木目）。u = 板の長さ方向"""
    n = RES * SS
    yy, xx = np.mgrid[0:n, 0:n] / n
    warp = tfbm(n, 4, 3, 61)
    rings_ = np.sin(TAU * (yy * 9 + warp * 1.6 + tnoise(n, 2, 62) * 0.5))
    fine = tfbm(n, 64, 2, 63)
    grain = 0.5 + 0.35 * rings_ + 0.15 * (fine - 0.5)
    base = np.array([0.74, 0.55, 0.38])
    dark = np.array([0.56, 0.38, 0.24])
    k = np.clip(grain, 0, 1)[..., None]
    col = base * (1 - k * 0.45) + dark * (k * 0.45)
    rough = 0.62 + (grain - 0.5) * 0.12
    return {"color": save_opaque("wood_color", col), "normal": save("wood_normal", normal_map(grain * 0.6 + fine * 0.4, 3.0), "N"),
            "rough": save("wood_rough", rough, "L")}


def tex_locker():
    """ロッカーの扉（u = 左から右・v = 下から上 → 画像は上から）。ガラリ（上と下）・取っ手のくぼみ（右）・扉のすき間"""
    n = RES * SS
    yy, xx = np.mgrid[0:n, 0:n] / n  # yy: 0 = 上
    peel = tfbm(n, 24, 3, 71)
    hgt = 0.5 + (peel - 0.5) * 0.1
    col = np.full((n, n), 0.92) + (tfbm(n, 4, 2, 72) - 0.5) * 0.03
    # 扉のふち（すき間）
    edge = np.minimum.reduce([xx, 1 - xx, yy, 1 - yy])
    gap = 1 - smoothstep(0.012, 0.03, edge)
    hgt -= gap * 0.5
    col -= gap * 0.35
    # 扉の面の折り返し（ふちの少し内がわの段）
    step = (1 - smoothstep(0.0, 0.01, np.abs(edge - 0.06)))
    hgt += step * 0.15
    # ガラリ（すき間 6 本ずつ）
    for (v0, v1) in ((0.08, 0.22), (0.80, 0.93)):
        for k in range(6):
            vc = v0 + (v1 - v0) * (k + 0.5) / 6
            slot = (np.abs(yy - vc) < 0.007) & (xx > 0.25) & (xx < 0.75)
            lip = (np.abs(yy - vc + 0.010) < 0.004) & (xx > 0.25) & (xx < 0.75)
            hgt -= slot * 0.6
            col -= slot * 0.45
            hgt += lip * 0.25
    # 取っ手のくぼみ（右がわ・まん中より少し上）
    rec = (np.abs(xx - 0.84) < 0.06) & (np.abs(yy - 0.48) < 0.10)
    rec = rec.astype(float)
    rec = np.clip(rec, 0, 1)
    hgt -= rec * 0.25
    col -= rec * 0.08
    rough = 0.45 + (peel - 0.5) * 0.1 + gap * 0.2
    return {"color": save_overlay("locker_color", np.clip(col, 0, 1), 0.92), "normal": save("locker_normal", normal_map(hgt, 10.0), "N"),
            "rough": save("locker_rough", rough, "L")}


# ============================================================================
# 書き出し
# ============================================================================
def sha(path):
    return hashlib.sha256(open(path, "rb").read()).hexdigest()


def export():
    bpy.ops.object.select_all(action="DESELECT")
    for ob in OBJECTS.values():
        ob.select_set(True)
    path = os.path.join(MESH_OUT, "gym_kit.fbx")
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"MESH"}, axis_forward="-Y", axis_up="Z",
                             global_scale=1.0 / 28.0, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE",
                             mesh_smooth_type="FACE", use_tspace=True, use_mesh_modifiers=False, add_leaf_bones=False,
                             bake_anim=False, path_mode="STRIP")
    data = open(path, "rb").read()
    for bad in (b"/home/", b"/root", b"/tmp/", b"C:\\Users", b"/Users/", b".png"):
        assert bad not in data, "FBX に PC の場所か画像が入った: %r" % bad
    info, per_template = {}, {}
    for name, ob in OBJECTS.items():
        me = ob.data
        tris = len(me.polygons)
        xs = [v.co.x for v in me.vertices]
        ys = [v.co.y for v in me.vertices]
        zs = [v.co.z for v in me.vertices]
        mn, mx = (min(xs), min(ys), min(zs)), (max(xs), max(ys), max(zs))
        p = PARTS[name]
        info[name] = {
            "template": p["template"], "part": p["part"], "surface": p["surface"], "tris": tris,
            # Roblox の向き（x, z, -y）・studs
            "center": [round((mn[0] + mx[0]) / 2 / MPS, 4), round((mn[2] + mx[2]) / 2 / MPS, 4), round(-(mn[1] + mx[1]) / 2 / MPS, 4)],
            "size": [round((mx[0] - mn[0]) / MPS, 4), round((mx[2] - mn[2]) / MPS, 4), round((mx[1] - mn[1]) / MPS, 4)],
        }
        per_template[p["template"]] = per_template.get(p["template"], 0) + tris
    return path, info, per_template


def preview(tex):
    """見本の絵（Cycles・CPU）: 用具をならべた 1 枚と、近くの 1 枚"""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 16
    try:
        scene.cycles.use_denoising = True
    except Exception:
        pass
    world = bpy.data.worlds.new("w")
    scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.80, 0.83, 0.86, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.8

    def srgb(c):
        return tuple((x / 255) ** 2.2 for x in c) + (1,)

    def mat(name, color, surface=None, metal=0.0, rough=0.5, alpha=1.0):
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        nt = m.node_tree
        bsdf = nt.nodes["Principled BSDF"]
        bsdf.inputs["Metallic"].default_value = metal
        bsdf.inputs["Roughness"].default_value = rough
        bsdf.inputs["Base Color"].default_value = srgb(color)
        if alpha < 1:
            bsdf.inputs["Alpha"].default_value = alpha
        if surface:
            t = tex[surface]
            ct = nt.nodes.new("ShaderNodeTexImage")
            ct.image = bpy.data.images.load(t["color"])
            mul = nt.nodes.new("ShaderNodeMix")  # Roblox の Overlay と同じ: 絵の透明な所 = 部品の色
            mul.data_type = "RGBA"
            mul.inputs[6].default_value = srgb(color)
            nt.links.new(ct.outputs["Alpha"], mul.inputs[0])
            nt.links.new(ct.outputs["Color"], mul.inputs[7])
            nt.links.new(mul.outputs[2], bsdf.inputs["Base Color"])
            rt = nt.nodes.new("ShaderNodeTexImage")
            rt.image = bpy.data.images.load(t["rough"])
            rt.image.colorspace_settings.name = "Non-Color"
            nt.links.new(rt.outputs["Color"], bsdf.inputs["Roughness"])
            nmt = nt.nodes.new("ShaderNodeTexImage")
            nmt.image = bpy.data.images.load(t["normal"])
            nmt.image.colorspace_settings.name = "Non-Color"
            nm = nt.nodes.new("ShaderNodeNormalMap")
            nt.links.new(nmt.outputs["Color"], nm.inputs["Color"])
            nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
        return m

    LOOK = dict(LOOKS)
    placed = []

    def place(template, offset, rot_z=0.0, scale=1.0, skip=()):
        for name, ob in OBJECTS.items():
            p = PARTS[name]
            if p["template"] != template or p["part"] in skip:
                continue
            o = ob.copy()
            o.data = ob.data.copy()
            o.matrix_world = Matrix.Translation(offset) @ Matrix.Rotation(rot_z, 4, "Z") @ Matrix.Scale(scale, 4)
            o.hide_render = False
            look = LOOK.get((template, p["part"])) or LOOK.get((template, "*")) or ((200, 200, 200), None, 0, 0.5)
            o.data.materials.clear()
            o.data.materials.append(mat(name, look[0], p["surface"] if look[1] else None, look[2], look[3]))
            scene.collection.objects.link(o)
            placed.append(o)

    for ob in OBJECTS.values():
        ob.hide_render = True
    # 床
    fl = bpy.data.meshes.new("floor")
    bmf = bmesh.new()
    add_cube(bmf, (0, 0, -0.01), (30, 30, 0.02))
    bmf.to_mesh(fl)
    fo = bpy.data.objects.new("floor", fl)
    fo.data.materials.append(mat("floor", (205, 196, 180), None, 0, 0.7))
    scene.collection.objects.link(fo)
    # 1 枚目: サンドバッグ 2 本とフレーム・ロッカー・ベンチ・小物
    place("sandbag_frame", Vector((0, 0, 0)))
    place("sandbag", Vector((FRAME["hang_x"], 0, 0)))
    place("sandbag", Vector((-FRAME["hang_x"], 0, 0)))
    place("locker_block", Vector((3.6, 0.3, 0)), math.radians(-90))
    place("bench", Vector((2.4, -0.9, 0)), math.radians(90))
    place("Stool", Vector((-2.6, -0.8, 0)))
    place("Plant", Vector((-3.4, 0.2, 0)))
    place("Cactus", Vector((-4.1, 0.6, 0)))
    place("WaterServer", Vector((4.4, -0.6, 0)))
    place("ThaiPad", Vector((2.2, -0.9, 0.45)), math.radians(90))
    place("FocusMitt", Vector((2.6, -0.9, 0.45)))
    place("ShinGuard", Vector((2.0, -0.95, 0.45)), math.radians(80))
    place("Dumbbell", Vector((-2.6, -0.8, 0.726)))
    cam = bpy.data.cameras.new("cam")
    cam.lens = 30
    co = bpy.data.objects.new("cam", cam)
    scene.collection.objects.link(co)
    co.location = (0.0, -7.4, 1.7)
    co.rotation_euler = (math.radians(86), 0, 0)
    scene.camera = co
    for loc, energy, size in (((-4, -5, 4.5), 1400, 4), ((5, -4, 3.5), 700, 3), ((0, 4, 4), 600, 5)):
        ld = bpy.data.lights.new("l", "AREA")
        ld.energy = energy
        ld.size = size
        lo = bpy.data.objects.new("l", ld)
        lo.location = loc
        d = -Vector(loc)
        lo.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
        scene.collection.objects.link(lo)
    scene.render.resolution_x, scene.render.resolution_y = 1280, 720
    scene.render.filepath = os.path.join(TEX_OUT, "preview_all.png")
    bpy.ops.render.render(write_still=True)
    for o in placed:
        bpy.data.objects.remove(o, do_unlink=True)
    placed.clear()
    # 2 枚目: リングの角（伸ばしたあとの大きさ）と時計・タイマー・扇風機
    s = 1 / math.sqrt(2)
    for name, ob in OBJECTS.items():
        p = PARTS[name]
        if p["template"] != "ring":
            continue
        o = ob.copy()
        o.hide_render = False
        o.data = ob.data.copy()
        for v in o.data.vertices:
            v.co.x *= s
            v.co.y *= s
        if p["part"].startswith(("Ring_Post", "Ring_Pad")):  # ポストとパッドは動くだけ（形は変えない）
            o.data = ob.data.copy()
            c = Vector((sum(v.co.x for v in ob.data.vertices), sum(v.co.y for v in ob.data.vertices), 0)) / len(ob.data.vertices)
            for v in o.data.vertices:
                v.co.x += c.x * (s - 1)
                v.co.y += c.y * (s - 1)
        look = LOOK.get(("ring", p["part"])) or LOOK.get(("ring", p["part"].rsplit("_", 1)[0])) or ((200, 200, 200), None, 0, 0.5)
        o.data.materials.clear()
        o.data.materials.append(mat(name, look[0], p["surface"] if look[1] else None, look[2], look[3]))
        scene.collection.objects.link(o)
        placed.append(o)
    # 台座とマット（見本だけ・今のまま）
    pm = bpy.data.meshes.new("plat")
    bmp = bmesh.new()
    add_cube(bmp, (0, 0, 0.245), (6.364 * s, 6.364 * s, 0.49))
    bmp.to_mesh(pm)
    po = bpy.data.objects.new("plat", pm)
    po.data.materials.append(mat("plat", (236, 236, 233), None, 0, 0.6))
    scene.collection.objects.link(po)
    co.location = (0.6, -4.2, 1.6)
    co.rotation_euler = (math.radians(80), 0, math.radians(-35))
    cam.lens = 28
    scene.render.filepath = os.path.join(TEX_OUT, "preview_ring.png")
    bpy.ops.render.render(write_still=True)


# プレビューの色（Roblox の組み立て assets/studio/build_gym_kit.luau と同じ値）: (組, 部品) → (RGB, 画像を使う, 金属, つや)
LOOKS = {
    ("sandbag", "Bag"): ((34, 44, 98), True, 0, 0.5),
    ("sandbag", "Bag_Straps"): ((28, 28, 32), True, 0, 0.8),
    ("sandbag", "Chain"): ((170, 172, 176), False, 1, 0.35),
    ("sandbag_frame", "*"): ((222, 224, 226), True, 0, 0.4),
    ("ring", "Ring_Post"): ((214, 216, 220), True, 0.6, 0.35),
    ("ring", "Ring_Pad_Red"): ((200, 36, 40), True, 0, 0.5),
    ("ring", "Ring_Pad_Blue"): ((30, 60, 200), True, 0, 0.5),
    ("ring", "Ring_Pad_White"): ((236, 236, 232), True, 0, 0.5),
    ("ring", "Ring_Rope"): ((98, 100, 78), True, 0, 0.5),
    ("ring", "Ring_Spacer"): ((30, 30, 34), True, 0, 0.8),
    ("locker_block", "*"): ((32, 72, 178), True, 0.3, 0.45),
    ("locker_block", "LockerTrim"): ((190, 194, 200), False, 1, 0.3),
    ("bench", "Bench_Top"): ((176, 124, 84), True, 0, 0.6),
    ("bench", "*"): ((60, 62, 66), True, 0.5, 0.4),
    ("monitor", "Monitor_Bezel"): ((24, 24, 26), False, 0, 0.4),
    ("monitor", "Monitor_Screen"): ((8, 12, 22), False, 0, 0.1),
    ("ThaiPad", "Pad"): ((200, 40, 44), True, 0, 0.5),
    ("ThaiPad", "Piping"): ((240, 240, 236), True, 0, 0.5),
    ("ThaiPad", "Straps"): ((26, 26, 30), True, 0, 0.8),
    ("FocusMitt", "Pad"): ((30, 30, 34), True, 0, 0.5),
    ("FocusMitt", "Target"): ((220, 40, 40), True, 0, 0.5),
    ("ShinGuard", "Shell"): ((40, 84, 190), True, 0, 0.5),
    ("ShinGuard", "Straps"): ((26, 26, 30), True, 0, 0.8),
    ("Dumbbell", "Heads"): ((110, 200, 70), False, 0, 0.7),
    ("Dumbbell", "Grip"): ((60, 62, 66), False, 1, 0.4),
    ("Stool", "Frame"): ((196, 200, 204), True, 0.6, 0.35),
    ("Stool", "Seat"): ((240, 238, 232), True, 0, 0.5),
    ("Plant", "Pot"): ((236, 232, 224), False, 0, 0.4),
    ("Plant", "Soil"): ((70, 52, 40), False, 0, 0.9),
    ("Plant", "Stem"): ((110, 86, 60), False, 0, 0.8),
    ("Plant", "Leaves"): ((60, 120, 66), False, 0, 0.45),
    ("Cactus", "Pot"): ((176, 180, 186), True, 0.6, 0.4),
    ("Cactus", "Body"): ((74, 112, 84), False, 0, 0.7),
    ("WaterServer", "Body"): ((240, 240, 238), False, 0, 0.35),
    ("WaterServer", "Recess"): ((70, 74, 80), False, 0, 0.4),
    ("WaterServer", "Taps"): ((40, 120, 220), False, 0, 0.4),
    ("WaterServer", "Bottle"): ((140, 200, 240), False, 0, 0.1),
}


def write_luau_parts(info):
    """assets/studio/build_gym_kit.luau の PARTS の表を書きかえる（出力先を変えたときは書かない）"""
    if ARGS:
        return
    path = os.path.normpath(os.path.join(HERE, "..", "studio", "build_gym_kit.luau"))
    if not os.path.exists(path):
        return
    src = open(path, encoding="utf-8").read()
    a, b = "--@@PARTS_BEGIN@@\n", "--@@PARTS_END@@"
    i, j = src.index(a) + len(a), src.index(b)
    v3 = lambda t: "Vector3.new(%s, %s, %s)" % tuple(repr(round(x, 4)) for x in t)
    lines = ["local PARTS = {"]
    for name in sorted(info):
        p = info[name]
        surf = '"%s"' % p["surface"] if p["surface"] else "nil"
        lines.append('\t["%s"] = { "%s", "%s", %s, %s, %s },' % (name, p["template"], p["part"], surf, v3(p["center"]), v3(p["size"])))
    lines.append("}\n")
    with open(path, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(src[:i] + "\n".join(lines) + src[j:])


def main():
    for ob in list(bpy.data.objects):  # 最初の場面の立方体・カメラ・光を消す
        bpy.data.objects.remove(ob, do_unlink=True)
    if "--reuse-tex" in sys.argv:  # 画像は作り直さない（見本の絵だけ描き直すとき）
        kinds = ("leather", "bag", "steel", "webbing", "rope", "wood", "locker")
        tex = {k: {t: os.path.join(TEX_OUT, "%s_%s.png" % (k, t)) for t in ("color", "normal", "rough")} for k in kinds}
        build_all()
        preview(tex)
        return
    tex = {
        "leather": tex_leather(),
        "bag": tex_bag(),
        "steel": tex_steel(),
        "webbing": tex_webbing(),
        "rope": tex_rope(),
        "wood": tex_wood(),
        "locker": tex_locker(),
    }
    build_all()
    fbx, info, per_template = export()
    images = {k: {kind: os.path.basename(p) for kind, p in v.items()} for k, v in tex.items()}
    files = [fbx] + [p for v in tex.values() for p in v.values()]
    kit = {
        "id": "GYM-REAL-001",
        "fbx": "gym_kit.fbx",
        "axes": "Blender (x, y, z) = Roblox (x, z, -y)。中心・大きさは Roblox の向きの studs。原点 = 各組の底の中心",
        "templates": TEMPLATES,
        "parts": info,
        "tris_per_template": per_template,
        "tris_total": sum(per_template.values()),
        "images": images,
        "sha256": {os.path.basename(f): sha(f) for f in files},
    }
    with open(os.path.join(MESH_OUT, "gym_kit.json"), "w", encoding="utf-8") as fh:
        json.dump(kit, fh, ensure_ascii=False, indent=2)
    write_luau_parts(info)
    print(json.dumps(per_template, ensure_ascii=False))
    print("tris total", kit["tris_total"], "parts", len(info))
    if PREVIEW:
        preview(tex)


if __name__ == "__main__":
    main()
