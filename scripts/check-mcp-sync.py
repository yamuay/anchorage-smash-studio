#!/usr/bin/env python3
"""Compare the MCP server definitions of Claude, Cursor, Grok and Codex in this repo.

Canonical list: .mcp.json (Claude Code). Mirrors: .cursor/mcp.json, .grok/config.toml,
.codex/config.toml. Checks that Codex only exposes tools that .claude/settings.json allows
(read-only) and that the servers Codex must not use are disabled there. Also prints WARN lines
about user-level settings that the project files cannot override (read only, never changed):
Codex servers/approval modes in ~/.codex/config.toml, Grok [ui] permission_mode, and MCP servers
Grok imports from ~/.claude.json and ~/.cursor/mcp.json.

Run:  py -3 scripts/check-mcp-sync.py     (exit 0 = no FAIL, 1 = a FAIL; WARN does not fail)
Read-only: it never starts a server and never calls a model.
"""
import json
import os
import sys
import tomllib

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
HOME = os.path.expanduser("~")
CODEX_DISABLED = {"clusterControl"}  # its "read-only" tools still write temp files (OPS-002 R2 #6)


def norm(s: str) -> str:
    return s.replace("/", "\\").lower()


def load_json(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def load_toml(path):
    with open(path, "rb") as f:
        return tomllib.load(f)


def shape(cfg: dict):
    return (norm(cfg.get("command", "")), [norm(a) for a in cfg.get("args", [])])


fails = warns = 0


def result(ok: bool, msg: str):
    global fails
    print(("PASS " if ok else "FAIL ") + msg)
    fails += not ok


def warn(msg: str):
    global warns
    print("WARN " + msg)
    warns += 1


canon = load_json(os.path.join(ROOT, ".mcp.json"))["mcpServers"]
mirrors = {
    ".cursor/mcp.json": load_json(os.path.join(ROOT, ".cursor/mcp.json"))["mcpServers"],
    ".grok/config.toml": load_toml(os.path.join(ROOT, ".grok/config.toml")).get("mcp_servers", {}),
    ".codex/config.toml": load_toml(os.path.join(ROOT, ".codex/config.toml")).get("mcp_servers", {}),
}
print("canonical .mcp.json: %s" % ", ".join(sorted(canon)))
for name, servers in mirrors.items():
    result(set(servers) == set(canon),
           "%s has the same server names (%s)" % (name, ", ".join(sorted(servers))))
    for s in sorted(set(servers) & set(canon)):
        result(shape(servers[s]) == shape(canon[s]), "%s %s command/args match .mcp.json" % (name, s))
        disabled = servers[s].get("enabled") is False
        expected_disabled = name == ".codex/config.toml" and s in CODEX_DISABLED
        result(disabled == expected_disabled,
               "%s %s is %s" % (name, s, "disabled as required" if expected_disabled else "enabled")
               if disabled == expected_disabled else
               "%s %s should be %s" % (name, s, "disabled" if expected_disabled else "enabled"))

with open(os.path.join(ROOT, ".claude/settings.json"), encoding="utf-8") as f:
    perms = json.load(f)["permissions"]
allowed = set(perms.get("allow", []))
gated = set(perms.get("ask", [])) | set(perms.get("deny", []))
for s, cfg in mirrors[".codex/config.toml"].items():
    if s in CODEX_DISABLED:
        result(cfg.get("enabled") is False and not cfg.get("enabled_tools"),
               "codex %s exposes no tools" % s)
        continue
    tools = cfg.get("enabled_tools")
    result(isinstance(tools, list) and len(tools) > 0, "codex %s uses an enabled_tools allowlist" % s)
    for t in tools or []:
        full = "mcp__%s__%s" % (s, t)
        result(full in allowed and full not in gated,
               "codex %s.%s is read-only (allowed, not ask/deny, in .claude/settings.json)" % (s, t))

# ---- user-level settings: reported, never changed -------------------------------------------
print()
try:
    ucodex = load_toml(os.path.join(HOME, ".codex", "config.toml"))
    extra = sorted(set(ucodex.get("mcp_servers", {})) - set(canon))
    if extra:
        warn("~/.codex/config.toml adds MCP servers Codex also sees in this repo: %s "
             "(scripts/run-codex-review.ps1 disables them for review runs; interactive Codex still "
             "has them)" % ", ".join(extra))
    for sname, scfg in ucodex.get("mcp_servers", {}).items():
        for tname, tcfg in (scfg.get("tools") or {}).items():
            if isinstance(tcfg, dict) and "approval_mode" in tcfg:
                warn("~/.codex/config.toml %s.%s approval_mode = %r (effective behaviour under "
                     "`codex exec` not verified)" % (sname, tname, tcfg["approval_mode"]))
except FileNotFoundError:
    print("INFO ~/.codex/config.toml not found")
try:
    ugrok = load_toml(os.path.join(HOME, ".grok", "config.toml"))
    mode = (ugrok.get("ui") or {}).get("permission_mode")
    if mode in ("always-approve", "bypassPermissions", "dontAsk", "auto", "acceptEdits"):
        warn("~/.grok/config.toml [ui] permission_mode = %r: Grok would run MCP tools (execute_luau, "
             "save_place, ...) without asking when opened in this repo" % mode)
    else:
        print("OK   ~/.grok/config.toml [ui] permission_mode = %r" % mode)
    compat = ugrok.get("compat") or {}
    for vendor, path in (("claude", os.path.join(HOME, ".claude.json")),
                         ("cursor", os.path.join(HOME, ".cursor", "mcp.json"))):
        if (compat.get(vendor) or {}).get("mcps") is False:
            print("OK   ~/.grok/config.toml [compat.%s] mcps = false" % vendor)
            continue
        try:
            names = sorted(load_json(path).get("mcpServers", {}))
        except (FileNotFoundError, ValueError):
            names = []
        if names:
            warn("interactive Grok in this repo also imports %s MCP servers: %s (the trusted "
                 "launcher turns this off with GROK_%s_MCPS_ENABLED=false)"
                 % (vendor, ", ".join(names), vendor.upper()))
except FileNotFoundError:
    print("INFO ~/.grok/config.toml not found")

print("\n%s%s" % ("ALL PASS" if not fails else "FAILED: %d" % fails,
                  " (%d WARN about user-level settings)" % warns if warns else ""))
sys.exit(1 if fails else 0)
