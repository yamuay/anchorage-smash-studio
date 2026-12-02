#!/usr/bin/env python3
"""TOWN-023: 1/13 の新しい街で吹っ飛ばせる「建物」の一覧（src/shared/Town13SmashLayout.json）を作る・確かめる。

docs/proposals/TOWN_REPLACE_2026-12-01.md の 4 章（TOWN-023）・5 章（今の 196 より少なくしない）。
もとにする表（どれも直さない。読むだけ）:
  - src/shared/Town13Town.json（TOWN-019・scripts/gen-town13-town.py が書く）の landmarks・fillers・houses（あれば）・rooftops
  - src/server/Town13Play.luau の SMASH.EXTRA_BUILDINGS（Luau の部品だけでできている物・海の家）
  - 下の PARTNER_LISTS（TOWN-020・021 が PR に書いた、自分の区画の建物の一覧。マージされたら、ここに読み先を足す）
形は今の TownSmashLayout.json と同じ: { id, label, x0, x1, z0, z1, y0, y1 }（街の座標・studs）。見た目は Brk_<id>・夜の窓は Night_Brk_<id>。

「建物」の決め方（オーナー 2026-11-30 14:14 JST「神社仏閣以外はパンチ・キックで吹っ飛ばせるように」・今の街と同じ）:
  - 神社・お寺（五重の塔・浮見堂・鳥居・社殿・楼門・本殿）、山、橋、高架、アーケード、舁き山はこわれない
  - そのほかの建物（家・ビル・駅・ドーム・タワー・デパート・お城のやぐら など）は、1 けん ＝ 1 つ

使い方:
  python scripts/gen-town13-smash.py          # Town13SmashLayout.json を書く
  python scripts/gen-town13-smash.py --check  # 書かずに、今のファイルと同じか・正しいかを確かめる（CI）
確かめること: id が名前に使える字・重ならない・数が MAX 以下・四角の向き・陸の中・こわれない物が入っていない・
  Town13Layout.ENABLED = true のときは 196 けん以上（今の街の数。少ないまま新しい街に切りかえない）
外部のライブラリは使わない（CI の Windows ランナーでそのまま動く）。
"""
import json
import pathlib
import re
import sys

sys.stdout.reconfigure(encoding="utf-8")

ROOT = pathlib.Path(__file__).resolve().parent.parent
TOWN = ROOT / "src/shared/Town13Town.json"
LAYOUT = ROOT / "src/shared/Town13Layout.luau"
PLAY = ROOT / "src/server/Town13Play.luau"
OUT = ROOT / "src/shared/Town13SmashLayout.json"
SERVICE = ROOT / "src/server/TownSmashService.luau"

MIN_BUILDINGS = 196  # 今の街（TownSmashLayout.json）の数。計画の 5 章「今の 196 より少なくならないように」
MAX_BUILDINGS = 320  # 1 けん 1 メッシュなので、スマホの重さを考えた上限（今の街の上限 260 に、広くなった分を足した仮の数）
# こわれないランドマーク（Town13Town.json の id）: 五重の塔（お寺）・浮見堂（池の上のお堂と橋）
UNBREAKABLE_LANDMARKS = {"pagoda", "ukimido"}
FORBIDDEN_WORDS = ["神社", "寺", "鳥居", "社殿", "楼門", "本殿", "五重", "浮見堂", "山", "橋", "高架", "アーケード", "舁き山", "shrine", "temple", "torii", "pagoda", "bridge"]
# TOWN-020・021 の一覧（マージされたら、ファイルと読み方をここに足す。例: ("src/shared/Town13HakataSmash.json", "buildings")）
PARTNER_LISTS = [
    ("assets/meshes/town13/town13_dazaifu_kit.json", "breakables"),  # TOWN-020 太宰府（PR #176・dh01〜12・dzmuseum）
    ("assets/meshes/town13/town13_ohori_kit.json", "breakables"),  # TOWN-020 大濠（PR #176・oh01〜16・ohboat）。TOWN-039: REALMAP.ohori だけずらして置く
    ("src/shared/Town13YamakasaLayout.json", "breakables"),  # TOWN-021 博多の町の町家（PR #180・hk01〜08）
]

# TOWN-039: FBX を作ったときの場所から、置くときにずらす一覧（ファイル → Town13Layout.REALMAP の名前）。Town13Ohori.luau が同じだけずらして置く
SHIFTED_LISTS = {"assets/meshes/town13/town13_ohori_kit.json": "ohori"}

ID_RE = re.compile(r"^[A-Za-z0-9_]+$")


def fail(msg):
    print("NG: " + msg)
    sys.exit(1)


def rnd(v):
    return round(float(v), 3)


def layout_numbers():
    text = LAYOUT.read_text(encoding="utf-8")
    m = re.search(r"LAND = \{ x0 = (-?[\d.]+), x1 = (-?[\d.]+), z0 = (-?[\d.]+), z1 = (-?[\d.]+) \}", text)
    if not m:
        fail("Town13Layout.LAND が読めない")
    land = tuple(float(v) for v in m.groups())
    sea = re.search(r"SEA_FRONT = (-?[\d.]+)", text)
    enabled = re.search(r"Town13Layout\.ENABLED = (true|false)", text)
    if not sea or not enabled:
        fail("Town13Layout.SEA_FRONT か ENABLED が読めない")
    return land, float(sea.group(1)), enabled.group(1) == "true"


def play_extras():
    """Town13Play.luau の SMASH.EXTRA_BUILDINGS の行（1 行 1 けん）を読む"""
    text = PLAY.read_text(encoding="utf-8")
    block = re.search(r"EXTRA_BUILDINGS = \{(.*?)\n\t\},", text, re.S)
    if not block:
        fail("Town13Play.SMASH.EXTRA_BUILDINGS が読めない")
    out = []
    for m in re.finditer(r"\{ id = \"(\w+)\", label = \"([^\"]+)\", luau = true, x0 = (-?[\d.]+), x1 = (-?[\d.]+), z0 = (-?[\d.]+), z1 = (-?[\d.]+), y0 = (-?[\d.]+), y1 = (-?[\d.]+) \}", block.group(1)):
        g = m.groups()
        out.append({"id": g[0], "label": g[1], "x0": float(g[2]), "x1": float(g[3]), "z0": float(g[4]), "z1": float(g[5]), "y0": float(g[6]), "y1": float(g[7]), "luau": True})
    return out


def realmap(name):
    text = LAYOUT.read_text(encoding="utf-8")
    m = re.search(r"REALMAP = \{(.*?)\n\}", text, re.S)
    row = m and re.search(r"\b%s = \{ x = (-?[\d.]+), z = (-?[\d.]+) \}" % name, m.group(1))
    if not row:
        fail("Town13Layout.REALMAP.%s が読めない" % name)
    return float(row.group(1)), float(row.group(2))


def from_town(entry):
    r = entry["rect"]
    return {"id": entry["id"], "label": entry["label"], "x0": r[0], "x1": r[1], "z0": r[2], "z1": r[3], "y0": 0.0, "y1": entry["top"]}


def build():
    town = json.loads(TOWN.read_text(encoding="utf-8"))
    roofs = {}
    for r in town.get("rooftops", []):
        roofs[r["on"]] = max(roofs.get(r["on"], 0.0), r["y"] + r["h"])  # 屋上の台も、その建物といっしょに消える（TownId が同じ）
    items, sources = [], {}
    for key in ("landmarks", "fillers", "houses"):
        n = 0
        for e in town.get(key, []):
            if key == "landmarks" and e["id"] in UNBREAKABLE_LANDMARKS:
                continue
            b = from_town(e)
            if e["id"] in roofs:
                b["y1"] = max(b["y1"], roofs[e["id"]])
            items.append(b)
            n += 1
        sources["Town13Town." + key] = n
    for path, key in PARTNER_LISTS:
        data = json.loads((ROOT / path).read_text(encoding="utf-8"))
        rows = data[key]
        if path in SHIFTED_LISTS:
            dx, dz = realmap(SHIFTED_LISTS[path])
            rows = [dict(r, x0=r["x0"] + dx, x1=r["x1"] + dx, z0=r["z0"] + dz, z1=r["z1"] + dz) for r in rows]
        items.extend(rows)
        sources[path] = len(rows)
    extras = play_extras()
    items.extend(extras)
    sources["Town13Play.EXTRA_BUILDINGS"] = len(extras)
    for b in items:
        for k in ("x0", "x1", "z0", "z1", "y0", "y1"):
            b[k] = rnd(b[k])
    return items, sources


def check(items):
    land, sea_front, enabled = layout_numbers()
    seen = set()
    for b in items:
        bid = b.get("id")
        if not isinstance(bid, str) or not ID_RE.match(bid):
            fail("id に使えない字: %r" % (bid,))
        if bid in seen:
            fail("id が重なっている: " + bid)
        seen.add(bid)
        label = b.get("label", "")
        if not isinstance(label, str) or not label:
            fail(bid + ": label がない")
        for w in FORBIDDEN_WORDS:
            if w in label or w in bid.lower():
                fail("%s（%s）: こわれない物（%s）が入っている" % (bid, label, w))
        if not (b["x0"] < b["x1"] and b["z0"] < b["z1"] and b["y0"] < b["y1"]):
            fail(bid + ": 四角か高さの向きがおかしい")
        if b["x1"] - b["x0"] > 80 or b["z1"] - b["z0"] > 80 or b["y1"] - b["y0"] > 80:
            fail(bid + ": 大きすぎる（80 studs をこえる）")
        if b["x0"] < land[0] - 1 or b["x1"] > land[1] + 1 or b["z0"] < -sea_front - 1 or b["z1"] > land[3] + 1:
            fail(bid + ": 陸（と浅い海）の外にある")
    if len(items) > MAX_BUILDINGS:
        fail("建物が多すぎる: %d > %d" % (len(items), MAX_BUILDINGS))
    if enabled and len(items) < MIN_BUILDINGS:
        fail("新しい街（ENABLED = true）なのに、こわせる建物が %d けん（今の街の %d より少ない）" % (len(items), MIN_BUILDINGS))
    return enabled


def check_service():
    """Town13Play の Luau だけの建物は、この一覧に入れてある。TownSmashService が新しい街でもう一度足すと、同じ id が 2 つになり、
    見た目なしの方が外れるときに id ごと消える（2026-12-01 に TOWN-019 の Studio の Play で seahouse が見つかった）。足していないことを確かめる"""
    text = SERVICE.read_text(encoding="utf-8")
    if "Town13Play.SMASH.EXTRA_BUILDINGS else" in text or "then Town13Play.SMASH.EXTRA_BUILDINGS" in text:
        fail("TownSmashService が新しい街で Town13Play.SMASH.EXTRA_BUILDINGS を足している（一覧と 2 重になる）")
    if "if new then {} else S.EXTRA_BUILDINGS" not in text:
        fail("TownSmashService の EXTRA_BUILDINGS の読み方が変わった（新しい街では一覧だけを読むこと）")


def render(items):
    lines = [
        "{",
        ' "_comment": "TOWN-023: 1/13 の新しい街で吹っ飛ばせる建物（scripts/gen-town13-smash.py が Town13Town.json・Town13Play.luau などから書く・手で直さない）。'
        'x0..x1・z0..z1 = 足もとの四角（街の座標）・y0..y1 = 高さ。見た目は Brk_<id>・夜の窓は Night_Brk_<id>・当たりは属性 TownId = id か、四角の中の部品",',
        ' "buildings": [',
    ]
    rows = []
    for b in items:
        row = {k: b[k] for k in ("id", "label", "x0", "x1", "z0", "z1", "y0", "y1")}
        if b.get("luau"):
            row["luau"] = True
        rows.append("  " + json.dumps(row, ensure_ascii=False))
    lines.append(",\n".join(rows))
    lines.append(" ]")
    lines.append("}")
    return "\n".join(lines) + "\n"


def main():
    items, sources = build()
    enabled = check(items)
    check_service()
    text = render(items)
    detail = "・".join("%s %d" % (k, v) for k, v in sources.items())
    if "--check" in sys.argv:
        if not OUT.exists() or json.loads(OUT.read_text(encoding="utf-8")) != json.loads(text):
            fail("Town13SmashLayout.json が、もとの表から作った物とちがう（python scripts/gen-town13-smash.py で書き直す）")
        print("OK: こわせる建物 %d けん（%s）" % (len(items), detail))
    else:
        OUT.write_text(text, encoding="utf-8", newline="\n")
        print("書いた: %s（%d けん・%s）" % (OUT.relative_to(ROOT), len(items), detail))
    if not enabled and len(items) < MIN_BUILDINGS:
        print("注意: まだ %d けん（%d 以上になるまで ENABLED を true にしない。TOWN-019 の家と店・TOWN-020・021 の一覧を待つ）" % (len(items), MIN_BUILDINGS))


if __name__ == "__main__":
    main()
