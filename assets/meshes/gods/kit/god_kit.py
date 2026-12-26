# GODS-UNIQUE-KIT-001: 新しい神さま（ヒンドゥー教・神道）の体を Blender だけで作る台本。
# オーナー 2026-12-26「Blenderだけで作る」「デザインタッチはいまのヒンズー教の神々をベースにして、作り始めて下さい」。
# 今の 10 体（Meshy 製・二頭身半・大きな頭・まるい目・ぬりの色）に合わせて、
#   共通の体（頭が全体の約 1/3 の二頭身半）＋ 部品（髪・冠・光の輪・腕の数・動物の頭・服・持ち物）を
#   god_specs.json の 1 行から組み立て、make_god_r15.py と同じ形（15 部品・骨 Rig・関節の json）で書き出す。
# 持ち物に武器は入れない（凍結仕様 SPEC §NG「武器」）。こわい姿は作らない。
#
# 使い方（クラウドでも PC でも同じ）:
#   python3 god_kit.py <god_specs.json> <書き出し先のフォルダ> <id> [<id> ...]   （pip の bpy モジュール）
#   blender -b --factory-startup --python god_kit.py -- <god_specs.json> <書き出し先> <id> ...
# 書き出すもの: <id>_r15_skin.fbx・<id>_r15_skin.json（joints/centers）・<id>_512.png（色の画像）・<id>_front.png（見本）
import bpy, bmesh, math, json, sys, os, collections, mathutils
from mathutils import Vector, Matrix

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
SPECS = json.load(open(ARGS[0], encoding="utf-8"))
OUT = ARGS[1]
IDS = ARGS[2:]
HEIGHT = SPECS.get("_height", 5.2)  # 書き出す高さ（studs。今の 10 体は 5.0〜5.8）
TEX = 1024 if SPECS.get("_soft", True) else 512  # なめらかな体は顔をくわしくかくので 1024
TILE = TEX // 16  # 色のマス（16 × 16 マス。左上 4 × 4 マス = 顔）
FACE = TILE * 4  # 顔の大きさ（px）
R15 = ["LowerTorso", "UpperTorso", "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm",
       "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot"]

# ---- 体の寸法（作るときの単位。最後に HEIGHT へ縮める）。前は -Y、上は +Z、左手は +X（make_god_r15 と同じ向き）----
J = {
    "Root": Vector((0, 0, 1.12)), "Waist": Vector((0, 0, 1.45)), "Neck": Vector((0, 0, 2.02)),
    "LeftShoulder": Vector((0.4, 0, 1.92)), "LeftElbow": Vector((0.6, 0, 1.58)), "LeftWrist": Vector((0.76, 0, 1.25)),
    "RightShoulder": Vector((-0.4, 0, 1.92)), "RightElbow": Vector((-0.6, 0, 1.58)), "RightWrist": Vector((-0.76, 0, 1.25)),
    "LeftHip": Vector((0.18, 0, 1.08)), "LeftKnee": Vector((0.36, 0, 0.6)), "LeftAnkle": Vector((0.58, 0, 0.12)),
    "RightHip": Vector((-0.18, 0, 1.08)), "RightKnee": Vector((-0.36, 0, 0.6)), "RightAnkle": Vector((-0.58, 0, 0.12)),
}
HEAD_C = Vector((0, -0.02, 2.62))
HEAD_R = 0.62
SOFT = bool(SPECS.get("_soft", True))  # なめらかな体（部品ごとに 1 つの形にとかして、色とかげを焼きこむ）
BAKE = int(SPECS.get("_bake", 1024))  # 焼きこむ色の画像の大きさ
VOX = 0.014  # とかすときの細かさ（作るときの単位）


def srgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


# ---- 顔（SOFT）: 神さまごとの顔つきと表情を、なめらかにかく（2 倍の大きさでかいて縮める）-----------------------------
# 座標は顔の真ん中が (0, 0)・右へ X・上へ Y、はしが ±1（頭の前半分を正面から見た形）
# 表情（expr）: 目の形・まゆ・口の組み合わせ。神さまの行で face = { expr, shape, eye_color, ... } と上書きできる
FACE_PRESETS = {
    # 名前: eye（almond/round/narrow/big/closed_happy/closed_calm）, tilt（目じりの上がり）, brow（太さ, 内がわの高さ, 弓なり）, mouth
    "serene": dict(eye="almond", tilt=0.03, lid=1.0, brow=(0.022, 0.0, 0.05), mouth="gentle"),  # おだやか
    "gentle": dict(eye="round", tilt=-0.02, lid=0.9, brow=(0.02, 0.02, 0.06), mouth="smile"),  # やさしい
    "cheerful": dict(eye="big", tilt=0.0, lid=0.9, brow=(0.024, 0.04, 0.07), mouth="grin"),  # 元気
    "laugh": dict(eye="closed_happy", tilt=0.0, lid=1.0, brow=(0.026, 0.05, 0.08), mouth="laugh"),  # 大わらい
    "stern": dict(eye="narrow", tilt=0.05, lid=1.3, brow=(0.04, -0.05, 0.0), mouth="flat"),  # きびしい
    "fierce": dict(eye="almond", tilt=0.09, lid=1.4, brow=(0.05, -0.08, -0.02), mouth="shout"),  # 気合い
    "cool": dict(eye="narrow", tilt=0.04, lid=1.1, brow=(0.02, -0.01, 0.02), mouth="small"),  # 落ちついた
    "wise": dict(eye="closed_calm", tilt=-0.03, lid=1.0, brow=(0.035, 0.03, 0.08), mouth="gentle", lines=True),  # ものしり
    "determined": dict(eye="almond", tilt=0.06, lid=1.2, brow=(0.04, -0.05, 0.01), mouth="firm"),  # がんばる
    "playful": dict(eye="big", tilt=0.02, lid=0.9, brow=(0.022, 0.05, 0.06), mouth="cat"),  # いたずら
    "shy": dict(eye="round", tilt=-0.04, lid=0.9, brow=(0.018, 0.06, 0.05), mouth="small", blush=0.7),  # はずかしがり
    "jolly": dict(eye="closed_happy", tilt=0.0, lid=1.1, brow=(0.035, 0.05, 0.1), mouth="grin", lines=True, blush=0.6),  # ふくふく
    "dreamy": dict(eye="sleepy", tilt=-0.02, lid=1.0, brow=(0.018, 0.03, 0.05), mouth="gentle"),  # うっとり
    "proud": dict(eye="almond", tilt=0.05, lid=1.2, brow=(0.03, -0.02, 0.04), mouth="smirk"),  # 自信
    # 漫画ふうでふやした表情（real の描き方では近い表情でかわりに描く）
    "surprised": dict(eye="round", brow=(0.022, 0.08, 0.08), mouth="small", base="cheerful"),  # びっくり
    "sparkle": dict(eye="big", brow=(0.022, 0.05, 0.07), mouth="grin", base="cheerful"),  # キラキラ
    "smug": dict(eye="almond", brow=(0.03, -0.03, 0.05), mouth="smirk", base="proud"),  # にやり
    "teehee": dict(eye="big", brow=(0.022, 0.05, 0.06), mouth="cat", base="playful"),  # てへっ
    "angry": dict(eye="almond", brow=(0.05, -0.09, -0.03), mouth="shout", base="fierce"),  # おこった
    "nervous": dict(eye="round", brow=(0.02, 0.07, 0.04), mouth="small", base="shy"),  # あせあせ
    "sleepy": dict(eye="sleepy", brow=(0.02, 0.02, 0.04), mouth="small", base="dreamy"),  # ねむい
    "moved": dict(eye="closed_happy", brow=(0.024, 0.07, 0.06), mouth="laugh", base="laugh"),  # うれし泣き
    "love": dict(eye="big", brow=(0.022, 0.05, 0.07), mouth="grin", base="cheerful"),  # だいすき
    "grit": dict(eye="almond", brow=(0.05, -0.07, -0.02), mouth="firm", base="determined"),  # 歯をくいしばる
    "whistle": dict(eye="round", brow=(0.022, 0.04, 0.06), mouth="small", base="playful"),  # ひゅー
    "bored": dict(eye="narrow", brow=(0.02, 0.0, 0.02), mouth="flat", base="cool"),  # しらけ
    "pout": dict(eye="round", brow=(0.026, -0.04, 0.02), mouth="small", base="stern", blush=0.7),  # ぷんぷん
    "hungry": dict(eye="big", brow=(0.022, 0.05, 0.07), mouth="laugh", base="jolly"),  # ごはん！
    # 「神々のキック」の神さまの顔（ガネーシャのジト目・ヴィシュヌのオーホッホ笑い）
    "jito": dict(eye="narrow", brow=(0.02, 0.0, 0.02), mouth="flat", base="cool"),  # ジト目
    "jito_sweat": dict(eye="narrow", brow=(0.02, 0.04, 0.03), mouth="smile", base="cool"),  # ジト目にあせ
    "jito_grin": dict(eye="narrow", brow=(0.02, -0.02, 0.03), mouth="smirk", base="proud"),  # ジト目でにやり
    "jito_angry": dict(eye="narrow", brow=(0.04, -0.07, 0.0), mouth="flat", base="stern"),  # ジト目でむっ
    "ohoho": dict(eye="almond", brow=(0.022, -0.02, 0.06), mouth="laugh", base="proud"),  # オーホッホ
    # ジト目をふやした（オーナー 2026-12-26「jitoのパターンをもっと増やして、神々の2/3はjitoパターンにして」）
    "jito_open": dict(eye="narrow", brow=(0.022, 0.02, 0.04), mouth="grin", base="cheerful"),  # ジト目でしゃべる
    "jito_smile": dict(eye="narrow", brow=(0.02, 0.02, 0.05), mouth="smile", base="gentle"),  # ジト目でにこっ
    "jito_side": dict(eye="narrow", brow=(0.02, 0.0, 0.03), mouth="flat", base="cool"),  # ジト目でチラ見
    "jito_up": dict(eye="narrow", brow=(0.02, 0.03, 0.04), mouth="small", base="dreamy"),  # ジト目で上を見る
    "jito_shock": dict(eye="narrow", brow=(0.022, 0.08, 0.06), mouth="small", base="cheerful"),  # ジト目でがーん
    "jito_tongue": dict(eye="narrow", brow=(0.022, 0.04, 0.05), mouth="cat", base="playful"),  # ジト目でてへっ
    "jito_sleepy": dict(eye="sleepy", brow=(0.02, 0.02, 0.04), mouth="small", base="dreamy"),  # ジト目でねむい
    "jito_laugh": dict(eye="narrow", brow=(0.024, 0.03, 0.06), mouth="laugh", base="laugh"),  # ジト目で大わらい
    "jito_wink": dict(eye="big", brow=(0.022, 0.04, 0.05), mouth="cat", base="playful"),  # ジト目でウインク
    "jito_tear": dict(eye="narrow", brow=(0.02, 0.07, 0.04), mouth="wave", base="shy"),  # ジト目でしょんぼり
    "jito_hmm": dict(eye="narrow", brow=(0.02, 0.0, 0.04), mouth="wave", base="cool"),  # ジト目でうーん
    "jito_sharp": dict(eye="narrow", brow=(0.04, -0.06, 0.0), mouth="smirk", base="proud"),  # つり上がったジト目
    "jito_droop": dict(eye="narrow", brow=(0.02, 0.06, 0.03), mouth="line", base="dreamy"),  # たれたジト目
    "jito_hungry": dict(eye="big", brow=(0.022, 0.05, 0.07), mouth="laugh", base="jolly"),  # ジト目でよだれ
}


def face_shape_default(sp):
    b = sp.get("build", "slim")
    if b == "child" or b == "stout":
        return "round"
    if sp.get("eyes") == "lashes":
        return "heart" if b == "lithe" else "oval"
    return "square" if b in ("muscle", "elder") else "oval"


def expr_default(sp):
    return {"elder": "wise", "child": "cheerful", "muscle": "determined", "stout": "jolly", "lithe": "serene"}.get(sp.get("build", "slim"), "gentle")


# 顔の描き方: manga = アンカレッジの漫画「神々のキック」ふう（黒い太線の目・太いまゆ・赤い口の中・ピンクのほお）
# real = 白目と色のある黒目の、人に近い顔（前の版）。オーナー 2026-12-26「神々のキックに出てくるキャラクター風の表情にしてください」
FACE_STYLE = os.environ.get("GOD_FACE_STYLE", "manga")
# 表情ごとの漫画の目と口（eye: dot/arc/arc_down/flat/angry/halflid/wink, mouth: smile/open/yell/he/line/smirk/small/wave/cat）
MANGA = {
    "serene": dict(eye="halflid", mouth="smile", lid=0.0), "gentle": dict(eye="dot", mouth="smile"),
    "cheerful": dict(eye="dot", mouth="open", big=1.15), "laugh": dict(eye="arc", mouth="open", big=1.35),
    "stern": dict(eye="flat", mouth="he"), "fierce": dict(eye="angry", mouth="yell"),
    "cool": dict(eye="halflid", mouth="line"), "wise": dict(eye="arc_down", mouth="smile"),
    "determined": dict(eye="angry", mouth="line"), "playful": dict(eye="wink", mouth="cat"),
    "shy": dict(eye="dot", mouth="wave", hatch=True), "jolly": dict(eye="arc", mouth="open", big=1.2),
    "dreamy": dict(eye="arc_down", mouth="small"), "proud": dict(eye="halflid", mouth="smirk", lid=0.06),
    "surprised": dict(eye="round", mouth="diamond"), "sparkle": dict(eye="star", mouth="open", big=1.2, fx="sparkle"),
    "smug": dict(eye="halflid", mouth="smirk", lid=0.1, fx="shade"), "teehee": dict(eye="wink", mouth="tongue"),
    "angry": dict(eye="angry", mouth="yell", fx="anger"), "nervous": dict(eye="dot", mouth="wave", fx="sweat"),
    "sleepy": dict(eye="line", mouth="o", fx="bubble"), "moved": dict(eye="arc", mouth="open", fx="tears"),
    "love": dict(eye="heart", mouth="open", big=1.1), "grit": dict(eye="angry", mouth="grit"),
    "whistle": dict(eye="dot", mouth="o", fx="note"), "bored": dict(eye="line", mouth="line"),
    "pout": dict(eye="dot", mouth="pout", hatch=True, fx="anger"), "hungry": dict(eye="star", mouth="drool", big=1.2),
    "jito": dict(eye="jito", mouth="line"), "jito_sweat": dict(eye="jito", mouth="smile", fx="sweat"),
    "jito_grin": dict(eye="jito", mouth="smirk"), "jito_angry": dict(eye="jito", mouth="he", angry_brow=True),
    "ohoho": dict(eye="lidlash", mouth="open", big=1.35, tongue=1.6),
    "jito_open": dict(eye="jito", mouth="open", big=0.9), "jito_smile": dict(eye="jito", mouth="smile", hatch=True),
    "jito_side": dict(eye="jito", mouth="line", jx=0.9), "jito_up": dict(eye="jito", mouth="o", jy=0.15, jx=-0.5),
    "jito_shock": dict(eye="jito", mouth="diamond", jr=0.016, jx=-0.5, jy=-0.6, fx="sweat"),
    "jito_tongue": dict(eye="jito", mouth="tongue"), "jito_sleepy": dict(eye="jito", mouth="o", jl=0.07, fx="bubble"),
    "jito_laugh": dict(eye="jito", mouth="open", big=1.3, tongue=1.5), "jito_wink": dict(eye="jito_wink", mouth="tongue"),
    "jito_tear": dict(eye="jito", mouth="wave", jt=-0.04, fx="tears"), "jito_hmm": dict(eye="jito", mouth="wave", jx=0.6, jy=0.1),
    "jito_sharp": dict(eye="jito", mouth="smirk", jt=0.05, angry_brow=True), "jito_droop": dict(eye="jito", mouth="line", jt=-0.05, jl=0.02),
    "jito_hungry": dict(eye="jito", mouth="drool", big=1.1),
}


def manga_face(f, sp, female, X, Y, px, mix, soft, ell, stroke, curve, skin, dark):
    import numpy as np
    expr = (sp.get("face") or {}).get("expr") or expr_default(sp)
    m = MANGA.get(expr, MANGA["gentle"])
    ink = (0.1, 0.08, 0.08)
    W = 0.028  # 線の太さ
    ex, ey = 0.3, -0.06
    tilt = f.get("tilt", 0.0)
    # ほお（ピンクのだ円・はずかしがりは斜線も）
    bl = f.get("blush", 0.45 if female else 0.3)
    for s in (-1, 1):
        mix(soft(ell(s * 0.46, -0.27, 0.13, 0.075), px * 3), (0.98, 0.55, 0.6), min(0.9, 0.45 + bl))
        if m.get("hatch"):
            for k in (-1, 0, 1):
                stroke([(s * 0.46 + k * 0.05 - 0.02, -0.3), (s * 0.46 + k * 0.05 + 0.02, -0.23)], 0.008, (0.85, 0.3, 0.35), 0.9)
    # 目
    eye = m["eye"]
    big = m.get("big", 1.0)
    for s in (-1, 1):
        cx = s * ex
        e = eye
        if eye == "wink":
            e = "dot" if s < 0 else "wink_r"
        if eye == "jito_wink":
            e = "jito" if s < 0 else "wink_r"
        if e == "dot":  # 黒いたてのだ円と小さな光
            mix(soft(ell(cx, ey, 0.055 * big, 0.08 * big), px * 1.5), ink)
            mix(soft(ell(cx - 0.015, ey + 0.03, 0.017, 0.02), px), (1, 1, 1), 0.95)
            if female:
                stroke([(cx + s * 0.05, ey + 0.06), (cx + s * 0.1, ey + 0.1)], 0.012, ink)
        elif e in ("arc", "arc_down"):  # ∩ わらい目・∪ とじ目
            k = 1 if e == "arc" else -1
            stroke(curve(lambda x: ey + k * 0.06 * (1 - ((x - cx) / 0.1) ** 2), cx - 0.1, cx + 0.1), W * 0.9, ink)
        elif e == "flat":  # 横の太線の下に小さな黒目
            stroke([(cx - s * 0.1, ey + 0.02 - 0.03), (cx + s * 0.1, ey + 0.02 + 0.01)], W, ink)
            mix(soft(ell(cx, ey - 0.03, 0.04, 0.04), px * 1.5), ink)
        elif e == "angry":  # 目がしらが下がった太いまぶたと黒目
            stroke([(cx - s * 0.11, ey + 0.02), (cx + s * 0.11, ey + 0.08)], W * 1.1, ink)
            mix(soft(ell(cx + s * 0.01, ey - 0.02, 0.045, 0.055), px * 1.5) * (Y < ey + 0.02 + 0.27 * (X - cx) * s + 0.06), ink)
        elif e == "halflid":  # 半分とじたまぶた（ガネーシャのにやり目）
            lid = m.get("lid", 0.03)
            stroke([(cx - 0.11, ey + 0.02 + s * lid * -0.5), (cx + 0.11, ey + 0.02 + s * lid * 0.5)], W, ink)
            mix(soft(ell(cx + s * 0.02, ey - 0.03, 0.045, 0.05), px * 1.5) * (Y < ey + 0.015), ink)
            stroke(curve(lambda x: ey - 0.03 - 0.045 * (1 - ((x - cx) / 0.1) ** 2), cx - 0.1, cx + 0.1), 0.008, ink, 0.7)
        elif e == "round":  # びっくり目（白い丸に黒いふちと小さな黒目）
            mix(soft(ell(cx, ey + 0.01, 0.085, 0.1), px * 1.5), ink)
            mix(soft(ell(cx, ey + 0.01, 0.065, 0.08), px * 1.5), (1, 1, 1))
            mix(soft(ell(cx, ey, 0.025, 0.03), px * 1.5), ink)
        elif e == "star":  # キラキラ目（黒いだ円に白い星）
            mix(soft(ell(cx, ey, 0.07, 0.095), px * 1.5), ink)
            mix(soft(ell(cx, ey + 0.01, 0.035, 0.035, 0.6), px), (1, 1, 1))
            mix(soft(ell(cx + 0.03, ey - 0.045, 0.012, 0.012), px), (1, 1, 1))
        elif e == "heart":  # ハートの目
            hx, hy = (X - cx) / 0.085, (Y - ey - 0.02) / 0.085
            hv = (hx ** 2 + hy ** 2 - 1) ** 3 - hx ** 2 * hy ** 3
            mix(soft(hv * 0.05, px * 1.5), (0.88, 0.15, 0.25))
            mix(soft(ell(cx - 0.03, ey + 0.04, 0.015, 0.015), px), (1, 1, 1), 0.9)
        elif e == "line":  # ー ー（ねむい・しらけ）
            stroke([(cx - 0.09, ey), (cx + 0.09, ey - 0.005)], W, ink)
        elif e == "jito":  # ガネーシャのジト目（上がまっすぐな白い目・黒いふち・小さな黒目）
            # jl = まぶたの下がり、jt = まぶたのかたむき（+ で目じりが上）、jx/jy = 黒目の向き、jr = 黒目の大きさ
            jl, jt = m.get("jl", 0.0), m.get("jt", 0.0)
            lid = lambda xx: ey + 0.06 - jl + jt * (xx - cx) * s / 0.13
            top = lid(X)
            outer = np.maximum(ell(cx, ey - 0.01, 0.135, 0.15), Y - top - 0.018)
            inner_ = np.maximum(ell(cx, ey - 0.01, 0.115, 0.13), Y - top)
            mix(soft(outer, px * 1.5), ink)
            mix(soft(inner_, px * 1.5), (1, 1, 1))
            jr = m.get("jr", 0.028)
            pxc = cx + s * 0.03 + m.get("jx", 0.0) * 0.06
            pyc = ey + 0.06 - jl - 0.025 + m.get("jy", 0.0) * 0.06
            mix(soft(np.maximum(ell(pxc, pyc, jr, jr * 1.07), Y - top), px * 1.5) * soft(inner_, px), ink)
        elif e == "lidlash":  # ヴィシュヌの、おもいまぶたとまつげ（下から黒目がのぞく）
            L = 0.14
            stroke(curve(lambda x: ey + 0.03 - 0.025 * ((x - cx) / L) ** 2 + s * 0.02 * (x - cx) / L, cx - L, cx + L), W * 1.2, ink)
            mix(soft(np.maximum(ell(cx + s * 0.01, ey + 0.0, 0.055, 0.055), Y - (ey + 0.02)), px * 1.5), ink)
            for k in (0, 1, 2):
                x0_ = cx + s * (L - k * 0.045)
                y0_ = ey + 0.03 - 0.025 * ((x0_ - cx) / L) ** 2 + s * 0.02 * (x0_ - cx) / L
                stroke([(x0_, y0_), (x0_ + s * 0.04, y0_ + 0.05)], 0.009, ink)
        elif e == "wink_r":  # ＞
            stroke([(cx + 0.08, ey + 0.06), (cx - 0.06, ey), (cx + 0.08, ey - 0.06)], W * 0.9, ink)
    # まゆ（太く短い・表情で角度を変える）
    bcol = tuple(v / 255 for v in srgb(sp.get("brow") or sp.get("hair") or "#2a1b14"))
    bw, inner, arch = f.get("brow", (0.022, 0.0, 0.05))
    bw = 0.03 + bw * 0.6
    if sp.get("brows_big"):
        bw *= 1.5
    if expr == "shy":
        inner = 0.08
    if m.get("angry_brow"):
        inner = -0.07
    for s in (-1, 1):
        x0, x1 = s * 0.17, s * 0.43
        y0 = 0.17 + inner * 1.4
        y1 = 0.2 - inner * 0.3
        mid = (y0 + y1) / 2 + arch * 0.6
        stroke([(x0, y0), ((x0 + x1) / 2, mid), (x1, y1)], bw, bcol, taper=True)
    # 鼻（小さな「く」の字）
    stroke([(0.0, -0.14), (-0.03, -0.19), (0.005, -0.2)], 0.009, dark(skin, 0.6), 0.8)
    # 口
    mo = m["mouth"]
    my = -0.4
    red, tongue = (0.82, 0.16, 0.2), (0.98, 0.55, 0.58)
    if mo in ("open", "yell"):
        w = 0.12 * m.get("big", 1.0) * (1.25 if mo == "yell" else 1.0)
        h = 0.14 * m.get("big", 1.0) * (0.85 if mo == "yell" else 1.0)
        o = 0.016  # 黒いふち
        if mo == "open":  # D の字（上がまっすぐ・下が丸い）
            ins = np.maximum(Y - my, ell(0, my, w, h))
            out_ = np.maximum(Y - my - o, ell(0, my, w + o, h + o))
        else:  # さけぶ口（台形）
            ins = np.maximum(np.maximum(Y - my, my - h - Y), np.abs(X) - (w - (my - Y) * 0.35))
            out_ = np.maximum(np.maximum(Y - my - o, my - h - o - Y), np.abs(X) - (w + o - (my - Y) * 0.35))
        mix(soft(out_, px * 1.5), ink)
        mix(soft(ins, px * 1.5), red)
        tg = m.get("tongue", 1.0)
        mix(soft(np.maximum(ins, ell(0, my - h * (0.85 if tg == 1.0 else 0.7), w * 0.6, h * 0.4 * tg)), px * 1.5), tongue)
        if mo == "yell":
            mix(soft(np.maximum(ins, (my - 0.03) - Y), px), (1, 1, 1))
    elif mo == "smile":
        stroke(curve(lambda x: my - 0.05 * (1 - (x / 0.09) ** 2), -0.09, 0.09), 0.016, ink)
    elif mo == "small":
        stroke(curve(lambda x: my - 0.025 * (1 - (x / 0.05) ** 2), -0.05, 0.05), 0.014, ink)
    elif mo == "line":
        stroke([(-0.07, my - 0.02), (0.07, my - 0.02)], 0.016, ink)
    elif mo == "he":  # へ の字
        stroke([(-0.09, my - 0.05), (-0.02, my - 0.01), (0.09, my - 0.05)], 0.016, ink)
    elif mo == "smirk":  # にやり（かた方が上がる・赤い口の中が少し見える）
        ins = np.maximum(ell(0.02, my - 0.02, 0.1, 0.035), -(Y - (my - 0.02) - 0.15 * X))
        mix(soft(ins, px * 1.5), red)
        stroke(curve(lambda x: my - 0.02 + 0.15 * x * 0.5 + 0.03 * (x / 0.1) ** 2, -0.1, 0.12), 0.014, ink)
    elif mo == "diamond":  # ◇ びっくり口
        mix(soft(np.abs(X) / 0.06 + np.abs(Y - (my - 0.04)) / 0.07 - 1.25, px * 2), ink)
        mix(soft(np.abs(X) / 0.06 + np.abs(Y - (my - 0.04)) / 0.07 - 1, px * 2), red)
    elif mo == "o":  # 小さな丸い口
        mix(soft(ell(0, my - 0.03, 0.04, 0.045), px * 1.5), ink)
        mix(soft(ell(0, my - 0.03, 0.026, 0.03), px * 1.5), red)
    elif mo == "tongue":  # てへっ（ペロッと舌）
        stroke(curve(lambda x: my - 0.04 * (1 - (x / 0.09) ** 2), -0.09, 0.09), 0.016, ink)
        mix(soft(np.maximum(ell(0.03, my - 0.07, 0.045, 0.05), Y - (my - 0.035)), px * 1.5), tongue)
        stroke([(0.03, my - 0.05), (0.03, my - 0.09)], 0.006, (0.8, 0.3, 0.35))
    elif mo == "grit":  # 歯をくいしばる（白い歯と線）
        ins = np.maximum(np.abs(X) - 0.11, np.abs(Y - (my - 0.03)) - 0.035)
        mix(soft(ins - 0.014, px * 1.5), ink)
        mix(soft(ins, px * 1.5), (1, 1, 1))
        stroke([(-0.11, my - 0.03), (0.11, my - 0.03)], 0.006, ink)
        for k in (-0.055, 0.0, 0.055):
            stroke([(k, my - 0.065), (k, my + 0.005)], 0.006, ink)
    elif mo == "pout":  # ぷくっと（とがらせた口）
        stroke([(-0.05, my - 0.02), (0.0, my - 0.04), (0.05, my - 0.02)], 0.015, ink)
        stroke([(-0.03, my - 0.05), (0.0, my - 0.035), (0.03, my - 0.05)], 0.012, ink)
    elif mo == "drool":  # ごはん！（大きく開けた口とよだれ）
        w, h = 0.13, 0.13
        mix(soft(np.maximum(Y - my - 0.016, ell(0, my, w + 0.016, h + 0.016)), px * 1.5), ink)
        ins = np.maximum(Y - my, ell(0, my, w, h))
        mix(soft(ins, px * 1.5), red)
        mix(soft(np.maximum(ins, ell(0, my - h * 0.85, w * 0.6, h * 0.4)), px * 1.5), tongue)
        mix(soft(ell(0.1, my - 0.08, 0.02, 0.04), px * 1.5), (0.7, 0.88, 1.0))
    elif mo == "wave":
        stroke(curve(lambda x: my - 0.02 + 0.015 * math.sin(x / 0.04 * math.pi), -0.07, 0.07), 0.013, ink)
    elif mo == "cat":  # ω
        stroke(curve(lambda x: my - 0.02 - 0.03 * abs(math.sin(x / 0.08 * math.pi)), -0.08, 0.08), 0.014, ink)
    # しわ（お年より・ものしり）は細い線で
    if f.get("lines") or sp.get("build") == "elder":
        for s in (-1, 1):
            stroke([(s * 0.42, -0.02), (s * 0.46, -0.07)], 0.007, dark(skin, 0.6), 0.7)
    # 漫画のしるし（あせ・おこりマーク・なみだ・キラキラ・音ぷ・はなちょうちん・おでこのかげ）
    fx = set([m.get("fx")] + list((sp.get("face") or {}).get("fx", [])))
    if "sweat" in fx:  # こめかみのあせ（しずく）
        hx, hy = X - 0.58, Y - 0.22
        drop = np.minimum(np.hypot(hx, hy) - 0.04, np.where((hy > 0) & (hy < 0.1), np.abs(hx) - 0.04 * (1 - hy / 0.1), 1.0))
        mix(soft(drop, px * 1.5), (0.45, 0.7, 0.95))
    if "anger" in fx:  # おでこのはしの赤いおこりマーク（4 つのかぎ）
        cx_, cy_ = 0.5, 0.42
        for qx, qy in ((1, 1), (-1, 1), (-1, -1), (1, -1)):
            stroke([(cx_ + qx * 0.02, cy_ + qy * 0.06), (cx_ + qx * 0.02, cy_ + qy * 0.02), (cx_ + qx * 0.06, cy_ + qy * 0.02)], 0.012, (0.88, 0.12, 0.15))
    if "tears" in fx:
        for s in (-1, 1):
            mix(soft(np.maximum(np.abs(X - s * 0.3) - 0.03, np.maximum(-(Y + 0.38), Y + 0.1)), px * 1.5), (0.55, 0.8, 1.0), 0.85)
    if "sparkle" in fx:
        for sx_, sy_, r_ in ((0.62, 0.3, 0.06), (-0.62, 0.22, 0.045), (0.7, 0.05, 0.035)):
            mix(soft(ell(sx_, sy_, r_, r_, 0.5), px), (1.0, 0.85, 0.2))
    if "note" in fx:
        mix(soft(ell(0.25, -0.5, 0.03, 0.022), px * 1.5), ink)
        stroke([(0.278, -0.5), (0.278, -0.36), (0.33, -0.39)], 0.01, ink)
    if "bubble" in fx:  # はなちょうちん
        mix(soft(np.abs(np.hypot(X - 0.12, Y + 0.24) - 0.07) - 0.006, px), (0.4, 0.6, 0.9), 0.9)
        mix(soft(ell(0.1, -0.21, 0.015, 0.015), px), (1, 1, 1), 0.9)
    if "shade" in fx:  # 目の上の、たてせんのかげ（にやり）
        for k in range(7):
            x_ = -0.45 + k * 0.15
            stroke([(x_, 0.3), (x_, 0.16)], 0.007, dark(skin, 0.55), 0.5)


def paint_face(sp):
    import numpy as np
    f = dict(FACE_PRESETS.get((sp.get("face") or {}).get("expr") or expr_default(sp), FACE_PRESETS["gentle"]))
    if FACE_STYLE != "manga" and f.get("base"):
        f = dict(FACE_PRESETS[f["base"]])
    f.update({k: v for k, v in (sp.get("face") or {}).items() if k not in ("expr", "shape")})
    female = sp.get("eyes") == "lashes" or f.get("lashes")
    N = FACE * 2
    xs = (np.arange(N) + 0.5) / N * 2 - 1
    X, Y = np.meshgrid(xs, -xs)
    px = 2.0 / N  # 1 画素のはば
    skin = np.array(srgb(sp["skin"]), dtype=np.float32) / 255
    img = np.ones((N, N, 3), dtype=np.float32) * skin

    def mix(mask, col, a=1.0):
        m = np.clip(mask, 0, 1)[..., None] * a
        img[:] = img * (1 - m) + np.array(col, dtype=np.float32)[None, None, :] * m

    def soft(d, w):  # d < 0 が中（ふちを w のはばでぼかす）
        return np.clip(0.5 - d / max(w, px), 0, 1)

    def ell(cx, cy, rx, ry, p=2.0):
        return (np.abs((X - cx) / rx) ** p + np.abs((Y - cy) / ry) ** p) ** (1 / p) - 1

    def stroke(pts, w, col, a=1.0, taper=False):
        d = np.full(X.shape, 9.0, dtype=np.float32)
        wid = np.full(X.shape, w, dtype=np.float32)
        n = len(pts) - 1
        for i in range(n):
            (x0, y0), (x1, y1) = pts[i], pts[i + 1]
            vx, vy = x1 - x0, y1 - y0
            L2 = vx * vx + vy * vy + 1e-9
            t = np.clip(((X - x0) * vx + (Y - y0) * vy) / L2, 0, 1)
            dd = np.hypot(X - (x0 + t * vx), Y - (y0 + t * vy))
            ww = w * (np.sin(np.pi * (i + t) / n) * 0.8 + 0.2) if taper else w
            better = dd < d
            d = np.where(better, dd, d)
            wid = np.where(better, ww, wid)
        mix(soft(d - wid, px * 1.2), col, a)

    def curve(fn, x0, x1, n=24):
        return [(x0 + (x1 - x0) * i / n, fn(x0 + (x1 - x0) * i / n)) for i in range(n + 1)]

    dark = lambda c, k: tuple(max(0, v * k) for v in c)
    # 肌のかげと血色（はしを少し暗く・ほお・あごの下）
    mix(np.clip((np.hypot(X * 0.9, Y) - 0.55) / 0.5, 0, 1), dark(skin, 0.86), 0.55)
    blush = f.get("blush", 0.45 if female else 0.3)
    for s in (-1, 1):
        if FACE_STYLE != "manga":
            mix(soft(ell(s * 0.4, -0.3, 0.2, 0.12), 0.12), (0.95, 0.5, 0.5), blush * 0.6)
    mix(soft(ell(0, -0.95, 0.5, 0.18), 0.15), dark(skin, 0.8), 0.35)
    if FACE_STYLE == "manga":
        manga_face(f, sp, female, X, Y, px, mix, soft, ell, stroke, curve, skin, dark)
    else:
        # 鼻（横のかげと、小さな鼻の穴）
        ns = f.get("nose", "small")
        nl = {"small": 0.14, "round": 0.16, "long": 0.22, "broad": 0.18}.get(ns, 0.14)
        stroke([(-0.02, -0.02), (-0.03, -0.1 - nl * 0.6), (-0.045, -0.1 - nl)], 0.012, dark(skin, 0.72), 0.5)
        nw = 0.07 if ns in ("broad", "round") else 0.05
        for s in (-1, 1):
            mix(soft(ell(s * nw, -0.12 - nl, 0.022, 0.014), px * 2), dark(skin, 0.55), 0.7)
        # 目
        eye_col = np.array(srgb(f.get("eye_color", sp.get("eye", "#3a2418"))), dtype=np.float32) / 255
        kind, tilt, lid = f.get("eye", "round"), f.get("tilt", 0.0), f.get("lid", 1.0)
        ex, ey = 0.35, -0.06
        size = {"big": (0.185, 0.185), "round": (0.17, 0.16), "almond": (0.18, 0.13), "narrow": (0.18, 0.085), "sleepy": (0.17, 0.09)}
        line_col = (0.12, 0.08, 0.07)
        for s in (-1, 1):
            cx = s * ex
            if kind in ("closed_happy", "closed_calm"):
                k = 1 if kind == "closed_happy" else -1
                stroke(curve(lambda x: ey + k * 0.06 * (1 - ((x - cx) / 0.13) ** 2) + s * tilt * (x - cx), cx - 0.13, cx + 0.13), 0.016 * lid, line_col)
                if female:
                    stroke([(cx + s * 0.12, ey + 0.01), (cx + s * 0.17, ey + 0.05)], 0.01, line_col)
                continue
            rx, ry = size.get(kind, size["round"])
            # 目の形（上がわは高く、目じりは tilt だけ上へ）
            Xl = (X - cx) * s
            top = ey + ry * np.sqrt(np.clip(1 - (Xl / rx) ** 2, 0, 1)) * (1.0 if kind != "sleepy" else 0.55) + tilt * Xl / rx
            bot = ey - ry * 0.8 * np.sqrt(np.clip(1 - (Xl / rx) ** 2, 0, 1)) + tilt * 0.4 * Xl / rx
            inside = np.minimum(top - Y, Y - bot)
            inside = np.where(np.abs(Xl) <= rx, inside, -1)
            white = soft(-inside, px * 1.5)
            mix(white, (0.97, 0.96, 0.94))
            mix(white * np.clip(1 - (top - Y) / 0.06, 0, 1), (0.75, 0.7, 0.72), 0.35)  # 上まぶたのかげ
            # ひとみ（上が暗く下が明るい）・瞳孔・光
            ir = min(rx, ry * 1.25) * f.get("iris", 0.62)
            icx, icy = cx + s * f.get("look", 0.0), ey - ry * 0.05
            d_ir = np.hypot(X - icx, Y - icy) - ir
            grad = np.clip((Y - icy) / ir * -0.5 + 0.5, 0, 1)[..., None]
            iris = eye_col[None, None, :] * (0.45 + 0.9 * grad)
            m = (soft(d_ir, px * 1.5) * white)[..., None]
            img[:] = img * (1 - m) + np.clip(iris, 0, 1) * m
            mix(soft(np.hypot(X - icx, Y - icy) - ir * 0.45, px * 1.5) * white, (0.05, 0.04, 0.04), 0.9)
            mix(soft(np.hypot(X - icx + 0.035, Y - icy - 0.035) - ir * 0.28, px), (1, 1, 1), 0.95)
            mix(soft(np.hypot(X - icx - 0.03, Y - icy + 0.04) - ir * 0.12, px), (1, 1, 1), 0.8)
            # 上まぶたの線（女神は目じりにまつげ）・下のうすい線・二重の線
            xs_ = np.linspace(-rx, rx, 25)
            tp = [(cx + s * x, ey + ry * math.sqrt(max(0, 1 - (x / rx) ** 2)) * (1.0 if kind != "sleepy" else 0.55) + tilt * x / rx) for x in xs_]
            stroke(tp, 0.014 * lid, line_col, taper=False)
            if female:
                for j, (a, L) in enumerate(((0.5, 0.06), (0.8, 0.07), (1.05, 0.055))):
                    x0_, y0_ = tp[-1 - j * 2]
                    stroke([(x0_, y0_), (x0_ + s * math.cos(a) * L, y0_ + math.sin(a) * L)], 0.008, line_col)
            bt = [(cx + s * x, ey - ry * 0.8 * math.sqrt(max(0, 1 - (x / rx) ** 2)) + tilt * 0.4 * x / rx) for x in xs_[6:]]
            stroke(bt, 0.006, dark(skin, 0.6), 0.6)
            stroke([(px_, py_ + 0.045) for px_, py_ in tp[5:21]], 0.005, dark(skin, 0.7), 0.6)
        # まゆ
        bw, inner, arch = f.get("brow", (0.022, 0.0, 0.05))
        bcol = tuple(v / 255 for v in srgb(sp.get("brow") or sp.get("hair") or "#2a1b14"))
        if sp.get("brows_big"):
            bw *= 1.6
        for s in (-1, 1):
            x0, x1 = s * 0.15, s * 0.5
            stroke(curve(lambda x: 0.2 + inner * (1 - abs(x - x0) / 0.35) + arch * (1 - ((abs(x) - 0.33) / 0.17) ** 2) - 0.03 * abs(x - x0) / 0.35, min(x0, x1), max(x0, x1)), bw, bcol, taper=True)
        # 年をとった神さまの、目じりと口のまわりのしわ
        if f.get("lines") or sp.get("build") == "elder":
            for s in (-1, 1):
                stroke([(s * 0.52, -0.02), (s * 0.57, -0.06)], 0.006, dark(skin, 0.7), 0.6)
                stroke([(s * 0.2, -0.28), (s * 0.27, -0.42)], 0.007, dark(skin, 0.75), 0.55)
        # 口
        mouth = f.get("mouth", "smile")
        lip = tuple(v / 255 for v in srgb(f.get("lip", "#c8505a" if female else "#a8463e")))
        my, mw = -0.45, f.get("mouth_w", 0.15)
        if mouth in ("grin", "laugh", "shout"):
            hgt = {"grin": 0.07, "laugh": 0.13, "shout": 0.1}[mouth]
            shape = np.where(np.abs(X) < mw * 1.2, Y - (my - hgt * np.sqrt(np.clip(1 - (X / (mw * 1.2)) ** 2, 0, 1))), -1)
            upper = my + (0.0 if mouth != "shout" else 0.02) + 0.02 * (X / mw) ** 2 * (1 if mouth != "shout" else -0.5)
            inside = np.minimum(upper - Y, shape)
            mix(soft(-inside, px * 1.5), (0.45, 0.12, 0.14))
            mix(soft(-np.minimum(inside, Y - (upper - 0.035)), px), (0.98, 0.97, 0.95))  # 上の歯
            mix(soft(ell(0, my - hgt * 0.8, mw * 0.55, hgt * 0.35), px * 2) * soft(-inside, px), (0.85, 0.4, 0.42))  # 舌
        elif mouth == "smile":
            stroke(curve(lambda x: my + 0.05 * (x / mw) ** 2 - 0.02, -mw, mw), 0.012, lip)
        elif mouth == "gentle":
            stroke(curve(lambda x: my + 0.025 * (x / mw) ** 2, -mw * 0.8, mw * 0.8), 0.01, lip)
        elif mouth == "small":
            stroke(curve(lambda x: my + 0.012 * (x / mw) ** 2, -mw * 0.5, mw * 0.5), 0.01, lip)
        elif mouth == "flat":
            stroke(curve(lambda x: my - 0.012 * (x / mw) ** 2, -mw * 0.85, mw * 0.85), 0.012, lip)
        elif mouth == "firm":
            stroke(curve(lambda x: my - 0.02 * abs(x / mw), -mw, mw), 0.014, lip)
        elif mouth == "cat":
            stroke(curve(lambda x: my + 0.03 * abs(math.sin((x / mw) * math.pi)), -mw, mw), 0.011, lip)
        elif mouth == "smirk":
            stroke(curve(lambda x: my + 0.04 * max(0.0, x / mw) ** 2 - 0.005, -mw * 0.8, mw), 0.012, lip)
        if female and mouth in ("smile", "gentle", "small"):
            mix(soft(ell(0, my - 0.03, mw * 0.55, 0.028), px * 2), lip, 0.55)  # 下くちびる
    # 額のしるし
    mark = sp.get("mark")
    if mark == "third_eye":
        mix(soft(ell(0, 0.42, 0.04, 0.08), px), (0.8, 0.15, 0.15)); mix(soft(ell(0, 0.42, 0.02, 0.045), px), (0.15, 0.08, 0.08))
    elif mark == "bindi":
        mix(soft(ell(0, 0.33, 0.035, 0.035), px), (0.82, 0.12, 0.16))
    elif mark == "tilak":
        mix(soft(ell(0, 0.42, 0.035, 0.15, 3), px), (0.9, 0.78, 0.24)); mix(soft(ell(0, 0.4, 0.012, 0.12, 3), px), (0.82, 0.12, 0.16))
    elif mark == "dots":
        for s in (-1, 0, 1):
            mix(soft(ell(s * 0.09, 0.4, 0.022, 0.022), px), (0.95, 0.95, 0.95))
    # 2 倍でかいたものを縮める（ふちがなめらかになる）
    small = img.reshape(FACE, 2, FACE, 2, 3).mean(axis=(1, 3))
    out = np.ones((FACE, FACE, 4), dtype=np.float32)
    out[:, :, :3] = np.clip(small, 0, 1)
    return out


# ---- 色の画像（PIL がなくても動くように、bpy の Image に直接ぬる）------------------------------------------
class Atlas:
    def __init__(self):
        import numpy as np
        self.np = np
        self.arr = np.zeros((TEX, TEX, 4), dtype=np.float32)  # [行（上から）, 列, RGBA]
        self.arr[:, :, 3] = 1.0
        self.slots = {}
        self.next = 0

    def put(self, x, y, rgb, a=1.0):
        if 0 <= x < TEX and 0 <= y < TEX:
            self.arr[y, x] = (rgb[0] / 255, rgb[1] / 255, rgb[2] / 255, a)  # y は上から

    def tile(self, color):
        """色のマス。上が明るく下が少し暗い（今の神さまの、ぬりのかげ）。UV の (u0,v0,u1,v1) を返す"""
        key = color.lower()
        if key in self.slots:
            return self.slots[key]
        while True:
            n = self.next
            self.next += 1
            cx, cy = n % 16, n // 16
            if not (cx < 4 and cy < 4):
                break
        r, g, b = srgb(color)
        for yy in range(TILE):
            k = 1.0 if SOFT else 1.08 - 0.22 * (yy / (TILE - 1))  # SOFT はかげを AO で焼くので平らな色
            c = [max(0, min(255, int(v * k))) / 255 for v in (r, g, b)]
            self.arr[cy * TILE + yy, cx * TILE:(cx + 1) * TILE, :3] = c
        u0 = (cx * TILE + 2) / TEX
        u1 = ((cx + 1) * TILE - 2) / TEX
        v1 = 1 - (cy * TILE + 2) / TEX
        v0 = 1 - ((cy + 1) * TILE - 2) / TEX
        self.slots[key] = (u0, v0, u1, v1)
        return self.slots[key]

    def disc(self, cx, cy, rx, ry, rgb):
        for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
            for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
                if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1:
                    self.put(x, y, rgb)

    def face(self, sp):
        """左上 FACE × FACE = 顔（頭の前半分を正面から写す）。肌・目・まゆ・口・ほお・額のしるし"""
        if SOFT:
            self.arr[:FACE, :FACE] = paint_face(sp)
            return
        skin = srgb(sp["skin"])
        for y in range(128):
            for x in range(128):
                self.put(x, y, skin)
        eye = srgb(sp.get("eye", "#2a1b14"))
        style = sp.get("eyes", "round")
        if SOFT and style == "smile":
            style = "round"  # なめらかな体では開いた目にそろえる
        for side in (-1, 1):
            ex, ey = 64 + side * 21, 70
            if style == "lashes" and not SOFT:  # まつげのある目（女神）
                self.disc(ex, ey, 8, 11, eye)
                self.disc(ex - 2, ey - 4, 3, 3.5, (255, 255, 255))
                for t in range(-10, 11):
                    for w in range(3):
                        self.put(ex + t, ey - 11 - int(2 * (1 - (t / 10) ** 2)) + w, eye)
            elif style == "smile" and not SOFT:  # にっこり閉じた目（線の弧）
                for t in range(-9, 10):
                    yy = ey - int(5 * (1 - (t / 9) ** 2))
                    for w in range(3):
                        self.put(ex + t, yy + w, eye)
            elif SOFT:  # 今の神さまと同じ、たてに長い黒目＋光（女神は上まつげの線つき）
                self.disc(ex, ey + 2, 6.5, 10, tuple(int(v * 0.8) for v in eye))
                self.disc(ex, ey + 5, 4.5, 6, tuple(min(255, int(v * 1.25) + 18) for v in eye))
                self.disc(ex - 2, ey - 2, 2.4, 3, (255, 255, 255))
                if sp.get("eyes") == "lashes":
                    for t in range(-9, 11):
                        for w in range(2):
                            self.put(ex + t * side, ey - 8 - int(2 * (1 - (t / 10) ** 2)) + w - (1 if t > 7 else 0), (30, 20, 20))
            else:
                self.disc(ex, ey, 8, 11, eye)
                self.disc(ex - 2, ey - 4, 3, 3.5, (255, 255, 255))
                self.disc(ex + 3, ey + 4, 1.5, 1.5, (255, 255, 255))
            bc = srgb(sp.get("brow") or sp.get("hair") or "#2a1b14")
            for t in range(-8, 9):  # まゆ（なめらかな体では細く高く・やさしい弧）
                for w in range(1 if SOFT else 2):
                    self.put(ex + t, (44 + int((t / 8) ** 2 * 3)) if SOFT else (52 - int(abs(t) * 0.15)) + w, bc)
            blush = tuple(min(255, int(c * 0.55 + v * 0.45)) for c, v in zip(skin, (255, 120, 130)))
            self.disc(ex + side * 4, 86, 7, 4, blush)
        mc = (150, 50, 50)
        for t in range(-6, 7):  # にっこりの口
            yy = 92 + int(3 * (1 - (t / 6) ** 2))
            for w in range(2):
                self.put(64 + t, yy + w, mc)
        mark = sp.get("mark")
        if mark == "third_eye":
            self.disc(64, 40, 3, 6, (200, 40, 40))
            self.disc(64, 40, 1.5, 3.5, (40, 20, 20))
        elif mark == "bindi":
            self.disc(64, 44, 3, 3, (210, 30, 40))
        elif mark == "tilak":
            for y in range(30, 48):
                for x in range(62, 67):
                    self.put(x, y, (230, 200, 60) if abs(x - 64) > 1 else (210, 30, 40))
        elif mark == "dots":
            for side in (-1, 0, 1):
                self.disc(64 + side * 7, 42, 2, 2, (240, 240, 240))

    def image(self, name):
        img = bpy.data.images.new(name, TEX, TEX, alpha=False)
        img.pixels.foreach_set(self.arr[::-1].ravel())  # Blender の画像は下の行から
        return img


# ---- 形を作る道具（1 つの bmesh に、部品名 part と色 color をつけて足していく）-------------------------------
class Builder:
    def __init__(self, atlas):
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.part = self.bm.faces.layers.int.new("part")
        self.keep = self.bm.faces.layers.int.new("keep")  # 1 = つながった体（とかさずにそのまま使う）
        self.atlas = atlas

    def _finish(self, faces, part, color, face_uv=False):
        u0, v0, u1, v1 = self.atlas.tile(color) if not face_uv else (0, 0, 0, 0)
        zs = [v.co.z for f in faces for v in f.verts]
        zlo, zhi = min(zs), max(zs) + 1e-6
        for f in faces:
            f[self.part] = R15.index(part)
            f.smooth = True
            for l in f.loops:
                if face_uv:
                    continue
                t = (l.vert.co.z - zlo) / (zhi - zlo)
                l[self.uv].uv = (u0 + (u1 - u0) * 0.5, v0 + (v1 - v0) * t)
        return faces

    def ellipsoid(self, center, rad, part, color, seg=12, ring=8, rot=None):
        g = bmesh.ops.create_uvsphere(self.bm, u_segments=seg, v_segments=ring, radius=1.0)
        vs = g["verts"]
        m = Matrix.Translation(center) @ (rot.to_4x4() if rot else Matrix()) @ Matrix.Diagonal((rad[0], rad[1], rad[2], 1))
        bmesh.ops.transform(self.bm, matrix=m, verts=vs)
        faces = list({f for v in vs for f in v.link_faces})
        return self._finish(faces, part, color)

    def tube(self, a, b, ra, rb, part, color, seg=10, cap=True):
        a, b = Vector(a), Vector(b)
        g = bmesh.ops.create_cone(self.bm, cap_ends=cap, cap_tris=False, segments=seg, radius1=ra, radius2=rb, depth=1.0)
        vs = g["verts"]
        d = b - a
        rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
        m = Matrix.Translation((a + b) / 2) @ rot @ Matrix.Diagonal((1, 1, d.length, 1))
        bmesh.ops.transform(self.bm, matrix=m, verts=vs)
        faces = list({f for v in vs for f in v.link_faces})
        return self._finish(faces, part, color)

    def box(self, center, size, part, color, rot=None):
        g = bmesh.ops.create_cube(self.bm, size=1.0)
        vs = g["verts"]
        m = Matrix.Translation(center) @ (rot.to_4x4() if rot else Matrix()) @ Matrix.Diagonal((size[0], size[1], size[2], 1))
        bmesh.ops.transform(self.bm, matrix=m, verts=vs)
        faces = list({f for v in vs for f in v.link_faces})
        for f in faces:
            f.smooth = False
        out = self._finish(faces, part, color)
        for f in faces:
            f.smooth = False
        return out

    def torus(self, center, R, r, part, color, rot=None, seg=20, sseg=6, arc=1.0):
        verts = []
        rings = []
        n = seg if arc >= 1 else seg + 1
        for i in range(n):
            a = 2 * math.pi * arc * i / seg - (math.pi * arc if arc < 1 else 0)
            ring_ = []
            for j in range(sseg):
                b = 2 * math.pi * j / sseg
                p = Vector(((R + r * math.cos(b)) * math.cos(a), r * math.sin(b), (R + r * math.cos(b)) * math.sin(a)))
                if rot:
                    p = rot @ p
                ring_.append(self.bm.verts.new(center + p))
            rings.append(ring_)
        faces = []
        for i in range(n if arc >= 1 else n - 1):
            r0, r1 = rings[i], rings[(i + 1) % n]
            for j in range(sseg):
                faces.append(self.bm.faces.new((r0[j], r0[(j + 1) % sseg], r1[(j + 1) % sseg], r1[j])))
        return self._finish(faces, part, color)

    def disc(self, center, rad, part, color, normal=Vector((0, -1, 0)), seg=16, thick=0.03):
        rot = Vector((0, 0, 1)).rotation_difference(normal)
        a = center - normal * thick / 2
        b = center + normal * thick / 2
        return self.tube(a, b, rad, rad, part, color, seg=seg)

    def head(self, sp):
        """頭: 前半分の UV は顔のマス（左上 128 px）へ正面から写す。後ろ半分は肌の色"""
        g = bmesh.ops.create_uvsphere(self.bm, u_segments=32, v_segments=22, radius=1.0)
        vs = g["verts"]
        m = Matrix.Translation(HEAD_C) @ Matrix.Diagonal((HEAD_R * 1.08, HEAD_R * 0.98, HEAD_R, 1))
        bmesh.ops.transform(self.bm, matrix=m, verts=vs)
        if SOFT:  # 顔の形（face.shape）: 下半分の細め方・たての長さ・はば。あごを少し前と下へ
            shape = (sp.get("face") or {}).get("shape") or face_shape_default(sp)
            taper, zk, wk = {"oval": (0.32, 1.0, 1.0), "round": (0.14, 0.96, 1.06), "long": (0.3, 1.1, 0.94),
                             "square": (0.1, 1.0, 1.04), "heart": (0.46, 1.0, 1.05)}.get(shape, (0.32, 1.0, 1.0))
            for v in vs:
                v.co.x = HEAD_C.x + (v.co.x - HEAD_C.x) * wk
                t = (HEAD_C.z - v.co.z) / HEAD_R
                if t > 0:
                    k = 1 - taper * t * t
                    if shape == "square":  # あごの角をのこす
                        k = 1 - taper * t ** 4
                    v.co.x *= k
                    v.co.y = HEAD_C.y + (v.co.y - HEAD_C.y) * (1 - 0.18 * t * t) - 0.04 * t * t
                    v.co.z = HEAD_C.z - (HEAD_C.z - v.co.z) * zk - 0.06 * t * t
        faces = list({f for v in vs for f in v.link_faces})
        skin_t = self.atlas.tile(sp["skin"])
        for f in faces:
            f[self.part] = R15.index("Head")
            f.smooth = True
            front = f.calc_center_median().y < HEAD_C.y + 0.05
            for l in f.loops:
                p = l.vert.co - HEAD_C
                if front:
                    u = 0.5 - p.x / (HEAD_R * 2.2)  # 左手 +X は画面の右（前から見るので反転）
                    w = 0.5 + p.z / (HEAD_R * 2.0)
                    l[self.uv].uv = (u * FACE / TEX, 1 - (1 - w) * FACE / TEX)
                else:
                    l[self.uv].uv = ((skin_t[0] + skin_t[2]) / 2, (skin_t[1] + skin_t[3]) / 2)
        return faces


# 体つき（build）: 胴・胸・腕・足・はかまのふくらみ の太さの倍。一目で見分けがつくように大きくちがえる
BUILDS = {
    "slim": (1.0, 1.0, 1.0, 1.0, 1.0),
    "stout": (1.45, 1.35, 1.35, 1.3, 1.1),  # ふっくら（福の神・食べ物の神）
    "muscle": (1.15, 1.45, 1.6, 1.3, 1.0),  # 力もち（力の神・いくさの神）
    "child": (0.95, 0.95, 0.9, 0.9, 1.0),  # 子ども（小さな神さま）
    "elder": (1.2, 1.15, 0.95, 0.95, 1.15),  # 年をとった神さま（ゆったりした衣）
    "lithe": (0.9, 0.9, 0.85, 0.9, 1.25),  # ほっそり・まいおどる神さま
}

# ---- SOFT の体: 骨の線に太さをつけて（スキン＋細分）1 つのつながった体にする。手足にすじが出ない ----
def body_skin(B, sp):
    skin, top, bottom = sp["skin"], sp.get("top", sp["skin"]), sp.get("bottom", "#f2efe6")
    sleeve, shoes, leg = sp.get("sleeve", skin), sp.get("shoes", skin), sp.get("leg", bottom)
    V, R, E = [], [], []
    # 体つき: (胴の太さ, 胸の太さ, 腕, 足, はかまのふくらみ)
    bk = BUILDS.get(sp.get("build", "slim"), BUILDS["slim"])

    def add(p, r, parent=None, k=1.0):
        V.append(Vector(p)); R.append((r[0] * k, r[1] * k))
        if parent is not None:
            E.append((parent, len(V) - 1))
        return len(V) - 1
    pel = add((0, 0, 1.18), (0.26, 0.19), None, bk[0])
    wai = add((0, 0, 1.45), (0.22, 0.16), pel, bk[0])
    che = add((0, 0, 1.72), (0.27, 0.18), wai, bk[1])
    sho = add((0, 0, 1.9), (0.2, 0.14), che, bk[1])
    add((0, 0, 2.1), (0.075, 0.075), sho, max(1.0, bk[2] * 0.9))
    for side in ("Left", "Right"):
        sh, el, wr = J[side + "Shoulder"], J[side + "Elbow"], J[side + "Wrist"]
        a = add(sh, (0.095, 0.09), sho, bk[2])
        a = add(el, (0.068, 0.068), a, bk[2])
        a = add(wr, (0.05, 0.045), a, bk[2])
        d = (wr - el).normalized()
        a = add(wr + d * 0.08, (0.065, 0.045), a, min(1.25, bk[2]))
        add(wr + d * 0.15, (0.055, 0.04), a, min(1.25, bk[2]))
        hip, kn, an = J[side + "Hip"], J[side + "Knee"], J[side + "Ankle"]
        b = add(hip, (0.18, 0.18), pel, bk[3])
        b = add(kn, (0.17, 0.17), b, bk[3] * bk[4])
        b = add(an + (kn - an) * 0.18, (0.15, 0.15), b, bk[3] * bk[4])  # はかまのふくらみ
        b = add(an + Vector((0, 0, 0.05)), (0.075, 0.075), b, bk[3])  # すそをしぼる
        b = add(an + Vector((0, -0.03, -0.03)), (0.075, 0.06), b)
        add(an + Vector((0, -0.19, -0.05)), (0.065, 0.04), b)
    me = bpy.data.meshes.new("skinbody")
    me.from_pydata([tuple(v) for v in V], E, [])
    o = bpy.data.objects.new("skinbody", me)
    bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o
    m = o.modifiers.new("skin", "SKIN")
    for i, r in enumerate(R):
        me.skin_vertices[0].data[i].radius = r
    me.skin_vertices[0].data[pel].use_root = True
    sub = o.modifiers.new("sub", "SUBSURF"); sub.levels = 2
    dg = bpy.context.evaluated_depsgraph_get()
    em = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
    bpy.data.objects.remove(o)
    n0 = len(B.bm.faces)
    B.bm.from_mesh(em)
    B.bm.faces.ensure_lookup_table()
    new = [B.bm.faces[i] for i in range(n0, len(B.bm.faces))]
    segs = [("LowerTorso", Vector((0, 0, 1.0)), Vector((0, 0, 1.45))), ("UpperTorso", Vector((0, 0, 1.45)), Vector((0, 0, 2.0))),
            ("Head", Vector((0, 0, 2.0)), Vector((0, 0, 2.3)))]
    for side in ("Left", "Right"):
        sh, el, wr = J[side + "Shoulder"], J[side + "Elbow"], J[side + "Wrist"]
        hip, kn, an = J[side + "Hip"], J[side + "Knee"], J[side + "Ankle"]
        segs += [(side + "UpperArm", sh, el), (side + "LowerArm", el, wr), (side + "Hand", wr, wr + (wr - el).normalized() * 0.2),
                 (side + "UpperLeg", hip, kn), (side + "LowerLeg", kn, an + Vector((0, 0, 0.02))), (side + "Foot", an + Vector((0, 0, 0.02)), an + Vector((0, -0.22, -0.07)))]

    def dist(p, a, b):
        ab = b - a
        t = max(0.0, min(1.0, (p - a).dot(ab) / ab.length_squared))
        return (a + ab * t - p).length
    color = {"LowerTorso": bottom, "UpperTorso": top, "Head": skin}
    for side in ("Left", "Right"):
        color.update({side + "UpperArm": sleeve, side + "LowerArm": skin, side + "Hand": skin, side + "UpperLeg": bottom,
                      side + "LowerLeg": leg, side + "Foot": shoes})
    groups = collections.defaultdict(list)

    def along(p, a, b):
        ab = b - a
        return (p - a).dot(ab) / ab.length_squared
    for f in new:
        c = f.calc_center_median()
        best = min(segs, key=lambda sg: dist(c, sg[1], sg[2]))[0]
        # 切れ目はまっすぐな面で（ぎざぎざの切れ目は、なめらかにした時にすきまになる）
        for side in ("Left", "Right"):
            if best.startswith(side) and ("Arm" in best or "Hand" in best):
                sh, el, wr = J[side + "Shoulder"], J[side + "Elbow"], J[side + "Wrist"]
                t = along(c, sh, wr)
                tel = along(el, sh, wr)
                best = side + ("UpperArm" if t < tel else ("LowerArm" if t < 1.0 else "Hand"))
            elif best.startswith(side) and ("Leg" in best or "Foot" in best):
                hip, kn, an = J[side + "Hip"], J[side + "Knee"], J[side + "Ankle"]
                t = along(c, hip, an)
                tkn = along(kn, hip, an)
                best = side + ("UpperLeg" if t < tkn else ("LowerLeg" if c.z > an.z + 0.02 else "Foot"))
        if best in ("LowerTorso", "UpperTorso"):
            best = "UpperTorso" if c.z > 1.45 else "LowerTorso"
            if c.z < 1.06 and abs(c.x) > 0.04:
                best = ("Left" if c.x > 0 else "Right") + "UpperLeg"
        groups[best].append(f)
    for part, faces in groups.items():
        B._finish(faces, part, color[part])
    for f in new:
        f[B.keep] = 1


# ---- 体と部品 ---------------------------------------------------------------------------------------------
def body(B, sp):
    skin, top, bottom = sp["skin"], sp.get("top", sp["skin"]), sp.get("bottom", "#f2efe6")
    belt, gold = sp.get("belt", "#e8b83a"), sp.get("gold", "#e8b83a")
    shoes = sp.get("shoes", skin)
    # 胴（上は服の色・下は帯とはかま）
    if SOFT:
        body_skin(B, sp)
        B.torus(Vector((0, 0, 1.43)), 0.24, 0.045, "LowerTorso", belt, rot=Matrix.Rotation(math.pi / 2, 3, "X"), seg=20)
    else:
        B.ellipsoid(Vector((0, 0, 1.7)), (0.36, 0.24, 0.38), "UpperTorso", top, seg=18, ring=12)
        B.tube(J["Neck"] + Vector((0, 0, -0.12)), J["Neck"] + Vector((0, 0, 0.12)), 0.12, 0.11, "Head", skin, seg=8)
        B.torus(Vector((0, 0, 1.43)), 0.31, 0.06, "LowerTorso", belt, rot=Matrix.Rotation(math.pi / 2, 3, "X"), seg=16)
        B.ellipsoid(Vector((0, 0, 1.25)), (0.31, 0.23, 0.24), "LowerTorso", bottom, seg=18, ring=10)
    if sp.get("necklace", True):
        B.torus(Vector((0, -0.03, 1.93)), 0.2 if SOFT else 0.24, 0.03 if SOFT else 0.035, "UpperTorso", gold, rot=Matrix.Rotation(math.pi / 2 - 0.25, 3, "X"), seg=16)
    # 足（ゆったりしたはかま＝今の神さまと同じ）
    for s, side in ((1, "Left"), (-1, "Right")):
        hip, knee, ank = J[side + "Hip"], J[side + "Knee"], J[side + "Ankle"]
        if not SOFT:
            B.tube(hip + Vector((0, 0, 0.05)), knee, 0.19, 0.17, side + "UpperLeg", bottom, seg=14)
            B.tube(knee, ank + Vector((0, 0, 0.1)), 0.17, 0.13, side + "LowerLeg", sp.get("leg", bottom), seg=14)
            B.ellipsoid(knee, (0.17, 0.17, 0.12), side + "LowerLeg", sp.get("leg", bottom), seg=12, ring=8)
            B.ellipsoid(ank + Vector((0, -0.07, -0.06)), (0.1, 0.19, 0.07), side + "Foot", shoes, seg=12, ring=8)
        if SOFT:  # 平らなサンダルの底（今の神さまと同じ）
            B.ellipsoid(ank + Vector((0, -0.1, -0.1)), (0.085, 0.17, 0.025), side + "Foot", sp.get("sole", sp.get("gold", "#e8b83a")), seg=14, ring=6)
        B.torus(ank + Vector((0, 0, 0.06)), 0.085, 0.018, side + "LowerLeg", gold, rot=Matrix.Rotation(math.pi / 2, 3, "X"), seg=14)
    # 腕
    for s, side in ((1, "Left"), (-1, "Right")):
        sh, el, wr = J[side + "Shoulder"], J[side + "Elbow"], J[side + "Wrist"]
        sleeve = sp.get("sleeve", skin)
        if not SOFT:
            B.ellipsoid(sh, (0.12, 0.12, 0.12), side + "UpperArm", sleeve, seg=12, ring=8)
            B.tube(sh, el, 0.1, 0.08, side + "UpperArm", sleeve, seg=12)
            B.tube(el, wr, 0.08, 0.06, side + "LowerArm", skin, seg=12)
            B.ellipsoid(el, (0.085, 0.085, 0.085), side + "LowerArm", skin, seg=10, ring=6)
            B.ellipsoid(wr + (wr - el).normalized() * 0.09, (0.075, 0.055, 0.1), side + "Hand", skin, seg=10, ring=8)
        if sp.get("wide_sleeve"):
            B.tube(sh, el + (el - sh) * 0.25, 0.13, 0.22, side + "UpperArm", sleeve, seg=14)
        B.torus(wr + (el - wr) * 0.15, 0.055, 0.014, side + "LowerArm", gold, rot=Matrix.Rotation(math.pi / 2, 3, "X"), seg=12)
    # 頭と髪
    B.head(sp)
    if SOFT:  # 小さな鼻と、あごの細り（なめらかにすると顔にとけこむ）
        B.ellipsoid(HEAD_C + Vector((0, -HEAD_R * 0.93, -HEAD_R * 0.2)), (0.045, 0.05, 0.075), "Head", sp["skin"], seg=10, ring=8)
    if sp.get("beard"):  # あごひげ（年をとった神さま）
        B.ellipsoid(HEAD_C + Vector((0, -HEAD_R * 0.62, -HEAD_R * 0.95)), (0.28, 0.16, 0.24), "Head", sp["beard"], seg=10, ring=6)
    hair = sp.get("hair")
    hs = sp.get("hair_style", "short")
    if hair and hs != "none":
        # 頭の上と後ろをおおう髪（前は額まで）
        g = bmesh.ops.create_uvsphere(B.bm, u_segments=20, v_segments=12, radius=1.0)
        vs = g["verts"]
        hk = (1.2, 1.14, 1.1) if SOFT else (1.13, 1.05, 1.06)  # SOFT は髪をふっくら
        m = Matrix.Translation(HEAD_C + Vector((0, 0.06, 0.05))) @ Matrix.Diagonal((HEAD_R * hk[0], HEAD_R * hk[1], HEAD_R * hk[2], 1))
        bmesh.ops.transform(B.bm, matrix=m, verts=vs)
        kill = [v for v in vs if (v.co.y < HEAD_C.y - 0.15 and v.co.z < HEAD_C.z + 0.22) or v.co.z < HEAD_C.z - (0.5 if hs == "long" else 0.2)]
        if SOFT:  # 顔の前だけあけて、横とうしろは耳の下までおおう
            kill = [v for v in vs if (v.co.y < HEAD_C.y - 0.1 and v.co.z < HEAD_C.z + 0.25 and abs(v.co.x) < HEAD_R * 0.98)
                    or (v.co.y < HEAD_C.y - 0.3 and v.co.z < HEAD_C.z + 0.25)
                    or v.co.z < HEAD_C.z - (0.75 if hs in ("long", "hime") else 0.42)]
        bmesh.ops.delete(B.bm, geom=kill, context="VERTS")
        faces = list({f for v in vs if v.is_valid for f in v.link_faces})
        B._finish(faces, "Head", hair)
        if SOFT:  # 前髪（額の上を、ゆるい弧で）
            B.ellipsoid(HEAD_C + Vector((0, -HEAD_R * 0.62, HEAD_R * 0.55)), (HEAD_R * 0.9, HEAD_R * 0.35, HEAD_R * 0.28), "Head", hair, seg=16, ring=8)
        if hs == "long":
            B.ellipsoid(HEAD_C + Vector((0, 0.38, -0.7)), (0.42, 0.16, 0.5), "UpperTorso", hair, seg=10, ring=6)
        if hs == "bun":
            B.ellipsoid(HEAD_C + Vector((0, 0.2, HEAD_R * 1.02)), (0.22, 0.22, 0.2), "Head", hair, seg=10, ring=6)
        if hs == "mizura":  # 古い日本の神さまの、耳の横で輪にした髪
            for s_ in (1, -1):
                B.torus(HEAD_C + Vector((s_ * HEAD_R * 1.12, 0.05, -0.32)), 0.13, 0.06, "Head", hair, rot=Matrix.Rotation(math.pi / 2, 3, "Z"), seg=12, sseg=6)
        if hs == "hime":  # 長いまっすぐな髪（女神）
            B.ellipsoid(HEAD_C + Vector((0, 0.36, -0.75)), (0.5, 0.18, 0.62), "UpperTorso", hair, seg=10, ring=6)
            for s_ in (1, -1):
                B.ellipsoid(HEAD_C + Vector((s_ * HEAD_R * 0.98, -0.05, -0.45)), (0.1, 0.12, 0.38), "Head", hair, seg=8, ring=6)
        if hs == "spiky":  # 火・風の神さまの、はねた髪
            for i in range(7):
                ang = math.pi * (0.15 + 0.7 * i / 6)
                base = HEAD_C + Vector((math.cos(ang) * HEAD_R * 0.8, 0.12, math.sin(ang) * HEAD_R * 0.85))
                B.tube(base, base + Vector((math.cos(ang) * 0.35, 0.05, math.sin(ang) * 0.35)), 0.13, 0.0, "Head", hair, seg=6, cap=False)
        if hs == "twin":  # 左右に結んだ髪
            for s_ in (1, -1):
                B.ellipsoid(HEAD_C + Vector((s_ * HEAD_R * 1.15, 0.15, -0.35)), (0.14, 0.14, 0.32), "Head", hair, seg=8, ring=6)
        if hs == "pony":  # うしろでひとつに結んだ髪
            B.ellipsoid(HEAD_C + Vector((0, HEAD_R * 1.05, -0.15)), (0.16, 0.16, 0.42), "Head", hair, seg=8, ring=6)
        if hs == "braid":
            for k in range(5):
                B.ellipsoid(HEAD_C + Vector((-0.45, 0.25, -0.35 - k * 0.2)), (0.09, 0.09, 0.11), "UpperTorso", hair, seg=8, ring=5)


def crown(B, sp):
    gold = sp.get("gold", "#e8b83a")
    kind = sp.get("crown")
    top = HEAD_C.z + HEAD_R * 0.8
    if kind == "tall":  # ヴィシュヌ系の高い冠
        B.tube(Vector((0, 0.03, top - 0.05)), Vector((0, 0.03, top + 0.45)), 0.4, 0.16, "Head", gold, seg=12)
        B.ellipsoid(Vector((0, 0.03, top + 0.5)), (0.1, 0.1, 0.14), "Head", gold, seg=8, ring=6)
        B.ellipsoid(Vector((0, -0.34, top + 0.1)), (0.08, 0.04, 0.1), "Head", sp.get("jewel", "#d23a3a"), seg=8, ring=6)
    elif kind == "tiara":  # 女神の冠（前に飾り）
        B.torus(Vector((0, 0.04, top - 0.02)), HEAD_R * 0.72, 0.05, "Head", gold, rot=Matrix.Rotation(math.pi / 2 - 0.2, 3, "X"), seg=18)
        for a in (-0.5, 0, 0.5):
            p = Vector((math.sin(a) * HEAD_R * 0.7, -math.cos(a) * HEAD_R * 0.62 + 0.04, top + 0.12 - abs(a) * 0.08))
            B.ellipsoid(p, (0.08, 0.04, 0.13), "Head", gold, seg=8, ring=6)
        B.ellipsoid(Vector((0, -HEAD_R * 0.66, top + 0.06)), (0.05, 0.03, 0.05), "Head", sp.get("jewel", "#d23a3a"), seg=6, ring=4)
    elif kind == "band":  # 細い輪
        B.torus(Vector((0, 0.02, HEAD_C.z + HEAD_R * 0.45)), HEAD_R * 1.02, 0.045, "Head", gold, rot=Matrix.Rotation(math.pi / 2 - 0.12, 3, "X"), seg=18)
    elif kind == "sun":  # 光のとげの冠（太陽の神）
        B.tube(Vector((0, 0.03, top - 0.05)), Vector((0, 0.03, top + 0.15)), 0.36, 0.3, "Head", gold, seg=12)
        for i in range(9):
            a = math.pi * (i / 8 - 0.5) * 1.2
            base = Vector((math.sin(a) * 0.3, 0.03 - math.cos(a) * 0.12, top + 0.12))
            B.tube(base, base + Vector((math.sin(a) * 0.15, 0, 0.32)), 0.06, 0.0, "Head", gold, seg=6, cap=False)
    elif kind == "helm":  # インドラの宝の冠（丸い山形）
        B.ellipsoid(Vector((0, 0.03, top + 0.12)), (0.42, 0.4, 0.3), "Head", gold, seg=14, ring=8)
        B.tube(Vector((0, 0.03, top + 0.38)), Vector((0, 0.03, top + 0.62)), 0.08, 0.02, "Head", gold, seg=8)
        for a in (-0.6, 0, 0.6):
            B.ellipsoid(Vector((math.sin(a) * 0.4, 0.03 - math.cos(a) * 0.38, top + 0.08)), (0.06, 0.04, 0.06), "Head", sp.get("jewel", "#3a6fd2"), seg=6, ring=4)
    if kind == "kanmuri":  # 日本の冠（黒い冠とうしろの纓）
        B.ellipsoid(Vector((0, 0.08, top + 0.14)), (0.42, 0.4, 0.2), "Head", "#1e1e24", seg=12, ring=6)
        B.tube(Vector((0, 0.16, top + 0.22)), Vector((0, 0.2, top + 0.75)), 0.15, 0.12, "Head", "#1e1e24", seg=8)
        B.box(Vector((0, 0.55, top + 0.05)), (0.14, 0.03, 0.6), "Head", "#1e1e24", rot=Matrix.Rotation(0.5, 3, "X"))
    elif kind == "hachimaki":  # 白いはちまき
        B.torus(Vector((0, 0.02, HEAD_C.z + HEAD_R * 0.42)), HEAD_R * 1.03, 0.05, "Head", sp.get("band_color", "#f7f3e8"), rot=Matrix.Rotation(math.pi / 2 - 0.1, 3, "X"), seg=18)
        B.box(Vector((0, HEAD_R + 0.08, HEAD_C.z + 0.1)), (0.08, 0.03, 0.4), "Head", sp.get("band_color", "#f7f3e8"))
    elif kind == "flower":  # 花かざり
        for a_ in (-0.6, -0.2, 0.2, 0.6):
            B.ellipsoid(HEAD_C + Vector((math.sin(a_) * HEAD_R * 0.95, -math.cos(a_) * HEAD_R * 0.5 + 0.1, HEAD_R * 0.72)), (0.1, 0.1, 0.08), "Head", sp.get("flower_color", "#f4a6c0"), seg=8, ring=5)
    elif kind == "moon":  # 三日月のかざり
        B.torus(Vector((0.18, -0.2, top + 0.15)), 0.16, 0.04, "Head", "#f6f1d0", seg=12, sseg=5, arc=0.6)
    elif kind == "star":  # 星のかざり
        B.ellipsoid(Vector((0, -0.25, top + 0.15)), (0.14, 0.05, 0.14), "Head", sp.get("star_color", "#f3e04b"), seg=8, ring=5)
    if sp.get("magatama"):  # まが玉の首かざり
        for i in range(7):
            ang = math.pi * (0.2 + 0.6 * i / 6)
            p = Vector((math.cos(ang) * 0.3, -math.sin(ang) * 0.22 - 0.05, 1.9 - math.sin(ang) * 0.12))
            B.ellipsoid(p, (0.04, 0.03, 0.05), "UpperTorso", sp["magatama"] if i % 2 == 0 else "#f7f3e8", seg=6, ring=4)
    if sp.get("earrings", True):
        for s in (1, -1):
            B.ellipsoid(HEAD_C + Vector((s * HEAD_R * 1.05, 0.02, -0.28)), (0.05, 0.05, 0.07), "Head", gold, seg=6, ring=4)


def animal(B, sp):
    kind = sp.get("animal")
    skin = sp["skin"]
    if kind == "monkey":  # ハヌマーン: 口のまわりのふくらみ・まるい耳・しっぽ
        muzzle = sp.get("muzzle", "#f1d3a8")
        B.ellipsoid(HEAD_C + Vector((0, -HEAD_R * 0.88, -0.27)), (0.24, 0.13, 0.15), "Head", muzzle, seg=12, ring=6)
        for s in (1, -1):
            B.ellipsoid(HEAD_C + Vector((s * HEAD_R * 1.08, 0.05, 0.0)), (0.08, 0.16, 0.16), "Head", skin, seg=8, ring=6)
            B.ellipsoid(HEAD_C + Vector((s * HEAD_R * 1.11, 0.03, 0.0)), (0.05, 0.1, 0.1), "Head", muzzle, seg=8, ring=6)
        pts = [Vector((0, 0.24, 1.2)), Vector((0, 0.55, 1.05)), Vector((0, 0.8, 1.2)), Vector((0, 0.85, 1.55)), Vector((0, 0.7, 1.8))]
        for a, b in zip(pts, pts[1:]):
            B.tube(a, b, 0.06, 0.055, "LowerTorso", skin, seg=6)
        B.ellipsoid(pts[-1], (0.07, 0.07, 0.07), "LowerTorso", skin, seg=6, ring=4)
    if kind == "lion":  # ナラシンハ: たてがみ（やさしい顔のまま）
        mane = sp.get("mane", "#e0a030")
        for i in range(12):
            ang = 2 * math.pi * i / 12
            p = HEAD_C + Vector((math.cos(ang) * HEAD_R * 1.02, 0.12, math.sin(ang) * HEAD_R * 0.98))
            B.ellipsoid(p, (0.2, 0.16, 0.2), "Head", mane, seg=8, ring=5)
        B.ellipsoid(HEAD_C + Vector((0, -HEAD_R * 0.88, -0.27)), (0.22, 0.12, 0.13), "Head", sp.get("muzzle", "#f6e2b8"), seg=10, ring=6)
        B.ellipsoid(HEAD_C + Vector((0, -HEAD_R * 1.0, -0.2)), (0.07, 0.05, 0.05), "Head", "#5a3a2a", seg=6, ring=4)
        for s_ in (1, -1):
            B.ellipsoid(HEAD_C + Vector((s_ * HEAD_R * 0.62, 0.05, HEAD_R * 0.82)), (0.12, 0.08, 0.12), "Head", sp["skin"], seg=8, ring=5)
    if kind == "boar":  # ヴァラーハ: はなと小さなきば・耳
        B.tube(HEAD_C + Vector((0, -HEAD_R * 0.7, -0.2)), HEAD_C + Vector((0, -HEAD_R * 1.15, -0.24)), 0.2, 0.16, "Head", sp.get("muzzle", "#e8a0a0"), seg=10)
        for s_ in (1, -1):
            B.ellipsoid(HEAD_C + Vector((s_ * 0.06, -HEAD_R * 1.16, -0.24)), (0.03, 0.02, 0.04), "Head", "#6a3a3a", seg=6, ring=4)
            B.tube(HEAD_C + Vector((s_ * 0.13, -HEAD_R * 1.05, -0.33)), HEAD_C + Vector((s_ * 0.18, -HEAD_R * 1.1, -0.18)), 0.03, 0.0, "Head", "#fbf4ea", seg=6, cap=False)
            B.ellipsoid(HEAD_C + Vector((s_ * HEAD_R * 0.8, 0.05, HEAD_R * 0.7)), (0.14, 0.06, 0.18), "Head", sp["skin"], seg=8, ring=5, rot=Matrix.Rotation(s_ * 0.5, 3, "Y"))
    if kind == "bull":  # ナンディ: まるい角と口
        B.ellipsoid(HEAD_C + Vector((0, -HEAD_R * 0.88, -0.27)), (0.26, 0.14, 0.16), "Head", sp.get("muzzle", "#f0d8c8"), seg=10, ring=6)
        for s_ in (1, -1):
            B.tube(HEAD_C + Vector((s_ * HEAD_R * 0.7, 0, HEAD_R * 0.75)), HEAD_C + Vector((s_ * HEAD_R * 1.05, 0, HEAD_R * 1.15)), 0.08, 0.03, "Head", "#f3ead2", seg=8)
            B.ellipsoid(HEAD_C + Vector((s_ * HEAD_R * 1.12, 0.05, 0.15)), (0.16, 0.06, 0.08), "Head", sp["skin"], seg=8, ring=5)
    if kind == "fish":  # マツヤ: 魚の形の冠と、背中の尾びれ
        fc = sp.get("fin", "#4bb0d8")
        B.ellipsoid(HEAD_C + Vector((0, 0.05, HEAD_R * 1.05)), (0.22, 0.45, 0.2), "Head", fc, seg=12, ring=6)
        B.tube(HEAD_C + Vector((0, 0.45, HEAD_R * 1.05)), HEAD_C + Vector((0, 0.7, HEAD_R * 1.25)), 0.12, 0.02, "Head", fc, seg=6)
        B.ellipsoid(HEAD_C + Vector((0.12, -0.25, HEAD_R * 1.12)), (0.04, 0.04, 0.04), "Head", "#1e1612", seg=6, ring=4)
        B.ellipsoid(HEAD_C + Vector((-0.12, -0.25, HEAD_R * 1.12)), (0.04, 0.04, 0.04), "Head", "#1e1612", seg=6, ring=4)
        B.box(Vector((0, 0.42, 1.0)), (0.5, 0.05, 0.3), "LowerTorso", fc, rot=Matrix.Rotation(0.3, 3, "X"))
    if kind == "tortoise":  # クールマ: 背中のこうら
        B.ellipsoid(Vector((0, 0.32, 1.62)), (0.48, 0.2, 0.5), "UpperTorso", sp.get("shell", "#6a8a3a"), seg=12, ring=8)
        for z in (1.4, 1.62, 1.84):
            B.ellipsoid(Vector((0, 0.5, z)), (0.14, 0.05, 0.08), "UpperTorso", "#9ab05a", seg=8, ring=5)
    n = sp.get("side_heads", 0)  # 顔がいくつもある神さま（小さな顔を左右に）
    for k in range(n):
        s_ = 1 if k % 2 == 0 else -1
        c = HEAD_C + Vector((s_ * HEAD_R * (1.25 + 0.4 * (k // 2)), 0.12 + 0.1 * (k // 2), -0.12 + 0.15 * (k // 2)))
        B.ellipsoid(c, (0.3, 0.3, 0.3), "Head", sp["skin"], seg=10, ring=7)
        B.ellipsoid(c + Vector((0, 0.05, 0.12)), (0.31, 0.29, 0.22), "Head", sp.get("hair") or "#2a1b14", seg=10, ring=6)
        for e in (-1, 1):
            B.ellipsoid(c + Vector((e * 0.09 - s_ * 0.06, -0.27, -0.02)), (0.035, 0.02, 0.05), "Head", "#2a1b14", seg=6, ring=4)


def extra_arms(B, sp):
    n = sp.get("arms", 2)
    if n <= 2:
        return
    skin, gold = sp["skin"], sp.get("gold", "#e8b83a")
    sleeve = sp.get("sleeve", skin)
    pairs = (n - 2) // 2
    for k in range(pairs):
        for s in (1, -1):
            sh = Vector((s * 0.36, 0.08, 1.86 - k * 0.06))
            el = Vector((s * (0.66 + k * 0.05), 0.12, 1.98 + k * 0.12))
            wr = Vector((s * (0.8 + k * 0.05), 0.08, 2.3 + k * 0.14))
            B.tube(sh, el, 0.085, 0.075, "UpperTorso", sleeve, seg=8)
            B.tube(el, wr, 0.075, 0.065, "UpperTorso", skin, seg=8)
            B.torus(wr + (el - wr) * 0.2, 0.07, 0.022, "UpperTorso", gold, rot=Matrix.Rotation(math.pi / 2, 3, "X"), seg=8)
            B.ellipsoid(wr + (wr - el).normalized() * 0.08, (0.08, 0.06, 0.09), "UpperTorso", skin, seg=8, ring=6)
            item = (sp.get("upper_items") or [None, None])[0 if s > 0 else 1]
            if item:
                hold(B, item, wr + (wr - el).normalized() * 0.18, "UpperTorso", sp)


def hold(B, item, at, part, sp):
    """持ち物（武器は作らない）"""
    if item == "lotus":
        B.ellipsoid(at, (0.13, 0.13, 0.08), part, "#f4a6c0", seg=10, ring=6)
        B.ellipsoid(at + Vector((0, 0, 0.06)), (0.06, 0.06, 0.06), part, "#ffe36e", seg=8, ring=4)
    elif item == "book":
        B.box(at, (0.16, 0.06, 0.2), part, "#b8433a")
        B.box(at + Vector((0, -0.032, 0)), (0.14, 0.01, 0.18), part, "#f6eed8")
    elif item == "pot":
        B.ellipsoid(at, (0.13, 0.13, 0.12), part, sp.get("gold", "#e8b83a"), seg=10, ring=6)
        B.tube(at + Vector((0, 0, 0.08)), at + Vector((0, 0, 0.16)), 0.06, 0.08, part, sp.get("gold", "#e8b83a"), seg=8)
    elif item == "beads":
        B.torus(at, 0.11, 0.025, part, "#c98a4a", rot=Matrix.Rotation(math.pi / 2, 3, "X"), seg=14)
    elif item == "conch":
        B.ellipsoid(at, (0.08, 0.08, 0.13), part, "#fbf4ea", seg=10, ring=6)
    elif item == "flower":
        B.ellipsoid(at, (0.09, 0.09, 0.09), part, "#ff8c3a", seg=8, ring=6)
    elif item == "mountain":  # ハヌマーンの山（薬草の山）
        B.tube(at, at + Vector((0, 0, 0.34)), 0.2, 0.03, part, "#5c9a4a", seg=8)
        B.ellipsoid(at + Vector((0.05, -0.05, 0.1)), (0.06, 0.06, 0.06), part, "#f6eed8", seg=6, ring=4)
    elif item == "cloud":  # インドラの雲
        for d in (Vector((0, 0, 0)), Vector((0.12, 0, 0.05)), Vector((-0.12, 0, 0.03)), Vector((0.04, 0, 0.12))):
            B.ellipsoid(at + d, (0.12, 0.1, 0.09), part, "#ffffff", seg=8, ring=5)
    elif item == "mirror":  # 鏡（丸い銅の鏡）
        B.disc(at, 0.15, part, "#d9c27a", seg=14, thick=0.04)
        B.disc(at + Vector((0, -0.025, 0)), 0.11, part, "#eef4f8", seg=14, thick=0.01)
    elif item == "sakaki":  # さかきの枝と紙垂
        B.tube(at - Vector((0, 0, 0.1)), at + Vector((0, 0, 0.3)), 0.02, 0.015, part, "#7a5230", seg=5)
        for d in (Vector((0.07, 0, 0.18)), Vector((-0.07, 0, 0.24)), Vector((0.05, 0, 0.3))):
            B.ellipsoid(at + d, (0.07, 0.03, 0.04), part, "#3f8a3a", seg=6, ring=4)
        B.box(at + Vector((0, -0.02, 0.08)), (0.05, 0.01, 0.12), part, "#ffffff")
    elif item == "rice":  # 稲穂
        for d in (-0.05, 0, 0.05):
            B.tube(at + Vector((d, 0, -0.1)), at + Vector((d * 2, 0, 0.25)), 0.012, 0.01, part, "#8aa040", seg=4)
            B.ellipsoid(at + Vector((d * 2.4, 0, 0.3)), (0.04, 0.04, 0.1), part, "#e8c44a", seg=6, ring=4)
    elif item == "fan":
        B.torus(at + Vector((0, 0, 0.0)), 0.14, 0.07, part, sp.get("fan_color", "#e8453a"), arc=0.5, seg=8, sseg=4)
    elif item == "rod":  # つりざお
        B.tube(at - Vector((0, 0, 0.15)), at + Vector((0.25, -0.1, 0.55)), 0.02, 0.01, part, "#8a6a3a", seg=5)
    elif item == "tai":  # たい（えびすさま）
        B.ellipsoid(at + Vector((0, -0.05, 0)), (0.22, 0.07, 0.12), part, "#e85a4a", seg=10, ring=6)
        B.tube(at + Vector((0.2, -0.05, 0)), at + Vector((0.32, -0.05, 0)), 0.1, 0.0, part, "#e85a4a", seg=4)
    elif item == "mallet":  # うちでのこづち
        B.tube(at - Vector((0, 0, 0.1)), at + Vector((0, 0, 0.15)), 0.025, 0.025, part, "#a0522d", seg=6)
        B.tube(at + Vector((-0.12, 0, 0.2)), at + Vector((0.12, 0, 0.2)), 0.08, 0.08, part, "#e8b83a", seg=10)
    elif item == "bag":  # 大きなふくろ（背中）
        B.ellipsoid(Vector((0.1, 0.42, 1.75)), (0.36, 0.26, 0.4), "UpperTorso", "#e9dcc0", seg=12, ring=8)
        B.tube(Vector((0.1, 0.42, 2.1)), Vector((0.1, 0.42, 2.25)), 0.08, 0.12, "UpperTorso", "#e9dcc0", seg=8)
    elif item == "plum":  # 梅の枝
        B.tube(at - Vector((0, 0, 0.1)), at + Vector((0.05, 0, 0.3)), 0.02, 0.012, part, "#5a3a2a", seg=5)
        for d in (Vector((0.06, 0, 0.12)), Vector((-0.05, 0, 0.2)), Vector((0.07, 0, 0.28))):
            B.ellipsoid(at + d, (0.045, 0.03, 0.045), part, "#f08ab0", seg=6, ring=4)
    elif item == "scroll":  # まきもの
        B.tube(at + Vector((-0.12, 0, 0)), at + Vector((0.12, 0, 0)), 0.05, 0.05, part, "#f6eed8", seg=8)
    elif item == "bell":  # すず
        for d in (Vector((0, 0, 0)), Vector((0.06, 0, 0.08)), Vector((-0.06, 0, 0.08)), Vector((0, 0, 0.16))):
            B.ellipsoid(at + d, (0.045, 0.045, 0.045), part, "#e8b83a", seg=6, ring=4)
        B.tube(at - Vector((0, 0, 0.1)), at - Vector((0, 0, 0.3)), 0.015, 0.015, part, "#7a5230", seg=4)
    elif item == "sun":  # 太陽の円盤
        B.disc(at + Vector((0, 0, 0.05)), 0.16, part, "#f39b2b", seg=14, thick=0.04)
        B.disc(at + Vector((0, -0.03, 0.05)), 0.1, part, "#f3e04b", seg=14, thick=0.01)
    elif item == "moon":
        B.torus(at, 0.13, 0.04, part, "#f6f1d0", seg=12, sseg=5, arc=0.6)
    elif item == "fire":  # 炎（手の上の小さな火）
        B.tube(at, at + Vector((0, 0, 0.3)), 0.11, 0.0, part, "#f37a2b", seg=8, cap=False)
        B.tube(at + Vector((0, -0.02, 0)), at + Vector((0, -0.02, 0.2)), 0.07, 0.0, part, "#f3e04b", seg=8, cap=False)
    elif item == "drum":  # でんでん太鼓のような小さな太鼓
        B.tube(at + Vector((-0.08, 0, 0)), at + Vector((0.08, 0, 0)), 0.1, 0.06, part, "#c8743a", seg=10)
    elif item == "feather":  # クジャクのはね
        B.tube(at - Vector((0, 0, 0.1)), at + Vector((0, 0, 0.3)), 0.015, 0.01, part, "#3a8a5a", seg=4)
        B.ellipsoid(at + Vector((0, 0, 0.32)), (0.06, 0.02, 0.09), part, "#2a7ac8", seg=6, ring=4)
    elif item == "sugarcane":
        B.tube(at - Vector((0, 0, 0.3)), at + Vector((0, 0, 0.45)), 0.03, 0.03, part, "#7ab04a", seg=6)
    elif item == "hammer":  # 大工の木づち（道具）
        B.tube(at - Vector((0, 0, 0.1)), at + Vector((0, 0, 0.2)), 0.025, 0.025, part, "#a0522d", seg=6)
        B.box(at + Vector((0, 0, 0.24)), (0.2, 0.09, 0.09), part, "#8a6a4a")
    elif item == "jewel":  # 宝の玉
        B.ellipsoid(at + Vector((0, 0, 0.05)), (0.1, 0.1, 0.12), part, sp.get("jewel", "#4bc0e0"), seg=10, ring=6)
    elif item == "coin":  # 宝のふくろ（クベーラ）
        B.ellipsoid(at, (0.14, 0.12, 0.13), part, "#c84a3a", seg=10, ring=6)
        B.ellipsoid(at + Vector((0, 0, 0.12)), (0.05, 0.05, 0.05), part, "#e8b83a", seg=6, ring=4)
    elif item == "magatama":
        B.ellipsoid(at, (0.07, 0.05, 0.1), part, sp.get("jewel", "#3aa06a"), seg=8, ring=5)
    elif item == "rainbow":
        cols = ["#e8453a", "#f39b2b", "#f3e04b", "#4bbf5a", "#4b8be0"]
        for i, c in enumerate(cols):
            B.torus(at + Vector((0, 0, 0)), 0.3 - i * 0.04, 0.02, part, c, rot=None, arc=0.5, seg=12, sseg=4)


def veena(B, sp):
    """サラスヴァティーの楽器ヴィーナ（体の前にななめに持つ）"""
    wood = "#a0522d"
    a = Vector((0.45, -0.3, 1.05))
    b = Vector((-0.5, -0.3, 2.05))
    B.tube(a, b, 0.05, 0.04, "UpperTorso", wood, seg=8)
    B.ellipsoid(a + (b - a) * 0.08, (0.2, 0.17, 0.2), "UpperTorso", "#c8743a", seg=10, ring=6)
    B.ellipsoid(a + (b - a) * 0.82, (0.13, 0.12, 0.13), "UpperTorso", "#c8743a", seg=8, ring=6)
    B.ellipsoid(b, (0.05, 0.05, 0.07), "UpperTorso", sp.get("gold", "#e8b83a"), seg=6, ring=4)


def clothes(B, sp):
    if sp.get("sash"):
        a = Vector((0.36, -0.2, 2.0))
        b = Vector((-0.3, -0.27, 1.45))
        B.tube(a, b, 0.06, 0.06, "UpperTorso", sp["sash"], seg=6)
        B.tube(Vector((0.36, 0.2, 2.0)), Vector((-0.3, 0.27, 1.45)), 0.06, 0.06, "UpperTorso", sp["sash"], seg=6)
    if sp.get("skirt"):  # 女神の長いすそ（腰から下へ広がる）
        B.tube(Vector((0, 0, 1.4)), Vector((0, 0, 0.35)), 0.34, 0.5, "LowerTorso", sp["skirt"], seg=14)
        B.torus(Vector((0, 0, 0.36)), 0.5, 0.035, "LowerTorso", sp.get("gold", "#e8b83a"), rot=Matrix.Rotation(math.pi / 2, 3, "X"), seg=18)
    if sp.get("cape"):  # 背中の布（スカーフ）
        B.box(Vector((0, 0.3, 1.55)), (0.62, 0.05, 0.75), "UpperTorso", sp["cape"], rot=Matrix.Rotation(-0.12, 3, "X"))


# ---- 背中の大きな飾り（back）: 遠くからでも形でだれか分かるように。武器は作らない ----
def back(B, sp):
    kind = sp.get("back")
    if not kind:
        return
    col = sp.get("back_color", sp.get("gold", "#e8b83a"))
    col2 = sp.get("back_color2", "#ffffff")
    P = "UpperTorso"
    Y = 0.42  # 背中のうしろ
    if kind == "sun":  # 光の輪と光線
        c = Vector((0, Y, 2.45))
        B.torus(c, 0.95, 0.055, P, col, seg=36, sseg=8)
        for i in range(16):
            a = 2 * math.pi * i / 16
            d = Vector((math.cos(a), 0, math.sin(a)))
            B.tube(c + d * 1.0, c + d * (1.32 if i % 2 == 0 else 1.18), 0.07, 0.0, P, col if i % 2 == 0 else col2, seg=8, cap=False)
    elif kind == "moon":  # 大きな三日月
        B.torus(Vector((0, Y, 2.55)), 0.85, 0.13, P, col, rot=Matrix.Rotation(-0.6, 3, "Y"), seg=24, sseg=10, arc=0.55)
        for i in range(5):
            a = 2 * math.pi * i / 5 + 0.3
            B.ellipsoid(Vector((math.cos(a) * 1.15, Y + 0.02, 2.55 + math.sin(a) * 1.15)), (0.06, 0.03, 0.06), P, col2, seg=8, ring=6)
    elif kind == "flames":  # ほのおの輪
        for i in range(11):
            a = math.pi * (0.05 + 0.9 * i / 10)
            base = Vector((math.cos(a) * 0.75, Y, 1.9 + math.sin(a) * 0.75))
            tip = base + Vector((math.cos(a) * 0.45, 0.05, math.sin(a) * 0.45 + 0.25))
            B.tube(base, tip, 0.17, 0.0, P, (col, col2, "#f3e04b")[i % 3], seg=10, cap=False)
            B.ellipsoid(base, (0.17, 0.12, 0.17), P, (col, col2, "#f3e04b")[i % 3], seg=10, ring=6)
    elif kind == "wings":  # 羽（鳥・風の神さま）
        for s in (1, -1):
            root = Vector((s * 0.12, 0.25, 1.85))
            for i in range(5):
                a = 0.25 + i * 0.28
                d = Vector((s * math.cos(a), 0.12, math.sin(a) * 0.9 - 0.15)).normalized()
                L = 0.95 - i * 0.1
                B.ellipsoid(root + d * L * 0.55, (0.11, 0.04, L * 0.55), P, col if i % 2 == 0 else col2,
                            rot=Vector((0, 0, 1)).rotation_difference(d).to_matrix(), seg=10, ring=8)
    elif kind == "peacock":  # くじゃくの羽の扇
        root = Vector((0, 0.3, 1.35))
        for i in range(11):
            a = math.pi * (0.1 + 0.8 * i / 10)
            d = Vector((math.cos(a), 0.15, math.sin(a))).normalized()
            L = 1.25 if i % 2 == 0 else 1.05
            rot = Vector((0, 0, 1)).rotation_difference(d).to_matrix()
            B.ellipsoid(root + d * L * 0.5, (0.09, 0.025, L * 0.5), P, col, rot=rot, seg=8, ring=8)
            B.ellipsoid(root + d * L * 0.9 + Vector((0, 0.02, 0)), (0.11, 0.03, 0.12), P, col2, rot=rot, seg=10, ring=6)
            B.ellipsoid(root + d * L * 0.9 + Vector((0, 0.04, 0)), (0.05, 0.02, 0.055), P, "#1a2a7a", rot=rot, seg=8, ring=6)
    elif kind == "drums":  # たいこの輪（かみなりの神さま）
        c = Vector((0, Y, 2.3))
        B.torus(c, 1.0, 0.05, P, col, seg=36, sseg=8)
        for i in range(8):
            a = 2 * math.pi * i / 8 + math.pi / 8
            q = c + Vector((math.cos(a), 0, math.sin(a))) * 1.0
            B.tube(q - Vector((0, 0.08, 0)), q + Vector((0, 0.08, 0)), 0.16, 0.16, P, col2, seg=14)
            B.disc(q + Vector((0, -0.085, 0)), 0.1, P, col, normal=Vector((0, -1, 0)), seg=12, thick=0.01)
    elif kind == "ribbons":  # 天の羽衣（頭の上をまわる帯）
        B.torus(Vector((0, 0.2, 2.15)), 0.85, 0.045, P, col, rot=Matrix.Rotation(-0.25, 3, "X") @ Matrix.Rotation(-math.pi / 2, 3, "Y"), seg=24, sseg=6, arc=0.55)
        for s in (1, -1):
            a = Vector((s * 0.84, 0.25, 2.05))
            m_ = Vector((s * 1.05, 0.15, 1.45))
            e = Vector((s * 0.9, 0.05, 0.85))
            B.tube(a, m_, 0.05, 0.06, P, col, seg=8)
            B.tube(m_, e, 0.06, 0.08, P, col2, seg=8)
    elif kind == "clouds":  # 雲（足もとと背中）
        for i, (x, y, z, r) in enumerate(((0.6, 0.3, 1.2, 0.28), (-0.6, 0.3, 1.25, 0.3), (0.85, 0.35, 1.6, 0.22),
                                          (-0.85, 0.35, 1.65, 0.24), (0.3, 0.45, 1.0, 0.26), (-0.3, 0.45, 0.95, 0.25))):
            B.ellipsoid(Vector((x, y, z)), (r * 1.3, r, r), P, col if i % 2 == 0 else col2, seg=12, ring=8)
    elif kind == "tree":  # 木（木の神さま）
        B.tube(Vector((0, Y, 1.2)), Vector((0, Y, 2.5)), 0.12, 0.07, P, "#6a4a2a", seg=10)
        for (x, z, r) in ((0, 3.05, 0.45), (0.5, 2.75, 0.38), (-0.5, 2.75, 0.38), (0.3, 3.3, 0.3), (-0.35, 3.3, 0.3)):
            B.ellipsoid(Vector((x, Y + 0.05, z)), (r, r * 0.7, r * 0.85), P, col, seg=14, ring=8)
    elif kind == "petals":  # 花びらの輪（花の神さま）
        c = Vector((0, Y, 2.5))
        for i in range(14):
            a = 2 * math.pi * i / 14
            d = Vector((math.cos(a), 0, math.sin(a)))
            B.ellipsoid(c + d * 0.98, (0.13, 0.03, 0.09), P, col if i % 2 == 0 else col2,
                        rot=Matrix.Rotation(-a, 3, "Y"), seg=10, ring=6)
    elif kind == "waves":  # 波（海の神さま）
        for i, (r_, z) in enumerate(((1.0, 1.25), (0.8, 1.55), (0.6, 1.85))):
            B.torus(Vector((0, Y + i * 0.05, z)), r_, 0.09, P, col if i % 2 == 0 else col2, rot=Matrix.Rotation(-math.pi / 2, 3, "Y"), seg=24, sseg=8, arc=0.5)
            for s in (1, -1):
                B.ellipsoid(Vector((s * r_, Y + i * 0.05, z + 0.08)), (0.13, 0.1, 0.13), P, "#ffffff", seg=10, ring=6)
    elif kind == "stars":  # 星の輪（空の神さま）
        c = Vector((0, Y, 2.45))
        for i in range(10):
            a = 2 * math.pi * i / 10
            q = c + Vector((math.cos(a), 0, math.sin(a))) * 1.05
            B.ellipsoid(q, (0.12, 0.04, 0.12), P, col if i % 2 == 0 else col2, rot=Matrix.Rotation(math.pi / 4, 3, "Y"), seg=4, ring=4)
    elif kind == "lotus":  # 大きなはすの花
        c = Vector((0, Y, 2.35))
        for i in range(12):
            a = 2 * math.pi * i / 12
            d = Vector((math.cos(a), 0, math.sin(a)))
            B.ellipsoid(c + d * 0.7, (0.14, 0.03, 0.45), P, col if i % 2 == 0 else col2,
                        rot=Matrix.Rotation(-a + math.pi / 2, 3, "Y"), seg=10, ring=8)
    elif kind == "rainbow":  # にじ
        for i, cc in enumerate(("#e84a4a", "#f39b2b", "#f3e04b", "#4ab04a", "#3a8ad8", "#8a4ab0")):
            B.torus(Vector((0, Y + 0.02 * i, 1.9)), 1.25 - i * 0.09, 0.045, P, cc, rot=Matrix.Rotation(-math.pi / 2, 3, "Y"), seg=28, sseg=6, arc=0.5)
    elif kind == "mountain":  # 山（山の神さま）
        B.tube(Vector((0, Y + 0.1, 1.0)), Vector((0, Y + 0.1, 3.0)), 0.9, 0.0, P, col, seg=7, cap=True)
        B.tube(Vector((0, Y + 0.08, 2.55)), Vector((0, Y + 0.08, 3.02)), 0.24, 0.0, P, "#ffffff", seg=7, cap=True)


# ---- 顔と体のしるし（signs）----
def signs(B, sp):
    if sp.get("nose") == "long":  # 長い鼻（サルタヒコ）
        B.tube(HEAD_C + Vector((0, -HEAD_R * 0.9, -HEAD_R * 0.15)), HEAD_C + Vector((0, -HEAD_R * 1.55, -HEAD_R * 0.1)), 0.09, 0.06,
               "Head", sp["skin"], seg=12)
    if sp.get("mustache"):
        for s in (1, -1):
            B.ellipsoid(HEAD_C + Vector((s * 0.12, -HEAD_R * 0.9, -HEAD_R * 0.38)), (0.13, 0.04, 0.045), "Head", sp["mustache"],
                        rot=Matrix.Rotation(s * 0.35, 3, "Y"), seg=10, ring=6)
    if sp.get("brows_big"):  # こい太いまゆ（力の神さま）
        for s in (1, -1):
            B.ellipsoid(HEAD_C + Vector((s * 0.2, -HEAD_R * 0.9, HEAD_R * 0.3)), (0.13, 0.04, 0.035), "Head", sp["brows_big"],
                        rot=Matrix.Rotation(-s * 0.2, 3, "Y"), seg=8, ring=6)
    if sp.get("armor"):  # かたと胸のよろい（いくさの守りの神さま。武器は持たない）
        a = sp["armor"]
        for s in (1, -1):
            B.ellipsoid(Vector((s * 0.42, 0, 1.98)), (0.22, 0.2, 0.1), "UpperTorso", a, rot=Matrix.Rotation(s * 0.45, 3, "Y"), seg=14, ring=8)
        B.ellipsoid(Vector((0, -0.14, 1.72)), (0.3, 0.12, 0.25), "UpperTorso", a, seg=16, ring=10)
    if sp.get("hat") == "kasa":  # すげがさ（旅の神さま）
        top = HEAD_C.z + HEAD_R
        B.tube(Vector((0, 0, top - 0.15)), Vector((0, 0, top + 0.3)), 1.0, 0.04, "Head", sp.get("hat_color", "#c8a860"), seg=20)
    elif sp.get("hat") == "eboshi":  # えぼし（高い黒いぼうし）
        top = HEAD_C.z + HEAD_R
        B.tube(Vector((0, 0.05, top - 0.25)), Vector((0, 0.12, top + 0.55)), 0.42, 0.25, "Head", "#1e1e24", seg=14)
    if sp.get("scarf"):  # 首の長い布（風になびく）
        B.torus(Vector((0, 0, 2.02)), 0.17, 0.06, "UpperTorso", sp["scarf"], rot=Matrix.Rotation(math.pi / 2, 3, "X"), seg=16)
        B.tube(Vector((0.1, 0.15, 2.0)), Vector((0.55, 0.55, 1.75)), 0.07, 0.05, "UpperTorso", sp["scarf"], seg=8)
        B.tube(Vector((0.55, 0.55, 1.75)), Vector((0.95, 0.75, 1.85)), 0.05, 0.03, "UpperTorso", sp["scarf"], seg=8)
    if sp.get("ears") == "big":
        for s in (1, -1):
            B.ellipsoid(HEAD_C + Vector((s * HEAD_R * 1.15, 0.05, 0.05)), (0.08, 0.2, 0.3), "Head", sp["skin"], seg=12, ring=8)
    if sp.get("aura"):  # 体のまわりの光のつぶ
        for i in range(10):
            a = 2 * math.pi * i / 10
            B.ellipsoid(Vector((math.cos(a) * 0.95, 0.1 + math.sin(a) * 0.3, 1.0 + (i % 5) * 0.35)), (0.06, 0.06, 0.06), "UpperTorso",
                        sp["aura"], seg=8, ring=6)


# ---- 体つきを今の 10 体に近づける: 腰から下を LEG_K 倍に長く、首から上を HEAD_K 倍に小さく（頭がやや大きい二頭身半→三頭身）----
LEG_K = float(SPECS.get("_leg_k", 1.55))
HEAD_K = float(SPECS.get("_head_k", 0.5))
WAIST_Z = 1.45
NECK_Z = 2.02


SHAPE = {"leg": LEG_K, "head": HEAD_K}  # build() が神さまごとに入れかえる（_leg_k / _head_k の上書き: leg_k・head_k）


def reshape(p):
    lk, hk = SHAPE["leg"], SHAPE["head"]
    p = Vector(p)
    if p.z < WAIST_Z:
        p.z = p.z * lk
    else:
        p.z = p.z + WAIST_Z * (lk - 1)
    nz = NECK_Z + WAIST_Z * (lk - 1)
    if p.z > nz:
        q = p - Vector((0, 0, nz))
        p = Vector((0, 0, nz)) + q * hk
    return p


# ---- なめらかにする（SOFT）: 部品ごとに形を 1 つにとかし（ボクセル）、なでて、三角形をへらし、
#      元の形の色（顔の目・口も）と、すきまのかげ（AO）を新しい 1 枚の画像に焼きこむ。角ばり・つなぎ目のすじが消える ----
def soften(gid, src_me, src_mat):
    import numpy as np
    sc = bpy.context.scene
    src = bpy.data.objects.new("src", src_me)
    sc.collection.objects.link(src)
    attr = src_me.attributes["part"]
    parts = collections.defaultdict(list)
    for i in range(len(src_me.polygons)):
        parts[attr.data[i].value].append(i)
    lows, areas = [], []
    for pi, faces in sorted(parts.items()):
        bm = bmesh.new(); bm.from_mesh(src_me); bm.faces.ensure_lookup_table()
        keep = set(faces)
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.index not in keep], context="FACES")
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        me = bpy.data.meshes.new("p%d" % pi); bm.to_mesh(me); bm.free()
        o = bpy.data.objects.new("p%d" % pi, me); sc.collection.objects.link(o)
        bpy.context.view_layer.objects.active = o
        # つながった体（keep = 1）は切れ目どうしがぴったり合うので、とかさずに残す（とかすと切れ目にすきまができる）
        kp = me.attributes.get("keep")
        body_me = None
        if kp and any(kp.data[i].value for i in range(len(me.polygons))):
            bmk = bmesh.new(); bmk.from_mesh(me); bmk.faces.ensure_lookup_table()
            lay = bmk.faces.layers.int.get("keep")
            bmesh.ops.delete(bmk, geom=[f for f in bmk.faces if not f[lay]], context="FACES")
            body_me = bpy.data.meshes.new("k%d" % pi); bmk.to_mesh(body_me); bmk.free()
            bmo = bmesh.new(); bmo.from_mesh(me); lay = bmo.faces.layers.int.get("keep")
            bmesh.ops.delete(bmo, geom=[f for f in bmo.faces if f[lay]], context="FACES")
            bmesh.ops.delete(bmo, geom=[v for v in bmo.verts if not v.link_faces], context="VERTS")
            bmo.to_mesh(me); bmo.free()
        if len(me.polygons) == 0:
            bpy.data.objects.remove(o)
            o = bpy.data.objects.new("p%d" % pi, body_me); sc.collection.objects.link(o)
            areas.append(sum(pp.area for pp in o.data.polygons)); lows.append((pi, o))
            continue
        m = o.modifiers.new("sol", "SOLIDIFY"); m.thickness = VOX * 2.2; m.offset = -1.0  # 開いた面（髪のかぶりなど）にも厚み
        m = o.modifiers.new("rem", "REMESH"); m.mode = "VOXEL"; m.voxel_size = VOX; m.adaptivity = 0.0
        m = o.modifiers.new("smo", "SMOOTH"); m.factor = 0.7; m.iterations = 10
        for n in ("sol", "rem", "smo"):
            bpy.ops.object.modifier_apply(modifier=n)
        if body_me:
            ko = bpy.data.objects.new("k%d" % pi, body_me); sc.collection.objects.link(ko)
            bpy.ops.object.select_all(action="DESELECT"); ko.select_set(True); o.select_set(True)
            bpy.context.view_layer.objects.active = o
            bpy.ops.object.join()
        areas.append(sum(pp.area for pp in o.data.polygons))
        lows.append((pi, o))
    total = SPECS.get("_max_tris", 4000) * 0.94
    asum = sum(areas)
    for (pi, o), a in zip(lows, areas):
        bpy.context.view_layer.objects.active = o
        want = max(70, total * a / asum)
        tris = sum(len(pp.vertices) - 2 for pp in o.data.polygons)
        if tris > want:
            d = o.modifiers.new("dec", "DECIMATE"); d.ratio = want / tris
            bpy.ops.object.modifier_apply(modifier="dec")
        bm = bmesh.new(); bm.from_mesh(o.data)
        bmesh.ops.triangulate(bm, faces=bm.faces)
        bm.to_mesh(o.data); bm.free()
        at = o.data.attributes.get("part") or o.data.attributes.new("part", "INT", "FACE")
        for i in range(len(o.data.polygons)):
            at.data[i].value = pi
        for pp in o.data.polygons:
            pp.use_smooth = True
    # 1 つにまとめて UV を開く
    bpy.ops.object.select_all(action="DESELECT")
    for _, o in lows:
        o.select_set(True)
    bpy.context.view_layer.objects.active = lows[0][1]
    bpy.ops.object.join()
    low = lows[0][1]; low.name = "low"
    for uvl in list(low.data.uv_layers):
        low.data.uv_layers.remove(uvl)
    low.data.uv_layers.new(name="UVMap")
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.012)
    bpy.ops.uv.pack_islands(margin=0.006)
    bpy.ops.object.mode_set(mode="OBJECT")
    # 焼きこみ
    sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 24
    imgs = {}
    for kind in ("DIFFUSE", "AO"):
        img = bpy.data.images.new(gid + "_" + kind, BAKE, BAKE, alpha=False)
        imgs[kind] = img
    mat = bpy.data.materials.new(gid + "_soft"); mat.use_nodes = True
    nt = mat.node_tree
    tex = nt.nodes.new("ShaderNodeTexImage")
    nt.links.new(tex.outputs[0], nt.nodes["Principled BSDF"].inputs[0])
    nt.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.8
    low.data.materials.clear(); low.data.materials.append(mat)
    nt.nodes.active = tex
    bk = sc.render.bake
    # 色: 元の形 → なめらかな形
    tex.image = imgs["DIFFUSE"]
    bpy.ops.object.select_all(action="DESELECT")
    src.select_set(True); low.select_set(True); bpy.context.view_layer.objects.active = low
    bk.use_selected_to_active = True; bk.cage_extrusion = VOX * 4; bk.max_ray_distance = VOX * 12
    bk.use_pass_direct = False; bk.use_pass_indirect = False; bk.use_pass_color = True; bk.margin = 6
    bpy.ops.object.bake(type="DIFFUSE")
    # かげ: なめらかな形だけで
    tex.image = imgs["AO"]
    src.hide_render = True
    bpy.ops.object.select_all(action="DESELECT"); low.select_set(True)
    bk.use_selected_to_active = False
    sc.world = sc.world or bpy.data.worlds.new("W")
    bpy.ops.object.bake(type="AO")
    dif = np.array(imgs["DIFFUSE"].pixels[:]).reshape(-1, 4)
    ao = np.array(imgs["AO"].pixels[:]).reshape(-1, 4)[:, :1]
    out = dif.copy()
    out[:, :3] = np.clip(dif[:, :3] * (0.5 + 0.5 * ao), 0, 1)
    final = bpy.data.images.new(gid + "_%d" % BAKE, BAKE, BAKE, alpha=False)
    final.pixels = out.ravel().tolist()
    tex.image = final
    bpy.data.objects.remove(src)
    me = low.data
    bpy.data.objects.remove(low)
    return me, final, mat


# ---- 書き出し（make_god_r15.py と同じ骨・部品・向き）---------------------------------------------------------
def build(gid, sp):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    SHAPE["leg"] = float(sp.get("leg_k", {"child": 1.15, "stout": 1.35, "elder": 1.4}.get(sp.get("build"), LEG_K)))
    SHAPE["head"] = float(sp.get("head_k", {"child": 0.62, "stout": 0.54}.get(sp.get("build"), HEAD_K)))
    atlas = Atlas()
    atlas.face(sp)
    B = Builder(atlas)
    body(B, sp)
    clothes(B, sp)
    crown(B, sp)
    animal(B, sp)
    extra_arms(B, sp)
    for side, key in (("Left", "left_item"), ("Right", "right_item")):
        if sp.get(key):
            wr, el = J[side + "Wrist"], J[side + "Elbow"]
            hold(B, sp[key], wr + (wr - el).normalized() * 0.2 + Vector((0, -0.08, 0)), side + "Hand", sp)
    if sp.get("veena"):
        veena(B, sp)
    back(B, sp)
    signs(B, sp)
    if sp.get("halo"):
        B.torus(HEAD_C + Vector((0, 0.5, 0.15)), HEAD_R * 1.4, 0.05, "Head", sp.get("halo_color", sp.get("gold", "#e8b83a")), seg=28)
    me = bpy.data.meshes.new(gid)
    for v in B.bm.verts:
        v.co = reshape(v.co)
    bmesh.ops.recalc_face_normals(B.bm, faces=B.bm.faces)
    B.bm.to_mesh(me)
    tris = sum(len(p.vertices) - 2 for p in me.polygons)
    MAXT = SPECS.get("_max_tris", 4000)  # 今の 10 体と同じ 4,000 三角形まで
    if SOFT:
        img0 = atlas.image(gid + "_atlas")
        mat0 = bpy.data.materials.new(gid + "_atlas"); mat0.use_nodes = True
        t0 = mat0.node_tree.nodes.new("ShaderNodeTexImage"); t0.image = img0
        mat0.node_tree.links.new(t0.outputs[0], mat0.node_tree.nodes["Principled BSDF"].inputs[0])
        me.materials.append(mat0)
        me, img, mat = soften(gid, me, mat0)
        tris = sum(len(p.vertices) - 2 for p in me.polygons)
    elif tris > MAXT:
        tmp = bpy.data.objects.new("tmp", me)
        bpy.context.scene.collection.objects.link(tmp)
        bpy.context.view_layer.objects.active = tmp
        d = tmp.modifiers.new("dec", "DECIMATE"); d.ratio = MAXT / tris * 0.98
        bpy.ops.object.modifier_apply(modifier="dec")
        bpy.data.objects.remove(tmp)
        tris = sum(len(p.vertices) - 2 for p in me.polygons)
    attr = me.attributes["part"]
    fpart = {i: R15[attr.data[i].value] for i in range(len(me.polygons))}
    if not SOFT:
        img = atlas.image(gid + "_512")
        mat = bpy.data.materials.new(gid)
        mat.use_nodes = True
        nt = mat.node_tree
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = img
        nt.links.new(tex.outputs[0], nt.nodes["Principled BSDF"].inputs[0])
        nt.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.85
        me.materials.append(mat)
    # 高さをそろえる
    # 高さは「頭のてっぺん」でそろえる（冠や背中の飾りは上へはみ出してよい）。height で神さまごとに大きさを変える
    S = float(sp.get("height", HEIGHT)) / reshape(HEAD_C + Vector((0, 0, HEAD_R))).z
    X = Matrix.Scale(S, 4)
    me.transform(X)
    joints = {k: X @ reshape(v) for k, v in J.items()}
    # 骨
    JP = {"LowerTorso": "Root", "UpperTorso": "Waist", "Head": "Neck", "LeftUpperArm": "LeftShoulder", "LeftLowerArm": "LeftElbow",
          "LeftHand": "LeftWrist", "RightUpperArm": "RightShoulder", "RightLowerArm": "RightElbow", "RightHand": "RightWrist",
          "LeftUpperLeg": "LeftHip", "LeftLowerLeg": "LeftKnee", "LeftFoot": "LeftAnkle", "RightUpperLeg": "RightHip",
          "RightLowerLeg": "RightKnee", "RightFoot": "RightAnkle"}
    PARENT = {"LowerTorso": "HumanoidRootNode", "UpperTorso": "LowerTorso", "Head": "UpperTorso", "LeftUpperArm": "UpperTorso",
              "LeftLowerArm": "LeftUpperArm", "LeftHand": "LeftLowerArm", "RightUpperArm": "UpperTorso", "RightLowerArm": "RightUpperArm",
              "RightHand": "RightLowerArm", "LeftUpperLeg": "LowerTorso", "LeftLowerLeg": "LeftUpperLeg", "LeftFoot": "LeftLowerLeg",
              "RightUpperLeg": "LowerTorso", "RightLowerLeg": "RightUpperLeg", "RightFoot": "RightLowerLeg"}
    ad = bpy.data.armatures.new("Rig")
    ao = bpy.data.objects.new("Rig", ad)
    bpy.context.scene.collection.objects.link(ao)
    bpy.context.view_layer.objects.active = ao
    bpy.ops.object.mode_set(mode="EDIT")
    eb = {}
    r = ad.edit_bones.new("Root"); r.head = (0, 0, 0); r.tail = (0, 0, 0.3); eb["Root"] = r
    hr = ad.edit_bones.new("HumanoidRootNode"); hr.head = joints["Root"]; hr.tail = joints["Root"] + Vector((0, 0, 0.3)); hr.parent = r
    eb["HumanoidRootNode"] = hr
    for n in R15:
        b = ad.edit_bones.new(n); b.head = joints[JP[n]]; b.tail = joints[JP[n]] + Vector((0, 0, 0.3)); eb[n] = b
    for n in R15:
        eb[n].parent = eb[PARENT[n]]
    bpy.ops.object.mode_set(mode="OBJECT")
    objs = []
    base = bpy.data.objects.new("base", me)
    bpy.context.scene.collection.objects.link(base)
    for pn in R15:
        o = base.copy(); o.data = me.copy(); o.name = pn; o.data.name = pn
        bpy.context.scene.collection.objects.link(o)
        bm = bmesh.new(); bm.from_mesh(o.data); bm.faces.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if fpart[f.index] != pn], context="FACES")
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        bm.to_mesh(o.data); bm.free()
        if len(o.data.polygons) == 0:
            raise SystemExit("面のない部品: " + pn)
        vg = o.vertex_groups.new(name=pn)
        vg.add([v.index for v in o.data.vertices], 1.0, "REPLACE")
        o.parent = ao
        md = o.modifiers.new("Armature", "ARMATURE"); md.object = ao
        objs.append(o)
    bpy.data.objects.remove(base)
    os.makedirs(OUT, exist_ok=True)
    img.filepath_raw = os.path.join(OUT, gid + ("_%d.png" % BAKE if SOFT else "_512.png")); img.file_format = "PNG"; img.save()
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    ao.select_set(True)
    bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, gid + "_r15_skin.fbx"), use_selection=True, path_mode="STRIP",
                             embed_textures=False, bake_anim=False, add_leaf_bones=False, axis_forward="-Z", axis_up="Y",
                             apply_scale_options="FBX_SCALE_ALL", object_types={"MESH", "ARMATURE"}, use_armature_deform_only=True,
                             armature_nodetype="NULL", primary_bone_axis="Y", secondary_bone_axis="X")
    centers = {}
    for o in objs:
        bbw = [o.matrix_world @ Vector(c) for c in o.bound_box]
        centers[o.name] = [(min(v[i] for v in bbw) + max(v[i] for v in bbw)) / 2 for i in range(3)]
    json.dump({"joints": {k: list(v) for k, v in joints.items()}, "centers": centers, "tris": tris},
              open(os.path.join(OUT, gid + "_r15_skin.json"), "w"), indent=1)
    print("BUILT", gid, "tris", tris)
    return tris


def render(gid, views=("front",)):
    """見本の絵（Cycles・CPU）。front = 正面・side = ななめ"""
    sc = bpy.context.scene
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
    zs = [(o.matrix_world @ Vector(c)).z for o in sc.objects if o.type == "MESH" for c in o.bound_box]
    xs = [abs((o.matrix_world @ Vector(c)).x) for o in sc.objects if o.type == "MESH" for c in o.bound_box]
    ztop = max(zs) if zs else HEIGHT
    cam.data.type = "ORTHO"; cam.data.ortho_scale = max(8.6, ztop * 1.06, max(xs or [1]) * 2.2 * 4 / 3)  # みんな同じ縮尺（大きさのちがいが分かる）
    for r, e in (((0.9, 0, 0.3), 3.5), ((0.6, 0, -2.4), 1.5)):
        l = bpy.data.objects.new("L", bpy.data.lights.new("L", "SUN")); l.data.energy = e; l.rotation_euler = r
        sc.collection.objects.link(l)
    sc.world = bpy.data.worlds.new("W"); sc.world.color = (0.55, 0.55, 0.6)
    sc.render.engine = "CYCLES"; sc.cycles.samples = 12; sc.cycles.device = "CPU"
    sc.render.resolution_x = 420; sc.render.resolution_y = 560
    full = cam.data.ortho_scale
    for v in views:
        ang = {"front": 0.0, "side": 0.6, "back": math.pi, "face": 0.25}[v]
        cam.data.ortho_scale = full
        c = Vector((0, 0, cam.data.ortho_scale * 0.5 - 0.15))
        if v == "face":  # 顔のアップ（頭のあたり）
            hz = [(o.matrix_world @ Vector(cc)).z for o in sc.objects if o.type == "MESH" and o.name == "Head" for cc in o.bound_box]
            cam.data.ortho_scale = 2.6
            c = Vector((0, 0, (min(hz) + 1.0) if hz else HEIGHT * 0.85))
        d = Vector((math.sin(ang), -math.cos(ang), 0))
        cam.location = c + d * HEIGHT * 3
        cam.rotation_euler = (math.pi / 2, 0, ang)
        sc.render.filepath = os.path.join(OUT, gid + "_" + v + ".png")
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    for gid in IDS:
        build(gid, SPECS[gid])
        render(gid, tuple(os.environ.get("GOD_VIEWS", "front").split(",")))
