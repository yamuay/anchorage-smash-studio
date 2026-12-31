"""P1-MOTION-005: パンチ・キック・構えの動きを、手・足・腰の「行き先」から計算して作る。

使い方（リポジトリの直下で）:
    python scripts/combat_motion_poses.py
    → src/client/CombatMotionStrikes.luau を書き直す（手で書きかえない。動きを変えるときは、このファイルの数字を変える）
    そのあと python scripts/gen-animation-models.py でアップロード用のファイルを作り直す。

しくみ: キーの形ごとに、腰の場所と向き・胸の向き・両手と両足の場所・ひじとひざの向きを決め、
関節の角度は計算で求める（逆運動学）。足をゆかに付けたまま腰を回すには、角度を手で書く方法では合わないため。
体の寸法は、Roblox の標準の R15（2026-11-29 に Studio で関節の位置を読んだ値）。
座標は HumanoidRootPart から見た studs: X+ = 右・Y+ = 上・Z- = 前。角度は度。Y の回転は + で右の腰（肩）が前へ出る。

MOTION-BIO-001（Ryota 2026-12-31「パンチやキックのエモートや吹っ飛びも敵味方関係なく…ブラッシュアップ」）: キーの間を、体の部分ごとに時間をずらしてつなぐ。
  足 → 腰 → 胸 → 手足の順に動きだし（運動連鎖）、当たったあとも腰と胸は少し回りつづけ（フォロースルー）、足と腰から先にもどってガードへ帰る。
  コマごとに足の置き場所から関節を計算し直すので、床に付けた足はすべらず、かかとはつま先の付け根（母指球）を軸に回る。関節は LIMITS の中だけ。
  本物のモーションキャプチャではない（使ってよいと確かめられたデータが無かった）。動く順番は、回しげりの研究（腰→ひざ→足首の順に速さが最大）に合わせた。

参考動画（Ryota 2026-12-31「こちらを参考に動きを作って」）: ジムの「アンカレ・キックメソッド」パンチ編・キック編。字幕の説明と実演の形を見て、キーの形の数字を決めた（自動で写し取ったものではない）。
  構え: 両手はこめかみ・体はまっすぐ。 ジャブ: ふみこみながら前足を少し内へ回す。 ストレート: 後ろ足→ひざ→腰の順に回し、前足は内へしめてブレーキ。
  フック: 逆の肩を前に出してためる → 後ろ足はかかとを着けて軸に、前足のかかと→ひざ→腰と回す。
  前げり・ひざげり: 軸足でふみこみ、かかとを上げて伸び上がる。けり足の側の手を大きく後ろへふり、肩を引いてブレーキ。
  ミドル: 軸足をななめ前へふみこみ、伸び上がりながら体ごと回す。右うでを切ってけり足を走らせ、左手はこめかみ。回りきって着地。
  どの技も「手だけでなく、足から戻して構えに戻る」。動画に無いローキック・ハイキックはミドル、アッパーはストレートの体の使い方に合わせた。
オーソドックス（左足・左手が前）。当たる瞬間は Config.SMASH.COMBAT.WINDUP（0.08・0.15・0.3 秒）に合わせる（凍結値は変えない）。
"""
import math
import os
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from scipy.interpolate import PchipInterpolator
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


def limb(joint, base, upper, lower, target, mid, limits, rest, prev=None, keep=0):
    """2 本の骨の角度を求める。joint = つけ根の場所、base = つけ根の向き、mid = ひじ・ひざを向けたい場所"""

    def fk(p):
        ru = base @ angles(*p[:3])
        m = joint + ru @ upper
        rl = ru @ rx(p[3])
        return m, m + rl @ lower, rl

    near = base @ angles(*prev[:3]) if prev is not None and keep > 0 else None  # 前のコマの、上の骨の向き

    def cost(p):
        m, e, _ = fk(p)
        out = [(e - target) * 10, (m - mid) * 1.2, (p[:3] - rest[:3]) * 0.0015]
        if near is not None:  # 骨の向き（ねじれも）を前のコマに近づける。手足の先の場所のほうがずっと重いので、とどく場所は変わらない
            out.append(((base @ angles(*p[:3]) - near) * keep).ravel())
        return np.concatenate(out)

    best = None
    # 前のコマの答えがあれば、そこから（コマの間で関節が急に裏返らない）
    for seed in ((prev,) if prev is not None else (rest, rest + V(40, 0, 0, 0), rest + V(0, 30, 30, 0), rest + V(0, -30, -30, 0))):
        x0 = np.clip(seed, [-200, -120, -170, limits[0] + 1], [220, 120, 170, limits[1] - 1])
        r = least_squares(cost, x0, bounds=([-200, -120, -170, limits[0]], [220, 120, 170, limits[1]]))
        if best is None or r.cost < best.cost:
            best = r
    p = best.x
    _, end, rl = fk(p)
    return p, end, rl, float(np.linalg.norm(end - target))


def solve(k, log, memo=None):
    """キーの形 1 つ → { 部品名: [X, Y, Z] か [X, Y, Z, 位置 X, 位置 Y, 位置 Z] }"""
    out = {}
    memo = {} if memo is None else memo
    hip = V(*k["hip"])
    rp = body(*k["pelvis"])
    out["LowerTorso"] = euler(rp) + list(hip)
    root = V(0, -1, 0) + hip
    chest = body(*k["chest"])
    out["UpperTorso"] = euler(rp.T @ chest)
    log.append(("Waist", max(0, abs(out["UpperTorso"][1]) - LIMITS["waist"])))
    head = list(k.get("head", (0, -8, 0)))
    head[0] = float(np.clip(head[0], k["chest"][0] - LIMITS["neck"], k["chest"][0] + LIMITS["neck"]))  # 顔は相手を見たまま・首が回るはんいまで
    out["Head"] = euler(chest.T @ body(*head))
    waist = root + rp @ V(0, 0.4005, 0)
    for side, s in (("Left", -1), ("Right", 1)):
        if k[side[0] + "H"] is None:  # 構えの手: 胸といっしょに動くほおの横（体をかたむけてもガードがくずれない）
            hand, elbow = guard(waist, k["chest"], s)
        else:
            hand, elbow = k[side[0] + "H"]
        shoulder = waist + chest @ V(s * 0.9716, 1.4465, 0)
        p, _, _, err = limb(shoulder, chest, V(s * 0.5005, -0.7738, 0), V(-s * 0.0, -0.8070, 0), V(*hand), V(*elbow), LIMITS["elbow"], V(60, 0, -s * 10, 60), memo.get(side + "Hand"))
        memo[side + "Hand"] = p
        log.append((side + "Hand", err))
        out[side + "UpperArm"] = list(p[:3])
        out[side + "LowerArm"] = [p[3], 0, 0]
        out[side + "Hand"] = [0, 0, 0]
        foot, knee, face, *swing = k[side[0] + "F"]
        hipj = root + rp @ V(s * 0.4979, 0, 0)
        p, _, rl, err = limb(hipj, rp, V(0, -0.9207, 0), V(0, -1.0097, 0), V(*foot), V(*knee), LIMITS["knee"], V(30, 0, 0, -40), memo.get(side + "Foot"), memo.get("keep", 0))
        memo[side + "Foot"] = p
        log.append((side + "Foot", err))
        out[side + "UpperLeg"] = list(p[:3])
        out[side + "LowerLeg"] = [p[3], 0, 0]
        flat = V(*euler(rl.T @ body(*face))) if face[0] is not None else V(0, 0, 0)  # 床に付けた足（向きは体の外の向きで決める）
        w = swing[0] if swing else (1 if face[0] is None else 0)  # 1 = 宙の足（すねに対する足首の角度）
        ankle = flat * (1 - w) + V(swing[1] if swing else face[1], 0, 0) * w
        out[side + "Foot"] = [float(np.clip(v, -m, m)) for v, m in zip(ankle, LIMITS["ankle"])]
    return out


# ---- 構え ----
# 左足が前・右足はななめ後ろでかかとを少し上げる。ひざをゆるめ、あごを引き、両手はほおの高さ
GUARD_HAND, GUARD_ELBOW = (0.98, 2.05, -0.72), (1.12, 0.85, -0.8)  # こめかみの横（グローブが大きいので、顔が見えるだけ開く）。腰の上のつなぎ目から見た場所（左右は自動で反転）
GUARD_TURN = 0.75  # 胸が回っても、ガードの手は顔の横に残る（胸の回りの 3/4 だけついていく）


def guard(waist, chest, s):
    """構えの手とひじの場所"""
    r = body(chest[0] * GUARD_TURN, *chest[1:])
    return tuple(waist + r @ V(s * x, y, z) for x, y, z in (GUARD_HAND, GUARD_ELBOW))


# 関節の動くはんい（度）。ひじ・ひざは、のびきる手前で止める（反らない）
LIMITS = {"elbow": (6, 140), "knee": (-140, -4), "ankle": (48, 40, 30), "neck": 72, "waist": 48}

# 床に付けた足: つま先の付け根（母指球）の場所を決め、足首の場所はそこから計算する。だから、かかとを返しても足はすべらない
BALL = V(0, -0.25, -0.35)  # 足首の関節から見た母指球
BALL_L, BALL_R = (-0.41, -0.89), (0.85, 0.36)  # 構えの足の場所（x, z）


class Plant:
    def __init__(self, ball, yaw, heel, knee):  # yaw = つま先の向き（+ で左へ）・heel = かかとを上げる角度
        self.ball, self.yaw, self.heel, self.knee = V(*ball), yaw, heel, V(*knee)

    def foot(self, lift=0):
        a = V(self.ball[0], G + BALL[1] + lift, self.ball[1]) - body(self.yaw, -self.heel) @ BALL
        return a


LF = Plant(BALL_L, -15, 0, (-0.6, -1.9, -1.4))
RF = Plant(BALL_R, -45, 14, (0.9, -1.9, -0.4))


def key(**kw):
    k = dict(hip=(0, -0.24, 0), pelvis=(-25, -3, 0), chest=(-30, -4, 0), head=(0, -7, 0), LH=None, RH=None, LF=LF, RF=RF)
    k.update(kw)
    return k


def ch(hand, elbow):
    """胸から見た手とひじ（x は外が +・肩は (0.97, 1.45, 0)）。胴といっしょに動く"""
    return (hand, elbow, "chest")


STANCE = key()
# 右足の母指球を軸に、かかとを外へ返した形（ストレート・アッパー）。つま先は床からうかせない
RF_PIVOT = Plant(BALL_R, 6, 44, (0.45, -2.0, -0.8))
RF_LOAD = Plant(BALL_R, -40, 8, (0.95, -1.95, -0.4))  # 後ろ足に体重をためる
RF_AXIS = Plant(BALL_R, -62, 0, (0.95, -1.95, -0.3))  # フックの軸: かかとを着けた後ろ足
# 左足: ストレートのとき、ひざを内へしめてブレーキをかける
LF_BRAKE = Plant(BALL_L, -24, 0, (-0.25, -1.9, -1.45))
# 左足の母指球を軸に、かかとを外へ返した形（フック）
LF_PIVOT = Plant(BALL_L, -68, 34, (0.0, -1.9, -1.4))
# 蹴るときの軸足（左）: ふみこんでから、つま先を外へ開き、かかとを上げて伸び上がる
STEP_F = (BALL_L[0], BALL_L[1] - 0.22)  # まっすぐ前へ（前げり・ひざげり）
STEP_D = (BALL_L[0] - 0.16, BALL_L[1] - 0.18)  # ななめ前へ（回しげり）
LF_STEP = Plant(STEP_F, 15, 0, (-0.6, -1.9, -1.7))
LF_RISE = Plant(STEP_F, 28, 42, (-0.65, -1.9, -1.4))
LF_TURN = Plant(STEP_D, 45, 12, (-1.0, -1.9, -1.35))
LF_TURN_FULL = Plant(STEP_D, 98, 42, (-1.3, -1.9, -0.9))
LF_TURN_BACK = Plant(STEP_D, 55, 26, (-1.05, -1.9, -1.25))

# 手（胸から見た場所）
SWING_FRONT = ch((0.35, 1.45, -1.5), (0.95, 1.05, -0.85))  # けり足の側の手を、いったん前へ
SWING_OPEN = ch((1.45, 0.75, -0.45), (1.5, 0.95, 0.05))  # 反対の手は後ろへ開く
SWING_CUT = ch((1.5, 0.15, 0.3), (1.45, 0.7, 0.25))  # 「うでを切る」: 下へふりぬく
SWING_BACK = ch((1.45, 0.12, 0.82), (1.5, 0.7, 0.45))  # 大きく後ろへふる（前げり・ひざげりのブレーキ）
SWING_SIDE = ch((1.62, 0.6, -0.35), (1.55, 0.75, 0.15))  # ふった手をもどす途中: 体の外を通って顔の横へ

# 技ごとに { 秒, なめらかさ（次のキーまで）, 形 }。"L" = 同じ速さ（打つところは速く伸ばす）・"S" = ゆっくり始めてゆっくり止まる（戻り）
MOTIONS = {}

# ジャブ: 前足でふみこみながら少し内へ回し、左の肩を入れてまっすぐ伸ばす。体の軸は立てたまま、右手はこめかみ
JAB_F = Plant((BALL_L[0], BALL_L[1] - 0.32), -42, 8, (-0.35, -1.9, -1.85))
JAB_HIT = dict(hip=(0, -0.3, -0.26), pelvis=(-44, -1, 0), chest=(-68, -3, 0), LF=JAB_F)
MOTIONS["jab"] = [
    (0, "L", key(hip=(0, -0.26, 0.03), chest=(-24, -4, 0))),
    (0.08, "L", key(LH=((-0.22, 0.82, -3.0), (-0.62, 0.55, -2.0)), **JAB_HIT)),
    (0.12, "S", key(LH=((-0.22, 0.81, -2.96), (-0.62, 0.5, -2.0)), **JAB_HIT)),
    (0.21, "S", key(hip=(0, -0.26, -0.08), pelvis=(-30, -2, 0), chest=(-38, -4, 0), LH=((-0.5, 1.0, -1.65), (-1.15, 0.25, -1.1)))),
    (0.3, "L", STANCE),
]

# ストレート: 後ろ足 → ひざ → 腰の順に回し、下半身のいきおいで右の肩を前へ。前足は内へしめて止める。左手はこめかみ
ST_HIT = dict(hip=(0.0, -0.3, -0.24), pelvis=(34, -2, 0), chest=(60, -5, 0), LF=LF_BRAKE, RF=RF_PIVOT)
MOTIONS["straight"] = [
    (0, "L", key(hip=(0, -0.28, 0.05), pelvis=(-30, -3, 0), chest=(-38, -4, 0))),
    (0.08, "L", key(RH=((0.12, 0.82, -2.95), (0.55, 0.62, -2.0)), **ST_HIT)),
    (0.13, "S", key(RH=((0.12, 0.8, -2.92), (0.55, 0.58, -2.0)), **ST_HIT)),
    (0.22, "S", key(hip=(0, -0.28, -0.1), pelvis=(0, -3, 0), chest=(8, -4, 0), RH=((0.5, 1.05, -1.55), (1.1, 0.25, -0.85)))),
    (0.32, "L", STANCE),
]

# 左フック: 逆の肩（右）を前に出してためる → 後ろ足のかかとを着けて軸にし、前足のかかと → ひざ → 腰と回す。うでは大きく肩の高さ
HK_HIT = dict(hip=(0.12, -0.3, 0.02), pelvis=(-56, -1, 0), chest=(-74, -3, 0), LF=LF_PIVOT, RF=RF_AXIS)
MOTIONS["hook"] = [
    (0, "L", key(hip=(-0.08, -0.34, -0.06), pelvis=(8, -3, 0), chest=(26, -6, 2), LH=((-1.45, 0.75, -0.75), (-1.75, 0.3, 0.05)))),
    (0.04, "L", key(hip=(0.02, -0.32, -0.04), pelvis=(-26, -2, 0), chest=(-18, -5, 1), LH=((-1.4, 0.92, -1.75), (-1.85, 0.7, -0.75)), LF=LF_PIVOT, RF=RF_AXIS)),
    (0.08, "L", key(LH=((0.05, 0.9, -2.2), (-0.8, 0.85, -1.95)), **HK_HIT)),
    (0.14, "S", key(LH=((0.5, 0.92, -1.85), (-0.5, 0.88, -1.95)), **HK_HIT)),
    (0.23, "S", key(hip=(0, -0.28, 0), pelvis=(-36, -2, 0), chest=(-44, -4, 0), LH=((-0.45, 1.05, -1.4), (-1.15, 0.3, -1.05)))),
    (0.33, "L", STANCE),
]

# 右アッパー: ひざを落としてため、後ろ足 → 腰と回しながら伸び上がり、こぶしを下からつき上げる
MOTIONS["uppercut"] = [
    (0, "L", key(hip=(0.12, -0.52, 0.02), pelvis=(-28, -5, 0), chest=(-40, -11, -5), RH=((0.85, -0.2, -0.75), (1.15, -0.3, 0.2)))),
    (0.04, "L", key(hip=(0.08, -0.42, -0.1), pelvis=(-2, -4, 0), chest=(4, -8, -2), RH=((0.65, 0.0, -1.35), (1.0, -0.2, -0.55)), LF=LF_BRAKE, RF=RF_PIVOT)),
    (0.08, "L", key(hip=(0.02, -0.16, -0.22), pelvis=(32, 1, 0), chest=(52, 3, 0), RH=((0.25, 1.45, -1.75), (0.5, 0.45, -1.6)), LF=LF_BRAKE, RF=RF_PIVOT)),
    (0.15, "S", key(hip=(0.02, -0.14, -0.22), pelvis=(34, 2, 0), chest=(56, 5, 0), RH=((0.2, 1.7, -1.55), (0.5, 0.65, -1.6)), LF=LF_BRAKE, RF=RF_PIVOT)),
    (0.24, "S", key(hip=(0, -0.24, -0.1), pelvis=(-2, -2, 0), chest=(4, -4, 0), RH=((0.5, 1.15, -1.2), (1.15, 0.2, -0.65)))),
    (0.34, "L", STANCE),
]

# ローキック: ななめ前へふみこみ、体ごと回して、すねを太ももの高さへ。右うでを切り、左手はこめかみ
MOTIONS["lowKick"] = [
    (0, "L", key(hip=(-0.05, -0.28, -0.02))),
    (0.07, "L", key(hip=(-0.28, -0.24, -0.3), pelvis=(20, 0, 3), chest=(-4, -3, 3), LF=LF_TURN, LH=SWING_OPEN, RH=SWING_FRONT, RF=((1.0, -2.45, 0.05), (1.0, -1.5, -0.65), (None, -20)))),
    (0.15, "L", key(hip=(-0.36, -0.2, -0.42), pelvis=(76, 0, 6), chest=(46, -2, 9), LF=LF_TURN_FULL, RH=SWING_CUT,
                   RF=((0.12, -2.0, -2.25), (0.3, -1.65, -1.4), (None, -35)))),
    (0.21, "S", key(hip=(-0.36, -0.2, -0.42), pelvis=(94, 0, 6), chest=(64, -2, 9), LF=LF_TURN_FULL, RH=SWING_CUT,
                   RF=((-0.45, -2.05, -2.1), (0.1, -1.65, -1.4), (None, -35)))),
    (0.32, "S", key(hip=(-0.2, -0.26, -0.25), pelvis=(46, -2, 3), chest=(24, -3, 4), LF=LF_TURN_BACK, RH=SWING_SIDE, RF=((0.35, -2.6, -1.0), (0.6, -1.6, -1.2), (None, -12)))),
    (0.5, "L", STANCE),
]

# ミドルキック: 軸足をななめ前へふみこむ（右うでは前・左うでは後ろ）→ かかとを上げて伸び上がりながら体ごと回し、右うでを切ってけり足を走らせる → 回りきって着地
MOTIONS["middleKick"] = [
    (0, "L", key(hip=(-0.05, -0.28, -0.02))),
    (0.08, "L", key(hip=(-0.32, -0.2, -0.32), pelvis=(26, 3, 8), chest=(-6, 0, 6), LF=LF_TURN, LH=SWING_OPEN, RH=SWING_FRONT, RF=((1.2, -1.95, 0.0), (1.1, -1.1, -0.75), (None, -30)))),
    (0.15, "L", key(hip=(-0.42, -0.02, -0.42), pelvis=(90, 0, 28), chest=(58, 4, 20), LF=LF_TURN_FULL, RH=SWING_CUT,
                   RF=((0.0, -0.3, -2.3), (0.1, -0.45, -1.4), (None, -45)))),
    (0.21, "S", key(hip=(-0.42, -0.02, -0.42), pelvis=(112, 0, 26), chest=(82, 4, 18), LF=LF_TURN_FULL, RH=SWING_CUT,
                   RF=((-0.75, -0.4, -2.05), (-0.2, -0.5, -1.35), (None, -45)))),
    (0.35, "S", key(hip=(-0.24, -0.2, -0.25), pelvis=(58, 0, 6), chest=(34, -2, 6), LF=LF_TURN_BACK, RH=SWING_SIDE, RF=((0.25, -2.35, -1.25), (0.45, -1.35, -1.4), (None, -15)))),
    (0.55, "L", STANCE),
]

# 前げり: 軸足でふみこみ、ひざから引き上げ、足のうら全体で押し返す。軸足はかかとを上げて伸び上がり、右手を大きく後ろへふって肩を引く
MOTIONS["teep"] = [
    (0, "L", key(hip=(-0.05, -0.27, 0))),
    (0.08, "L", key(hip=(-0.28, -0.16, -0.3), pelvis=(-2, 4, 0), chest=(-20, 2, 0), LF=LF_STEP, RH=SWING_SIDE, RF=((0.3, -1.45, -0.9), (0.32, -0.35, -1.1), (None, 5)))),
    (0.15, "L", key(hip=(-0.27, -0.04, -0.5), pelvis=(22, 12, 0), chest=(-20, 14, 0), LF=LF_RISE, RH=SWING_BACK,
                   RF=((0.08, -0.35, -2.42), (0.18, -0.4, -1.5), (None, 5)))),
    (0.22, "S", key(hip=(-0.27, -0.04, -0.52), pelvis=(24, 12, 0), chest=(-20, 14, 0), LF=LF_RISE, RH=SWING_BACK,
                   RF=((0.08, -0.38, -2.42), (0.18, -0.42, -1.5), (None, 5)))),
    (0.33, "S", key(hip=(-0.22, -0.16, -0.25), pelvis=(0, 3, 0), chest=(-20, 0, 0), LF=LF_STEP, RH=SWING_SIDE, RF=((0.35, -1.6, -0.85), (0.38, -0.55, -1.1), (None, 10)))),
    (0.5, "L", STANCE),
]

# ひざげり: 軸足でふみこみ、ひざを伸ばして伸び上がる（腰は反らない）。けり足はつま先を伸ばしてひざをたたみ、右手を大きく後ろへふる（胴の高さ。頭はねらわない）
MOTIONS["knee"] = [
    (0, "L", key(hip=(-0.05, -0.28, 0), chest=(-20, -5, 0))),
    (0.08, "L", key(hip=(-0.24, -0.18, -0.28), pelvis=(0, 1, 0), chest=(-16, 0, 0), LF=LF_STEP, RH=SWING_SIDE,
                   RF=((0.5, -2.15, 0.1), (0.5, -1.25, -0.7), (None, -30)))),
    (0.15, "L", key(hip=(-0.27, 0.02, -0.52), pelvis=(24, 10, 0), chest=(-18, 9, 0), LF=LF_RISE, RH=SWING_BACK,
                   RF=((0.32, -1.5, -1.05), (0.3, -0.25, -1.75), (None, -44)))),
    (0.21, "S", key(hip=(-0.27, 0.02, -0.52), pelvis=(25, 10, 0), chest=(-18, 9, 0), LF=LF_RISE, RH=SWING_BACK,
                   RF=((0.32, -1.46, -1.05), (0.3, -0.2, -1.75), (None, -44)))),
    (0.32, "S", key(hip=(-0.18, -0.16, -0.26), pelvis=(-2, 3, 0), chest=(-20, 2, 0), LF=LF_STEP, RH=SWING_SIDE, RF=((0.45, -1.95, -0.45), (0.45, -0.9, -1.1), (None, -25)))),
    (0.45, "L", STANCE),
]

# ハイキック（スマッシュ）: 沈んでためる → ななめ前へふみこむ → かかとを上げて伸び上がりながら体ごと回す → 右うでを切って高くけり、回りきって着地
MOTIONS["highKick"] = [
    (0, "S", key(hip=(0, -0.26, 0))),
    (0.13, "S", key(hip=(0.1, -0.45, 0.08), pelvis=(-38, -5, 0), chest=(-52, -8, -4), LH=SWING_OPEN, RH=SWING_FRONT)),
    (0.22, "L", key(hip=(-0.34, -0.14, -0.3), pelvis=(38, 6, 18), chest=(8, 4, 12), LF=LF_TURN, RH=ch((0.9, 1.0, -1.1), (1.35, 0.9, -0.3)), RF=((1.4, -1.0, -0.85), (0.75, -0.2, -1.25), (None, -35)))),
    (0.3, "L", key(hip=(-0.44, 0.06, -0.36), pelvis=(97, 0, 54), chest=(64, 8, 38), head=(0, -4, 10), LF=LF_TURN_FULL, RH=SWING_CUT,
                   RF=((-0.05, 0.8, -1.75), (-0.05, 0.15, -1.15), (None, -45)))),
    (0.37, "S", key(hip=(-0.44, 0.06, -0.36), pelvis=(120, 0, 50), chest=(90, 8, 34), head=(10, -4, 10), LF=LF_TURN_FULL, RH=SWING_CUT,
                   RF=((-0.85, 0.6, -1.55), (-0.4, 0.05, -1.05), (None, -45)))),
    (0.55, "S", key(hip=(-0.28, -0.16, -0.25), pelvis=(66, 2, 12), chest=(42, 0, 10), LF=LF_TURN_BACK, RH=SWING_SIDE, RF=((0.2, -2.1, -1.35), (0.35, -1.1, -1.4), (None, -20)))),
    (0.72, "S", key(hip=(-0.05, -0.34, 0), pelvis=(-12, -4, 0), chest=(-18, -6, 0))),
    (0.9, "L", STANCE),
]

# ---- 当たったとき・ふっとび（MOTION-BIO-001。敵も味方も同じ動き） ----
# 軽い当たり: 胸が先に押され、頭はおくれてついてくる。両手はガードからはなれず、すぐもどる（上の体だけ。歩きながらでも足はすべらない）
MOTIONS["hitLight"] = [
    (0, "L", STANCE),
    (0.05, "S", key(chest=(-22, 12, 4), head=(0, -14, 0))),
    (0.1, "S", key(chest=(-24, 9, 3), head=(4, 10, 3))),
    (0.22, "S", key(chest=(-32, -9, 0), head=(0, -10, 0))),
    (0.35, "L", STANCE),
]
# 強い当たり: 腰が引け、後ろ足でふんばって、ガードへもどる
MOTIONS["hitHeavy"] = [
    (0, "L", STANCE),
    (0.07, "S", key(hip=(0, -0.3, 0.22), pelvis=(-18, 8, 0), chest=(-10, 24, 6), head=(0, -4, 0), LH=ch((0.85, 1.6, -1.3), (1.3, 0.95, -0.6)), RH=ch((0.9, 1.5, -1.25), (1.35, 0.9, -0.55)))),
    (0.16, "S", key(hip=(0, -0.36, 0.3), pelvis=(-18, 7, 0), chest=(-14, 18, 4), head=(6, 18, 4), LH=ch((1.05, 1.4, -1.3), (1.45, 0.85, -0.55)), RH=ch((1.1, 1.3, -1.25), (1.5, 0.8, -0.5)))),
    (0.36, "S", key(hip=(0, -0.4, 0.05), pelvis=(-25, -5, 0), chest=(-32, -13, 0), head=(0, -10, 0))),
    (0.6, "L", STANCE),
]


def air(hip, pelvis, chest, head, LH, RH, LA, RA):
    """空中の形。LA / RA = (足首, ひざの向き, 足首の角度)"""
    return dict(hip=hip, pelvis=pelvis, chest=chest, head=head, LH=LH, RH=RH, LF=(LA[0], LA[1], (None, LA[2])), RF=(RA[0], RA[1], (None, RA[2])))


# 前から当てられて後ろへ飛ぶ: 胴が先に「く」の字に折れ、手足と頭はおくれて前に残る → 体がのびて流れる → 足を下ろして着地にそなえる
FLY_END = 2.4  # 着地の動き（land）で止めるまで、最後の形を続ける
FLY = {"flyBack", "flyFront", "flyTuck"}
MOTIONS["flyBack"] = [
    (0, "L", STANCE),
    (0.06, "S", air((0, 0.0, 0.35), (-8, -14, 0), (-8, -30, 0), (0, -22, 0), ch((0.75, 1.5, -1.5), (1.1, 1.1, -0.75)), ch((0.8, 1.4, -1.5), (1.15, 1.05, -0.7)), ((-0.5, -2.05, -1.3), (-0.55, -1.2, -1.3), -25), ((0.55, -2.25, -1.0), (0.65, -1.4, -1.1), -30))),
    (0.2, "S", air((0, 0.05, 0.2), (-4, 34, 3), (-6, 44, 5), (0, 30, 0), ch((1.6, 2.2, -1.05), (1.65, 1.6, -0.5)), ch((1.7, 2.0, -1.0), (1.7, 1.5, -0.45)), ((-0.6, -1.7, -1.6), (-0.65, -0.75, -1.4), -30), ((0.7, -2.2, -1.2), (0.75, -1.05, -1.25), -35))),
    (0.45, "S", air((0, 0.05, 0.15), (-6, 26, 2), (-10, 32, 3), (0, 14, 0), ch((1.75, 1.55, -1.05), (1.65, 1.1, -0.4)), ch((1.8, 1.4, -1.0), (1.7, 1.05, -0.35)), ((-0.6, -2.2, -1.2), (-0.65, -1.15, -1.25), -20), ((0.7, -2.4, -0.75), (0.8, -1.4, -1.05), -25))),
    (FLY_END, "L", air((0, 0.0, 0.1), (-10, 18, 2), (-14, 22, 2), (0, 4, 0), ch((1.5, 1.35, -1.15), (1.6, 0.9, -0.4)), ch((1.55, 1.25, -1.1), (1.6, 0.85, -0.35)), ((-0.6, -2.45, -0.9), (-0.65, -1.4, -1.2), -10), ((0.7, -2.55, -0.45), (0.8, -1.6, -0.9), -20))),
]
# 後ろから当てられて前へ飛ぶ: 胸が先に出て、頭と手足はおくれて後ろに残る → 両手を前へ出して受け身のかまえ
MOTIONS["flyFront"] = [
    (0, "L", STANCE),
    (0.06, "S", air((0, 0.0, -0.3), (-8, 6, 0), (-8, 20, 0), (0, 26, 0), ch((1.75, 1.0, -0.2), (1.6, 0.9, 0.2)), ch((1.8, 0.95, -0.15), (1.65, 0.9, 0.25)), ((-0.55, -2.55, 0.5), (-0.6, -1.7, -0.3), -30), ((0.6, -2.5, 0.7), (0.65, -1.7, -0.1), -35))),
    (0.2, "S", air((0, 0.05, -0.15), (-4, -30, 0), (-6, -40, 0), (0, -14, 0), ch((0.8, 2.1, -1.3), (1.3, 1.5, -0.7)), ch((0.85, 2.05, -1.3), (1.3, 1.45, -0.7)), ((-0.55, -2.1, 1.2), (-0.6, -1.7, 0.2), -35), ((0.6, -2.0, 1.3), (0.65, -1.7, 0.25), -40))),
    (0.45, "S", air((0, 0.05, -0.1), (-6, -22, 0), (-10, -30, 0), (0, -8, 0), ch((0.8, 1.8, -1.4), (1.3, 1.2, -0.75)), ch((0.85, 1.75, -1.4), (1.3, 1.2, -0.75)), ((-0.55, -2.4, 0.6), (-0.6, -1.6, -0.35), -25), ((0.6, -2.35, 0.85), (0.65, -1.7, -0.1), -30))),
    (FLY_END, "L", air((0, 0.0, 0.0), (-10, -14, 0), (-14, -20, 0), (0, -6, 0), ch((0.85, 1.6, -1.35), (1.35, 0.95, -0.7)), ch((0.9, 1.55, -1.35), (1.35, 0.95, -0.7)), ((-0.55, -2.55, -0.45), (-0.6, -1.5, -0.95), -10), ((0.6, -2.55, 0.2), (0.7, -1.6, -0.6), -20))),
]
# 乗り物や大きな神さまにはねられて回るとき: 体を丸めて回る（回るのは体ごと。サーバーの物理のまま）
TUCK = air((0, 0.15, 0), (0, -22, 0), (0, -48, 0), (0, -62, 0), ch((0.6, 0.35, -1.15), (1.25, 0.65, -0.55)), ch((0.6, 0.35, -1.15), (1.25, 0.65, -0.55)), ((-0.45, -1.8, -0.7), (-0.5, -0.75, -1.6), -20), ((0.45, -1.8, -0.65), (0.5, -0.8, -1.6), -20))
MOTIONS["flyTuck"] = [
    (0, "L", STANCE),
    (0.07, "S", air((0, 0.05, 0.1), (-4, 20, 0), (-6, 36, 0), (0, 40, 0), ch((1.8, 2.0, -0.7), (1.65, 1.6, -0.3)), ch((1.8, 1.9, -0.7), (1.65, 1.55, -0.3)), ((-0.7, -2.4, -0.9), (-0.7, -1.4, -1.1), -30), ((0.75, -2.5, -0.4), (0.8, -1.5, -0.9), -30))),
    (0.24, "S", TUCK),
    (FLY_END, "L", TUCK),
]
# 着地 → 起き上がり → ガード: ひざで受けて深くしずみ、手をガードへもどしながら立つ（0.34 秒。操作はもう もどっている）
MOTIONS["land"] = [
    (0, "S", key(hip=(0, -0.3, 0.05), pelvis=(-20, 6, 0), chest=(-20, 8, 0), head=(0, 0, 0), LH=ch((1.4, 1.35, -1.15), (1.55, 0.9, -0.4)), RH=ch((1.45, 1.25, -1.1), (1.55, 0.85, -0.35)))),
    (0.08, "S", key(hip=(0, -0.78, 0.05), pelvis=(-22, -16, 0), chest=(-26, -32, 0), head=(0, -16, 0), LH=ch((0.95, 1.1, -1.35), (1.4, 0.75, -0.65)), RH=ch((1.0, 1.05, -1.35), (1.4, 0.7, -0.6)))),
    (0.2, "S", key(hip=(0, -0.42, 0), pelvis=(-25, -7, 0), chest=(-30, -14, 0))),
    (0.34, "L", STANCE),
]

# 構え（くり返し）。ひざで小さくリズムを取る
BOB = key(hip=(0, -0.32, 0), chest=(-30, -8, 0), head=(0, -8, 0))
MOTIONS["stance"] = [(0, "S", STANCE), (0.32, "S", BOB), (0.64, "L", STANCE)]
# ---- 神さま・小さい仲間だけが使う形（client/MotionClips → GodShadow。アップロードはしない） ----
# 受ける: 0.15 秒でその形になり、0.3 秒まで続け、0.5 秒で構えにもどる。足はどれも床に付けたまま（check の左足だけ上げる）
def defend(**kw):
    k = key(**kw)
    return [(0, "S", STANCE), (0.15, "S", k), (0.3, "S", k), (0.5, "L", STANCE)]


# ブロック: 両うでを顔の前で立てて、あごを引き、ひざをゆるめる
MOTIONS["block"] = defend(hip=(0, -0.32, 0.05), chest=(-28, -12, 0), head=(0, -14, 0), LH=ch((0.32, 2.15, -0.95), (0.8, 1.15, -0.95)), RH=ch((0.32, 2.15, -0.95), (0.8, 1.15, -0.95)))
# スウェー: 後ろ足に体重をのせ、腰から上をうしろへ引く
MOTIONS["sway"] = defend(hip=(0.05, -0.36, 0.3), pelvis=(-28, 6, 0), chest=(-34, 20, 0), head=(0, 4, 0), RF=RF_LOAD)
# ダッキング: 両ひざを深く曲げて体を下げ、横へかわす
MOTIONS["duck"] = defend(hip=(-0.1, -0.75, 0), pelvis=(-22, -12, 0), chest=(-18, -30, 12), head=(0, -8, 6))
# すねで受ける: 左のひざを上げ、右足で立つ
MOTIONS["check"] = defend(hip=(0.3, -0.18, 0.12), pelvis=(-15, 4, 0), chest=(-22, -4, 0), LH=ch((0.4, 1.95, -1.05), (0.95, 1.0, -0.8)), LF=((-0.55, -1.5, -0.75), (-0.75, -0.55, -1.0), (None, -15)))
# ふみつけ（子をおそう神さま）: 右のひざを高く上げてから、まっすぐ下へふむ。足は構えの場所へもどる
MOTIONS["stomp"] = [
    (0, "S", STANCE),
    (0.22, "L", key(hip=(-0.3, -0.12, 0.05), pelvis=(-5, 8, 0), chest=(-8, 12, -4), LH=ch((1.3, 1.5, -0.9), (1.6, 0.8, -0.3)), RH=ch((1.4, 1.5, -0.7), (1.6, 0.8, -0.2)), RF=((0.6, -1.1, -0.75), (0.6, -0.15, -0.95), (None, 5)))),
    (0.3, "S", key(hip=(0.05, -0.45, -0.05), pelvis=(-22, -8, 0), chest=(-26, -16, 0), LH=ch((1.2, 0.8, -0.8), (1.6, 0.7, -0.2)), RH=ch((1.2, 0.8, -0.8), (1.6, 0.7, -0.2)))),
    (0.4, "S", key(hip=(0.03, -0.5, -0.05), pelvis=(-24, -8, 0), chest=(-28, -18, 0))),
    (0.6, "L", STANCE),
]
# あお向けにねた形（小さい仲間がたおれた時）: 両うでを開き、ひざを少し立てる
_LIE = air((0, 0, 0), (0, 0, 0), (0, 4, 0), (0, -8, 0), ch((2.1, 0.4, -0.55), (1.6, 0.85, -0.1)), ch((2.1, 0.4, -0.55), (1.6, 0.85, -0.1)), ((-0.65, -2.3, 0.3), (-0.6, -1.5, -1.4), 0), ((0.65, -2.65, 0.32), (0.6, -1.7, -1.0), 0))
MOTIONS["lie"] = [(0, "L", _LIE), (1, "L", _LIE)]

LOOPED = {"stance", "stanceMove"}

LEGS = {"LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot"}
# パンチは「上半身と腰」と「足」に分ける。歩きながら打つときは足の動きを出さず、歩きのまま打つ（足がすべって見えないように）
SPLIT = ["jab", "straight", "hook", "uppercut", "land"]
UPPER_ONLY = {"hitLight"}  # 胸から上だけ（歩いている足・腰にさわらない）
MOVE_PARTS = {"UpperTorso", "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand"}


def clean(pose):
    return {p: [round(float(v), 2 if i >= 3 else 1) + 0.0 for i, v in enumerate(a)] for p, a in sorted(pose.items())}


# ---- キーの間のつなぎ（MOTION-BIO-001） ----
# 技ごと: hit = 当たる秒（Config.SMASH.COMBAT.WINDUP と同じ）・follow = ふりぬいた所の秒・lead = 腰が手足より先に着く秒・
# turn = 当たったあとも腰・胸が回りつづける度（腰, 胸）
CHAIN = {
    "jab": dict(hit=0.08, follow=0.12, lead=0.022, turn=(-3, -6)),
    "straight": dict(hit=0.08, follow=0.13, lead=0.026, turn=(5, 9)),
    "hook": dict(hit=0.08, follow=0.14, lead=0.024, turn=(-5, -9)),
    "uppercut": dict(hit=0.08, follow=0.15, lead=0.026, turn=(3, 5)),
    "lowKick": dict(hit=0.15, follow=0.21, lead=0.035, turn=(0, 0)),
    "middleKick": dict(hit=0.15, follow=0.21, lead=0.035, turn=(0, 0)),
    "teep": dict(hit=0.15, follow=0.22, lead=0.03, turn=(0, 0)),
    "knee": dict(hit=0.15, follow=0.21, lead=0.03, turn=(0, 0)),
    "highKick": dict(hit=0.3, follow=0.37, lead=0.045, turn=(0, 0)),
    "stomp": dict(hit=0.3, follow=0.4, lead=0.03, turn=(0, 0)),
}
FPS = 40  # 書き出すコマの細かさ（1 秒に）
FPS_AIR = 25  # 空中（ふっとび）は少し粗く。最後の形が続くところはキー 2 つだけ


def times_of(name, keys):
    """キーの時刻は必ず入れ、間を 1/FPS 秒より細かくうめる"""
    ts = [k[0] for k in keys]
    out = []
    for a, b in zip(ts, ts[1:]):
        n = 1 if b == FLY_END else max(1, int(math.ceil((b - a) * (FPS_AIR if name in FLY else FPS) - 1e-6)))
        out += [a + (b - a) * i / n for i in range(n)]
    return [round(t, 4) for t in out + [ts[-1]]]


def warp(t, c, end, share):
    """体の中心（share = 1 足と腰・0.5 胸・0 手足）の時刻: 当たる前は先に進み、もどる時も足と腰が先（「手だけでなく、足から戻す」）"""
    if not c or share == 0:
        return t
    d = c["lead"] * share
    mid = (c["follow"] + end) / 2
    return float(np.interp(t, [0, c["hit"] - d, c["follow"], mid - d, end], [0, c["hit"], c["follow"], mid, end]))


def channels(name, keys):
    """キーの形 → 部分ごとの曲線（行きすぎない 3 次の曲線・両はしは止まる）"""
    c = CHAIN.get(name)
    ts = np.array([k[0] for k in keys], dtype=float)

    def curve(rows):
        rows = np.array(rows, dtype=float)
        if len(ts) == 1:
            return lambda t: rows[0]
        f = PchipInterpolator(ts, rows, axis=0)
        return lambda t: f(np.clip(t, ts[0], ts[-1]))

    ks = [k[2] for k in keys]
    pel, che = [list(k["pelvis"]) for k in ks], [list(k["chest"]) for k in ks]
    if c:
        for i, t in enumerate(ts):
            if abs(t - c["follow"]) < 1e-6:
                pel[i][0] += c["turn"][0]
                che[i][0] += c["turn"][1]
    out = {"hip": curve([k["hip"] for k in ks]), "pelvis": curve(pel), "chest": curve(che), "head": curve([k.get("head", (0, -8, 0)) for k in ks])}
    out["ts"], out["ks"] = ts, ks
    return out


def hand_of(k, side, pelvis, chest, hip):
    """手とひじの行き先。構えの手（None）は、そのコマの胸から見たほおの横"""
    h = k[side + "H"]
    if h is not None and len(h) == 2:
        return V(*h[0]), V(*h[1])
    s = -1 if side == "L" else 1
    rp, rc = body(*pelvis), body(*chest)
    waist = V(0, -1, 0) + hip + rp @ V(0, 0.4005, 0)
    return tuple(waist + rc @ V(s * x, y, z) for x, y, z in h[:2]) if h else guard(waist, chest, s)


def smooth(u):
    return u * u * (3 - 2 * u)


def sample(name, keys, ch, t):
    """時刻 t の形（solve に渡す）"""
    c, ts, ks = CHAIN.get(name), ch["ts"], ch["ks"]
    end = ts[-1]
    # 体重の移動と腰がいちばん先、つぎに胸、手足は時刻どおり（当たる秒にちょうどのびる）
    tp, tc = warp(t, c, end, 1), warp(t, c, end, 0.5)
    k = dict(hip=ch["hip"](tp), pelvis=ch["pelvis"](tp), chest=ch["chest"](tc), head=ch["head"](t))
    i = min(int(np.searchsorted(ts, t, side="right")) - 1, len(ts) - 2)
    a, b = ks[i], ks[i + 1]
    u = (t - ts[i]) / (ts[i + 1] - ts[i])
    ease = keys[i][1]
    hit = c and abs(ts[i + 1] - c["hit"]) < 1e-6
    # 打つところは だんだん速く（むちのように最後に速い）・もどりは なめらかに
    e = u ** (1.1 if name == "teep" else 1.5) if hit else (smooth(u) if ease == "S" else u)
    for side in "LR":
        ha, hb = (hand_of(x, side, k["pelvis"], k["chest"], k["hip"]) for x in (a, b))
        if a[side + "H"] is None and b[side + "H"] is None:
            k[side + "H"] = None
        else:
            k[side + "H"] = (ha[0] + (hb[0] - ha[0]) * e, ha[1] + (hb[1] - ha[1]) * e)
        fa, fb = a[side + "F"], b[side + "F"]
        if isinstance(fa, Plant) and isinstance(fb, Plant):
            # 床に付けた足: かかとの返しは腰と同じだけ先に。場所が変わる（ふみこむ）ときだけ、少しうかせて運ぶ
            j = min(int(np.searchsorted(ts, tp, side="right")) - 1, len(ts) - 2)
            pa, pb = ks[j][side + "F"], ks[j + 1][side + "F"]
            if not (isinstance(pa, Plant) and isinstance(pb, Plant)):
                pa, pb, v = fa, fb, u
            else:
                v = (tp - ts[j]) / (ts[j + 1] - ts[j])
            v = smooth(min(1, max(0, v)))
            m = Plant(pa.ball + (pb.ball - pa.ball) * v, pa.yaw + (pb.yaw - pa.yaw) * v, pa.heel + (pb.heel - pa.heel) * v, pa.knee + (pb.knee - pa.knee) * v)
            move = float(np.linalg.norm(pb.ball - pa.ball))
            k[side + "F"] = (m.foot(min(0.1, move * 0.4) * 4 * v * (1 - v)), m.knee, (m.yaw, -m.heel, 0))
        else:
            ends = []
            for f in (fa, fb):
                ends.append((f.foot(), f.knee, (f.yaw, -f.heel, 0), 0, 0) if isinstance(f, Plant) else (V(*f[0]), V(*f[1]), None, 1, f[2][1]))
            pos = ends[0][0] + (ends[1][0] - ends[0][0]) * e
            pos[1] = max(pos[1], G)
            knee = ends[0][1] + (ends[1][1] - ends[0][1]) * e
            face = ends[0][2] or ends[1][2] or (0, 0, 0)
            w = ends[0][3] + (ends[1][3] - ends[0][3]) * e
            pitch = ends[0][4] if ends[1][3] == 0 else (ends[1][4] if ends[0][3] == 0 else ends[0][4] + (ends[1][4] - ends[0][4]) * e)
            k[side + "F"] = (pos, knee, face, w, pitch)
    return k


def single(k):
    """キー 1 つだけを解く（歩いているときの構え）"""
    k = dict(k)
    for side in "LR":
        f = k[side + "F"]
        if isinstance(f, Plant):
            k[side + "F"] = (f.foot(), f.knee, (f.yaw, -f.heel, 0))
    return k


def build_one(name):
    keys = MOTIONS[name]
    ch, frames, memo, report = channels(name, keys), [], {}, []
    for t in times_of(name, keys):
        log = []
        # 足の骨の向きを前のコマに近づける強さ。終わりの前に 0 にして、構えにぴったりもどす
        memo["keep"] = 0.6 * min(1, max(0, (keys[-1][0] - 0.05 - t) / 0.12))
        pose = clean(solve(sample(name, keys, ch, t), log, memo))
        frames.append([t, {p: a for p, a in pose.items() if name not in UPPER_ONLY or p in MOVE_PARTS}, "L"])
        report.extend((name, t, part, err) for part, err in log if err > 0.08)
    return {"length": keys[-1][0], "frames": frames}, report


def build_all(report=None):
    specs = {}
    with ProcessPoolExecutor(4) as pool:  # 動きどうしは関係がないので、4 つずつ同時に計算する
        for name, (spec, bad) in zip(MOTIONS, pool.map(build_one, MOTIONS)):
            specs[name] = spec
            if report is not None:
                report.extend(bad)
    # 歩いているときの構え: 腰と足は歩きのまま、胸から上だけ（腰が正面を向いているものとして作り直す）
    k = key(hip=(0, 0, 0), pelvis=(0, 0, 0), chest=(-12, -4, 0), LH=((-0.95, 1.4, -0.95), (-1.2, 0.3, -0.9)), RH=((0.98, 1.42, -0.62), (1.2, 0.3, -0.6)))
    pose = {p: a for p, a in clean(solve(single(k), [])).items() if p in MOVE_PARTS}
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
        "-- P1-MOTION-005・MOTION-BIO-001: パンチ・キック・構え・のけぞり・ふっとびの動き。scripts/combat_motion_poses.py が書き出す。手で書きかえない。",
        "-- 短い書き方: { 長さ, くり返すか, \"部品の名前（空白で区切る）\", { { 秒, 数... }, ... } }。数は部品の順に X・Y・Z（度）。LowerTorso だけ 6 つ（あとの 3 つは位置 studs）。",
        "-- 下の for で、CombatMotionSpecs と同じ書き方（{ 秒, { 部品 = { X, Y, Z } } }）にもどして返す。",
        "local D = {",
    ]
    for name, spec in specs.items():
        parts = sorted(spec["frames"][0][1])
        lines.append('\t%s = { %g, %s, "%s", {' % (name, spec["length"], "true" if spec["loop"] else "false", " ".join(parts)))
        for t, pose, _ in spec["frames"]:
            assert sorted(pose) == parts, name
            lines.append("\t\t{ %g, %s }," % (t, ", ".join("%g" % v for p in parts for v in pose[p])))
        lines.append("\t} },")
    lines += [
        "}",
        "",
        "local out = {}",
        "for name, d in pairs(D) do",
        "\tlocal parts, frames = string.split(d[3], \" \"), {}",
        "\tfor _, row in ipairs(d[4]) do",
        "\t\tlocal pose, i = {}, 2",
        "\t\tfor _, part in ipairs(parts) do",
        "\t\t\tlocal n = if part == \"LowerTorso\" then 6 else 3",
        "\t\t\tpose[part] = table.move(row, i, i + n - 1, 1, {})",
        "\t\t\ti += n",
        "\t\tend",
        "\t\ttable.insert(frames, { row[1], pose, \"L\" })",
        "\tend",
        "\tout[name] = { length = d[1], loop = d[2], frames = frames }",
        "end",
        "return out",
    ]
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")


if __name__ == "__main__":
    report = []
    specs = build_all(report)
    write_luau(specs)
    worst = {}
    for name, t, part, err in report:
        if err > worst.get((name, part), (0, 0))[0]:
            worst[(name, part)] = (err, t)
    for (name, part), (err, t) in worst.items():
        print("とどかない（いちばん大きいコマ）: %s %s %.2f studs（%.2f 秒）" % (name, part, err, t))
    print("書き出し:", len(specs), "個 →", os.path.relpath(OUT, ROOT))
