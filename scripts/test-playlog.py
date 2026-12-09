"""PLAY-LOG-001: scripts/test-playlog.luau に PlayLogService.luau の中身を入れて luau CLI で動かす。
luau CLI には io がなく、require した部品の中の game などをまねられないため、1 つの文にまとめて動かす。
使い方: python scripts/test-playlog.py [luau の場所]（既定は PATH の luau）
"""
import pathlib
import subprocess
import sys
import tempfile

root = pathlib.Path(__file__).resolve().parent.parent
test = (root / "scripts" / "test-playlog.luau").read_text(encoding="utf-8")
mod = (root / "src" / "server" / "PlayLogService.luau").read_text(encoding="utf-8")
assert "--@@MODULE@@" in test
src = test.replace("--@@MODULE@@", mod)
with tempfile.TemporaryDirectory() as d:
    f = pathlib.Path(d) / "test_playlog_all.luau"
    f.write_text(src, encoding="utf-8")
    luau = sys.argv[1] if len(sys.argv) > 1 else "luau"
    sys.exit(subprocess.run([luau, str(f)]).returncode)
