# .claude/ — Claude Code operating setup (OPS-001)

Turns the written process (`CLAUDE.md`, `AGENTS.md`, `HANDOFF.md`, `docs/AI_TEAM_WORKFLOW.md`, `docs/END_TO_END_GAME_LIFECYCLE.md`) into things Claude Code can run or is blocked from doing. It adds no authority: the human still owns Git writes, G4, merge and PUBLIC.

## Enforced (not just requested)

| Rule | Where | Layer |
|---|---|---|
| No Edit/Write in this repo while on `main`/`master`/detached | `hooks/guard.py` | hook |
| No item in `feature_list.json` may become `passes:true` (the Edit/MultiEdit/Write is applied to the file in memory and compared per id; value-only edits like `false`->`true` are caught; unverifiable edits are refused) | `hooks/guard.py` | hook |
| No `git commit/push/merge/rebase/reset/tag/checkout/switch/...`; `git branch` only read-only | `hooks/guard.py`, `settings.json` deny | hook + permission |
| No `gh pr create/merge/edit/close/review/comment`, `gh issue ...`, `gh release`; `gh api` unless it is a plain GET (`-f`/`-F`/`--field`/`--input` imply POST, GraphQL is refused) | `hooks/guard.py`, `settings.json` deny | hook + permission |
| `docs/SPEC.md` (frozen) and `.env*` are not editable/readable | `settings.json` deny | permission |
| `open_cloud_invoke` (Roblox Open Cloud) always asks | `settings.json` ask | permission |
| Codex CLI only as `codex exec` (prompt on stdin; `/team-cycle` uses this, since `review --commit/--base` refuses a custom prompt) or `codex exec review`, always with an explicit `-s read-only`; no `--dangerously-bypass-approvals-and-sandbox`, `--full-auto`, `--approve-for-me`, `--trust`, `--worktree`, and no config layers at all (`-c`/`--config`, `-p`/`--profile`, `--enable`/`--disable`, `--ignore-rules`, `--ignore-user-config`, `-a`/`--ask-for-approval`, `--remote`); help flags count only before `--`; `apply`/interactive/login refused (OPS-002) | `hooks/guard.py` | hook |
| Grok CLI only single-turn (`-p` / `--prompt-file`); no `--always-approve`, `--allow`/`--tools` grants, permissive `--permission-mode`, worktree or resume (OPS-002) | `hooks/guard.py` | hook |
| Studio MCP: read-only tools (`list_roblox_studios`, `get_studio_state`, console, tree/script read, `screen_capture`, skills) are allowed; `execute_luau`, `multi_edit`, `start_stop_play`, `save_place`, `upload_image`/`store_image`, `insert_asset`, `generate_*` always ask | `settings.json` allow/ask | permission |
| Blender MCP: `get_addon_status`, `get_scene_info`, `look` are allowed; `execute_blender_code` (includes FBX export), `import_asset`, `search_assets`, `generate_3d`, `generate_gaussian_world` always ask | `settings.json` allow/ask | permission |

Limits: the hook is a text check, not a sandbox. It understands quoting (`git "commit"`; quoted text with spaces becomes one placeholder token so flag values stay in place), `&`/`env`/`VAR=x` prefixes, command boundaries `&& || ; | & ( ) { }` and backticks, redirections (`< file`, `> out`, `2>&1`), and `bash -c` / `cmd /c` / `powershell -Command` wrappers including a quoted full path to `bash.exe` and several wrappers in one line (nested up to 3 levels). Not caught (OPS-002 R1, checked 2026-11-22): `iex` / `Invoke-Expression`, `Start-Process git -ArgumentList ...`, an interpreter running git (`py -c "os.system('git push')"`), git aliases (`git -c alias.x=push x`), a command name held in a variable (`& $c ...`), script files, downloaded binaries. `permissions.deny` is the second layer, and review of the diff is the third. The hook fails open on its own errors. Run `py -3 .claude/hooks/test_guard.py` after changing it.

## Roles in this repo

| Stage | Who | Entry point |
|---|---|---|
| D0/D1 discovery and concept | Claude (+ optional Grok) | `/concept-brief` -> `concept-researcher` |
| Preflight and scope declaration | Claude | `/start-feature <ID>` |
| D3 implement | Claude on a human-created branch | (normal editing) |
| Cheap pre-check before the PR | Claude subagent, read-only | `precheck-reviewer` -> `review_feedback/latest.json` |
| Asset pipeline (Blender -> FBX -> upload after owner OK -> Studio build) | Claude via Blender + Studio MCP | `/asset-pipeline <AST-/GYM- ID>` |
| Codex review loop (read-only, max 3 rounds, max 4 Codex calls per ID) -> Claude fixes -> stop for human | Claude launches Codex CLI | `/team-cycle <ID>` (OPS-002: review stage only) |
| D4 solo playtest evidence | Claude via Studio MCP | `/playtest-evidence <ID>` -> `playtest-recorder` |
| PR / commit text, Codex request | Claude writes text only | `/pr-draft <ID>` |
| Independent PR review | **Codex** (started by the human) | paste the request from `/pr-draft` |
| Commit, push, PR, merge, G4, PUBLIC | **Human** | — |
| D6/D7 weekly PDCA | Claude analyses what the human supplies | `/pdca-weekly <period>` |

`precheck-reviewer` is a pre-check that saves Codex quota. A Claude self-check is not an independent review (`harness/HARNESS_CLAUDE.md`), so it never replaces the Codex review (`harness/HARNESS_CODEX.md`), gate G3 or human Play acceptance. Nothing hands off automatically: Cursor/Codex/Grok plugins do not talk to Claude by themselves.

## Files

```
.claude/settings.json        permissions + hook wiring (shared, committed)
.claude/hooks/guard.py       PreToolUse guard
.claude/hooks/session_start.py  prints branch/phase/rules at session start
.claude/hooks/test_guard.py  regression tests for the guard
.claude/agents/              precheck-reviewer, concept-researcher, playtest-recorder
.claude/commands/            start-feature, concept-brief, playtest-evidence, pr-draft, pdca-weekly, asset-pipeline, team-cycle
```

Personal overrides go in `.claude/settings.local.json` (git-ignored). Hooks need Python via the `py -3` launcher (Windows).
