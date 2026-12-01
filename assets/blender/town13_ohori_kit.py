"""TOWN-020: 1/13 の新しい街の「大濠の池」の見た目（Blender → FBX）。

今の街の池（build_fukuoka_town.py の build_ohori の池の所: 散歩道・島 3 つ・橋 4 つ・浮見堂・スワン・木・ベンチ・街灯）を、
同じ形のまま、新しい街の場所（src/shared/Town13Layout.luau の MOVE.ohori = x +102・z +3）へ動かす。そのうえで、
- ジョギングのコース（散歩道の外がわに、赤茶の走る帯と白い線・スタートの線・きょりの柱 4 本）
- ボートの家（桟橋の前の岸。こわせる建物 Brk_ohboat）
- 池のまわりの家 16 けん（こわせる建物 Brk_oh01〜oh16。今の街の大濠の家 12 けんの代わり）
を足す。池の水・底は TOWN-019 が作る（Town13Layout.WATER.ohori）。浜・お城・博物館・ドームは、ほかの ID。
今の街のスクリプトは読むだけで、直さない（exec で道具の関数を読みこみ、run() は呼ばない）。

使い方:
    python -c "import bpy, runpy, sys; sys.argv=['x','--','<出力フォルダ>']; runpy.run_path('assets/blender/town13_ohori_kit.py')"
出力（原点の目印 Origin_Marker_<名前> = 街の基準点）:
    town13_ohori.fbx            池のまわりの物（頂点カラー＋町の画像の組 town_atlas）
    town13_ohori_season.fbx     季節で色が変わる葉（島のさくら）
    town13_ohori_breakables.fbx こわせる建物（Brk_<id>・Night_Brk_<id> は作らない＝窓の灯りなし）
    town13_ohori_kit.json       三角形・大きさ・SHA-256・こわせる建物の一覧
家の場所と大きさは src/server/Town13Ohori.luau の HOUSES と同じ（ちがうと止める）。新しい画像なし。FBX に画像をつながない。
"""
import hashlib
import json
import math
import os
import re
import sys

import bpy  # noqa: F401  （bpy を bmesh より先に読む）

HERE = os.path.dirname(os.path.abspath(__file__))
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(ARGS[0]) if ARGS else os.path.join(HERE, "..", "meshes", "town13")
os.makedirs(OUT, exist_ok=True)
REPO = os.path.normpath(os.path.join(HERE, "..", ".."))

DX, DZ = 102.0, 3.0
_layout = open(os.path.join(REPO, "src", "shared", "Town13Layout.luau"), encoding="utf-8").read()
_m = re.search(r"ohori\s*=\s*\{\s*x\s*=\s*(-?[\d.]+)\s*,\s*z\s*=\s*(-?[\d.]+)\s*\}", _layout)
assert _m and float(_m.group(1)) == DX and float(_m.group(2)) == DZ, "Town13Layout.MOVE.ohori とずれの数がちがう"

# 家（新しい街の座標）: id, x, z, はば w, おく d, 高さ h, 壁の色, 屋根の色。Town13Ohori.luau の HOUSES と同じ
WALLS = [(244, 226, 196), (214, 228, 240), (248, 214, 200), (222, 236, 214), (236, 222, 240), (250, 240, 214), (204, 220, 226)]
ROOFS = [(120, 130, 146), (190, 96, 84), (96, 140, 120), (150, 150, 156), (84, 110, 160)]
_lua = open(os.path.join(REPO, "src", "server", "Town13Ohori.luau"), encoding="utf-8").read()
HOUSES = []
for row in re.findall(r'\{\s*"(oh\d\d)",\s*([-\d.]+),\s*([-\d.]+),\s*([-\d.]+),\s*([-\d.]+),\s*([-\d.]+),\s*(\d+),\s*(\d+)\s*\}', _lua):
    HOUSES.append((row[0],) + tuple(float(v) for v in row[1:6]) + (int(row[6]), int(row[7])))
assert len(HOUSES) == 16, "Town13Ohori.luau の HOUSES が読めない（%d）" % len(HOUSES)
BOATHOUSE = re.search(r"BOATHOUSE\s*=\s*\{\s*x0\s*=\s*([-\d.]+),\s*x1\s*=\s*([-\d.]+),\s*z0\s*=\s*([-\d.]+),\s*z1\s*=\s*([-\d.]+),\s*h\s*=\s*([-\d.]+)", _lua)
assert BOATHOUSE, "Town13Ohori.luau の BOATHOUSE が読めない"
BX0, BX1, BZ0, BZ1, BH = (float(v) for v in BOATHOUSE.groups())

SRC = open(os.path.join(HERE, "build_fukuoka_town.py"), encoding="utf-8").read()
CUT = SRC.index("SCENE, REPORT = run()")
NS = {"__name__": "town13_ohori", "ROOT": HERE, "EXPORT": False, "OUT_DIR": OUT, "__file__": os.path.join(HERE, "build_fukuoka_town.py")}
exec(compile(SRC[:CUT], "build_fukuoka_town.py", "exec"), NS)
G = NS
Acc, BakedAcc, emit = G["Acc"], G["BakedAcc"], G["emit"]
box, cbox, cyl, rod, plane, tplane, prism, frustum, sphere, tree, bench, lamp, gable, house, brk = (
    G[k] for k in ("box", "cbox", "cyl", "rod", "plane", "tplane", "prism", "frustum", "sphere", "tree", "bench", "lamp", "gable", "house", "brk"))
RED, GOLD, STONE, WOOD, WHITE = G["RED"], G["GOLD"], G["STONE"], G["WOOD"], G["WHITE"]

scene = bpy.data.scenes.new("Town13Ohori")
try:
    bpy.context.window.scene = scene
except Exception:
    pass
G["BRK"], G["BRK_ORDER"] = {}, []
G["SEASON_ACC"] = {"Sakura": Acc("Season_Sakura"), "Maple": Acc("Season_Maple"), "Plum": Acc("Season_Plum")}
G["NIGHT_ACC"] = Acc("Night_Windows")
G["NIGHT_ACC"].ao = False


def build_pond(m):
    """今の街の池（build_ohori の「大濠の池」から「街灯」まで）と同じ形。座標は今の街のまま（あとで DX・DZ 動かす）"""
    m.ao = False
    path = (222, 206, 170)
    for (x0, x1, z0, z1) in ((93, 171, 69, 72), (93, 171, 128, 131), (93, 96, 72, 128), (168, 171, 72, 128)):
        tplane(m, x0, x1, z0, z1, 0.05, "paving", 3, (250, 240, 220))
    # TOWN-020: ジョギングのコース（散歩道の外がわ 1.3 を赤茶の走る帯に・白い線・スタートの線）。見た目だけ
    run_col, line = (188, 110, 88), (246, 244, 236)
    for (x0, x1, z0, z1) in ((93, 171, 69, 70.3), (93, 171, 129.7, 131), (93, 94.3, 70.3, 129.7), (169.7, 171, 70.3, 129.7)):
        plane(m, x0, x1, z0, z1, 0.07, run_col)
    for (x0, x1, z0, z1) in ((94.3, 169.7, 70.3, 70.42), (94.3, 169.7, 129.58, 129.7), (94.3, 94.42, 70.3, 129.7), (169.58, 169.7, 70.3, 129.7)):
        plane(m, x0, x1, z0, z1, 0.08, line)
    plane(m, 131.8, 132.2, 69, 70.3, 0.085, line)  # スタートの線（北の散歩道のまん中）
    m.ao = True
    for (x, z) in ((112, 68.4), (152, 131.6), (92.4, 100), (171.6, 100)):  # きょりの柱（白い札つき・文字なし）
        cyl(m, x, z, 0, 1.6, 0.14, (120, 96, 72), seg=6)
        box(m, x - 0.45, x + 0.45, 1.25, 1.85, z - 0.06, z + 0.06, line)
    for (z, r) in ((86, 6.5), (100, 5), (114, 6.5)):
        cyl(m, 132, z, -2.2, -0.05, r, (150, 140, 120), seg=20, cap=False)
        cyl(m, 132, z, -0.05, 0.02, r, (150, 196, 124), seg=20)
        plane(m, 130.4, 133.6, z - r + 0.4, z + r - 0.4, 0.04, path)
    tree(m, 135.5, 86, "pine", 0.9, seed=21)
    tree(m, 128.3, 88.5, "pine", 0.8, seed=22)
    tree(m, 135.2, 100, "pine", 0.8, seed=23)
    tree(m, 128.5, 114, "sakura", 0.8, seed=24)
    tree(m, 135.6, 116, "pine", 0.9, seed=25)
    for (z0, z1) in ((71, 80.6), (91.4, 96), (104, 108.6), (119.4, 129)):
        box(m, 130.2, 133.8, -0.5, 0.03, z0, z1, (204, 192, 170), bottom=True)
        for s in (130.35, 133.65):
            rod(m, (s, 1.0, z0), (s, 1.0, z1), 0.1, (176, 150, 120), seg=5)
            n = max(2, int((z1 - z0) / 2.2))
            for k in range(n + 1):
                cyl(m, s, z0 + (z1 - z0) * k / n, 0, 1.15, 0.13, (176, 150, 120), seg=5)
        cbox(m, 132, (z0 + z1) / 2, 0.6, 0.6, -2.2, -0.5, STONE)
    m.mark()
    # 浮見堂（池に浮かぶ赤い六角のあずまや）
    box(m, 118, 126.5, -0.4, 0.03, 84.4, 87.6, (204, 192, 170), bottom=True)
    hexa = [(117 + 3.5 * math.cos(math.pi / 3 * k), 86 + 3.5 * math.sin(math.pi / 3 * k)) for k in range(6)]
    prism(m, hexa, -0.4, 0.3, RED, top=(214, 196, 168), bottom=True)
    for k in range(6):
        a = math.pi / 3 * k
        cyl(m, 117 + 2.9 * math.cos(a), 86 + 2.9 * math.sin(a), 0.3, 3.3, 0.2, RED, seg=6)
        b = math.pi / 3 * (k + 1)
        if k not in (0, 5):
            rod(m, (117 + 2.9 * math.cos(a), 1.2, 86 + 2.9 * math.sin(a)), (117 + 2.9 * math.cos(b), 1.2, 86 + 2.9 * math.sin(b)), 0.08, RED, seg=4)
    for (y0, y1, r0, r1) in ((3.3, 3.5, 4.6, 4.5), (3.5, 4.4, 4.5, 2.2), (4.4, 5.6, 2.2, 0.25)):
        frustum(m, 117, 86, y0, y1, r0, r1, (84, 110, 100), seg=6, smooth=False, bottom=(y0 == 3.3))
    sphere(m, 117, 5.9, 86, 0.3, 0.42, 0.3, GOLD, seg=6, rings=4)
    for s in (-2.2, 2.2):
        cyl(m, 117 + s, 86, -2.2, -0.4, 0.25, STONE, seg=6)
    m.mark()
    G["swan"](m, 110, 104)
    G["swan"](m, 152, 92)
    for i, (x, z) in enumerate(((100, 68), (116, 67), (148, 67), (164, 68), (172, 84), (172, 116), (160, 133), (142, 134), (120, 134), (102, 133))):
        tree(m, x, z, "round" if i % 3 else "dark", seed=30 + i)
    for (x, z, yaw) in ((108, 70.5, 0), (156, 70.5, 0), (94.5, 100, 90), (169.5, 100, 90), (132, 129.8, 0)):
        bench(m, x, z, yaw)
    for (x, z) in ((94, 70), (170, 70), (94, 130), (170, 130), (126, 70), (138, 70)):
        lamp(m, x, z, 3.6)
    m.mark()


def shift(acc):
    for (v, f, col, smooth, uvs) in acc.chunks:
        for i, p in enumerate(v):
            v[i] = (p[0] + DX, p[1], p[2] + DZ)


main = Acc("Town13_Ohori_Main")
build_pond(main)
for a in [main] + list(G["SEASON_ACC"].values()):
    shift(a)

# ここから先は新しい街の座標のまま描く（動かさない）
# ボートの家（桟橋の前の岸。白い壁・青い屋根・池の側に大きな戸口・前の板の台）
with brk("ohboat", main, None, "ボートの家") as (m, _):
    cx, cz = (BX0 + BX1) / 2, (BZ0 + BZ1) / 2
    wall_h = BH * 0.66
    G["tbox"](m, BX0, BX1, 0, wall_h, BZ0, BZ1, "plaster", 3.2, wall_h, (246, 246, 240), top=None)
    gable(m, cx, cz, wall_h, BX1 - BX0 + 1.0, BZ1 - BZ0 + 1.0, BH - wall_h + 0.5, (110, 150, 200), ridge="x", wall=(246, 246, 240))
    m.ao = False
    m.poly([(cx - 1.6, 0, BZ0 - 0.07), (cx + 1.6, 0, BZ0 - 0.07), (cx + 1.6, 1.7, BZ0 - 0.07), (cx - 1.6, 1.7, BZ0 - 0.07)], (96, 70, 54), (0, 0, -1))
    for sx in (-1, 1):
        ux = cx + sx * 3.3
        m.poly([(ux - 0.6, 0.8, BZ0 - 0.07), (ux + 0.6, 0.8, BZ0 - 0.07), (ux + 0.6, 1.6, BZ0 - 0.07), (ux - 0.6, 1.6, BZ0 - 0.07)], (110, 150, 186), (0, 0, -1))
    m.ao = True
main.mark()
box(main, BX0 + 1, BX1 - 1, 0, 0.12, BZ0 - 1.6, BZ0, (168, 128, 92))  # 前の板の台（こわれない・乗れる高さ 0.12）
for i, h in enumerate(HOUSES):
    hid, x, z, w, d, hh, wi, ri = h
    with brk(hid, main, None, "家") as (m, _):
        house(m, x, z, w, d, hh, WALLS[wi - 1], roof=ROOFS[ri - 1], seed=200 + i, real=True)
    main.mark()
assert not any(c[1] for c in G["NIGHT_ACC"].chunks), "夜の窓は作らない"


def collect(name, accs):
    coll = bpy.data.collections.new(name)
    scene.collection.children.link(coll)
    made = []
    for a in accs:
        made += emit(a, coll)
    mat = bpy.data.materials.get("TownVertexColor")
    mk = Acc("Origin_Marker")
    mk.ao = False
    box(mk, -0.1, 0.1, -0.1, 0.1, -0.1, 0.1, (255, 0, 255), bottom=True)
    marker = emit(mk, coll)
    bpy.data.objects[marker[0][0]].name = "Origin_Marker_" + name
    for o in coll.objects:
        o.data.materials.clear()
        o.data.materials.append(mat)
    return coll, made


def bounds(made):
    xs, ys, zs = [], [], []
    for (n, _) in made:
        for v in bpy.data.objects[n].data.vertices:
            xs.append(v.co.x)
            zs.append(v.co.y)
            ys.append(v.co.z)
    return {"x0": round(min(xs), 2), "x1": round(max(xs), 2), "z0": round(min(zs), 2), "z1": round(max(zs), 2), "y0": round(min(ys), 2), "y1": round(max(ys), 2)}


def export(coll, fname):
    path = os.path.join(OUT, fname)
    bpy.ops.object.select_all(action="DESELECT")
    for o in coll.objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = coll.objects[0]
    bpy.ops.export_scene.fbx(
        filepath=path, use_selection=True, object_types={"MESH"}, axis_forward="-Y", axis_up="Z",
        global_scale=0.01, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE",
        mesh_smooth_type="FACE", use_mesh_modifiers=False, colors_type="SRGB", add_leaf_bones=False, bake_anim=False, path_mode="STRIP",
    )
    data = open(path, "rb").read()
    for bad in (b"/home/", b"/tmp/", b"C:\\Users", b"/Users/", b".png"):
        assert bad not in data, "FBX に PC の場所か画像が入った: %r" % bad
    return path, hashlib.sha256(data).hexdigest(), len(data)


brk_accs, brk_list = [], []
for bid in sorted(G["BRK_ORDER"]):
    e = G["BRK"][bid]
    bb = G["brk_bounds"](e)
    brk_accs += list(e["accs"].values()) + [e["glass"], e["night"]]
    brk_list.append(dict({"id": bid, "label": e["label"]}, **bb))
assert not [a for a in brk_accs if isinstance(a, BakedAcc)]
GROUPS = [
    ("Town13Ohori", [main], "town13_ohori.fbx", "town_atlas（上げ済み）＋頂点カラー"),
    ("Town13OhoriSeason", list(G["SEASON_ACC"].values()), "town13_ohori_season.fbx", "画像なし（季節の色は WorldClockService が MeshPart.Color で付ける）"),
    ("Town13OhoriBreakables", brk_accs, "town13_ohori_breakables.fbx", "town_atlas（上げ済み）＋頂点カラー"),
]
report = {"_comment": "TOWN-020 大濠の池（town13_ohori_kit.py が書く）。座標 = 新しい街の座標（studs）。基準点 = 街の基準点（Origin_Marker）",
          "move": {"x": DX, "z": DZ}, "files": [], "breakables": brk_list}
for (name, accs, fname, tex) in GROUPS:
    coll, made = collect(name, accs)
    path, sha, size = export(coll, fname)
    report["files"].append({"file": fname, "model": name, "meshes": [n for (n, _) in made], "tris": sum(t for (_, t) in made), "bytes": size, "sha256": sha,
                            "bounds": bounds(made), "texture": tex})
    print(name, sum(t for (_, t) in made), "tris", len(made), "meshes", sha[:12])
with open(os.path.join(OUT, "town13_ohori_kit.json"), "w", encoding="utf-8", newline="\n") as fh:
    json.dump(report, fh, ensure_ascii=False, indent=1)
print("TOTAL", sum(f["tris"] for f in report["files"]), "breakables", len(brk_list))
