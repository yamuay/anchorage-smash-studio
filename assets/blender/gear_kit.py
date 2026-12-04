"""GEAR-REAL-001: プレイヤーが着ける装備（グローブ・トランクス・モンコン・パープラチアット）を、実物らしい質感のメッシュと画像にする。

オーナー 2026-12-02「プレイヤーが装着するグローブ、モンコン、パープラチアット、トランクスも実物のような質感を出してください。バリエーションも増やして。」

作る物（形も画像も、このスクリプトで 0 から作る。会社・ブランドのロゴ・文字・実在の商品の写しなし）:
- グローブ: 革のこぶし・親指・手首のマジックテープのベルト・ふちのパイピング（縫い目つき）。左右 2 つ（左は右の鏡）
- トランクス（ムエタイのパンツ）: 高いゴムのウエスト・はばの広いすそ・すその外がわの切れこみ（スリット）。ウエスト 1 つ・足 2 つ
- モンコン: 布を巻いてよった頭の輪と、後ろへのびるしっぽ 1 本（よりの見た目は画像の凹凸と色）
- パープラチアット: 布をよったうでの輪・外がわの結び目・たれる 2 本のはし。左右 2 つ

色のしくみ（Roblox）: SurfaceAppearance の AlphaMode = Overlay。画像の透明な所は MeshPart.Color（プレイヤーがえらんだ色）、
不透明な所は画像の色（白いパイピング・星・波など）。凹凸（NormalMap・OpenGL 向き）と、つや（RoughnessMap）は全部の柄で同じ。
だから、色は何色でも増やせて、柄（画像）だけをアップロードする。

使い方（pip の bpy 5.3 か Blender 4.x/5.x）:
    python -c "import bpy, runpy, sys; sys.argv=['x','--','<出力>']; runpy.run_path('assets/blender/gear_kit.py', run_name='__main__')"
    （blender --background --factory-startup --python assets/blender/gear_kit.py -- <出力フォルダ> でもよい）
    出力フォルダを省くと assets/meshes/gear と assets/textures/gear に書く。--preview をつけると見本の絵も描く（Cycles・CPU）
出力:
    meshes/gear/gear_kit.fbx    8 つのメッシュ（名前は下の MESH_NAMES）。原点 = 体の部品につける点
    meshes/gear/gear_kit.json   三角形・大きさ・中心（Blender の向き）・SHA-256・画像の一覧
    textures/gear/*.png         512×512。<物>_normal・<物>_rough と、柄ごとの <物>_<柄>（色と透明）
    textures/gear/preview_*.png 見本の絵（--preview のとき）
向き: Blender の +Z = Roblox の上、+Y = Roblox の前（-Z）、+X = Roblox の右（+X）。
"""
import hashlib
import json
import math
import os
import sys

import bpy  # bmesh・numpy より先に（pip の bpy）
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PREVIEW = "--preview" in ARGS
ARGS = [a for a in ARGS if not a.startswith("--")]
if ARGS:
    MESH_OUT = TEX_OUT = os.path.abspath(ARGS[0])
else:
    MESH_OUT = os.path.join(HERE, "..", "meshes", "gear")
    TEX_OUT = os.path.join(HERE, "..", "textures", "gear")
os.makedirs(MESH_OUT, exist_ok=True)
os.makedirs(TEX_OUT, exist_ok=True)

RES = 512  # 画像の大きさ
SS = 2  # なめらかにするため、2 倍で描いて縮める
TAU = 2 * math.pi
rng = np.random.default_rng(20261202)


# ============================================================================
# 形（数字は studs。R15 の標準の体: 手 1×0.3×1・下のうで 1×1.05×1・LowerTorso 2×0.4×1・上の足 1×1.22×1・上のうで 1×1.17×1・頭 1.2）
# ============================================================================
def smoothmax(a, b, k):
    h = max(0.0, min(1.0, 0.5 + 0.5 * (a - b) / k))
    return a * h + b * (1 - h) + k * h * (1 - h)


def superellipse(theta, a, b, n):
    """角の丸い四角（n が大きいほど四角）の、角度 theta の点"""
    c, s = math.cos(theta), math.sin(theta)
    x = a * math.copysign(abs(c) ** (2 / n), c)
    y = b * math.copysign(abs(s) ** (2 / n), s)
    return x, y


# ---- グローブ（右手）。原点 = 手の部品の中心。指先（こぶしの打つ面）は -Z
GLOVE = {
    "top": 0.50,  # 手首のふちの高さ
    "cuff_a": 0.56, "cuff_n": 3.0,  # 手首の太さ
    "fist_z": -0.30, "fist_r": 0.80, "fist_sx": 0.90, "fist_sy": 1.12, "fist_dy": 0.14,
    "strap": (0.08, 0.24),  # ベルト（t の範囲・上から 0〜1）
    "seam_t": 0.31,  # 手首とこぶしの境の縫い目
    "rings": 22, "around": 20,
    "thumb": ((-0.34, 0.62, -0.02), (-0.24, 0.80, -0.52), 0.20),  # 親指（始まり・終わり・太さ）右手は手のひら側 -X の前 +Y
}


def glove_profile():
    """上（手首）から下（指先）へ、(z, 半径の割合, 四角さ n) の列と、t（弧の長さの割合）"""
    g = GLOVE
    pts = []
    top, bottom = g["top"], g["fist_z"] - g["fist_r"]
    N = 400
    for i in range(N + 1):
        z = top - (top - bottom) * i / N
        dz = z - g["fist_z"]
        sphere = math.sqrt(max(0.0, g["fist_r"] ** 2 - dz * dz))
        cuff = g["cuff_a"] if z > g["fist_z"] else 0.0
        r = smoothmax(cuff, sphere, 0.22) if z > g["fist_z"] - 0.2 else sphere
        # 手首のふち: 少し内へ丸める
        lip = max(0.0, (z - (top - 0.06)) / 0.06)
        r *= 1 - 0.10 * lip * lip
        w = min(1.0, max(0.0, (g["fist_z"] + 0.25 - z) / 0.45))  # 0 = 手首（四角め）1 = こぶし（まるい）
        n = g["cuff_n"] * (1 - w) + 2.0 * w
        pts.append((z, r, n, w))
    s = [0.0]
    for i in range(1, len(pts)):
        s.append(s[-1] + math.hypot(pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1]))
    total = s[-1]
    return pts, [x / total for x in s], total


GPTS, GT, GLEN = glove_profile()


def glove_at(t):
    """t（0〜1）での z・半径・n・こぶしの割合"""
    i = min(len(GT) - 2, max(0, np.searchsorted(GT, t) - 1))
    f = (t - GT[i]) / max(1e-9, GT[i + 1] - GT[i])
    a, b = GPTS[i], GPTS[i + 1]
    return tuple(a[k] + (b[k] - a[k]) * f for k in range(4))


def glove_point(t, theta):
    g = GLOVE
    z, r, n, w = glove_at(t)
    sx = 1 + (g["fist_sx"] - 1) * w
    sy = 1 + (g["fist_sy"] - 1) * w
    x, y = superellipse(theta, r * sx, r * sy, n)
    y += g["fist_dy"] * w
    # ベルトのところを少しふくらませる
    s0, s1 = g["strap"]
    if s0 < t < s1:
        k = min(1.0, (t - s0) / 0.015, (s1 - t) / 0.015)
        x *= 1 + 0.035 * k
        y *= 1 + 0.035 * k
    return x, y, z


GLOVE_V = 0.86  # 画像の上 86% = こぶしと手首、下 = 親指


# ---- トランクス。ウエスト（LowerTorso の中心が原点）と足（上の足の部品の中心が原点）
TRUNKS = {
    "waist_a": 1.12, "waist_b": 0.62, "waist_n": 5.0, "waist_top": 0.62, "waist_bottom": -0.32, "waist_flare": 1.07,
    "band": 0.42,  # ウエストの上からこの割合がゴム（画像の v 0〜0.12）
    "leg_a": 0.60, "leg_n": 4.0, "leg_top": 0.66, "leg_bottom": -0.30, "leg_flare": 1.38,
    "slit_h": 0.30, "slit_w": 0.42,  # すその切れこみの高さ（割合）・はば（ラジアン）
    "around": 28, "waist_rings": 9, "leg_rings": 11,
}
WAIST_V = (0.0, 0.29)
LEG_V = (0.31, 1.0)


def slit(theta):
    """外がわ（theta = 0）のすその切れこみの高さ（0〜1）"""
    T = TRUNKS
    d = abs(math.atan2(math.sin(theta), math.cos(theta)))
    return T["slit_h"] * max(0.0, 1 - d / (T["slit_w"] / 2)) ** 1.2


# ---- モンコン（頭の輪）。原点 = 輪の中心。半径 0.66・ひもの太さ 0.085（実行時に頭に合わせてのばす）
MONGKOL = {"R": 0.66, "r": 0.085, "along": 64, "around": 8, "tail_len": 0.62, "tail_seg": 10}
# MONGKOL-FIT-001（オーナー 2026-12-04「モンコンを着けるとプレイヤーの頭の後ろにズレているので額に巻くように修正して。
#   モンコンも実物のような形にして前後ろが分かるようにして」）: 形だけ作り直す（画像は R・r・UV が同じなので作り直さない＝上げ直し不要）。
#   - 輪は前（額）が低く、後ろが高いように tilt だけかたむける（本物は額から後頭部の上へななめにかかる）
#   - ひもを太く（rope_r）。前の まん中（額）は布を巻いて少し太い（front_bulge）＝前の目じるし
#   - しっぽは後ろへ長く（tail_len2）、根元が太く先が細い。少し上へそりながら後ろへのびる（本物のモンコンの尾）。先は白い布（画像の V > 0.93）
MONGKOL.update({"tilt": math.radians(12), "rope_r": 0.1, "front_bulge": 0.3, "front_width": 0.34,
                "tail_len2": 0.98, "tail_rise": 0.2, "tail_r0": 1.25, "tail_r1": 0.42, "tail_seg2": 14})
RING_V = (0.0, 0.74)
TAIL_V = (0.78, 1.0)

# ---- パープラチアット（うでの輪・右うで）。原点 = うでの部品の中心。外がわ（+X）に結び目
PRAJIAD = {"a": 0.585, "n": 4.0, "r": 0.075, "along": 40, "around": 6, "tail_len": 0.42}
PJ_RING_V = (0.0, 0.58)
PJ_KNOT_V = (0.62, 0.78)
PJ_TAIL_V = (0.82, 1.0)


# ============================================================================
# メッシュを作る
# ============================================================================
class MeshBuf:
    def __init__(self):
        self.v, self.f, self.uv = [], [], []  # uv は面ごと（頂点の順）

    def grid(self, pos, uv, nu, nv, wrap_u=True, cap_v0=None, cap_v1=None):
        """pos(i, j) → (x,y,z)、uv(i, j) → (u, v_img)。i = 0..nu（wrap なら nu は同じ点）、j = 0..nv"""
        base = len(self.v)
        cols = nu + 1
        for j in range(nv + 1):
            for i in range(nu + 1):
                self.v.append(pos(i, j))
        for j in range(nv):
            for i in range(nu):
                a = base + j * cols + i
                b, c, d = a + 1, a + cols + 1, a + cols
                self.f.append((a, b, c, d))
                self.uv.append([uv(i, j), uv(i + 1, j), uv(i + 1, j + 1), uv(i, j + 1)])
        return base

    def fan(self, center, ring_idx, center_uv, ring_uv, flip=False):
        c = len(self.v)
        self.v.append(center)
        n = len(ring_idx)
        for k in range(n - 1):
            a, b = ring_idx[k], ring_idx[k + 1]
            if flip:
                self.f.append((c, b, a))
                self.uv.append([center_uv, ring_uv[k + 1], ring_uv[k]])
            else:
                self.f.append((c, a, b))
                self.uv.append([center_uv, ring_uv[k], ring_uv[k + 1]])


def to_object(name, buf, mirror_x=False):
    verts = [((-x if mirror_x else x), y, z) for (x, y, z) in buf.v]
    faces = [tuple(reversed(f)) if mirror_x else f for f in buf.f]
    uvs = [list(reversed(u)) if mirror_x else u for u in buf.uv]
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    layer = me.uv_layers.new(name="UVMap")
    li = 0
    for poly, puv in zip(me.polygons, uvs):
        for k in range(poly.loop_total):
            u, vimg = puv[k]
            layer.data[poly.loop_start + k].uv = (u, 1.0 - vimg)
        li += 1
    for p in me.polygons:
        p.use_smooth = True
    me.validate()
    me.update()
    orient_outward(me)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def orient_outward(me):
    """面の表を外へそろえる（Codex PR #229 P2: 格子の作り方で、グローブなどの面が内向きだった。
    Roblox は片面だけ描くので、裏向きだと中が見える）。つながった形（島）ごとに、
    面の向き × （面の中心 − 島の中心）を面積で足し、負なら島ごと裏返す。UV は頂点についてくる"""
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.faces.ensure_lookup_table()
    seen = set()
    flipped = 0
    for f0 in bm.faces:
        if f0.index in seen:
            continue
        island, stack = [], [f0]
        seen.add(f0.index)
        while stack:
            f = stack.pop()
            island.append(f)
            for e in f.edges:
                for g in e.link_faces:
                    if g.index not in seen:
                        seen.add(g.index)
                        stack.append(g)
        area = sum(f.calc_area() for f in island)
        c = sum((f.calc_center_median() * f.calc_area() for f in island), island[0].normal * 0) / max(area, 1e-9)
        score = sum(f.normal.dot(f.calc_center_median() - c) * f.calc_area() for f in island)
        if score < 0:
            bmesh.ops.reverse_faces(bm, faces=island, flip_multires=False)
            flipped += 1
    bm.to_mesh(me)
    bm.free()
    me.update()
    ORIENT_LOG.append((me.name, flipped))


ORIENT_LOG = []


def check_outward(ob):
    """書き出す前の検査: 島ごとの外向きの点数がすべて正"""
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    seen, scores = set(), []
    for f0 in bm.faces:
        if f0.index in seen:
            continue
        island, stack = [], [f0]
        seen.add(f0.index)
        while stack:
            f = stack.pop()
            island.append(f)
            for e in f.edges:
                for g in e.link_faces:
                    if g.index not in seen:
                        seen.add(g.index)
                        stack.append(g)
        area = sum(f.calc_area() for f in island)
        c = sum((f.calc_center_median() * f.calc_area() for f in island), island[0].normal * 0) / max(area, 1e-9)
        scores.append(sum(f.normal.dot(f.calc_center_median() - c) * f.calc_area() for f in island))
    bm.free()
    assert all(x > 0 for x in scores), "%s の面が内向き: %r" % (ob.name, scores)
    return len(scores)


def build_glove():
    g = GLOVE
    nu, nv = g["around"], g["rings"]
    # t の配り方: 縫い目とベルトのあたりを細かく
    ts = [0.0] + [((j / nv) ** 1.05) for j in range(1, nv)] + [0.985]

    def theta(i):
        return (i / nu) * TAU - math.pi  # u = 0 → -X（右手の手のひら）・u = 0.5 → +X（手の甲）

    buf = MeshBuf()
    buf.grid(lambda i, j: glove_point(ts[j], theta(i % nu)),
             lambda i, j: (i / nu, ts[j] * GLOVE_V), nu, nv)
    cols = nu + 1
    # 指先のふた
    last = [nv * cols + i for i in range(nu + 1)]
    tip = glove_point(1.0, 0)
    buf.fan((0.0, GLOVE["fist_dy"], tip[2]), last, (0.5, GLOVE_V), [(i / nu, ts[-1] * GLOVE_V) for i in range(nu + 1)])
    # 手首の口のふた（中は見えないので、少し下げた平らなふた）
    first = list(range(nu + 1))
    buf.fan((0.0, 0.0, g["top"] - 0.08), first, (0.5, 0.0), [(i / nu, 0.0) for i in range(nu + 1)], flip=True)
    # 親指（カプセル）
    (p0, p1, tr) = g["thumb"]
    p0, p1 = np.array(p0), np.array(p1)
    axis = p1 - p0
    L = np.linalg.norm(axis)
    ax = axis / L
    side = np.cross(ax, np.array([1.0, 0, 0]))
    side /= np.linalg.norm(side)
    up = np.cross(side, ax)
    tn, tv = 10, 10

    def thumb_pos(i, j):
        s = j / tv  # 0 = 付け根 1 = 先
        ang = (i / tn) * TAU
        # 先を丸く（カプセルの半球）、付け根は少し細く、こぶしにうまる
        if s > 0.7:
            k = (s - 0.7) / 0.3
            rad = tr * math.sqrt(max(0.0, 1 - k * k))
            along = 0.7 * L + k * tr
        else:
            rad = tr * (0.8 + 0.2 * s / 0.7)
            along = s / 0.7 * 0.7 * L
        p = p0 + ax * along + (side * math.cos(ang) + up * math.sin(ang)) * rad
        return tuple(p)

    buf.grid(lambda i, j: thumb_pos(i % tn, j),
             lambda i, j: (i / tn, GLOVE_V + 0.02 + (j / tv) * (1 - GLOVE_V - 0.04)), tn, tv)
    return buf


def build_waist():
    T = TRUNKS
    nu, nv = T["around"], T["waist_rings"]
    buf = MeshBuf()

    def pos(i, j):
        th = (i % nu) / nu * TAU - math.pi
        s = j / nv
        z = T["waist_top"] + (T["waist_bottom"] - T["waist_top"]) * s
        f = 1 + (T["waist_flare"] - 1) * max(0.0, (s - T["band"]) / (1 - T["band"])) ** 1.5
        x, y = superellipse(th, T["waist_a"] * f, T["waist_b"] * f, T["waist_n"])
        return (x, y, z)

    buf.grid(pos, lambda i, j: (i / nu, WAIST_V[0] + (WAIST_V[1] - WAIST_V[0]) * j / nv), nu, nv)
    # 上のふちを内へ折り返す（上から見て、すき間が見えないように）
    cols = nu + 1
    first = list(range(nu + 1))
    buf.fan((0.0, 0.0, T["waist_top"] - 0.02), first, (0.5, 0.0), [(i / nu, 0.0) for i in range(nu + 1)], flip=True)
    return buf


def build_leg():
    """右足。外がわ = +X（u = 0.5）"""
    T = TRUNKS
    nu, nv = T["around"], T["leg_rings"]
    buf = MeshBuf()
    H = T["leg_top"] - T["leg_bottom"]

    def pos(i, j):
        th = (i % nu) / nu * TAU - math.pi
        s = j / nv
        zb = T["leg_bottom"] + slit(th) * H
        z = T["leg_top"] + (zb - T["leg_top"]) * s
        f = 1 + (T["leg_flare"] - 1) * s ** 1.3
        x, y = superellipse(th, T["leg_a"] * f, T["leg_a"] * f, T["leg_n"] * (1 - 0.4 * s))
        return (x, y, z)

    buf.grid(pos, lambda i, j: (i / nu, LEG_V[0] + (LEG_V[1] - LEG_V[0]) * j / nv), nu, nv)
    return buf


def tube_along(buf, path, radius, around, u_range, v_range, closed=False):
    """path = [(点, 進む向き)]。u = 道にそって・v = 太さのまわり"""
    n = len(path)
    pts = []
    for k, (p, t) in enumerate(path):
        t = t / np.linalg.norm(t)
        ref = np.array([0, 0, 1.0]) if abs(t[2]) < 0.9 else np.array([1.0, 0, 0])
        a = np.cross(t, ref)
        a /= np.linalg.norm(a)
        b = np.cross(t, a)
        pts.append((p, a, b))

    def pos(i, j):
        p, a, b = pts[j % n] if closed else pts[j]
        ang = (i % around) / around * TAU
        r = radius(j) if callable(radius) else radius
        return tuple(p + (a * math.cos(ang) + b * math.sin(ang)) * r)

    nv = n if closed else n - 1
    return buf.grid(pos, lambda i, j: (u_range[0] + (u_range[1] - u_range[0]) * j / nv,
                                       v_range[0] + (v_range[1] - v_range[0]) * i / around), around, nv)


def build_mongkol():
    """MONGKOL-FIT-001: 額に巻く輪（前が低く後ろが高い）＋ 前の布の巻き ＋ 後ろへ長くのびる尾。
    原点 = 輪の中心。+Y = 前（Roblox の -Z）。UV のわり当て（RING_V・TAIL_V）は前と同じなので、画像はそのまま使える"""
    M = MONGKOL
    buf = MeshBuf()
    N = M["along"]
    c, s = math.cos(M["tilt"]), math.sin(M["tilt"])

    def tilt(v):
        # X の軸のまわりに回す: 後ろ（y < 0）が上がる
        return np.array([v[0], c * v[1] + s * v[2], -s * v[1] + c * v[2]])

    normal = tilt(np.array([0, 0, 1.0]))
    around = M["around"]
    pts = []
    for k in range(N):
        a = k / N * TAU
        p = tilt(np.array([M["R"] * math.cos(a), M["R"] * math.sin(a), 0.0]))
        radial = tilt(np.array([math.cos(a), math.sin(a), 0.0]))
        # 前（a = 90 度 = +Y）からの角度。前のまん中だけ、布を巻いて太い
        d = math.atan2(math.sin(a - math.pi / 2), math.cos(a - math.pi / 2))
        r = M["rope_r"] * (1 + M["front_bulge"] * math.exp(-(d / M["front_width"]) ** 2))
        pts.append((p, radial, normal, r))

    def rpos(i, j):
        p, a, b, r = pts[j % N]
        ang = (i % around) / around * TAU
        return tuple(p + (a * math.cos(ang) + b * math.sin(ang)) * r)

    buf.grid(lambda i, j: rpos(j, i), lambda i, j: (i / N, RING_V[0] + (RING_V[1] - RING_V[0]) * j / around), N, around)
    # 尾: 輪の後ろ（Roblox の +Z = Blender の -Y）の少し内から、後ろへのびて少し上へそる。根元は太く、先は細い
    S = M["tail_seg2"]
    L, rise = M["tail_len2"], M["tail_rise"]
    root = tilt(np.array([0.0, -M["R"] + 0.03, 0.0]))
    tpath = []
    for k in range(S + 1):
        t = k / S
        p = root + np.array([0.0, -L * t, rise * t * t])
        tang = np.array([0.0, -L, 2 * rise * t])
        tpath.append((p, tang))
    tube_along(buf, tpath, lambda j: M["rope_r"] * (M["tail_r0"] - (M["tail_r0"] - M["tail_r1"]) * (j / S) ** 1.2), 8,
               (0.0, 1.0), TAU_V(TAIL_V))
    # 尾の先のふた
    last = list(range(len(buf.v) - 9, len(buf.v)))
    tip = tpath[-1][0] + np.array([0, -0.03, 0.006])
    buf.fan(tuple(tip), last, (1.0, TAIL_V[1]), [(1.0, TAIL_V[0] + (TAIL_V[1] - TAIL_V[0]) * i / 8) for i in range(9)])
    return buf


def TAU_V(r):
    return r


def build_prajiad():
    P = PRAJIAD
    buf = MeshBuf()
    N = P["along"]
    around = P["around"]
    pts = []
    for k in range(N):
        a = k / N * TAU
        x, y = superellipse(a, P["a"], P["a"], P["n"])
        x2, y2 = superellipse(a + 0.01, P["a"], P["a"], P["n"])
        t = np.array([x2 - x, y2 - y, 0.0])
        t /= np.linalg.norm(t)
        nrm = np.cross(t, np.array([0, 0, 1.0]))
        pts.append((np.array([x, y, 0.0]), nrm, np.array([0, 0, 1.0])))

    def rpos(i, j):
        p, a, b = pts[j % N]
        ang = (i % around) / around * TAU
        # 布をよったので少しひらたい（上下に長い）
        return tuple(p + a * math.cos(ang) * P["r"] * 0.8 + b * math.sin(ang) * P["r"] * 1.15)

    buf.grid(lambda i, j: rpos(j, i), lambda i, j: (i / N, PJ_RING_V[0] + (PJ_RING_V[1] - PJ_RING_V[0]) * j / around), N, around)
    # 結び目（外がわ +X）: つぶれた玉
    kc = np.array([P["a"] + 0.05, 0.0, -0.01])
    kn_u, kn_v = 10, 6
    kr = (0.10, 0.13, 0.11)

    def kpos(i, j):
        th = (i % kn_u) / kn_u * TAU
        ph = j / kn_v * math.pi
        return (kc[0] + kr[0] * math.sin(ph) * math.cos(th) * 0.8, kc[1] + kr[1] * math.sin(ph) * math.sin(th),
                kc[2] + kr[2] * math.cos(ph))

    buf.grid(kpos, lambda i, j: (i / kn_u, PJ_KNOT_V[0] + (PJ_KNOT_V[1] - PJ_KNOT_V[0]) * j / kn_v), kn_u, kn_v)
    # たれる 2 本のはし（前と後ろへ少しひらく）
    for side, u0 in ((1, 0.0), (-1, 0.5)):
        S = 6
        tp = []
        for k in range(S + 1):
            s = k / S
            p = kc + np.array([0.04 + 0.03 * s, side * (0.03 + 0.07 * s), -0.06 - s * P["tail_len"]])
            tp.append((p, np.array([0.05, side * 0.15, -1.0])))
        base = tube_along(buf, tp, lambda j: P["r"] * (0.95 - 0.35 * j / S), 6, (u0, u0 + 0.45), PJ_TAIL_V)
    return buf


MESH_NAMES = ["Gear_Glove_R", "Gear_Glove_L", "Gear_TrunksWaist", "Gear_TrunksLeg_R", "Gear_TrunksLeg_L",
              "Gear_Mongkol2", "Gear_PraJiad_R", "Gear_PraJiad_L"]


def build_all():
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)
    glove, leg, pj = build_glove(), build_leg(), build_prajiad()
    objs = {
        "Gear_Glove_R": to_object("Gear_Glove_R", glove),
        "Gear_Glove_L": to_object("Gear_Glove_L", glove, mirror_x=True),
        "Gear_TrunksWaist": to_object("Gear_TrunksWaist", build_waist()),
        "Gear_TrunksLeg_R": to_object("Gear_TrunksLeg_R", leg),
        "Gear_TrunksLeg_L": to_object("Gear_TrunksLeg_L", leg, mirror_x=True),
        "Gear_Mongkol2": to_object("Gear_Mongkol2", build_mongkol()),  # MONGKOL-FIT-001: 新しい形は名前を変えた（前の見本と取りちがえない）
        "Gear_PraJiad_R": to_object("Gear_PraJiad_R", pj),
        "Gear_PraJiad_L": to_object("Gear_PraJiad_L", pj, mirror_x=True),
    }
    return objs


# ============================================================================
# 画像（numpy）。行 0 = 画像の上 = v_img 0
# ============================================================================
def value_noise(h, w, cells, seed):
    r = np.random.default_rng(seed)
    gy, gx = cells
    g = r.random((gy + 1, gx + 1))
    g[:, -1] = g[:, 0]  # 横はつながる
    yy = np.linspace(0, gy, h, endpoint=False)
    xx = np.linspace(0, gx, w, endpoint=False)
    y0 = np.floor(yy).astype(int)
    x0 = np.floor(xx).astype(int)
    fy = (yy - y0)[:, None]
    fx = (xx - x0)[None, :]
    fy = fy * fy * (3 - 2 * fy)
    fx = fx * fx * (3 - 2 * fx)
    a = g[y0][:, x0]
    b = g[y0][:, x0 + 1]
    c = g[y0 + 1][:, x0]
    d = g[y0 + 1][:, x0 + 1]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def fbm(h, w, base, octaves, seed):
    out = np.zeros((h, w))
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        out += amp * value_noise(h, w, (base[0] * 2 ** o, base[1] * 2 ** o), seed + o)
        tot += amp
        amp *= 0.5
    return out / tot


def height_to_normal(hgt, strength, wrap_x=True):
    """OpenGL（緑 = 上）の NormalMap。hgt は 0〜1"""
    if wrap_x:
        dx = (np.roll(hgt, -1, axis=1) - np.roll(hgt, 1, axis=1)) * 0.5
    else:
        dx = np.gradient(hgt, axis=1)
    dy = np.gradient(hgt, axis=0)  # 行が増える = 画像の下へ = v が減る
    nx = -dx * strength
    ny = dy * strength
    nz = np.ones_like(hgt)
    l = np.sqrt(nx * nx + ny * ny + nz * nz)
    n = np.stack([nx / l, ny / l, nz / l], axis=-1)
    return ((n * 0.5 + 0.5) * 255).clip(0, 255).astype(np.uint8)


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def line_mask(d, width, aa):
    """d = 線からのきょり（同じ単位）"""
    return 1 - smoothstep(width * 0.5, width * 0.5 + aa, np.abs(d))


def poly_inside(px, py, poly):
    """多角形の中か（ray casting・numpy）"""
    inside = np.zeros(px.shape, dtype=bool)
    n = len(poly)
    j = n - 1
    for i in range(n):
        xi, yi = poly[i]
        xj, yj = poly[j]
        cond = ((yi > py) != (yj > py)) & (px < (xj - xi) * (py - yi) / (yj - yi + 1e-12) + xi)
        inside ^= cond
        j = i
    return inside.astype(float)


def star_poly(cx, cy, r_out, r_in, rot=0.0, points=5):
    pts = []
    for k in range(points * 2):
        r = r_out if k % 2 == 0 else r_in
        a = rot + math.pi / 2 + k * math.pi / points
        pts.append((cx + r * math.cos(a), cy - r * math.sin(a)))
    return pts


def save_rgba(name, rgb, alpha):
    img = np.concatenate([rgb, alpha[..., None]], axis=-1)
    img = (img * 255).clip(0, 255).astype(np.uint8)
    im = Image.fromarray(img, "RGBA").resize((RES, RES), Image.LANCZOS)
    path = os.path.join(TEX_OUT, name + ".png")
    im.save(path, optimize=True)
    return path


def save_gray(name, arr):
    im = Image.fromarray((arr * 255).clip(0, 255).astype(np.uint8), "L").resize((RES, RES), Image.LANCZOS)
    path = os.path.join(TEX_OUT, name + ".png")
    im.save(path, optimize=True)
    return path


def save_normal(name, hgt, strength):
    n = height_to_normal(hgt, strength * SS)
    im = Image.fromarray(n, "RGB").resize((RES, RES), Image.LANCZOS)
    path = os.path.join(TEX_OUT, name + ".png")
    im.save(path, optimize=True)
    return path


class Painter:
    """色を重ねる（下から順に）。rgb と alpha（0〜1）"""

    def __init__(self, h, w):
        self.rgb = np.ones((h, w, 3))
        self.a = np.zeros((h, w))

    def put(self, mask, color, opacity=1.0):
        m = np.clip(mask * opacity, 0, 1)
        c = np.array(color, dtype=float) / 255.0
        self.rgb = self.rgb * (1 - m[..., None]) + c * m[..., None]
        self.a = self.a + m * (1 - self.a)


def dilate(mask, r):
    mask = np.asarray(mask, dtype=float)
    out = mask.copy()
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            if dx * dx + dy * dy <= r * r:
                out = np.maximum(out, np.roll(np.roll(mask, dy, axis=0), dx, axis=1))
    return out


def blur(a, r):
    out = a.copy()
    for axis in (0, 1):
        acc = np.zeros_like(out)
        for d in range(-r, r + 1):
            acc += np.roll(out, d, axis=axis)
        out = acc / (2 * r + 1)
    return out


# ---- グローブの画像
def glove_textures():
    H = W = RES * SS
    rows = (np.arange(H) + 0.5) / H
    cols = (np.arange(W) + 0.5) / W
    U, V = np.meshgrid(cols, rows)
    body = V < GLOVE_V
    t = np.clip(V / GLOVE_V, 0, 1)
    # 面の上の長さ（studs）: 横 = u × まわりの長さ、たて = t × 全長
    circ = np.array([TAU * max(0.9, glove_at(x)[1]) * 0.98 for x in np.clip(rows / GLOVE_V, 0, 1)])[:, None]
    xs = (U - 0.5) * circ  # 手の甲のまん中が 0
    ys = t * GLEN
    px_per_stud = H * GLOVE_V / GLEN
    g = GLOVE
    s0, s1 = g["strap"]
    # 高さ
    grain = fbm(H, W, (40, 40), 4, 11) * 0.5 + fbm(H, W, (160, 160), 2, 13) * 0.5
    hgt = 0.5 + (grain - 0.5) * 0.10
    # 革の大きなしわ（手首とこぶしのつなぎ目に横のしわ）
    wr = fbm(H, W, (6, 3), 3, 17)
    crease = np.sin((t * 34 + wr * 3) * TAU) * smoothstep(0.32, 0.40, t) * (1 - smoothstep(0.42, 0.52, t))
    hgt += crease * 0.05
    # ベルト（マジックテープ）: 一段高い板・ふちの縫い目
    strap = smoothstep(s0, s0 + 0.008, t) * (1 - smoothstep(s1 - 0.008, s1, t))
    hgt += strap * 0.18
    strap_t = (t - s0) * GLEN
    strap_b = (s1 - t) * GLEN
    stitch_dash = (np.sin(xs / 0.045 * math.pi) > 0.2).astype(float)
    stitch = (line_mask(strap_t - 0.035, 0.012, 0.006) + line_mask(strap_b - 0.035, 0.012, 0.006)) * stitch_dash * strap
    hgt -= stitch * 0.08
    # 手首とこぶしの境のパイピング（まるいすじ）と縫い目
    seam_d = (t - g["seam_t"]) * GLEN
    piping_ring = np.exp(-(seam_d / 0.022) ** 2)
    hgt += piping_ring * 0.22
    ring_stitch = line_mask(seam_d + 0.05, 0.012, 0.006) * (np.sin(xs / 0.04 * math.pi) > 0.2)
    hgt -= ring_stitch * 0.06
    # 手のひらの板をかこむパイピング（横 2 本: 手のひら側の u = 0.25・0.75 あたり）
    side_d = np.minimum(np.abs(U - 0.25), np.abs(U - 0.75)) * circ
    side_on = smoothstep(g["seam_t"], g["seam_t"] + 0.02, t) * (1 - smoothstep(0.84, 0.88, t))
    piping_side = np.exp(-(side_d / 0.022) ** 2) * side_on
    hgt += piping_side * 0.22
    side_stitch = line_mask(side_d - 0.05, 0.012, 0.006) * side_on * (np.sin(ys / 0.04 * math.pi) > 0.2)
    hgt -= side_stitch * 0.06
    # 手首のふちのパイピング
    lip = np.exp(-((t - 0.015) * GLEN / 0.02) ** 2)
    hgt += lip * 0.18
    # 親指のあたり（下の帯）: 革のしぼだけ＋付け根の縫い目
    thumb_seam = (~body) & (np.abs(V - (GLOVE_V + 0.03)) < 0.004)
    hgt[thumb_seam] -= 0.05
    normal = save_normal("glove_normal", np.clip(hgt, 0, 1), 9.0)
    # つや: 革 0.40 前後・ベルト 0.62・パイピング 0.32
    rough = 0.42 + (grain - 0.5) * 0.12
    rough = rough * (1 - strap) + 0.62 * strap
    rough = rough * (1 - piping_ring - piping_side).clip(0, 1) + 0.30 * (piping_ring + piping_side).clip(0, 1)
    rp = save_gray("glove_rough", rough)

    piping_mask = np.clip(np.exp(-(seam_d / 0.024) ** 2) + np.exp(-(side_d / 0.024) ** 2) * side_on + lip, 0, 1)
    piping_mask = smoothstep(0.35, 0.6, piping_mask)
    stitches = np.clip(stitch + ring_stitch * 1.0 + side_stitch, 0, 1)
    pats = {}

    def base(p):
        p.put(piping_mask, (248, 246, 240))  # 白いパイピング
        p.put(stitches, (235, 232, 222), 0.85)

    def outline_put(p, inside, color, ow=3):
        inside = np.asarray(inside, dtype=float)
        ring = np.clip(dilate(inside, ow) - inside, 0, 1)
        p.put(ring, (34, 34, 46))
        p.put(inside, color)

    # 無地
    p = Painter(H, W)
    base(p)
    pats["plain"] = save_rgba("glove_plain", p.rgb, p.a)
    # 星（手の甲に大きな星・ベルトに小さな星）
    p = Painter(H, W)
    base(p)
    big = poly_inside(xs, ys, star_poly(0.0, 1.20, 0.34, 0.15, 0.0))
    small = sum(poly_inside(xs, ys, star_poly(x, (s0 + s1) / 2 * GLEN, 0.085, 0.037)) for x in (-0.38, 0.0, 0.38))
    outline_put(p, np.clip(big + small, 0, 1) * body, (255, 206, 60), 4)
    pats["star"] = save_rgba("glove_star", p.rgb, p.a)
    # いなずま（手の甲）
    p = Painter(H, W)
    base(p)
    bolt = [(-0.10, 0.82), (0.14, 0.82), (0.03, 1.10), (0.20, 1.10), (-0.12, 1.62), (-0.02, 1.25), (-0.18, 1.25)]
    outline_put(p, poly_inside(xs, ys, bolt) * body, (255, 228, 70), 4)
    pats["bolt"] = save_rgba("glove_bolt", p.rgb, p.a)
    # 波（手首に白と水色の波・福岡の海）
    p = Painter(H, W)
    base(p)
    cuff_zone = (t < g["seam_t"] - 0.02) & body
    wave1 = (ys > 0.33 + 0.045 * np.sin(xs / 0.30 * TAU)).astype(float)
    wave2 = (ys > 0.43 + 0.045 * np.sin(xs / 0.30 * TAU + 1.6)).astype(float)
    p.put(wave1 * cuff_zone * (1 - strap), (250, 250, 250))
    p.put(wave2 * cuff_zone * (1 - strap), (90, 190, 240))
    p.put(line_mask(ys - (0.33 + 0.045 * np.sin(xs / 0.30 * TAU)), 0.012, 0.006) * cuff_zone * (1 - strap), (40, 70, 120))
    pats["wave"] = save_rgba("glove_wave", p.rgb, p.a)
    # ツートン（手首を白に）
    p = Painter(H, W)
    cuff = (1 - smoothstep(g["seam_t"] - 0.01, g["seam_t"], t)) * body
    p.put(cuff, (246, 246, 244))
    p.put(strap * body, (30, 32, 40))  # ベルトは黒
    base(p)
    pats["twotone"] = save_rgba("glove_twotone", p.rgb, p.a)
    return {"normal": normal, "rough": rp, "patterns": pats}


# ---- トランクスの画像
def trunks_textures():
    H = W = RES * SS
    rows = (np.arange(H) + 0.5) / H
    cols = (np.arange(W) + 0.5) / W
    U, V = np.meshgrid(cols, rows)
    T = TRUNKS
    waist = V < WAIST_V[1]
    leg = V >= LEG_V[0]
    sw = np.clip((V - WAIST_V[0]) / (WAIST_V[1] - WAIST_V[0]), 0, 1)  # 0 = ウエストの上
    sl = np.clip((V - LEG_V[0]) / (LEG_V[1] - LEG_V[0]), 0, 1)  # 0 = 足の上・1 = すそ
    WC, WH = 6.6, T["waist_top"] - T["waist_bottom"]
    LC, LH = 5.4, T["leg_top"] - T["leg_bottom"]
    xs = np.where(waist, (U - 0.5) * WC, (U - 0.5) * LC)  # 足: 0 = 外がわ
    ys = np.where(waist, sw * WH, sl * LH)
    theta = U * TAU - math.pi
    slit_h = np.vectorize(slit)(theta)  # すその切れこみ（割合）
    # 足のすそからのきょり（切れこみにそって）: 足の v は、すそ = 1 で、切れこみの高さだけ上がっている
    hem_d = (1 - sl) * LH  # すその線からの長さ（メッシュのすそが切れこみにそうので、画像ではまっすぐ）
    # 高さ
    weave = (np.sin(xs / 0.012 * math.pi) * np.sin(ys / 0.012 * math.pi)) * 0.5 + 0.5
    hgt = 0.5 + (weave - 0.5) * 0.02 + (fbm(H, W, (8, 8), 3, 31) - 0.5) * 0.05
    band = waist & (sw < T["band"])
    ribs = np.sin(ys / 0.035 * math.pi) * 0.5 + 0.5
    hgt += band * (0.12 + ribs * 0.10)
    band_edge = waist & (np.abs(sw - T["band"]) * WH < 0.03)
    hgt -= band_edge * 0.10
    stitch_band = waist & line_mask((sw - T["band"]) * WH - 0.045, 0.012, 0.006).astype(bool) & (np.sin(xs / 0.04 * math.pi) > 0.2)
    hgt -= stitch_band * 0.05
    hem = leg & (hem_d < 0.05)
    hgt += hem * 0.06
    hem_stitch = leg & (line_mask(hem_d - 0.07, 0.012, 0.006) > 0.5) & (np.sin(xs / 0.04 * math.pi) > 0.2)
    hgt -= hem_stitch * 0.05
    # しわ（すそのほうへ、たてに流れる布のしわ）
    folds = fbm(H, W, (14, 2), 3, 37)
    hgt += leg * (folds - 0.5) * 0.25 * sl
    normal = save_normal("trunks_normal", np.clip(hgt, 0, 1), 7.0)
    rough = 0.24 + (fbm(H, W, (30, 30), 2, 41) - 0.5) * 0.08 + leg * (folds - 0.5) * 0.06
    rough = np.where(band, 0.62, rough)
    rp = save_gray("trunks_rough", rough)

    def outline_put(p, inside, color, ow=3):
        inside = np.asarray(inside, dtype=float)
        ring = np.clip(dilate(inside, ow) - inside, 0, 1)
        p.put(ring, (34, 34, 46))
        p.put(inside, color)

    def base(p):
        # ゴムの上下に白い細い線・すその白いふち（切れこみにもそう）
        p.put(waist * (line_mask(sw * WH - 0.04, 0.025, 0.008) + line_mask((sw - T["band"]) * WH + 0.04, 0.025, 0.008)), (250, 250, 248))
        p.put(leg * line_mask(hem_d - 0.035, 0.05, 0.01), (250, 250, 248))

    pats = {}
    p = Painter(H, W)
    base(p)
    pats["plain"] = save_rgba("trunks_plain", p.rgb, p.a)
    # サイドライン（外がわに白と金のたての線・ウエストにも）
    p = Painter(H, W)
    base(p)
    p.put(leg * line_mask(xs - 0.42, 0.10, 0.01), (250, 250, 248))
    p.put(leg * line_mask(xs - 0.58, 0.05, 0.01), (240, 190, 50))
    p.put(leg * line_mask(xs + 0.42, 0.10, 0.01), (250, 250, 248))
    p.put(leg * line_mask(xs + 0.58, 0.05, 0.01), (240, 190, 50))
    p.put(band * line_mask(ys - T["band"] * WH * 0.5, 0.06, 0.01), (240, 190, 50))
    pats["side"] = save_rgba("trunks_side", p.rgb, p.a)
    # 星（足の前の外がわに大きな星・ゴムに小さな星の列）
    p = Painter(H, W)
    base(p)
    star = poly_inside(xs, ys, star_poly(0.95, 0.42, 0.30, 0.13)) + poly_inside(xs, ys, star_poly(-0.95, 0.42, 0.30, 0.13))
    stars = sum(poly_inside(xs, ys, star_poly(x, T["band"] * WH * 0.5, 0.09, 0.04)) for x in np.arange(-3.0, 3.01, 0.5))
    outline_put(p, np.clip(star * leg + stars * band, 0, 1), (255, 206, 60), 3)
    pats["star"] = save_rgba("trunks_star", p.rgb, p.a)
    # 波（すそに白と水色の波）
    p = Painter(H, W)
    base(p)
    w1 = (hem_d < 0.36 + 0.05 * np.sin(xs / 0.55 * TAU)).astype(float)
    w2 = (hem_d < 0.22 + 0.05 * np.sin(xs / 0.55 * TAU + 1.7)).astype(float)
    p.put(leg * w1, (250, 250, 250))
    p.put(leg * w2, (90, 190, 240))
    p.put(leg * line_mask(hem_d - (0.36 + 0.05 * np.sin(xs / 0.55 * TAU)), 0.02, 0.008), (40, 70, 120))
    p.put(band * line_mask(ys - T["band"] * WH * 0.5 - 0.03 * np.sin(xs / 0.4 * TAU), 0.05, 0.01), (250, 250, 250))
    base(p)
    pats["wave"] = save_rgba("trunks_wave", p.rgb, p.a)
    # ほのお（すそから上へ）
    p = Painter(H, W)
    n = fbm(H, W, (12, 4), 3, 53)
    flame_h = 0.30 + 0.28 * (0.5 + 0.5 * np.sin(xs / 0.42 * TAU)) * (0.6 + 0.8 * n)
    outer = (leg & (hem_d < flame_h)).astype(float)
    inner = (leg & (hem_d < flame_h * 0.6)).astype(float)
    ring = np.clip(dilate(outer, 3) - outer, 0, 1) * leg
    p.put(ring, (40, 30, 30))
    p.put(outer, (250, 120, 30))
    p.put(inner, (255, 214, 60))
    base(p)
    pats["flame"] = save_rgba("trunks_flame", p.rgb, p.a)
    return {"normal": normal, "rough": rp, "patterns": pats}


# ---- モンコンとパープラチアットの画像（布をよったひも）
def rope_textures(prefix, ring_v, tail_vs, R, r, twists, patterns):
    H = W = RES * SS
    rows = (np.arange(H) + 0.5) / H
    cols = (np.arange(W) + 0.5) / W
    U, V = np.meshgrid(cols, rows)
    ring = (V >= ring_v[0]) & (V < ring_v[1])
    sv = np.where(ring, (V - ring_v[0]) / (ring_v[1] - ring_v[0]), 0.0)
    tails = np.zeros_like(U, dtype=bool)
    tv = np.zeros_like(U)
    for (a, b) in tail_vs:
        m = (V >= a) & (V < b)
        tails |= m
        tv = np.where(m, (V - a) / (b - a), tv)
    # よりの位相（輪: 輪にそって twists 回・ひものまわりで 1 回）
    phase_ring = (U * twists + sv * 2.0) % 1.0
    phase_tail = (U * twists * 0.35 + tv * 2.0) % 1.0
    phase = np.where(ring, phase_ring, np.where(tails, phase_tail, (U * 6 + V * 6) % 1.0))
    strand = (phase % 0.5) / 0.5  # 2 本のより糸
    which = (phase < 0.5).astype(float)  # 1 = 1 本目
    groove = np.abs(np.sin(strand * math.pi))  # より糸のふくらみ
    cloth = fbm(H, W, (64, 64), 2, 61)
    weave = (np.sin(U * W / 3.0 * math.pi) * np.sin(V * H / 3.0 * math.pi)) * 0.5 + 0.5
    hgt = 0.25 + groove * 0.55 + (cloth - 0.5) * 0.10 + (weave - 0.5) * 0.04
    normal = save_normal(prefix + "_normal", np.clip(hgt, 0, 1), 6.0)
    rough = 0.78 + (cloth - 0.5) * 0.12 - groove * 0.05
    rp = save_gray(prefix + "_rough", rough)
    pats = {}
    for name, painter in patterns.items():
        p = Painter(H, W)
        painter(p, which, strand, groove, U, V, ring, tails)
        pats[name] = save_rgba(prefix + "_" + name, p.rgb, p.a)
    return {"normal": normal, "rough": rp, "patterns": pats}


def mongkol_textures():
    def strand_color(color):
        def paint(p, which, strand, groove, U, V, ring, tails):
            # 1 本目のより糸だけ画像の色（2 本目はプレイヤーの色 = 透明）。かげ（みぞ）は少し暗く
            shade = 0.82 + 0.18 * groove
            m = which
            c = np.array(color) / 255.0
            p.rgb = np.ones(p.rgb.shape) * c * shade[..., None]
            p.a = np.clip(m * smoothstep(0.02, 0.10, strand) * (1 - smoothstep(0.90, 0.98, strand)) + m * 0.9, 0, 1)
            # しっぽの先は布でまとめた白（全部の柄で同じ）
            wrap = tails & (V > 0.93)
            p.put(wrap.astype(float), (246, 244, 236))
        return paint

    def gold_thread(p, which, strand, groove, U, V, ring, tails):
        strand_color((250, 248, 240))(p, which, strand, groove, U, V, ring, tails)
        # 2 本目に金の細い糸を巻く
        thread = (1 - which) * line_mask(((strand * 3) % 1.0) - 0.5, 0.18, 0.08)
        p.put(thread, (238, 192, 64))

    return rope_textures("mongkol", RING_V, [TAIL_V], MONGKOL["R"], MONGKOL["r"], 20, {
        "white": strand_color((250, 248, 240)),
        "gold": gold_thread,
        "black": strand_color((40, 40, 48)),
    })


def prajiad_textures():
    def plain(p, *a):
        pass

    def stripes(p, which, strand, groove, U, V, ring, tails):
        p.put(line_mask(strand - 0.5, 0.16, 0.06), (250, 248, 240))

    def checker(p, which, strand, groove, U, V, ring, tails):
        # タイの格子の布（パーカオマーのような）: 白い線のます目を半分すかして重ねる
        gx = line_mask(((U * 48) % 1.0) - 0.5, 0.22, 0.06)
        gy = line_mask(((V * 24) % 1.0) - 0.5, 0.22, 0.06)
        p.put(np.clip(gx + gy, 0, 1), (250, 248, 240), 0.55)
        p.put(gx * gy, (250, 248, 240), 0.9)

    def gold(p, which, strand, groove, U, V, ring, tails):
        p.put(which * line_mask(strand - 0.5, 0.12, 0.05), (238, 192, 64))

    return rope_textures("prajiad", PJ_RING_V, [PJ_KNOT_V, PJ_TAIL_V], PRAJIAD["a"], PRAJIAD["r"], 14, {
        "plain": plain, "stripes": stripes, "checker": checker, "gold": gold,
    })


# ============================================================================
# 書き出し
# ============================================================================
def sha(path):
    return hashlib.sha256(open(path, "rb").read()).hexdigest()


def export(objs):
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objs.values():
        ob.select_set(True)
    path = os.path.join(MESH_OUT, "gear_kit.fbx")
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"MESH"}, axis_forward="-Y", axis_up="Z",
                             global_scale=0.01, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE", mesh_smooth_type="FACE",
                             use_tspace=True, use_mesh_modifiers=False, add_leaf_bones=False, bake_anim=False, path_mode="STRIP")
    data = open(path, "rb").read()
    for bad in (b"/home/", b"/root", b"/tmp/", b"C:\\Users", b"/Users/", b".png"):
        assert bad not in data, "FBX に PC の場所か画像が入った: %r" % bad
    info = {}
    total = 0
    for name in MESH_NAMES:
        ob = objs[name]
        islands = check_outward(ob)
        me = ob.data
        tris = sum(len(p.vertices) - 2 for p in me.polygons)
        total += tris
        xs = [v.co.x for v in me.vertices]
        ys = [v.co.y for v in me.vertices]
        zs = [v.co.z for v in me.vertices]
        mn, mx = (min(xs), min(ys), min(zs)), (max(xs), max(ys), max(zs))
        info[name] = {
            "tris": tris,
            "islands_outward": islands,
            "min": [round(x, 4) for x in mn], "max": [round(x, 4) for x in mx],
            # Roblox の向き（x, z, -y）での中心と大きさ（原点からのずれ）
            "roblox_center": [round((mn[0] + mx[0]) / 2, 4), round((mn[2] + mx[2]) / 2, 4), round(-(mn[1] + mx[1]) / 2, 4)],
            "roblox_size": [round(mx[0] - mn[0], 4), round(mx[2] - mn[2], 4), round(mx[1] - mn[1], 4)],
        }
    return path, info, total


def preview(objs, tex):
    """見本の絵（Cycles・CPU）。色をいくつか変えてならべる"""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 48
    try:
        scene.cycles.use_denoising = True
    except Exception:
        pass
    scene.render.resolution_x, scene.render.resolution_y = 1600, 900
    scene.render.film_transparent = False
    world = bpy.data.worlds.new("w")
    scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.86, 0.88, 0.92, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 1.0

    def material(name, color, kind, pattern):
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        nt = m.node_tree
        bsdf = nt.nodes["Principled BSDF"]
        tx = nt.nodes.new("ShaderNodeTexImage")
        tx.image = bpy.data.images.load(tex[kind]["patterns"][pattern])
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.inputs[6].default_value = (*color, 1)
        nt.links.new(tx.outputs["Alpha"], mix.inputs[0])
        nt.links.new(tx.outputs["Color"], mix.inputs[7])
        nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
        rt = nt.nodes.new("ShaderNodeTexImage")
        rt.image = bpy.data.images.load(tex[kind]["rough"])
        rt.image.colorspace_settings.name = "Non-Color"
        nt.links.new(rt.outputs["Color"], bsdf.inputs["Roughness"])
        nmt = nt.nodes.new("ShaderNodeTexImage")
        nmt.image = bpy.data.images.load(tex[kind]["normal"])
        nmt.image.colorspace_settings.name = "Non-Color"
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(nmt.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
        return m

    def srgb(r, g, b):
        f = lambda c: (c / 255) ** 2.2
        return (f(r), f(g), f(b))

    placed = []

    def place(src, loc, rot_z, color, kind, pattern, scale=(1, 1, 1)):
        ob = src.copy()
        ob.data = src.data
        ob.location = loc
        ob.rotation_euler = (0, 0, rot_z)
        ob.scale = scale
        ob.hide_render = False
        ob.data = src.data.copy()
        ob.data.materials.clear()
        ob.data.materials.append(material(src.name + pattern, srgb(*color), kind, pattern))
        scene.collection.objects.link(ob)
        placed.append(ob)

    for ob in objs.values():
        ob.hide_render = True
    gl = [("plain", (230, 60, 60)), ("star", (40, 110, 230)), ("bolt", (30, 30, 36)), ("wave", (250, 200, 40)), ("twotone", (255, 120, 190))]
    for k, (pat, col) in enumerate(gl):
        place(objs["Gear_Glove_R"], (-5.6 + k * 2.8, 0, 4.2), math.radians(235), col, "glove", pat)
    tr = [("plain", (60, 180, 90)), ("side", (30, 50, 140)), ("star", (200, 40, 50)), ("wave", (240, 240, 240)), ("flame", (30, 30, 36))]
    for k, (pat, col) in enumerate(tr):
        x = -5.6 + k * 2.8
        place(objs["Gear_TrunksWaist"], (x, 0, 1.55), math.radians(200), col, "trunks", pat, (0.62, 0.62, 0.62))
        place(objs["Gear_TrunksLeg_R"], (x + 0.31, 0, 1.55 - 0.50), math.radians(200), col, "trunks", pat, (0.62, 0.62, 0.62))
        place(objs["Gear_TrunksLeg_L"], (x - 0.31, 0, 1.55 - 0.50), math.radians(200), col, "trunks", pat, (0.62, 0.62, 0.62))
    mg = [("white", (200, 40, 44)), ("gold", (30, 90, 200)), ("black", (240, 190, 30))]
    for k, (pat, col) in enumerate(mg):
        place(objs["Gear_Mongkol2"], (-5.6 + k * 2.2, 0, -1.2), math.radians(160), col, "mongkol", pat, (1.3, 1.3, 1.3))
    pj = [("plain", (200, 40, 44)), ("stripes", (30, 90, 200)), ("checker", (200, 40, 44)), ("gold", (40, 40, 48))]
    for k, (pat, col) in enumerate(pj):
        place(objs["Gear_PraJiad_R"], (1.2 + k * 1.6, 0, -1.2), math.radians(200), col, "prajiad", pat, (1.2, 1.2, 1.2))
    cam = bpy.data.cameras.new("cam")
    cam.lens = 50
    co = bpy.data.objects.new("cam", cam)
    scene.collection.objects.link(co)
    co.location = (0, -21, 4.5)
    co.rotation_euler = (math.radians(80), 0, 0)
    scene.camera = co
    for loc, energy, size in (((-6, -8, 12), 3000, 6), ((8, -6, 6), 1200, 4), ((0, 8, 8), 1200, 6)):
        ld = bpy.data.lights.new("l", "AREA")
        ld.energy = energy
        ld.size = size
        lo = bpy.data.objects.new("l", ld)
        lo.location = loc
        d = -np.array(loc, dtype=float)
        lo.rotation_euler = (math.atan2(math.hypot(d[0], d[1]), -d[2]), 0, math.atan2(d[1], d[0]) + math.pi / 2)
        scene.collection.objects.link(lo)
    scene.render.filepath = os.path.join(TEX_OUT, "preview_all.png")
    bpy.ops.render.render(write_still=True)
    # 近くの絵（グローブ 1 つ・トランクス 1 つ）
    co.location = (-4.2, -6.2, 4.6)
    co.rotation_euler = (math.radians(88), 0, 0)
    cam.lens = 55
    scene.render.resolution_x, scene.render.resolution_y = 1200, 900
    scene.render.filepath = os.path.join(TEX_OUT, "preview_glove_close.png")
    bpy.ops.render.render(write_still=True)


def main():
    tex = {
        "glove": glove_textures(),
        "trunks": trunks_textures(),
        "mongkol": mongkol_textures(),
        "prajiad": prajiad_textures(),
    }
    objs = build_all()
    fbx, info, total = export(objs)
    images = {}
    for kind, t in tex.items():
        images[kind] = {"normal": os.path.basename(t["normal"]), "rough": os.path.basename(t["rough"]),
                        "patterns": {k: os.path.basename(v) for k, v in t["patterns"].items()}}
    files = [fbx] + [t["normal"] for t in tex.values()] + [t["rough"] for t in tex.values()] + \
        [p for t in tex.values() for p in t["patterns"].values()]
    kit = {
        "id": "GEAR-REAL-001",
        "fbx": "gear_kit.fbx",
        "axes": "Blender (x, y, z) = Roblox (x, z, -y)。原点 = 体の部品につける点",
        "meshes": info,
        "tris_total_one_player": total,
        "images": images,
        "alpha_mode": "Overlay（透明 = MeshPart.Color）",
        "sha256": {os.path.basename(f): sha(f) for f in files},
    }
    with open(os.path.join(MESH_OUT, "gear_kit.json"), "w", encoding="utf-8") as fh:
        json.dump(kit, fh, ensure_ascii=False, indent=2)
    print(json.dumps({k: (v["tris"], v["roblox_size"]) for k, v in info.items()}, ensure_ascii=False))
    print("tris total", total)
    print("flipped islands", ORIENT_LOG)
    if PREVIEW:
        preview(objs, tex)


if __name__ == "__main__":
    main()
