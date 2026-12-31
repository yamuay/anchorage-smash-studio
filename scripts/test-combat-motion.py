"""MOTION-BIO-001: パンチ・キック・のけぞり・ふっとびの動きを数で確かめる（Roblox の外）。

使い方（リポジトリの直下で）: python scripts/test-combat-motion.py
書き出してある CombatMotionStrikes.luau を読み、標準の R15 の寸法で手足の場所を計算して、次を見る:
  1. はじめと終わりが構え（ガードにもどる）  2. 床に付けた足がすべらない・床にめりこまない
  3. 当たる秒（Config の WINDUP）に手足がいちばん遠くへのびる  4. 速さが最大になる順番が 腰 → 手足（運動連鎖）
  5. 関節が動くはんいの中  6. コマの間で関節がとばない
"""
import math
import os
import re
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from combat_motion_poses import BALL, G, LIMITS, OUT, V, angles  # noqa: E402

CONTACT = {"jab": ("LeftHand", 0.08), "straight": ("RightHand", 0.08), "hook": ("LeftHand", 0.08), "uppercut": ("RightHand", 0.08),
           "lowKick": ("RightFoot", 0.15), "middleKick": ("RightFoot", 0.15), "teep": ("RightFoot", 0.15), "knee": ("RightLowerLeg", 0.15), "highKick": ("RightFoot", 0.3)}
SUPPORT = {"jab": "R", "straight": "LR", "hook": "LR", "uppercut": "LR", "lowKick": "L", "middleKick": "L", "teep": "L", "knee": "L", "highKick": "L", "land": "LR", "hitHeavy": "LR", "block": "LR", "sway": "LR", "duck": "LR", "check": "R", "stomp": "L"}

STEPS = {"lowKick": (0.07, 0.21), "middleKick": (0.08, 0.21), "teep": (0.08, 0.22), "knee": (0.08, 0.21), "highKick": (0.22, 0.37)}  # 軸足が動かない間（秒）


def load(path=OUT):
    specs = {}
    text = open(path, encoding="utf-8").read()
    for name, length, _, parts, body in re.findall(r'^\t(\w+) = \{ ([\d.]+), (\w+), "([^"]+)", \{\n(.*?)^\t\} \},', text, re.S | re.M):
        parts, frames = parts.split(), []
        for row in re.findall(r"\{ ([^}]+) \}", body):
            v, i, pose = [float(x) for x in row.split(",")], 1, {}
            for p in parts:
                n = 6 if p == "LowerTorso" else 3
                pose[p] = v[i:i + n]
                i += n
            assert i == len(v), name
            frames.append((v[0], pose))
        specs[name] = (float(length), frames)
    return specs


def fk(pose):
    """部品の名前 → 関節の場所と向き"""
    a = lambda p: angles(*(pose.get(p) or [0, 0, 0])[:3])
    root = V(0, -1, 0) + V(*(pose.get("LowerTorso") or [0] * 6)[3:6])
    out = {"LowerTorso": (root, a("LowerTorso"))}
    rp = out["LowerTorso"][1]
    waist, rc = root + rp @ V(0, 0.4005, 0), rp @ a("UpperTorso")
    out["UpperTorso"], out["Head"] = (waist, rc), (waist + rc @ V(0, 1.6, 0), rc @ a("Head"))
    for side, s in (("Left", -1), ("Right", 1)):
        j = waist + rc @ V(s * 0.9716, 1.4465, 0)
        ru = rc @ a(side + "UpperArm")
        e = j + ru @ V(s * 0.5005, -0.7738, 0)
        rl = ru @ a(side + "LowerArm")
        out[side + "UpperArm"], out[side + "LowerArm"] = (j, ru), (e, rl)
        out[side + "Hand"] = (e + rl @ V(0, -0.8070, 0), rl)
        j = root + rp @ V(s * 0.4979, 0, 0)
        ru = rp @ a(side + "UpperLeg")
        kn = j + ru @ V(0, -0.9207, 0)
        rl = ru @ a(side + "LowerLeg")
        an = kn + rl @ V(0, -1.0097, 0)
        out[side + "UpperLeg"], out[side + "LowerLeg"], out[side + "Foot"] = (j, ru), (kn, rl), (an, rl @ a(side + "Foot"))
    return out


def turn(a, b):  # 2 つの向きの間の角度（度）
    return math.degrees(math.acos(max(-1, min(1, (np.trace(a.T @ b) - 1) / 2))))


def merged(specs, name):
    length, frames = specs[name]
    legs = specs.get(name + "Legs")
    return length, [(t, {**p, **(legs[1][i][1] if legs else {})}) for i, (t, p) in enumerate(frames)]


def main():
    specs, bad = load(), []

    def check(ok, text):
        if not ok:
            bad.append(text)

    stance = specs["stance"][1][0][1]
    config = open(os.path.join(os.path.dirname(OUT), "..", "shared", "CombatMotionConfig.luau"), encoding="utf-8").read()
    lengths = dict(re.findall(r"(\w+) = ([\d.]+)", re.search(r"CombatMotionConfig\.LENGTH = \{(.*?)\}", config).group(1)))
    for name in CONTACT:
        check(abs(float(lengths.get(name, 0)) - specs[name][0]) < 1e-6, f"{name}: CombatMotionConfig.LENGTH とちがう")
    ik = open(os.path.join(os.path.dirname(OUT), "CombatIK.luau"), encoding="utf-8").read()
    plants = {n: (float(a), float(b)) for n, a, b in re.findall(r"(?m)^\t(\w+) = \{.*plant = \{ ([\d.]+), ([\d.]+) \}", ik)}
    check(plants == STEPS, f"CombatIK の足を止める間が STEPS とちがう {plants}")
    for name in [n for n in specs if not n.endswith("Legs") and n != "stanceMove"]:
        length, frames = merged(specs, name)
        k = [(t, fk(p)) for t, p in frames]
        air = name.startswith("fly") or name == "lie"
        check(abs(frames[-1][0] - length) < 1e-6, f"{name}: 長さがちがう")
        if not air:
            off = max(abs(a - b) for p, v in frames[-1][1].items() for a, b in zip(v, stance[p]))
            check(off < 1.5, f"{name}: 終わりが構えでない（{off:.1f}）")
        note = [f"{name:11s}"]
        if name in SUPPORT:
            slide, step = 0, name in STEPS
            for s in SUPPORT[name]:
                balls = np.array([f[{"L": "Left", "R": "Right"}[s] + "Foot"][0] + f[{"L": "Left", "R": "Right"}[s] + "Foot"][1] @ BALL for _, f in k])
                if step:  # ふみこむ技: ふみこみ終わってから、もどり始めるまで（当たる秒をはさむ間）は動かない
                    a, b = STEPS[name]
                    on = np.array([a - 1e-6 <= t <= b + 1e-6 for t, _ in k])
                    slide = max(slide, float(np.linalg.norm((balls[on] - balls[on][0])[:, [0, 2]], axis=1).max()))
                    drag, start = 0, None  # 床に付いている間ごとに、付いた所からのずれを見る（少しずつ引きずるのも見つける）
                    for ball in balls:
                        if ball[1] - (G + BALL[1]) >= 0.01:
                            start = None
                        elif start is None:
                            start = ball
                        else:
                            drag = max(drag, float(np.linalg.norm((ball - start)[[0, 2]])))
                    check(drag < 0.08, f"{name}: 足をうかせずに運んでいる {drag:.2f} studs")
                    walk = np.linalg.norm(np.diff(balls, axis=0)[:, [0, 2]], axis=1)
                    up = np.maximum(balls[1:, 1], balls[:-1, 1]) - (G + BALL[1])
                    check(not ((walk > 0.03) & (up < 0.01)).any(), f"{name}: 床に付いたまま 1 コマで動いている")
                    note.append(f"引きずり {drag:.3f}")
                else:
                    slide = max(slide, float(np.linalg.norm((balls - balls[0])[:, [0, 2]], axis=1).max()))
                check(abs(balls[:, 1] - (G + BALL[1])).max() < (0.12 if step else 0.08), f"{name}: 付けた足が床からはなれる {abs(balls[:, 1] - (G + BALL[1])).max():.2f}")
            check(slide < 0.08, f"{name}: 足がすべる {slide:.2f} studs")
            note.append(f"足のすべり {slide:.3f}")
        if not air and name != "hitLight":
            low = min((f[s + "Foot"][0] + f[s + "Foot"][1] @ v)[1] for _, f in k for s in ("Left", "Right") for v in (V(0, -0.25, -0.5), V(0, -0.25, 0.4)))
            check(low > G - 0.25 - 0.12, f"{name}: 床にめりこむ {G - 0.25 - low:.2f}")
        if name in CONTACT:
            part, hit = CONTACT[name]
            pick = lambda f: float((f[part][0] - f["UpperTorso"][0])[1]) if name in ("uppercut", "knee") else float(-f[part][0][2])
            reach = [(pick(f), t) for t, f in k]
            best = max(reach)[0]
            at = [r for r, t in reach if abs(t - hit) < 1e-3][0]
            check(best - at < (0.35 if name in ("uppercut", "knee") else 0.12), f"{name}: 当たる秒にのびきっていない {at:.2f} / {best:.2f}")
            speed = lambda p, ref: max((turn(a[ref][1].T @ a[p][1], b[ref][1].T @ b[p][1]) if ref else turn(a[p][1], b[p][1])) / (tb - ta) + 1e-9 * -ta for (ta, a), (tb, b) in zip(k, k[1:]) if tb <= hit + 1e-3)
            when = {}
            for label, p in (("腰", "LowerTorso"), ("胸", "UpperTorso"), ("手足", part)):
                v = [(turn(a[p][1], b[p][1]) if p != part else float(np.linalg.norm(b[p][0] - a[p][0]))) / (tb - ta) for (ta, a), (tb, b) in zip(k, k[1:]) if tb <= hit + 1e-3]
                w = np.array(v)
                mids = np.array([(ta + tb) / 2 for (ta, _), (tb, _) in zip(k, k[1:]) if tb <= hit + 1e-3])
                when[label] = float((w * mids).sum() / max(w.sum(), 1e-9))  # 速さの重みをつけた時刻
            check(when["腰"] <= when["手足"] + 0.002, f"{name}: 腰より手足が先に動く {when}")
            note.append("動く時刻 " + " → ".join(f"{a} {b:.3f}" for a, b in when.items()))
        jump = 0
        for (ta, a), (tb, b) in zip(frames, frames[1:]):
            for p in a:
                jump = max(jump, turn(angles(*a[p][:3]), angles(*b[p][:3])))
        check(jump < 100, f"{name}: コマの間で関節がとぶ {jump:.0f} 度")
        for _, p in frames:
            for s in ("Left", "Right"):
                e, kn = p[s + "LowerArm"][0], p.get(s + "LowerLeg", [-40])[0]
                check(LIMITS["elbow"][0] - 0.1 <= e <= LIMITS["elbow"][1] + 0.1, f"{name}: ひじ {e}")
                check(LIMITS["knee"][0] - 0.1 <= kn <= LIMITS["knee"][1] + 0.1, f"{name}: ひざ {kn}")
            check(abs(p["UpperTorso"][1]) <= LIMITS["waist"] + 0.5, f"{name}: 腰のひねり {p['UpperTorso'][1]}")
        note.append(f"コマの間の最大の回り {jump:.0f} 度")
        print(" / ".join(note))
    for b in dict.fromkeys(bad):
        print("FAIL", b)
    print("PASS" if not bad else f"FAIL {len(set(bad))} 件")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
