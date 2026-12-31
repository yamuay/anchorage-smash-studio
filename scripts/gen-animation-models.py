"""P1-MOTION-002: src/client/CombatMotionSpecs.luau から、アップロード用のアニメーション（KeyframeSequence）を作る。

使い方（リポジトリの直下で）:
    python scripts/gen-animation-models.py
    → assets/animations/src/<名前>/<名前>.model.json と default.project.json を書き、
      rojo build で assets/animations/<名前>.rbxm を作る（Rojo のパスは環境変数 ROJO か C:\\Users\\aston\\tools\\rojo\\rojo.exe）。

CombatMotion.luau の buildAnimation と同じ形（Pose の親子・使う部品は全キーフレームに Pose・回転は CFrame.Angles(X, Y, Z)）にする。
Luau の表は、このファイルの決まった書き方（merge(...)・{ 秒, { 部品 = { X, Y, Z } } }）だけを読む簡単な変換で、汎用の Luau パーサーではない。
"""
import json
import math
import os
import re
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import combat_motion_poses  # noqa: E402  P1-MOTION-005: 打撃と構えの元データ

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SPECS = os.path.join(ROOT, "src", "client", "CombatMotionSpecs.luau")
OUT = os.path.join(ROOT, "assets", "animations")
ROJO = os.environ.get("ROJO", r"C:\Users\aston\tools\rojo\rojo.exe")
NAMES = ["jab", "straight", "hook", "uppercut", "lowKick", "middleKick", "teep", "knee", "highKick", "hitLight", "hitHeavy",
         "flyBack", "flyFront", "flyTuck", "land", "landLegs",  # MOTION-BIO-001: ふっとび・着地
         "bow", "guts", "clap",  # P1-MOTION-004: 見せるだけの動き
         # P1-MOTION-005: パンチの足の動きと構え
         "jabLegs", "straightLegs", "hookLegs", "uppercutLegs", "stance", "stanceMove",
         "gloveTouch",  # P2-BOW-001: 試合の始まりのグローブタッチ（アップロード前）
         "wai", "waikru"]  # P2-WAIKRU-001: ワイとワイクルー
PARENT = {
    "LowerTorso": "HumanoidRootPart", "UpperTorso": "LowerTorso", "Head": "UpperTorso",
    "RightUpperArm": "UpperTorso", "RightLowerArm": "RightUpperArm", "RightHand": "RightLowerArm",
    "LeftUpperArm": "UpperTorso", "LeftLowerArm": "LeftUpperArm", "LeftHand": "LeftLowerArm",
    "RightUpperLeg": "LowerTorso", "RightLowerLeg": "RightUpperLeg", "RightFoot": "RightLowerLeg",
    "LeftUpperLeg": "LowerTorso", "LeftLowerLeg": "LeftUpperLeg", "LeftFoot": "LeftLowerLeg",
}


def load_specs():
    lines = []
    for line in open(SPECS, encoding="utf-8"):
        if line.lstrip().startswith("--"):
            continue
        lines.append(re.sub(r"\s--\s.*$", "", line.rstrip("\n")))
    s = "\n".join(lines)
    s = re.sub(r"^for name, spec in pairs.*$", "", s, flags=re.M)  # 打撃と構えは combat_motion_poses から読む
    s = re.sub(r"local function merge\(\.\.\.\).*?\nend\n", "", s, flags=re.S)
    s = s.replace("local ", "").replace("return S", "")
    s = re.sub(r"S\.(\w+) = ", r'S["\1"] = ', s)
    s = re.sub(r"(\b[A-Za-z]\w*) = (?=[\{\d-])", r'"\1": ', s)
    for top in ("GUARD_L", "GUARD_R", "WAI", "WAI_BOW", "S"):
        s = s.replace('"%s": ' % top, "%s = " % top)

    def rec(t):
        r, i = "", 0
        while i < len(t):
            if t[i] == "{":
                depth, j = 0, i
                while True:
                    if t[j] == "{":
                        depth += 1
                    elif t[j] == "}":
                        depth -= 1
                        if depth == 0:
                            break
                    j += 1
                inner = t[i + 1:j]
                d, is_dict = 0, False
                for c in inner:
                    if c == "{":
                        d += 1
                    elif c == "}":
                        d -= 1
                    elif c == '"' and d == 0:
                        is_dict = True
                        break
                body = rec(inner)
                r += ("{" + body + "}") if is_dict or not inner.strip() else ("[" + body + "]")
                i = j + 1
            else:
                r += t[i]
                i += 1
        return r

    def merge(*tables):
        out = {}
        for t in tables:
            out.update(t)
        return out

    ns = {"merge": merge}
    exec(rec(s), ns)  # 自分のリポジトリのファイルだけを読む（外部の入力ではない）
    specs = ns["S"]
    specs.update(combat_motion_poses.build_all())
    return specs


def angles(rx, ry, rz):
    rx, ry, rz = map(math.radians, (rx, ry, rz))
    cx, sx, cy, sy, cz, sz = math.cos(rx), math.sin(rx), math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz)
    a = [[1, 0, 0], [0, cx, -sx], [0, sx, cx]]
    b = [[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]
    c = [[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]]
    mm = lambda p, q: [[sum(p[i][k] * q[k][j] for k in range(3)) for j in range(3)] for i in range(3)]
    return mm(mm(a, b), c)  # CFrame.Angles(rx, ry, rz) = Rx * Ry * Rz（行ごと）


def build(name, spec):
    used = set()
    frames = [(f[0], f[1], f[2] if len(f) > 2 else "L") for f in spec["frames"]]
    for _, frame, _ in frames:
        used.update(k for k in frame if k in PARENT)
    keyframes = []
    for t, frame, ease in frames:
        poses = {}

        def pose(part):
            if part in poses:
                return poses[part]
            p = {"Name": part, "ClassName": "Pose", "Properties": {"Weight": 0.0, "CFrame": {"CFrame": {"position": [0, 0, 0], "orientation": [[1, 0, 0], [0, 1, 0], [0, 0, 1]]}}}, "Children": []}
            poses[part] = p
            if part in PARENT:
                pose(PARENT[part])["Children"].append(p)
            return p

        root = pose("HumanoidRootPart")
        for part in sorted(used):
            p = pose(part)
            a = list(frame.get(part, [0, 0, 0]))
            p["Properties"]["Weight"] = 1.0
            p["Properties"]["CFrame"] = {"CFrame": {"position": a[3:6] or [0, 0, 0], "orientation": angles(*a[:3])}}
            if ease == "S":  # CombatMotion.luau の buildAnimation と同じ（CubicV2・InOut）
                p["Properties"]["EasingStyle"] = {"Enum": 5}
                p["Properties"]["EasingDirection"] = {"Enum": 2}
        keyframes.append({"Name": "Keyframe", "ClassName": "Keyframe", "Properties": {"Time": float(t)}, "Children": [root]})
    return {"ClassName": "KeyframeSequence", "Properties": {"Loop": bool(spec.get("loop")), "Priority": {"Enum": 2 if spec.get("loop") else 5}}, "Children": keyframes}


def main():
    specs = load_specs()
    for name in NAMES:
        d = os.path.join(OUT, "src", name)
        os.makedirs(d, exist_ok=True)
        json.dump(build(name, specs[name]), open(os.path.join(d, name + ".model.json"), "w"))
        json.dump({"name": "ANCH_" + name, "tree": {"$path": name + ".model.json"}}, open(os.path.join(d, "default.project.json"), "w"))
        r = subprocess.run([ROJO, "build", d, "-o", os.path.join(OUT, name + ".rbxm")], capture_output=True, text=True)
        print(name, "OK" if r.returncode == 0 else "FAIL " + r.stderr.strip()[-200:])
        if r.returncode != 0:
            sys.exit(1)


if __name__ == "__main__":
    main()
