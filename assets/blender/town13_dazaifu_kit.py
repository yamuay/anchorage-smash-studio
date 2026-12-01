"""TOWN-020: 1/13 の新しい街の「太宰府・宝満山」の見た目（Blender → FBX）。

今の街の見た目（build_fukuoka_town.py の build_dazaifu と、楼門・本殿・回廊の目立つ物・季節の葉・夜の窓・こわせる家）を、
同じ作り方・同じ形のまま、新しい街の場所（src/shared/Town13Layout.luau の MOVE.dazaifu = x +0・z +24）へ動かして書き出す。
今の街のスクリプトは読むだけで、直さない（exec で関数を読みこみ、run() は呼ばない）。今の街の FBX と Studio の部品は変わらない。

使い方（クラウドの pip の bpy、または Blender）:
    python -c "import bpy, runpy, sys; sys.argv=['x','--','<出力フォルダ>']; runpy.run_path('assets/blender/town13_dazaifu_kit.py')"
    blender --background --factory-startup --python assets/blender/town13_dazaifu_kit.py -- <出力フォルダ>
出力（すべて「原点の目印」Origin_Marker_<名前> つき。目印 = 街の基準点。Roblox では今の街と同じく、目印を街の基準点に合わせて置く）:
    town13_dazaifu.fbx            太宰府と宝満山の地面の上の物（頂点カラー＋町の画像の組 town_atlas）
    town13_dazaifu_landmark.fbx   楼門・本殿・回廊（色を画像に焼いた物＝LandmarksV4 の組・瓦の絵）
    town13_dazaifu_season.fbx     季節で色が変わる葉（Season_Sakura・Season_Maple・Season_Plum）
    town13_dazaifu_breakables.fbx こわせる建物（Brk_<id>・Brk_<id>_Glass・Night_Brk_<id>）
    town13_dazaifu_kit.json       三角形・大きさ・SHA-256・こわせる建物の一覧
画像は、上げてある town_atlas と LandmarksV4 をそのまま使う（新しい画像なし）。FBX には画像をつながない（PC の場所が入らないように）。
"""
import hashlib
import json
import os
import re
import sys

import bpy  # noqa: F401  （bpy を bmesh より先に読む・クラウドの pip の bpy の決まり）

HERE = os.path.dirname(os.path.abspath(__file__))
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(ARGS[0]) if ARGS else os.path.join(HERE, "..", "meshes", "town13")
os.makedirs(OUT, exist_ok=True)
REPO = os.path.normpath(os.path.join(HERE, "..", ".."))

# 新しい街へのずれ（Town13Layout.MOVE.dazaifu と同じでないと止める）
DX, DZ = 0.0, 24.0
_layout = open(os.path.join(REPO, "src", "shared", "Town13Layout.luau"), encoding="utf-8").read()
_m = re.search(r"dazaifu\s*=\s*\{\s*x\s*=\s*(-?[\d.]+)\s*,\s*z\s*=\s*(-?[\d.]+)\s*\}", _layout)
assert _m and float(_m.group(1)) == DX and float(_m.group(2)) == DZ, "Town13Layout.MOVE.dazaifu とずれの数がちがう"

# ---- 今の街のスクリプトから、関数だけを読む（run() と書き出しはしない） ----
SRC = open(os.path.join(HERE, "build_fukuoka_town.py"), encoding="utf-8").read()
CUT = SRC.index("SCENE, REPORT = run()")
NS = {"__name__": "town13_dazaifu", "ROOT": HERE, "EXPORT": False, "OUT_DIR": OUT, "__file__": os.path.join(HERE, "build_fukuoka_town.py")}
exec(compile(SRC[:CUT], "build_fukuoka_town.py", "exec"), NS)
Acc, KawaraAcc, BakedAcc, emit, box = NS["Acc"], NS["KawaraAcc"], NS["BakedAcc"], NS["emit"], NS["box"]

scene = bpy.data.scenes.new("Town13Dazaifu")
try:
    bpy.context.window.scene = scene
except Exception:
    pass

# 今の街の run() と同じ置き場所を作る（ほかの地区は作らない）
NS["BRK"], NS["BRK_ORDER"] = {}, []
NS["LANDMARK_ACC"] = BakedAcc("Landmark_Plaza")
NS["YAMAKASA_ACC"] = BakedAcc("Landmark_Yamakasa")
NS["LANDMARK2_ACC"] = KawaraAcc("Town13_DazaifuLandmark")
NS["SEASON_ACC"] = {"Sakura": Acc("Season_Sakura"), "Maple": Acc("Season_Maple"), "Plum": Acc("Season_Plum")}
NS["NIGHT_ACC"] = Acc("Night_Windows")
NS["NIGHT_ACC"].ao = False
main, glass = Acc("Town13_Dazaifu_Main"), Acc("Town13_Dazaifu_Glass")

# 遠くの山なみ（壁の外の見た目だけ）は、新しい街の奥の壁（z 292・今は 250）から、今と同じだけはなす。
# 山なみは sphere(m, x, -4, z, ...)（高さ -4 から）で描くので、それだけ z を FAR_EXTRA 足す（ほかの形は DZ だけ動く）
FAR_EXTRA = 42.0 - DZ  # 奥の壁のずれ 292 - 250 = 42
_sphere = NS["sphere"]


def _far_sphere(m, cx, cy, cz, rx, ry, rz, *a, **kw):
    if cy == -4 and rx >= 40:
        cz += FAR_EXTRA
    return _sphere(m, cx, cy, cz, rx, ry, rz, *a, **kw)


NS["sphere"] = _far_sphere
NS["build_dazaifu"](main, glass)
NS["sphere"] = _sphere


def shift(acc):
    """作り終えた形を、新しい街の場所へ動かす（頂点だけ。色・UV・面の向きは変わらない）"""
    for (v, f, col, smooth, uvs) in acc.chunks:
        for i, p in enumerate(v):
            v[i] = (p[0] + DX, p[1], p[2] + DZ)


ACCS = [main, glass, NS["LANDMARK2_ACC"], NS["NIGHT_ACC"]] + list(NS["SEASON_ACC"].values())
for e in NS["BRK"].values():
    ACCS += list(e["accs"].values()) + [e["glass"], e["night"]]
for a in ACCS:
    shift(a)
assert not any(c[1] for c in NS["LANDMARK_ACC"].chunks) and not any(c[1] for c in NS["YAMAKASA_ACC"].chunks), "太宰府のほかの目立つ物が混ざった"
assert not any(c[1] for c in NS["NIGHT_ACC"].chunks), "こわせる建物の外に夜の窓がある（Night_Windows は作らない決まり）"


def plain_material(name):
    """画像をつながない材質（FBX に画像の場所を入れない）。Roblox では Studio の組み立てで画像を貼る"""
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    return mat


def collect(name, accs, mat_name):
    coll = bpy.data.collections.new(name)
    scene.collection.children.link(coll)
    made = []
    for a in accs:
        made += emit(a, coll)
    mat = plain_material(mat_name)
    for (n, _) in made:
        me = bpy.data.objects[n].data
        me.materials.clear()
        me.materials.append(mat)
    mk = Acc("Origin_Marker")
    mk.ao = False
    box(mk, -0.1, 0.1, -0.1, 0.1, -0.1, 0.1, (255, 0, 255), bottom=True)
    marker = emit(mk, coll)
    ob = bpy.data.objects[marker[0][0]]
    ob.name = "Origin_Marker_" + name
    ob.data.materials.clear()
    ob.data.materials.append(mat)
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
        assert bad not in data, "FBX に PC の場所が入った: %r" % bad
    return path, hashlib.sha256(data).hexdigest(), len(data)


# こわせる建物（今の街と同じ id。見た目 = Brk_<id>・夜の窓 = Night_Brk_<id>）
brk_accs, brk_list = [], []
for bid in sorted(NS["BRK_ORDER"]):
    e = NS["BRK"][bid]
    bb = NS["brk_bounds"](e)
    if bb is None:
        continue
    brk_accs += list(e["accs"].values()) + [e["glass"], e["night"]]
    brk_list.append(dict({"id": bid, "label": e["label"]}, **bb))
baked_brk = [a for a in brk_accs if isinstance(a, BakedAcc)]
assert not baked_brk, "太宰府のこわせる建物に、色を画像に焼いた物が入った（Breakables は頂点カラーだけの決まり）"

GROUPS = [
    ("Town13Dazaifu", [main, glass], "TownVertexColor", "town13_dazaifu.fbx", "town_atlas（上げ済み）＋頂点カラー"),
    ("Town13DazaifuLandmark", [NS["LANDMARK2_ACC"]], "TownLandmarkBaked", "town13_dazaifu_landmark.fbx", "LandmarksV4（上げ済み・SurfaceAppearance）"),
    ("Town13DazaifuSeason", list(NS["SEASON_ACC"].values()), "TownVertexColor", "town13_dazaifu_season.fbx", "画像なし（季節の色は WorldClockService が MeshPart.Color で付ける）"),
    ("Town13DazaifuBreakables", brk_accs, "TownVertexColor", "town13_dazaifu_breakables.fbx", "town_atlas（上げ済み）＋頂点カラー"),
]
report = {"_comment": "TOWN-020 太宰府・宝満山（town13_dazaifu_kit.py が書く）。座標 = 新しい街の座標（studs）。基準点 = 街の基準点（Origin_Marker）。正面 = -Y（FBX）＝街の -z（扉の側）",
          "move": {"x": DX, "z": DZ}, "files": [], "breakables": brk_list}
for (name, accs, mat, fname, tex) in GROUPS:
    coll, made = collect(name, accs, mat)
    path, sha, size = export(coll, fname)
    report["files"].append({"file": fname, "model": name, "meshes": [n for (n, _) in made], "tris": sum(t for (_, t) in made), "bytes": size, "sha256": sha,
                            "bounds": bounds(made), "texture": tex})
    print(name, sum(t for (_, t) in made), "tris", len(made), "meshes", sha[:12])
with open(os.path.join(OUT, "town13_dazaifu_kit.json"), "w", encoding="utf-8", newline="\n") as fh:
    json.dump(report, fh, ensure_ascii=False, indent=1)
print("TOTAL", sum(f["tris"] for f in report["files"]), "breakables", len(brk_list))
