"""TOWN-018 段階 B: 実物大の建物 1 棟・歩道・車道・車 1 台の部品を作り、PBR の画像を焼いて FBX に書き出す。

使い方（街の .blend は使わない・保存しない・アップロードしない）:
    blender --background --factory-startup --python assets/blender/real_block_kit.py -- <出力フォルダ> [size] [組の名前,...]
出力: <部品>.fbx・<組>_color/_normal/_roughness/_metalness.png・kit.json（寸法と三角形）・preview_*.png（全部の組を作ったとき）

決まり（docs/proposals/REAL_TENJIN_BLOCK_2026-12-01.md）:
- 1 stud = 0.28 m。画像は 1024px × 4 組まで（window・shop・ground・car）。1 メッシュ 1 材質・UV 0〜1
- 画像の使わない所は、いちばん近い画素の色でうめる（段階 A は黒のままで、つやの画像では黒 = 鏡だった）
- 文字・実在のロゴ・読めるナンバーなし。絵や写真の取りこみなし（すべて Blender の計算もよう）
- 建物の部品の基準点 = 正面の下のまん中（街の側が -Y）。歩道・車道 = 上から見たまん中。車 = 床のまん中（前が +X）
"""
import json
import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector

ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT = os.path.abspath(ARGS[0])
SIZE = int(ARGS[1]) if len(ARGS) > 1 else 1024  # 0 = 形だけを調べて終わる（焼かない）
ONLY = set(ARGS[2].split(",")) if len(ARGS) > 2 else None
os.makedirs(OUT, exist_ok=True)
STUD = 0.28
W, H = 2.6, 3.4  # 窓の部品（間口・階の高さ）
GH = 4.2  # 1 階の高さ
LEN = 3.0  # 歩道と車道の部品の長さ（0.3 m の板 10 枚）
WALK, LANE, CURB = 3.8, 5.6, 0.16

scene = bpy.data.scenes.new("RealBlockKit")
bpy.context.window.scene = scene


# ---- 計算もようを短く書くための道具 ----
class V:
    """Math ノードを式で書く"""

    def __init__(self, nt, sock):
        self.nt, self.s = nt, sock

    def op(self, name, *others, clamp=False):
        n = self.nt.nodes.new("ShaderNodeMath")
        n.operation, n.use_clamp = name, clamp
        for k, v in enumerate((self,) + others):
            if isinstance(v, V):
                self.nt.links.new(v.s, n.inputs[k])
            else:
                n.inputs[k].default_value = v
        return V(self.nt, n.outputs[0])

    def __add__(self, o): return self.op("ADD", o)
    def __sub__(self, o): return self.op("SUBTRACT", o)
    def __mul__(self, o): return self.op("MULTIPLY", o)
    def abs(self): return self.op("ABSOLUTE")
    def gt(self, o): return self.op("GREATER_THAN", o)
    def lt(self, o): return self.op("LESS_THAN", o)
    def frac(self): return self.op("FRACT")
    def floor(self): return self.op("FLOOR")
    def sin(self): return self.op("SINE")
    def cos(self): return self.op("COSINE")
    def clamp(self): return self.op("ADD", 0.0, clamp=True)
    def max(self, o): return self.op("MAXIMUM", o)

    def band(self, a, b):
        """a < 値 < b の所だけ 1"""
        return self.gt(a) * self.lt(b)


def lin(c):
    return tuple((v / 255.0) ** 2.2 for v in c) + (1.0,)


class Ctx:
    def __init__(self, nt):
        self.nt = nt
        tc = nt.nodes.new("ShaderNodeTexCoord")
        sp = nt.nodes.new("ShaderNodeSeparateXYZ")
        nt.links.new(tc.outputs["Object"], sp.inputs[0])
        self.x, self.y, self.z = (V(nt, sp.outputs[k]) for k in "XYZ")
        uv = nt.nodes.new("ShaderNodeUVMap")
        uv.uv_map = "Metres"
        self.uv = uv.outputs[0]

    def mix(self, fac, a, b):
        n = self.nt.nodes.new("ShaderNodeMix")
        n.data_type = "RGBA"
        self.nt.links.new(fac.s, n.inputs[0])
        for k, v in ((6, a), (7, b)):
            if isinstance(v, tuple):
                n.inputs[k].default_value = lin(v)
            else:
                self.nt.links.new(v, n.inputs[k])
        return n.outputs[2]

    def vec(self, x, y, z):
        n = self.nt.nodes.new("ShaderNodeCombineXYZ")
        for k, v in enumerate((x, y, z)):
            if isinstance(v, V):
                self.nt.links.new(v.s, n.inputs[k])
            else:
                n.inputs[k].default_value = v
        return n.outputs[0]

    def noise(self, scale, detail=6, length=None):
        """length を入れると、X の向きに length ごとにつながる"""
        n = self.nt.nodes.new("ShaderNodeTexNoise")
        n.inputs["Detail"].default_value = detail
        if length:
            n.noise_dimensions = "4D"
            n.inputs["Scale"].default_value = 1.0
            ang = self.x * (2 * math.pi / length)
            r = scale * length / (2 * math.pi)
            self.nt.links.new(self.vec(ang.cos() * r, ang.sin() * r, self.y * scale), n.inputs["Vector"])
            self.nt.links.new((self.z * scale).s, n.inputs["W"])
        else:
            n.inputs["Scale"].default_value = scale
            self.nt.links.new(self.vec(self.x, self.y, self.z), n.inputs["Vector"])
        return V(self.nt, n.outputs[0])

    def cell(self, a, b):
        """2 つの整数から決まる 0〜1 の数（品物の色など）"""
        n = self.nt.nodes.new("ShaderNodeTexWhiteNoise")
        n.noise_dimensions = "2D"
        self.nt.links.new(self.vec(a, b, 0.0), n.inputs["Vector"])
        return V(self.nt, n.outputs["Value"]), n.outputs["Color"]

    def brick(self, w, h, c1, c2, mortar, size):
        br = self.nt.nodes.new("ShaderNodeTexBrick")
        for k, c in (("Color1", c1), ("Color2", c2), ("Mortar", mortar)):
            br.inputs[k].default_value = lin(c)
        br.inputs["Scale"].default_value = 1.0
        br.inputs["Brick Width"].default_value, br.inputs["Row Height"].default_value = w, h
        br.offset, br.squash = 0.0, 1.0
        br.inputs["Mortar Size"].default_value = size
        br.inputs["Mortar Smooth"].default_value = 0.2
        self.nt.links.new(self.uv, br.inputs["Vector"])
        return br.outputs["Color"], V(self.nt, br.outputs["Fac"])


MATS = {}


def mat(name, fn):
    """fn(ctx) -> dict(base, rough, metal, height, dist)。base は色か出口、rough などは数か V"""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    r = fn(Ctx(nt))
    if isinstance(r["base"], tuple):
        b.inputs["Base Color"].default_value = lin(r["base"])
    else:
        nt.links.new(r["base"], b.inputs["Base Color"])
    for key, sock in (("rough", "Roughness"), ("metal", "Metallic")):
        v = r.get(key, 0.8 if key == "rough" else 0.0)
        if isinstance(v, V):
            nt.links.new(v.s, b.inputs[sock])
        else:
            b.inputs[sock].default_value = v
    if "height" in r:
        bp = nt.nodes.new("ShaderNodeBump")
        bp.inputs["Strength"].default_value = 1.0
        bp.inputs["Distance"].default_value = r.get("dist", 0.003)
        nt.links.new(r["height"].s, bp.inputs["Height"])
        nt.links.new(bp.outputs[0], b.inputs["Normal"])
    MATS[name] = m
    return m


def plain(name, col, rough=0.8, metal=0.0, noise=0.0, scale=6.0):
    def fn(c):
        if not noise:
            return dict(base=col, rough=rough, metal=metal)
        dark = tuple(v * (1 - noise) for v in col)
        n = ((c.noise(scale) - 0.35) * 3.0).clamp()
        return dict(base=c.mix(n, dark, col), rough=rough, metal=metal, height=c.noise(scale * 8), dist=0.002)
    return mat(name, fn)


def tile_fn(c):
    col, fac = c.brick(0.10, 0.05, (196, 174, 146), (174, 150, 122), (140, 131, 118), 0.005)
    # 雨だれのよごれ（弱く）
    dirt = ((c.noise(2.2, 8) - 0.45) * 1.2).clamp() * 0.35
    return dict(base=c.mix(dirt, col, (132, 118, 100)), rough=fac * 0.42 + 0.48, height=fac * -1.0, dist=0.004)


def curtain_fn(c):
    up = ((c.z - 0.85) * 0.53).clamp()
    room = c.mix(up, (70, 74, 74), (24, 32, 38))
    fold = (c.x * 118.0).sin() * 0.5 + 0.5
    cloth = c.mix(fold, (150, 148, 140), (206, 203, 194))
    cover = (c.x.lt(-0.42) + c.x.gt(0.56)).clamp() * 0.80
    return dict(base=c.mix(cover, room, cloth), rough=0.08)


def shop_glass_fn(c):
    """店の中を色で焼く（たな・品物・あたたかい明かり）。文字・ロゴなし"""
    up = ((c.z - 0.2) * 0.36).clamp()
    back = c.mix(up, (120, 84, 54), (250, 212, 150))
    lx = (c.x * 1.15 + 0.5).frac() - 0.5  # 天井の丸い明かり
    lz = c.z - 2.62
    lamp = (lx * lx * 0.75 + lz * lz).lt(0.0075)
    glow = (((lx * lx * 0.75 + lz * lz) * -3.5) + 1.0).clamp() * 0.55
    col = c.mix(glow, back, (255, 214, 150))
    shelf_z = (c.z * 2.4).frac()
    region = c.z.band(0.42, 1.67)
    item_h, _ = c.cell((c.x * 8.5).floor(), (c.z * 2.4).floor())
    _, item_c = c.cell((c.x * 8.5).floor(), (c.z * 2.4).floor() + 17.0)
    inx = (c.x * 8.5).frac().band(0.12, 0.88)
    item = region * inx * shelf_z.gt(0.10) * (shelf_z - item_h * 0.45).lt(0.38)
    n = c.nt.nodes.new("ShaderNodeMix")  # 品物の色を、店の明かりの色に寄せる
    n.data_type = "RGBA"
    n.inputs[0].default_value = 0.5
    c.nt.links.new(item_c, n.inputs[6])
    n.inputs[7].default_value = lin((206, 150, 92))
    col = c.mix(item, col, n.outputs[2])
    col = c.mix(region * shelf_z.lt(0.10), col, (84, 56, 36))
    col = c.mix(lamp, col, (255, 252, 240))
    low = (c.z * -1.4 + 0.75).clamp() * 0.6  # 足もとは暗く
    return dict(base=c.mix(low, col, (38, 32, 28)), rough=0.08)


def sign_fn(c, icon=True):
    """店の看板: 横のしまと、ドアの上だけ字のない絵（ドーナツの輪）"""
    dx, dz = c.x, c.z - 3.60
    d = (dx * dx + dz * dz).op("SQRT")
    ring = d.band(0.12, 0.29)
    glaze = d.band(0.14, 0.27) * ((c.x * 22.0).sin() * 0.018 + d).gt(0.145)
    stripe = (c.z - 3.60).abs().band(0.355, 0.385)
    col = c.mix(stripe, (46, 92, 88), (236, 226, 204))
    if not icon:
        return dict(base=col, rough=0.45)
    col = c.mix(d.lt(0.36), col, (240, 232, 212))
    col = c.mix(ring, col, (206, 148, 84))
    return dict(base=c.mix(glaze, col, (232, 132, 146)), rough=0.45)


def paving_fn(c):
    """0.3 m の歩道の板と、点字ブロックの色と点"""
    px, py = (c.x * (1 / 0.3)).frac(), (c.y * (1 / 0.3) + 0.5).frac()
    joint = (px.lt(0.02) + px.gt(0.98) + py.lt(0.02) + py.gt(0.98)).clamp()
    val, _ = c.cell((c.x * (1 / 0.3) + 0.0001).floor() + 40.0, (c.y * (1 / 0.3) + 0.5).floor() + 40.0)
    # となりの部品とつながるように、ざらざらも長さ LEN でくり返す
    grain = c.noise(60, 4, LEN)
    stone = c.mix((val * 0.6 + grain * 0.5).clamp(), (126, 121, 114), (170, 165, 156))
    tact = c.y.band(0.15, 0.45)
    bx, by = (c.x * (1 / 0.06)).frac() - 0.5, ((c.y - 0.15) * (1 / 0.06)).frac() - 0.5
    r2 = bx * bx + by * by
    dot = tact * r2.lt(0.085)
    col = c.mix(tact, stone, (214, 172, 62))
    col = c.mix(dot, col, (228, 190, 84))
    dirt = ((c.noise(2.0, 8, LEN) - 0.48) * 2.2).clamp() * 0.35
    col = c.mix(dirt, col, (92, 88, 82))
    col = c.mix(joint, col, (84, 80, 75))
    return dict(base=col, rough=0.86, height=dot * 1.0 - joint * 0.8 + grain * 0.15, dist=0.005)


def road_fn(c):
    """アスファルト・外がわの線・まん中の線（半分の幅）・コンクリートのみぞ。歩道の側が +Y"""
    half = LANE / 2
    stones = c.noise(150, 2, LEN)
    patch = ((c.noise(1.1, 8, LEN) - 0.4) * 2.5).clamp()
    asp = c.mix((stones * 1.3 - 0.2).clamp(), (46, 46, 48), (100, 99, 97))
    asp = c.mix(patch * 0.45, asp, (58, 58, 60))
    wear = ((c.noise(26, 8, LEN) - 0.56) * 6.0).clamp() * 0.75  # すりへった白線
    line = (c.y.band(half - 0.75, half - 0.60) + c.y.lt(-half + 0.075)).clamp()
    col = c.mix((line - wear).clamp(), asp, (214, 213, 206))
    tyre = (((c.y + 0.75).abs() - 0.16).abs() * -6 + 1.0).clamp() * 0.0 + ((c.y - 0.45).abs().lt(0.22) + (c.y + 1.05).abs().lt(0.22)).clamp() * 0.18
    col = c.mix(tyre, col, (40, 40, 42))
    gut = c.y.gt(half - 0.45)
    col = c.mix(gut, col, c.mix(stones, (128, 125, 118), (158, 155, 148)))
    seam = c.y.band(half - 0.462, half - 0.45)
    col = c.mix(seam, col, (40, 40, 40))
    return dict(base=col, rough=(line * -0.25 + 0.92).clamp(), height=stones * (line * -0.6 + 1.0), dist=0.004)


def curb_fn(c):
    j = (c.x * (1 / 0.6)).frac()
    joint = (j.lt(0.012) + j.gt(0.988)).clamp()
    g = c.noise(70, 4, LEN)
    return dict(base=c.mix(joint, c.mix(g, (138, 135, 128), (182, 179, 171)), (70, 68, 64)), rough=0.85, height=g * 0.2 - joint, dist=0.004)


PAINT = (168, 34, 38)


def body_fn(c):
    """車体: 色・ドアの線・ライト・グリル・ナンバーの板（字なし）を、体の面に合わせて色で焼く"""
    ay = c.y.abs()
    side = ay.gt(0.70)
    col = c.mix(side * 0.0, PAINT, PAINT)

    def put(mask, colour):
        nonlocal col
        col = c.mix(mask.clamp(), col, colour)

    # ドアと、ボンネット・後ろの扉の線
    seams = side * c.z.band(0.30, 0.93) * ((c.x + 1.00).abs().lt(0.006) + (c.x - 0.00).abs().lt(0.006) + (c.x - 0.96).abs().lt(0.006))
    seams = seams + side * c.x.band(-1.0, 0.96) * (c.z - 0.30).abs().lt(0.006)
    seams = seams + c.z.gt(0.62) * ay.lt(0.72) * (c.x - 1.22).abs().lt(0.006) + c.x.gt(1.22) * (ay - 0.71).abs().lt(0.006) * c.z.gt(0.6)
    seams = seams + c.x.lt(-1.86) * ((c.z - 0.50).abs().lt(0.006) + (ay - 0.60).abs().lt(0.006) * c.z.band(0.50, 0.96))
    put(seams, (26, 8, 10))
    sill = c.z.lt(0.27)  # 下のふち
    put(sill, (24, 24, 26))
    handle = side * c.z.band(0.775, 0.805) * (c.x.band(-0.92, -0.74) + c.x.band(0.08, 0.26))
    put(handle, (214, 214, 216))
    # 前: ライト（丸いレンズ・黒いふち・オレンジの小さな灯）・グリル・下の空気の口
    slope = c.z - (c.x - 1.80) * -0.10
    head = c.x.gt(1.60) * ay.band(0.38, 0.80) * slope.band(0.545, 0.675)
    rim = c.x.gt(1.585) * ay.band(0.365, 0.82) * slope.band(0.532, 0.688)
    put(rim, (18, 18, 20))
    put(head, (196, 204, 210))
    d = (ay - 0.52) * (ay - 0.52) + (slope - 0.61) * (slope - 0.61)
    put(head * d.lt(0.0034), (60, 66, 72))
    put(head * d.lt(0.0024), (240, 246, 250))
    put(head * ay.gt(0.70), (226, 132, 44))
    front = c.x.gt(1.86)
    put(front * ay.lt(0.34) * c.z.band(0.545, 0.60), (16, 16, 18))
    grille = front * ay.lt(0.56) * c.z.band(0.29, 0.40)
    put(grille, (16, 16, 18))
    put(grille * (c.z * 40.0).frac().gt(0.72), (62, 62, 66))
    put(front * ay.lt(0.165) * c.z.band(0.415, 0.515), (232, 232, 226))
    # 後ろ: ライト・ナンバーの板・バンパー
    rear = c.x.lt(-1.72)
    tail = rear * ay.band(0.56, 0.90) * c.z.band(0.70, 0.88)
    put(rear * ay.band(0.545, 0.92) * c.z.band(0.688, 0.892), (40, 6, 8))
    put(tail, (206, 22, 26))
    put(tail * c.z.band(0.775, 0.800), (238, 190, 176))
    put(c.x.lt(-1.90) * ay.lt(0.165) * c.z.band(0.56, 0.66), (232, 232, 226))
    put(c.x.lt(-1.84) * c.z.band(0.27, 0.38), (30, 30, 32))
    matte = (sill + grille).clamp()
    return dict(base=col, rough=matte * 0.45 + 0.2, metal=0.0)


def cabin_fn(c):
    """窓: 不透明なつやのある面に、座席・ハンドル・反対側の明るさを色で焼く"""
    ay = c.y.abs()
    up = ((c.z - 0.9) * 1.9).clamp()
    col = c.mix(up, (30, 36, 40), (70, 84, 92))

    def put(mask, colour):
        nonlocal col
        col = c.mix(mask.clamp(), col, colour)

    side = ay.gt(0.60)
    for sx in (-0.72, 0.28):  # 横から見た座席と、頭の所
        lean = c.x - sx + (c.z - 1.0) * 0.28
        put(side * lean.band(-0.10, 0.10) * c.z.lt(1.19), (20, 20, 22))
        put(side * lean.band(-0.065, 0.065) * c.z.band(1.215, 1.34), (24, 24, 26))
    glass_f = c.x.gt(0.45) * ay.lt(0.62)
    glass_r = c.x.lt(-1.50) * ay.lt(0.60)
    for g in (glass_f, glass_r):  # 前と後ろから見た、頭の所 2 つ
        put(g * (ay - 0.36).abs().lt(0.16) * c.z.lt(1.13), (22, 22, 24))
        put(g * (ay - 0.36).abs().lt(0.10) * c.z.band(1.14, 1.23), (26, 26, 28))
    wy, wz = c.y - 0.36, c.z - 1.03  # ハンドル（右ハンドル = 車の前を +X として -Y の側）
    wy = c.y + 0.36
    rr = (wy * wy + wz * wz * 1.6).op("SQRT")
    put(glass_f * rr.band(0.115, 0.14), (8, 8, 9))
    return dict(base=col, rough=0.06)


# ---- オリジナルの路線バス（会社のロゴ・車体の模様は写さない。模様は自作の波） ----
BL, BW, BH = 10.5, 2.49, 2.86  # 長さ・はば・屋根の高さ（m）。屋根の上の箱をふくむ高さは 3.0
BUS_AXLES = (3.12, -2.18)
BUS_DOORS = ((3.82, 4.82), (-0.45, 0.95))  # 歩道の側（+Y = 左）の前と中の扉


def bus_fn(c):
    ay = c.y.abs()
    side, front, rear = ay.gt(1.15), c.x.gt(BL / 2 - 0.30), c.x.lt(-BL / 2 + 0.22)
    left = c.y.gt(1.15)
    col = c.mix(c.z * 0.0, (242, 242, 238), (242, 242, 238))

    def put(mask, colour):
        nonlocal col
        col = c.mix(mask.clamp(), col, colour)

    # 自作の波: 白い車体に赤い波 2 本（色だけオーナーの指定・2026-12-01。実在の会社の帯の形は写さない）
    wave = (c.x * 0.95).sin() * 0.16 + (c.x * 1.9 + 0.8).sin() * 0.05
    edge = c.z - wave
    put(edge.band(0.74, 0.95), (198, 30, 46))
    put(edge.band(0.99, 1.04), (198, 30, 46))

    put(c.z.lt(0.36), (38, 38, 42))
    glass = c.z * 0.0
    # 横の窓（黒いわくでつながって見える帯と、1 枚ずつのガラス）
    body_x = c.x.band(-4.75, 4.90)
    put(side * body_x * c.z.band(1.22, 2.38), (16, 17, 19))
    pane = (c.x * (1 / 1.42) + 0.12).frac().band(0.035, 0.965)
    gl = side * body_x * pane * c.z.band(1.27, 2.33)
    glass = glass + gl
    up = ((c.z - 1.25) * 0.9).clamp()
    inside = c.mix(up, (42, 50, 54), (84, 98, 104))
    col = c.mix(gl.clamp(), col, inside)
    seat = (c.x * (1 / 0.78)).frac() - 0.5  # 座席の背もたれと、上の手すり
    put(gl * c.x.lt(3.2) * seat.abs().lt(0.20) * c.z.lt(1.66), (40, 92, 98))
    put(gl * c.z.band(2.14, 2.165), (206, 176, 84))
    put(gl * c.z.band(1.90, 1.915), (22, 24, 26))  # 上だけ開く窓のさん
    # 扉（左だけ）: ガラスが下まである 2 枚の扉
    for a, b in BUS_DOORS:
        mid = (a + b) / 2
        put(left * c.x.band(a, b) * c.z.band(0.36, 2.36), (28, 29, 32))
        g = left * (c.x.band(a + 0.07, mid - 0.04) + c.x.band(mid + 0.04, b - 0.07)) * c.z.band(0.50, 2.28)
        glass = glass + g
        col = c.mix(g.clamp(), col, c.mix(((c.z - 0.5) * 0.55).clamp(), (34, 38, 42), (78, 90, 96)))
        put(left * (c.x - mid).abs().band(0.055, 0.080) * c.z.band(0.95, 1.65), (226, 186, 70))
    # 前: 大きなガラス・上の表示（字なし・自作の波）・ライト・ワイパー
    put(front * ay.lt(1.16) * c.z.band(1.06, 2.74), (16, 17, 19))
    ws = front * ay.lt(1.10) * c.z.band(1.12, 2.30)
    glass = glass + ws
    col = c.mix(ws.clamp(), col, c.mix(((c.z - 1.1) * 0.85).clamp(), (30, 35, 39), (92, 108, 116)))
    put(ws * (c.y + 0.62).abs().lt(0.20) * c.z.band(1.42, 1.86), (36, 60, 66))  # 運転席の背もたれ（右ハンドル = -Y）
    wy, wz = c.y + 0.62, c.z - 1.32
    rr = (wy * wy + wz * wz * 2.2).op("SQRT")
    put(ws * rr.band(0.215, 0.245), (8, 8, 9))
    for oy in (-0.95, 0.10):
        put(ws * (c.z - 1.14 - (c.y - oy) * 0.12).abs().lt(0.010) * c.y.band(oy, oy + 0.85), (6, 6, 7))
    disp = front * ay.lt(0.82) * c.z.band(2.40, 2.68)
    put(disp, (24, 22, 20))
    put(disp * ay.lt(0.62) * (c.z - 2.54 - (c.y * 9.0).sin() * 0.05).abs().lt(0.016), (250, 164, 60))
    put(front * ay.band(0.66, 1.14) * c.z.band(0.60, 0.86), (30, 31, 34))
    for oy, rad in ((0.80, 0.0090), (1.01, 0.0065)):
        q = (ay - oy) * (ay - oy) + (c.z - 0.73) * (c.z - 0.73)
        put(front * q.lt(rad * 1.25), (150, 156, 162))
        put(front * q.lt(rad * 0.8), (238, 243, 247))
    put(front * ay.band(0.66, 1.14) * c.z.band(0.545, 0.59), (232, 140, 44))
    put(front * ay.lt(0.17) * c.z.band(0.46, 0.57), (232, 232, 226))  # ナンバーの板（字なし）
    # 後ろ: 窓・たてのランプ・エンジンのふた
    rg = rear * ay.lt(0.92) * c.z.band(1.62, 2.32)
    put(rear * ay.lt(0.98) * c.z.band(1.56, 2.38), (16, 17, 19))
    glass = glass + rg
    put(rg, (40, 48, 53))
    put(rear * ay.band(0.98, 1.14) * c.z.band(0.70, 1.00), (200, 24, 28))
    put(rear * ay.band(0.98, 1.14) * c.z.band(1.02, 1.14), (232, 140, 44))
    put(rear * ay.band(0.98, 1.14) * c.z.band(0.58, 0.68), (226, 228, 226))
    vent = rear * ay.lt(0.80) * c.z.band(0.95, 1.34)
    put(vent * (c.z * 22.0).frac().gt(0.5), (60, 56, 48))
    put(rear * ay.lt(0.17) * c.z.band(0.62, 0.73), (232, 232, 226))
    # パネルの線
    line = side * c.z.band(0.36, 1.22) * ((c.x * (1 / 1.42) + 0.12).frac() - 0.5).abs().gt(0.496)
    put(line + side * (c.z - 2.50).abs().lt(0.006), (150, 150, 148))
    return dict(base=col, rough=glass.clamp() * -0.27 + 0.34)


# ---- オリジナルの通勤電車（会社のロゴ・車体の模様・先頭の形は写さない。模様は自作の山なみ） ----
TW, TZ0, TZ1 = 2.78, 0.95, 3.62  # 車体のはば・下・屋根（m）。レールの上 = 0
TBAY, TCAB = 6.0, 1.5  # 扉 1 つ分の長さ・運転室。1 両 = 運転室 1.5 + 6.0 × 3 = 19.5 m
IVORY, VIOLET, GOLD = (236, 230, 214), (88, 60, 116), (226, 168, 64)


def train_paint(c, put):
    """すその紫と、金色の山なみの線（6 m ごとにつながる）"""
    k = 2 * math.pi / TBAY
    hill = (c.x * k).cos() * 0.10 + (c.x * (2 * k) + 0.9).sin() * 0.05 + (c.x * (3 * k) + 2.0).sin() * 0.03
    e = c.z - hill
    put(e.lt(1.62), VIOLET)
    put(e.band(1.64, 1.70), GOLD)
    put(c.z.band(3.18, 3.24), VIOLET)


def train_fn(c):
    ay = c.y.abs()
    side = ay.gt(TW / 2 - 0.12)
    col = c.mix(c.z * 0.0, IVORY, IVORY)

    def put(mask, colour):
        nonlocal col
        col = c.mix(mask.clamp(), col, colour)

    train_paint(c, put)
    ax = c.x.abs()
    # 横の窓（扉の両がわ）
    put(side * ax.band(0.98, 2.74) * c.z.band(1.92, 2.98), (18, 19, 21))
    gl = side * (ax.band(1.03, 1.83) + ax.band(1.88, 2.69)) * c.z.band(1.97, 2.93)
    glass = gl
    col = c.mix(gl.clamp(), col, c.mix(((c.z - 1.95) * 1.0).clamp(), (46, 54, 58), (96, 110, 116)))
    put(gl * c.z.lt(2.16), (128, 52, 62))  # 長いすの背もたれ
    put(gl * c.z.band(2.80, 2.82), (190, 192, 196))  # つり革の棒
    strap = (ax * (1 / 0.22)).frac() - 0.5
    sr = (strap * 0.22) * (strap * 0.22) + (c.z - 2.66) * (c.z - 2.66)
    put(gl * sr.band(0.0010, 0.0022), (232, 226, 208))
    put(gl * strap.abs().lt(0.05) * c.z.band(2.70, 2.80), (190, 186, 172))
    # 両開きの扉
    door = side * ax.lt(0.68) * c.z.band(1.08, 3.02)
    put(side * ax.lt(0.72) * c.z.band(1.06, 3.06), (40, 40, 44))
    put(door, (186, 188, 192))
    put(door * ax.lt(0.012), (30, 30, 32))
    dg = door * ax.band(0.10, 0.56) * c.z.band(1.95, 2.88)
    put(door * ax.band(0.08, 0.58) * c.z.band(1.93, 2.90), (26, 27, 30))
    glass = glass + dg
    col = c.mix(dg.clamp(), col, c.mix(((c.z - 1.95) * 1.0).clamp(), (46, 54, 58), (96, 110, 116)))
    put(door * c.z.band(1.08, 1.13), (214, 176, 64))
    put(side * ax.band(2.985, 3.01), (150, 144, 130))  # 板のつなぎ目
    return dict(base=col, rough=glass.clamp() * -0.28 + 0.36)


def train_cab_fn(c):
    """運転室。x = 0 が客室の側、x = TCAB が前"""
    ay = c.y.abs()
    side, front = ay.gt(TW / 2 - 0.12) * c.x.lt(1.12), c.x.gt(1.18)
    col = c.mix(c.z * 0.0, IVORY, IVORY)

    def put(mask, colour):
        nonlocal col
        col = c.mix(mask.clamp(), col, colour)

    # 客室の模様とつながる高さ（x = 3 の所）から始める
    k = 2 * math.pi / TBAY
    h0 = math.cos(3 * k) * 0.10 + math.sin(6 * k + 0.9) * 0.05 + math.sin(9 * k + 2.0) * 0.03
    e = c.z - h0 - c.x * 0.10
    put(e.lt(1.62), VIOLET)
    put(e.band(1.64, 1.70), GOLD)
    put(c.z.band(3.18, 3.24), VIOLET)
    # 乗務員の扉
    put(side * c.x.band(0.28, 0.94) * c.z.band(1.08, 2.98), (64, 58, 66))
    put(side * c.x.band(0.30, 0.92) * c.z.band(1.10, 2.96), IVORY)
    sg = side * c.x.band(0.40, 0.82) * c.z.band(1.98, 2.82)
    put(side * c.x.band(0.37, 0.85) * c.z.band(1.95, 2.85), (20, 21, 23))
    put(side * c.x.band(0.22, 0.25) * c.z.band(1.30, 2.40), (200, 202, 206))
    # 前: 1 枚のように見える黒い面・左右の窓・まん中の細い柱
    put(front * ay.lt(1.24) * c.z.band(1.92, 3.40), (15, 16, 18))
    fg = front * (ay.band(0.05, 1.16)) * c.z.band(2.00, 2.98)
    glass = (sg + fg).clamp()
    col = c.mix(glass, col, c.mix(((c.z - 1.95) * 0.95).clamp(), (34, 40, 44), (94, 110, 118)))
    put(fg * (c.y - 0.60).abs().lt(0.19) * c.z.lt(2.50), (34, 36, 40))  # 運転席（左がわ = +Y）
    for oy in (-0.98, 0.20):
        put(fg * (c.z - 2.03 - (c.y - oy) * 0.30).abs().lt(0.010) * c.y.band(oy, oy + 0.62), (6, 6, 7))
    put(front * ay.lt(0.58) * c.z.band(3.06, 3.32), (28, 24, 22))
    put(front * ay.lt(0.46) * (c.z - 3.19 - (c.y * 12.0).cos() * 0.045).abs().lt(0.016), (250, 170, 66))
    # 横長のライト（白）と、その外がわの赤
    put(front * ay.band(0.46, 1.06) * c.z.band(1.70, 1.86), (18, 18, 20))
    put(front * ay.band(0.50, 0.82) * c.z.band(1.735, 1.825), (240, 245, 248))
    put(front * ay.band(0.86, 1.02) * c.z.band(1.735, 1.825), (206, 26, 30))
    return dict(base=col, rough=glass * -0.28 + 0.36)


# ---- オリジナルの新幹線（実在の車両の先頭の形・色・模様・ロゴは写さない。先頭は計算でなめらかに細くした形） ----
SW, SZ0, SZ1 = 3.36, 0.25, 3.60  # 車体のはば・下・屋根（m）。レールの上 = 0
SBAY, SNOSE = 5.0, 10.0  # 客室 1 つ分・先頭。先頭車 = 10 + 5 × 3 = 25 m、中間車 = 5 × 5 = 25 m
WARM, CORAL, NAVY = (240, 236, 226), (226, 104, 70), (40, 52, 84)


def shin_bay_fn(c, door):
    ay, ax = c.y.abs(), c.x.abs()
    side = ay.gt(SW / 2 - 0.25)
    col = c.mix(c.z * 0.0, WARM, WARM)

    def put(mask, colour):
        nonlocal col
        col = c.mix(mask.clamp(), col, colour)

    put(c.z.lt(1.15), CORAL)
    put(c.z.band(1.20, 1.26), NAVY)
    put(c.z.lt(0.42), (70, 72, 78))
    u = (c.x + 2.5).frac() - 0.5  # 1 m ごとに小さな窓
    keep = ax.gt(1.5) if door else ax.lt(9.0)
    win = side * keep * u.abs().lt(0.31) * c.z.band(1.90, 2.62)
    pane = side * keep * u.abs().lt(0.28) * c.z.band(1.93, 2.59)
    put(win, (24, 26, 30))
    col = c.mix(pane.clamp(), col, c.mix(((c.z - 1.9) * 1.4).clamp(), (48, 56, 62), (104, 118, 126)))
    put(pane * (u - 0.06).abs().lt(0.13) * c.z.lt(2.22), (70, 88, 128))  # 座席
    glass = pane
    if door:
        put(side * ax.lt(0.49) * c.z.band(1.10, 3.02), (60, 62, 68))
        put(side * ax.lt(0.46) * c.z.band(1.13, 2.99), WARM)
        dg = side * ax.lt(0.20) * c.z.band(1.98, 2.60)
        put(side * ax.lt(0.23) * c.z.band(1.95, 2.63), (24, 26, 30))
        col = c.mix(dg.clamp(), col, (70, 82, 90))
        glass = glass + dg
        put(side * (ax - 0.62).abs().lt(0.02) * c.z.band(1.4, 2.4), (196, 198, 202))
        put(side * ax.lt(1.75) * c.z.lt(0.82), (34, 35, 39))  # 台車の所
        put(side * ax.lt(1.75) * (ax - 0.95).abs().lt(0.30) * c.z.lt(0.62), (70, 72, 76))
    put(side * ax.gt(2.488), (176, 172, 162))
    return dict(base=col, rough=glass.clamp() * -0.22 + 0.28)


def shin_nose_fn(c):
    """先頭。x = 0 が客室の側、x = SNOSE が先。下のコーラル色が、先に向かって広がる"""
    ay = c.y.abs()
    t = (c.x * (1 / SNOSE)).clamp()
    col = c.mix(c.z * 0.0, WARM, WARM)

    def put(mask, colour):
        nonlocal col
        col = c.mix(mask.clamp(), col, colour)

    e = c.z - t * t * 1.15
    put(e.lt(1.15), CORAL)
    put(e.band(1.20, 1.26), NAVY)
    put(c.z.lt(0.42) * c.x.lt(8.6), (70, 72, 78))
    # 運転席の前の窓（上の面）と、横の小さな窓
    wide = (c.x - 3.3) * -0.10 + 1.02
    scr = c.x.band(3.05, 4.95) * (ay - wide).lt(0.0) * c.z.gt(2.0)
    put(c.x.band(2.97, 5.03) * (ay - wide).lt(0.07) * c.z.gt(1.95), (20, 22, 26))
    col = c.mix(scr.clamp(), col, c.mix(((c.x - 3.0) * 0.5).clamp(), (96, 112, 122), (36, 44, 50)))
    put(scr * ay.lt(0.018), (20, 22, 26))
    sw = ay.gt(1.0) * c.x.band(1.75, 2.45) * c.z.band(1.98, 2.50)
    put(ay.gt(1.0) * c.x.band(1.70, 2.50) * c.z.band(1.94, 2.54), (20, 22, 26))
    col = c.mix(sw.clamp(), col, (62, 74, 82))
    # 乗務員の扉の線
    d = ay.gt(1.3) * c.x.band(0.55, 1.35) * c.z.band(1.10, 2.95)
    put(d, (120, 116, 108))
    put(ay.gt(1.3) * c.x.band(0.57, 1.33) * c.z.band(1.12, 2.93), WARM)
    put(ay.gt(1.3) * c.x.band(0.57, 1.33) * c.z.band(1.12, 1.15), CORAL)
    # 細いライト（先の少し手前）。白と、外がわの赤
    slant = ay + (c.x - 7.6) * 0.42
    lamp = c.x.band(7.05, 8.15) * c.z.gt(0.95)
    put(lamp * slant.band(0.72, 0.98), (24, 26, 30))
    put(lamp * c.x.band(7.12, 8.08) * slant.band(0.76, 0.88), (244, 248, 250))
    put(lamp * c.x.band(7.12, 8.08) * slant.band(0.90, 0.95), (206, 26, 30))
    put(c.x.band(9.0, 9.03) * c.z.gt(0.3), (150, 70, 50))  # 連結器のふたの線
    glass = (scr + sw).clamp()
    return dict(base=col, rough=glass * -0.2 + 0.26)


# ---- 福岡らしい街なみ（実在のビル・店・ロゴは写さない。高さのそろったビルと、字のない屋台） ----
def office_fn(c):
    """事務所のガラス: 下は不透明な板、上は天井の明かりとブラインド"""
    up = ((c.z - 1.0) * 0.45).clamp()
    col = c.mix(up, (44, 62, 74), (84, 112, 128))
    cellx = (c.x * (1 / 1.22)).floor()
    v, _ = c.cell(cellx + 5.0, (c.z * 0.0))
    drop = c.z.gt(2.55) * c.z.lt(3.3)
    slat = (c.z * 22.0).frac().gt(0.25)
    col = c.mix((drop * slat * 0.75).clamp(), col, (186, 190, 190))
    col = c.mix(((c.z - 2.40).abs().lt(0.02) * (c.x * 1.7).frac().band(0.2, 0.8)).clamp(), col, (250, 244, 220))
    col = c.mix((c.z.lt(1.75) * c.z.gt(0.98) * (c.x * 1.3 + 0.3).frac().band(0.1, 0.6)).clamp() * 0.5, col, (36, 42, 46))
    spandrel = c.z.lt(0.94)
    col = c.mix(spandrel, col, (52, 66, 76))
    return dict(base=col, rough=spandrel * 0.14 + 0.07)


def cladding_fn(c):
    """石の板（1.3 × 0.85 m）の壁"""
    px, pz = ((c.x + W / 2) * (1 / 1.3)).frac(), (c.z * (1 / 0.85)).frac()
    j = (px.lt(0.006) + px.gt(0.994) + pz.lt(0.009) + pz.gt(0.991)).clamp()
    v, _ = c.cell(((c.x + W / 2) * (1 / 1.3) + 0.0001).floor() + 3.0, (c.z * (1 / 0.85) + 0.0001).floor() + 3.0)
    n = c.noise(9, 8)
    col = c.mix((v * 0.5 + n * 0.5).clamp(), (186, 176, 158), (218, 210, 194))
    return dict(base=c.mix(j, col, (112, 104, 92)), rough=0.62, height=j * -1.0 + n * 0.1, dist=0.004)


def plaster_fn(c):
    n = c.noise(40, 4)
    stain = ((c.noise(1.6, 8) - 0.5) * 2.0).clamp() * 0.22
    col = c.mix(stain, c.mix(n, (206, 204, 196), (226, 224, 217)), (150, 146, 136))
    return dict(base=col, rough=0.85, height=n * 0.3, dist=0.003)


def noren_fn(c):
    """のれん: あい色に白い波（字なし）。0.5 m ごとに切れ目"""
    cut = ((c.x + 1.5) * 2.0).frac()
    wave = ((c.z - 1.66 - (c.x * 12.566).sin() * 0.035).abs().lt(0.016) + (c.z - 1.60 - (c.x * 12.566).sin() * 0.035).abs().lt(0.008)).clamp()
    col = c.mix(wave, (38, 52, 104), (236, 232, 220))
    fold = (c.x * 60.0).sin() * 0.5 + 0.5
    col = c.mix(fold * 0.25, col, (20, 26, 58))
    return dict(base=c.mix((cut.lt(0.03) + cut.gt(0.97)).clamp(), col, (12, 14, 24)), rough=0.9)


def lantern_fn(c):
    rib = (c.z * 26.0).frac().lt(0.14)
    end = (c.z.gt(2.13) + c.z.lt(1.79)).clamp()
    glow = ((c.z - 1.96).abs() * -5.0 + 1.0).clamp()
    col = c.mix(glow, (196, 34, 28), (246, 112, 62))
    return dict(base=c.mix(end, c.mix(rib, col, (140, 22, 20)), (24, 22, 22)), rough=0.7)


def wood_fn(c):
    g = c.noise(3.5, 8)
    fine = c.noise(38, 6)
    return dict(base=c.mix((g * 0.6 + fine * 0.5).clamp(), (124, 82, 50), (160, 112, 70)), rough=0.6, height=fine * 0.4, dist=0.002)


def stall_back_fn(c):
    """屋台の中の明るい板と、たなの器（字なし）"""
    col = c.mix(((c.z - 0.8) * 0.8).clamp(), (176, 112, 58), (252, 208, 138))
    shelf = (c.z - 1.46).abs().lt(0.018)
    q = (c.x * 5.2).frac() - 0.5
    v, _ = c.cell((c.x * 5.2).floor() + 9.0, c.z * 0.0)
    bowl = q.abs().lt(0.30) * c.z.band(1.478, 1.56)
    col = c.mix(bowl, col, c.mix(v.gt(0.5), (232, 226, 212), (62, 88, 128)))
    return dict(base=c.mix(shelf, col, (92, 58, 34)), rough=0.6)


# ---- 街路樹と電柱（段階 C の準備。画像の組は、オーナーの答えのあとに決める） ----
def bark_fn(c):
    ridge = ((c.x * 46.0 + c.noise(3, 6) * 7.0).sin() * (c.y * 46.0 + c.noise(4, 6) * 7.0).sin()) * 0.5 + 0.5
    n = c.noise(12, 8)
    col = c.mix((ridge * 0.6 + n * 0.5).clamp(), (78, 66, 54), (136, 122, 104))
    return dict(base=col, rough=0.92, height=ridge * 0.8 + n * 0.3, dist=0.012)


def leaf_core_fn(c):
    """葉の奥の暗いしん（葉のすき間から空が見えすぎないように）"""
    n = c.noise(9, 6)
    return dict(base=c.mix(n, (26, 42, 22), (48, 72, 34)), rough=0.95, height=n, dist=0.03)


def leaf_fn(c):
    """葉 1 枚: 下ほど暗い緑、上ほど明るい黄緑"""
    up = ((c.z - 3.0) * 0.30).clamp()
    n = c.noise(3.3, 4)
    dark = c.mix(n, (66, 104, 46), (90, 128, 56))
    light = c.mix(n, (116, 156, 66), (164, 190, 92))
    return dict(base=c.mix((up * 0.8 + n * 0.25).clamp(), dark, light), rough=0.62)


def pole_fn(c):
    """コンクリートの電柱: うすい縦のよごれと、足もとの黒ずみ"""
    n = c.noise(24, 6)
    streak = ((c.noise(1.4, 8) - 0.5) * 2.2).clamp() * 0.35
    foot = ((c.z * -1.4) + 1.0).clamp() * 0.45
    col = c.mix(n, (146, 143, 136), (178, 175, 168))
    col = c.mix((streak + foot).clamp(), col, (92, 88, 82))
    return dict(base=col, rough=0.9, height=n * 0.4, dist=0.003)


mat("tile", tile_fn)
plain("concrete", (164, 160, 152), 0.88, noise=0.22, scale=5)
plain("alu", (84, 84, 87), 0.38, 0.85)
mat("glass", curtain_fn)
plain("stone", (92, 90, 88), 0.35, noise=0.25, scale=30)
mat("shop", shop_glass_fn)
mat("sign", sign_fn)
mat("sign_plain", lambda c: sign_fn(c, False))
plain("steel", (176, 176, 178), 0.3, 0.9)
mat("paving", paving_fn)
mat("road", road_fn)
mat("curb", curb_fn)
mat("body", body_fn)
mat("cabin", cabin_fn)
mat("bus", bus_fn)
mat("train", train_fn)
mat("train_cab", train_cab_fn)
plain("frame", (62, 62, 66), 0.7, noise=0.2, scale=8)
mat("shin_bay", lambda c: shin_bay_fn(c, False))
mat("shin_door", lambda c: shin_bay_fn(c, True))
mat("shin_nose", shin_nose_fn)
mat("office", office_fn)
mat("cladding", cladding_fn)
mat("plaster", plaster_fn)
mat("noren", noren_fn)
mat("lantern", lantern_fn)
mat("wood", wood_fn)
mat("stall_back", stall_back_fn)
plain("panel", (58, 64, 70), 0.35, 0.6)
plain("rail_glass", (150, 172, 176), 0.12)
plain("acunit", (222, 220, 212), 0.55)
plain("tarp", (168, 52, 44), 0.85, noise=0.15, scale=5)
mat("bark", bark_fn)
mat("leaf_core", leaf_core_fn)
mat("leaf", leaf_fn)
mat("pole", pole_fn)
plain("insulator", (226, 224, 216), 0.25)
plain("lamp_post", (112, 118, 120), 0.45, 0.35, noise=0.08, scale=10)
plain("lamp_light", (250, 246, 228), 0.4)
plain("rail_roof", (150, 148, 146), 0.75, noise=0.12, scale=4)
plain("roof", (232, 232, 228), 0.6)
plain("paint", PAINT, 0.2)
plain("rubber", (26, 26, 27), 0.85)
plain("alloy", (206, 208, 212), 0.35, 0.25)
plain("dark", (10, 10, 11), 0.9)
ORDER = list(MATS)


# ---- 形 ----
class Mesh:
    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
        self.metres = self.bm.loops.layers.uv.new("Metres")
        self.bm.loops.layers.uv.new("Bake")
        self.cache = {}

    def new(self):
        """次の立体を始める（前の立体とは点を共有しない）"""
        self.cache = {}

    def vert(self, p):
        key = tuple(round(v, 5) for v in p)
        if key not in self.cache:
            self.cache[key] = self.bm.verts.new(p)
        return self.cache[key]

    def face(self, pts, m):
        """同じ立体の面は点を共有する。共有しないと面の向きを決められず、裏返る（Roblox では裏の面が見えない）"""
        f = self.bm.faces.new([self.vert(p) for p in pts])
        f.material_index = ORDER.index(m)
        f.normal_update()
        n = f.normal
        for lp in f.loops:
            c = lp.vert.co
            lp[self.metres].uv = (c.x + W / 2, c.z) if abs(n.y) > 0.5 else ((c.y + W / 2, c.z) if abs(n.x) > 0.5 else (c.x + W / 2, c.y))
        return f

    def box(self, x0, x1, y0, y1, z0, z1, m, top=None):
        self.new()
        p = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0), (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]
        for k, q in enumerate(((0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 6, 7), (3, 2, 1, 0))):
            self.face([p[i] for i in q], top if (top and k == 4) else m)

    def cyl(self, x, z, y0, y1, r, m, seg=20, r1=None):
        """Y の向きの円柱（両はしを閉じる）"""
        self.new()
        r1 = r if r1 is None else r1
        a = [2 * math.pi * k / seg for k in range(seg)]
        p0 = [(x + math.cos(t) * r, y0, z + math.sin(t) * r) for t in a]
        p1 = [(x + math.cos(t) * r1, y1, z + math.sin(t) * r1) for t in a]
        for k in range(seg):
            j = (k + 1) % seg
            self.face([p0[k], p0[j], p1[j], p1[k]], m)
        self.face(list(reversed(p0)), m)
        self.face(p1, m)

    def drum(self, x, y, z0, z1, rad, m, seg=18):
        """Z の向きの円柱（両はしを閉じる）"""
        self.new()
        a = [2 * math.pi * k / seg for k in range(seg)]
        lo = [(x + math.cos(t) * rad, y + math.sin(t) * rad, z0) for t in a]
        hi = [(x + math.cos(t) * rad, y + math.sin(t) * rad, z1) for t in a]
        for k in range(seg):
            j = (k + 1) % seg
            self.face([lo[k], lo[j], hi[j], hi[k]], m)
        self.face(list(reversed(lo)), m)
        self.face(hi, m)

    def recess(self, hgt, depth, rect, rim, wall, inner, pane, backing="concrete"):
        """1 か所をくぼませた、閉じた壁"""
        self.new()
        wx, z0, z1 = rect
        X = W / 2
        xs, zs = (-X, -wx, wx, X), (0.0, z0, z1, hgt)
        for i in range(3):
            for j in range(3):
                if not (i == 1 and j == 1):
                    self.face([(xs[i], 0, zs[j]), (xs[i + 1], 0, zs[j]), (xs[i + 1], 0, zs[j + 1]), (xs[i], 0, zs[j + 1])], wall[j])
                self.face([(xs[i], depth, zs[j]), (xs[i + 1], depth, zs[j]), (xs[i + 1], depth, zs[j + 1]), (xs[i], depth, zs[j + 1])], backing)
        r = rim
        self.face([(-wx, 0, z0), (-wx, r, z0), (wx, r, z0), (wx, 0, z0)], "concrete")
        self.face([(-wx, 0, z1), (wx, 0, z1), (wx, r, z1), (-wx, r, z1)], inner)
        self.face([(-wx, 0, z0), (-wx, 0, z1), (-wx, r, z1), (-wx, r, z0)], inner)
        self.face([(wx, 0, z0), (wx, r, z0), (wx, r, z1), (wx, 0, z1)], inner)
        self.face([(-wx, r, z0), (-wx, r, z1), (wx, r, z1), (wx, r, z0)], pane)
        for s in (-X, X):
            for j in range(3):
                self.face([(s, 0, zs[j]), (s, depth, zs[j]), (s, depth, zs[j + 1]), (s, 0, zs[j + 1])], backing)
        for z in (0.0, hgt):
            for i in range(3):
                self.face([(xs[i], 0, z), (xs[i + 1], 0, z), (xs[i + 1], depth, z), (xs[i], depth, z)], backing)
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=1e-5)
        self.open_edges = sum(1 for e in self.bm.edges if len(e.link_faces) != 2)

    def done(self, loc=(0, 0, 0)):
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        self.bm.free()
        for k in ORDER:
            me.materials.append(MATS[k])
        ob = bpy.data.objects.new(self.name, me)
        ob.location = loc
        scene.collection.objects.link(ob)
        return ob


def make_window():
    m = Mesh("window_b")
    wx, z0, z1, r = 0.85, 0.85, 2.75, 0.22
    m.recess(H, 0.40, (wx, z0, z1), r, ("tile",) * 3, "tile", "glass")
    t, a, b = 0.05, r - 0.09, r + 0.01
    for q in ((-wx, wx, z0, z0 + t), (-wx, wx, z1 - t, z1), (-wx, -wx + t, z0 + t, z1 - t), (wx - t, wx, z0 + t, z1 - t)):
        m.box(q[0], q[1], a, b, q[2], q[3], "alu")
    m.box(-0.03, 0.04, r - 0.075, b, z0 + t, z1 - t, "alu")
    m.box(-wx - 0.09, wx + 0.09, -0.07, 0.04, z0 - 0.10, z0 + 0.004, "concrete")
    m.box(-wx - 0.04, wx + 0.04, -0.04, 0.03, z1 + 0.01, z1 + 0.05, "alu")
    return [m.done()]


def shop_base(name, z0, sign):
    m = Mesh(name)
    wx, z1, r = 1.18, 3.0, 0.25
    m.recess(GH, 0.40, (wx, z0, z1), r, ("stone", "stone", "tile"), "stone", "shop")
    t = 0.05
    m.box(-wx, wx, r - 0.08, r + 0.01, z1 - t, z1, "alu")
    m.box(-wx, -wx + t, r - 0.08, r + 0.01, z0, z1 - t, "alu")
    m.box(wx - t, wx, r - 0.08, r + 0.01, z0, z1 - t, "alu")
    m.box(-wx + t, wx - t, r - 0.07, r + 0.01, 2.10, 2.16, "alu")
    # 看板（はしからはしまで）と、上のひさし
    m.box(-W / 2, W / 2, -0.10, 0.02, 3.14, 4.04, sign)
    m.box(-W / 2, W / 2, -0.55, 0.02, 3.04, 3.12, "alu")
    return m, wx, r, t


def make_shop():
    m, wx, r, t = shop_base("shop_a", 0.30, "sign_plain")
    m.box(-wx, wx, r - 0.08, r + 0.01, 0.30, 0.35, "alu")
    m.box(-0.025, 0.025, r - 0.07, r + 0.01, 0.35, 2.10, "alu")
    m.box(-wx - 0.02, wx + 0.02, -0.05, 0.03, 0.26, 0.304, "stone")
    d, wx, r, t = shop_base("door_a", 0.02, "sign")
    for a, b in ((-0.03, 0.03), (-wx + 0.05, -0.80), (0.80, wx - 0.05)):  # まん中の合わせ目と、動かないわき
        d.box(a, a + 0.05 if a < -0.5 else b, r - 0.06, r + 0.01, 0.02, 2.10, "alu")
    d.box(0.80, 0.85, r - 0.062, r + 0.01, 0.02, 2.10, "alu")
    for sx in (-0.12, 0.09):
        d.box(sx, sx + 0.03, r - 0.13, r - 0.10, 0.80, 1.35, "steel")
        for z in (0.84, 1.28):
            d.box(sx + 0.005, sx + 0.025, r - 0.11, r + 0.005, z, z + 0.03, "steel")
    d.box(-0.25, 0.25, r - 0.12, r - 0.02, 2.17, 2.25, "dark")  # 自動ドアのセンサー
    p = Mesh("parapet_a")
    p.box(-W / 2, W / 2, 0.0, 0.30, 0.0, 0.95, "tile")
    p.box(-W / 2, W / 2, -0.05, 0.35, 0.95, 1.05, "concrete")
    return [m.done(), d.done((4, 0, 0)), p.done((8, 0, 0))]


def make_ground():
    m = Mesh("sidewalk_a")  # -Y が車道の側（縁石）。上の面 = CURB
    m.box(-LEN / 2, LEN / 2, -WALK / 2 + 0.15, WALK / 2, 0.0, CURB, "curb", "paving")
    m.box(-LEN / 2, LEN / 2, -WALK / 2, -WALK / 2 + 0.15, 0.0, CURB, "curb")
    r = Mesh("road_a")  # +Y が歩道の側。上の面 = 0
    r.box(-LEN / 2, LEN / 2, -LANE / 2, LANE / 2, -0.10, 0.0, "curb", "road")
    return [m.done(), r.done((0, 8, 0))]


def loft(name, secs, sub, pick):
    """断面（右半分・下から上）を前後につないだ、左右対称の閉じた形。材質は pick(i, j) で決める"""
    n = len(secs[0][1])
    v, f, mi = [], [], []
    for x, prof in secs:
        v += [(x, y, z) for (y, z) in prof]
        v += [(x, -y, z) for (y, z) in reversed(prof[:-1])]
    r = 2 * n - 1
    for i in range(len(secs) - 1):
        for j in range(r):
            k = (j + 1) % r
            f.append((i * r + j, i * r + k, (i + 1) * r + k, (i + 1) * r + j))
            mi.append(pick(i, j))
    f += [tuple(range(r)), tuple((len(secs) - 1) * r + k for k in reversed(range(r)))]
    mi += [pick(0, -1), pick(len(secs) - 2, -1)]
    me = bpy.data.meshes.new(name)
    me.from_pydata(v, [], f)
    for k in ORDER:
        me.materials.append(MATS[k])
    me.polygons.foreach_set("material_index", [ORDER.index(q) for q in mi])
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    scene.collection.objects.link(ob)
    md = ob.modifiers.new("s", "SUBSURF")
    md.levels = md.render_levels = sub
    return ob


def apply_mods(ob):
    dg = bpy.context.evaluated_depsgraph_get()
    dg.update()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    ob.modifiers.clear()
    ob.data = me


def make_car():
    """小さめのハッチバック（長さ 4.0・はば 1.68・高さ 1.5 m）。タイヤの所は本当にくりぬく"""
    def sec(x, hw, zb, zt):
        return (x, [(hw * 0.86, zb), (hw * 0.98, zb + 0.12), (hw, (zb + zt) / 2), (hw * 0.97, zt - 0.06), (hw * 0.88, zt), (0.0, zt + 0.03)])
    body = loft("car_body", [sec(-1.99, 0.70, 0.34, 0.86), sec(-1.93, 0.79, 0.24, 0.95), sec(-1.5, 0.84, 0.2, 0.98), sec(-0.6, 0.84, 0.19, 0.96),
                             sec(0.5, 0.84, 0.19, 0.94), sec(1.1, 0.83, 0.2, 0.90), sec(1.65, 0.80, 0.22, 0.80), sec(1.9, 0.73, 0.26, 0.70),
                             sec(1.99, 0.62, 0.34, 0.60)], 2, lambda i, j: "body")
    apply_mods(body)
    cut = Mesh("cut")
    for sx in (-1.24, 1.22):
        for y0, y1 in ((0.60, 1.0), (-1.0, -0.60)):
            cut.cyl(sx, 0.31, y0, y1, 0.365, "dark", 24)
    bmesh.ops.remove_doubles(cut.bm, verts=cut.bm.verts, dist=1e-5)  # 点をつなげないと閉じた形にならず、くりぬきで車体が消える
    co = cut.done()
    bo = body.modifiers.new("b", "BOOLEAN")
    bo.operation, bo.object, bo.solver = "DIFFERENCE", co, "EXACT"
    apply_mods(body)
    bpy.data.objects.remove(co)
    chk = bmesh.new()
    chk.from_mesh(body.data)
    vol, opened = chk.calc_volume(signed=True), sum(1 for e in chk.edges if len(e.link_faces) != 2)
    chk.free()
    print("CAR BODY volume %.2f open %d" % (vol, opened))
    assert vol > 3.0 and opened == 0, "車体のくりぬきに失敗"

    def g(x, w0, w1, z0, z1):
        z0 -= 0.07  # 下を車体に差しこむ（すき間を作らない）
        return (x, [(w0, z0), (w0 * 0.985, z0 + (z1 - z0) * 0.3), (w1 * 1.02, z0 + (z1 - z0) * 0.8), (w1 * 0.94, z1 - 0.01), (w1 * 0.7, z1), (0.0, z1 + 0.01)])

    def pick(i, j):
        roof = j in (2, 7) or (2 <= i <= 4 and 3 <= j <= 6) or (i <= 1 and j in (0, 1, 8, 9))
        return "paint" if roof else "cabin"
    cabin = loft("car_cabin", [g(-1.86, 0.70, 0.64, 0.80, 0.90), g(-1.66, 0.76, 0.66, 0.92, 1.34), g(-1.35, 0.77, 0.64, 0.92, 1.45),
                               g(-0.8, 0.77, 0.63, 0.92, 1.48), g(-0.2, 0.77, 0.63, 0.91, 1.485), g(0.3, 0.77, 0.63, 0.90, 1.45),
                               g(0.62, 0.765, 0.65, 0.89, 1.30), g(0.95, 0.755, 0.69, 0.87, 1.08), g(1.25, 0.74, 0.72, 0.85, 0.90)], 1, pick)
    apply_mods(cabin)
    p = Mesh("car_parts")
    for sx in (-1.24, 1.22):
        for sd in (1, -1):
            a, b = sorted((sd * 0.625, sd * 0.815))
            p.cyl(sx, 0.30, a, b, 0.30, "rubber", 24)
            o = sd * 0.815
            p.cyl(sx, 0.30, *sorted((o, o + sd * 0.004)), 0.20, "dark", 20)
            for k in range(5):  # 5 本のスポーク（箱を回した形）
                t = 2 * math.pi * k / 5 + 0.3
                cx, cz, ux, uz = sx, 0.30, math.cos(t), math.sin(t)
                p.new()
                q = []
                for (l, wd) in ((0.02, -0.036), (0.20, -0.022), (0.20, 0.022), (0.02, 0.036)):
                    q.append((cx + ux * l - uz * wd, cz + uz * l + ux * wd))
                y0, y1 = o, o + sd * 0.018
                fr = [(x, y1, z) for x, z in q]
                bk = [(x, y0, z) for x, z in q]
                p.face(fr, "alloy")
                p.face(list(reversed(bk)), "alloy")
                for e in range(4):
                    n2 = (e + 1) % 4
                    p.face([fr[e], bk[e], bk[n2], fr[n2]], "alloy")
            p.cyl(sx, 0.30, *sorted((o, o + sd * 0.022)), 0.05, "alloy", 10)
    for sd in (1, -1):  # ミラー
        a, b = sorted((sd * 0.78, sd * 0.96))
        n0 = len(p.bm.faces)
        new = bmesh.ops.create_icosphere(p.bm, subdivisions=2, radius=1.0)["verts"]
        for v in new:
            v.co = Vector((0.71 + v.co.x * 0.075, (a + b) / 2 + v.co.y * 0.10, 1.0 + v.co.z * 0.07))
            if v.co.x < 0.69:
                v.co.x = 0.69  # 鏡の面は平ら
        p.bm.faces.ensure_lookup_table()
        for f in p.bm.faces[n0:]:
            flat = all(v.co.x < 0.6901 for v in f.verts)
            f.material_index = ORDER.index("steel" if flat else "paint")
    parts = p.done()
    for ob in (body, cabin):
        for k in ("Metres", "Bake"):
            if k not in ob.data.uv_layers:
                ob.data.uv_layers.new(name=k)
        ob.data.polygons.foreach_set("use_smooth", [True] * len(ob.data.polygons))
    bpy.ops.object.select_all(action="DESELECT")
    for ob in (body, cabin, parts):
        ob.select_set(True)
    bpy.context.view_layer.objects.active = parts
    bpy.ops.object.join()
    parts.name = parts.data.name = "car_a"
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(38))
    apply_mods(parts)
    tri = bmesh.new()  # 5 角より多い面があると、接線を書き出せない
    tri.from_mesh(parts.data)
    bmesh.ops.triangulate(tri, faces=[f for f in tri.faces if len(f.verts) > 4])
    tri.to_mesh(parts.data)
    tri.free()
    print("CAR size (m)", [round(v, 3) for v in parts.dimensions])
    return [parts]


def make_bus():
    """長さ 10.5・はば 2.49・高さ 3.0 m のオリジナルの路線バス。前が +X・扉は +Y（左）"""
    def ring(x, inset, drop):
        """角の丸い断面"""
        hw, z0, z1, rb, rt = BW / 2 - inset, 0.28 + drop * 0.35, BH - drop, 0.07, 0.20
        pts = []
        for cy, cz, rad, a0 in ((hw - rb, z0 + rb, rb, -90), (hw - rt, z1 - rt, rt, 0), (-hw + rt, z1 - rt, rt, 90), (-hw + rb, z0 + rb, rb, 180)):
            for k in range(5):
                t = math.radians(a0 + 90 * k / 4)
                pts.append((x, cy + math.cos(t) * rad, cz + math.sin(t) * rad))
        return pts

    e = BL / 2
    prof = ((-e, 0.12, 0.12), (-e + 0.03, 0.06, 0.06), (-e + 0.12, 0.015, 0.015), (-e + 0.28, 0, 0), (-2.0, 0, 0), (0.6, 0, 0), (3.0, 0, 0),
            (e - 0.40, 0, 0), (e - 0.18, 0.02, 0.03), (e - 0.05, 0.08, 0.09), (e, 0.16, 0.18))
    rings = [ring(*q) for q in prof]
    b = Mesh("bus_body")
    n = len(rings[0])
    for i in range(len(rings) - 1):
        for k in range(n):
            j = (k + 1) % n
            q = [rings[i][k], rings[i][j], rings[i + 1][j], rings[i + 1][k]]
            b.face(q, "roof" if min(v[2] for v in q) > BH - 0.10 else "bus")
    b.face(list(reversed(rings[0])), "bus")
    b.face(rings[-1], "bus")
    bmesh.ops.remove_doubles(b.bm, verts=b.bm.verts, dist=1e-5)
    body = b.done()
    cut = Mesh("cut")
    for ax in BUS_AXLES:
        for y0, y1 in ((0.80, 1.5), (-1.5, -0.80)):
            cut.cyl(ax, 0.48, y0, y1, 0.56, "dark", 28)
    bmesh.ops.remove_doubles(cut.bm, verts=cut.bm.verts, dist=1e-5)
    co = cut.done()
    bo = body.modifiers.new("b", "BOOLEAN")
    bo.operation, bo.object, bo.solver = "DIFFERENCE", co, "EXACT"
    apply_mods(body)
    bpy.data.objects.remove(co)
    chk = bmesh.new()
    chk.from_mesh(body.data)
    vol, opened = chk.calc_volume(signed=True), sum(1 for q in chk.edges if len(q.link_faces) != 2)
    chk.free()
    print("BUS BODY volume %.1f open %d" % (vol, opened))
    assert vol > 50 and opened == 0, "車体のくりぬきに失敗"
    p = Mesh("bus_parts")
    for ax in BUS_AXLES:
        for sd in (1, -1):
            y0, y1 = sorted((sd * 0.90, sd * 1.20))
            p.cyl(ax, 0.48, y0, y1, 0.48, "rubber", 28)
            o = sd * 1.20
            p.cyl(ax, 0.48, *sorted((o, o + sd * 0.006)), 0.29, "alloy", 24)
            p.cyl(ax, 0.48, *sorted((o, o + sd * 0.030)), 0.12, "steel", 16)
            for k in range(8):
                t = 2 * math.pi * k / 8
                p.cyl(ax + math.cos(t) * 0.19, 0.48 + math.sin(t) * 0.19, *sorted((o, o + sd * 0.018)), 0.020, "dark", 6)
    p.box(-2.6, 0.2, -0.85, 0.85, BH - 0.04, 3.0, "roof")  # 屋根の上の冷房
    for sd in (1, -1):  # ミラー（前の角から腕でつるす）
        a, c2 = sorted((sd * 1.10, sd * 1.36))
        p.box(e - 0.12, e + 0.02, a, c2, 2.34, 2.38, "dark")
        a, c2 = sorted((sd * 1.25, sd * 1.43))
        p.box(e - 0.10, e + 0.02, a, c2, 1.92, 2.34, "dark")
        a, c2 = sorted((sd * 1.27, sd * 1.41))
        p.box(e - 0.104, e - 0.10, a, c2, 1.95, 2.31, "steel")
    parts = p.done()
    body.data.polygons.foreach_set("use_smooth", [True] * len(body.data.polygons))
    bpy.ops.object.select_all(action="DESELECT")
    for ob in (body, parts):
        ob.select_set(True)
    bpy.context.view_layer.objects.active = parts
    bpy.ops.object.join()
    parts.name = parts.data.name = "bus_a"
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(32))
    apply_mods(parts)
    tri = bmesh.new()
    tri.from_mesh(parts.data)
    bmesh.ops.triangulate(tri, faces=[f for f in tri.faces if len(f.verts) > 4])
    tri.to_mesh(parts.data)
    tri.free()
    print("BUS size (m)", [round(v, 3) for v in parts.dimensions])
    return [parts]


def make_train():
    """オリジナルの通勤電車の部品: 扉 1 つ分の客室・運転室・台車。車体の進む向き = X"""
    def ring(x, hw, z0, z1, rb=0.06, rt=0.42):
        pts = []
        for cy, cz, rad, a0 in ((hw - rb, z0 + rb, rb, -90), (hw - rt, z1 - rt, rt, 0), (-hw + rt, z1 - rt, rt, 90), (-hw + rb, z0 + rb, rb, 180)):
            for k in range(6):
                t = math.radians(a0 + 90 * k / 5)
                pts.append((x, cy + math.cos(t) * rad, cz + math.sin(t) * rad))
        return pts

    def shell(m, rings, skin, ends):
        n = len(rings[0])
        for i in range(len(rings) - 1):
            for k in range(n):
                j = (k + 1) % n
                q = [rings[i][k], rings[i][j], rings[i + 1][j], rings[i + 1][k]]
                m.face(q, "rail_roof" if min(v[2] for v in q) > TZ1 - 0.20 else skin)
        m.face(list(reversed(rings[0])), ends[0])
        m.face(rings[-1], ends[1])
        bmesh.ops.remove_doubles(m.bm, verts=m.bm.verts, dist=1e-5)
        print("TRAIN shell open", sum(1 for e in m.bm.edges if len(e.link_faces) != 2))

    h = TW / 2
    bay = Mesh("train_bay_a")
    shell(bay, [ring(-TBAY / 2, h, TZ0, TZ1), ring(TBAY / 2, h, TZ0, TZ1)], "train", ("frame", "frame"))
    bay.box(-1.5, 1.5, -0.85, 0.85, TZ1 - 0.06, 4.02, "rail_roof")  # 屋根の冷房
    for a, b in ((-1.1, -0.1), (0.1, 1.1)):
        bay.box(a, b, -0.60, 0.60, 4.02, 4.05, "frame")
    cab = Mesh("train_cab_a")
    shell(cab, [ring(0.0, h, TZ0, TZ1), ring(0.95, h, TZ0, TZ1), ring(1.20, h - 0.03, TZ0, TZ1 - 0.03), ring(1.38, h - 0.10, TZ0, TZ1 - 0.10),
                ring(TCAB, h - 0.22, TZ0 + 0.02, TZ1 - 0.22)], "train_cab", ("frame", "train_cab"))
    cab.box(0.30, 1.30, -1.15, 1.15, 0.28, TZ0 + 0.02, "frame")  # 前の下のおおい
    cab.box(1.30, 1.42, -1.00, 1.00, 0.28, 0.62, "frame")
    cab.box(1.30, 1.72, -0.12, 0.12, 0.72, 0.94, "dark")  # 連結器
    bog = Mesh("train_bogie_a")
    for ax in (-1.05, 1.05):
        for sd in (1, -1):
            bog.cyl(ax, 0.43, *sorted((sd * 0.66, sd * 0.79)), 0.43, "frame", 24)
            bog.cyl(ax, 0.43, *sorted((sd * 0.98, sd * 1.14)), 0.15, "steel", 12)
        bog.cyl(ax, 0.43, -0.66, 0.66, 0.08, "frame", 10)
    for sd in (1, -1):
        a, b = sorted((sd * 0.86, sd * 1.02))
        bog.box(-1.45, 1.45, a, b, 0.42, 0.62, "frame")
        a, b = sorted((sd * 0.88, sd * 1.16))
        bog.box(-0.28, 0.28, a, b, 0.62, 0.96, "rubber")
    bog.box(-0.35, 0.35, -0.90, 0.90, 0.50, 0.74, "frame")
    eq = Mesh("train_under_a")  # 床の下の機械
    for a, b, z in ((-1.7, -0.5, 0.40), (-0.4, 0.5, 0.48), (0.6, 1.7, 0.36)):
        eq.box(a, b, -1.18, 1.18, z, TZ0 + 0.01, "frame")
        for sd in (1, -1):
            c0, c1 = sorted((sd * 1.18, sd * 1.195))
            eq.box(a + 0.08, b - 0.08, c0, c1, z + 0.08, TZ0 - 0.10, "steel")
    obs = [bay.done(), cab.done((8, 0, 0)), bog.done((14, 0, 0)), eq.done((20, 0, 0))]
    for ob in obs[:2]:
        ob.data.polygons.foreach_set("use_smooth", [True] * len(ob.data.polygons))
        bpy.ops.object.select_all(action="DESELECT")
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(30))
        loc = ob.location.copy()
        apply_mods(ob)
        ob.location = loc
    for ob in obs:
        t = bmesh.new()
        t.from_mesh(ob.data)
        bmesh.ops.triangulate(t, faces=[f for f in t.faces if len(f.verts) > 4])
        t.to_mesh(ob.data)
        t.free()
    return obs


def make_city():
    """福岡らしい街なみの部品: 事務所の窓・石の壁・マンションのベランダ（どれも 2.6 × 3.4 m）と、字のない屋台"""
    o = Mesh("office_a")
    wx, z0, z1, rr = 1.25, 0.06, 3.34, 0.08
    o.recess(H, 0.30, (wx, z0, z1), rr, ("panel",) * 3, "panel", "office")
    o.box(-0.03, 0.03, -0.06, rr + 0.005, z0, z1, "alu")
    o.box(-wx, wx, -0.01, rr + 0.005, 0.92, 0.98, "alu")
    t = Mesh("stone_a")
    t.recess(H, 0.40, (0.34, 0.50, 3.00), 0.28, ("cladding",) * 3, "cladding", "office")
    t.box(-0.34, 0.34, 0.20, 0.285, 1.66, 1.70, "alu")
    t.box(-0.44, 0.44, -0.05, 0.03, 0.42, 0.502, "cladding")
    b = Mesh("balcony_a")
    b.recess(H, 0.40, (0.95, 0.10, 2.20), 0.12, ("plaster",) * 3, "plaster", "glass")
    for q in ((-0.95, 0.95, 0.10, 0.15), (-0.95, 0.95, 2.15, 2.20), (-0.95, -0.90, 0.15, 2.15), (0.90, 0.95, 0.15, 2.15), (-0.03, 0.03, 0.15, 2.15)):
        b.box(q[0], q[1], 0.04, 0.125, q[2], q[3], "alu")
    b.box(-W / 2, W / 2, -1.15, 0.02, -0.10, 0.08, "concrete")
    b.box(-W / 2, W / 2, -1.15, -1.09, 0.08, 1.12, "rail_glass")
    b.box(-W / 2, W / 2, -1.17, -1.07, 1.12, 1.17, "alu")
    b.box(W / 2 - 0.03, W / 2, -1.07, 0.02, 0.08, 1.80, "plaster")  # となりとのしきり（右だけ。ならべるとつながる）
    b.box(0.42, 1.18, -0.42, -0.12, 0.10, 0.72, "acunit")
    b.cyl(0.70, 0.41, -0.428, -0.418, 0.24, "panel", 18)
    # 屋台（間口 3.0 m 以内）。正面 = -Y・床のまん中が基準点
    y = Mesh("yatai_a")
    for x in (-1.42, 1.42):
        for yy in (-1.05, 1.05):
            y.box(x - 0.035, x + 0.035, yy - 0.035, yy + 0.035, 0.0, 2.22, "wood")
    y.box(-1.45, 1.45, 1.02, 1.08, 0.10, 2.20, "stall_back")
    for x in (-1.45, 1.40):
        y.box(x, x + 0.05, 0.0, 1.02, 0.10, 2.20, "wood")
    y.box(-1.30, 1.30, -0.35, 0.05, 0.10, 0.82, "wood")  # 屋台の台
    y.box(-1.38, 1.38, -0.62, 0.12, 0.82, 0.88, "wood")
    y.box(-0.95, -0.35, -0.22, 0.02, 0.88, 1.02, "steel")  # なべ
    y.drum(0.35, -0.14, 0.88, 1.14, 0.17, "steel")
    y.box(-1.30, 1.30, -1.02, -0.76, 0.40, 0.45, "wood")  # 長いす
    for x in (-1.15, 1.07):
        y.box(x, x + 0.08, -0.98, -0.80, 0.0, 0.40, "wood")
    y.box(-1.47, 1.47, -1.10, -1.085, 1.50, 1.96, "noren")
    y.box(-1.50, 1.50, -1.12, -1.07, 1.96, 2.01, "wood")
    # 屋根（前へ下がる）。閉じた形
    y.new()
    z = lambda yy: 2.30 + (yy + 1.30) * 0.13
    q = [(-1.50, -1.30, z(-1.30)), (1.50, -1.30, z(-1.30)), (1.50, 1.20, z(1.20)), (-1.50, 1.20, z(1.20))]
    lo = [(a0, b0, c0 - 0.06) for a0, b0, c0 in q]
    y.face(q, "tarp")
    y.face(list(reversed(lo)), "tarp")
    for k in range(4):
        j = (k + 1) % 4
        y.face([lo[k], lo[j], q[j], q[k]], "tarp")
    for x in (-1.15, 1.15):  # ちょうちん（字なし）
        n0 = len(y.bm.faces)
        for v in bmesh.ops.create_icosphere(y.bm, subdivisions=2, radius=1.0)["verts"]:
            v.co = Vector((x + v.co.x * 0.15, -1.24 + v.co.y * 0.15, 1.96 + v.co.z * 0.20))
        y.bm.faces.ensure_lookup_table()
        for f in y.bm.faces[n0:]:
            f.material_index = ORDER.index("lantern")
            f.smooth = True
        y.box(x - 0.006, x + 0.006, -1.246, -1.234, 2.15, 2.27, "dark")
    return [o.done(), t.done((4, 0, 0)), b.done((8, 0, 0)), y.done((13, 0, 0))]


def make_shin():
    """オリジナルの新幹線の部品: 客室（窓だけ・扉つき）・先頭・車輪の台"""
    def ring(x, hw, z0, z1):
        hgt = z1 - z0
        rb, rt = min(0.28, hw * 0.45, hgt * 0.25), min(0.95, hw * 0.92, hgt * 0.60)
        pts = []
        for cy, cz, rad, a0 in ((hw - rb, z0 + rb, rb, -90), (hw - rt, z1 - rt, rt, 0), (-hw + rt, z1 - rt, rt, 90), (-hw + rb, z0 + rb, rb, 180)):
            for k in range(7):
                t = math.radians(a0 + 15 * k)
                pts.append((x, cy + math.cos(t) * rad, cz + math.sin(t) * rad))
        return pts

    def shell(name, rings, skin, front):
        m = Mesh(name)
        n = len(rings[0])
        for i in range(len(rings) - 1):
            for k in range(n):
                j = (k + 1) % n
                m.face([rings[i][k], rings[i][j], rings[i + 1][j], rings[i + 1][k]], skin)
        m.face(list(reversed(rings[0])), "frame")
        m.face(rings[-1], front)
        return m

    h = SW / 2
    obs = []
    for name, skin in (("shin_bay_a", "shin_bay"), ("shin_door_a", "shin_door")):
        m = shell(name, [ring(-SBAY / 2, h, SZ0, SZ1), ring(SBAY / 2, h, SZ0, SZ1)], skin, "frame")
        if name == "shin_bay_a":
            m.box(-1.6, 1.6, -0.75, 0.75, SZ1 - 0.08, SZ1 + 0.06, "rail_roof")
        obs.append(m.done((0 if name == "shin_bay_a" else 8, 0, 0)))
    rings = []
    for t in (0, 0.08, 0.16, 0.24, 0.32, 0.40, 0.48, 0.56, 0.64, 0.72, 0.80, 0.86, 0.90, 0.93, 0.955, 0.975, 0.988, 0.996, 1.0):
        u = min(t, 0.93)
        k = t * t * (3 - 2 * t)  # なめらかに下がる
        lo, hi = SZ0 + 0.30 * t ** 4, SZ1 - 2.42 * k
        f = math.sqrt(max(0.004, 1 - (max(0.0, t - 0.86) / 0.14) ** 2))  # 先を丸く閉じる
        mid, half = (lo + hi) / 2, (hi - lo) / 2 * f
        rings.append(ring(t * SNOSE, h * (1 - u ** 3.4) ** 0.5 * f, mid - half, mid + half))
    obs.append(shell("shin_nose_a", rings, "shin_nose", "shin_nose").done((20, 0, 0)))
    g = Mesh("shin_bogie_a")
    for ax in (-1.25, 1.25):
        for sd in (1, -1):
            g.cyl(ax, 0.43, *sorted((sd * 0.66, sd * 0.79)), 0.43, "frame", 20)
        g.cyl(ax, 0.43, -0.66, 0.66, 0.09, "frame", 10)
    g.box(-1.6, 1.6, 0.86, 1.02, 0.12, 0.32, "frame")
    g.box(-1.6, 1.6, -1.02, -0.86, 0.12, 0.32, "frame")
    obs.append(g.done((34, 0, 0)))
    for ob in obs[:3]:
        bpy.ops.object.select_all(action="DESELECT")
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob
        ob.data.polygons.foreach_set("use_smooth", [True] * len(ob.data.polygons))
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40))
        loc = ob.location.copy()
        apply_mods(ob)
        ob.location = loc
    return obs


def make_street():
    """街路樹（葉は閉じた小さな形・不透明）と電柱。基準点 = 地面のまん中"""
    import random
    rnd = random.Random(18)  # いつも同じ形になるように

    def limb(m, a, b, ra, rb, name, seg=8):
        """a から b への、先が細い閉じた棒"""
        m.new()
        a, b = Vector(a), Vector(b)
        d = (b - a).normalized()
        u = d.cross(Vector((0, 0, 1) if abs(d.z) < 0.9 else (1, 0, 0))).normalized()
        v = d.cross(u)
        rings = []
        for c0, rad in ((a, ra), (b, rb)):
            rings.append([tuple(c0 + (u * math.cos(2 * math.pi * k / seg) + v * math.sin(2 * math.pi * k / seg)) * rad) for k in range(seg)])
        for k in range(seg):
            j = (k + 1) % seg
            m.face([rings[0][k], rings[0][j], rings[1][j], rings[1][k]], name)
        m.face(list(reversed(rings[0])), name)
        m.face(rings[1], name)

    def ball(m, centre, size, name, sub, rough):
        n0 = len(m.bm.faces)
        for v in bmesh.ops.create_icosphere(m.bm, subdivisions=sub, radius=1.0)["verts"]:
            k = 1.0 + rnd.uniform(-rough, rough)
            v.co = Vector((centre[0] + v.co.x * size[0] * k, centre[1] + v.co.y * size[1] * k, centre[2] + v.co.z * size[2] * k))
        m.bm.faces.ensure_lookup_table()
        for f in m.bm.faces[n0:]:
            f.material_index = ORDER.index(name)
            f.smooth = True

    t = Mesh("tree_a")  # 高さ 約 6.4 m・葉の下 約 2.6 m（頭より上は広く、足もとはすっきり）
    limb(t, (0, 0, 0), (0.05, 0.02, 1.5), 0.17, 0.13, "bark", 10)
    limb(t, (0.05, 0.02, 1.42), (0.0, 0.0, 3.4), 0.13, 0.075, "bark", 10)
    for a, rise in ((0.3, 4.6), (1.7, 4.9), (2.9, 4.4), (4.1, 5.0), (5.3, 4.6)):
        limb(t, (0.02, 0.0, 2.2 + 0.18 * a), (math.cos(a) * 1.15, math.sin(a) * 1.15, rise), 0.06, 0.02, "bark", 6)
    clumps = [((0, 0, 5.15), (1.15, 1.15, 0.95))]
    for k in range(6):
        a = k * math.pi / 3 + 0.2
        clumps.append(((math.cos(a) * 1.05, math.sin(a) * 1.05, 4.05 + 0.35 * (k % 2)), (0.95, 0.95, 0.80)))
    for centre, size in clumps:
        ball(t, centre, tuple(q * 0.62 for q in size), "leaf_core", 1, 0.18)
    for _ in range(1400):  # 葉（うすく閉じた 4 面体）。しんの外がわに、厚みを持たせて散らす
        centre, size = rnd.choice(clumps)
        w = Vector((rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0, 1) + 0.15)).normalized()
        depth = rnd.uniform(0.62, 1.12)
        at = Vector((centre[0] + w.x * size[0] * depth, centre[1] + w.y * size[1] * depth, centre[2] + w.z * size[2] * depth))
        # 葉の面はだいたい外を向き、先は外と下へたれる
        face_to = (w + Vector((rnd.gauss(0, 0.45), rnd.gauss(0, 0.45), rnd.gauss(0.35, 0.45)))).normalized()
        axis = (w * 0.5 + Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-0.9, 0.2))))
        axis = (axis - face_to * axis.dot(face_to)).normalized()
        side = face_to.cross(axis).normalized()
        lg, wd = rnd.uniform(0.20, 0.34), rnd.uniform(0.065, 0.11)
        tip, l, q = at + axis * lg, at + side * wd, at - side * wd
        back = at - axis * lg * 0.45 - face_to * 0.035
        t.new()
        for tri in ((tip, l, q), (tip, back, l), (tip, q, back), (l, back, q)):
            t.face([tuple(x) for x in tri], "leaf")
    o = Mesh("pole_a")  # 電柱（高さ 9.0 m）。腕木は X の向き
    limb(o, (0, 0, 0), (0, 0, 9.0), 0.165, 0.105, "pole", 16)
    for z in (8.55, 7.75):
        o.box(-0.95, 0.95, 0.11, 0.19, z - 0.04, z + 0.04, "steel")
        for x in (-0.85, -0.35, 0.35, 0.85):
            o.drum(x, 0.15, z + 0.04, z + 0.20, 0.035, "insulator", 8)
    o.drum(0.0, -0.42, 6.15, 7.05, 0.24, "acunit", 14)  # 変圧器
    o.box(-0.16, 0.16, -0.22, -0.10, 6.30, 6.40, "steel")
    o.box(-0.16, 0.16, -0.22, -0.10, 6.80, 6.90, "steel")
    for k in range(8):  # 足場のボルト（子どもの手がとどかない高さから）
        z, sx = 2.6 + k * 0.45, (1 if k % 2 else -1)
        a, b = sorted((sx * 0.12, sx * 0.30))
        o.box(a, b, -0.012, 0.012, z, z + 0.024, "steel")
    return [t.done(), o.done((6, 0, 0))]


def make_block():
    """段階 C で足す 1 組: ビルの壁 3 種類・街路樹・街灯。
    市の景観計画の 2 枚の写真（明治通り・渡辺通り・とった日は不明）では、電柱と電線が見えず、街灯が見えたので、大通りには街灯を使う
    （写真は見るだけ。形は自作）。電柱と屋台は、この組に入れない"""
    keep = []
    for ob in make_city() + make_street():
        if ob.name.startswith(("yatai", "pole")):
            bpy.data.objects.remove(ob)
        else:
            keep.append(ob)
    for k, ob in enumerate(keep):  # 陰（AO）がまざらないように離す
        ob.location = (k * 12.0, 0, 0)
    m = Mesh("lamp_a")  # 高さ 8.0 m。腕と明かりは車道の側（-Y）へ出る
    m.drum(0, 0, 0.0, 0.10, 0.22, "lamp_post", 12)
    m.drum(0, 0, 0.10, 1.10, 0.115, "lamp_post", 12)
    m.drum(0, 0, 1.10, 7.90, 0.070, "lamp_post", 10)
    m.box(-0.035, 0.035, -1.75, 0.05, 7.82, 7.90, "lamp_post")
    m.box(-0.14, 0.14, -2.35, -1.65, 7.80, 7.92, "lamp_post")
    m.box(-0.11, 0.11, -2.30, -1.72, 7.775, 7.805, "lamp_light")
    m.box(-0.10, 0.10, -0.135, -0.105, 0.35, 0.85, "steel")  # 点検口のふた
    return keep + [m.done((len(keep) * 12.0, 0, 0))]


SETS = {"window": make_window, "shop": make_shop, "ground": make_ground, "car": make_car}
EXTRA = {"bus": make_bus, "train": make_train, "city": make_city, "shin": make_shin, "street": make_street, "block": make_block}  # 名前を書いたときだけ作る（段階 B の 4 組は変えない）
SETS.update({k: v for k, v in EXTRA.items() if ONLY and k in ONLY})


def split_ngons(ob):
    """5 角より多い面を三角形に分ける（残すと、接線を書き出せない）"""
    b = bmesh.new()
    b.from_mesh(ob.data)
    big = [f for f in b.faces if len(f.verts) > 4]
    if big:
        bmesh.ops.triangulate(b, faces=big)
        b.to_mesh(ob.data)
    b.free()


def check_solid(ob):
    """つながった形ごとに、閉じていること・面の向きがそろっていること・外を向いていることを確かめる（だめなら止める）"""
    b = bmesh.new()
    b.from_mesh(ob.data)
    b.faces.ensure_lookup_table()
    opened = sum(1 for e in b.edges if len(e.link_faces) != 2)
    mixed = sum(1 for e in b.edges if len(e.link_faces) == 2 and not e.is_contiguous)
    seen, shells, inside = set(), 0, 0
    for f0 in b.faces:
        if f0.index in seen:
            continue
        shells += 1
        seen.add(f0.index)
        todo, vol = [f0], 0.0
        org = f0.verts[0].co.copy()
        while todo:
            f = todo.pop()
            q = [v.co - org for v in f.verts]
            for k in range(1, len(q) - 1):
                vol += q[0].dot(q[k].cross(q[k + 1])) / 6
            for e in f.edges:
                for g in e.link_faces:
                    if g.index not in seen:
                        seen.add(g.index)
                        todo.append(g)
        inside += vol <= 0
    b.free()
    print("SOLID", ob.name, "shells", shells, "open", opened, "mixed", mixed, "inside-out", inside)
    assert opened == 0 and mixed == 0 and inside == 0, ob.name + " に、開いた形か裏返しの面がある"
    return {"shells": shells, "open_edges": opened, "mixed_edges": mixed, "inside_out_shells": inside}


# ---- UV と焼き ----
def unwrap(obs):
    bpy.ops.object.select_all(action="DESELECT")
    for ob in obs:
        ob.select_set(True)
        ob.data.uv_layers.active = ob.data.uv_layers["Bake"]
        ob.data.uv_layers["Bake"].active_render = True
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(76 if obs[0].name.startswith(("car", "bus")) else 60), island_margin=0.004, correct_aspect=True, scale_to_bounds=False)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.object.mode_set(mode="OBJECT")
    for ob in obs:
        shrink_hidden(ob)
        share_leaves(ob)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, scale=True, margin_method="FRACTION", merge_overlap=any(q.name.startswith("tree") for q in obs), margin=0.005 if obs[0].name.startswith(("car", "bus")) else 0.008)
    bpy.ops.object.mode_set(mode="OBJECT")


def share_leaves(ob):
    """木の葉は 1,000 枚をこえるので、高さ 6 段 × 6 種の 36 か所を分け合う（1 枚ずつだと、どれも数画素になる）"""
    if not ob.name.startswith("tree"):
        return
    b = bmesh.new()
    b.from_mesh(ob.data)
    uvl = b.loops.layers.uv["Bake"]
    b.faces.ensure_lookup_table()
    leaf = ORDER.index("leaf")
    lo = min(v.co.z for f in b.faces if f.material_index == leaf for v in f.verts)
    hi = max(v.co.z for f in b.faces if f.material_index == leaf for v in f.verts)
    uv_area = real_area = 0.0
    bark = ORDER.index("bark")
    for f in b.faces:  # 幹（LESS で縮めたあと）の、1 m あたりの UV の長さ
        if f.material_index == bark and f.calc_area() > 1e-3 and abs(f.normal.z) < 0.9:
            q = [lp[uvl].uv for lp in f.loops]
            uv_area += abs(sum(q[k].x * q[(k + 1) % len(q)].y - q[(k + 1) % len(q)].x * q[k].y for k in range(len(q)))) / 2
            real_area += f.calc_area()
    w = math.sqrt(uv_area / real_area) / LESS["bark"] * 0.22  # 葉 1 枚は 20 画素くらいでよい（色の差だけ）
    seen, count = set(), 0
    for f0 in b.faces:
        if f0.material_index != leaf or f0.index in seen:
            continue
        one, todo = [], [f0]
        seen.add(f0.index)
        while todo:
            f = todo.pop()
            one.append(f)
            for e in f.edges:
                for g in e.link_faces:
                    if g.index not in seen:
                        seen.add(g.index)
                        todo.append(g)
        mid = sum(f.calc_center_median().z for f in one) / len(one)
        row = min(5, int((mid - lo) / max(hi - lo, 1e-6) * 6))
        x, y = (count % 6) * w * 1.5 + 2.0, row * w * 1.5  # ほかの島から離れた所に置く（このあと、まとめて並べる）
        for f in one:
            for lp, (u, v) in zip(f.loops, ((0.0, 0.0), (1.0, 0.0), (0.5, 1.0))):
                lp[uvl].uv = (x + u * w, y + v * w)
        count += 1
    b.to_mesh(ob.data)
    b.free()
    print("LEAVES", ob.name, count)


# 木と街灯で、細かくなくてよい所（葉の奥のしん・幹・柱）。その分を、近くで見るビルの壁に回す
LESS = {"leaf_core": 0.22, "bark": 0.42, "lamp_post": 0.5}


def shrink_hidden(ob):
    """となりとくっつく横・上・下と、うら・床の下の島を縮めて、見える面に画素を回す（車は、下とタイヤのおく）"""
    car = ob.name.startswith(("car", "bus"))
    me = ob.data
    lo = [min(v.co[k] for v in me.vertices) for k in range(3)]
    hi = [max(v.co[k] for v in me.vertices) for k in range(3)]
    flat = ob.name.startswith(("sidewalk", "road"))
    b = bmesh.new()
    b.from_mesh(me)
    uvl = b.loops.layers.uv["Bake"]
    b.faces.ensure_lookup_table()

    def hidden(f):
        c, n = f.calc_center_median(), f.normal
        if ob.name.startswith("shin"):
            end = abs(n.x) > 0.9 and (abs(c.x - lo[0]) < 1e-3 or (ob.name in ("shin_bay_a", "shin_door_a") and abs(c.x - hi[0]) < 1e-3))
            return not ob.name.startswith("shin_bogie") and (n.z < -0.6 and c.z < 0.75 or end)
        if ob.name.startswith(("tree", "pole", "lamp")):
            return n.z < -0.9 and c.z < 0.05
        if ob.name.startswith("yatai"):
            return n.z < -0.9 and c.z < 0.05
        if ob.name.startswith("balcony"):
            return (n.y > 0.9 and c.y > 0.3) or (abs(n.x) > 0.9 and abs(abs(c.x) - W / 2) < 1e-3 and c.y > 0.03)
        if ob.name.startswith("train"):
            if n.z < -0.6:
                return True
            at_end = abs(n.x) > 0.9 and abs(c.x - lo[0]) < 1e-3 or (ob.name == "train_bay_a" and n.x > 0.9 and abs(c.x - hi[0]) < 1e-3)
            return at_end and not ob.name.startswith(("train_bogie", "train_under"))
        if car:
            return f.material_index == ORDER.index("dark") or (n.z < -0.6 and (c.z < (0.40 if ob.name.startswith("bus") else 0.32) or (c.z > 0.75 and not ob.name.startswith("bus")))) or (f.material_index == ORDER.index("rubber") and c.y * n.y < -0.1)
        if abs(n.x) > 0.9 and min(abs(c.x - lo[0]), abs(c.x - hi[0])) < 1e-3:
            return True
        if n.z < -0.9 and c.z < lo[2] + 1e-3:
            return True
        if flat:
            return n.y > 0.9 or (ob.name.startswith("road") and abs(n.y) > 0.9)
        return (n.y > 0.9 and c.y > 0.05) or (n.z > 0.9 and c.z > hi[2] - 1e-3 and not ob.name.startswith("parapet"))

    seen = set()
    for f0 in b.faces:
        if f0.index in seen:
            continue
        isl, todo = [], [f0]
        seen.add(f0.index)
        while todo:
            f = todo.pop()
            isl.append(f)
            for lp in f.loops:
                for o in lp.edge.link_loops:
                    if o.face.index in seen:
                        continue
                    if (lp[uvl].uv - o.link_loop_next[uvl].uv).length < 1e-5 and (lp.link_loop_next[uvl].uv - o[uvl].uv).length < 1e-5:
                        seen.add(o.face.index)
                        todo.append(o.face)
        small = 0.1 if all(hidden(f) for f in isl) else (LESS.get(ORDER[isl[0].material_index], 1.0) if ob.name.startswith(("tree", "lamp")) else 1.0)
        if small < 1.0:
            pts = [lp[uvl] for f in isl for lp in f.loops]
            cen = sum((q.uv for q in pts), Vector((0, 0))) / len(pts)
            for q in pts:
                q.uv = cen + (q.uv - cen) * small
    b.to_mesh(me)
    b.free()


def pixels(img):
    a = np.empty(SIZE * SIZE * 4, dtype=np.float32)
    img.pixels.foreach_get(a)
    return a.reshape(SIZE, SIZE, 4)


def fill_empty(a, mask):
    """mask が False の画素を、近くの画素の色で順にうめる（全部うまるまで）"""
    a, m = a.copy(), mask.copy()
    while not m.all():
        tot, cnt = np.zeros_like(a), np.zeros(m.shape, dtype=np.float32)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0), (1, 1), (1, -1), (-1, 1), (-1, -1)):
            ys, yd = (slice(0, SIZE - dy), slice(dy, SIZE)) if dy >= 0 else (slice(-dy, SIZE), slice(0, SIZE + dy))
            xs, xd = (slice(0, SIZE - dx), slice(dx, SIZE)) if dx >= 0 else (slice(-dx, SIZE), slice(0, SIZE + dx))
            mm = m[ys, xs]
            tot[yd, xd] += a[ys, xs] * mm[..., None]
            cnt[yd, xd] += mm
        new = (~m) & (cnt > 0)
        a[new] = tot[new] / cnt[new][:, None]
        m |= new
    return a


def bake_set(key, obs):
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    bk = scene.render.bake
    bk.margin = 0
    bk.use_clear = True
    bk.use_pass_direct = bk.use_pass_indirect = False
    bk.use_pass_color = True
    bk.normal_space = "TANGENT"
    bk.normal_r, bk.normal_g, bk.normal_b = "POS_X", "POS_Y", "POS_Z"
    bpy.ops.object.select_all(action="DESELECT")
    for ob in obs:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]

    def target(kind, srgb):
        img = bpy.data.images.new("%s_%s" % (key, kind), SIZE, SIZE, alpha=False, float_buffer=kind in ("ao", "mask"))
        img.colorspace_settings.name = "sRGB" if srgb else "Non-Color"
        for mt in MATS.values():
            nt = mt.node_tree
            nd = nt.nodes.get("BakeTarget") or nt.nodes.new("ShaderNodeTexImage")
            nd.name = "BakeTarget"
            nd.image = img
            for n in nt.nodes:
                n.select = False
            nd.select = True
            nt.nodes.active = nd
        return img

    def emit(kind, socket):
        img = target(kind, socket == "Base Color")
        undo = []
        for mt in MATS.values():
            nt = mt.node_tree
            out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
            b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
            em = nt.nodes.new("ShaderNodeEmission")
            if socket is None:
                em.inputs["Color"].default_value = (1, 1, 1, 1)
            elif b.inputs[socket].is_linked:
                nt.links.new(b.inputs[socket].links[0].from_socket, em.inputs["Color"])
            else:
                v = b.inputs[socket].default_value
                em.inputs["Color"].default_value = tuple(v) if hasattr(v, "__len__") else (v, v, v, 1)
            nt.links.new(em.outputs[0], out.inputs["Surface"])
            undo.append((nt, out, b, em))
        bpy.ops.object.bake(type="EMIT")
        for nt, out, b, em in undo:
            nt.links.new(b.outputs[0], out.inputs["Surface"])
            nt.nodes.remove(em)
        return img

    scene.cycles.samples = 1
    mask = pixels(emit("mask", None))[..., 0] > 0.5
    scene.cycles.samples = 24
    imgs = {"color": emit("color", "Base Color"), "metalness": emit("metalness", "Metallic"), "roughness": emit("roughness", "Roughness")}
    imgs["normal"] = target("normal", False)
    bpy.ops.object.bake(type="NORMAL")
    ao = target("ao", False)
    # 車の下の陰のために、床を一時に置く（焼くのは部品だけ）
    floor = None
    if key in ("car", "bus"):
        fm = bpy.data.meshes.new("floor")
        fm.from_pydata([(-6, -6, 0), (6, -6, 0), (6, 6, 0), (-6, 6, 0)], [], [(0, 1, 2, 3)])
        floor = bpy.data.objects.new("floor", fm)
        scene.collection.objects.link(floor)
    scene.cycles.samples = 64
    bpy.ops.object.bake(type="AO")
    if floor:
        bpy.data.objects.remove(floor)
    shade = pixels(ao)[..., :1]
    used = {}
    for kind, img in imgs.items():
        a = pixels(img)
        if kind == "color":
            low = 0.72 if key in ("city", "street", "block") else 0.45  # 街なみは陰を弱く（屋台の中が暗くなりすぎる）
            a[..., :3] *= low + (1 - low) * shade
        a = fill_empty(a, mask)
        a[..., 3] = 1.0
        img.pixels.foreach_set(a.reshape(-1))
        img.update()
        img.filepath_raw = os.path.join(OUT, "%s_%s.png" % (key, kind))
        img.file_format = "PNG"
        img.save()
        used[kind] = a
    print("SET", key, "used pixels %.0f%%" % (100 * mask.mean()), "rough min %.2f" % float(used["roughness"][..., 0].min()))

    # 焼いた画像だけの材質（Roblox の SurfaceAppearance と同じ組み合わせ）
    pbr = bpy.data.materials.new("pbr_" + key)
    pbr.use_nodes = True
    nt = pbr.node_tree
    b = next(x for x in nt.nodes if x.type == "BSDF_PRINCIPLED")

    def tex(img):
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = img
        return t.outputs["Color"]

    nt.links.new(tex(imgs["color"]), b.inputs["Base Color"])
    nt.links.new(tex(imgs["roughness"]), b.inputs["Roughness"])
    nt.links.new(tex(imgs["metalness"]), b.inputs["Metallic"])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nm.uv_map = "Bake"
    nt.links.new(tex(imgs["normal"]), nm.inputs["Color"])
    nt.links.new(nm.outputs[0], b.inputs["Normal"])
    for ob in obs:
        me = ob.data
        me.materials.clear()
        me.materials.append(pbr)
        me.polygons.foreach_set("material_index", [0] * len(me.polygons))
        me.uv_layers.remove(me.uv_layers["Metres"])
        me.update()
    return float(mask.mean())


report = {}


def export(ob, key, coverage):
    me = ob.data
    me.calc_loop_triangles()
    uvs = [tuple(d.uv) for d in me.uv_layers["Bake"].data]
    area = sum(p.area for p in me.polygons)
    ul = me.uv_layers["Bake"].data
    big = sorted(me.polygons, key=lambda q: -q.area)[:40]
    dens = []
    for q in big:
        c = [ul[i].uv for i in q.loop_indices]
        a = abs(sum(c[k].x * c[(k + 1) % len(c)].y - c[(k + 1) % len(c)].x * c[k].y for k in range(len(c)))) / 2
        dens.append(math.sqrt(a / q.area) * SIZE)
    density = round(max(dens))
    ob.location = (0, 0, 0)
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    ob.scale = (1 / STUD,) * 3
    bpy.ops.object.transform_apply(location=True, rotation=False, scale=True)
    report[ob.name] = {"set": key, "triangles": len(me.loop_triangles), "bounds_studs": [round(v, 3) for v in ob.dimensions], "area_m2": round(area, 2),
                       "uv_in_0_1": all(-1e-4 <= u <= 1.0001 and -1e-4 <= v <= 1.0001 for u, v in uvs), "atlas_used": round(coverage, 3), "px_per_metre": density}
    bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, ob.name + ".fbx"), use_selection=True, object_types={"MESH"}, axis_forward="-Y", axis_up="Z",
                             global_scale=0.01, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE", mesh_smooth_type="FACE",
                             use_tspace=True, add_leaf_bones=False, bake_anim=False, path_mode="STRIP")
    ob.scale = (STUD,) * 3
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    print("PART", ob.name, report[ob.name])


made = {}
for key, make in SETS.items():
    if ONLY and key not in ONLY:
        continue
    for o in scene.objects:  # 前の組の部品が、陰（AO）に入らないように
        o.hide_render = True
    obs = make()
    for ob in obs:
        split_ngons(ob)
    solid = {ob.name: check_solid(ob) for ob in obs}
    if SIZE == 0:
        continue
    unwrap(obs)
    cover = bake_set(key, obs)
    for ob in obs:
        export(ob, key, cover)
        report[ob.name].update(solid[ob.name])
        made[ob.name] = ob
if SIZE == 0:
    print("SHAPES OK")
    sys.exit(0)
json.dump(report, open(os.path.join(OUT, "kit.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)

# ---- 確かめる絵 ----
for o in list(scene.objects):
    o.hide_render = True


SHOWN = {}


def put(name, loc, rot=0.0):
    if name not in made:
        return
    SHOWN[name] = SHOWN.get(name, 0) + 1
    o = bpy.data.objects.new("show", made[name].data)
    o.location, o.rotation_euler = loc, (0, 0, rot)
    scene.collection.objects.link(o)


def block(x0, x1, y0, y1, z0, z1, col, rough=0.85):
    m = bpy.data.materials.new("show")
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value, b.inputs["Roughness"].default_value = lin(col), rough
    me = bpy.data.meshes.new("show")
    v = [(x, y, z) for z in (z0, z1) for y in (y0, y1) for x in (x0, x1)]
    me.from_pydata(v, [], [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)])
    me.materials.append(m)
    scene.collection.objects.link(bpy.data.objects.new("show", me))


COLS, ROWS = 6, 4
bw = COLS * W
front = LANE + WALK  # 建物の正面の Y（車道のまん中 = 0）
for c in range(COLS):
    x = (c + 0.5) * W - bw / 2
    put("door_a" if c == 2 else "shop_a", (x, front, CURB))
    for r in range(ROWS):
        put("window_b", (x, front, CURB + GH + r * H))
    put("parapet_a", (x, front, CURB + GH + ROWS * H))
top = CURB + GH + ROWS * H
block(-bw / 2 + 0.002, bw / 2 - 0.002, front + 0.39, front + 9, 0, top, (158, 142, 120))
for k in range(-5, 6):
    put("sidewalk_a", (k * LEN, LANE + WALK / 2, 0))
    put("road_a", (k * LEN, LANE / 2, 0))
    put("road_a", (k * LEN, -LANE / 2, 0), math.pi)
    put("sidewalk_a", (k * LEN, -LANE - WALK / 2, 0), math.pi)
block(-60, 60, -60, 70, -0.6, -0.11, (120, 118, 112))
put("car_a", (3.2, LANE - 1.75, 0), math.pi)
put("bus_a", (3.0, LANE - 1.90, 0))  # 左の扉（+Y）を歩道の側に
# 5 studs = 1.4 m の子（大きさの目安）
kx, ky = -1.4, LANE + 1.6
for (a, b, c, d, col) in ((-1, 1, 2, 4, (214, 64, 56)), (-1, -0.04, 0, 2, (38, 52, 92)), (0.04, 1, 0, 2, (38, 52, 92)), (-2, -1.04, 2, 4, (234, 190, 150)),
                          (1.04, 2, 2, 4, (234, 190, 150)), (-0.6, 0.6, 4.02, 5.0, (234, 190, 150))):
    block(kx + a * STUD, kx + b * STUD, ky - 0.5 * STUD, ky + 0.5 * STUD, CURB + c * STUD, CURB + d * STUD, col)

if "office_a" in made and "shop_a" in made:  # 高さのそろった、オリジナルのビル 3 棟（となりに置く）と屋台
    x = bw / 2 + 0.6
    plaza = None
    # back = うしろの箱の正面（部品の厚みより 0.01 手前）。窓の面と同じ所に置くと、重なってちらつく（Codex PR #128 P2）
    for part, n, floors, col, back in (("stone_a", 6, 6, (196, 186, 168), 0.39), ("plaza", 4, 0, None, 0), ("balcony_a", 3, 6, (206, 204, 196), 0.39),
                                       ("office_a", 6, 6, (70, 78, 86), 0.29)):
        wide = n * W
        if part == "plaza":  # 屋台の広場（歩道と点字ブロックの外）
            plaza = (x, x + wide)
            block(x - 0.5, x + wide, front, front + 9, 0, CURB, (150, 144, 134))
            block(x - 0.5, x + wide, front + 9, front + 9.3, 0, 7.0, (168, 160, 146))
            x += wide + 0.5
            continue
        for k in range(n):
            px = x + (k + 0.5) * W
            put("door_a" if k == n // 2 else "shop_a", (px, front, CURB))
            for q in range(floors):
                put(part, (px, front, CURB + GH + q * H))
        up = CURB + GH + floors * H
        block(x + 0.002, x + wide - 0.002, front + back, front + 9, 0, up, col)
        block(x, x + wide, front - 0.02, front + 9, up, up + 0.9, col)
        block(x + wide * 0.3, x + wide * 0.7, front + 3, front + 7, up + 0.9, up + 3.0, (150, 148, 142))
        x += wide + 0.5
    for q in range(6, 18):
        put("sidewalk_a", (q * LEN, LANE + WALK / 2, 0))
        put("road_a", (q * LEN, LANE / 2, 0))
        put("road_a", (q * LEN, -LANE / 2, 0), math.pi)
        put("sidewalk_a", (q * LEN, -LANE - WALK / 2, 0), math.pi)
    for yx in (plaza[0] + 1.9, plaza[0] + 5.3, plaza[0] + 8.7):
        put("yatai_a", (yx, front + 2.6, CURB))

if all(k in made for k in ("window_b", "shop_a", "sidewalk_a", "bus_a", "car_a", "lamp_a")):  # 段階 C の通り（約 50 m）
    SHOWN.clear()
    oy, cfront = 200.0, LANE + WALK
    cx = -24.9
    for part, n, floors, back, col in (("window_b", 6, 6, 0.39, (158, 142, 120)), ("stone_a", 5, 6, 0.39, (196, 186, 168)),
                                       ("balcony_a", 3, 6, 0.39, (206, 204, 196)), ("office_a", 5, 6, 0.29, (70, 78, 86))):
        wide = n * W
        for k in range(n):
            px = cx + (k + 0.5) * W
            put("door_a" if k == n // 2 else "shop_a", (px, oy + cfront, CURB))
            for q in range(floors):
                put(part, (px, oy + cfront, CURB + GH + q * H))
            put("parapet_a", (px, oy + cfront, CURB + GH + floors * H))
        ctop = CURB + GH + floors * H
        block(cx + 0.002, cx + wide - 0.002, oy + cfront + back, oy + cfront + 9, 0, ctop, col)
        block(cx + wide * 0.3, cx + wide * 0.7, oy + cfront + 3, oy + cfront + 7, ctop, ctop + 2.0, (150, 148, 142))
        cx += wide + 0.2
    for k in range(18):
        gx = (k - 8.5) * LEN
        put("sidewalk_a", (gx, oy + LANE + WALK / 2, 0))
        put("road_a", (gx, oy + LANE / 2, 0))
        put("road_a", (gx, oy - LANE / 2, 0), math.pi)
        put("sidewalk_a", (gx, oy - LANE - WALK / 2, 0), math.pi)
    # 木と街灯は、縁石の側（点字ブロックと通り道の外）に置く
    curb_y = oy + LANE + 0.75
    for k in range(8):
        put("tree_a", (-22.5 + k * 6.4, curb_y, CURB), k * 1.9)
    for lx in (-19.3, -0.1, 19.1):
        put("lamp_a", (lx, curb_y, CURB))
    put("bus_a", (8.0, oy + LANE - 1.85, 0.0))
    put("car_a", (-12.0, oy + LANE - 1.75, 0.0))
    put("car_a", (-3.0, oy - LANE + 1.85, 0.0), math.pi)
    for k, (w0, h0, col) in enumerate(((14, 24, (170, 160, 146)), (11, 22, (148, 156, 162)), (13, 25, (184, 176, 164)), (12, 23, (160, 150, 142)))):
        x0 = -25.0 + sum((14, 11, 13, 12)[:k])
        block(x0, x0 + w0 - 0.3, oy - LANE - WALK - 9, oy - LANE - WALK, 0, h0, col)  # 向かい側は簡単な箱
    total = sum(report[n]["triangles"] * q for n, q in SHOWN.items())
    print("STREET C", dict(SHOWN), "parts", sum(SHOWN.values()), "triangles", total)
    json.dump({"parts": dict(SHOWN), "triangles": total}, open(os.path.join(OUT, "street_c.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    for (a, b, c0, d0, col) in ((-1, 1, 2, 4, (214, 64, 56)), (-1, -0.04, 0, 2, (38, 52, 92)), (0.04, 1, 0, 2, (38, 52, 92)), (-0.6, 0.6, 4.02, 5.0, (234, 190, 150))):
        block(-6.6 + a * STUD, -6.6 + b * STUD, oy + 8.5 - 0.5 * STUD, oy + 8.5 + 0.5 * STUD, CURB + c0 * STUD, CURB + d0 * STUD, col)

if "pole_a" in made:  # 街路樹 3 本と電柱 2 本を、人の大きさとくらべる
    gy = -110.0
    block(-14, 14, gy - 5, gy + 5, -0.4, 0.0, (150, 146, 138))
    for k, tx in enumerate((-6.0, 0.0, 6.0)):
        put("tree_a", (tx, gy, 0.0), k * 2.1)
    for tx in (-9.0, 9.0):
        put("pole_a", (tx, gy + 1.0, 0.0))
    for (a, b, c0, d0, col) in ((-1, 1, 2, 4, (214, 64, 56)), (-1, -0.04, 0, 2, (38, 52, 92)), (0.04, 1, 0, 2, (38, 52, 92)), (-0.6, 0.6, 4.02, 5.0, (234, 190, 150))):
        block(2.6 + a * STUD, 2.6 + b * STUD, gy - 1.5 - 0.5 * STUD, gy - 1.5 + 0.5 * STUD, c0 * STUD, d0 * STUD, col)

if "shin_bay_a" in made:  # 先頭車と中間車（どちらも 25 m）を、簡単な高架に置く
    sy, top = -75.0, 0.0
    put("shin_nose_a", (15.0, sy, 0.0))
    for q, part in enumerate(("shin_door_a", "shin_bay_a", "shin_door_a")):
        put(part, (15.0 - SBAY * (q + 0.5), sy, 0.0))
    for q, part in enumerate(("shin_door_a", "shin_bay_a", "shin_bay_a", "shin_bay_a", "shin_door_a")):
        put(part, (-0.5 - SBAY * (q + 0.5), sy, 0.0))
    for bx in (12.5, 2.5, -3.0, -23.0):
        put("shin_bogie_a", (bx, sy, 0.0))
    block(-0.56, 0.06, sy - 1.2, sy + 1.2, 0.8, 3.2, (48, 48, 52))
    for oy in (-0.72, 0.72):
        block(-45, 45, sy + oy - 0.035, sy + oy + 0.035, -0.06, 0.0, (120, 108, 98))
    block(-45, 45, sy - 2.6, sy + 2.6, -0.5, -0.06, (150, 148, 142))
    block(-45, 45, sy + 2.6, sy + 2.8, -0.5, 0.6, (176, 174, 168))

if "train_bay_a" in made:  # 2 両の電車（1 両 = 19.5 m）を、簡単なレールに置く
    ty = -34.0
    for k, (x0, turn) in enumerate(((18.0, 0.0), (-18.5, math.pi))):
        d = 1 if not turn else -1  # x0 = 運転室と客室のさかい目
        put("train_cab_a", (x0, ty, 0.0), turn)
        for q in range(3):
            put("train_bay_a", (x0 - d * (TBAY * (q + 0.5)), ty, 0.0), turn)
        for q in (2.3, 15.2):
            put("train_bogie_a", (x0 - d * q, ty, 0.0), turn)
        for q in (6.6, 10.9):
            put("train_under_a", (x0 - d * q, ty, 0.0), turn)
    block(-0.56, 0.06, ty - 0.5, ty + 0.5, 1.10, 3.10, (48, 48, 52))  # 車両の間のほろ
    for oy in (-0.72, 0.72):
        block(-40, 40, ty + oy - 0.035, ty + oy + 0.035, -0.06, 0.0, (120, 108, 98))
    block(-40, 40, ty - 1.9, ty + 1.9, -0.35, -0.06, (128, 122, 114))

world = bpy.data.worlds.new("W")
scene.world = world
world.use_nodes = True
wn = world.node_tree
bg = next(x for x in wn.nodes if x.type == "BACKGROUND")
tc, sp, mr, rp = (wn.nodes.new(k) for k in ("ShaderNodeTexCoord", "ShaderNodeSeparateXYZ", "ShaderNodeMapRange", "ShaderNodeValToRGB"))
mr.inputs["From Min"].default_value, mr.inputs["From Max"].default_value = -1, 1
rp.color_ramp.elements[0].position, rp.color_ramp.elements[0].color = 0.47, (0.30, 0.29, 0.27, 1)
rp.color_ramp.elements[1].position, rp.color_ramp.elements[1].color = 0.95, (0.16, 0.34, 0.66, 1)
el = rp.color_ramp.elements.new(0.52)
el.color = (0.82, 0.88, 0.94, 1)
wn.links.new(tc.outputs["Generated"], sp.inputs[0])
wn.links.new(sp.outputs["Z"], mr.inputs["Value"])
wn.links.new(mr.outputs["Result"], rp.inputs[0])
wn.links.new(rp.outputs[0], bg.inputs[0])
bg.inputs[1].default_value = 0.9
sun = bpy.data.lights.new("Sun", "SUN")
sun.energy, sun.angle, sun.color = 3.8, math.radians(0.8), (1.0, 0.94, 0.84)
so = bpy.data.objects.new("Sun", sun)
so.rotation_euler = (math.radians(48), 0, math.radians(-34))
scene.collection.objects.link(so)
cam = bpy.data.cameras.new("C")
co = bpy.data.objects.new("C", cam)
scene.collection.objects.link(co)
scene.camera = co
scene.cycles.samples = 40
scene.cycles.use_denoising = True
scene.render.resolution_x, scene.render.resolution_y = 1400, 880
scene.view_settings.view_transform = "AgX"
shots = [("preview_street.png", (-9.5, -6.5, 1.7), (1.5, 8.5, 4.6), 66), ("preview_shop.png", (-3.6, 4.6, 1.7), (-0.6, 9.4, 1.9), 62),
         ("preview_car.png", (-0.6, 0.2, 1.5), (3.0, 3.8, 0.65), 52), ("preview_car_rear.png", (7.6, 0.6, 1.5), (3.3, 3.8, 0.65), 48),
         ("preview_bus.png", (15.0, 8.2, 2.3), (4.2, 3.9, 1.35), 50), ("preview_bus_right.png", (13.8, -4.6, 2.0), (4.2, 3.9, 1.35), 52),
         ("preview_bus_rear.png", (-7.5, -3.6, 2.2), (2.0, 3.9, 1.35), 54),
         ("preview_train.png", (29.0, -43.0, 2.2), (12.0, -34.0, 2.0), 50), ("preview_train_side.png", (9.0, -45.5, 2.4), (9.0, -34.0, 2.1), 72),
         ("preview_city.png", (15.0, -13.5, 1.8), (32.0, 9.4, 7.6), 78), ("preview_city_yatai.png", (25.4, 5.4, 1.75), (30.4, 12.0, 1.45), 66),
         ("preview_city_walls.png", (36.5, -7.5, 6.5), (42.0, 9.4, 11.0), 62),
         ("preview_shin.png", (37.0, -85.5, 2.6), (15.0, -75.0, 1.5), 50), ("preview_shin_side.png", (8.0, -93.0, 2.6), (8.0, -75.0, 1.8), 80),
         ("preview_trees.png", (3.0, -126.0, 2.0), (0.5, -110.0, 3.9), 62), ("preview_trees_close.png", (3.4, -116.2, 1.9), (0.2, -110.0, 3.7), 60),
         ("preview_streetc.png", (-25.0, 195.2, 1.9), (6.0, 208.5, 7.2), 74), ("preview_streetc_walk.png", (-15.5, 207.4, 1.7), (6.0, 207.0, 2.9), 72),
         ("preview_streetc_high.png", (-30.0, 194.0, 15.0), (3.0, 207.0, 6.0), 66)]
for fn, loc, look, fov in shots:
    if "streetc" in fn and not os.path.exists(os.path.join(OUT, "street_c.json")):
        continue
    if "trees" in fn and "pole_a" not in made:
        continue
    if "shin" in fn and "shin_bay_a" not in made:
        continue
    if "city" in fn and not ("office_a" in made and "shop_a" in made):
        continue
    if "train" in fn and "train_bay_a" not in made:
        continue
    if "bus" in fn and "bus_a" not in made:
        continue
    if ONLY and not (("streetc" in fn and "block" in ONLY) or ("trees" in fn and "street" in ONLY) or ("shin" in fn and "shin" in ONLY) or ("city" in fn and "city" in ONLY) or ("train" in fn and "train" in ONLY) or ("bus" in fn and "bus" in ONLY) or ("car" in fn and "car" in ONLY) or ("shop" in fn and "shop" in ONLY)):
        continue
    cam.angle = math.radians(fov)
    co.location = loc
    co.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(OUT, fn)
    bpy.ops.render.render(write_still=True, scene=scene.name)
    print("saved", fn)
