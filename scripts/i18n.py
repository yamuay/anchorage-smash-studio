#!/usr/bin/env python3
"""I18N-001: 7 つの言語の訳の表を作る・確かめる。

訳の元（人が直すファイル）: i18n/*.json
  それぞれ [ {"ja": 日本語, "en": 英語, "ko": 韓国語, "zh-cn": 簡体字, "zh-tw": 繁體字,
             "th": タイ語, "id": インドネシア語, "vi": ベトナム語}, ... ] のならび。
  ja は Luau の文字列そのもの（%s・%d も同じ形）。訳の %s・%d は同じ数・同じ順に入れる
  （順番を変えたいときは {1}・{2} と書く）。
ゲームが読む表（作られるファイル・手で直さない）: src/shared/LangData/<code>.json  … { 日本語: 訳 }

使い方:
  python scripts/i18n.py            表を作り直す
  python scripts/i18n.py --check    表が新しいか・訳もれ・%s %d のずれを調べる（CI）。英語のもれは止める
  python scripts/i18n.py --check --strict   9 言語すべてのもれも止める（表の行の訳もれは --check だけで止まる）
  python scripts/i18n.py --missing  訳のない画面の文を並べる（英語がないもの）
調べる「画面の文」: src/ の Luau の、日本語が入った文字列。ただし次は外す:
  warn( / print( / error( / assert( / logFailure( の行（開発者向け）、staff = "..."（運営の Slack 向け）、
  EXEMPT_FILES、区切りの字だけの文、i18n/ignore.json に書いた文。
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
LANGS = ["en", "ko", "zh-cn", "zh-tw", "th", "id", "vi", "es", "pt"]
# I18N-ALL-001（2026-12-25）: スペイン語・ポルトガル語も長い文まで訳しおえたので、9 言語すべてを同じに扱う。
# 新しく足す画面の文は、9 言語の訳がそろわないと --check（CI）が止まる。
# 一時的に訳を後回しにする言語があるときだけ、ここに書く（Ryota の決定 2026-12-25「今後も追加する機能は多言語対応する」）
PARTIAL = set()
SRC_DIR = ROOT / "i18n"
OUT_DIR = ROOT / "src" / "shared" / "LangData"
EXEMPT_FILES = {
    "src/server/PlayerData.luau",  # 開発者向けの記録だけ
    "src/server/ReportNotifyService.luau",  # 運営の Slack 向け（遊ぶ人には見えない）
    "src/shared/LangCore.luau",
    "src/client/Localizer.luau",
}
LOG_LINE = re.compile(r"\b(warn|print|error|assert|logFailure)\(")
STAFF = re.compile(r'staff\s*=\s*$')
DELIMS = "：・　［］「」（）、"
JP = re.compile(r"[　-ヿ一-鿿＀-￯]")
SPEC = re.compile(r"%[-0-9.]*[sdif]")
KANA = re.compile(r"[぀-ヿ]")
CJK = re.compile(r"[぀-ヿ一-鿿]")


def unescape(s):
    out, i = [], 0
    while i < len(s):
        c = s[i]
        if c == "\\" and i + 1 < len(s):
            n = s[i + 1]
            out.append({"n": "\n", "t": "\t", '"': '"', "'": "'", "\\": "\\"}.get(n, "\\" + n))
            i += 2
            continue
        out.append(c)
        i += 1
    return "".join(out)


def tokens(src):
    """Luau のかんたんな字句わけ: ('str', 中身, 行, 行の頭の字の位置) / ('cat', '..', 行) / ('tok', 字, 行)"""
    i, n, line = 0, len(src), 1
    while i < n:
        c = src[i]
        if src.startswith("--", i):
            m = re.match(r"--\[(=*)\[", src[i:])
            if m:
                end = src.find("]" + m.group(1) + "]", i)
                end = n if end < 0 else end + len(m.group(1)) + 2
            else:
                end = src.find("\n", i)
                end = n if end < 0 else end
            line += src.count("\n", i, end)
            i = end
            continue
        if c in "\"'":
            j = i + 1
            while j < n and src[j] != c:
                if src[j] == "\\":
                    j += 1
                j += 1
            yield ("str", unescape(src[i + 1 : j]), line, i)
            i = j + 1
            continue
        m = re.match(r"\[(=*)\[", src[i:])
        if m:
            end = src.find("]" + m.group(1) + "]", i)
            body = src[i + len(m.group(0)) : end]
            if body.startswith("\n"):
                body = body[1:]
            yield ("str", body, line, i)
            line += src.count("\n", i, end)
            i = end + len(m.group(1)) + 2
            continue
        if src.startswith("..", i) and not src.startswith("...", i):
            yield ("cat", "..", line, i)
            i += 2
            continue
        if c == "\n":
            line += 1
            i += 1
            continue
        if c.isspace():
            i += 1
            continue
        m = re.match(r"[A-Za-z_][A-Za-z0-9_]*|\d+\.?\d*|.", src[i:])
        yield ("tok", m.group(0), line, i)
        i += len(m.group(0))


def collect():
    """画面の文を集める: [(文, 'ファイル:行', つないだ文の一部か)]"""
    found = []
    for path in sorted((ROOT / "src").rglob("*.luau")):
        rel = path.relative_to(ROOT).as_posix()
        if rel in EXEMPT_FILES:
            continue
        src = path.read_text(encoding="utf-8")
        lines = src.split("\n")
        toks = list(tokens(src))
        k = 0
        while k < len(toks):
            t = toks[k]
            if t[0] != "str":
                k += 1
                continue
            parts, j = [t[1]], k
            partial = k > 0 and toks[k - 1][0] == "cat"
            while j + 2 < len(toks) and toks[j + 1][0] == "cat" and toks[j + 2][0] == "str":
                parts.append(toks[j + 2][1])
                j += 2
            if j + 1 < len(toks) and toks[j + 1][0] == "cat":
                partial = True
            text = "".join(parts)
            code_line = lines[t[2] - 1] if t[2] - 1 < len(lines) else ""
            code_before = src[src.rfind("\n", 0, t[3]) + 1 : t[3]]
            k = j + 1
            if not JP.search(text):
                continue
            if LOG_LINE.search(code_line) or STAFF.search(code_before):
                continue
            if all(ch in DELIMS or ch in "！？ \n" for ch in text):
                continue
            found.append((text, "%s:%d" % (rel, t[2]), partial))
    # 表（JSON）の中の、看板に出す字（"text": "..."）
    for path in sorted((ROOT / "src" / "shared").glob("*.json")):
        rel = path.relative_to(ROOT).as_posix()
        for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            for m in re.finditer(r'"text"\s*:\s*"((?:[^"\\]|\\.)*)"', line):
                if JP.search(m.group(1)):
                    found.append((json.loads('"%s"' % m.group(1)), "%s:%d" % (rel, number), False))
    return found


def load_rows():
    rows = []
    for path in sorted(SRC_DIR.glob("*.json")):
        if path.name == "ignore.json":
            continue
        data = json.loads(path.read_text(encoding="utf-8"))
        for row in data:
            row["_file"] = path.name
            rows.append(row)
    return rows


def load_ignore():
    p = SRC_DIR / "ignore.json"
    return set(json.loads(p.read_text(encoding="utf-8"))) if p.exists() else set()


def build_tables(rows):
    tables = {code: {} for code in LANGS}
    for row in rows:
        for code in LANGS:
            v = row.get(code)
            if v:
                tables[code][row["ja"]] = v
    return tables


def render(table):
    return json.dumps(dict(sorted(table.items())), ensure_ascii=False, indent=1) + "\n"


# LM-DETAIL-003: Studio は 1 つのスクリプトの文字が 200,000 字をこえると書きこみに失敗することがある。
# 1 言語の表がこの字数をこえたら <code>.json・<code>_2.json … に分ける（Localizer がつなげて読む）。
PART_LIMIT = 150000


def render_parts(table):
    parts, cur = [], {}
    for k, v in sorted(table.items()):
        if len(render({k: v})) > PART_LIMIT:
            # 1 つの文だけで上限をこえるときは分けられないので止める（Codex PR #457 P3）
            sys.exit("i18n: 1 つの文だけで %d 字をこえています: %s" % (PART_LIMIT, k[:40]))
        cur[k] = v
        if len(render(cur)) > PART_LIMIT and len(cur) > 1:
            del cur[k]
            parts.append(render(cur))
            cur = {k: v}
    parts.append(render(cur))
    return parts


def part_path(code, i):
    return OUT_DIR / ("%s.json" % code if i == 0 else "%s_%d.json" % (code, i + 1))


def stale_parts(code, n):
    return [p for p in OUT_DIR.glob("%s_*.json" % code) if p.stem.split("_")[-1].isdigit() and int(p.stem.split("_")[-1]) > n]


# LOAD-WAIT-001: 入ってすぐ（LangData が届く前）に出す知らせの訳。src/first/LoadWait.client.luau が読む
FIRST_TEXT = "まわりを 読みこみ中… 少し待ってね"
FIRST_PATH = OUT_DIR.parents[1] / "first" / "LoadWaitText.json"


def render_first(tables):
    return render({code: tables[code].get(FIRST_TEXT, "") for code in LANGS})


# ---- ゲームの置きかえ（LangCore.luau）と同じ考えで、訳せるかを調べる ----
def template_regex(key):
    if "%" not in key:
        return None
    out, kinds, literal, i = [], 0, 0, 0
    pat = re.compile(r"%%|%[-0-9.]*[sdif]")
    for m in pat.finditer(key):
        lit = key[i : m.start()]
        out.append(re.escape(lit))
        literal += len(lit)
        if m.group(0) == "%%":
            out.append("%")
            literal += 1
        else:
            kinds += 1
            out.append("(.*?)" if m.group(0).endswith("s") else r"(-?[\d.]+)")
        i = m.end()
    out.append(re.escape(key[i:]))
    literal += len(key) - i
    if kinds == 0 or literal == 0:
        return None
    return re.compile("^" + "".join(out) + "$", re.S)


def make_covered(known):
    templates = [(k, template_regex(k)) for k in known]
    templates = [(k, r) for k, r in templates if r]

    def direct(text):
        if text in known:
            return True
        for _, r in templates:
            m = r.match(text)
            if m:
                return all(not JP.search(g or "") or covered(g, 1) for g in m.groups())
        return False

    def words(text):
        parts = [w for w in text.split(" ") if JP.search(w)]
        return " " in text and len(parts) > 0 and all(direct(w) for w in parts)

    def covered(text, depth=0):
        if not JP.search(text) or direct(text):
            return True
        if depth > 3:
            return False
        if "\n" in text:
            return all(covered(line, depth + 1) for line in text.split("\n"))
        pieces = [p.strip() for p in re.split("[" + DELIMS + "]", text)]
        pieces = [p for p in pieces if JP.search(p)]
        if len(pieces) >= 1 and re.search("[" + DELIMS + "]", text):
            return all(direct(p) or words(p) for p in pieces)
        return words(text)

    return covered


def check_row(row):
    """1 行の訳の形を調べる。問題の文のならびを返す"""
    problems = []
    ja = row["ja"]
    want = SPEC.findall(ja)
    for code in LANGS:
        v = row.get(code)
        if not v:
            continue
        if "{1}" in v:
            nums = sorted(set(re.findall(r"\{(\d)\}", v)))
            if nums != [str(i + 1) for i in range(len(want))]:
                problems.append("%s: {n} の数が %d 個とちがう: %s" % (code, len(want), v))
        else:
            got = SPEC.findall(v)
            if [g[-1] for g in got] != [w[-1] for w in want]:
                problems.append("%s: %%s %%d の数・順が日本語とちがう（%s ⇔ %s）: %s" % (code, want, got, v))
        if code in ("zh-cn", "zh-tw"):
            if KANA.search(v):
                problems.append("%s: かなが残っている: %s" % (code, v))
        elif CJK.search(v):
            problems.append("%s: 漢字・かなが残っている: %s" % (code, v))
        if v.count("\n") != ja.count("\n"):
            problems.append("%s: 改行の数が日本語とちがう: %s" % (code, v.replace("\n", "⏎")))
    return problems


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    args = set(sys.argv[1:])
    rows = load_rows()
    ignore = load_ignore()
    tables = build_tables(rows)

    problems = []
    seen = {}
    for row in rows:
        if row["ja"] in seen:
            problems.append("同じ日本語が 2 回ある（%s と %s）: %s" % (seen[row["ja"]], row["_file"], row["ja"]))
        seen[row["ja"]] = row["_file"]
        problems += ["%s: %s" % (row["_file"], p) for p in check_row(row)]

    if "--check" not in args and "--missing" not in args:
        OUT_DIR.mkdir(parents=True, exist_ok=True)
        for code in LANGS:
            parts = render_parts(tables[code])
            for i, text in enumerate(parts):
                part_path(code, i).write_text(text, encoding="utf-8", newline="\n")
            for old in stale_parts(code, len(parts)):
                old.unlink()
        FIRST_PATH.write_text(render_first(tables), encoding="utf-8", newline="\n")
        print("作った: src/shared/LangData/*.json（%d 行）" % len(rows))
        for p in problems:
            print("注意: " + p)
        return 1 if problems else 0

    if "--check" in args:
        for code in LANGS:
            parts = render_parts(tables[code])
            for i, text in enumerate(parts):
                path = part_path(code, i)
                if not path.exists() or path.read_text(encoding="utf-8") != text:
                    problems.append("src/shared/LangData/%s が古い（python scripts/i18n.py で作り直す）" % path.name)
            for old in stale_parts(code, len(parts)):
                problems.append("src/shared/LangData/%s はもう使わない（python scripts/i18n.py で作り直す）" % old.name)

        if not FIRST_PATH.exists() or FIRST_PATH.read_text(encoding="utf-8") != render_first(tables):
            problems.append("src/first/LoadWaitText.json が古い（python scripts/i18n.py で作り直す）")
        if FIRST_TEXT not in (FIRST_PATH.parent / "LoadWait.client.luau").read_text(encoding="utf-8"):
            problems.append("LoadWait.client.luau の文と scripts/i18n.py の FIRST_TEXT がちがう")

    strict = "--strict" in args
    texts = collect()
    covered_own = {code: make_covered(set(tables[code])) for code in LANGS}
    covered_en = make_covered(set(tables["en"]))
    missing_en, missing_other = [], {}
    for text, where, _partial in texts:
        if text in ignore:
            continue
        if not covered_en(text):
            missing_en.append("%s: %s" % (where, text.replace("\n", "⏎")))
            continue
        if strict:
            for code in LANGS[1:]:
                if code in PARTIAL:
                    continue
                if not covered_own[code](text):
                    missing_other.setdefault(code, []).append("%s: %s" % (where, text.replace("\n", "⏎")))

    if "--missing" in args:
        print("\n".join(missing_en))
        print("英語の訳がない画面の文: %d" % len(missing_en))
        return 0

    # 表の行に、9 言語の訳がそろっているか（PARTIAL の言語だけは数を知らせるだけ）
    for code in LANGS:
        lack = [row for row in rows if not row.get(code)]
        if not lack:
            continue
        if code in PARTIAL:
            print("お知らせ: %s の訳がない行 %d（英語を出す）" % (code, len(lack)))
        else:
            problems.append("%s の訳がない行が %d ある（i18n/*.json に \"%s\" を足す）:\n  " % (code, len(lack), code)
                            + "\n  ".join("%s: %s" % (r["_file"], r["ja"].replace("\n", "⏎")) for r in lack[:20]))
    if missing_en:
        problems.append("英語の訳がない画面の文が %d ある（python scripts/i18n.py --missing）:\n  " % len(missing_en) + "\n  ".join(missing_en[:40]))
    for code, items in missing_other.items():
        problems.append("%s の訳がない画面の文が %d ある:\n  " % (code, len(items)) + "\n  ".join(items[:20]))
    if problems:
        print("\n".join(problems))
        print("\nNG: %d 件" % len(problems))
        return 1
    print("OK: 画面の文 %d に英語の訳があり、表 %d 行の形も合っている。" % (len(texts), len(rows)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
