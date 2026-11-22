#!/usr/bin/env python3
"""PreToolUse guard for ANCHORAGE SMASH STUDIO (OPS-001, reworked in OPS-002).

Enforces the rules that CLAUDE.md / HANDOFF.md table D / AGENTS.md state in prose:

  1. Edit/Write inside this repo is refused while on main/master (or detached HEAD).
  2. Edit/Write may not put  "passes": true  into feature_list.json
     (only the human may, after a Play acceptance); shell writes to feature_list.json and the
     frozen docs/SPEC.md are refused too.
  3. git and gh are READ-ONLY ALLOWLISTS (status/diff/log/show/..., gh pr view/list/...);
     everything else is the human's under HANDOFF table D (OPS-002 Codex R2).
  4. Codex and Grok are never launched directly: only through the trusted launchers
     scripts/run-codex-review.ps1 and scripts/run-grok-critique.ps1 (Claude's hooks do not
     apply inside those agents, so the launcher fixes their flags, environment and folders).
  5. Constructs whose real command cannot be read from the text (variable or computed command
     names, Start-Process / Invoke-Command / aliases / eval with a protected tool,
     powershell -EncodedCommand) are refused.

Exit code 2 = block; the stderr text is shown to Claude.
Any internal error fails OPEN (exit 0) so a broken hook never bricks a session;
settings.json `permissions.deny` is the second layer. It is a text check, not a sandbox.
"""
from __future__ import annotations

import json
import os
import posixpath
import re
import subprocess
import sys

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
SHELLS = ("bash", "sh", "zsh", "dash", "cmd", "powershell", "pwsh")
EXE_SUFFIXES = (".exe", ".cmd", ".bat", ".com", ".ps1")
QUOTED = "__QUOTED__"

# ---- git: read-only allowlist (OPS-002 Codex R2 #1) -------------------------------------
GIT_READONLY = {
    "status", "diff", "log", "show", "rev-parse", "ls-files", "ls-tree", "cat-file", "blame",
    "grep", "shortlog", "describe", "rev-list", "merge-base", "name-rev", "for-each-ref",
    "show-ref", "whatchanged", "count-objects", "check-ignore", "check-attr", "var", "version",
    "help", "diff-tree", "diff-files", "diff-index", "show-branch", "reflog", "range-diff",
}
# subcommands that are read-only only in some forms
GIT_LIST_FORMS = {"branch", "tag", "remote", "config", "stash", "worktree", "notes", "submodule"}
GIT_GLOBAL_VALUE_OPTS = ("-C", "-c", "--git-dir", "--work-tree", "--namespace", "--config-env",
                         "--exec-path", "--super-prefix")
BRANCH_FLAGS = {"--show-current", "--list", "-l", "-a", "--all", "-r", "--remotes", "-v", "-vv",
                "--verbose", "--no-color", "--color", "--column", "--no-column", "-i",
                "--ignore-case", "--omit-empty"}
BRANCH_VALUE_FLAGS = {"--contains", "--no-contains", "--merged", "--no-merged", "--points-at",
                      "--sort", "--format"}
TAG_FLAGS = {"-l", "--list", "-n", "--column", "--no-column", "-i", "--ignore-case",
             "--omit-empty", "--color", "--no-color"}
TAG_VALUE_FLAGS = BRANCH_VALUE_FLAGS
CONFIG_READ_FLAGS = {"--get", "--get-all", "--get-regexp", "--get-urlmatch", "--list", "-l",
                     "--show-origin", "--show-scope", "--name-only", "--null", "-z", "--global",
                     "--system", "--local", "--worktree", "--includes", "--no-includes", "--type",
                     "--bool", "--int", "--path", "--default", "--file", "-f", "--blob"}
# `git -c key=value` is allowed only for display settings; pager/editor/ssh/diff drivers/hooks run programs
GIT_SAFE_CONFIG_RE = re.compile(
    r"^(core\.quotepath|core\.autocrlf|core\.safecrlf|color\.[\w.]+|log\.\w+|diff\.renames|"
    r"diff\.colormoved|i18n\.\w+|advice\.\w+|safe\.directory|column\.\w+|format\.pretty)=", re.I)
GIT_FORBIDDEN_OPTS = {"--ext-diff", "--textconv", "--exec", "--upload-pack", "--receive-pack",
                      "--open-files-in-pager", "--output-directory"}

# ---- gh: read-only allowlist ---------------------------------------------------------------
GH_READONLY = {
    ("pr", "view"), ("pr", "list"), ("pr", "diff"), ("pr", "checks"), ("pr", "status"),
    ("issue", "view"), ("issue", "list"), ("issue", "status"),
    ("repo", "view"), ("repo", "list"), ("run", "view"), ("run", "list"),
    ("release", "view"), ("release", "list"), ("workflow", "view"), ("workflow", "list"),
    ("auth", "status"), ("search", "prs"), ("search", "issues"), ("search", "code"),
    ("search", "repos"), ("search", "commits"), ("label", "list"), ("cache", "list"),
}
GH_SINGLE_READONLY = {"status", "help", "version", ""}
GH_GLOBAL_VALUE_OPTS = {"-R", "--repo", "--hostname"}

# ---- shell parsing ---------------------------------------------------------------------------
# bash -c "..." / cmd /s /c ... / powershell -NoProfile -ExecutionPolicy Bypass -Command "..." /
# iex "..." : check what the wrapper runs. Options (with an optional value) may precede the switch.
WRAPPER_RE = re.compile(
    r"(?:^|[\s;&|(/\\\"'])((?:(?:bash|sh|zsh|dash|cmd|powershell|pwsh)(?:\.exe)?[\"']?\s+"
    r"(?:(?:-{1,2}|/)[A-Za-z][\w-]*(?:\s+(?![-/])[^\s\"']+)?\s+)*?"
    r"(?:-c|-lc|/c|/k|/r|-command|-commandwithargs)"
    r"|iex|invoke-expression))\s+(\"(?:[^\"\\\\]|\\\\.)*\"|'[^']*'|[^;&|\r\n]+)",
    re.I | re.S,
)
# words that run the next word as a command (their own options are skipped too)
PREFIX_WORDS = {"env", "command", "exec", "sudo", "nohup", "time", "call", "&", ".", "builtin",
                "xargs", "if", "then", "else", "elif", "do", "while", "until", "!", "not",
                "start", "nice", "timeout", "stdbuf", "chronic"}
PREFIX_VALUE_OPTS = {"-u", "--unset", "-a", "-C", "--chdir", "-g", "/d", "-S", "--split-string",
                     "-n", "-k", "--signal"}
# constructs whose target command cannot be resolved from the text (Codex R2 #2)
DYNAMIC_FIRST = {"eval", "invoke-command", "icm", "start-process", "saps", "start-job",
                 "start-threadjob", "set-alias", "new-alias", "sal", "nal", "alias", "doskey",
                 "invoke-item", "ii", "runas", "wsl", "schtasks"}
REDIRECT_RE = re.compile(r"^\d*(?:<|>>?)(?:&\d*)?$")
REDIRECT_ATTACHED_RE = re.compile(r"^\d*(?:<|>>?)(?:&\d*|\S+)$")
PS_ENCODED_RE = re.compile(r"^-(?:e|ec|en|enc|enco|encod|encode|encoded|encodedc\w*)$", re.I)
PROTECTED_WORD_RE = re.compile(r"(?<![\w.-])(git|gh|codex|grok)(?:\.exe|\.cmd|\.bat|\.com)?(?![\w-])", re.I)
WRITE_VERBS_RE = re.compile(
    r"(?<![\w-])(set-content|add-content|out-file|clear-content|remove-item|move-item|copy-item|"
    r"rename-item|new-item|tee-object|tee|sc|ac|ri|rm|del|erase|mv|cp|move|copy|ren|rename|"
    r"truncate|dd|sed\s+-i|perl\s+-pi)(?![\w-])|>{1,2}", re.I)
PROTECTED_FILES_RE = re.compile(r"docs[\\/]+spec\.md|feature_list\.json", re.I)


def is_protected_path(tok: str) -> bool:
    """docs/SPEC.md or feature_list.json after normalizing ./, //, .. and backslashes."""
    t = tok.strip("\"'").replace("\\", "/")
    t = re.sub(r"^\d*>>?", "", t)
    if not t:
        return False
    n = posixpath.normpath(t).lower()
    return n == "docs/spec.md" or n.endswith("/docs/spec.md") or n.split("/")[-1] == "feature_list.json"


def exe_name(tok: str) -> str:
    """`C:/x/git.exe`, `git.cmd`, `"git"` -> `git` (lowercase, no extension)."""
    base = os.path.basename(tok.replace("\\", "/")).lower()
    for suf in EXE_SUFFIXES:
        if base.endswith(suf):
            return base[: -len(suf)]
    return base


def _unquote_span(m: "re.Match[str]") -> str:
    """Quoted word -> the word (so `git "commit"` is seen as `git commit`); quoted text with
    whitespace -> one placeholder token (keeps flag/value positions). A quoted path to a checked
    tool or a shell is kept as its name."""
    body = m.group(0)[1:-1]
    name = exe_name(body)
    if name in TOOL_NAMES or name in SHELLS:
        return name
    return " %s " % QUOTED if re.search(r"\s", body) else body


def quoted_spans(cmd: str):
    return [m.span() for m in re.finditer(r'"(?:[^"\\]|\\.)*"|\'[^\']*\'', cmd)]


def prepare(cmd: str) -> str:
    """Undo escapes a shell undoes before running the command: `\\`+newline and backtick+newline
    continue the line, cmd's `^` escapes the next character, bash `$'...'` is a quoted string."""
    cmd = re.sub(r"\\\r?\n", " ", cmd)
    cmd = re.sub(r"`\r?\n", " ", cmd)
    cmd = cmd.replace("^", "")
    return cmd.replace("$'", "'")


def _unquote_double(m: "re.Match[str]") -> str:
    """Double-quoted text: like _unquote_span, but `$(...)` and backticks inside it still run in
    bash, so their contents are appended as separate commands to be checked (PR #3 review)."""
    body = m.group(0)[1:-1]
    inner = re.findall(r"\$\(([^()]*)\)", body) + re.findall(r"`([^`]*)`", body)
    return _unquote_span(m) + "".join(" ; %s ; " % x for x in inner if x.strip())


def normalize(cmd: str) -> str:
    cmd = re.sub(r'"(?:[^"\\]|\\.)*"', _unquote_double, cmd)
    cmd = re.sub(r"'[^']*'", _unquote_span, cmd)
    cmd = re.sub(r"\d*>&\d*", " ", cmd)  # 2>&1 is a redirection, not `&`
    return re.sub(r"(\d*>>?|<)", r" \1 ", cmd)  # `git>out.log push` -> `git > out.log push`


def _is_assignment(tok: str) -> bool:
    return bool(re.fullmatch(r"\$?(?:env:)?\w+=\S*", tok, re.I))


def _strip_prefixes(toks: list[str]) -> list[str]:
    changed = True
    while toks and changed:
        changed = False
        if _is_assignment(toks[0]):
            toks, changed = toks[1:], True
            continue
        if len(toks) >= 2 and toks[0].startswith("$") and toks[1] == "=":  # `$x = git push`
            toks, changed = toks[2:], True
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


def segments(text: str):
    for seg in re.split(r"&&|\|\||;|\||&|\(|\)|\{|\}|`|\r?\n", text):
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
        yield raw, _strip_prefixes(toks)


def variants(cmd: str):
    """Every reading the hook must consider: a backtick as bash substitution or PowerShell
    escape, a backslash kept (Windows path) or removed (bash escape: `git pu\\sh`)."""
    base = normalize(cmd)
    seen = set()
    for bt in (True, False):
        for bs in (False, True):
            v = base if bt else base.replace("`", "")
            if bs:
                v = re.sub(r"\\(?=\S)", "", v)
            if v not in seen:
                seen.add(v)
                yield v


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
    spans = quoted_spans(cmd)
    for m in (WRAPPER_RE.finditer(cmd) if depth < 3 else ()):
        start = m.start(1)
        if any(a <= start and m.end(1) <= b for a, b in spans):
            continue  # `echo 'bash -c git push'` is text, not a wrapper
        # the capture is one quoted string or the text up to the next separator, so several
        # wrappers in one line (`bash -c "a"; bash -c "b"`) are each found by finditer
        inner = m.group(2).strip()
        if len(inner) >= 2 and inner[0] == inner[-1] and inner[0] in "\"'":
            inner = inner[1:-1]
        check_text(inner, depth + 1)
    bare = normalize_keep_quotes(cmd)
    # `& $x` / `. $x` / `& ('co'+'dex')` only where a command starts (not `py x.py . $S/out`)
    if re.search(r"(?:^|[;|({\r\n])\s*[&.](?!&)\s*[($]", bare):
        block("BLOCKED: a command run through a variable or computed name (`& $x`, `& ('co'+'dex')`) "
              "cannot be checked. Call the program by name (OPS-002).")
    for v in variants(cmd):
        for raw, toks in segments(v):
            check_protected_write(raw, toks)
            check_dynamic(raw)
            if toks:
                check_tokens(toks)


def normalize_keep_quotes(cmd: str) -> str:
    """Text without quoted spans (so `echo "> docs/SPEC.md"` is not a write)."""
    return re.sub(r'"(?:[^"\\]|\\.)*"|\'[^\']*\'', " ", cmd)


WRITE_CMDS = {"set-content", "add-content", "out-file", "clear-content", "remove-item", "move-item",
              "copy-item", "rename-item", "new-item", "tee-object", "tee", "sc", "ac", "ri", "rm",
              "del", "erase", "mv", "cp", "move", "copy", "ren", "rename", "truncate", "dd",
              "install", "ln", "touch"}


def check_protected_write(raw: list[str], toks: list[str]) -> None:
    """Shell writes to docs/SPEC.md (frozen) or feature_list.json (passes are human-only): a
    write command naming the file, an in-place editor (`sed -i`, `perl -pi`), or a redirection
    into it. `git log --grep=rename -- docs/SPEC.md` is a read and stays allowed."""
    hit = False
    for i, t in enumerate(raw):
        if re.fullmatch(r"\d*>>?", t) and i + 1 < len(raw) and is_protected_path(raw[i + 1]):
            hit = True
        elif re.fullmatch(r"\d*>>?\S+", t) and is_protected_path(t):
            hit = True
    if toks and any(is_protected_path(t) for t in toks[1:]):
        exe = exe_name(toks[0])
        low = [t.lower() for t in toks[1:]]
        if exe in WRITE_CMDS \
                or (exe == "sed" and any(t == "-i" or t.startswith(("-i", "--in-place")) for t in low)) \
                or (exe == "perl" and any(re.fullmatch(r"-\w*i\w*", t) for t in low)):
            hit = True
    if hit:
        block("BLOCKED: a shell command that writes docs/SPEC.md (frozen) or feature_list.json "
              "(passes are human-only). Propose the change to the human instead (OPS-002).")


def check_dynamic(raw: list[str]) -> None:
    """Refuse constructs whose real command cannot be read from the text when a protected tool
    is involved: Start-Process, Invoke-Command, aliases, eval; and variable/computed command
    names (`& $c`, `& ('co'+'dex')`, `$c push`) anywhere."""
    if not raw:
        return
    words = [w.lower() for w in raw]
    first = words[0]
    # `$c push` where $c holds "git": only when a protected tool is named somewhere in the command
    # (PowerShell `foreach ($f in ...)` and similar stay allowed)
    if raw[0].startswith("$") and len(raw) > 1 and raw[1] not in ("=", "in") \
            and not _is_assignment(raw[0]) and PROTECTED_WORD_RE.search(RAW):
        block("BLOCKED: a command name held in a variable (`$c push`) cannot be checked. Call "
              "the program by name (OPS-002).")
    if first in DYNAMIC_FIRST and any(PROTECTED_WORD_RE.search(w) for w in words[1:]):
        block("BLOCKED: '%s' with git/gh/codex/grok cannot be checked by the hook. Run the program "
              "directly so its arguments are visible (OPS-002)." % raw[0])


def check_tokens(toks: list[str]) -> None:
    exe = exe_name(toks[0])
    if exe in ("powershell", "pwsh") and any(PS_ENCODED_RE.match(t) for t in toks[1:]):
        block("BLOCKED: powershell -EncodedCommand hides the command from review. Run the "
              "command directly instead (OPS-002).")
    if exe == "git":
        check_git(toks[1:])
    elif exe == "gh":
        check_gh(toks[1:])
    elif exe == "codex":
        check_codex(toks[1:])
    elif exe == "grok":
        check_grok(toks[1:])


def _git_block(what: str) -> None:
    block("BLOCKED: 'git %s' is not on the read-only allowlist. Git writes (add, commit, push, "
          "fetch, apply, branch/tag creation, config writes, ...) are the human's under HANDOFF.md "
          "table D. Give the human the exact commands instead." % what)


def _list_form_ok(rest: list[str], flags: set, value_flags: set, positional_ok: bool) -> bool:
    i, pos = 0, []
    while i < len(rest):
        t = rest[i]
        name = t.split("=", 1)[0]
        if name in value_flags:
            i += 1 if "=" in t else 2
            continue
        if t.startswith("-"):
            if name not in flags:
                return False
        else:
            pos.append(t)
        i += 1
    return positional_ok or not pos


def check_git(args: list[str]) -> None:
    i, configs = 0, []
    while i < len(args):
        t = args[i]
        if t in GIT_GLOBAL_VALUE_OPTS:
            if t in ("-c", "--config-env") and i + 1 < len(args):
                configs.append(args[i + 1])
            i += 2
            continue
        if t.startswith("--config-env="):
            configs.append(t.split("=", 1)[1])
        if t.startswith("-"):
            i += 1
            continue
        break
    sub = args[i].lower() if i < len(args) else ""
    rest = args[i + 1:]
    if any(c.lower().startswith("alias.") for c in configs):
        block("BLOCKED: 'git -c alias.*' defines a one-shot alias that can run any Git write "
              "(OPS-002).")
    unsafe = [c for c in configs if not GIT_SAFE_CONFIG_RE.match(c)]
    if unsafe:
        block("BLOCKED: 'git -c %s' can run a helper program (pager, editor, ssh, diff/textconv "
              "driver, hooks, ...). Only display settings are allowed with -c (OPS-002 A4)." % unsafe[0])
    lrest = [r.lower() for r in rest]
    bad = [r for r in lrest if r.split("=", 1)[0] in GIT_FORBIDDEN_OPTS or r.startswith("--output")]
    if sub == "grep":
        bad += [r for r in rest if re.fullmatch(r"-[A-Za-z]*O\S*", r)]
    if bad:
        block("BLOCKED: 'git %s %s' writes a file or runs a helper program (--output, --ext-diff, "
              "--textconv, grep -O, ...). Not allowed for Claude (OPS-002 A4)." % (sub, bad[0]))
    if sub == "reflog":
        if not rest or lrest[0] in ("show", "list", "exists") or rest[0].startswith("-"):
            return
        _git_block("reflog " + rest[0])
    if sub in ("add", "commit", "push", "switch", "checkout"):
        check_git_feature_write(sub, rest)
        return
    if sub == "" or sub in GIT_READONLY:
        return
    if sub == "branch":
        listing = "--list" in lrest or "-l" in lrest
        if _list_form_ok(rest, BRANCH_FLAGS, BRANCH_VALUE_FLAGS, listing):
            return
    elif sub == "tag":
        listing = "--list" in lrest or "-l" in lrest
        if _list_form_ok(rest, TAG_FLAGS, TAG_VALUE_FLAGS, listing):
            return
    elif sub == "remote":
        if not rest or lrest in (["-v"], ["--verbose"]) or lrest[:1] in (["show"], ["get-url"]):
            return
    elif sub == "config":
        reads = {"--get", "--get-all", "--get-regexp", "--get-urlmatch", "--list", "-l"}
        flags = [r.split("=", 1)[0] for r in lrest if r.startswith("-")]
        words = [r for r in lrest if not r.startswith("-")]
        if words[:1] in (["get"], ["list"]) and not any(
                f in ("--add", "--replace-all", "--unset", "--unset-all", "--edit", "-e") for f in flags):
            return  # git 2.46+ `git config get/list`
        if any(f in reads for f in flags) and all(f in CONFIG_READ_FLAGS for f in flags):
            return
    elif sub == "stash":
        if lrest[:1] in (["list"], ["show"]):
            return
    elif sub in ("worktree", "notes"):
        if lrest[:1] in (["list"], ["show"]):
            return
    elif sub == "submodule":
        if lrest[:1] in (["status"], ["summary"]) or not rest:
            return
    _git_block(" ".join([sub] + rest[:2]))


PROTECTED_BRANCHES = {"main", "master"}
FEATURE_BRANCH_RE = re.compile(r"^(?!-)[A-Za-z0-9._/-]+$")


def _require_feature_branch(what: str) -> str:
    branch = current_branch(ROOT) if ROOT else "?"
    if branch in PROTECTED_BRANCHES or branch in ("", "?"):
        block("BLOCKED: 'git %s' on '%s'. Claude may commit/push only on a feature branch (never "
              "main/master or a detached HEAD). Create one first: git switch -c <feature-branch> "
              "(HANDOFF table D, revised 2026-11-22)." % (what, branch or "detached HEAD"))
    return branch


def check_git_feature_write(sub: str, rest: list[str]) -> None:
    """HANDOFF table D revised 2026-11-22 (owner: "プルリクまでClaudeで出すようにして"): Claude may
    create a feature branch, add, commit and push it, and open the PR. Merge, rebase, reset, tag,
    force-push, pushing to or deleting other branches stay human-only."""
    lrest = [r.lower() for r in rest]
    if sub in ("switch", "checkout"):
        create = [i for i, r in enumerate(rest) if r in ("-c", "-b", "--create")]
        if not create or create[0] + 1 >= len(rest):
            _git_block(sub + " " + " ".join(rest[:2]) + " (only `git switch -c <new-feature-branch>` "
                       "is allowed)")
        name = rest[create[0] + 1]
        others = [r for i, r in enumerate(rest) if i not in (create[0], create[0] + 1)]
        if name.lower() in PROTECTED_BRANCHES or not FEATURE_BRANCH_RE.match(name) or \
                any(o.startswith("-") for o in others) or len(others) > 1:
            _git_block("%s -c %s (new feature branch name only, optionally a start point; "
                       "not main/master, no other options)" % (sub, name))
        return
    branch = _require_feature_branch(sub)
    if sub == "add":
        if any(r in ("-f", "--force") for r in lrest):
            _git_block("add --force (ignored files such as .env must not be committed)")
        return
    if sub == "commit":
        bad = [r for r in lrest if r.split("=", 1)[0] in ("--amend", "--no-verify", "-n", "--fixup",
                                                          "--squash", "--reset-author")]
        if bad:
            _git_block("commit %s (amend/no-verify/fixup rewrite history or skip hooks)" % bad[0])
        return
    # push: only the current feature branch, no force, no deletes, no tags, no other refs
    bad = [r for r in lrest if r.split("=", 1)[0] in (
        "-f", "--force", "--force-with-lease", "--force-if-includes", "-d", "--delete", "--tags",
        "--all", "--mirror", "--prune", "--follow-tags", "-o", "--push-option", "--no-verify",
        "--receive-pack", "--exec")] + [r for r in rest if r.startswith("+")]
    if bad:
        _git_block("push %s (force/delete/tags/all/mirror are human-only)" % bad[0])
    pos = [r for r in rest if not r.startswith("-")]
    if len(pos) > 2:
        _git_block("push " + " ".join(pos) + " (one remote and one branch at most)")
    if len(pos) == 2:
        ref = pos[1]
        if ":" in ref or ref not in (branch, "HEAD"):
            _git_block("push %s %s (only the current feature branch '%s' may be pushed)"
                       % (pos[0], ref, branch))


GH_FEATURE_WRITES = {("pr", "create"), ("pr", "edit"), ("pr", "comment")}


def check_gh(args: list[str]) -> None:
    words, i = [], 0
    while i < len(args):
        t = args[i]
        if t in GH_GLOBAL_VALUE_OPTS:
            i += 2
            continue
        if not t.startswith("-"):
            words.append(t.lower())
        i += 1
    help_flags = ("--help", "-h", "--version")
    if any(a in help_flags for a in args) and all(a in help_flags or not a.startswith("-") for a in args) \
            and len(words) <= 3:
        return  # `gh pr merge --help`; not `gh pr merge 3 --squash --help` or `--body --help`
    if words[:1] == ["help"]:
        return
    if words[:1] == ["api"]:
        check_gh_api(args[args.index(next(a for a in args if a.lower() == "api")) + 1:])
        return
    if (len(words) <= 1 and (words[:1] or [""])[0] in GH_SINGLE_READONLY) or tuple(words[:2]) in GH_READONLY:
        return
    if tuple(words[:2]) in GH_FEATURE_WRITES:
        # table D revised 2026-11-22: Claude opens/updates PRs and comments (e.g. "@codex review");
        # merge, close, review approval, ready-for-review and releases stay human-only
        if any(a.split("=", 1)[0] in ("--base", "-B") for a in args) and \
                any(v.lower() in PROTECTED_BRANCHES for v in args[1:] if not v.startswith("-")) and \
                words[:2] == ["pr", "edit"]:
            pass  # changing a PR's base to main is fine; merging is still human
        return
    block("BLOCKED: 'gh %s' is not on the read-only allowlist. Publishing or changing GitHub "
          "state (PRs, issues, releases, aliases, ...) is the human's (HANDOFF.md table D). Draft "
          "the text (see /pr-draft) and let the human submit it." % " ".join(words[:2]))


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


def check_codex(args: list[str]) -> None:
    """OPS-002 Codex R2 #3: Claude never launches Codex directly. The only way is the trusted
    launcher scripts/run-codex-review.ps1, which pins the model, `-s read-only`, `--ephemeral`,
    the project directory, the stdin prompt, a per-attempt output path outside the repo and the
    child environment (no CODEX_HOME). Only `--help`/`--version` may be run directly."""
    if args and all(a in ("-h", "--help", "-V", "--version") for a in args):
        return
    block("BLOCKED: direct `codex` launch. Use the trusted launcher: "
          "powershell -NoProfile -ExecutionPolicy Bypass -File scripts/run-codex-review.ps1 "
          "-FeatureId <ID> -Attempt <n> -PromptFile <file outside the repo> (OPS-002, /team-cycle).")


def check_grok(args: list[str]) -> None:
    """OPS-002 Codex R2 #4: Claude never launches Grok directly. The only way is the trusted
    launcher scripts/run-grok-critique.ps1, which creates a fresh empty folder outside the repo,
    sets GROK_CLAUDE/CURSOR/CODEX_MCPS_ENABLED=false in the child environment, runs one turn with
    the default permission mode, and accepts only a sanitized-summary file outside the repo."""
    if args and all(a in ("-h", "--help", "-v", "--version") for a in args):
        return
    block("BLOCKED: direct `grok` launch. Use the trusted launcher: "
          "powershell -NoProfile -ExecutionPolicy Bypass -File scripts/run-grok-critique.ps1 "
          "-PromptFile <sanitized summary outside the repo> (OPS-002).")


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
