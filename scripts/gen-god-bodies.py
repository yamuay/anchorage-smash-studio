#!/usr/bin/env python3
"""新しい神さまの体の表を作る（GODS-UNIQUE-001）。

元:
  assets/meshes/gods/kit/uploaded.json   … Roblox に上げた Model と色の画像の id（{ "<id>": { "model": n, "texture": n } }）
  assets/meshes/gods/kit/out/<id>_r15_skin.json … god_kit.py が書いた関節（Blender の向き）
作るもの:
  src/shared/GodBodies.json … { "<id>": { "model": n, "texture": n, "joints": { 名前: [x, y, z] } } }
  関節は Roblox の向き（x → -x、z → 上 y、y → z。TownGodsService の JOINTS と同じ直し方）。

使い方: python scripts/gen-god-bodies.py          （作り直す）
        python scripts/gen-god-bodies.py --check  （表が古ければ 1 で終わる・CI）
"""
import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KIT = os.path.join(ROOT, "assets", "meshes", "gods", "kit")
OUT = os.path.join(ROOT, "src", "shared", "GodBodies.json")
JOINT_NAMES = ["Root", "Waist", "Neck", "LeftShoulder", "LeftElbow", "LeftWrist", "RightShoulder", "RightElbow", "RightWrist",
               "LeftHip", "LeftKnee", "LeftAnkle", "RightHip", "RightKnee", "RightAnkle"]


def build():
    path = os.path.join(KIT, "uploaded.json")
    uploaded = {}
    if os.path.exists(path):
        with open(path, encoding="utf-8") as f:
            uploaded = json.load(f)
    with open(os.path.join(KIT, "god_specs.json"), encoding="utf-8") as f:
        specs = json.load(f)
    bodies = {}
    bad = []
    for gid in sorted(uploaded):
        if gid.startswith("_"):
            continue
        row = uploaded[gid]
        if gid not in specs:
            bad.append(f"{gid}: god_specs.json にない")
            continue
        if not (isinstance(row.get("model"), int) and isinstance(row.get("texture"), int)):
            bad.append(f"{gid}: model と texture は数（Roblox の id）")
            continue
        jp = os.path.join(KIT, "out", gid + "_r15_skin.json")
        if not os.path.exists(jp):
            bad.append(f"{gid}: 関節の json がない（{os.path.relpath(jp, ROOT)}）")
            continue
        with open(jp, encoding="utf-8") as f:
            joints = json.load(f)["joints"]
        missing = [n for n in JOINT_NAMES if n not in joints]
        if missing:
            bad.append(f"{gid}: 関節が足りない {missing}")
            continue
        bodies[gid] = {
            "model": row["model"],
            "texture": row["texture"],
            "joints": {n: [round(-joints[n][0], 3), round(joints[n][2], 3), round(joints[n][1], 3)] for n in JOINT_NAMES},
        }
    # Codex A1 P2: 名簿が ON のときは、名簿の kit の神さまに 1 柱も体がぬけていてはいけない（黙って名簿から減るのをふせぐ）
    cfg = open(os.path.join(ROOT, "src", "shared", "Config.luau"), encoding="utf-8").read()
    i = cfg.find("ROSTER = {")
    roster_on = i >= 0 and "ENABLED = true" in cfg[i:i + 200]
    if roster_on:
        with open(os.path.join(ROOT, "src", "shared", "GodRoster.json"), encoding="utf-8") as f:
            roster = json.load(f)["gods"]
        for g in roster:
            if g.get("body") == "kit" and g["id"] not in bodies:
                bad.append(f"{g['id']}: 名簿が ON なのに体がない（uploaded.json と out/ の関節を足す）")
    text = json.dumps({"_comment": "scripts/gen-god-bodies.py が作る（手で直さない）。GODS-UNIQUE-001 の Blender の体",
                       "bodies": bodies}, ensure_ascii=False, indent=1) + "\n"
    return text, bad


def main():
    text, bad = build()
    count = len(json.loads(text)["bodies"])
    for line in bad:
        print("NG: " + line)
    if bad:
        return 1
    if "--check" in sys.argv:
        old = open(OUT, encoding="utf-8").read() if os.path.exists(OUT) else ""
        if old != text:
            print("NG: src/shared/GodBodies.json が古い（python scripts/gen-god-bodies.py で作り直す）")
            return 1
        print(f"OK: 新しい神さまの体の表は新しい（{count} 柱）")
        return 0
    with open(OUT, "w", encoding="utf-8") as f:
        f.write(text)
    print(f"作った: src/shared/GodBodies.json（{count} 柱）")
    return 0


if __name__ == "__main__":
    sys.exit(main())
