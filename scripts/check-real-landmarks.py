#!/usr/bin/env python3
"""地図どおりの街で、名所の名前の札と説明が漏れていないかの確かめ（CI・LM-REAL-COVER-001）。

オーナー 2027-01-02「プレイしたときに柳橋連合市場のランドマーク表記がなくなってました。原因を特定し、新しい街並みでも
ランドマークの説明パネルが漏れないように修正してください。」
原因: 新しい街の名所の一覧を書いた時に柳橋の市場を入れ忘れ、話の表（LandmarkBook）とくらべる検査が無かった。

確かめること:
  1) 話の表の名所が全部、RealLandmarks の CITY（街の中）・AREAS（別エリア）・OUTSIDE（まだ作っていない）のどれか 1 つだけにある
  2) CITY と AREAS の名所に、名前と 3 ページの文がある
  3) 表の分け方が、名所の緯度と経度（docs/proposals/town_lm100/landmarks100.py・±300 m の目安）と合う。
     街の中へ 300 m より深く入る名所が OUTSIDE にある・街から 300 m より遠い名所が CITY にあると止まる
  4) GEO（コードで場所を決めた名所）は CITY にあり、街の範囲の中
  5) AREAS と RealAreas.luau の LIST・DAZAIFU_SPOTS が同じ
  6) 札を置く所（RealCity.buildLabels・RealAreas・RealConnected）と、動かした時の見張り（RealAreas.checkLabels）がつながっている
place の一覧（ServerStorage.RealCity.Places）は Git に無いので、ここでは見られない。動かした時に checkLabels が見て、
漏れがあれば警告「[Landmarks] …」と Workspace の属性 LandmarkGaps に出す。

動かし方: python scripts/check-real-landmarks.py [--self-test]
"""
import math
import os
import re
import sys

sys.stdout.reconfigure(encoding="utf-8")
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), os.pardir))
FILES = {
    "marks": "src/shared/RealLandmarks.luau",
    "book": "src/shared/LandmarkBook.luau",
    "book100": "src/shared/LandmarkBook100.luau",
    "link": "src/shared/RealLinkMap.luau",
    "config": "src/shared/Config.luau",
    "areas": "src/server/RealAreas.luau",
    "city": "src/server/RealCity.luau",
    "connected": "src/server/RealConnected.luau",
    "geo": "docs/proposals/town_lm100/landmarks100.py",
}
ROUGH = 300  # m（landmarks100.py の読み取りの目安）


def table(text, name):
    """RealLandmarks.<name> = { … } の中身"""
    m = re.search(r"^RealLandmarks\.%s = \{\n(.*?)^\}" % name, text, re.S | re.M)
    if not m:
        raise ValueError("RealLandmarks.%s が読めない" % name)
    return re.sub(r"--[^\n]*", "", m.group(1))


def check(src):
    errors = []
    city = re.findall(r'"(lm_\w+)"', table(src["marks"], "CITY"))
    outside = re.findall(r'"(lm_\w+)"', table(src["marks"], "OUTSIDE"))
    area_rows = re.findall(r'(lm_\w+) = "(\w+)"', table(src["marks"], "AREAS"))
    geo = re.findall(r'id = "(lm_\w+)", lat = ([\d.]+), lon = ([\d.]+), r = ([\d.]+)', table(src["marks"], "GEO"))

    cards = {}
    for key in ("book", "book100"):
        for m in re.finditer(r'id = "(lm_\w+)", name = "([^"]*)"(.*?)(?=\n\t\{|\n\}|\Z)', src[key], re.S):
            pages = {k: re.search(r'\b%s = "([^"]+)"' % k, m.group(3)) for k in ("story", "naruhodo", "kick")}
            cards[m.group(1)] = (m.group(2), pages)
    if len(cards) < 112:
        errors.append("話の表の名所が %d か所しか読めない（112 か所あるはず）" % len(cards))

    # 1) どれか 1 つだけ
    placed = city + outside + [i for i, _ in area_rows]
    for i in sorted(set(placed)):
        if placed.count(i) > 1:
            errors.append("%s が CITY・AREAS・OUTSIDE に 2 回ある" % i)
        if i not in cards:
            errors.append("%s は話の表（LandmarkBook・LandmarkBook100）に無い" % i)
    for i, (name, _) in cards.items():
        if i not in placed:
            errors.append("%s（%s）が CITY・AREAS・OUTSIDE のどれにも無い（新しい街で札が漏れる）" % (i, name))

    # 2) 文
    for i in city + [a for a, _ in area_rows]:
        name, pages = cards.get(i, ("", {}))
        for k, v in pages.items():
            if not v:
                errors.append("%s（%s）の %s の文が無い" % (i, name, k))
        if i in cards and not name:
            errors.append("%s の名前が無い" % i)

    # 街の範囲（m）。式は RealLinkMap.toTable と同じ
    size = re.search(r"REALMAP = \{.*?SIZE = \{ x0 = (-?[\d.]+), x1 = (-?[\d.]+), z0 = (-?[\d.]+), z1 = (-?[\d.]+) \}", src["config"], re.S)
    origin = re.search(r"LA0, LO0 = ([\d.]+), ([\d.]+)", src["link"])
    if not size or not origin:
        return errors + ["街の範囲（Config の REALMAP.SIZE）か起点（RealLinkMap の LA0, LO0）が読めない"]
    x0, x1, z0, z1 = (float(v) * 0.28 for v in size.groups())
    bx0, bx1, by0, by1 = x0 - 400, x1 - 400, -z1 - 400, -z0 - 400
    la0, lo0 = (float(v) for v in origin.groups())
    a, e2, s = 6378137.0, 6.69437999014e-3, math.sin(math.radians(la0))
    n = a / math.sqrt(1 - e2 * s * s)
    kx = math.radians(1) * n * math.cos(math.radians(la0))
    ky = math.radians(1) * a * (1 - e2) / (1 - e2 * s * s) ** 1.5

    def depth(lat, lon):
        """街のはしから内がわへ何 m か（マイナス = 外）"""
        x, y = (lon - lo0) * kx, (lat - la0) * ky
        return min(x - bx0, bx1 - x, y - by0, by1 - y)

    # 3) 緯度と経度の目安と合うか
    rough = {m[0]: (float(m[1]), float(m[2])) for m in re.findall(r'\("(lm_\w+)","[^"]+","[^"]+",([\d.]+),([\d.]+),', src["geo"])}
    if len(rough) < 100:
        errors.append("landmarks100.py の名所が %d か所しか読めない（100 か所あるはず）" % len(rough))
    for i, at in rough.items():
        d = depth(*at)
        if i in outside and d > ROUGH:
            errors.append("%s（%s）は街のはしから %d m 内がわなのに OUTSIDE にある（CITY に入れて場所を決める）" % (i, cards.get(i, ("?",))[0], d))
        if i in city and d < -ROUGH:
            errors.append("%s（%s）は街から %d m 外なのに CITY にある" % (i, cards.get(i, ("?",))[0], -d))

    # 4) コードで決めた場所
    if len(geo) != len(re.findall(r"\bid =", table(src["marks"], "GEO"))):
        errors.append("GEO に読めない行がある")
    for i, lat, lon, r in geo:
        if i not in city:
            errors.append("%s は GEO にあるのに CITY に無い" % i)
        if depth(float(lat), float(lon)) <= 0 or float(r) <= 0:
            errors.append("%s の GEO の場所が街の外か、半径がおかしい" % i)

    # 5) 別エリア
    rows = re.search(r"^local LIST = \{\n(.*?)^\}", src["areas"], re.S | re.M)
    spots = re.search(r"^local DAZAIFU_SPOTS = \{([^}]*)\}", src["areas"], re.M)
    if not rows or not spots:
        errors.append("RealAreas の LIST か DAZAIFU_SPOTS が読めない")
    else:
        want = {(m[1], m[0]) for m in re.findall(r'\{ id = "(\w+)", (?:landmark|store) = "(lm_\w+)"', rows.group(1))}
        want |= {(i, "dazaifu") for i in re.findall(r'"(lm_\w+)"', spots.group(1))}
        for i, where in sorted(want ^ set(area_rows)):
            errors.append("%s（%s）が RealLandmarks.AREAS と RealAreas.luau で食いちがう" % (i, where))

    # 6) つながり
    for key, need, why in (
        ("marks", "RealLandmarks.LIST = RealLandmarks.complete(out)", "place の一覧に無い名所（GEO）を足していない"),
        ("city", "or not RealLandmarks.load(places.landmarks)", "place の一覧を読んでいない"),
        ("city", "for _, q in ipairs(RealLandmarks.LIST) do\n\t\tlocal card = LandmarkBook.get(q.id)", "一覧の名所に札を置いていない"),
        ("city", "\tbuildLabels(city, landmarks)\n", "buildLabels を呼んでいない"),
        ("city", 'CollectionService:AddTag(a, "LandmarkTag")', "街の札に印が無い"),
        ("areas", 'CollectionService:AddTag(label, "LandmarkTag")', "別エリアのジムの札に印が無い"),
        ("areas", "Town13LM100.bookLabels(K, model, only)", "太宰府の札を置いていない"),
        ("connected", 'CollectionService:AddTag(label, "LandmarkTag")', "つないだエリアのジムの札に印が無い"),
        ("areas", "\tcheckLabels()\n\treturn n\n", "動かした時の見張り（checkLabels）を、最後に呼んでいない"),
        ("areas", "RealLandmarks.gaps(shown, ", "checkLabels が漏れを数えていない"),
    ):
        if need not in src[key]:
            errors.append("%s: %s" % (FILES[key], why))
    return errors


def self_test(src):
    """わざとこわして、止まることを見る"""
    def cut(key, old, new="", count=1):
        assert old in src[key], "self-test の書きかえる所が無い: " + old
        return dict(src, **{key: src[key].replace(old, new, count)})

    cases = {
        "市場を CITY から消す（今回の原因）": cut("marks", '"lm_yanagibashi", '),
        "市場を OUTSIDE にする": dict(src, marks=src["marks"].replace('"lm_yanagibashi", ', "", 1).replace('"lm_hakozaki", ', '"lm_hakozaki", "lm_yanagibashi", ', 1)),
        "新しい名所を話の表に足すだけ": cut("book100", '{ id = "lm_toka", name', '{ id = "lm_new", name = "x",\n\t\tstory = "x" },\n\t{ id = "lm_toka", name'),
        "CITY の字のまちがい": cut("marks", '"lm_station"', '"lm_statoin"'),
        "遠い名所を CITY に入れる": dict(src, marks=src["marks"].replace('"lm_airport", ', "", 1).replace('"lm_station", ', '"lm_station", "lm_airport", ', 1)),
        "GEO の場所が街の外": cut("marks", "lat = 33.5831", "lat = 33.4831"),
        "説明の文が無い": cut("book", 'story = "100年近く前から', 'tale = "100年近く前から'),
        "別エリアの名所を足し忘れる": cut("areas", 'landmark = "lm_sefuri"', 'landmark = "lm_tachibana"'),
        "見張りを呼ばない": cut("areas", "\tcheckLabels()\n"),
        "札を置かない": cut("city", "\tbuildLabels(city, landmarks)\n"),
        "GEO を足さない": cut("marks", "RealLandmarks.complete(out)", "out"),
    }
    bad = [name for name, changed in cases.items() if not check(changed)]
    for name in bad:
        print("NG: 見のがした: " + name)
    if bad:
        sys.exit(1)
    print("OK: self-test %d 通りのこわし方を全部止めた" % len(cases))


if __name__ == "__main__":
    sources = {k: open(os.path.join(ROOT, *p.split("/")), encoding="utf-8").read() for k, p in FILES.items()}
    found = check(sources)
    if found:
        print("NG:\n  " + "\n  ".join(found))
        sys.exit(1)
    if "--self-test" in sys.argv[1:]:
        self_test(sources)
    marks = sources["marks"]
    print("OK: 話の表の名所は全部、街の中 %d・別エリア %d・まだ作っていない所 %d のどれか 1 つにあり、街と別エリアの名所には札と 3 ページの文がある" % (
        len(re.findall(r'"lm_', table(marks, "CITY"))), len(re.findall(r"lm_\w+ =", table(marks, "AREAS"))), len(re.findall(r'"lm_', table(marks, "OUTSIDE")))))
