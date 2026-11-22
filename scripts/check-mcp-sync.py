#!/usr/bin/env python3
"""Compare the MCP server definitions of Claude, Cursor, Grok and Codex in this repo.

Canonical list: .mcp.json (Claude Code). Mirrors: .cursor/mcp.json, .grok/config.toml,
.codex/config.toml. Also checks that Codex only exposes tools that .claude/settings.json allows
(read-only), so no write/input tool reaches Codex without the owner's approval.

Run:  py -3 scripts/check-mcp-sync.py     (exit 0 = all PASS, 1 = a FAIL)
Read-only: it never starts a server and never calls a model.
"""
import json
import os
import sys
import tomllib

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))


def norm(s: str) -> str:
    return s.replace("/", "\\").lower()


def load_json(rel):
    with open(os.path.join(ROOT, rel), encoding="utf-8") as f:
        return json.load(f)["mcpServers"]


def load_toml(rel):
    with open(os.path.join(ROOT, rel), "rb") as f:
        return tomllib.load(f).get("mcp_servers", {})


def shape(cfg: dict):
    return (norm(cfg.get("command", "")), [norm(a) for a in cfg.get("args", [])])


fails = 0


def result(ok: bool, msg: str):
    global fails
    print(("PASS " if ok else "FAIL ") + msg)
    fails += not ok


canon = load_json(".mcp.json")
mirrors = {
    ".cursor/mcp.json": load_json(".cursor/mcp.json"),
    ".grok/config.toml": load_toml(".grok/config.toml"),
    ".codex/config.toml": load_toml(".codex/config.toml"),
}
print("canonical .mcp.json: %s" % ", ".join(sorted(canon)))
for name, servers in mirrors.items():
    result(set(servers) == set(canon),
           "%s has the same server names (%s)" % (name, ", ".join(sorted(servers))))
    for s in sorted(set(servers) & set(canon)):
        result(shape(servers[s]) == shape(canon[s]), "%s %s command/args match .mcp.json" % (name, s))
    for s in servers:
        if servers[s].get("enabled") is False:
            result(False, "%s %s is disabled" % (name, s))

with open(os.path.join(ROOT, ".claude/settings.json"), encoding="utf-8") as f:
    perms = json.load(f)["permissions"]
allowed = set(perms.get("allow", []))
gated = set(perms.get("ask", [])) | set(perms.get("deny", []))
for s, cfg in mirrors[".codex/config.toml"].items():
    tools = cfg.get("enabled_tools")
    result(isinstance(tools, list) and len(tools) > 0, "codex %s uses an enabled_tools allowlist" % s)
    for t in tools or []:
        full = "mcp__%s__%s" % (s, t)
        result(full in allowed and full not in gated,
               "codex %s.%s is read-only (allowed, not ask/deny, in .claude/settings.json)" % (s, t))

print("\n%s" % ("ALL PASS" if not fails else "FAILED: %d" % fails))
sys.exit(1 if fails else 0)
