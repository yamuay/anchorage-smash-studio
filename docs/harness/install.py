#!/usr/bin/env python3
"""Copy the development-harness templates into another repository.

    python docs/harness/install.py <target-repo> [--python "py -3"] [--force]

Copies (never overwrites an existing file unless --force is given):

    templates/CLAUDE.template.md           -> CLAUDE.md
    templates/AGENTS.template.md           -> AGENTS.md
    templates/MERGE_PROCEDURE.template.md  -> docs/MERGE_PROCEDURE.md
    templates/BRUSHUP_PROMPT.template.md   -> docs/BRUSHUP_PROMPT.md
    templates/progress.template.md         -> progress.md
    templates/feature_list.template.json   -> feature_list.json
    templates/dot-claude/**                -> .claude/**
    templates/dot-github/**                -> .github/**

`{{PYTHON}}` in .claude/settings.json becomes the command that starts Python on the
development machine: `py -3` on Windows, `python3` elsewhere, or the value of --python.
Nothing is committed and no git command is run. Read the printed next steps afterwards.
"""
from __future__ import annotations

import argparse
import os
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
TEMPLATES = os.path.join(HERE, "templates")

SINGLE = {
    "CLAUDE.template.md": "CLAUDE.md",
    "AGENTS.template.md": "AGENTS.md",
    "MERGE_PROCEDURE.template.md": os.path.join("docs", "MERGE_PROCEDURE.md"),
    "BRUSHUP_PROMPT.template.md": os.path.join("docs", "BRUSHUP_PROMPT.md"),
    "progress.template.md": "progress.md",
    "feature_list.template.json": "feature_list.json",
}
TREES = {"dot-claude": ".claude", "dot-github": ".github"}


def plan():
    for src, dst in SINGLE.items():
        yield os.path.join(TEMPLATES, src), dst
    for src_dir, dst_dir in TREES.items():
        base = os.path.join(TEMPLATES, src_dir)
        for folder, _dirs, files in os.walk(base):
            for name in files:
                if name.endswith(".pyc"):
                    continue
                full = os.path.join(folder, name)
                yield full, os.path.join(dst_dir, os.path.relpath(full, base))


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("target", help="path of the repository to install into")
    ap.add_argument("--python", default="py -3" if os.name == "nt" else "python3",
                    help="command that starts Python on the development machine")
    ap.add_argument("--force", action="store_true", help="overwrite existing files")
    args = ap.parse_args()

    target = os.path.abspath(args.target)
    if not os.path.isdir(target):
        print("ERROR: not a folder: %s" % target)
        return 1
    if not os.path.exists(os.path.join(target, ".git")):
        print("ERROR: %s is not the top of a git repository (.git not found)." % target)
        return 1

    copied, skipped = [], []
    for src, rel in plan():
        dst = os.path.join(target, rel)
        if os.path.exists(dst) and not args.force:
            skipped.append(rel)
            continue
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        if rel.replace("\\", "/") == ".claude/settings.json":
            with open(src, encoding="utf-8") as f:
                text = f.read().replace("{{PYTHON}}", args.python)
            with open(dst, "w", encoding="utf-8", newline="\n") as f:
                f.write(text)
        else:
            shutil.copyfile(src, dst)
        copied.append(rel)

    for rel in copied:
        print("copied   %s" % rel)
    for rel in skipped:
        print("SKIPPED  %s (already exists; merge by hand or pass --force)" % rel)
    print("""
Next steps:
  1. Fill in the <...> placeholders in CLAUDE.md, AGENTS.md, docs/MERGE_PROCEDURE.md
     and docs/BRUSHUP_PROMPT.md.
  2. Edit .claude/hooks/guard_config.json (frozen files, acceptance flag, launcher-only tools).
  3. Replace the build step in .github/workflows/ci.yml and add the build command to the
     allow list in .claude/settings.json.
  4. Run:  %s .claude/hooks/test_guard.py   (must print ALL PASS)
  5. Add  .claude/settings.local.json  and  __pycache__/  to .gitignore.
  6. Commit on a work branch and open a PR. Turn on branch protection for main if the plan allows.
""" % args.python)
    return 0


if __name__ == "__main__":
    sys.exit(main())
