#!/usr/bin/env python3
"""Regression tests for guard.py.  Run:  py -3 .claude/hooks/test_guard.py"""
import json
import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
GUARD = os.path.join(HERE, "guard.py")
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))


def run(payload, project_dir=ROOT):
    env = dict(os.environ, CLAUDE_PROJECT_DIR=project_dir)
    p = subprocess.run(
        [sys.executable, GUARD], input=payload if isinstance(payload, str) else json.dumps(payload),
        capture_output=True, text=True, env=env,
    )
    return p.returncode


def sh(cmd, tool="Bash"):
    return {"tool_name": tool, "tool_input": {"command": cmd}}


fails = []


def check(name, got, want):
    ok = got == want
    print(("PASS" if ok else "FAIL"), name, "(exit=%s, want %s)" % (got, want))
    if not ok:
        fails.append(name)


# --- shell: blocked
for name, cmd in [
    ("git commit", "git commit -m x"),
    ("git -C push", "git -C . push origin x"),
    ("chained merge", "git status && git merge foo"),
    ("git reset --hard", "git reset --hard HEAD~1"),
    ("git checkout", "git checkout main"),
    ("git branch new", "git branch newone"),
    ("git tag", "git tag v1"),
    ("gh pr create", "gh pr create --title x"),
    ("gh pr merge", "gh pr merge 3 --squash"),
    ("gh api POST", "gh api repos/a/b/issues -X POST"),
    # bypass attempts found by self-test (2026-11-22)
    ("quoted subcommand", 'git "commit" -m x'),
    ("single-quoted subcommand", "git 'push' origin x"),
    ("split quotes", 'git comm""it -m x'),
    ("bash -c wrapper", 'bash -c "git commit -m x"'),
    ("cmd /c wrapper", "cmd /c git commit -m x"),
    ("nested wrapper", "bash -c \"cmd /c git push\""),
    ("call operator", "& git commit -m x"),
    ("env assignment prefix", "GIT_DIR=. git commit -m x"),
    ("env wrapper", "env git push"),
    ("quoted git path with space", '"C:/Program Files/Git/cmd/git.exe" commit -m x'),
    ("gh via bash -c", 'bash -c "gh pr merge 3"'),
    ("powershell -Command wrapper", 'powershell -NoProfile -Command "git push"'),
]:
    check("block: " + name, run(sh(cmd)), 2)
check("block: PowerShell gh pr create", run(sh("gh pr create", "PowerShell")), 2)

# --- shell: allowed
for name, cmd in [
    ("git status", "git status --short"),
    ("git log --grep=commit", "git log --grep=commit"),
    ("git diff", "git diff main...HEAD --stat"),
    ("git branch --show-current", "git branch --show-current"),
    ("echo mentioning git commit", 'echo "do not run git commit here"'),
    ("gh pr view", "gh pr view 1"),
    ("gh api GET", "gh api repos/a/b/pulls/1"),
    ("rojo build", "rojo build -o build/x.rbxl"),
    ("echo with quoted git commit", 'echo "git commit and git push"'),
    ("grep for git commit text", 'grep -rn "git commit" docs'),
    ("bash -c harmless", 'bash -c "git status"'),
    ("commit message mentioning push", 'git log -1 --format="%s push"'),
    ("quoted git path, read-only", '"C:/Program Files/Git/cmd/git.exe" status'),
]:
    check("allow: " + name, run(sh(cmd)), 0)

# --- writes
tmp = tempfile.mkdtemp()
subprocess.run(["git", "-C", tmp, "init", "-q", "-b", "main"], check=True)
w = lambda path, **k: {"tool_name": "Write", "tool_input": dict(file_path=path, **k)}
check("block: write in repo on main", run(w(os.path.join(tmp, "a.txt"), content="x"), tmp), 2)
subprocess.run(["git", "-C", tmp, "switch", "-q", "-c", "feat/x"], check=True)
check("allow: write in repo on feature branch", run(w(os.path.join(tmp, "a.txt"), content="x"), tmp), 0)
check("block: passes true (Write)", run(w(os.path.join(tmp, "feature_list.json"), content='{"passes": true}'), tmp), 2)
check("block: passes true (Edit)", run({"tool_name": "Edit", "tool_input": {"file_path": os.path.join(tmp, "feature_list.json"), "new_string": '"passes":true'}}, tmp), 2)
check("allow: passes false", run(w(os.path.join(tmp, "feature_list.json"), content='{"passes": false}'), tmp), 0)
check("allow: write outside repo", run(w(os.path.join(tempfile.gettempdir(), "zz_guard_test.txt"), content="x"), tmp), 0)
check("allow: garbage stdin (fail open)", run("not json"), 0)

print("\n%s" % ("ALL PASS" if not fails else "FAILED: %s" % fails))
sys.exit(1 if fails else 0)
