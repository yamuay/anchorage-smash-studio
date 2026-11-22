#!/usr/bin/env python3
"""PreToolUse guard for ANCHORAGE SMASH STUDIO (OPS-001).

Enforces the rules that CLAUDE.md / HANDOFF.md table D / AGENTS.md state in prose:

  1. Edit/Write inside this repo is refused while on main/master (or detached HEAD).
  2. Edit/Write may not put  "passes": true  into feature_list.json
     (only the human may, after a Play acceptance).
  3. Bash/PowerShell may not run git commit/push/merge/rebase/reset/tag/...,
     nor gh commands that publish or change PRs/issues/releases.
     (Git writes and PR publication are the human's under HANDOFF table D.)
  4. (OPS-002) Codex CLI may only run as `codex exec|review` with an explicit read-only
     sandbox and no bypass/auto-approve/trust flags; Grok CLI may only run single-turn
     (-p/--prompt-file) without --always-approve, tool grants or permissive modes.
     Claude's hooks do not apply inside those agents, so their launch flags are the boundary.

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
        try:
            check_passes(path, ti)
        except SystemExit:
            raise
        except Exception as e:  # cannot verify -> do not allow
            block("BLOCKED: could not verify this feature_list.json edit (%s). "
                  "passes:true is human-only; make the edit smaller or ask the human." % e)


def _passes_map(text: str):
    try:
        d = json.loads(text)
        return {str(i.get("id")): i.get("passes") for i in d.get("items", []) if isinstance(i, dict)}
    except Exception:
        return None


def _is_true(v) -> bool:
    return v is True or str(v).strip().lower() == "true"


def check_passes(path: str, ti: dict) -> None:
    """Apply the edit to the current file in memory and refuse if any item's `passes`
    becomes true (value-only edits like false->true with replace_all are caught)."""
    try:
        with open(path, encoding="utf-8") as f:
            before = f.read().replace("\r\n", "\n")
    except FileNotFoundError:
        before = ""
    if "content" in ti:  # Write
        after = ti["content"].replace("\r\n", "\n")
    else:  # Edit / MultiEdit
        edits = ti.get("edits") or [ti]
        after = before
        for e in edits:
            old = (e.get("old_string") or "").replace("\r\n", "\n")
            new = (e.get("new_string") or "").replace("\r\n", "\n")
            if old == "" and not after.strip():
                after = new
                continue
            if old == "" or old not in after:
                block("BLOCKED: cannot apply this feature_list.json edit to the current file "
                      "to verify `passes` (old_string not found or empty).")
            after = after.replace(old, new) if e.get("replace_all") else after.replace(old, new, 1)
    after_map = _passes_map(after)
    if after_map is None:
        block("BLOCKED: feature_list.json would not be valid JSON after this edit, so "
              "`passes` cannot be verified.")
    before_map = _passes_map(before) or {}
    newly_true = [k for k, v in after_map.items() if _is_true(v) and not _is_true(before_map.get(k))]
    if newly_true:
        block(
            "BLOCKED: this edit would set passes:true for %s. feature_list.json must keep "
            "passes:false until the human has completed the required Play acceptance "
            "(HANDOFF.md / AGENTS.md). Propose the change to the human instead."
            % ", ".join(newly_true[:5])
        )


TOOLS_QUOTED_PATH = ("git", "git.exe", "gh", "gh.exe", "codex", "codex.exe", "grok", "grok.exe")
# bash -c "..." / cmd /c ... / powershell -Command "..." : check what the wrapper runs
WRAPPER_RE = re.compile(
    r"(?:^|[\s;&|(/\\\"'])(?:bash|sh|zsh|cmd|powershell|pwsh)(?:\.exe)?[\"']?\s+(?:-[A-Za-z]+\s+)*"
    r"(?:-c|-lc|/c|/k|-command)\s+(.*)$",
    re.I | re.S,
)
PREFIX_WORDS = {"env", "command", "exec", "sudo", "nohup", "time", "call", "&", "."}


def _unquote_span(m: "re.Match[str]") -> str:
    """Quoted word -> the word (so `git "commit"` is seen as `git commit`);
    quoted text containing whitespace (commit messages, echo text) -> one placeholder
    token, so `echo "git commit"` is not a false positive but `-H "Accept: x" -f a=b` still
    has a value after -H (OPS-001 R2 / OPS-002 R1). A quoted path to git/gh/codex/grok is kept."""
    body = m.group(0)[1:-1]
    base = os.path.basename(body.replace("\\", "/")).lower()
    if base in TOOLS_QUOTED_PATH:
        return base
    return " %s " % QUOTED if re.search(r"\s", body) else body


QUOTED = "__QUOTED__"
REDIRECT_RE = re.compile(r"^\d*(?:<|>>?)(?:&\d*)?$")
REDIRECT_ATTACHED_RE = re.compile(r"^\d*(?:<|>>?)(?:&\d*|\S+)$")


def normalize(cmd: str) -> str:
    cmd = re.sub(r'"(?:[^"\\]|\\.)*"', _unquote_span, cmd)
    return re.sub(r"'[^']*'", _unquote_span, cmd)


def segments(cmd: str):
    norm = re.sub(r"\d*>&\d*", " ", normalize(cmd))  # 2>&1 is a redirection, not `&`
    for seg in re.split(r"&&|\|\||;|\||&|\(|\)|\{|\}|`|\r?\n", norm):
        raw = seg.strip().split()
        toks, i = [], 0
        while i < len(raw):  # `< file`, `> out`, `2>> log`, `<file` are not command words
            if REDIRECT_RE.match(raw[i]):
                i += 2
                continue
            if REDIRECT_ATTACHED_RE.match(raw[i]):
                i += 1
                continue
            toks.append(raw[i])
            i += 1
        # drop `&` call operator, `VAR=value` assignments and wrappers like env/sudo
        while toks and (toks[0].lower() in PREFIX_WORDS or re.fullmatch(r"\w+=\S*", toks[0])):
            toks = toks[1:]
        if toks:
            yield toks


def git_sub(toks: list[str]):
    """Return (subcommand, rest_tokens) for a `git ...` token list, or None."""
    exe = os.path.basename(toks[0]).lower()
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
    check_text((data.get("tool_input") or {}).get("command") or "", 0)


def check_text(cmd: str, depth: int) -> None:
    for m in (WRAPPER_RE.finditer(cmd) if depth < 3 else ()):
        # the greedy capture may span several wrappers (`bash -c "a"; bash -c "b"`), so strip
        # outer quotes one by one; the nested call then finds the next wrapper itself
        inner = m.group(1).strip().strip("\"'")
        check_text(inner, depth + 1)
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
        exe = os.path.basename(toks[0]).lower()
        if exe in ("gh", "gh.exe") and len(toks) >= 3:
            args = [t for t in toks[1:] if not t.startswith("-")]
            pair = tuple(args[:2])
            if pair in GH_BLOCKED:
                block(
                    "BLOCKED: 'gh %s %s' publishes or modifies GitHub state. PR/issue "
                    "publication is the human's (HANDOFF.md table D). Draft the text "
                    "(see /pr-draft) and let the human submit it." % pair
                )
            if args[:1] == ["api"]:
                check_gh_api(toks[toks.index("api") + 1:])
        if exe in ("codex", "codex.exe"):
            check_codex(toks[1:])
        if exe in ("grok", "grok.exe"):
            check_grok(toks[1:])


GH_API_VALUE_FLAGS = {"-H", "--header", "-q", "--jq", "-t", "--template", "--cache",
                      "--hostname", "-p", "--preview"}
GH_API_BODY_FLAGS = {"-f", "-F", "--field", "--raw-field", "--input"}


def check_gh_api(toks: list[str]) -> None:
    """`gh api` is read-only here: effective method must be GET/HEAD. gh switches to POST
    when any -f/-F/--field/--raw-field/--input is given, and GraphQL is always POST."""
    method, has_body, endpoint, i = None, False, None, 0
    while i < len(toks):
        t = toks[i]
        if t in ("-X", "--method"):
            method = toks[i + 1] if i + 1 < len(toks) else ""
            i += 2
            continue
        if t.startswith("--method="):
            method = t.split("=", 1)[1]
        elif re.fullmatch(r"-X.+", t):
            method = t[2:]
        elif t in GH_API_BODY_FLAGS:
            has_body = True
            i += 2
            continue
        elif t.startswith(("--field=", "--raw-field=", "--input=")) or re.fullmatch(r"-[fF].+", t):
            has_body = True
        elif t in GH_API_VALUE_FLAGS:
            i += 2
            continue
        elif not t.startswith("-") and endpoint is None:
            endpoint = t
        i += 1
    effective = (method or ("POST" if has_body else "GET")).upper()
    if effective not in ("GET", "HEAD") or (endpoint or "").lower().strip("/") == "graphql":
        block(
            "BLOCKED: 'gh api' call that is not a plain read (effective method %s%s). GitHub "
            "writes are human-only (HANDOFF.md table D); explicit GET reads are allowed."
            % (effective, ", GraphQL" if (endpoint or "").lower().strip("/") == "graphql" else "")
        )



def _positionals(args: list[str], value_flags: set[str]):
    """Yield (index, token) of positional tokens, skipping values of known value flags."""
    i = 0
    while i < len(args):
        t = args[i]
        if t in value_flags:
            # optional-value flags (grok -p) may be followed directly by another flag
            nxt = args[i + 1] if i + 1 < len(args) else ""
            i += 1 if nxt.startswith("-") else 2
            continue
        if not t.startswith("-"):
            yield i, t
        i += 1


def _flag_values(args: list[str], names: tuple[str, ...]):
    """Values given to a flag as `-x v`, `--flag v`, `--flag=v` (and `-xv` for 2-char flags)."""
    out = []
    for i, t in enumerate(args):
        for n in names:
            if t == n:
                out.append(args[i + 1] if i + 1 < len(args) else "")
            elif n.startswith("--") and t.startswith(n + "="):
                out.append(t.split("=", 1)[1])
            elif len(n) == 2 and t.startswith(n) and len(t) > 2 and not t.startswith("--"):
                out.append(t[2:])
    return out


CODEX_DANGER = {"--dangerously-bypass-approvals-and-sandbox", "--yolo", "--full-auto",
                "--approve-for-me", "--dangerously-bypass-hook-trust", "--trust", "--worktree",
                # config layers that could loosen the sandbox or approvals (OPS-002 R1)
                "-c", "--config", "-p", "--profile", "--enable", "--disable", "--ignore-rules",
                "--ignore-user-config", "-a", "--ask-for-approval", "--remote",
                "--remote-auth-token-env"}
CODEX_VALUE_FLAGS = {"-m", "--model", "-s", "--sandbox", "-o", "--output-last-message",
                     "--output-schema", "--base", "--commit", "--title", "-i", "--image", "-C",
                     "--cd", "--add-dir", "--color", "--thread-source", "--cyber-access-program",
                     "--local-provider"}
CODEX_INFO = {"help", "completion", "features", "doctor"}
HELP_FLAGS = {"-h", "--help", "-V", "--version", "-v"}


def _before_dd(args: list[str]) -> list[str]:
    return args[: args.index("--")] if "--" in args else args


def _hits(args: list[str], names: set[str]) -> list[str]:
    """Flags from `names` used as `--x`, `--x=v`, `-x`, or attached `-xVALUE`."""
    out = []
    for a in args:
        if a.split("=", 1)[0] in names:
            out.append(a)
        elif re.fullmatch(r"-[A-Za-z].+", a) and a[:2] in names:
            out.append(a)
    return out


def check_codex(args: list[str]) -> None:
    """OPS-002: Claude may launch Codex only as a read-only exec/review run."""
    args = _before_dd(args)  # after `--` everything is prompt text, not flags
    bad = _hits(args, CODEX_DANGER)
    if bad:
        block("BLOCKED: codex with %s. Codex runs read-only here (OPS-002): no sandbox bypass, "
              "auto-approve, trust, worktree, profile/config overrides or rule skipping." % bad[0])
    if any(a in ("-h", "--help", "-V", "--version") for a in args):
        return
    pos = [t for _, t in _positionals(args, CODEX_VALUE_FLAGS)]
    sub = pos[0].lower() if pos else ""
    if sub in CODEX_INFO:
        return
    if sub not in ("exec", "e", "review"):
        block("BLOCKED: 'codex %s'. Only `codex exec -s read-only ...` / `codex exec -s read-only "
              "review ...` may be run by Claude (OPS-002). Interactive sessions, apply, login, "
              "cloud, mcp and similar are for the human." % (sub or "<interactive>"))
    modes = _flag_values(args, ("-s", "--sandbox"))
    if not modes or any(m != "read-only" for m in modes):
        block("BLOCKED: codex must be launched with an explicit `-s read-only` (OPS-002). "
              "Found: %s." % (", ".join(modes) or "no sandbox flag"))


GROK_GRANT = {"--always-approve", "--allow", "--allowedTools", "--allowed-tools", "--tools",
              "-w", "--worktree", "--restore-code", "-r", "--resume", "-c", "--continue",
              "--fork-session"}
GROK_VALUE_FLAGS = {"--add-dir", "--agent", "--agents", "--cwd", "--debug-file", "--deny",
                    "--disallowedTools", "--disallowed-tools", "--json-schema", "--leader-socket",
                    "-m", "--model", "--max-turns", "--output-format", "--permission-mode",
                    "--prompt-file", "--prompt-json", "--reasoning-effort", "--effort", "--rules",
                    "-s", "--session-id", "--sandbox", "--system-prompt-file",
                    "--system-prompt-override", "--system-prompt", "--worktree-ref", "--ref",
                    "-p", "--single"}
GROK_INFO = {"help", "models", "usage", "doctor", "inspect"}


def check_grok(args: list[str]) -> None:
    """OPS-002: Claude may launch Grok only single-turn, without tool grants."""
    args = _before_dd(args)
    bad = _hits(args, GROK_GRANT)
    if bad:
        block("BLOCKED: grok with %s. Grok runs single-turn without auto-approve, tool grants, "
              "worktrees or resumed sessions (OPS-002)." % bad[0])
    for m in _flag_values(args, ("--permission-mode",)):
        if m not in ("default", "plan"):
            block("BLOCKED: grok --permission-mode %s (only default/plan allowed, OPS-002)." % m)
    if any(a in ("-h", "--help", "-v", "--version") for a in args):
        return
    pos = [t for _, t in _positionals(args, GROK_VALUE_FLAGS)]
    if pos and pos[0].lower() in GROK_INFO:
        return
    if pos:
        block("BLOCKED: 'grok %s'. Only single-turn `grok -p ...` / `--prompt-file` with a "
              "sanitized summary is allowed (OPS-002); other subcommands are for the human." % pos[0])
    if not any(a.split("=", 1)[0] in ("-p", "--single", "--prompt-file", "--prompt-json") for a in args):
        block("BLOCKED: grok without -p/--prompt-file starts an interactive session. Use a "
              "single-turn prompt with a sanitized summary (OPS-002).")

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
