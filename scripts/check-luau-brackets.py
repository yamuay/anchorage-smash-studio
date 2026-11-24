"""Luau のかっこの対応と、取りこみ（merge）の印の残りを確かめる（CI 用・外部の道具なし）。

rojo build は Luau の中身を読まないので、かっこの閉じ忘れや「<<<<<<<」の残りがあってもビルドは通ってしまう
（2026-11-24: 取りこみのときに Config.luau の「}」が 1 つ消え、ゲーム全体が読みこめなくなった）。
本物の構文チェックではない（Studio の Output と luau-analyze の代わりにはならない）が、この種のまちがいは止められる。

見るもの:
  1. 取りこみの印（<<<<<<< / ======= / >>>>>>>）が行の頭に残っていないか
  2. コメントと文字列をのぞいたあとの ( ) { } [ ] が正しく対応しているか
     （`...{式}...` の補間式の中は文字列といっしょに空白にするので、補間式の中のかっこは見ない）

使い方:  python scripts/check-luau-brackets.py            （src/ の下の .luau を全部）
         python scripts/check-luau-brackets.py --self-test
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PAIRS = {")": "(", "}": "{", "]": "["}
OPENERS = set(PAIRS.values())
MARKER = re.compile(r"^(<<<<<<<|=======|>>>>>>>)( |$)")


def long_bracket_level(text: str, i: int) -> int:
    """text[i] が「[」のとき、長いかっこ（[[ や [==[）なら = の数を、ちがえば -1 を返す。"""
    j = i + 1
    while j < len(text) and text[j] == "=":
        j += 1
    if j < len(text) and text[j] == "[":
        return j - i - 1
    return -1


def skip(text: str, i: int) -> int:
    """text[i] からコメントか文字列が始まるなら、その終わりの位置を返す。始まらないなら -1。"""
    n = len(text)
    if text.startswith("--", i):
        level = long_bracket_level(text, i + 2) if text[i + 2 : i + 3] == "[" else -1
        if level >= 0:
            close = "]" + "=" * level + "]"
            end = text.find(close, i + 4 + level)
            return n if end < 0 else end + len(close)
        end = text.find("\n", i)
        return n if end < 0 else end
    ch = text[i]
    if ch == "[" and long_bracket_level(text, i) >= 0:
        level = long_bracket_level(text, i)
        close = "]" + "=" * level + "]"
        end = text.find(close, i + 2 + level)
        return n if end < 0 else end + len(close)
    if ch in "\"'`":
        j = i + 1
        while j < n:
            c = text[j]
            if c == "\\":
                if text[j + 1 : j + 2] == "z":  # \z は後ろの空白（改行もふくむ）を読みとばす
                    j += 2
                    while j < n and text[j] in " \t\r\n\v\f":
                        j += 1
                else:
                    j += 2
                continue
            if c == ch:
                return j + 1
            if c == "\n" and ch != "`":
                return j  # 閉じていない文字列（Luau ならエラー）。行の終わりで止める
            if ch == "`" and c == "{":
                j = skip_interpolation(text, j + 1)
                continue
            j += 1
        return n
    return -1


def skip_interpolation(text: str, i: int) -> int:
    """`...{ここ}...` の補間式を、対応する「}」の次の位置まで読みとばす（中の文字列の入れ子もたどる）。"""
    depth = 0
    n = len(text)
    while i < n:
        end = skip(text, i)
        if end >= 0:
            i = end
            continue
        c = text[i]
        if c == "{":
            depth += 1
        elif c == "}":
            if depth == 0:
                return i + 1
            depth -= 1
        i += 1
    return n


def strip(text: str) -> str:
    """コメントと文字列の中身を空白にする（改行は残す＝行番号がずれない）。"""
    out = []
    i, n = 0, len(text)
    while i < n:
        end = skip(text, i)
        if end >= 0:
            out.append("".join("\n" if c == "\n" else " " for c in text[i:end]))
            i = end
        else:
            out.append(text[i])
            i += 1
    return "".join(out)


def check_text(text: str) -> list[str]:
    errors = []
    stripped = strip(text)
    # 取りこみの印は、コメント・文字列をのぞいたあとで見る（長い文字列の中の「=======」は正しいコード）
    for number, line in enumerate(stripped.split("\n"), 1):
        if MARKER.match(line):
            errors.append(f"{number} 行目: 取りこみの印が残っています（{line[:7]}）")
    stack: list[tuple[str, int]] = []
    line_no = 1
    for ch in stripped:
        if ch == "\n":
            line_no += 1
        elif ch in OPENERS:
            stack.append((ch, line_no))
        elif ch in PAIRS:
            if not stack or stack[-1][0] != PAIRS[ch]:
                opened = f"（{stack[-1][1]} 行目の「{stack[-1][0]}」が開いたまま）" if stack else ""
                errors.append(f"{line_no} 行目: 「{ch}」に合う開きかっこがありません{opened}")
                return errors
            stack.pop()
    for ch, opened_at in stack:
        errors.append(f"{opened_at} 行目: 「{ch}」が閉じられていません")
    return errors


def self_test() -> int:
    good = 'local t = { a = "}", b = { 1, 2 } } -- }\nprint(t[1], [[ ( ]], `{x}`)\n--[[ { ]]\n'
    cases = [
        (good, True),
        ("A = {\n\tx = 1,\nB = {\n\ty = 2,\n}\n", False),
        ("f(1, 2\n", False),
        ("<<<<<<< HEAD\nx = 1\n=======\nx = 2\n>>>>>>> main\n", False),
        ("t = { 1 ]\n", False),
        # Codex の指摘（PR #50）: 正しいコードを NG にしない
        ('local s = "a\\z\n   }"\n', True),
        ("local s = `outer {`inner )`} end`\n", True),
        ("local s = [==[\n=======\n]==]\n", True),
        ("--[==[\n<<<<<<< HEAD\n]==]\n", True),
        ("local s = `a {t[1]} b`\nx = { 1 }\n", True),
    ]
    failed = 0
    for text, expect_ok in cases:
        ok = not check_text(text)
        if ok != expect_ok:
            failed += 1
            print("SELF-TEST FAIL:", repr(text[:40]))
    print("self-test:", "OK" if failed == 0 else f"{failed} 件の失敗")
    return 1 if failed else 0


def main() -> int:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")  # Windows の CI（cp1252）でも日本語を出せるように
    if "--self-test" in sys.argv:
        return self_test()
    files = sorted((ROOT / "src").rglob("*.luau"))
    bad = 0
    for path in files:
        errors = check_text(path.read_text(encoding="utf-8"))
        for message in errors:
            bad += 1
            print(f"NG: {path.relative_to(ROOT).as_posix()}: {message}")
    if bad:
        print(f"NG: {bad} 件。かっこの対応か、取りこみの印の残りを直してください。")
        return 1
    print(f"OK: {len(files)} 個の .luau のかっこの対応と、取りこみの印の残りなし。")
    return 0


if __name__ == "__main__":
    sys.exit(main())
