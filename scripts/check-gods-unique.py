#!/usr/bin/env python3
"""街の神さまの名簿チェック（GODS-UNIQUE-001）。

src/shared/GodRoster.json（1 行 1 柱）を調べる:
  - id がかぶっていない・名前（name）もかぶっていない
  - faith は hindu / shinto、level は easy / normal / hard、body は meshy / kit
  - spawn は 1 つだけで、その場所が本当にある
      district = Town13Play の DISTRICT_RECTS / area = Town13Districts.json の key /
      lm = Town13LM100.json の id / book = LandmarkBook.luau の id
  - 1 か所に置くのは 2 柱まで（district は 3 柱まで）
  - 名前に 9 言語の訳がある（i18n/*.json）
  - body = meshy の神さまは Config.TOWN_GODS.GODS にある。GODS の神さまはみんな名簿にいる
  - body = kit の神さまは assets/meshes/gods/kit/god_specs.json に体の表がある

使い方: python scripts/check-gods-unique.py   （問題があれば 1 で終わる）
"""
import collections
import glob
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LANGS = ["en", "ko", "zh-cn", "zh-tw", "th", "id", "vi", "es", "pt"]
MAX_PER_SPOT = {"district": 3}


def read(path):
    with open(os.path.join(ROOT, path), encoding="utf-8") as f:
        return f.read()


def main():
    bad = []
    roster = json.loads(read("src/shared/GodRoster.json"))["gods"]

    lm_ids = {p["id"] for p in json.loads(read("src/shared/Town13LM100.json"))["landmarks"]}
    area_ids = {d["key"] for d in json.loads(read("src/shared/Town13Districts.json"))["districts"]}
    book_ids = set(re.findall(r'^\s*id = "(lm_[a-z0-9_]+)"', read("src/shared/LandmarkBook.luau"), re.M))
    play = read("src/server/Town13Play.luau")
    rects = play[play.find("DISTRICT_RECTS"):]
    district_ids = set(re.findall(r"\b(d_[a-z0-9_]+)\s*=", rects[: rects.find("\n}")]))
    places = {"district": district_ids, "area": area_ids, "lm": lm_ids, "book": book_ids}

    config = read("src/shared/Config.luau")
    gods_block = config[config.find("\tGODS = {"):]
    gods_block = gods_block[: gods_block.find("\n\t},")]
    config_ids = set(re.findall(r'id = "([a-z_]+)", name = ', gods_block))
    specs = json.loads(read("assets/meshes/gods/kit/god_specs.json"))

    trans = {}
    for path in glob.glob(os.path.join(ROOT, "i18n", "*.json")):
        if os.path.basename(path) == "ignore.json":
            continue
        with open(path, encoding="utf-8") as f:
            data = json.load(f)
        if isinstance(data, list):
            for e in data:
                if isinstance(e, dict) and "ja" in e:
                    trans[e["ja"]] = e

    ids, names = collections.Counter(), collections.Counter()
    spots = collections.Counter()
    for row in roster:
        gid = row.get("id")
        ids[gid] += 1
        names[row.get("name")] += 1
        if row.get("faith") not in ("hindu", "shinto"):
            bad.append(f"{gid}: faith が hindu / shinto でない")
        if row.get("level") not in ("easy", "normal", "hard"):
            bad.append(f"{gid}: level が easy / normal / hard でない")
        body = row.get("body")
        if body == "meshy":
            if gid not in config_ids:
                bad.append(f"{gid}: body = meshy なのに Config.TOWN_GODS.GODS にない")
        elif body == "kit":
            if gid not in specs:
                bad.append(f"{gid}: body = kit なのに god_specs.json に体の表がない")
        else:
            bad.append(f"{gid}: body が meshy / kit でない")
        spawn = row.get("spawn") or {}
        if len(spawn) != 1:
            bad.append(f"{gid}: spawn は 1 つだけ（今 {len(spawn)}）")
        for kind, where in spawn.items():
            if kind not in places:
                bad.append(f"{gid}: spawn の種類 {kind} は使えない")
            elif where not in places[kind]:
                bad.append(f"{gid}: {kind} = {where} という場所がない")
            spots[(kind, where)] += 1
        e = trans.get(row.get("name"))
        missing = [code for code in LANGS if not (e and e.get(code))]
        if missing:
            bad.append(f"{gid}: 名前「{row.get('name')}」の訳がない: {', '.join(missing)}")

    for gid, n in ids.items():
        if n > 1:
            bad.append(f"{gid}: 名簿に {n} 回ある（1 柱 1 か所）")
    for name, n in names.items():
        if n > 1:
            bad.append(f"名前「{name}」が {n} 柱にある")
    for (kind, where), n in spots.items():
        if n > MAX_PER_SPOT.get(kind, 2):
            bad.append(f"{kind} = {where} に {n} 柱（{MAX_PER_SPOT.get(kind, 2)} 柱まで）")
    for gid in sorted(config_ids - set(ids)):
        bad.append(f"{gid}: Config.TOWN_GODS.GODS にあるのに名簿にいない")

    if bad:
        for line in bad:
            print("NG: " + line)
        print(f"NG: {len(bad)} 件")
        return 1
    faith = collections.Counter(r["faith"] for r in roster)
    body = collections.Counter(r["body"] for r in roster)
    print(
        f"OK: 神さま {len(roster)} 柱（ヒンドゥー {faith['hindu']}・神道 {faith['shinto']}）がみんなちがう id と名前で、"
        f"1 か所 2 柱まで（体: 今の {body['meshy']}・Blender {body['kit']}）。"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
