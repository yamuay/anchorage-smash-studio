#!/usr/bin/env python3
"""TOWN-015: 街のモンコンで吹っ飛ばせる「建物」の一覧（src/shared/TownSmashLayout.json）を確かめる。

一覧を書くのは Blender の assets/blender/build_fukuoka_town.py（run() の最後）。建物を 1 けんずつ別のメッシュ（Brk_<id>）に分けたときの
足もとの四角と高さを、そのまま書き出す（手で直さない）。サーバーの TownSmashService はこの四角で、当たり・消す部品・吹っ飛ばす場所を決める。
座標は街の座標（TownKit と同じ）: x = ジムの扉を出て右（西）が＋・z = 扉から前（南）が＋・y = 高さ。単位は studs。

「建物」の決め方（オーナー 2026-11-30 14:14 JST「神社仏閣以外はパンチ・キックで吹っ飛ばせるように」）:
  - 神社・お寺（鳥居・社殿・五重の塔・楼門・本殿・浮見堂）、山、橋、高架、アーケード、舁き山はこわれない
  - そのほかの建物（家・ビル・駅・ドーム・タワー・デパート・屋台・お城のやぐら など）は、1 けん ＝ 1 つ

確かめること（--check。CI でも走らせる）:
  - JSON として読める・"buildings" がある
  - id が名前に使える字だけ・かさならない・数が MAX_BUILDINGS 以下
  - 四角と高さの数がそろっていて、向きが正しい（x0 < x1 など）・大きすぎない
  - 神社・お寺の id・名前が入っていない

使い方:
  python scripts/gen-town-smash.py --check   # 問題があれば 1 で終わる（引数なしでも同じ）
外部のライブラリは使わない（CI の Windows ランナーでそのまま動く）。
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "src/shared/TownSmashLayout.json"

MAX_BUILDINGS = 260  # 1 けん 1 メッシュになるので、スマホの重さを考えて上限
MAX_SIZE = 80  # 1 けんの幅・奥行きの上限（studs）。これより大きいのは、まちがえて街ごと入れたとき
KEYS = ("x0", "x1", "z0", "z1", "y0", "y1")
ID_RE = re.compile(r"^[A-Za-z0-9_]+$")
# こわれない物（神社・お寺など）。id か名前にこの字が入っていたら NG
FORBIDDEN = ("shrine", "temple", "torii", "pagoda", "神社", "お寺", "寺", "鳥居", "社殿", "本殿", "楼門", "五重の塔", "浮見堂")


def check(data):
    errors = []
    bs = data.get("buildings") if isinstance(data, dict) else None
    if not isinstance(bs, list) or not bs:
        return ["buildings が無い"]
    seen = set()
    for b in bs:
        bid = b.get("id")
        if not isinstance(bid, str) or not ID_RE.match(bid):
            errors.append("id が名前に使えない: %r" % (bid,))
            continue
        if bid in seen:
            errors.append("id がかさなっている: %s" % bid)
        seen.add(bid)
        if not isinstance(b.get("label"), str) or not b["label"]:
            errors.append("%s: label が無い" % bid)
        if any(not isinstance(b.get(k), (int, float)) for k in KEYS):
            errors.append("%s: 四角か高さの数が無い" % bid)
            continue
        if not (b["x0"] < b["x1"] and b["z0"] < b["z1"] and b["y0"] < b["y1"]):
            errors.append("%s: 四角か高さの向きがおかしい" % bid)
        if b["x1"] - b["x0"] > MAX_SIZE or b["z1"] - b["z0"] > MAX_SIZE:
            errors.append("%s: 大きすぎる（%.1f × %.1f）" % (bid, b["x1"] - b["x0"], b["z1"] - b["z0"]))
        text = (bid + " " + b.get("label", "")).lower()
        for w in FORBIDDEN:
            if w in text:
                errors.append("%s: こわれない物（%s）が入っている" % (bid, w))
                break
    if len(bs) > MAX_BUILDINGS:
        errors.append("建物が %d けん（上限 %d）" % (len(bs), MAX_BUILDINGS))
    return errors


def main():
    try:
        data = json.loads(OUT.read_text(encoding="utf-8"))
    except (OSError, ValueError) as e:
        print("NG:", OUT.relative_to(ROOT), "を読めない:", e)
        sys.exit(1)
    errors = check(data)
    for e in errors:
        print("NG:", e)
    print("buildings:", len(data.get("buildings") or []), "OK" if not errors else "NG")
    sys.exit(1 if errors else 0)


if __name__ == "__main__":
    main()
