#!/usr/bin/env python3
"""SessionStart context for ANCHORAGE SMASH STUDIO (OPS-001).

Prints a short status block that Claude Code adds to the session context.
Read-only: it only runs `git branch/status` and reads HANDOFF.md.
"""
from __future__ import annotations

import os
import re
import subprocess

root = os.environ.get("CLAUDE_PROJECT_DIR") or os.getcwd()


def git(*args: str) -> str:
    try:
        return subprocess.run(
            ["git", "-C", root, *args], capture_output=True, text=True, timeout=5
        ).stdout.strip()
    except Exception:
        return "?"


branch = git("branch", "--show-current") or "(detached)"
dirty = len([l for l in git("status", "--short").splitlines() if l.strip()])

phase = frozen = ""
try:
    with open(os.path.join(root, "HANDOFF.md"), encoding="utf-8") as f:
        head = f.read(3000)
    m = re.search(r"^phase:\s*(\S+)", head, re.M)
    phase = m.group(1) if m else ""
    m = re.search(r"^requirements_frozen:\s*(\S+)", head, re.M)
    frozen = m.group(1) if m else ""
except Exception:
    pass

lines = [
    "[ANCHORAGE ops] branch=%s  uncommitted=%d  HANDOFF phase=%s requirements_frozen=%s"
    % (branch, dirty, phase or "?", frozen or "?"),
]
if branch in ("main", "master", "(detached)"):
    lines.append(
        "WARNING: on %s. Edits in this repo are blocked by .claude/hooks/guard.py. "
        "Ask the human to create/select the feature branch before any change." % branch
    )
lines += [
    "Rules in force: human does git commit/push/PR/merge (HANDOFF table D); "
    "one feature ID per branch/PR; passes:true only after human Play acceptance; "
    "PRIVATE until human approves PUBLIC; Codex reviews the PR (never self-review); "
    "report test results as PASS / FAIL / NOT RUN with evidence.",
    "Entry points: /start-feature <ID>, /concept-brief, /playtest-evidence <ID>, "
    "/pr-draft <ID>, /pdca-weekly. See .claude/README.md.",
]
print("\n".join(lines))
