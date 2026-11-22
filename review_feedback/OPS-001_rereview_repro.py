"""Feed gh command strings to the hook; do not execute gh or make API requests."""
import json
import os
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
GUARD = ROOT / '.claude/hooks/guard.py'
CASES = [
    ('implicit POST control', 'gh api repos/example/repo/issues -f title=test', 2),
    ('quoted header then implicit POST', 'gh api repos/example/repo/issues -H "Accept: application/vnd.github+json" -f title=test', 2),
    ('quoted header then explicit POST', 'gh api repos/example/repo/issues -H "Accept: application/vnd.github+json" -X POST', 2),
    ('explicit POST before header control', 'gh api repos/example/repo/issues -X POST -H "Accept: application/vnd.github+json"', 2),
    ('quoted header then explicit GET control', 'gh api repos/example/repo/issues -H "Accept: application/vnd.github+json" -X GET', 0),
    ('header without whitespace control', 'gh api repos/example/repo/issues -H Accept:application/vnd.github+json -f title=test', 2),
]
failures = 0
for name, command, expected in CASES:
    result = subprocess.run(
        [sys.executable, str(GUARD)],
        input=json.dumps({'tool_name': 'Bash', 'cwd': str(ROOT), 'tool_input': {'command': command}}),
        text=True, capture_output=True,
        env=dict(os.environ, CLAUDE_PROJECT_DIR=str(ROOT)),
    )
    passed = result.returncode == expected
    failures += not passed
    print(f'{"PASS" if passed else "FAIL"}: {name}: exit={result.returncode}, expected={expected}')
sys.exit(1 if failures else 0)
