# .claude/ — Claude Code operating setup (OPS-001)

Turns the written process (`CLAUDE.md`, `AGENTS.md`, `HANDOFF.md`, `docs/AI_TEAM_WORKFLOW.md`, `docs/END_TO_END_GAME_LIFECYCLE.md`) into things Claude Code can run or is blocked from doing. Since HANDOFF table D was revised (2026-11-22, owner) Claude may create feature branches, commit, push them and open/update PRs; the human still owns merge, `main`, G4 and PUBLIC.

## What the guard is (and is not)

**`hooks/guard.py` is a fence against accidental mistakes, not a security boundary.** It reads the text of a command and cannot see what an interpreter, a script file or a modified launcher will do. Three Codex reviews in OPS-002 kept finding new ways around it; that is expected for a text check. The real protection is:

1. `settings.json` `deny`/`ask` (Claude Code's own permission layer) and **not running Claude in an auto-approve / bypass permission mode** for this repo;
2. **GitHub branch protection on `main`** (PR + review required, no direct push) - an owner setting;
3. the **human** reading the diff and doing every merge, G4 and PUBLIC (HANDOFF table D) - including any change to `.claude/` or `scripts/run-*.ps1`. Since 2026-11-22 Claude may commit/push feature branches and open PRs, so branch protection on `main` is essential.

Known routes the guard does not close: an interpreter or script running git/gh/codex/grok (`py -c "os.system('git push')"`, `node x.js`, `powershell -File any.ps1`), edits to the launcher scripts or the guard itself, a command name built in a variable when no protected tool name appears in the text, arguments fed through `xargs`, `env -S "..."`, downloaded binaries.

Note: `settings.json` also denies every `git tag` and `gh release` command (second layer); use `git for-each-ref refs/tags` or `gh api repos/<o>/<r>/releases` to read them.

## Enforced (not just requested)

| Rule | Where | Layer |
|---|---|---|
| No Edit/Write in this repo while on `main`/`master`/detached | `hooks/guard.py` | hook |
| No item in `feature_list.json` may become `passes:true` (the Edit/MultiEdit/Write is applied to the file in memory and compared per id; value-only edits like `false`->`true` are caught; unverifiable edits are refused) | `hooks/guard.py` | hook |
| git is a **read-only allowlist** (status, diff, log, show, rev-parse, ls-files, blame, grep, branch/tag listing forms, `remote -v`, `config --get/--list`, `stash list`, ...) **plus feature-branch writes** (table D revised 2026-11-22): `git switch -c`/`checkout -b <new branch>`, and since 2026-11-23 (owner: "PCコマンドもClaudeが実行するようにして") `git switch [-q] <existing feature branch>` only when tracked files have no uncommitted changes (never `main`/`master`, no `--force`/`--discard-changes`/`--merge`/`--detach`; `git checkout <branch>` stays refused because it can also restore files), `git fetch [-p] [-q] [origin [<branch>...]]` (no refspecs with `:`/`+`, no other remotes, no `--all`), `git merge [--no-edit] [--no-ff|--ff-only] [-m msg] <one branch>` into the current feature branch plus `git merge --abort`/`--continue` (no `-s`/`-X`/`--squash`/`--allow-unrelated-histories`), `git add` (no `-f`), `git commit` (no `--amend`/`--no-verify`; `--no-edit` allowed for merge commits), push only as exactly `git push [-u|--set-upstream] origin <current branch>`. Options for add/commit/push are **allowlisted** (bundled short options such as `-vf`/`-anm` are split and checked letter by letter; abbreviated long options such as `--forc` are refused). Writes are checked in the **effective worktree** (the hook's cwd, then `cd`/`pushd`/`Set-Location` and `git -C` in the command), which must be this project and on a feature branch (not `main`/`master`/detached); `--git-dir`/`--work-tree`/`GIT_DIR=`-style overrides and `cd` to an unreadable target are refused. Everything else (merging into `main`/`master`, rebase, reset, tag, pull, apply, config writes, aliases, ...) is refused | `hooks/guard.py`, `settings.json` deny | hook + permission |
| gh is a **read-only allowlist** (`pr view/list/diff/checks/status`, `issue view/list/status`, `repo view/list`, `run view/list`, `release view/list`, `auth status`, `search ...`, `gh api` plain GET) **plus** `gh pr create`/`edit`/`comment`; `gh pr merge`/`close`/`review`/`ready`, releases and everything else are refused | `hooks/guard.py`, `settings.json` deny | hook + permission |
| `docs/SPEC.md` (frozen) and `.env*` are not editable/readable | `settings.json` deny | permission |
| `open_cloud_invoke` (Roblox Open Cloud) always asks | `settings.json` ask | permission |
| clusterControl: `cluster_status`/`cluster_screenshot` allowed; `cluster_click`/`cluster_drag`/`cluster_key` (OS input to the Cluster window) always ask | `settings.json` allow/ask | permission |
| Codex gets only the read-only Studio/Blender MCP tools (`enabled_tools` in `.codex/config.toml`; clusterControl disabled because its tools write temp files); `scripts/check-mcp-sync.py` fails if a Codex tool is not in `allow` and warns about user-level Codex/Grok settings | `.codex/config.toml` | Codex config |
| Codex and Grok are **never launched directly** (only `--help`/`--version`): only through `scripts/run-codex-review.ps1` (pins `gpt-6.2-sol` with reasoning effort `medium` (set only for review runs via `-c model_reasoning_effort=medium`; the user-level config is unchanged), `-s read-only`, `--ephemeral`, stdin prompt, per-attempt output outside the repo, no `CODEX_HOME`, user-level MCP servers off) and `scripts/run-grok-critique.ps1` (fresh empty folder outside the repo, `GROK_*_MCPS_ENABLED=false`, `--max-turns 1`, `--permission-mode default`, `# SANITIZED SUMMARY` file outside the repo, <=16000 chars, no code fences) | `hooks/guard.py` + launchers | hook + script |
| Commands whose target cannot be read from the text are refused when they involve git/gh/codex/grok: `Start-Process`, `Invoke-Command`, `Set-Alias`/`alias`, `eval`, `powershell -EncodedCommand`; computed or variable command names (`& $x`, `& ('co'+'dex')`, `$c push`) are refused; shell writes to `docs/SPEC.md` / `feature_list.json` are refused | `hooks/guard.py` | hook |
| Older rule kept for reference: `git -c alias.*` and git ref writers are refused (now covered by the allowlist) | `hooks/guard.py` | hook |
| Studio / Blender / clusterControl MCP: all listed tools, including writes (`execute_luau`, `multi_edit`, `start_stop_play`, `save_place`, `open_cloud_invoke`, `upload_image`/`store_image`, `insert_asset`, `generate_*`, `execute_blender_code`, `import_asset`, `generate_3d`, `cluster_click`/`drag`/`key`), are allowed without a prompt (owner decision 2026-11-23: "ask も外してOK"). The rules on save targets, uploads and publishing in `docs/PUBLISH_CHECKLIST.md` and CLAUDE.md still apply | `settings.json` allow | permission |

Limits: see "What the guard is (and is not)" above. Parsing details: it undoes `\`/backtick line continuations, cmd `^` escapes and bash `$'...'`, checks every reading of backticks and backslashes, keeps quoted text with spaces as one placeholder token, treats `&& || ; | & ( ) { }` and backticks as boundaries, splits attached redirections, strips prefixes with their options (`env -i`, `sudo -E -u x`, `command -p`, `time -p`, `start /b`, `if`/`then`/`do`/`!`, `$x =`), skips `gh -R/--repo/--hostname` values, compares program names without `.exe/.cmd/.bat`, opens `bash`/`sh`/`cmd`/`powershell`/`pwsh` wrappers and `iex` (nested up to 3 levels), refuses git options that write files or run helpers (`--output`, `--ext-diff`, `--textconv`, `grep -O`, `reflog expire/delete`, `-c` other than display settings), and accepts gh `--help` only as a plain help call. The hook fails open on its own errors. Run `py -3 .claude/hooks/test_guard.py` after changing it.

## Roles in this repo

| Stage | Who | Entry point |
|---|---|---|
| D0/D1 discovery and concept | Claude (+ optional Grok) | `/concept-brief` -> `concept-researcher` |
| Stage 1 gate: one-page brief with KPI and kill condition + director review (STUDIO-ORG-002, `docs/harness/STUDIO_ORG.md`) | Claude; read-only director subagent judges against `docs/DIRECTION.md` only | `/greenlight <ID>` -> `director-reviewer` |
| Preflight and scope declaration | Claude | `/start-feature <ID>` |
| D3 implement | Claude on a human-created branch | (normal editing) |
| Cheap pre-check before the PR | Claude subagent, read-only | `precheck-reviewer` -> `review_feedback/latest.json` |
| Asset pipeline (Blender -> FBX -> upload after owner OK -> Studio build) | Claude via Blender + Studio MCP | `/asset-pipeline <AST-/GYM- ID>` |
| Codex review loop (read-only, max 9 rounds, max 10 Codex calls per ID; owner 2026-12-21) -> Claude fixes -> stop for human | Claude launches Codex CLI | `/team-cycle <ID>` (OPS-002: review stage only) |
| D4 solo playtest evidence | Claude via Studio MCP | `/playtest-evidence <ID>` -> `playtest-recorder` |
| Stage 4 gate: regression shelf `qa/regression/` (all scripts before a publish) | planner subagent picks scripts, `playtest-recorder` runs them | `/qa-regression <ID or release>` -> `qa-planner` -> `playtest-recorder` |
| PR / commit text, Codex request | Claude writes text only | `/pr-draft <ID>` |
| Independent PR review | **Codex** (started by the human) | paste the request from `/pr-draft` |
| Commit, push, PR, merge, G4, PUBLIC | **Human** | — |
| D6/D7 weekly PDCA | Claude analyses what the human supplies | `/pdca-weekly <period>` |
| Stage 6 gate: look-back 7 days after publish (keep / fix / remove; removal is the owner's decision) | Claude + `director-reviewer` | `/postmortem <ID>` |

`precheck-reviewer` is a pre-check that saves Codex quota. A Claude self-check is not an independent review (`harness/HARNESS_CLAUDE.md`), so it never replaces the Codex review (`harness/HARNESS_CODEX.md`), gate G3 or human Play acceptance. Nothing hands off automatically: Cursor/Codex/Grok plugins do not talk to Claude by themselves.

## Files

```
.claude/settings.json        permissions + hook wiring (shared, committed)
.claude/hooks/guard.py       PreToolUse guard
.claude/hooks/session_start.py  prints branch/phase/rules at session start
.claude/hooks/test_guard.py  regression tests for the guard
.claude/agents/              precheck-reviewer, concept-researcher, playtest-recorder, director-reviewer, qa-planner
.claude/commands/            start-feature, concept-brief, playtest-evidence, pr-draft, pdca-weekly, asset-pipeline, team-cycle, greenlight, qa-regression, postmortem
.claude/skills/              anchorage-kids-safety, anchorage-server-authority, anchorage-rojo-luau
```

Personal overrides go in `.claude/settings.local.json` (git-ignored). Hooks need Python via the `py -3` launcher (Windows).

## Skills

Project skills load automatically when the task matches their description. They restate rules that already live in the repo docs; if a skill and the doc differ, the doc wins.

| Skill | Use when | Source of truth |
|---|---|---|
| `anchorage-kids-safety` | UI text, HUD, chat, rewards, saving, assets, links | `docs/SAFETY_MATRIX.md` |
| `anchorage-server-authority` | `src/server`, Remotes, PlayerData, combat/match | `src/shared/Remotes.luau`, `docs/DESIGN.md` §3, `docs/PUBLISH_CHECKLIST.md` |
| `anchorage-rojo-luau` | new/moved `.luau` files, `default.project.json`, Config, builds | `default.project.json`, `HANDOFF.md` |

Optional: the community `roblox-dev` plugin (Anthropic Directory) adds general Luau/Roblox skills. Do not use its `setup`/`new-system` scaffolds (they do not match this Rojo layout); its `review` skill and `roblox-reviewer` agent are a Claude pre-check, never a substitute for the Codex review. Studio MCP's own Roblox skills (`list_roblox_skills`/`get_roblox_skill`) are already allowed.
