"""PLAY-STEPS-003: scripts/test-playsteps.luau に PlayTrackService.luau の中身を入れて luau CLI で動かす（test-playlog.py と同じ作り）。
使い方: python scripts/test-playsteps.py [luau の場所]（既定は PATH の luau）
"""
import pathlib
import subprocess
import sys
import tempfile

root = pathlib.Path(__file__).resolve().parent.parent
test = (root / "scripts" / "test-playsteps.luau").read_text(encoding="utf-8")
mod = (root / "src" / "server" / "PlayTrackService.luau").read_text(encoding="utf-8")
assert "--@@MODULE@@" in test
src = test.replace("--@@MODULE@@", mod)
with tempfile.TemporaryDirectory() as d:
    f = pathlib.Path(d) / "test_playsteps_all.luau"
    f.write_text(src, encoding="utf-8")
    luau = sys.argv[1] if len(sys.argv) > 1 else "luau"
    sys.exit(subprocess.run([luau, str(f)]).returncode)
