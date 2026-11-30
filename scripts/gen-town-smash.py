#!/usr/bin/env python3
"""TOWN-015: 街のモンコンで吹っ飛ばせる「建物」の一覧を作り、確かめる。

書き出すもの: src/shared/TownSmashLayout.json（サーバーの TownSmashService と、Blender の build_fukuoka_town.py が読む）。
座標は街の座標（TownKit と同じ）: x = ジムの扉を出て右（西）が＋・z = 扉から前（南）が＋・y = 高さ。単位は studs。

「建物」の決め方（オーナー 2026-11-30「建物は 10 発で吹っ飛ぶ」・小学 5 年生が楽しいと思う形）:
  - ふつうの家・小さなビル 1 けん ＝ 1 つ（assets/blender/fukuoka_town_layout.csv の KINDS の行。Luau の FukuokaAreas の fill と同じ位置・大きさ）
  - PLATEAU の範囲（天神・博多駅・百道）の建物は入れない（Luau も Blender も、そこには fill の建物を置かない）
  - 駅・ドーム・神社・お寺・タワー・デパート・屋台・舁き山（人が集まる場所・お祭り）は入れない＝こわれない
Blender は、この一覧の建物だけを街のメッシュから外し、1 けんずつ別のメッシュ（Brk_<id>）にして town_breakables.fbx に書き出す。

確かめること（--check。CI でも走らせる）:
  - JSON が、この台本から作ったものと同じか（手で直していないか）
  - id がかさならないか・建物どうしがかさならないか・数が MAX_BUILDINGS 以下か

使い方:
  python scripts/gen-town-smash.py          # JSON を書き出す
  python scripts/gen-town-smash.py --check  # 書き出さずに確かめる（問題があれば 1 で終わる）
外部のライブラリは使わない（CI の Windows ランナーでそのまま動く）。
"""
import csv
import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "src/shared/TownSmashLayout.json"
CSV = ROOT / "assets/blender/fukuoka_town_layout.csv"
PLATEAU = ROOT / "src/shared/PlateauLayout.json"

# csv の name → (id の頭の字, 形)。形は Blender の fill_buildings の kind（building = ビル・house = 家・old = 古い町家）
KINDS = {
    "HakataBldg": ("hb", "building"),
    "HakataHouse": ("hh", "house"),
    "WestHouse": ("wh", "house"),
    "DazaifuHouse": ("dh", "old"),
}
TENJIN_WINDOW = (-50, 62, 44, 140)  # src/server/FukuokaAreas.luau の PLATEAU_WINDOWS[1]
MAX_BUILDINGS = 60  # 1 けん 1 メッシュになるので、スマホの重さを考えて上限


def plateau_windows():
    p = json.loads(PLATEAU.read_text(encoding="utf-8"))
    wins = [TENJIN_WINDOW]
    for key in ("hakata", "momochi"):
        if key in p:
            wins.append(tuple(p[key]["window"]))
    return wins


def in_plateau(x, z, margin, wins):
    return any(w[0] - margin < x < w[1] + margin and w[2] - margin < z < w[3] + margin for w in wins)


def build():
    wins = plateau_windows()
    rows = list(csv.DictReader(CSV.open(encoding="utf-8")))
    out = []
    count = {}
    for r in rows:
        if r["name"] not in KINDS:
            continue
        prefix, shape = KINDS[r["name"]]
        x, z, sx, sy, sz = (float(r[k]) for k in ("x", "z", "sx", "sy", "sz"))
        count[prefix] = count.get(prefix, 0) + 1  # PLATEAU で外した行も数える（番号が、ほかの建物の有無で変わらないように）
        if in_plateau(x, z, max(sx, sz) / 2, wins):
            continue
        # 高さ: 家は屋根が壁より上に出る（house: 屋根のてっぺん = h + 0.5）。ビルは屋上の設備の分 + 1.5
        top = sy + (0.5 if shape != "building" else 1.5)
        out.append({
            "id": "%s%02d" % (prefix, count[prefix]),
            "name": r["name"],
            "area": r["area"],
            "shape": shape,
            "x": round(x, 3), "z": round(z, 3),
            "sx": round(sx, 3), "sz": round(sz, 3),
            "h": round(sy, 3), "top": round(top, 3),
        })
    return {
        "_comment": "TOWN-015: 街のモンコンで吹っ飛ばせる建物（scripts/gen-town-smash.py が書く・手で直さない）。"
                    "x, z = 建物のまん中（街の座標）・sx, sz = 幅と奥行き・h = Luau の当たりの高さ・top = 見た目のてっぺん。"
                    "id は Blender のメッシュの名前 Brk_<id> と同じ",
        "buildings": out,
    }


def check(data):
    errors = []
    ids = [b["id"] for b in data["buildings"]]
    if len(ids) != len(set(ids)):
        errors.append("id がかさなっている")
    if len(ids) > MAX_BUILDINGS:
        errors.append("建物が %d けん（上限 %d）" % (len(ids), MAX_BUILDINGS))
    bs = data["buildings"]
    for i in range(len(bs)):
        for j in range(i + 1, len(bs)):
            a, b = bs[i], bs[j]
            if abs(a["x"] - b["x"]) < (a["sx"] + b["sx"]) / 2 and abs(a["z"] - b["z"]) < (a["sz"] + b["sz"]) / 2:
                errors.append("%s と %s がかさなっている" % (a["id"], b["id"]))
    return errors


def main():
    data = build()
    text = json.dumps(data, ensure_ascii=False, indent=1) + "\n"
    errors = check(data)
    if "--check" in sys.argv:
        if not OUT.exists() or OUT.read_text(encoding="utf-8") != text:
            errors.append("%s が台本と合わない（python scripts/gen-town-smash.py で作り直す）" % OUT.relative_to(ROOT))
        for e in errors:
            print("NG:", e)
        print("buildings:", len(data["buildings"]), "OK" if not errors else "NG")
        sys.exit(1 if errors else 0)
    for e in errors:
        print("NG:", e)
    OUT.write_text(text, encoding="utf-8", newline="\n")
    print("wrote", OUT.relative_to(ROOT), "buildings:", len(data["buildings"]))
    sys.exit(1 if errors else 0)


if __name__ == "__main__":
    main()
