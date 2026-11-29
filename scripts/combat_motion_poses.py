"""P1-MOTION-005: パンチ・キック・構えの動きを、手・足・腰の「行き先」から計算して作る。

使い方（リポジトリの直下で）:
    python scripts/combat_motion_poses.py
    → src/client/CombatMotionStrikes.luau を書き直す（手で書きかえない。動きを変えるときは、このファイルの数字を変える）
    そのあと python scripts/gen-animation-models.py でアップロード用のファイルを作り直す。

しくみ: キーの形ごとに、腰の場所と向き・胸の向き・両手と両足の場所・ひじとひざの向きを決め、
関節の角度は計算で求める（逆運動学）。足をゆかに付けたまま腰を回すには、角度を手で書く方法では合わないため。
体の寸法は、Roblox の標準の R15（2026-11-29 に Studio で関節の位置を読んだ値）。
座標は HumanoidRootPart から見た studs: X+ = 右・Y+ = 上・Z- = 前。角度は度。Y の回転は + で右の腰（肩）が前へ出る。
オーソドックス（左足・左手が前）。当たる瞬間は Config.SMASH.COMBAT.WINDUP（0.08・0.15・0.3 秒）に合わせる（凍結値は変えない）。
"""
import math
import os

import numpy as np
from scipy.optimize import least_squares

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "src", "client", "CombatMotionStrikes.luau")
G = -2.93  # 足首の関節の高さ（足のうらが床につくとき）

V = lambda *a: np.array(a, dtype=float)


def rx(a):
    a = math.radians(a)
    c, s = math.cos(a), math.sin(a)
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])


def ry(a):
    a = math.radians(a)
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])


def rz(a):
    a = math.radians(a)
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])


def body(yaw, pitch=0, roll=0):  # 体の向き: 左右の回転 → 前後の傾き → 横の傾き
    return ry(yaw) @ rx(pitch) @ rz(roll)


def angles(x, y, z):  # CFrame.Angles と同じ順
    return rx(x) @ ry(y) @ rz(z)


def euler(m):  # angles の逆
    y = math.asin(max(-1, min(1, m[0, 2])))
    return [math.degrees(math.atan2(-m[1, 2], m[2, 2])), math.degrees(y), math.degrees(math.atan2(-m[0, 1], m[0, 0]))]


def limb(joint, base, upper, lower, target, mid, limits, rest):
    """2 本の骨の角度を求める。joint = つけ根の場所、base = つけ根の向き、mid = ひじ・ひざを向けたい場所"""

    def fk(p):
        ru = base @ angles(*p[:3])
        m = joint + ru @ upper
        rl = ru @ rx(p[3])
        return m, m + rl @ lower, rl

    def cost(p):
        m, e, _ = fk(p)
        return np.concatenate([(e - target) * 10, (m - mid) * 1.2, (p[:3] - rest[:3]) * 0.0015])

    best = None
    for seed in (rest, rest + V(40, 0, 0, 0), rest + V(0, 30, 30, 0), rest + V(0, -30, -30, 0)):
        x0 = np.clip(seed, [-200, -120, -170, limits[0] + 1], [220, 120, 170, limits[1] - 1])
        r = least_squares(cost, x0, bounds=([-200, -120, -170, limits[0]], [220, 120, 170, limits[1]]))
        if best is None or r.cost < best.cost:
            best = r
    p = best.x
    _, end, rl = fk(p)
    return p, end, rl, float(np.linalg.norm(end - target))


def solve(k, log):
    """キーの形 1 つ → { 部品名: [X, Y, Z] か [X, Y, Z, 位置 X, 位置 Y, 位置 Z] }"""
    out = {}
    hip = V(*k["hip"])
    rp = body(*k["pelvis"])
    out["LowerTorso"] = euler(rp) + list(hip)
    root = V(0, -1, 0) + hip
    chest = body(*k["chest"])
    out["UpperTorso"] = euler(rp.T @ chest)
    out["Head"] = euler(chest.T @ body(*k.get("head", (0, -8, 0))))
    waist = root + rp @ V(0, 0.4005, 0)
    for side, s in (("Left", -1), ("Right", 1)):
        if k[side[0] + "H"] is None:  # 構えの手: 胸といっしょに動くほおの横（体をかたむけてもガードがくずれない）
            hand, elbow = (waist + chest @ V(s * x, y, z) for x, y, z in (GUARD_HAND, GUARD_ELBOW))
        else:
            hand, elbow = k[side[0] + "H"]
        shoulder = waist + chest @ V(s * 0.9716, 1.4465, 0)
        p, _, _, err = limb(shoulder, chest, V(s * 0.5005, -0.7738, 0), V(-s * 0.0, -0.8070, 0), V(*hand), V(*elbow), (0, 140), V(60, 0, -s * 10, 60))
        log.append((side + "Hand", err))
        out[side + "UpperArm"] = list(p[:3])
        out[side + "LowerArm"] = [p[3], 0, 0]
        out[side + "Hand"] = [0, 0, 0]
        foot, knee, face = k[side[0] + "F"]
        hipj = root + rp @ V(s * 0.4979, 0, 0)
        p, _, rl, err = limb(hipj, rp, V(0, -0.9207, 0), V(0, -1.0097, 0), V(*foot), V(*knee), (-140, 0), V(30, 0, 0, -40))
        log.append((side + "Foot", err))
        out[side + "UpperLeg"] = list(p[:3])
        out[side + "LowerLeg"] = [p[3], 0, 0]
        out[side + "Foot"] = euler(rl.T @ body(*face)) if len(face) == 3 and face[0] is not None else [face[1], 0, 0]
    return out


# ---- 構え ----
# 左足が前・右足はななめ後ろでかかとを少し上げる。ひざをゆるめ、あごを引き、両手はほおの高さ
GUARD_HAND, GUARD_ELBOW = (0.5, 1.85, -1.15), (1.15, 0.9, -0.6)  # 腰の上のつなぎ目から見た場所（左右は自動で反転）
LF = ((-0.5, G, -0.55), (-0.6, -1.9, -1.4), (-15, 0, 0))
RF = ((0.6, G + 0.12, 0.6), (0.9, -1.9, -0.4), (-45, -14, 0))


def key(**kw):
    k = dict(hip=(0, -0.24, 0), pelvis=(-25, -3, 0), chest=(-30, -6, 0), head=(0, -8, 0), LH=None, RH=None, LF=LF, RF=RF)
    k.update(kw)
    return k


STANCE = key()
# 右足のつまさきを軸に、かかとを外へ返した形（ストレート・アッパー）
RF_PIVOT = ((0.6, G + 0.3, 0.42), (0.55, -2.0, -0.7), (-5, -38, 0))
# 左足のつまさきを軸に、かかとを外へ返した形（フック）
LF_PIVOT = ((-0.55, G + 0.24, -0.5), (-0.1, -1.9, -1.4), (-65, -30, 0))
# 蹴るときの軸足（左）。つまさきを外へ開き、かかとを上げる
LF_TURN = ((-0.4, G + 0.16, -0.5), (-1.1, -1.9, -0.95), (60, -18, 0))
LF_TURN_FULL = ((-0.4, G + 0.22, -0.5), (-1.15, -1.9, -0.6), (95, -24, 0))

# 技ごとに { 秒, なめらかさ（次のキーまで）, 形 }。"L" = 同じ速さ（打つところは速く伸ばす）・"S" = ゆっくり始めてゆっくり止まる（戻り）
MOTIONS = {}

# ジャブ: 前足を小さくふみこみ、左の肩を入れて最短で伸ばし、同じ道をもどす
JAB_F = ((-0.5, G, -0.78), (-0.6, -1.9, -1.7), (-15, 0, 0))
MOTIONS["jab"] = [
    (0, "L", key(hip=(0, -0.26, 0.03), chest=(-24, -6, 0))),
    (0.08, "L", key(hip=(0, -0.28, -0.2), pelvis=(-34, -4, 0), chest=(-52, -9, 0), LH=((-0.3, 0.95, -2.9), (-0.8, 0.55, -1.9)), LF=JAB_F)),
    (0.12, "S", key(hip=(0, -0.28, -0.2), pelvis=(-34, -4, 0), chest=(-52, -9, 0), LH=((-0.3, 0.93, -2.86), (-0.8, 0.5, -1.9)), LF=JAB_F)),
    (0.21, "S", key(hip=(0, -0.26, -0.08), pelvis=(-28, -3, 0), chest=(-35, -7, 0), LH=((-0.55, 1.0, -1.5), (-1.2, 0.2, -1.0)))),
    (0.3, "L", STANCE),
]

# ストレート: 後ろ足のつまさきで床をけり、腰 → 肩の順に回して右手をまっすぐ。左手はほおへ引く
ST_HIT = dict(hip=(0.02, -0.3, -0.3), pelvis=(22, -5, 0), chest=(42, -12, 0), RF=RF_PIVOT)
MOTIONS["straight"] = [
    (0, "L", key(hip=(0, -0.28, 0.05), pelvis=(-30, -3, 0), chest=(-38, -6, 0))),
    (0.08, "L", key(RH=((0.2, 0.95, -2.95), (0.75, 0.6, -2.0)), **ST_HIT)),
    (0.13, "S", key(RH=((0.2, 0.92, -2.9), (0.75, 0.55, -2.0)), **ST_HIT)),
    (0.22, "S", key(hip=(0, -0.28, -0.12), pelvis=(-5, -4, 0), chest=(2, -8, 0), RH=((0.5, 1.05, -1.4), (1.15, 0.2, -0.7)))),
    (0.32, "L", STANCE),
]

# 左フック: 体をためてから、前足を返し、ひじを肩の高さで直角にしたまま体ごと回す
HK_HIT = dict(hip=(0.1, -0.3, -0.1), pelvis=(-55, -3, 0), chest=(-72, -6, 0), LF=LF_PIVOT)
MOTIONS["hook"] = [
    (0, "L", key(hip=(-0.12, -0.34, -0.05), pelvis=(2, -4, 0), chest=(14, -8, 3), LH=((-1.35, 0.85, -0.85), (-1.8, 0.35, 0.0)))),
    (0.04, "L", key(hip=(-0.05, -0.32, -0.08), pelvis=(-25, -4, 0), chest=(-22, -7, 2), LH=((-1.2, 1.0, -1.6), (-1.85, 0.75, -0.7)), LF=LF_PIVOT)),
    (0.08, "L", key(LH=((0.2, 1.0, -1.95), (-0.85, 0.95, -1.95)), **HK_HIT)),
    (0.14, "S", key(LH=((0.45, 1.0, -1.75), (-0.65, 0.92, -1.95)), **HK_HIT)),
    (0.23, "S", key(hip=(0, -0.28, -0.04), pelvis=(-35, -3, 0), chest=(-42, -6, 0), LH=((-0.5, 1.0, -1.35), (-1.2, 0.3, -1.05)))),
    (0.33, "L", STANCE),
]

# 右アッパー: ひざを落としてため、床をけって腰を回しながら、こぶしを下からつき上げる
MOTIONS["uppercut"] = [
    (0, "L", key(hip=(0.12, -0.52, 0.02), pelvis=(-28, -6, 0), chest=(-40, -14, -5), RH=((0.85, -0.2, -0.75), (1.15, -0.3, 0.2)))),
    (0.04, "L", key(hip=(0.08, -0.42, -0.1), pelvis=(-5, -5, 0), chest=(0, -10, -2), RH=((0.65, 0.0, -1.35), (1.0, -0.2, -0.55)), RF=RF_PIVOT)),
    (0.08, "L", key(hip=(0.02, -0.18, -0.25), pelvis=(28, 2, 0), chest=(46, 5, 0), RH=((0.25, 1.45, -1.75), (0.5, 0.45, -1.6)), RF=RF_PIVOT)),
    (0.15, "S", key(hip=(0.02, -0.16, -0.25), pelvis=(30, 3, 0), chest=(50, 7, 0), RH=((0.2, 1.7, -1.55), (0.5, 0.65, -1.6)), RF=RF_PIVOT)),
    (0.24, "S", key(hip=(0, -0.24, -0.1), pelvis=(-5, -2, 0), chest=(0, -5, 0), RH=((0.5, 1.1, -1.1), (1.15, 0.15, -0.55)))),
    (0.34, "L", STANCE),
]

# ローキック: 軸足を開いてふみこみ、腰をかぶせて、すねを太ももの高さへ。右手は下へふってつり合いを取る
MOTIONS["lowKick"] = [
    (0, "L", key(hip=(-0.1, -0.28, -0.05))),
    (0.07, "L", key(hip=(-0.25, -0.26, -0.3), pelvis=(25, 0, 4), chest=(5, -4, 5), LF=LF_TURN, RF=((1.0, -2.45, 0.1), (1.0, -1.5, -0.6), (None, -20)))),
    (0.15, "L", key(hip=(-0.28, -0.3, -0.35), pelvis=(72, 0, 8), chest=(40, -2, 12), LF=LF_TURN_FULL, RH=((1.25, -0.35, 0.1), (1.5, 0.1, 0.05)),
                   RF=((0.15, -2.0, -2.2), (0.35, -1.65, -1.35), (None, -35)))),
    (0.21, "S", key(hip=(-0.28, -0.3, -0.35), pelvis=(82, 0, 8), chest=(50, -2, 12), LF=LF_TURN_FULL, RH=((1.25, -0.4, 0.25), (1.5, 0.05, 0.1)),
                   RF=((-0.25, -2.0, -2.15), (0.2, -1.65, -1.35), (None, -35)))),
    (0.33, "S", key(hip=(-0.15, -0.26, -0.2), pelvis=(20, -2, 3), chest=(5, -4, 4), LF=LF_TURN, RF=((0.9, -2.55, -0.1), (0.95, -1.5, -0.7), (None, -15)))),
    (0.5, "L", STANCE),
]

# ミドルキック: ひざを上げながら軸足を返し、腰を回しきって、すねを胴の高さへ。上体は後ろへ逃がす
MOTIONS["middleKick"] = [
    (0, "L", key(hip=(-0.1, -0.28, -0.05))),
    (0.08, "L", key(hip=(-0.28, -0.2, -0.28), pelvis=(35, 5, 14), chest=(10, 2, 10), LF=LF_TURN, RF=((1.2, -1.75, -0.2), (1.05, -0.95, -0.8), (None, -30)))),
    (0.15, "L", key(hip=(-0.3, -0.12, -0.3), pelvis=(88, 0, 32), chest=(52, 6, 26), LF=LF_TURN_FULL, RH=((1.5, -0.1, 0.5), (1.6, 0.4, 0.2)),
                   RF=((0.05, -0.35, -2.2), (0.15, -0.5, -1.25), (None, -45)))),
    (0.21, "S", key(hip=(-0.3, -0.12, -0.3), pelvis=(98, 0, 32), chest=(62, 6, 26), LF=LF_TURN_FULL, RH=((1.45, -0.15, 0.65), (1.6, 0.35, 0.3)),
                   RF=((-0.4, -0.35, -2.1), (-0.05, -0.5, -1.25), (None, -45)))),
    (0.35, "S", key(hip=(-0.2, -0.2, -0.2), pelvis=(35, 2, 10), chest=(12, 0, 8), LF=LF_TURN, RF=((0.95, -1.9, -0.35), (0.85, -1.0, -0.9), (None, -25)))),
    (0.55, "L", STANCE),
]

# 前げり: ひざを高くかかえてから、腰を前へ入れて、足のうらでまっすぐ押す
MOTIONS["teep"] = [
    (0, "L", key(hip=(-0.1, -0.26, 0))),
    (0.08, "L", key(hip=(-0.28, -0.14, -0.2), pelvis=(-5, 6, 0), chest=(-12, 4, 0), RF=((0.3, -1.55, -0.75), (0.35, -0.45, -0.95), (None, 10)))),
    (0.15, "L", key(hip=(-0.25, -0.12, -0.42), pelvis=(18, 16, 0), chest=(8, 20, 0), LF=((-0.5, G + 0.12, -0.5), (-0.7, -1.9, -1.2), (10, -14, 0)),
                   RH=((0.75, 0.5, -0.5), (1.4, 0.0, 0.0)), RF=((0.1, -0.55, -2.45), (0.2, -0.6, -1.4), (None, 5)))),
    (0.22, "S", key(hip=(-0.25, -0.12, -0.44), pelvis=(20, 16, 0), chest=(10, 20, 0), LF=((-0.5, G + 0.12, -0.5), (-0.7, -1.9, -1.2), (10, -14, 0)),
                   RH=((0.75, 0.5, -0.5), (1.4, 0.0, 0.0)), RF=((0.1, -0.6, -2.45), (0.2, -0.65, -1.4), (None, 5)))),
    (0.33, "S", key(hip=(-0.2, -0.18, -0.2), pelvis=(-5, 4, 0), chest=(-12, 2, 0), RF=((0.35, -1.75, -0.7), (0.4, -0.7, -0.95), (None, 15)))),
    (0.5, "L", STANCE),
]

# ひざげり: 両手で引きよせながら、軸足のつま先で立ち、腰を前へ入れてひざをつき上げる（頭はねらわない＝胴の高さ）
MOTIONS["knee"] = [
    (0, "L", key(hip=(-0.05, -0.28, 0), chest=(-15, -10, 0), LH=((-0.4, 1.0, -1.7), (-1.1, 0.5, -1.0)), RH=((0.4, 1.0, -1.6), (1.1, 0.5, -0.8)))),
    (0.08, "L", key(hip=(-0.2, -0.2, -0.2), pelvis=(0, 2, 0), chest=(-5, -4, 0), LH=((-0.4, 0.9, -1.9), (-1.1, 0.45, -1.1)), RH=((0.4, 0.9, -1.9), (1.1, 0.45, -1.1)),
                   RF=((0.5, -2.2, 0.15), (0.5, -1.3, -0.6), (None, -25)))),
    (0.15, "L", key(hip=(-0.25, 0.0, -0.45), pelvis=(25, 16, 0), chest=(10, 14, 0), LH=((-0.45, 0.35, -1.3), (-1.2, 0.0, -0.5)), RH=((0.6, 0.35, -1.1), (1.25, 0.0, -0.3)),
                   LF=((-0.45, G + 0.3, -0.4), (-0.6, -1.9, -0.9), (20, -38, 0)), RF=((0.35, -1.45, -1.05), (0.35, -0.2, -1.6), (None, -40)))),
    (0.21, "S", key(hip=(-0.25, 0.0, -0.45), pelvis=(26, 16, 0), chest=(12, 14, 0), LH=((-0.45, 0.3, -1.25), (-1.2, 0.0, -0.5)), RH=((0.6, 0.3, -1.05), (1.25, 0.0, -0.3)),
                   LF=((-0.45, G + 0.3, -0.4), (-0.6, -1.9, -0.9), (20, -38, 0)), RF=((0.35, -1.4, -1.05), (0.35, -0.15, -1.6), (None, -40)))),
    (0.45, "L", STANCE),
]

# ハイキック（スマッシュ）: 沈んでためる → 軸足を返す → ひざを高く → 腰を回しきって高くけり、そのまま回り切って戻る
MOTIONS["highKick"] = [
    (0, "S", key(hip=(0, -0.26, 0))),
    (0.13, "S", key(hip=(0.1, -0.45, 0.08), pelvis=(-38, -5, 0), chest=(-52, -10, -4), RH=((0.75, 0.75, -0.6), (1.3, -0.1, 0.1)))),
    (0.22, "L", key(hip=(-0.28, -0.15, -0.22), pelvis=(40, 8, 22), chest=(12, 6, 16), LF=LF_TURN, RF=((1.15, -1.2, -0.45), (0.85, -0.5, -1.0), (None, -35)))),
    (0.3, "L", key(hip=(-0.32, 0.0, -0.22), pelvis=(95, 0, 58), chest=(60, 10, 44), head=(0, -4, 10), LF=LF_TURN_FULL, RH=((1.6, -0.2, 0.8), (1.6, 0.3, 0.4)),
                   RF=((0.0, 0.75, -1.65), (0.0, 0.1, -1.05), (None, -45)))),
    (0.37, "S", key(hip=(-0.32, 0.0, -0.22), pelvis=(108, 0, 56), chest=(74, 10, 42), head=(10, -4, 10), LF=LF_TURN_FULL, RH=((1.5, -0.25, 0.95), (1.6, 0.25, 0.5)),
                   RF=((-0.6, 0.65, -1.55), (-0.25, 0.05, -1.0), (None, -45)))),
    (0.55, "S", key(hip=(-0.25, -0.16, -0.2), pelvis=(55, 4, 18), chest=(28, 2, 14), LF=LF_TURN, RF=((0.85, -1.6, -0.75), (0.65, -0.8, -1.1), (None, -30)))),
    (0.72, "S", key(hip=(-0.05, -0.34, 0), pelvis=(-15, -4, 0), chest=(-22, -8, 0))),
    (0.9, "L", STANCE),
]

# 構え（くり返し）。ひざで小さくリズムを取る
BOB = key(hip=(0, -0.32, 0), chest=(-30, -8, 0), head=(0, -8, 0))
MOTIONS["stance"] = [(0, "S", STANCE), (0.32, "S", BOB), (0.64, "L", STANCE)]
LOOPED = {"stance", "stanceMove"}

LEGS = {"LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot"}
# パンチは「上半身と腰」と「足」に分ける。歩きながら打つときは足の動きを出さず、歩きのまま打つ（足がすべって見えないように）
SPLIT = ["jab", "straight", "hook", "uppercut"]
MOVE_PARTS = {"UpperTorso", "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand"}


def clean(pose):
    return {p: [round(float(v), 2 if i >= 3 else 1) + 0.0 for i, v in enumerate(a)] for p, a in sorted(pose.items())}


def build_all(report=None):
    specs = {}
    for name, keys in MOTIONS.items():
        frames = []
        for t, ease, k in keys:
            log = []
            frames.append([t, clean(solve(k, log)), ease])
            if report is not None:
                report.extend((name, t, part, err) for part, err in log if err > 0.08)
        specs[name] = {"length": keys[-1][0], "frames": frames}
    # 歩いているときの構え: 腰と足は歩きのまま、胸から上だけ（腰が正面を向いているものとして作り直す）
    k = key(hip=(0, 0, 0), pelvis=(0, 0, 0), chest=(-12, -6, 0), LH=((-0.62, 1.2, -1.15), (-1.25, 0.3, -0.75)), RH=((0.62, 1.25, -0.9), (1.2, 0.3, -0.4)))
    pose = {p: a for p, a in clean(solve(k, [])).items() if p in MOVE_PARTS}
    specs["stanceMove"] = {"length": 0.64, "frames": [[0, pose, "L"], [0.64, pose, "L"]]}
    for name in SPLIT:
        full = specs[name]
        legs = [[t, {p: a for p, a in pose.items() if p in LEGS}, e] for t, pose, e in full["frames"]]
        full["frames"] = [[t, {p: a for p, a in pose.items() if p not in LEGS}, e] for t, pose, e in full["frames"]]
        specs[name + "Legs"] = {"length": full["length"], "frames": legs}
    for name, spec in specs.items():
        spec["loop"] = name in LOOPED
    return specs


def write_luau(specs):
    lines = [
        "-- P1-MOTION-005: パンチ・キック・構えの動き（キーフレーム）。scripts/combat_motion_poses.py が書き出す。手で書きかえない。",
        "-- 書き方は CombatMotionSpecs と同じ。4〜6 番目の数字は位置（studs・LowerTorso だけ）。3 つ目の \"S\" は次のキーまでなめらかに・\"L\" は同じ速さ。",
        "return {",
    ]
    for name, spec in specs.items():
        lines.append("\t%s = {" % name)
        lines.append("\t\tlength = %g," % spec["length"])
        if spec["loop"]:
            lines.append("\t\tloop = true,")
        lines.append("\t\tframes = {")
        for t, pose, ease in spec["frames"]:
            parts = ", ".join("%s = { %s }" % (p, ", ".join("%g" % v for v in a)) for p, a in pose.items())
            lines.append('\t\t\t{ %g, { %s }, "%s" },' % (t, parts, ease))
        lines.append("\t\t},")
        lines.append("\t},")
    lines.append("}")
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")


if __name__ == "__main__":
    report = []
    specs = build_all(report)
    write_luau(specs)
    for name, t, part, err in report:
        print("とどかない: %s %.2f秒 %s %.2f studs" % (name, t, part, err))
    print("書き出し:", len(specs), "個 →", os.path.relpath(OUT, ROOT))
