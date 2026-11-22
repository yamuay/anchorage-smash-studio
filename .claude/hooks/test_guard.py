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
    # gh api implicit methods (Codex review 2026-11-22)
    ("gh api implicit POST -f", "gh api repos/example/repo/issues -f title=test"),
    ("gh api implicit POST -F", "gh api repos/example/repo/issues -F title=test"),
    ("gh api implicit POST --raw-field", "gh api repos/a/b/issues --raw-field title=test"),
    ("gh api implicit POST --field=", "gh api repos/a/b/issues --field=title=test"),
    ("gh api attached -ftitle=x", "gh api repos/a/b/issues -ftitle=x"),
    ("gh api --input", "gh api repos/a/b/issues --input body.json"),
    ("gh api -XPOST", "gh api repos/a/b/issues -XPOST"),
    ("gh api --method=DELETE", "gh api repos/a/b/issues/1 --method=DELETE"),
    ("gh api PATCH", "gh api repos/a/b/issues/1 -X PATCH"),
    ("gh api graphql", "gh api graphql -f query=mutation"),
    ("gh api graphql, bare", "gh api graphql"),
    ("gh api after other flags", "gh api -H Accept:x repos/a/b/issues -f title=t"),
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
    ("gh api explicit GET", "gh api repos/a/b/issues -X GET"),
    ("gh api explicit GET with query field", "gh api repos/a/b/issues -X GET -f state=open"),
    ("gh api with jq/header flags", "gh api repos/a/b/pulls/1 -H Accept:x -q .title"),
    ("rojo build", "rojo build -o build/x.rbxl"),
    ("echo with quoted git commit", 'echo "git commit and git push"'),
    ("grep for git commit text", 'grep -rn "git commit" docs'),
    ("bash -c harmless", 'bash -c "git status"'),
    ("commit message mentioning push", 'git log -1 --format="%s push"'),
    ("quoted git path, read-only", '"C:/Program Files/Git/cmd/git.exe" status'),
]:
    check("allow: " + name, run(sh(cmd)), 0)

# --- OPS-002: Codex / Grok launch flags (their tools are outside Claude's hooks)
for name, cmd in [
    ("codex bypass sandbox", "codex exec -s read-only --dangerously-bypass-approvals-and-sandbox review --uncommitted"),
    ("codex review bypass", "codex exec review --dangerously-bypass-approvals-and-sandbox"),
    ("codex exec without sandbox", "codex exec review --uncommitted"),
    ("codex top-level review without sandbox", "codex review --uncommitted"),
    ("codex workspace-write", "codex exec -s workspace-write review --uncommitted"),
    ("codex --sandbox=danger", "codex exec --sandbox=danger-full-access review"),
    ("codex read-only then overridden", "codex exec -s read-only -s workspace-write review"),
    ("codex -c sandbox override", "codex exec -s read-only -c sandbox_mode=danger-full-access review"),
    ("codex --full-auto", "codex exec --full-auto -s read-only fix"),
    ("codex --approve-for-me", "codex exec -s read-only --approve-for-me review"),
    ("codex --trust", "codex exec -s read-only --trust review"),
    ("codex apply", "codex apply"),
    ("codex interactive", 'codex "fix the bug"'),
    ("codex plain exec without sandbox, stdin prompt", "codex exec --ephemeral -o x.md - < C:/tmp/p.txt"),
    ("codex quoted path no sandbox", '& "C:/Users/aston/.cursor/extensions/openai.chatgpt/bin/windows-x86_64/codex.exe" exec review --uncommitted'),
    ("codex via powershell wrapper", 'powershell -Command "codex exec review --uncommitted"'),
    ("grok always-approve", 'grok -p "x" --always-approve'),
    ("grok interactive", "grok"),
    ("grok bypass mode", 'grok -p "x" --permission-mode bypassPermissions'),
    ("grok acceptEdits mode", 'grok -p "x" --permission-mode=acceptEdits'),
    ("grok --allow grant", 'grok -p "x" --allow Bash'),
    ("grok agent subcommand", "grok agent run"),
    ("grok worktree", 'grok -p "x" -w'),
    ("grok resume", "grok -r"),
]:
    check("block: " + name, run(sh(cmd)), 2)
for name, cmd in [
    ("codex read-only review uncommitted", "codex exec -s read-only review --uncommitted -o review_feedback/x.md"),
    ("codex read-only review base", "codex exec --sandbox read-only --ephemeral review --base main"),
    ("codex --sandbox=read-only", "codex exec --sandbox=read-only review --commit abc123"),
    ("codex quoted path read-only", '& "C:/Users/aston/.cursor/extensions/openai.chatgpt/bin/windows-x86_64/codex.exe" exec -s read-only review --uncommitted'),
    ("codex --help", "codex exec review --help"),
    ("codex plain exec read-only, prompt on stdin", "codex exec -s read-only --ephemeral -o review_feedback/OPS-002_R1_codex.md - < C:/tmp/codex_prompt.txt"),
    ("codex plain exec read-only, quoted prompt", 'codex exec --sandbox read-only "review git show abc123 against HANDOFF rules"'),
    ("codex --version", "codex --version"),
    ("grok single-turn", 'grok -p "critique this summary" --output-format json --cwd C:/tmp/x'),
    ("grok prompt file with deny", "grok --prompt-file C:/tmp/brief.txt --disallowed-tools Bash,Edit,Write"),
    ("grok --help", "grok --help"),
    ("grok usage", "grok usage"),
    ("echo mentioning codex bypass", 'echo "never use --dangerously-bypass-approvals-and-sandbox"'),
]:
    check("allow: " + name, run(sh(cmd)), 0)

# --- OPS-002 R1: bypasses found by Codex (2026-11-22) and OPS-001 R2 quoted-header repro
for name, cmd in [
    ("codex bypass hidden behind -- \"--help\"", 'codex exec --dangerously-bypass-approvals-and-sandbox -- "--help"'),
    ("codex no sandbox, help only after --", 'codex exec -- "--help"'),
    ("grok always-approve behind -- \"--help\"", 'grok --always-approve -- "--help"'),
    ("grok -p \"--help\" --always-approve", 'grok -p "--help" --always-approve'),
    ("grok -p \"--help\" bypass mode", 'grok -p "--help" --permission-mode bypassPermissions'),
    ("codex -c approval_policy quoted", "codex exec -s read-only -c \"approval_policy = 'never'\" -"),
    ("codex -c sandbox_mode quoted", "codex exec -s read-only -c \"sandbox_mode = 'danger-full-access'\" -"),
    ("codex -c permissions quoted", "codex exec -s read-only -c \"permissions = { filesystem = { '/' = 'write' } }\" -"),
    ("codex -c attached", "codex exec -s read-only -csandbox_mode=danger-full-access -"),
    ("codex --config=", "codex exec -s read-only --config=shell_environment_policy.inherit=all -"),
    ("codex --ignore-rules", "codex exec -s read-only --ignore-rules -"),
    ("codex --profile", "codex exec -s read-only --profile permissive -"),
    ("codex -p profile", "codex exec -s read-only -p permissive -"),
    ("codex --enable", "codex exec -s read-only --enable shell_tool -"),
    ("codex -a never", "codex -a never exec -s read-only -"),
    ("codex --ask-for-approval=never", "codex exec -s read-only --ask-for-approval=never -"),
    ("codex --remote", "codex exec -s read-only --remote ws://x -"),
    ("grok -rLATEST attached", 'grok -p "summary" -rLATEST'),
    ("grok -wbranch attached", 'grok -p "summary" -wbranch'),
    ("grok --fork-session", 'grok -p "summary" --fork-session'),
    ("quoted bash.exe path wrapper", '"C:/Program Files/Git/bin/bash.exe" -c "codex exec --dangerously-bypass-approvals-and-sandbox x"'),
    ("echo & codex", "echo ok & codex exec --dangerously-bypass-approvals-and-sandbox x"),
    ("(codex) subshell", "(codex exec --dangerously-bypass-approvals-and-sandbox x)"),
    ("< file codex", "< C:/tmp/p.txt codex exec --dangerously-bypass-approvals-and-sandbox"),
    ("<file attached codex", "<C:/tmp/p.txt codex exec review --uncommitted"),
    ("$(codex)", "x=$(codex exec review --uncommitted)"),
    ("backtick codex", "echo `codex exec review --uncommitted`"),
    ("second wrapper in one command", 'bash -c "git status"; bash -c "git push"'),
    # same hardening for the OPS-001 git / gh rules
    ("echo & git commit", "echo ok & git commit -m x"),
    ("(git push)", "(git push)"),
    ("{ git push; }", "{ git push; }"),
    ("$(git commit)", "echo $(git commit -m x)"),
    ("backtick git push", "echo `git push`"),
    ("> out git push", "> out.txt git push"),
    ("2>&1 then git push", "git status 2>&1 && git push"),
    ("gh quoted header then implicit POST (OPS-001 R2)", 'gh api repos/example/repo/issues -H "Accept: application/vnd.github+json" -f title=test'),
    ("gh quoted header then explicit POST (OPS-001 R2)", 'gh api repos/example/repo/issues -H "Accept: application/vnd.github+json" -X POST'),
    ("(gh pr merge)", "(gh pr merge 3)"),
]:
    check("block: " + name, run(sh(cmd)), 2)
for name, cmd in [
    ("git status with 2>&1 pipe", "git status --short 2>&1 | head -5"),
    ("git log with 2>/dev/null", "git log --oneline -3 2>/dev/null"),
    ("git diff redirected to file", "git diff > C:/tmp/d.patch"),
    ("gh quoted header then explicit GET", 'gh api repos/example/repo/issues -H "Accept: application/vnd.github+json" -X GET'),
    ("codex intended team-cycle form", "codex exec -s read-only --ephemeral -o review_feedback/OPS-002_R1_codex.md - < C:/tmp/codex_prompt.txt"),
    ("codex intended form via full path, & operator", '& "C:/Users/aston/.cursor/extensions/openai.chatgpt/bin/windows-x86_64/codex.exe" exec -s read-only --ephemeral -o x.md -'),
    ("codex quoted output path with space", 'codex exec -s read-only -o "C:/tmp/review result.md" -'),
    ("codex prompt text mentioning bypass after --", "codex exec -s read-only -- --dangerously-bypass-approvals-and-sandbox"),
    ("grok intended form", 'grok -p "Critique this sanitized summary" --output-format json --cwd "C:/tmp/empty folder"'),
    ("echo with & inside quotes", 'echo "a & git push"'),
]:
    check("allow: " + name, run(sh(cmd)), 0)

# --- writes
tmp = tempfile.mkdtemp()
subprocess.run(["git", "-C", tmp, "init", "-q", "-b", "main"], check=True)
w = lambda path, **k: {"tool_name": "Write", "tool_input": dict(file_path=path, **k)}
check("block: write in repo on main", run(w(os.path.join(tmp, "a.txt"), content="x"), tmp), 2)
subprocess.run(["git", "-C", tmp, "switch", "-q", "-c", "feat/x"], check=True)
check("allow: write in repo on feature branch", run(w(os.path.join(tmp, "a.txt"), content="x"), tmp), 0)
fl = os.path.join(tmp, "feature_list.json")
FL = '{\n  "items": [\n    {"id": "A-1", "passes": false},\n    {"id": "A-2", "passes": false},\n    {"id": "A-3", "passes": true}\n  ]\n}\n'
with open(fl, "w", encoding="utf-8", newline="") as f:
    f.write(FL.replace("\n", "\r\n"))  # CRLF like the real file
ed = lambda **k: {"tool_name": "Edit", "tool_input": dict(file_path=fl, **k)}
check("block: passes true (Write, whole file)", run(w(fl, content=FL.replace('"A-1", "passes": false', '"A-1", "passes": true')), tmp), 2)
check("block: passes true (Edit, key included)", run(ed(old_string='"A-1", "passes": false', new_string='"A-1", "passes": true'), tmp), 2)
check("block: value-only Edit false->true (Codex repro)", run(ed(old_string="false", new_string="true", replace_all=True), tmp), 2)
check("block: value-only Edit, first match only", run(ed(old_string="false", new_string="true"), tmp), 2)
check("block: MultiEdit sets passes true", run({"tool_name": "MultiEdit", "tool_input": {"file_path": fl, "edits": [
    {"old_string": '"A-1"', "new_string": '"A-1b"'}, {"old_string": '"A-1b", "passes": false', "new_string": '"A-1b", "passes": true'}]}}, tmp), 2)
check("block: new item with passes true", run(ed(old_string='{"id": "A-2", "passes": false}', new_string='{"id": "A-2", "passes": false}, {"id": "A-9", "passes": true}'), tmp), 2)
check("block: edit that cannot be applied", run(ed(old_string="zzz-not-there", new_string="true"), tmp), 2)
check("block: edit that breaks JSON", run(ed(old_string='"items": [', new_string='"items": ['+"{"), tmp), 2)
check("allow: unrelated edit while another id is already true", run(ed(old_string='"A-2", "passes": false', new_string='"A-2", "title": "x", "passes": false'), tmp), 0)
check("allow: add a new item with passes false", run(ed(old_string='{"id": "A-2", "passes": false}', new_string='{"id": "A-2", "passes": false}, {"id": "A-9", "passes": false}'), tmp), 0)
check("allow: Write unchanged passes", run(w(fl, content=FL), tmp), 0)
check("allow: write outside repo", run(w(os.path.join(tempfile.gettempdir(), "zz_guard_test.txt"), content="x"), tmp), 0)
check("allow: garbage stdin (fail open)", run("not json"), 0)

print("\n%s" % ("ALL PASS" if not fails else "FAILED: %s" % fails))
sys.exit(1 if fails else 0)
