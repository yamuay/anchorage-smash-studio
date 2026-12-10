#!/usr/bin/env python3
"""名所の名前の札（タップでガネーシャの一言）の確かめ（CI）。
オーナー 2026-12-10「友泉亭公園をタップしてもガネーシャの一言が出ません。根本原因を調査して、すべてのランドマークでガネーシャの一言が出るように」。
根本原因（Studio で確かめた）: 札の BillboardGui が AlwaysOnTop = false だと、タップも 3D の物の奥に回り、手前に自分のキャラや建物があると届かない
（友泉亭公園の札は高さ 2.5 で、うしろから見るカメラでは自分の体のかげになっていた。札 109 枚のうち 33 枚が足もとから 4 studs 未満）。
確かめること:
  1) src/client/LandmarkTags.luau が札を AlwaysOnTop = true で作り、押すと LandmarkTalk.show(id, true)。
     LandmarkTalk.show は本人のタップなら街のモンコン中（StreetReady）でも出す
  2) 札を置く名所（Town13LM100 = LandmarkBook100 の 74 か所・LandmarkBook の at のある名所）が、どれも話の表にあり、一言（story）が空でない
"""
import os
import re
import sys

sys.stdout.reconfigure(encoding="utf-8")
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), os.pardir))


def read(*p):
    return open(os.path.join(ROOT, *p), encoding="utf-8").read()


errors = []
tags = read("src", "client", "LandmarkTags.luau")
if not re.search(r"\bgui\.AlwaysOnTop\s*=\s*true\b", tags):
    errors.append("LandmarkTags.luau の札が AlwaysOnTop = true になっていない（手前の物にかくれた札が押せない）")
if not re.search(r"Activated:Connect\(function\(\)\s*LandmarkTalk\.show\(id, true\)", tags):
    errors.append("LandmarkTags.luau の札を押したときに LandmarkTalk.show(id, true)（本人のタップ）を呼んでいない")
talk = read("src", "client", "LandmarkTalk.luau")
# 本人のタップは、街のモンコン中（StreetReady）でも出す（2026-12-10: モンコンを着けて街にいると、押しても何も出なかった）
if not re.search(r'if not tapped and Players\.LocalPlayer:GetAttribute\("StreetReady"\) == true', talk):
    errors.append("LandmarkTalk.show が、本人のタップでも街のモンコン中に止めている")

ids = {}
for name in ("LandmarkBook.luau", "LandmarkBook100.luau"):
    text = read("src", "shared", name)
    # 1 枚ずつの表（{ id = "...", ... story = "..." ... }）
    for m in re.finditer(r'id = "(lm_\w+)", name = "([^"]+)"(.*?)(?=\n\t\{|\n\}|\Z)', text, re.S):
        story = re.search(r'story = "([^"]*)"', m.group(3))
        ids[m.group(1)] = (name, m.group(2), story.group(1) if story else "", "at = {" in m.group(3))
book100 = [i for i, v in ids.items() if v[0] == "LandmarkBook100.luau"]
book = [i for i, v in ids.items() if v[0] == "LandmarkBook.luau" and v[3]]
for i in book100 + book:
    if not ids[i][2].strip():
        errors.append("%s（%s）の一言（story）が空" % (i, ids[i][1]))
if len(book100) < 74:
    errors.append("LandmarkBook100 の名所が %d か所しかない（74 か所あるはず）" % len(book100))
if errors:
    print("NG:\n  " + "\n  ".join(errors))
    sys.exit(1)
print("OK: 札 %d 枚（新しい名所 %d・前からの名所 %d）すべてに一言があり、札は手前に描いて押せる（AlwaysOnTop）" % (len(book100) + len(book), len(book100), len(book)))
