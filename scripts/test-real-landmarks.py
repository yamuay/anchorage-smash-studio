"""LM-REAL-COVER-001: 地図どおりの街の名所の札を、Roblox の外（luau CLI）で動かして確かめる。

動かし方: python scripts/test-real-landmarks.py [luau の場所]
RealLandmarks・RealLinkMap・LandmarkBook と、RealCity.buildLabels・RealAreas.checkLabels の中身をそのまま動かす（Roblox の部品はまねた物）。
place の一覧（Places）は Git に無いので、公開の緯度と経度の目安（docs/proposals/town_lm100/landmarks100.py）から作った仮の一覧を使う。
CI では動かさない（luau が無い）。CI は scripts/check-real-landmarks.py。
"""
import pathlib
import re
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent


def read(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


def module(path: str) -> str:
    return "(function()\n" + read(path).replace("--!strict", "").replace("export type", "type") + "\nend)()"


def function(path: str, name: str) -> str:
    """local function <name> … end（行の先頭の end まで）"""
    return re.search(r"^local function %s\(.*?^end\n" % name, read(path), re.S | re.M).group(0)


def main() -> int:
    luau = sys.argv[1] if len(sys.argv) > 1 else "luau"
    size = re.search(r"REALMAP = \{.*?SIZE = (\{[^}]*\})", read("src/shared/Config.luau"), re.S).group(1)
    geo = re.findall(r'\("(lm_\w+)","[^"]+","[^"]+",([\d.]+),([\d.]+),', read("docs/proposals/town_lm100/landmarks100.py"))
    rough = ",".join(f"{i}={{{lat},{lon}}}" for i, lat, lon in geo)
    code = read("scripts/test-real-landmarks.luau")
    for key, text in {
        "--@BOOK100": module("src/shared/LandmarkBook100.luau"),
        "--@BOOK": module("src/shared/LandmarkBook.luau"),
        "--@LINK": module("src/shared/RealLinkMap.luau"),
        "--@MARKS": module("src/shared/RealLandmarks.luau"),
        "--@SIZE": size,
        "--@ROUGH": "{" + rough + "}",
        "--@buildLabels": function("src/server/RealCity.luau", "buildLabels"),
        "--@checkLabels": function("src/server/RealAreas.luau", "checkLabels"),
    }.items():
        code = code.replace(key + "\n", text + "\n")
    with tempfile.TemporaryDirectory() as d:
        path = pathlib.Path(d) / "real_landmarks.luau"
        path.write_text(code, encoding="utf-8")
        return subprocess.run([luau, str(path)]).returncode


if __name__ == "__main__":
    sys.exit(main())
