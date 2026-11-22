#!/usr/bin/env python3
"""PreToolUse guard for ANCHORAGE SMASH STUDIO (OPS-001).

Enforces the rules that CLAUDE.md / HANDOFF.md table D / AGENTS.md state in prose:

  1. Edit/Write inside this repo is refused while on main/master (or detached HEAD).
  2. Edit/Write may not put  "passes": true  into feature_list.json
     (only the human may, after a Play acceptance).
  3. Bash/PowerShell may not run git commit/push/merge/rebase/reset/tag/...,
     nor gh commands that publish or change PRs/issues/releases.
     (Git writes and PR publication are the human's under HANDOFF table D.)

Exit code 2 = block; the stderr text is shown to Claude.
Any internal error fails OPEN (exit 0) so a broken hook never bricks a session;
settings.json `permissions.deny` is the second layer.
"""
from __future__ import annotations

import json
import os
import re
import subprocess
import sys

GIT_BLOCKED = {
    "commit", "push", "merge", "rebase", "reset", "tag", "cherry-pick",
    "revert", "am", "pull", "switch", "checkout", "restore", "clean", "stash",
    "branch",  # only blocked when it is not a read-only form, see below
}
GIT_BRANCH_READONLY = {"--show-current", "--list", "-l", "-a", "-r", "-v", "-vv", "--contains"}
GH_BLOCKED = {
    ("pr", "create"), ("pr", "merge"), ("pr", "edit"), ("pr", "close"),
    ("pr", "reopen"), ("pr", "ready"), ("pr", "review"), ("pr", "comment"),
    ("issue", "create"), ("issue", "edit"), ("issue", "close"),
    ("issue", "comment"), ("issue", "delete"),
    ("release", "create"), ("release", "delete"), ("release", "edit"),
    ("repo", "edit"), ("repo", "delete"), ("repo", "create"),
    ("workflow", "run"),
}
WRITE_TOOLS = {"Edit", "Write", "MultiEdit", "NotebookEdit"}
SHELL_TOOLS = {"Bash", "PowerShell"}


def block(msg: str) -> None:
    sys.stderr.write(msg.rstrip() + "\n")
    sys.exit(2)


def repo_root(data: dict) -> str:
    return os.path.normcase(os.path.abspath(
        os.environ.get("CLAUDE_PROJECT_DIR") or data.get("cwd") or os.getcwd()))


def current_branch(root: str) -> str:
    try:
        out = subprocess.run(
            ["git", "-C", root, "branch", "--show-current"],
            capture_output=True, text=True, timeout=5, check=True,
        ).stdout.strip()
        return out
    except Exception:
        return "?"  # unknown -> do not block


def inside(root: str, path: str) -> bool:
    p = os.path.normcase(os.path.abspath(path))
    return p == root or p.startswith(root + os.sep)


def check_write(data: dict) -> None:
    ti = data.get("tool_input") or {}
    path = ti.get("file_path") or ti.get("notebook_path")
    if not path:
        return
    root = repo_root(data)
    if not os.path.isabs(path):
        path = os.path.join(root, path)
    if not inside(root, path):
        return  # memory files, scratchpad, other repos: not our business

    branch = current_branch(root)
    if branch in ("main", "master", ""):
        block(
            "BLOCKED: this repo is on '%s' (or a detached HEAD). CLAUDE.md: never develop "
            "directly on main; one feature per branch/PR. Ask the human to create/select the "
            "feature branch (HANDOFF.md table D), then retry." % (branch or "detached")
        )

    rel = os.path.relpath(path, root).replace("\\", "/")
    if rel == "feature_list.json":
        text = ti.get("content") or ti.get("new_string") or ""
        for e in ti.get("edits") or []:
            text += "\n" + (e.get("new_string") or "")
        if re.search(r'"passes"\s*:\s*true', text):
            block(
                "BLOCKED: feature_list.json must keep passes:false until the human has "
                "completed the required Play acceptance (HANDOFF.md / AGENTS.md). "
                "Propose the change to the human instead."
            )


def strip_quoted(cmd: str) -> str:
    """Blank out quoted string bodies so `echo "git commit"` is not a false positive."""
    cmd = re.sub(r'"(?:[^"\\]|\\.)*"', '""', cmd)
    return re.sub(r"'[^']*'", "''", cmd)


def segments(cmd: str):
    for seg in re.split(r"&&|\|\||;|\||\r?\n", strip_quoted(cmd)):
        toks = seg.strip().split()
        if toks:
            yield toks


def git_sub(toks: list[str]):
    """Return (subcommand, rest_tokens) for a `git ...` token list, or None."""
    exe = os.path.basename(toks[0].strip("'\"&")).lower()
    if exe not in ("git", "git.exe"):
        return None
    i = 1
    while i < len(toks):
        t = toks[i]
        if t in ("-C", "-c", "--git-dir", "--work-tree", "--namespace"):
            i += 2
            continue
        if t.startswith("-"):
            i += 1
            continue
        return t, toks[i + 1:]
    return "", []


def check_shell(data: dict) -> None:
    cmd = (data.get("tool_input") or {}).get("command") or ""
    for toks in segments(cmd):
        g = git_sub(toks)
        if g is not None:
            sub, rest = g
            if sub in GIT_BLOCKED:
                if sub == "branch" and (not rest or all(r in GIT_BRANCH_READONLY for r in rest)):
                    continue
                block(
                    "BLOCKED: 'git %s' is a Git write. HANDOFF.md table D reserves "
                    "commit/push/branch/merge-type operations for the human. Prepare the "
                    "change and give the human the exact commands or a draft commit "
                    "message instead." % sub
                )
        exe = os.path.basename(toks[0].strip("'\"&")).lower()
        if exe in ("gh", "gh.exe") and len(toks) >= 3:
            args = [t for t in toks[1:] if not t.startswith("-")]
            pair = tuple(args[:2])
            if pair in GH_BLOCKED:
                block(
                    "BLOCKED: 'gh %s %s' publishes or modifies GitHub state. PR/issue "
                    "publication is the human's (HANDOFF.md table D). Draft the text "
                    "(see /pr-draft) and let the human submit it." % pair
                )
            if args[:1] == ["api"] and re.search(
                r"(-X|--method)[ =]*(POST|PUT|PATCH|DELETE)", cmd, re.I
            ):
                block("BLOCKED: gh api write calls are human-only (HANDOFF.md table D).")


def main() -> None:
    try:
        data = json.load(sys.stdin)
    except Exception:
        return
    tool = data.get("tool_name", "")
    try:
        if tool in WRITE_TOOLS:
            check_write(data)
        elif tool in SHELL_TOOLS:
            check_shell(data)
    except SystemExit:
        raise
    except Exception:
        return  # fail open


if __name__ == "__main__":
    main()
