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
    # ref/history writers found by the OPS-002 Grok critique
    "update-ref", "symbolic-ref", "worktree", "subtree", "filter-branch", "filter-repo",
    "replace", "notes", "fast-import",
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


TOOL_NAMES = ("git", "gh", "codex", "grok")
EXE_SUFFIXES = (".exe", ".cmd", ".bat", ".com", ".ps1")
# bash -c "..." / cmd /s /c ... / powershell -NoProfile -ExecutionPolicy Bypass -Command "..." /
# iex "..." : check what the wrapper runs. Options (with an optional value) may precede the switch.
WRAPPER_RE = re.compile(
    r"(?:^|[\s;&|(/\\\"'])(?:(?:bash|sh|zsh|dash|cmd|powershell|pwsh)(?:\.exe)?[\"']?\s+"
    r"(?:(?:-{1,2}|/)[A-Za-z][\w-]*(?:\s+(?![-/])[^\s\"']+)?\s+)*?"
    r"(?:-c|-lc|/c|/k|/r|-command|-commandwithargs)"
    r"|iex|invoke-expression)\s+(.*)$",
    re.I | re.S,
)
PREFIX_WORDS = {"env", "command", "exec", "sudo", "nohup", "time", "call", "&", ".", "start",
                "start-process", "builtin", "xargs"}
# options of those prefixes that take a value (`env -u NAME git ...`, `sudo -u root git ...`)
PREFIX_VALUE_OPTS = {"-u", "--unset", "-a", "-C", "--chdir", "-g", "/d", "-S", "--split-string",
                     "-WorkingDirectory", "-workingdirectory"}  # not -FilePath: its value IS the program
QUOTED = "__QUOTED__"
REDIRECT_RE = re.compile(r"^\d*(?:<|>>?)(?:&\d*)?$")
REDIRECT_ATTACHED_RE = re.compile(r"^\d*(?:<|>>?)(?:&\d*|\S+)$")
PS_ENCODED_RE = re.compile(r"^-(?:e|ec|en|enc|enco|encod|encode|encoded|encodedc\w*|encodedcommand)$", re.I)


def exe_name(tok: str) -> str:
    """`C:/x/git.exe`, `git.cmd`, `"git"` -> `git` (lowercase, no extension)."""
    base = os.path.basename(tok.replace("\\", "/")).lower()
    for suf in EXE_SUFFIXES:
        if base.endswith(suf):
            return base[: -len(suf)]
    return base


def _unquote_span(m: "re.Match[str]") -> str:
    """Quoted word -> the word (so `git "commit"` is seen as `git commit`);
    quoted text containing whitespace (commit messages, echo text) -> one placeholder
    token, so `echo "git commit"` is not a false positive but `-H "Accept: x" -f a=b` still
    has a value after -H (OPS-001 R2 / OPS-002 R1). A quoted path to a checked tool or a
    shell is kept as its name."""
    body = m.group(0)[1:-1]
    name = exe_name(body)
    if name in TOOL_NAMES or name in ("bash", "sh", "cmd", "powershell", "pwsh"):
        return name
    return " %s " % QUOTED if re.search(r"\s", body) else body


def prepare(cmd: str) -> str:
    """Undo escapes a shell would undo before running the command (OPS-002 Grok R1):
    `\\`+newline and PowerShell backtick+newline continue the line, cmd's `^` escapes the next
    character, bash `$'...'` is a quoted string."""
    cmd = re.sub(r"\\\r?\n", " ", cmd)
    cmd = re.sub(r"`\r?\n", " ", cmd)
    cmd = cmd.replace("^", "")
    return cmd.replace("$'", "'")


def normalize(cmd: str) -> str:
    cmd = re.sub(r'"(?:[^"\\]|\\.)*"', _unquote_span, cmd)
    return re.sub(r"'[^']*'", _unquote_span, cmd)


def _strip_prefixes(toks: list[str]) -> list[str]:
    """Drop `&`, `VAR=value`, and wrappers like env/sudo/time/command/start together with
    their own options (`env -i`, `sudo -E -u root`, `start /b`, `command -p`)."""
    changed = True
    while toks and changed:
        changed = False
        if re.fullmatch(r"\w+=\S*", toks[0]):
            toks, changed = toks[1:], True
            continue
        if toks[0].lower() in PREFIX_WORDS:
            toks, changed = toks[1:], True
            while toks and (toks[0].startswith(("-", "/")) or toks[0] == QUOTED) \
                    and exe_name(toks[0]) not in TOOL_NAMES:
                opt = toks[0]
                toks = toks[1:]
                if opt in PREFIX_VALUE_OPTS and toks:
                    toks = toks[1:]
                if opt == "--":
                    break
    return toks


def segments(cmd: str, backticks_split: bool):
    norm = re.sub(r"\d*>&\d*", " ", normalize(cmd))  # 2>&1 is a redirection, not `&`
    if not backticks_split:  # PowerShell: a backtick escapes the next character
        norm = norm.replace("`", "")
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
        toks = _strip_prefixes(toks)
        if toks:
            yield toks


GIT_VALUE_OPTS = ("-C", "-c", "--git-dir", "--work-tree", "--namespace", "--config-env",
                  "--exec-path", "--super-prefix")


def git_sub(toks: list[str]):
    """Return (subcommand, rest_tokens, config_values) for a `git ...` token list, or None."""
    if exe_name(toks[0]) != "git":
        return None
    i, configs = 1, []
    while i < len(toks):
        t = toks[i]
        if t in GIT_VALUE_OPTS:
            if t in ("-c", "--config-env") and i + 1 < len(toks):
                configs.append(toks[i + 1])
            i += 2
            continue
        if t.startswith("--config-env="):
            configs.append(t.split("=", 1)[1])
        if t.startswith("-"):
            i += 1
            continue
        return t.lower(), toks[i + 1:], configs
    return "", [], configs


GH_GLOBAL_VALUE_OPTS = {"-R", "--repo", "--hostname"}


def check_shell(data: dict) -> None:
    global ROOT
    ROOT = repo_root(data)
    check_text((data.get("tool_input") or {}).get("command") or "", 0)


ROOT = ""


RAW = ""


def check_text(cmd: str, depth: int) -> None:
    global RAW
    if depth == 0:
        RAW = cmd
    cmd = prepare(cmd)
    for m in (WRAPPER_RE.finditer(cmd) if depth < 3 else ()):
        # the greedy capture may span several wrappers (`bash -c "a"; bash -c "b"`), so strip
        # outer quotes one by one; the nested call then finds the next wrapper itself
        inner = m.group(1).strip().strip("\"'")
        check_text(inner, depth + 1)
    # check both readings of a backtick: bash command substitution and PowerShell escape
    for split in (True, False):
        for toks in segments(cmd, split):
            check_tokens(toks)


def check_tokens(toks: list[str]) -> None:
    exe = exe_name(toks[0])
    if exe in ("powershell", "pwsh") and any(PS_ENCODED_RE.match(t) for t in toks[1:]):
        block("BLOCKED: powershell -EncodedCommand hides the command from review. Run the "
              "command directly instead (OPS-002).")
    g = git_sub(toks)
    if g is not None:
        sub, rest, configs = g
        if sub == QUOTED.lower():
            block("BLOCKED: git subcommand hidden in a quoted string with spaces "
                  "(e.g. `Start-Process git -ArgumentList \"push origin x\"`). Run git directly "
                  "so the subcommand is visible (OPS-002).")
        if any(c.lower().startswith("alias.") for c in configs):
            block("BLOCKED: 'git -c alias.*' defines a one-shot alias that can run any Git "
                  "write. Run the real subcommand instead (OPS-002).")
        if sub == "config" and any(r.lower().startswith("alias.") for r in rest):
            block("BLOCKED: 'git config alias.*' would let a later alias run a Git write (OPS-002).")
        if sub in GIT_BLOCKED:
            if sub == "branch" and (not rest or all(r in GIT_BRANCH_READONLY for r in rest)):
                pass
            elif sub == "worktree" and rest[:1] == ["list"]:
                pass
            else:
                block(
                    "BLOCKED: 'git %s' is a Git write. HANDOFF.md table D reserves "
                    "commit/push/branch/merge-type operations for the human. Prepare the "
                    "change and give the human the exact commands or a draft commit "
                    "message instead." % sub
                )
    if exe == "gh":
        args, i = [], 1
        while i < len(toks):
            t = toks[i]
            if t in GH_GLOBAL_VALUE_OPTS:
                i += 2
                continue
            if not t.startswith("-"):
                args.append(t)
            i += 1
        pair = tuple(args[:2])
        if pair in GH_BLOCKED:
            block(
                "BLOCKED: 'gh %s %s' publishes or modifies GitHub state. PR/issue "
                "publication is the human's (HANDOFF.md table D). Draft the text "
                "(see /pr-draft) and let the human submit it." % pair
            )
        if args[:1] == ["api"]:
            check_gh_api(toks[toks.index("api") + 1:])
        elif args[:1] == ["alias"]:
            block("BLOCKED: 'gh alias' can hide a publishing command (OPS-002).")
    if exe == "codex":
        check_codex(toks[1:])
    if exe == "grok":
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
                     "--output-schema", "-i", "--image", "-C", "--cd", "--add-dir", "--color",
                     "--thread-source", "--cyber-access-program", "--local-provider"}
CODEX_INFO = {"help", "completion", "features", "doctor"}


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
    """OPS-002: Claude may launch Codex only as `codex exec -s read-only ...` (no subcommand
    after exec; the review subcommand is not used, see /team-cycle)."""
    args = _before_dd(args)  # after `--` everything is prompt text, not flags
    bad = _hits(args, CODEX_DANGER)
    if bad:
        block("BLOCKED: codex with %s. Codex runs read-only here (OPS-002): no sandbox bypass, "
              "auto-approve, trust, worktree, profile/config overrides or rule skipping." % bad[0])
    pos = [t for _, t in _positionals(args, CODEX_VALUE_FLAGS) if t != QUOTED]
    if any(a in ("-h", "--help", "-V", "--version") for a in args) or (pos and pos[0].lower() in CODEX_INFO):
        return
    if [p.lower() for p in pos] not in (["exec"], ["e"]):
        block("BLOCKED: 'codex %s'. Only `codex exec -m <model> -s read-only --ephemeral ... -` "
              "(prompt on stdin) may be run by Claude (OPS-002). `review`, `resume`, `fork`, "
              "interactive sessions, apply, login, cloud and mcp are not." % " ".join(pos or ["<interactive>"]))
    modes = _flag_values(args, ("-s", "--sandbox"))
    if not modes or any(m != "read-only" for m in modes):
        block("BLOCKED: codex must be launched with an explicit `-s read-only` (OPS-002). "
              "Found: %s." % (", ".join(modes) or "no sandbox flag"))


GROK_GRANT = {"--always-approve", "--allow", "--allowedTools", "--allowed-tools", "--tools",
              "-w", "--worktree", "--worktree-ref", "--ref", "--restore-code", "-r", "--resume",
              "-c", "--continue", "--fork-session", "--prompt-json", "--agent", "--agents",
              "--sandbox", "--add-dir", "--leader-socket", "--system-prompt-override",
              "--system-prompt", "--system-prompt-file"}
GROK_VALUE_FLAGS = {"--cwd", "--debug-file", "--deny", "--disallowedTools", "--disallowed-tools",
                    "--json-schema", "-m", "--model", "--max-turns", "--output-format",
                    "--permission-mode", "--prompt-file", "--reasoning-effort", "--effort",
                    "--rules", "-s", "--session-id", "-p", "--single"}
GROK_INFO = {"help", "models", "usage", "doctor", "inspect"}


def _norm_path(p: str) -> str:
    p = p.replace("\\", "/")
    m = re.match(r"^/([a-zA-Z])/(.*)$", p)  # Git Bash /c/Users/... -> c:/Users/...
    if m:
        p = "%s:/%s" % (m.group(1), m.group(2))
    return os.path.normcase(os.path.abspath(p))


def check_grok(args: list[str]) -> None:
    """OPS-002: Claude may launch Grok only single-turn (`-p`/`--prompt-file`, `--max-turns 1`)
    from a folder outside the repository, without tool grants."""
    args = _before_dd(args)
    bad = _hits(args, GROK_GRANT)
    if bad:
        block("BLOCKED: grok with %s. Grok runs single-turn without auto-approve, tool grants, "
              "agents, sandbox changes, extra dirs, worktrees or resumed sessions (OPS-002)." % bad[0])
    for m in _flag_values(args, ("--permission-mode",)):
        if m not in ("default", "plan"):
            block("BLOCKED: grok --permission-mode %s (only default/plan allowed, OPS-002)." % m)
    prompt = [a for a in args if a.split("=", 1)[0] in ("-p", "--single", "--prompt-file")]
    pos = [t for _, t in _positionals(args, GROK_VALUE_FLAGS)]
    if not prompt and (any(a in ("-h", "--help", "-v", "--version") for a in args)
                       or (pos and pos[0].lower() in GROK_INFO)):
        return
    if pos:
        block("BLOCKED: 'grok %s'. Only single-turn `grok -p ...` / `--prompt-file` with a "
              "sanitized summary is allowed (OPS-002); other subcommands are for the human." % pos[0])
    if not prompt:
        block("BLOCKED: grok without -p/--prompt-file starts an interactive session. Use a "
              "single-turn prompt with a sanitized summary (OPS-002).")
    turns = _flag_values(args, ("--max-turns",))
    if turns != ["1"]:
        block("BLOCKED: grok must run with `--max-turns 1` (OPS-002). Found: %s."
              % (", ".join(turns) or "none"))
    # Grok also imports MCP servers from ~/.claude.json, ~/.cursor/mcp.json and Codex config
    # (playwright, kintone, notion, freee were loaded in OPS-002 R1); a review run needs none.
    missing = [v for v in ("CLAUDE", "CURSOR", "CODEX")
               if not re.search(r"(?:\$env:)?GROK_%s_MCPS_ENABLED\s*=\s*[\"']?false" % v, RAW, re.I)]
    if missing:
        block("BLOCKED: grok must run with GROK_CLAUDE_MCPS_ENABLED=false GROK_CURSOR_MCPS_ENABLED=false "
              "GROK_CODEX_MCPS_ENABLED=false so it does not load user-level MCP servers (OPS-002). "
              "Missing: %s." % ", ".join(missing))
    cwds = _flag_values(args, ("--cwd",))
    root = _norm_path(ROOT) if ROOT else ""
    if len(cwds) != 1 or cwds[0] in ("", QUOTED) or (
            root and (_norm_path(cwds[0]) + os.sep).startswith(root.rstrip(os.sep) + os.sep)):
        block("BLOCKED: grok needs one `--cwd <empty folder outside the repository>` without "
              "spaces, so it cannot read project files (OPS-002). Found: %s."
              % (", ".join(cwds) or "none"))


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
