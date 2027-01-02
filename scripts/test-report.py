"""REPORT-CARE-001: scripts/test-report.luau に ReportNotifyService.luau と Config の REPORT_NOTIFY を入れて luau CLI で動かす。
luau CLI には io がなく、require した部品の中の game などをまねられないため、1 つの文にまとめて動かす（test-playlog.py と同じ形）。
使い方: python scripts/test-report.py [luau の場所]（既定は PATH の luau）
"""
import pathlib
import re
import subprocess
import sys
import tempfile

root = pathlib.Path(__file__).resolve().parent.parent
test = (root / "scripts" / "test-report.luau").read_text(encoding="utf-8")
mod = (root / "src" / "server" / "ReportNotifyService.luau").read_text(encoding="utf-8")
config = (root / "src" / "shared" / "Config.luau").read_text(encoding="utf-8")
block = re.search(r"^Config\.REPORT_NOTIFY = \{\n.*?^\}\n", config, re.S | re.M)
assert block, "Config.REPORT_NOTIFY が見つからない"
assert "--@@MODULE@@" in test and "--@@CONFIG@@" in test
src = test.replace("--@@CONFIG@@", block.group(0)).replace("--@@MODULE@@", mod)
with tempfile.TemporaryDirectory() as d:
    f = pathlib.Path(d) / "test_report_all.luau"
    f.write_text(src, encoding="utf-8")
    luau = sys.argv[1] if len(sys.argv) > 1 else "luau"
    sys.exit(subprocess.run([luau, str(f)]).returncode)
