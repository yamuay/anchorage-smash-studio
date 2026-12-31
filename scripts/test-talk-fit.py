"""TALK-FULL-TEXT-001: 名所と神さまの説明が、どの言語・どの画面でもスクロールなしで板に入るかの見積もり（Roblox の外・luau CLI）。

動かし方: python scripts/test-talk-fit.py [luau の場所]
src/client/TalkFit.luau をそのまま動かす。字の幅は scripts/talk_fit_widths.json（Source Sans Pro と Noto Sans Thai の太字を測った値。
漢字・かなは、公開中の画面の画像で測った 1 字 = 字の大きさ × 0.69）。本物の Roblox の幅とは少しちがうので、Studio でも確かめる。
使える幅と高さは LandmarkTalk の landRoom・tallRoom の式を、下の画面の大きさで計算したもの。式を変えたら、ここも直す。
"""
import json
import pathlib
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
LANGS = ["ja", "en", "ko", "zh-cn", "zh-tw", "th", "id", "vi", "es", "pt"]


def s_of(w, h):
    return min(max(min(w, h) / 400, 1), 2.2)


def land(name, w, h, inset=0, left=8, top=96, bottom=90, menu=False, en=0):
    """タッチの横向き。bottom = 下のまん中のボタン（たたかう！）の上のはしまで。"""
    s = s_of(w, h)
    gui = w - inset * 2
    right = gui * 0.43
    if menu:  # 開いたメニューの左のはし（SideMenu: RIGHT 10・WIDTH 92・GAP 6）
        right = min(right, gui - 10 - 4 * 98 + 6 - 6)
    if right - left < 160 and left > 8:  # 「やめる」の下へ
        left, top = 8, max(top, 108)
    return dict(name=name, wide=True, en=en, w=max(160, right - left), h=h - bottom - top, k=s * 1.1, font=17 * s)


def tall(name, w, h, top, bottom=10, en=0):
    s = s_of(w, h)
    k = max(0.8, min(s * 1.5, (h - top - 10) / 268, w * 0.33 / 200))
    return dict(name=name, wide=False, en=en, w=200 * k, h=h - bottom - top, k=k, font=max(13 * k, 14))


SCREENS = [
    land("iPhone 16 横", 852, 393, 59),
    land("iPhone 16 横・モンコン中", 852, 393, 59, left=108, bottom=10),
    land("iPhone SE 横", 667, 375),
    land("iPhone SE 横・モンコン中", 667, 375, left=108, bottom=10),
    land("Galaxy A06 横", 800, 360),
    land("小さいスマホ 横", 640, 360),
    land("幅640 横・モンコン・メニュー", 640, 360, left=108, bottom=10, menu=True),
    land("iPhone SE 横・メニュー", 667, 375, menu=True),
    land("iPhone SE 横・英語の行", 667, 375, en=36),
    land("iPad 横", 1180, 820),
    tall("iPhone 16 たて", 393, 852, 200, 90),
    tall("iPhone SE たて", 375, 667, 200, 90),
    tall("小さいスマホ たて", 360, 640, 200, 90),
    tall("iPhone SE たて・英語の行", 375, 667, 200, 90, en=36),
    tall("iPad たて", 820, 1180, 200, 90),
    tall("PC 1920x1080", 1920, 1080, 64),
    tall("PC 1366x768・モンコン中", 1366, 768, 108),
    tall("PC 小さい窓 1024x576", 1024, 576, 108),
    tall("PC 小さい窓 800x450", 800, 450, 108),
]


def lua(v):
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return repr(v)
    if isinstance(v, str):
        return json.dumps(v, ensure_ascii=False)
    if isinstance(v, dict):
        return "{" + ",".join(f"[{lua(k)}]={lua(x)}" for k, x in v.items()) + "}"
    return "{" + ",".join(lua(x) for x in v) + "}"


def main() -> int:
    luau = sys.argv[1] if len(sys.argv) > 1 else "luau"
    rows = []
    for f in ("lm_detail", "god_talk"):
        rows += json.loads((ROOT / f"i18n/{f}.json").read_text(encoding="utf-8"))
    # 板の形はカードの 3 ページのうち いちばん長いページで決まるが、ここでは 1 ページずつ全部見る（答えは同じ）
    cards = [[lang, [[r[lang]] for r in rows]] for lang in LANGS]
    widths = json.loads((ROOT / "scripts/talk_fit_widths.json").read_text(encoding="utf-8"))
    module = (ROOT / "src/client/TalkFit.luau").read_text(encoding="utf-8").replace("--!strict", "").replace("export type", "type")
    test = (ROOT / "scripts/test-talk-fit.luau").read_text(encoding="utf-8")
    code = (
        f"local WIDTHS = {lua(widths)}\nlocal CARDS = {lua(cards)}\nlocal SCREENS = {lua(SCREENS)}\n"
        f"local TalkFit = (function()\n{module}\nend)()\n{test}"
    )
    with tempfile.TemporaryDirectory() as d:
        path = pathlib.Path(d) / "talk_fit.luau"
        path.write_text(code, encoding="utf-8")
        return subprocess.run([luau, str(path)]).returncode


if __name__ == "__main__":
    sys.exit(main())
