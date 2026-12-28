#!/usr/bin/env python3
"""GOD-TALK-001 / GOD-TALK-002: 神さまの名前の札の 3 ページ（src/shared/GodBook.luau）を調べる（CI）。

- 名簿 src/shared/GodRoster.json のすべての id に、story / naruhodo / kick（日本語）と en / en2 / en3（英語）がある
- 名簿にない id・同じ id の 2 回目がない
- 日本語は 1 ページ 130〜160 字（GOD-TALK-002。名所の説明 LM-DETAIL-003 と同じ長さ・板の本文はスクロールする）
- 9 言語の訳（i18n/god_talk.json）がすべての日本語の文にある（i18n.py --check --strict でも止まるが、ここで神さまの id つきで教える）
使い方: python scripts/check-god-book.py   （問題があれば 1 で終わる）
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
BOOK = ROOT / "src" / "shared" / "GodBook.luau"
ROSTER = ROOT / "src" / "shared" / "GodRoster.json"
TALK = ROOT / "i18n" / "god_talk.json"
LANGS = ["en", "ko", "zh-cn", "zh-tw", "th", "id", "vi", "es", "pt"]
MIN_JA = 130
MAX_JA = 160
FIELDS = ["story", "naruhodo", "kick", "en", "en2", "en3"]
ENTRY = re.compile(r'\{ id = "([a-z_0-9]+)",(.*?)\}', re.S)
FIELD = re.compile(r'(\w+) = "((?:[^"\\]|\\.)*)"')


def main():
    problems = []
    roster = [r["id"] for r in json.loads(ROSTER.read_text(encoding="utf-8"))["gods"]]
    text = BOOK.read_text(encoding="utf-8")
    list_part = text.split("GodBook.LIST = {", 1)[1].split("\n}\n", 1)[0]
    seen = {}
    for m in ENTRY.finditer(list_part):
        gid = m.group(1)
        fields = {k: json.loads('"' + v + '"') for k, v in FIELD.findall(m.group(2))}
        if gid in seen:
            problems.append(f"{gid}: 2 回目")
        seen[gid] = fields
    for gid in roster:
        if gid not in seen:
            problems.append(f"{gid}: 名簿にあるのに 3 ページがない")
    for gid, fields in seen.items():
        if gid not in roster:
            problems.append(f"{gid}: 名簿にない id")
        for k in FIELDS:
            if not fields.get(k):
                problems.append(f"{gid}: {k} がない")
        for k in ("story", "naruhodo", "kick"):
            v = fields.get(k, "")
            if v and not (MIN_JA <= len(v) <= MAX_JA):
                problems.append(f"{gid}: {k} が {len(v)} 字（{MIN_JA}〜{MAX_JA} 字）")
    talk = {row["ja"]: row for row in json.loads(TALK.read_text(encoding="utf-8"))}
    for gid, fields in seen.items():
        for k in ("story", "naruhodo", "kick"):
            row = talk.get(fields.get(k, ""))
            missing = [lang for lang in LANGS if not (row and row.get(lang))]
            if missing:
                problems.append(f"{gid}: {k} の訳がない（{', '.join(missing)}）")
    if problems:
        print("GodBook の問題:")
        for p in problems:
            print("  " + p)
        return 1
    print(f"OK: 神さま {len(seen)} 柱の 3 ページ・訳 {len(LANGS)} 言語")
    return 0


if __name__ == "__main__":
    sys.exit(main())
