---
description: Preflight for one feature ID (CLAUDE.md "Mandatory delivery sequence" steps 1-3). Declares scope; edits nothing.
argument-hint: <feature-id e.g. P1-SMASH-005>
---

Run the start-of-work preflight for feature ID: **$ARGUMENTS**. Do not edit any file in this command.

1. **Read** `HANDOFF.md`, `docs/SPEC.md`, `feature_list.json`, `docs/END_TO_END_GAME_LIFECYCLE.md`, `docs/AI_TEAM_WORKFLOW.md`, the top of `progress.md`, and `review_feedback/latest.json` (previous findings).
2. **Git state** (read-only commands): current branch, working-tree status, base branch (`main`), commits ahead of main.
   - On `main`/`master` or detached: stop. Tell the human to create/select the feature branch (HANDOFF table D) and give a suggested name such as `feat/<id-lowercase>-<slug>`. Do not proceed.
   - Uncommitted changes that are not part of this ID: stop and ask; never overwrite unrelated work.
3. **Feature ID**: find `$ARGUMENTS` in `feature_list.json`. If it is missing, say so and propose the entry (id additions need the owner's OK). One session = one ID; refuse to bundle another ID. Check `depends_on` and whether another agent could be on the same ID/file (max two agents, never the same file).
4. **Gate check** (lifecycle D0-D5): is this a strategic change that needs D0/D1 (`/concept-brief`) first? Does it touch frozen G1/G1b values (180 s, 3 stocks, FFA 2-4, solo coach, combat constants such as `KB_SCALE`/`REACH`)? If yes, stop: formal revision and owner approval come before code. Does it restore the removed legacy lobby/shadow boxing/power bag/entrance? If yes, refuse.
5. **Environment** (read-only): Rojo available (`C:/Users/aston/tools/rojo/rojo.exe --version`), and Studio MCP connection via `list_roblox_studios` (report the `studio_id`; it changes on every restart).
6. **Declare** in this format and wait for the human's go-ahead:

```
Feature ID:
Branch / base:
Scope (what I will change, in one paragraph):
Files I expect to edit (src/**, assets/**, ...):
Out of scope:
Frozen-spec impact: none / conflict -> needs approval
Acceptance (observable, PASS/FAIL):
Tests I can run myself: rojo build, Studio MCP solo checks (list)
Tests the human must run: 2-4 player Local Server, physical phone, enjoyment
Risks / questions:
```

Reminders: the human does `git commit` / `push` / PR / merge; Claude never sets `passes:true`; keep the game PRIVATE.
