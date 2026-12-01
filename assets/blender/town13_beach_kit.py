"""TOWN-027: 1/13 の新しい街の「百道の浜」の見た目（海の家・海の上の台と柵・ねいすとパラソル・ヤシ・板の道・写真の台・浜の鳥居）を、
作り直した 16 か所と同じ作り方（上げてある station の組をはる・1 つの部品 = 1 つのメッシュ）で作る。

今の浜（src/server/Town13Play.luau の build・TownPhotoSpot.luau の台と鳥居）は、色つきの箱と円柱だけ。当たり・こわせる四角・写真の場所・数は変えない。
見た目を当たりに合わせた: 海の上の台と木の道（上 0.45）・柵の高さ（1.42）・海の家（seahouse の四角 x 162.3〜169.7・z −9.6〜−5.2・y 0.45〜6.8 の中）・
ヤシの幹（当たりの円柱と同じ場所・高さ）・写真の台（半径 1.8・上 0.2）・鳥居（Config.PHOTO.TORII の幅 5・高さ 6 と同じ柱の場所）。
形は自分で決めた一般的な形（実在の店・海の家・神社の写しではない）。字・ロゴ・模様・写真・外の素材なし。新しい画像なし。

使い方（pip の bpy か blender --background）:
    python assets/blender/town13_beach_kit.py -- <出力フォルダ>
出力: t13b_<名前>.fbx（1 つの FBX = 1 つのメッシュ・名前 = t13b_<名前>）と t13b_kit.json（三角形・大きさ・基準点・SHA-256・閉じた形の検査）。
基準点 = Blender の原点 = 下の BASE の街の座標（高さ y = 0）。Blender の X = 街の x・Y = 街の z（正面の向きは Town13Play.luau の turn = 0 のまま）。
道具（Mesh・box・slab・check_solid など）は town13_ohori_kit.py の前半をそのまま読む。
"""
import hashlib
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
_src = open(os.path.join(HERE, "town13_ohori_kit.py"), encoding="utf-8").read()
_ns = {"__name__": "town13_beach_tools", "__file__": os.path.join(HERE, "town13_ohori_kit.py")}
exec(compile(_src[:_src.index("# ======== ここから上は town13_beach_kit.py も読む")], "town13_ohori_kit.py", "exec"), _ns)
globals().update({k: v for k, v in _ns.items() if not k.startswith("__")})
import bpy  # noqa: E402

# 部品ごとの基準点（街の座標 x, z）。Town13Play.luau の BEACH_MESHES と同じ数
BASE = {
    "t13b_seahouse": (166.0, -7.4),
    "t13b_deck": (166.0, -4.6),
    "t13b_boardwalk": (136.0, 12.7),
    "t13b_lounger": (0.0, 0.0),  # ねいすの足もとのまん中（置く場所は Town13Play.luau）
    "t13b_palm_55": (0.0, 0.0), "t13b_palm_61": (0.0, 0.0), "t13b_palm_67": (0.0, 0.0),  # 幹の根もと
    "t13b_torii": (0.0, 0.0),  # 2 本の柱のまん中（柱は Y = 街の z にならぶ）
    "t13b_stand": (0.0, 0.0),  # 写真の台のまん中
}
parts = {}


def part(name):
    m = Mesh(name, STATION)
    parts[name] = m
    return m


def L(name, x, z):
    """街の座標 → その部品の中の座標"""
    bx, bz = BASE[name]
    return x - bx, z - bz


# ---- 海の家（白い板の壁・腰は木・池の側に大きな窓・灰色の金属の切妻の屋根・見はりの小さな塔・陸の側に日よけと受けつけの台） ----
m = part("t13b_seahouse")
D = 0.45  # 台の上の面（海の家の床）
x0, x1, z0, z1 = -3.5, 3.5, -2.0, 2.0  # 当たり SeaHouse（x 162.5〜169.5・z −9.4〜−5.4）と同じ
box(m, x0, x1, z0, z1, D, D + 0.9, "wood")  # 腰板
box(m, x0, x1, z0, z1, D + 0.9, 3.6, "ledge", top="ledge")  # 白い壁（屋根の下まで）
for (a, b) in ((-2.9, -1.3), (1.3, 2.9)):  # 陸の側（+z）の窓と、海の側の窓
    box(m, a, b, z1, z1 + 0.04, D + 1.15, D + 2.2, "glass")
    box(m, a, b, z0 - 0.04, z0, D + 1.15, D + 2.2, "glass")
box(m, -0.9, 0.9, z1, z1 + 0.04, D, D + 2.15, "fin")  # 戸口（暗い）
box(m, -1.2, 1.2, z1 + 0.04, z1 + 0.5, D + 0.9, D + 1.0, "wood")  # 受けつけの台
box(m, x0 - 0.05, x1 + 0.05, z1 + 0.04, z1 + 1.35, D + 2.35, D + 2.45, "red")  # 日よけ（赤）
for xx in (x0 + 0.2, x1 - 0.2):
    box(m, xx - 0.06, xx + 0.06, z1 + 1.2, z1 + 1.32, D, D + 2.35, "fin")
box(m, x0 - 0.05, x1 + 0.05, z1 + 1.3, z1 + 1.36, D + 2.0, D + 2.35, "ledge")  # 日よけのふちの白い布
# 切妻の屋根（棟は x の向き）: 当たりと同じ 3.6 から 4.8 まで・のきは 0.3 出す
m.new_shell()
w, d, y0, rh = 3.8, 2.4, 3.6, 1.2
tk = 0.14
A = [(-w, -d, y0), (w, -d, y0), (w, d, y0), (-w, d, y0)]
R0, R1 = (-w, 0.0, y0 + rh), (w, 0.0, y0 + rh)
Au = [(p[0], p[1], p[2] + tk) for p in A]
R0u, R1u = (R0[0], R0[1], R0[2] + tk), (R1[0], R1[1], R1[2] + tk)
m.poly([Au[0], Au[1], R1u, R0u], "fin")
m.poly([Au[2], Au[3], R0u, R1u], "fin")
m.poly([A[1], A[0], R0, R1], "ledge")  # のきの裏
m.poly([A[3], A[2], R1, R0], "ledge")
m.poly([A[0], A[1], Au[1], Au[0]], "ledge")
m.poly([A[2], A[3], Au[3], Au[2]], "ledge")
m.poly([A[3], R0, R0u, Au[3]], "ledge")
m.poly([R0, A[0], Au[0], R0u], "ledge")
m.poly([A[1], R1, R1u, Au[1]], "ledge")
m.poly([R1, A[2], Au[2], R1u], "ledge")
# 妻の三角の壁（屋根の下を閉じる）
for sx in (-3.5, 3.5):
    m.new_shell()
    t0 = (sx, -2.0, 3.6)
    t1 = (sx, 2.0, 3.6)
    t2 = (sx, 0.0, 4.6)
    th_ = 0.05 * (1 if sx > 0 else -1)
    u0, u1, u2 = (sx - th_, -2.0, 3.6), (sx - th_, 2.0, 3.6), (sx - th_, 0.0, 4.6)
    if sx > 0:
        m.poly([t0, t1, t2], "ledge")
        m.poly([u1, u0, u2], "ledge")
        m.poly([u0, u1, t1, t0], "ledge")
        m.poly([u1, u2, t2, t1], "ledge")
        m.poly([u2, u0, t0, t2], "ledge")
    else:
        m.poly([t1, t0, t2], "ledge")
        m.poly([u0, u1, u2], "ledge")
        m.poly([t0, t1, u1, u0], "ledge")
        m.poly([t1, t2, u2, u1], "ledge")
        m.poly([t2, t0, u0, u2], "ledge")
# 見はりの塔（当たりの箱 x 167.2〜169・z −8.3〜−6.5・3.6〜5.6 と同じ）と小さな屋根
tx0, tz0, tx1, tz1 = L("t13b_seahouse", 167.2, -8.3)[0], L("t13b_seahouse", 167.2, -8.3)[1], L("t13b_seahouse", 169.0, -6.5)[0], L("t13b_seahouse", 169.0, -6.5)[1]
box(m, tx0, tx1, tz0, tz1, 4.0, 5.6, "ledge")
box(m, tx0 - 0.02, tx1 + 0.02, tz0 + 0.3, tz1 - 0.3, 4.6, 5.3, "glass")
cone(m, [ring(1.45, 4, 5.6, (tx0 + tx1) / 2, (tz0 + tz1) / 2, math.pi / 4), ring(1.45, 4, 5.72, (tx0 + tx1) / 2, (tz0 + tz1) / 2, math.pi / 4)],
     ((tx0 + tx1) / 2, (tz0 + tz1) / 2, 6.7), ["fin"], "fin", "ledge")
box(m, -2.4, -0.6, z1 + 0.04, z1 + 0.1, 3.0, 3.45, "ledge", top="ledge")  # 字のない白い看板の板

# ---- 海の上の台と木の道（上 0.45）・柱・低い白い柵（当たりの高さ 1.42 まで） ----
m = part("t13b_deck")
P = lambda x, z: L("t13b_deck", x, z)  # noqa: E731
(a, c), (b, e) = P(158, -10.4), P(174, -4)
slab(m, a, b, c, e, -0.3, 0.45, "wood", side="wood", step=5.4)
(a2, c2), (b2, e2) = P(164, -4), P(168, 1.2)
slab(m, a2, b2, c2, e2, -0.3, 0.45, "wood", side="wood", step=2.6)
for (x, z) in ((158.4, -10), (173.6, -10), (158.4, -4.4), (173.6, -4.4), (164.3, -1.5), (167.7, -1.5), (166.0, -7.2)):
    px, pz = P(x, z)
    post(m, px, pz, -2.2, -0.3, 0.2, "wood", n=4)
FENCES = [((158, 174, -10.4, -10.2)), ((158, 158.2, -10.4, -4)), ((173.8, 174, -10.4, -4)), ((158, 164, -4.2, -4)), ((168, 174, -4.2, -4)),
          ((163.8, 164, -4, 0.5)), ((168, 168.2, -4, 0.5))]
for (fx0, fx1, fz0, fz1) in FENCES:
    (ax_, az_), (bx_, bz_) = P(fx0, fz0), P(fx1, fz1)
    alongx = (fx1 - fx0) > (fz1 - fz0)
    if alongx:
        cz = (az_ + bz_) / 2
        bar(m, (ax_, cz, 1.3), (bx_, cz, 1.3), 0.14, 0.12, "ledge")
        n = max(1, round((bx_ - ax_) / 4.0))
        for k in range(n + 1):
            post(m, ax_ + (bx_ - ax_) * k / n, cz, 0.45, 1.3, 0.07, "ledge")
    else:
        cx = (ax_ + bx_) / 2
        bar(m, (cx, az_, 1.3), (cx, bz_, 1.3), 0.14, 0.12, "ledge")
        n = max(1, round((bz_ - az_) / 4.0))
        for k in range(n + 1):
            post(m, cx, az_ + (bz_ - az_) * k / n, 0.45, 1.3, 0.07, "ledge")
# ---- 浜の板の道（x 84〜188・z 11.4〜14・上 0.12） ----
m = part("t13b_boardwalk")
(a, c), (b, e) = L("t13b_boardwalk", 84, 11.4), L("t13b_boardwalk", 188, 14)
slab(m, a, b, c, e, -0.1, 0.12, "wood", side="wood", step=8.0)

# ---- ねいすとパラソル（足もと = 原点・せもたれは +z〔陸の側〕・当たりなし） ----
m = part("t13b_lounger")
box(m, -0.5, 0.5, -1.1, 0.5, 0.25, 0.36, "ledge")  # 白いわく
for zz in (-0.95, 0.35):  # 足（前と後ろの横の板）
    box(m, -0.46, 0.46, zz - 0.05, zz + 0.05, 0.07, 0.25, "ledge")
box(m, -0.45, 0.45, -1.05, 0.45, 0.36, 0.44, "red")  # 赤いマット
m.new_shell()  # せもたれ（斜めの板・赤）
bk = [(-0.45, 0.45, 0.44), (0.45, 0.45, 0.44), (0.45, 1.1, 1.2), (-0.45, 1.1, 1.2)]
bu = [(p[0], p[1] + 0.09, p[2] - 0.06) for p in bk]
m.poly(bk, "red")
m.poly(bu[::-1], "red")
for k in range(4):
    j = (k + 1) % 4
    m.poly([bk[j], bk[k], bu[k], bu[j]], "red")
post(m, 0.75, 0.0, 0.07, 2.6, 0.04, "fin", n=4)  # パラソルの柱と、8 角のかさ（白と赤は色ちがいの 2 つの組で見せない＝白 1 色）
cone(m, [ring(1.5, 6, 2.25, 0.75, 0.0), ring(1.5, 6, 2.32, 0.75, 0.0)], (0.75, 0.0, 2.85), ["ledge"], "ledge", "red")

# ---- ヤシ（幹 = 当たりの円柱と同じ場所・高さ。少し曲がった 3 段の幹と、たれた葉の 2 つの星） ----
for hgt in (5.5, 6.1, 6.7):
    m = part("t13b_palm_%d" % round(hgt * 10))
    sway = [(0.0, 0.0), (0.05, 0.03), (0.16, 0.08), (0.3, 0.14)]
    rs = [ring(0.32 - 0.04 * k, 5, hgt * k / 3, sway[k][0], sway[k][1]) for k in range(4)]
    rs[0] = ring(0.36, 5, -0.05, 0.0, 0.0)
    rings(m, rs, ["wood", "wood", "wood"], "wood", "wood")
    top = (sway[3][0], sway[3][1], hgt)
    for (rr, droop, lift, spin) in ((2.7, 1.1, 0.35, 0.0), (2.1, 0.55, 0.55, math.pi / 6)):
        m.new_shell()
        n = 6
        A = (top[0], top[1], hgt + lift + 0.25)
        B = (top[0], top[1], hgt + lift - 0.2)
        T = [(top[0] + rr * math.cos(2 * math.pi * k / n + spin), top[1] + rr * math.sin(2 * math.pi * k / n + spin), hgt + lift - droop) for k in range(n)]
        I = [(top[0] + 0.5 * math.cos(2 * math.pi * (k + 0.5) / n + spin), top[1] + 0.5 * math.sin(2 * math.pi * (k + 0.5) / n + spin), hgt + lift + 0.05) for k in range(n)]
        for k in range(n):
            ip = I[k - 1]
            m.poly([A, ip, T[k]], "leaf", [(0.5, 1), (0, 0), (1, 0)])
            m.poly([A, T[k], I[k]], "leaf", [(0.5, 1), (0, 0), (1, 0)])
            m.poly([B, T[k], ip], "leaf", [(0.5, 1), (0, 0), (1, 0)])
            m.poly([B, I[k], T[k]], "leaf", [(0.5, 1), (0, 0), (1, 0)])

# ---- 浜の鳥居（Config.PHOTO.TORII: 幅 5・高さ 6・朱。柱は Y にならぶ・笠木は上に反る・黒い笠木の上の面と柱の根まき） ----
m = part("t13b_torii")
TH = max(0.5, 6 * 0.09)  # TownPhotoSpot と同じ太さ（0.54）
HZ = 5 / 2
for s in (-1, 1):
    rings(m, [ring(TH * 0.62, 6, 0.0, 0.0, s * HZ), ring(TH * 0.62, 6, 0.55, 0.0, s * HZ)], ["fin"], "fin", "fin")  # 根まき（黒）
    rings(m, [ring(TH * 0.55, 6, 0.55, 0.0, s * HZ), ring(TH * 0.5, 6, 6.0, 0.0, s * HZ)], ["red"], "red", "red")
# 笠木（反り: はしが 0.3 上がる 3 つの折れ）と、上の黒い面
m.new_shell()
zs_ = [-HZ * 1.42, -HZ * 0.55, HZ * 0.55, HZ * 1.42]
lift = [0.32, 0.0, 0.0, 0.32]
xw = TH * 0.7
lo = [((-xw, zs_[k], 6.0 + lift[k]), (xw, zs_[k], 6.0 + lift[k])) for k in range(4)]
hi = [((-xw - 0.06, zs_[k], 6.0 + lift[k] + TH), (xw + 0.06, zs_[k], 6.0 + lift[k] + TH)) for k in range(4)]
for k in range(3):
    m.poly([lo[k][1], lo[k + 1][1], hi[k + 1][1], hi[k][1]], "red")  # +x の面
    m.poly([lo[k + 1][0], lo[k][0], hi[k][0], hi[k + 1][0]], "red")  # -x の面
    m.poly([hi[k][1], hi[k + 1][1], hi[k + 1][0], hi[k][0]], "fin")  # 上（黒）
    m.poly([lo[k][0], lo[k + 1][0], lo[k + 1][1], lo[k][1]], "red")  # 下
m.poly([lo[0][0], lo[0][1], hi[0][1], hi[0][0]], "red")
m.poly([lo[3][1], lo[3][0], hi[3][0], hi[3][1]], "red")
box(m, -TH * 0.4, TH * 0.4, -HZ * 1.12, HZ * 1.12, 6 * 0.74, 6 * 0.74 + TH * 0.7, "red")  # 貫
box(m, -TH * 0.3, TH * 0.3, -0.25, 0.25, 6 * 0.74 + TH * 0.7, 6.0, "red")  # 額束（字のない柱）

# ---- 写真の台（TownPhotoSpot: 半径 1.8・上 0.2、朱の輪 0.2〜0.24、まん中の白い円 0.2〜0.26） ----
m = part("t13b_stand")
rings(m, [ring(1.8, 10, 0.0), ring(1.8, 10, 0.2)], ["roof"], "ledge", "roof")
m.new_shell()
ro, ri = 1.65, 1.35
o0, o1 = ring(ro, 10, 0.2), ring(ro, 10, 0.24)
i0, i1 = ring(ri, 10, 0.2), ring(ri, 10, 0.24)
for k in range(10):
    j = (k + 1) % 10
    m.poly([o0[k], o0[j], o1[j], o1[k]], "red")
    m.poly([i1[k], i1[j], i0[j], i0[k]], "red")
    m.poly([o1[k], o1[j], i1[j], i1[k]], "red")
    m.poly([i0[k], i0[j], o0[j], o0[k]], "red")
rings(m, [ring(1.3, 10, 0.2), ring(1.3, 10, 0.26)], ["ledge"], "ledge", "ledge")

# ======== 書き出し（部品ごとに 1 つの FBX） ========
report = {"_comment": "TOWN-027 百道の浜（town13_beach_kit.py が書く）。1 つの FBX = 1 つのメッシュ。基準点 = Blender の原点 = base（街の座標・高さ 0）。"
                      "min_studs / max_studs = 基準点から見た外わく（Blender の向き: X = 街の x・Y = 街の z・Z = 高さ）。set = station（上げ済み）",
          "parts": {}}
total = 0
for name, mesh in parts.items():
    ob = mesh.done(scene.collection)
    info = export_group(name, [ob], name + ".fbx", "station")
    # 1 つのメッシュの部品なので、原点の目印は入れない（TOWN-019 の MODULES の形）。目印つきの FBX を、目印なしで書き直す
    for o in list(bpy.data.collections[name].objects):
        if o.name.startswith("Origin_Marker"):
            bpy.data.objects.remove(o)
    path = os.path.join(OUT, name + ".fbx")
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"MESH"}, axis_forward="-Y", axis_up="Z",
                             global_scale=0.01, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE", mesh_smooth_type="FACE",
                             use_tspace=True, use_mesh_modifiers=False, add_leaf_bones=False, bake_anim=False, path_mode="STRIP")
    data = open(path, "rb").read()
    for bad in (b"/home/", b"/root", b"/tmp/", b"C:\\Users", b"/Users/", b".png"):
        assert bad not in data, "FBX に PC の場所か画像が入った: %r" % bad
    lo = [round(min(v.co[k] for v in ob.data.vertices), 3) for k in range(3)]
    hi = [round(max(v.co[k] for v in ob.data.vertices), 3) for k in range(3)]
    report["parts"][name] = {"base_town_xz": list(BASE[name]), "triangles": info["tris"], "min_studs": lo, "max_studs": hi,
                             "bounds_studs": [round(hi[k] - lo[k], 3) for k in range(3)], "set": "station", "uv_in_0_1": info["uv_in_0_1"],
                             "bytes": len(data), "sha256": hashlib.sha256(data).hexdigest(), "solid": info["solid"]}
    print(name, info["tris"], "tris", lo, hi, report["parts"][name]["sha256"][:12])
counts = {"t13b_lounger": 5, "t13b_palm_55": 1, "t13b_palm_61": 2, "t13b_palm_67": 2}  # 置く数（Town13Play.luau の BEACH_MESHES）
report["placed_tris"] = sum(p["triangles"] * counts.get(n, 1) for n, p in report["parts"].items())
print("PLACED", report["placed_tris"])
assert report["placed_tris"] <= 2000, "浜の上限 +2,000 三角形をこえた: %d" % report["placed_tris"]
with open(os.path.join(OUT, "t13b_kit.json"), "w", encoding="utf-8", newline="\n") as fh:
    json.dump(report, fh, ensure_ascii=False, indent=1)
