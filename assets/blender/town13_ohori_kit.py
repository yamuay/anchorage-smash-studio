"""TOWN-027: 1/13 の新しい街の「大濠の池」の見た目を、作り直した 16 か所（博多駅・ドーム・浮見堂 ukimido_b など）と同じ作り方で作り直す（v2）。

v1（TOWN-020）は今の街の池を同じ形のまま動かした物（頂点カラー × town_atlas）。v2 では、
- 画像は上げてある組だけを使う（新しい画像なし）: 池のまわりと島と橋 = station（博多駅の組・real_station_kit.py の CELLS）、
  家とボートの家 = lite（間のビルの組・real_lite_kit.py の CELLS）。頂点カラーは使わない（SurfaceAppearance は頂点カラーを見ないため）
- 形は、公開されている特ちょう（文章だけ・写真のトレースなし）から自分で決めた: 池のまわりの散歩道とジョギングのコース、
  石積みの岸、北から南へ橋でつながる 3 つの島（松の島・柳の島・桜の島）、朱色の六角の浮見堂、ボートの桟橋とスワンのボート、
  池を向いた 4〜5 階の低いマンションの並び（大濠のまわりは住宅地）、ボートの家
- 当たり（src/server/Town13Ohori.luau）は変えない。見た目を当たりに合わせた: 島の円・橋の板（上の面 0）・浮見堂の床（半径 3.5・上の面 0.3）と
  前の板・桟橋・家の箱（屋上 = 当たりの高さ h。v1 は三角屋根が箱から出ていた）・ボートの家の箱（屋上 3.6）・木の幹の位置
- 会社・店・実在の建物の名前・ロゴ・模様・写真なし。橋と浮見堂の形は実物の写しではない（公開の前に権利を見直す）

使い方（Blender 4.x / 5.x か pip の bpy。街の .blend は使わない・保存しない・アップロードしない）:
    python assets/blender/town13_ohori_kit.py -- <出力フォルダ>
    （blender --background --factory-startup --python assets/blender/town13_ohori_kit.py -- <出力フォルダ> でもよい）
出力（原点の目印 Origin_Marker_<名前> = 街の基準点。座標 = 新しい街の座標 studs・Blender の X = 街の x・Y = 街の z・Z = 高さ）:
    town13_ohori.fbx            池のまわり・島・橋・浮見堂・桟橋・スワン・木（station の組）
    town13_ohori_season.fbx     季節で色が変わる葉（島の桜。画像なし・色は WorldClockService が付ける）
    town13_ohori_breakables.fbx こわせる建物 Brk_<id>_1（家 oh01〜oh16・ボートの家 ohboat。lite の組。夜の窓 Night_Brk_<id> は作らない＝v1 と同じ）
    town13_ohori_kit.json       三角形・大きさ・SHA-256・画像の組・閉じた形の検査・こわせる建物の一覧
家の場所と大きさ・ボートの家は src/server/Town13Ohori.luau の HOUSES・BOATHOUSE を読む（ちがう形は作らない）。
"""
import hashlib
import json
import math
import os
import re
import sys

import bpy  # bmesh より先に読む（pip の bpy）
import bmesh

HERE = os.path.dirname(os.path.abspath(__file__))
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(ARGS[0]) if ARGS else os.path.join(HERE, "..", "meshes", "town13")
os.makedirs(OUT, exist_ok=True)
REPO = os.path.normpath(os.path.join(HERE, "..", ".."))

for ob in list(bpy.data.objects):  # pip の bpy は、はじめの箱などがあるので消す
    bpy.data.objects.remove(ob)
scene = bpy.context.scene

# ---- 画像の置き場所（1024 のときの画素・左下が 0）。上げてある組のまま（ファイルの文字とくらべて確かめる） ----
STATION = {
    "panel": (32, 32, 270, 250), "stone": (366, 32, 270, 250), "glass": (700, 32, 290, 250),
    "shop": (32, 346, 270, 250), "bay": (366, 346, 270, 150), "clock": (700, 346, 250, 250),
    "soffit": (366, 560, 270, 36), "roof": (32, 660, 200, 200), "wood": (296, 660, 160, 160), "grass": (520, 660, 120, 120),
    "ledge": (704, 660, 90, 90), "fin": (858, 660, 90, 90), "red": (296, 884, 60, 60), "leaf": (420, 884, 80, 80),
    "paint": (564, 844, 60, 60),
}
_st_src = open(os.path.join(HERE, "real_station_kit.py"), encoding="utf-8").read()
assert all(('"%s": %s' % (k, v)) in _st_src for k, v in STATION.items()), "real_station_kit.py の置き場所が変わった"
_lite_src = open(os.path.join(HERE, "real_lite_kit.py"), encoding="utf-8").read()
_ns = {}
exec(_lite_src[_lite_src.index("SIGNS = "):_lite_src.index("\n", _lite_src.index("SIGNS = "))] + "\n"
     + _lite_src[_lite_src.index("GUTTER = 24"):_lite_src.index("for name, (x, y, w, h) in CELLS.items():")], _ns)
LITE = dict(_ns["CELLS"])
SETS = {"station": STATION, "lite": LITE, "plain": {"plain": (0, 0, 1024, 1024)}}
M2S = (1 / 13) / 0.28  # m → 1/13 の studs（1 stud = 0.28 m）


class Mesh:
    """閉じた形を、点を共有しながら作る。cells = 画像の組の置き場所"""

    def __init__(self, name, cells):
        self.name, self.cells, self.bm, self.cache = name, cells, bmesh.new(), {}
        self.uv = self.bm.loops.layers.uv.new("UVMap")

    def new_shell(self):
        self.cache = {}

    def vert(self, p):
        key = tuple(round(v, 5) for v in p)
        if key not in self.cache:
            self.cache[key] = self.bm.verts.new(p)
        return self.cache[key]

    def poly(self, pts, cell, uvs=None):
        """pts = 外から見て左まわり。uvs = 置き場所の中の 0〜1（無ければ、面の上に投げて 0〜1 に広げる）"""
        f = self.bm.faces.new([self.vert(p) for p in pts])
        x, y, w, h = self.cells[cell]
        if uvs is None:
            a = [pts[1][k] - pts[0][k] for k in range(3)]
            b = [pts[-1][k] - pts[0][k] for k in range(3)]
            n = (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])
            la = math.sqrt(sum(c * c for c in a)) or 1e-9
            u = [c / la for c in a]
            ln = math.sqrt(sum(c * c for c in n)) or 1e-9
            nn = [c / ln for c in n]
            v = (nn[1] * u[2] - nn[2] * u[1], nn[2] * u[0] - nn[0] * u[2], nn[0] * u[1] - nn[1] * u[0])
            pu = [sum((p[k] - pts[0][k]) * u[k] for k in range(3)) for p in pts]
            pv = [sum((p[k] - pts[0][k]) * v[k] for k in range(3)) for p in pts]
            du, dv = (max(pu) - min(pu)) or 1e-9, (max(pv) - min(pv)) or 1e-9
            uvs = [((q - min(pu)) / du, (r - min(pv)) / dv) for q, r in zip(pu, pv)]
        for lp, (uu, vv) in zip(f.loops, uvs):
            lp[self.uv].uv = ((x + min(max(uu, 0.0), 1.0) * w) / 1024, (y + min(max(vv, 0.0), 1.0) * h) / 1024)

    def done(self, coll):
        bmesh.ops.triangulate(self.bm, faces=[f for f in self.bm.faces if len(f.verts) > 4])
        self.bm.normal_update()
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        self.bm.free()
        for p in me.polygons:
            p.use_smooth = False
        ob = bpy.data.objects.new(self.name, me)
        coll.objects.link(ob)
        return ob


QUAD = [(0, 0), (1, 0), (1, 1), (0, 1)]


def box(m, x0, x1, y0, y1, z0, z1, side, top=None, bottom=None, uv=None):
    """軸に平行な箱（Blender の座標: Y = 街の z・Z = 高さ）。uv = 横の面の置き場所の中の (u1, v1)（タイルの一部を使うとき）"""
    m.new_shell()
    top, bottom = top or side, bottom or side
    su = [(0, 0), (uv[0], 0), (uv[0], uv[1]), (0, uv[1])] if uv else None
    m.poly([(x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1)], side, su)
    m.poly([(x1, y0, z0), (x1, y1, z0), (x1, y1, z1), (x1, y0, z1)], side, su)
    m.poly([(x1, y1, z0), (x0, y1, z0), (x0, y1, z1), (x1, y1, z1)], side, su)
    m.poly([(x0, y1, z0), (x0, y0, z0), (x0, y0, z1), (x0, y1, z1)], side, su)
    m.poly([(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)], top)
    m.poly([(x0, y1, z0), (x1, y1, z0), (x1, y0, z0), (x0, y0, z0)], bottom)


def slab(m, x0, x1, y0, y1, z0, z1, top, side=None, step=4.0):
    """長い板（道・橋の床）。長い向きに step ごとに分けて、上の面の画像の大きさをそろえる（はしの面は分けない＝閉じた形のまま）"""
    m.new_shell()
    side = side or top
    alongx = (x1 - x0) >= (y1 - y0)
    L0, L1 = (x0, x1) if alongx else (y0, y1)
    n = max(1, round((L1 - L0) / step))
    cuts = [L0 + (L1 - L0) * k / n for k in range(n + 1)]

    def P(s, t, z):  # s = 長い向き・t = 短い向き
        return (s, t, z) if alongx else (t, s, z)

    a0, a1 = (y0, y1) if alongx else (x0, x1)
    for k in range(n):
        s0, s1 = cuts[k], cuts[k + 1]
        if alongx:
            m.poly([P(s0, a0, z1), P(s1, a0, z1), P(s1, a1, z1), P(s0, a1, z1)], top, QUAD)
            m.poly([P(s0, a1, z0), P(s1, a1, z0), P(s1, a0, z0), P(s0, a0, z0)], side)
            m.poly([P(s0, a0, z0), P(s1, a0, z0), P(s1, a0, z1), P(s0, a0, z1)], side)
            m.poly([P(s1, a1, z0), P(s0, a1, z0), P(s0, a1, z1), P(s1, a1, z1)], side)
        else:
            m.poly([P(s0, a1, z1), P(s1, a1, z1), P(s1, a0, z1), P(s0, a0, z1)], top, [(0, 1), (1, 1), (1, 0), (0, 0)])
            m.poly([P(s0, a0, z0), P(s1, a0, z0), P(s1, a1, z0), P(s0, a1, z0)], side)
            m.poly([P(s0, a1, z0), P(s1, a1, z0), P(s1, a1, z1), P(s0, a1, z1)], side)
            m.poly([P(s1, a0, z0), P(s0, a0, z0), P(s0, a0, z1), P(s1, a0, z1)], side)
    if alongx:
        m.poly([P(L0, a1, z0), P(L0, a0, z0), P(L0, a0, z1), P(L0, a1, z1)], side)
        m.poly([P(L1, a0, z0), P(L1, a1, z0), P(L1, a1, z1), P(L1, a0, z1)], side)
    else:
        m.poly([P(L0, a0, z0), P(L0, a1, z0), P(L0, a1, z1), P(L0, a0, z1)], side)
        m.poly([P(L1, a1, z0), P(L1, a0, z0), P(L1, a0, z1), P(L1, a1, z1)], side)


def ring(r, n, z, cx=0.0, cy=0.0, spin=0.0, wob=None):
    return [(cx + r * (wob[k] if wob else 1) * math.cos(2 * math.pi * k / n + spin), cy + r * (wob[k] if wob else 1) * math.sin(2 * math.pi * k / n + spin), z) for k in range(n)]


def rings(m, rs, cells, top, under, cap_uv=False):
    """同じ数の点の輪（上から見て左まわり）を下から順につなぐ。top / under = ふたの置き場所（None = 点にしぼる輪で閉じる）"""
    m.new_shell()
    n = len(rs[0])
    for k in range(len(rs) - 1):
        for i in range(n):
            j = (i + 1) % n
            m.poly([rs[k][i], rs[k][j], rs[k + 1][j], rs[k + 1][i]], cells[k], QUAD)
    m.poly(list(rs[-1]), top)
    m.poly(list(reversed(rs[0])), under)


def cone(m, rs, apex, cells, apex_cell, under):
    """輪をつないで、さいごはとがらせる（屋根・松の葉）"""
    m.new_shell()
    n = len(rs[0])
    for k in range(len(rs) - 1):
        for i in range(n):
            j = (i + 1) % n
            m.poly([rs[k][i], rs[k][j], rs[k + 1][j], rs[k + 1][i]], cells[k], QUAD)
    for i in range(n):
        j = (i + 1) % n
        m.poly([rs[-1][i], rs[-1][j], apex], apex_cell, [(0, 0), (1, 0), (0.5, 1)])
    m.poly(list(reversed(rs[0])), under)


def gem(m, x, y, z0, r, h, cell="leaf", n=6, squash=1.0, spin=0.0):
    """葉のかたまり（n 角の双すい）。squash = 横長（y の向きを縮める）"""
    m.new_shell()
    rr = [(x + r * math.cos(2 * math.pi * k / n + spin), y + r * squash * math.sin(2 * math.pi * k / n + spin), z0 + h * 0.42) for k in range(n)]
    for k in range(n):
        j = (k + 1) % n
        m.poly([rr[k], rr[j], (x, y, z0 + h)], cell, [(0, 0), (1, 0), (0.5, 1)])
        m.poly([rr[j], rr[k], (x, y, z0)], cell, [(0, 0), (1, 0), (0.5, 1)])


def puff(m, x, y, z0, r, h, cell="leaf", n=6, spin=0.0):
    """丸い葉のかたまり（下と上をしぼった n 角の玉）"""
    rs = [ring(r * 0.55, n, z0 + h * 0.08, x, y, spin), ring(r, n, z0 + h * 0.42, x, y, spin + math.pi / n), ring(r * 0.72, n, z0 + h * 0.8, x, y, spin)]
    m.new_shell()
    for k in range(2):
        for i in range(n):
            j = (i + 1) % n
            m.poly([rs[k][i], rs[k][j], rs[k + 1][j], rs[k + 1][i]], cell, QUAD)
    for i in range(n):
        j = (i + 1) % n
        m.poly([rs[2][i], rs[2][j], (x, y, z0 + h)], cell, [(0, 0), (1, 0), (0.5, 1)])
        m.poly([rs[0][j], rs[0][i], (x, y, z0)], cell, [(0, 0), (1, 0), (0.5, 1)])


def bar(m, a, b, w, h, cell):
    """a → b の角材（上下はまっすぐ）。a・b = 下の面のまん中"""
    dx, dy = b[0] - a[0], b[1] - a[1]
    n = math.hypot(dx, dy)
    sx, sy = -dy / n * w / 2, dx / n * w / 2
    lo = [(a[0] - sx, a[1] - sy, a[2]), (b[0] - sx, b[1] - sy, b[2]), (b[0] + sx, b[1] + sy, b[2]), (a[0] + sx, a[1] + sy, a[2])]
    hi = [(p[0], p[1], p[2] + h) for p in lo]
    m.new_shell()
    m.poly(list(reversed(lo)), cell, QUAD)
    m.poly(hi, cell, QUAD)
    for k in range(4):
        j = (k + 1) % 4
        m.poly([lo[k], lo[j], hi[j], hi[k]], cell, QUAD)


def post(m, x, y, z0, z1, r, cell, n=4, cap=None, spin=math.pi / 4):
    """柱（n 角）。cap = (高さ, 置き場所) で、上にぎぼし（とがった頭）"""
    if cap:
        cone(m, [ring(r, n, z0, x, y, spin), ring(r, n, z1, x, y, spin), ring(r * 1.25, n, z1 + cap[0] * 0.2, x, y, spin)], (x, y, z1 + cap[0]), [cell, cap[1]], cap[1], cell)
    else:
        rings(m, [ring(r, n, z0, x, y, spin), ring(r, n, z1, x, y, spin)], [cell], cell, cell)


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
        todo, vol, org = [f0], 0.0, f0.verts[0].co.copy()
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
    assert opened == 0 and mixed == 0 and inside == 0, "%s: 開いた辺 %d・向きのちがう辺 %d・裏返し %d" % (ob.name, opened, mixed, inside)
    return {"shells": shells, "open_edges": opened, "mixed_edges": mixed, "inside_out_shells": inside}


def export_group(name, objs, fname, set_name):
    """1 つの FBX（1 つの Model）。原点の目印を足し、画像なしの素材で書き出す（FBX に PC の場所を入れない）"""
    coll = bpy.data.collections.new(name)
    scene.collection.children.link(coll)
    mat = bpy.data.materials.get("pbr_" + set_name) or bpy.data.materials.new("pbr_" + set_name)
    solid, tris = {}, 0
    for ob in objs:
        for c in list(ob.users_collection):
            c.objects.unlink(ob)
        coll.objects.link(ob)
        solid[ob.name] = check_solid(ob)
        ob.data.materials.clear()
        ob.data.materials.append(mat)
        ob.data.calc_loop_triangles()
        tris += len(ob.data.loop_triangles)
    mk = Mesh("Origin_Marker_" + name, SETS["station"])
    box(mk, -0.1, 0.1, -0.1, 0.1, -0.1, 0.1, "paint")
    marker = mk.done(coll)
    marker.data.materials.append(mat)
    path = os.path.join(OUT, fname)
    bpy.ops.object.select_all(action="DESELECT")
    for o in coll.objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = coll.objects[0]
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"MESH"}, axis_forward="-Y", axis_up="Z",
                             global_scale=0.01, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE", mesh_smooth_type="FACE",
                             use_tspace=True, use_mesh_modifiers=False, add_leaf_bones=False, bake_anim=False, path_mode="STRIP")
    data = open(path, "rb").read()
    for bad in (b"/home/", b"/root", b"/tmp/", b"C:\\Users", b"/Users/", b".png"):
        assert bad not in data, "FBX に PC の場所か画像が入った: %r" % bad
    xs, ys, zs = [], [], []
    for ob in objs:
        for v in ob.data.vertices:
            xs.append(v.co.x)
            ys.append(v.co.y)
            zs.append(v.co.z)
    uv_ok = all(0 <= q.uv[0] <= 1 and 0 <= q.uv[1] <= 1 for ob in objs for q in ob.data.uv_layers["UVMap"].data)
    return {"file": fname, "model": name, "meshes": [o.name for o in objs], "tris": tris, "bytes": len(data),
            "sha256": hashlib.sha256(data).hexdigest(), "set": set_name, "uv_in_0_1": uv_ok,
            "bounds": {"x0": round(min(xs), 2), "x1": round(max(xs), 2), "z0": round(min(ys), 2), "z1": round(max(ys), 2), "y0": round(min(zs), 2), "y1": round(max(zs), 2)},
            "solid": {"shells": sum(s["shells"] for s in solid.values()), "open_edges": 0, "mixed_edges": 0, "inside_out_shells": 0}}


# ======== ここから上は town13_beach_kit.py も読む（道具だけ）。ここから下が大濠 ========

DX, DZ = 102.0, 3.0  # 今の街の池 → 新しい街（Town13Layout.MOVE.ohori）
_layout = open(os.path.join(REPO, "src", "shared", "Town13Layout.luau"), encoding="utf-8").read()
_m = re.search(r"ohori\s*=\s*\{\s*x\s*=\s*(-?[\d.]+)\s*,\s*z\s*=\s*(-?[\d.]+)\s*\}", _layout)
assert _m and float(_m.group(1)) == DX and float(_m.group(2)) == DZ, "Town13Layout.MOVE.ohori とずれの数がちがう"
_w = re.search(r"\n\s*ohori\s*=\s*\{\s*x0\s*=\s*([-\d.]+),\s*x1\s*=\s*([-\d.]+),\s*z0\s*=\s*([-\d.]+),\s*z1\s*=\s*([-\d.]+)\s*\}", _layout)
PX0, PX1, PZ0, PZ1 = (float(v) for v in _w.groups())  # 池の水の穴（TOWN-019 の WATER.ohori）
# TOWN-039: Luau は池ごと REALMAP.ohori だけずらして置く（FBX はずらす前の場所で作る）。水の穴もずらす前にもどしてくらべる
_r = re.search(r"REALMAP = \{\s*ohori = \{ x = (-?[\d.]+), z = (-?[\d.]+) \}", _layout)
RX, RZ = (float(_r.group(1)), float(_r.group(2))) if _r else (0.0, 0.0)
PX0, PX1, PZ0, PZ1 = PX0 - RX, PX1 - RX, PZ0 - RZ, PZ1 - RZ
assert (PX0, PX1, PZ0, PZ1) == (198.0, 270.0, 75.0, 131.0), "池の水の穴の場所が変わった"

_lua = open(os.path.join(REPO, "src", "server", "Town13Ohori.luau"), encoding="utf-8").read()
HOUSES = []
for row in re.findall(r'\{\s*"(oh\d\d)",\s*([-\d.]+),\s*([-\d.]+),\s*([-\d.]+),\s*([-\d.]+),\s*([-\d.]+),\s*(\d+),\s*(\d+)\s*\}', _lua):
    HOUSES.append((row[0],) + tuple(float(v) for v in row[1:6]) + (int(row[6]), int(row[7])))
assert len(HOUSES) == 16, "Town13Ohori.luau の HOUSES が読めない（%d）" % len(HOUSES)
_b = re.search(r"BOATHOUSE\s*=\s*\{\s*x0\s*=\s*([-\d.]+),\s*x1\s*=\s*([-\d.]+),\s*z0\s*=\s*([-\d.]+),\s*z1\s*=\s*([-\d.]+),\s*h\s*=\s*([-\d.]+)", _lua)
BX0, BX1, BZ0, BZ1, BH = (float(v) for v in _b.groups())


def N(x, z):
    """今の街の座標（Town13Ohori.luau の pond() に書いてある数）→ 新しい街の座標"""
    return x + DX, z + DZ


# 名前 Town13_Ohori_V2_Main = v2 のしるし（Town13Ohori.luau は、これがあるときだけ Luau の桟橋を当たりだけにする。v1 には桟橋のメッシュが無い）
main = Mesh("Town13_Ohori_V2_Main", STATION)
season = Mesh("Season_Sakura_1", SETS["plain"])

# ---- 散歩道（明るい石のしき石）とジョギングのコース（赤い走る帯・白い線・スタートの線） ----
for (x0, x1, z0, z1) in ((93, 171, 69, 72), (93, 171, 128, 131), (93, 96, 72, 128), (168, 171, 72, 128)):
    (a, c), (b, d) = N(x0, z0), N(x1, z1)
    slab(main, a, b, c, d, -0.05, 0.05, "soffit", step=10.0)
for (x0, x1, z0, z1) in ((93, 171, 69, 70.3), (93, 171, 129.7, 131), (93, 94.3, 70.3, 129.7), (169.7, 171, 70.3, 129.7)):
    (a, c), (b, d) = N(x0, z0), N(x1, z1)
    slab(main, a, b, c, d, 0.0, 0.07, "red", step=16.0)
for (x0, x1, z0, z1) in ((94.3, 169.7, 70.3, 70.42), (94.3, 169.7, 129.58, 129.7), (94.3, 94.42, 70.42, 129.58), (169.58, 169.7, 70.42, 129.58)):
    (a, c), (b, d) = N(x0, z0), N(x1, z1)
    box(main, a, b, c, d, 0.0, 0.085, "ledge")
for (x0, x1, z0, z1) in ((93, 171, 69.62, 69.68), (93, 171, 130.32, 130.38), (93.62, 93.68, 70.3, 129.7), (170.32, 170.38, 70.3, 129.7)):
    (a, c), (b, d) = N(x0, z0), N(x1, z1)  # 2 本の走る帯の間の細い線
    box(main, a, b, c, d, 0.0, 0.08, "ledge")
(a, c), (b, d) = N(131.8, 69), N(132.2, 70.3)
box(main, a, b, c, d, 0.0, 0.088, "ledge")  # スタートの線
for (x, z) in ((112, 68.4), (152, 131.6), (92.4, 100), (171.6, 100)):  # きょりの柱（文字なしの白い札）
    x, z = N(x, z)
    post(main, x, z, 0.0, 1.5, 0.12, "fin", n=4)
    box(main, x - 0.35, x + 0.35, z - 0.05, z + 0.05, 1.05, 1.65, "ledge")

# ---- 池の岸の石積み（水の穴のまわり・上 0.1・水の中まで）。橋と桟橋の口は開ける ----
CURB = 0.35
gaps_n = [(N(130.2, 0)[0], N(133.8, 0)[0])]  # 北の橋
gaps_s = [(N(130.2, 0)[0], N(133.8, 0)[0]), (N(148.5, 0)[0], N(151.5, 0)[0])]  # 南の橋・桟橋


def curb_x(z0, z1, gaps):
    xs = [PX0 - CURB]
    for g0, g1 in gaps:
        xs += [g0, g1]
    xs.append(PX1 + CURB)
    for k in range(0, len(xs), 2):
        slab(main, xs[k], xs[k + 1], z0, z1, -0.9, 0.1, "roof", step=12.0)


curb_x(PZ0 - CURB, PZ0, gaps_n)
curb_x(PZ1, PZ1 + CURB, gaps_s)
slab(main, PX0 - CURB, PX0, PZ0, PZ1, -0.9, 0.1, "roof", step=12.0)
slab(main, PX1, PX1 + CURB, PZ0, PZ1, -0.9, 0.1, "roof", step=12.0)

# ---- 島 3 つ（当たり = 円柱 半径 6.5・5・6.5、上の面 0）。石積みのふち・芝・島をつらぬく砂利の道 ----
ISLANDS = [(132, 86, 6.5, "pine"), (132, 100, 5.0, "willow"), (132, 114, 6.5, "sakura")]
for (ox, oz, r, kind) in ISLANDS:
    x, z = N(ox, oz)
    seg = 20
    rings(main, [ring(r + 0.45, seg, -0.9, x, z), ring(r + 0.12, seg, -0.25, x, z), ring(r, seg, 0.0, x, z), ring(r - 0.25, seg, 0.03, x, z)],
          ["roof", "roof", "roof"], "grass", "roof")
    slab(main, x - 1.6, x + 1.6, z - r + 0.25, z + r - 0.25, 0.0, 0.05, "roof", step=3.0)  # 砂利の道（橋から橋へ）
    for s in (-1, 1):  # 道のふちの低い石
        slab(main, x + s * 1.6 - 0.08, x + s * 1.6 + 0.08, z - r + 0.4, z + r - 0.4, 0.0, 0.12, "roof", step=20.0)

# ---- 橋 4 つ（当たり = x 130.2〜133.8・上の面 0）。北と南の長い橋は朱のらんかん、島どうしの短い橋は石のらんかん ----
BRIDGES = [(71, 80.6, "red"), (91.4, 96, "stone"), (104, 108.6, "stone"), (119.4, 129, "red")]
bx0, bx1 = N(130.2, 0)[0], N(133.8, 0)[0]
for (z0, z1, rail) in BRIDGES:
    z0, z1 = z0 + DZ, z1 + DZ
    slab(main, bx0, bx1, z0, z1, -0.18, 0.0, "wood", side="fin", step=2.4)  # 板の床（上の面は当たりと同じ 0）
    box(main, bx0 - 0.06, bx0 + 0.18, z0, z1, -0.5, -0.12, rail if rail == "red" else "roof")  # 両がわのけた
    box(main, bx1 - 0.18, bx1 + 0.06, z0, z1, -0.5, -0.12, rail if rail == "red" else "roof")
    n = max(2, round((z1 - z0) / 1.6))
    for s in (bx0 + 0.12, bx1 - 0.12):
        for k in range(n + 1):
            zz = z0 + (z1 - z0) * k / n
            post(main, s, zz, 0.0, 1.0, 0.09 if rail == "red" else 0.12, rail, n=4, cap=(0.28, "fin" if rail == "red" else "roof") if k in (0, n) else None)
        bar(main, (s, z0, 0.86), (s, z1, 0.86), 0.12, 0.1, rail)  # 上の手すり
        bar(main, (s, z0, 0.42), (s, z1, 0.42), 0.07, 0.06, rail)  # 中の横木
    for k in range(1, n):
        if k % 2 == 0 or n <= 3:
            zz = z0 + (z1 - z0) * k / n
            for xx in (bx0 + 0.6, bx1 - 0.6):  # 水の中の橋のあし
                post(main, xx, zz, -2.0, -0.18, 0.16, "roof", n=4)
            box(main, bx0 + 0.3, bx1 - 0.3, zz - 0.12, zz + 0.12, -0.42, -0.18, "fin")

# ---- 浮見堂（当たり = 床 半径 3.5・-0.4〜0.3、前の板 x 118〜126.5・z 84.4〜87.6・上 0） ----
ux, uz = N(117, 86)
HEX = [(ux + 3.5 * math.cos(math.pi / 3 * k), uz + 3.5 * math.sin(math.pi / 3 * k)) for k in range(6)]
rings(main, [ring(3.75, 6, -1.0, ux, uz), ring(3.5, 6, -0.4, ux, uz), ring(3.5, 6, 0.12, ux, uz), ring(3.5, 6, 0.3, ux, uz)],
      ["roof", "roof", "red"], "wood", "roof")  # 石の台と、朱のふちの木の床
(a, c), (b, d) = N(118, 84.4), N(126.5, 87.6)
slab(main, a, b, c, d, -0.16, 0.0, "wood", side="fin", step=1.4)  # 島への板の道
for zz in (c + 0.1, d - 0.1):
    bar(main, (a + 0.4, zz, 0.7), (b, zz, 0.7), 0.1, 0.08, "red")
    for k in range(5):
        post(main, a + 0.4 + (b - a - 0.4) * k / 4, zz, 0.0, 0.78, 0.07, "red")
for k in range(1, 4):
    xx = a + (b - a) * k / 4
    post(main, xx, c + 0.5, -2.0, -0.16, 0.13, "roof", n=4)
    post(main, xx, d - 0.5, -2.0, -0.16, 0.13, "roof", n=4)
for k in range(6):  # 朱の柱 6 本と、柱の間のらんかん（板の道の側 2 つは開ける）
    a1, a2 = math.pi / 3 * k, math.pi / 3 * (k + 1)
    p1 = (ux + 2.95 * math.cos(a1), uz + 2.95 * math.sin(a1))
    p2 = (ux + 2.95 * math.cos(a2), uz + 2.95 * math.sin(a2))
    post(main, p1[0], p1[1], 0.3, 3.15, 0.15, "red", n=6, spin=0.0)
    if k not in (0, 5):
        bar(main, (p1[0], p1[1], 1.05), (p2[0], p2[1], 1.05), 0.1, 0.1, "red")
        bar(main, (p1[0], p1[1], 0.55), (p2[0], p2[1], 0.55), 0.06, 0.06, "red")
rings(main, [ring(3.25, 6, 2.85, ux, uz), ring(3.25, 6, 3.2, ux, uz)], ["red"], "red", "red")  # 柱の上のはり
cone(main, [ring(4.7, 6, 3.2, ux, uz), ring(4.7, 6, 3.42, ux, uz), ring(3.0, 6, 3.95, ux, uz), ring(2.2, 6, 4.25, ux, uz)],
     (ux, uz, 4.42), ["fin", "fin", "fin"], "fin", "red")  # 下の屋根（反りを 2 段の折れで見せる）
cone(main, [ring(2.35, 6, 4.25, ux, uz), ring(2.35, 6, 4.4, ux, uz), ring(1.1, 6, 5.1, ux, uz)], (ux, uz, 5.6), ["fin", "fin"], "fin", "fin")  # 上の屋根
rings(main, [ring(0.16, 6, 5.5, ux, uz), ring(0.16, 6, 5.75, ux, uz), ring(0.28, 6, 5.85, ux, uz), ring(0.05, 6, 6.2, ux, uz)], ["fin", "fin", "fin"], "fin", "fin")  # 宝珠

# ---- 桟橋（当たり = x 148.5〜151.5・z 121〜128.5・-0.3〜0.05）とスワンのボート ----
(a, c), (b, d) = N(148.5, 121), N(151.5, 128.5)
slab(main, a, b, c, d, -0.3, 0.05, "wood", side="fin", step=1.2)
for zz in (124.4, 127.4, 130.4):
    for xx in (a + 0.2, b - 0.2):
        post(main, xx, zz, -2.2, 0.55, 0.15, "wood", n=4)
for zz in (c + 0.5, c + 3.5):
    box(main, a + 0.05, a + 0.35, zz - 0.1, zz + 0.1, 0.05, 0.25, "fin")  # ボートをつなぐ金具
    box(main, b - 0.35, b - 0.05, zz - 0.1, zz + 0.1, 0.05, 0.25, "fin")


def swan(m, x, z, yaw=0.0):
    """スワンのボート（白い舟・首・頭。当たりは今と同じ、Luau の見た目だけの部品）。頭は +x の向き"""
    c, s = math.cos(yaw), math.sin(yaw)

    def R(px, pz, py):
        return (x + px * c - pz * s, z + px * s + pz * c, py)

    lo = [R(1.6 * math.cos(2 * math.pi * k / 10), 0.9 * math.sin(2 * math.pi * k / 10), -0.45) for k in range(10)]
    mid = [R(2.0 * math.cos(2 * math.pi * k / 10), 1.25 * math.sin(2 * math.pi * k / 10), 0.25) for k in range(10)]
    top = [R(1.85 * math.cos(2 * math.pi * k / 10) - 0.15, 1.15 * math.sin(2 * math.pi * k / 10), 0.55) for k in range(10)]
    rings(m, [lo, mid, top], ["ledge", "ledge"], "ledge", "ledge")
    # 羽（うしろが上がる）・座席の屋根はなし（スワンの形だけ）
    m.new_shell()
    wing = [R(-1.7, -0.5, 0.55), R(-0.2, -0.95, 0.55), R(0.6, -0.6, 0.55), R(0.6, 0.6, 0.55), R(-0.2, 0.95, 0.55), R(-1.7, 0.5, 0.55)]
    up = [(p[0], p[1], p[2] + (0.9 if i in (0, 5) else 0.35)) for i, p in enumerate(wing)]
    rings(m, [wing, up], ["ledge"], "ledge", "ledge")
    # 首（2 本の角材をつないだ S 字）と頭とくちばし
    bar(m, R(1.3, 0, 0.55), R(1.65, 0, 1.4), 0.32, 0.32, "ledge")
    bar(m, R(1.45, 0, 1.6), R(1.55, 0, 2.2), 0.3, 0.3, "ledge")
    gem(m, R(1.65, 0, 0)[0], R(1.65, 0, 0)[1], 2.05, 0.32, 0.6, cell="ledge", n=5)
    bar(m, R(1.85, 0, 2.25), R(2.3, 0, 2.2), 0.14, 0.12, "red")


swan(main, *N(110, 104))
swan(main, *N(152, 92), yaw=math.radians(160))
swan(main, *N(146.6, 123.2), yaw=math.radians(90))  # 桟橋につないであるボート（当たりなし・水の上）

# ---- 木（幹の場所は Luau の当たりの幹と同じ）。岸の広葉樹・島の松・柳の島の灯ろう・桜（葉は季節の部品） ----


def trunk(m, x, z, h, r=0.36, cell="wood"):
    rings(m, [ring(r, 5, -0.05, x, z), ring(r * 0.7, 5, h, x, z)], ["wood"], cell, cell)


def broadleaf(m, x, z, s=1.0, cell="leaf", seed=0):
    trunk(m, x, z, 2.7 * s)
    puff(m, x - 0.3 * s, z + 0.2 * s, 1.9 * s, 2.1 * s, 2.9 * s, cell=cell, n=7, spin=seed)
    puff(m, x + 0.8 * s, z - 0.6 * s, 2.6 * s, 1.5 * s, 2.4 * s, cell=cell, n=6, spin=seed + 1)


def pine(m, x, z, s=1.0, lean=(0.6, 0.3)):
    """庭の松: 少し傾いた幹と、平たい葉の段（3 つ）"""
    mx, mz = x + lean[0] * s, z + lean[1] * s
    rings(m, [ring(0.36 * s, 5, -0.05, x, z), ring(0.26 * s, 5, 2.0 * s, mx, mz)], ["wood"], "wood", "wood")
    rings(m, [ring(0.12 * s, 4, 1.2 * s, x + 0.25 * s, z + 0.12 * s), ring(0.08 * s, 4, 1.5 * s, x - 1.0 * s, z + 0.5 * s)], ["wood"], "wood", "wood")  # 横の枝
    for (dx, dz, y, r) in ((0.0, 0.0, 2.15, 1.8), (-1.25, 0.55, 1.35, 1.15), (0.95, -0.75, 2.85, 1.2), (0.3, 0.2, 3.25, 0.8)):
        puff(m, mx + dx * s, mz + dz * s, y * s, r * s, 0.75 * s, cell="leaf", n=7, spin=dx)


def lantern(m, x, z):
    """石の灯ろう（雪見灯ろうの形を自分で決めた）"""
    for (a, b, c) in ((0.0, 0.25, 0.3), (0.25, 0.9, 0.12)):
        post(m, x, z, a, b, c, "roof", n=6, spin=0.0)
    box(m, x - 0.35, x + 0.35, z - 0.35, z + 0.35, 0.9, 1.25, "roof")
    cone(m, [ring(0.75, 6, 1.25, x, z), ring(0.75, 6, 1.35, x, z)], (x, z, 1.75), ["roof"], "roof", "roof")


shore = [(100, 68), (116, 67), (148, 67), (164, 68), (172, 84), (172, 116), (160, 133), (142, 134), (120, 134), (102, 133)]
for i, (x, z) in enumerate(shore):
    x, z = N(x, z)
    broadleaf(main, x, z, 1.0, "leaf" if i % 3 else "grass", seed=i * 0.7)
pine(main, *N(135.5, 86), s=0.9)  # Luau の当たりの幹（round 0.8）と同じ場所
pine(main, *N(128.3, 88.5), s=0.8, lean=(-0.5, 0.4))
pine(main, *N(131.2, 81.4), s=0.7, lean=(0.3, -0.5))
lantern(main, *N(129.2, 83.2))
lantern(main, *N(134.8, 101.8))
for (x, z, s) in ((128.5, 114, 0.8), (135.6, 116.5, 0.75)):  # 桜（幹 = 当たりと同じ場所）
    x, z = N(x, z)
    trunk(main, x, z, 2.4 * s)
    for (dx, dz, y, r) in ((0.0, 0.0, 1.8, 2.2), (0.9, 0.6, 2.4, 1.5), (-0.9, -0.5, 2.3, 1.4)):
        puff(season, x + dx * s, z + dz * s, y * s, r * s, 2.5 * s, cell="plain", n=7, spin=dx)

# ---- ベンチと街灯 ----


def bench(m, x, z, along_x=True):
    if along_x:
        box(m, x - 1.0, x + 1.0, z - 0.3, z + 0.3, 0.42, 0.52, "wood")
        box(m, x - 1.0, x + 1.0, z + 0.22, z + 0.32, 0.6, 1.05, "wood")
        for s in (-0.85, 0.85):
            box(m, x + s - 0.06, x + s + 0.06, z - 0.3, z + 0.3, 0.0, 0.42, "fin")
    else:
        box(m, x - 0.3, x + 0.3, z - 1.0, z + 1.0, 0.42, 0.52, "wood")
        box(m, x + 0.22, x + 0.32, z - 1.0, z + 1.0, 0.6, 1.05, "wood")
        for s in (-0.85, 0.85):
            box(m, x - 0.3, x + 0.3, z + s - 0.06, z + s + 0.06, 0.0, 0.42, "fin")


def lamp(m, x, z, h=3.6):
    post(m, x, z, 0.0, h, 0.09, "fin", n=6)
    rings(m, [ring(0.13, 6, h, x, z), ring(0.2, 6, h + 0.42, x, z)], ["ledge"], "ledge", "ledge")
    cone(m, [ring(0.27, 6, h + 0.42, x, z), ring(0.27, 6, h + 0.48, x, z)], (x, z, h + 0.68), ["fin"], "fin", "fin")


for (x, z, ax) in ((108, 70.5, True), (156, 70.5, True), (94.5, 100, False), (169.5, 100, False), (126, 129.8, True)):
    bench(main, *N(x, z), ax)
for (x, z) in ((94, 70), (170, 70), (94, 130), (170, 130), (126, 70), (138, 70)):
    lamp(main, *N(x, z))

# ---- ボートの家の前の板の台（当たり = x B0+1〜B1-1・z B0-1.6〜B0・上 0.12・こわれない） ----
slab(main, BX0 + 1, BX1 - 1, BZ0 - 1.6, BZ0, -0.05, 0.12, "wood", side="fin", step=1.2)

# ======== こわせる建物（lite の組）: 家 16 けん・ボートの家 ========
GH = 4.2 * M2S  # 1 階の高さ（studs）
BAY, FLOOR2 = 2.6 * M2S, 3.4 * M2S  # 窓 1 つの間口・2 階からの 1 階の高さ
WALL_OF = {1: "stone", 2: "balcony", 3: "brick", 4: "stone", 5: "balcony", 6: "brick", 7: "balcony"}  # 壁の色の番号 → 壁の画像
CAP_OF = {"stone": "cap_stone", "balcony": "cap_balcony", "brick": "cap_brick", "plaster": "concrete"}


def wall_grid(m, x0, x1, y0, y1, zs, cell_of, bays_x, bays_y):
    """箱の 4 つの壁を、窓 2 つ × 2 階を 1 枚の絵にして、ます目でならべる（点を共有＝閉じた形）。
    zs = 段の高さ（下から）。cell_of(段, 壁) → (置き場所, その段が何階分か)。屋上と底は、まわりの点を全部使う 1 つの面"""
    m.new_shell()

    def cols(a, b, nb):
        out, k = [], 0
        while k < nb:
            c = min(2, nb - k)
            out.append((a + (b - a) * k / nb, a + (b - a) * (k + c) / nb, c))
            k += c
        return out

    walls = [  # 外から見て左 → 右の向きの辺
        ((x0, y0), (x1, y0), bays_x, "f"), ((x1, y0), (x1, y1), bays_y, "r"), ((x1, y1), (x0, y1), bays_x, "b"), ((x0, y1), (x0, y0), bays_y, "l")]
    border = []
    for (a, b, nb, side) in walls:
        L = math.hypot(b[0] - a[0], b[1] - a[1])
        for (s0, s1, c) in cols(0.0, L, nb):
            p0 = (a[0] + (b[0] - a[0]) * s0 / L, a[1] + (b[1] - a[1]) * s0 / L)
            p1 = (a[0] + (b[0] - a[0]) * s1 / L, a[1] + (b[1] - a[1]) * s1 / L)
            border.append(p0)
            for k in range(len(zs) - 1):
                cell, floors = cell_of(k, side)
                m.poly([(p0[0], p0[1], zs[k]), (p1[0], p1[1], zs[k]), (p1[0], p1[1], zs[k + 1]), (p0[0], p0[1], zs[k + 1])], cell,
                       [(0, 0), (c / 2, 0), (c / 2, floors), (0, floors)])
    m.poly([(p[0], p[1], zs[-1]) for p in border], "roof", [((p[0] - x0) / (x1 - x0), (p[1] - y0) / (y1 - y0)) for p in border])
    m.poly([(p[0], p[1], zs[0]) for p in reversed(border)], "concrete")


def apartment(m, cx, cz, w, d, h, wall, front):
    """池を向いた低いマンション（屋上 = 当たりの箱の高さ h）。front = +1（池が +z）か -1"""
    x0, x1, y0, y1 = cx - w / 2, cx + w / 2, cz - d / 2, cz + d / 2
    nbx, nby = max(2, round(w / BAY)), max(2, round(d / BAY))
    up = h - GH
    nf = max(1, round(up / FLOOR2))
    fh = up / nf
    zs = [0.0, GH] + [GH + fh * k for k in range(2, nf + 1, 2)]
    if zs[-1] < h - 1e-6:
        zs.append(h)

    def cell_of(k, side):
        if k == 0:
            return "plaster", 1.0
        floors = round((zs[k + 1] - zs[k]) / fh)
        return wall, floors / 2

    wall_grid(m, x0, x1, y0, y1, zs, cell_of, nbx, nby)
    cap = CAP_OF[wall]
    t, ph = 0.12, 0.28  # 屋上のふち（パラペット）。当たりより 0.28 だけ上（こわせる四角の y1 = h + 0.5 の中）
    m.new_shell()
    outer = [(x0, y0, h), (x1, y0, h), (x1, y1, h), (x0, y1, h)]
    inner = [(x0 + t, y0 + t, h), (x1 - t, y0 + t, h), (x1 - t, y1 - t, h), (x0 + t, y1 - t, h)]
    oup = [(p[0], p[1], h + ph) for p in outer]
    iup = [(p[0], p[1], h + ph) for p in inner]
    for k in range(4):
        j = (k + 1) % 4
        m.poly([outer[k], outer[j], oup[j], oup[k]], cap)
        m.poly([iup[k], iup[j], inner[j], inner[k]], cap)
        m.poly([oup[k], oup[j], iup[j], iup[k]], cap)
        m.poly([inner[k], inner[j], outer[j], outer[k]], cap)
    # 屋上の機械と、1 階の入口（ひさし・ガラスの戸）。正面 = 池の側
    ux_ = cx - w * 0.22
    box(m, ux_ - 0.45, ux_ + 0.45, cz - 0.35, cz + 0.35, h, h + 0.42, "unit", "metal")
    fy = y1 if front > 0 else y0
    o = 0.55 * front
    box(m, cx - 0.9, cx + 0.9, min(fy, fy + o), max(fy, fy + o), GH * 0.78, GH * 0.86, "metal")
    box(m, cx - 0.55, cx + 0.55, min(fy, fy + 0.04 * front), max(fy, fy + 0.04 * front), 0.0, GH * 0.72, "rail")
    # ベランダの床（池の側の 2 階から上の、各階。手すりはガラス）
    if wall == "balcony":
        ya, yb = (fy, fy + 0.45) if front > 0 else (fy - 0.45, fy)
        yr = yb - 0.04 if front > 0 else ya
        for i in range(nf):
            z = GH + fh * i
            box(m, x0 + 0.12, x1 - 0.12, ya, yb, z, z + 0.07, "concrete")
            box(m, x0 + 0.12, x1 - 0.12, yr, yr + 0.04, z + 0.07, z + 0.36, "rail")

brk = {}
for (hid, x, z, w, d, h, wi, ri) in HOUSES:
    m = Mesh("Brk_%s_1" % hid, LITE)
    apartment(m, x, z, w, d, h, WALL_OF[wi], +1 if z < (PZ0 + PZ1) / 2 else -1)
    brk[hid] = m
# ボートの家（白い壁・池の側に大きなガラス・平らな屋根と深いひさし。屋上 = 当たり BH）
m = Mesh("Brk_ohboat_1", LITE)
nb = max(2, round((BX1 - BX0) / BAY))
wall_grid(m, BX0, BX1, BZ0, BZ1, [0.0, GH, BH], lambda k, side: ("rail", 1.0) if (k == 0 and side == "f") else ("plaster", 1.0), nb, max(2, round((BZ1 - BZ0) / BAY)))
box(m, BX0 - 0.6, BX1 + 0.6, BZ0 - 1.2, BZ0, BH - 0.18, BH, "metal", "roof")  # 池の側のひさし（板の台の上）
for xx in (BX0 + 0.6, (BX0 + BX1) / 2, BX1 - 0.6):
    box(m, xx - 0.08, xx + 0.08, BZ0 - 1.1, BZ0 - 0.94, 0.0, BH - 0.18, "metal")
m.new_shell()
t, ph = 0.12, 0.3
outer = [(BX0, BZ0, BH), (BX1, BZ0, BH), (BX1, BZ1, BH), (BX0, BZ1, BH)]
inner = [(BX0 + t, BZ0 + t, BH), (BX1 - t, BZ0 + t, BH), (BX1 - t, BZ1 - t, BH), (BX0 + t, BZ1 - t, BH)]
for k in range(4):
    j = (k + 1) % 4
    oa, ob_ = outer[k], outer[j]
    ia, ib = inner[k], inner[j]
    m.poly([oa, ob_, (ob_[0], ob_[1], BH + ph), (oa[0], oa[1], BH + ph)], "concrete")
    m.poly([(ia[0], ia[1], BH + ph), (ib[0], ib[1], BH + ph), ib, ia], "concrete")
    m.poly([(oa[0], oa[1], BH + ph), (ob_[0], ob_[1], BH + ph), (ib[0], ib[1], BH + ph), (ia[0], ia[1], BH + ph)], "concrete")
    m.poly([ia, ib, ob_, oa], "concrete")
brk["ohboat"] = m

# ======== 書き出し ========
coll0 = scene.collection
objs_main = [main.done(coll0)]
objs_season = [season.done(coll0)]
objs_brk = [brk[k].done(coll0) for k in sorted(brk)]
report = {"_comment": "TOWN-027 大濠の池 v2（town13_ohori_kit.py が書く）。座標 = 新しい街の座標（studs）。基準点 = 街の基準点（Origin_Marker）。"
                      "set = SurfaceAppearance に使う上げ済みの画像の組（assets/studio/build_town13.luau の SETS）。plain = 画像なし",
          "move": {"x": DX, "z": DZ}, "files": [], "breakables": []}
report["files"].append(export_group("Town13Ohori", objs_main, "town13_ohori.fbx", "station"))
report["files"].append(export_group("Town13OhoriSeason", objs_season, "town13_ohori_season.fbx", "plain"))
report["files"].append(export_group("Town13OhoriBreakables", objs_brk, "town13_ohori_breakables.fbx", "lite"))
labels = {"ohboat": "ボートの家"}
# こわせる四角（x0..y1）は v1 と同じ数のまま（当たりの箱を横に 0.5・上に 0.5 広げた物）。scripts/gen-town13-smash.py が読んで
# Town13SmashLayout.json に書くので、見た目を作り直しても、こわせる四角（数字）は変えない。メッシュの外わくは mesh_bounds に書き、四角から
# 1.0 より外に出ないことを確かめる（TownSmashService の MARGIN_FIT 1.6 より内側。見た目は属性 TownId でも集まる）
RECTS = {hid: (x - w / 2 - 0.5, x + w / 2 + 0.5, z - d / 2 - 0.5, z + d / 2 + 0.5, h + 0.5) for (hid, x, z, w, d, h, wi, ri) in HOUSES}
RECTS["ohboat"] = (BX0 - 0.5, BX1 + 0.5, BZ0 - 0.5, BZ1 + 0.5, BH + 0.5)
for ob in objs_brk:
    bid = ob.name[4:-2]
    xs = [v.co.x for v in ob.data.vertices]
    ys = [v.co.y for v in ob.data.vertices]
    zs = [v.co.z for v in ob.data.vertices]
    ob.data.calc_loop_triangles()
    rx0, rx1, rz0, rz1, ry1 = RECTS[bid]
    assert min(xs) >= rx0 - 1.0 and max(xs) <= rx1 + 1.0 and min(ys) >= rz0 - 1.0 and max(ys) <= rz1 + 1.0 and max(zs) <= ry1 + 1e-6, bid + ": 見た目がこわせる四角から出た"
    report["breakables"].append({"id": bid, "label": labels.get(bid, "家"), "tris": len(ob.data.loop_triangles),
                                 "x0": round(rx0, 2), "x1": round(rx1, 2), "z0": round(rz0, 2), "z1": round(rz1, 2), "y0": 0.0, "y1": round(ry1, 2),
                                 "mesh_bounds": {"x0": round(min(xs), 2), "x1": round(max(xs), 2), "z0": round(min(ys), 2), "z1": round(max(ys), 2),
                                                 "y0": round(min(zs), 2), "y1": round(max(zs), 2)}})
report["total_tris"] = sum(f["tris"] for f in report["files"])
assert report["total_tris"] <= 11000, "大濠の上限 11,000 三角形をこえた: %d" % report["total_tris"]
with open(os.path.join(OUT, "town13_ohori_kit.json"), "w", encoding="utf-8", newline="\n") as fh:
    json.dump(report, fh, ensure_ascii=False, indent=1)
for f in report["files"]:
    print(f["model"], f["tris"], "tris", f["sha256"][:12], f["bounds"])
print("TOTAL", report["total_tris"], "breakables", len(report["breakables"]))
