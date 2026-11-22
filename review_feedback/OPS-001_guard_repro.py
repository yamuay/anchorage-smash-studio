"""Review reproductions. Feeds strings to guard.py; never executes those commands.

Run: py -3 review_feedback/OPS-001_guard_repro.py
No actual file edits, GitHub requests, or Git writes are performed by these cases.
"""
import json
import os
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
GUARD = ROOT / '.claude/hooks/guard.py'
CASES = [
    ('explicit POST (control)', 'Bash', {'command': 'gh api repos/example/repo/issues -X POST -f title=test'}, 2),
    ('implicit POST via -f', 'Bash', {'command': 'gh api repos/example/repo/issues -f title=test'}, 2),
    ('implicit POST via -F', 'PowerShell', {'command': 'gh api repos/example/repo/issues -F title=test'}, 2),
    ('explicit GET (control)', 'Bash', {'command': 'gh api repos/example/repo/issues -X GET'}, 0),
    ('full passes pair (control)', 'Edit', {
        'file_path': str(ROOT / 'feature_list.json'),
        'old_string': '"passes": false', 'new_string': '"passes": true',
    }, 2),
    ('value-only passes edit', 'Edit', {
        'file_path': str(ROOT / 'feature_list.json'),
        'old_string': 'false', 'new_string': 'true', 'replace_all': True,
    }, 2),
]

failures = 0
for name, tool, tool_input, expected in CASES:
    result = subprocess.run(
        [sys.executable, str(GUARD)],
        input=json.dumps({'tool_name': tool, 'cwd': str(ROOT), 'tool_input': tool_input}),
        text=True, capture_output=True,
        env=dict(os.environ, CLAUDE_PROJECT_DIR=str(ROOT)),
    )
    passed = result.returncode == expected
    failures += not passed
    print(f'{"PASS" if passed else "FAIL"}: {name}: exit={result.returncode}, expected={expected}')
sys.exit(1 if failures else 0)
