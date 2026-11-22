---
description: OPS-002 team cycle for one feature ID. Currently only the review loop is automated - Claude runs Codex read-only review (max 3 rounds), fixes findings, and stops for the human at commit/push/Play/merge.
argument-hint: <feature-id> [--base <branch>]
---

Run the team cycle for feature ID **$ARGUMENTS** (exactly one ID). Roles and limits: `docs/proposals/ROLE_REVISION_2026-11-22.md` (approved 2026-11-22), `HANDOFF.md`, `AGENTS.md`.

**Stage status (OPS-002):** only the review loop below is automated. The planning stages (Grok critique of a sanitized summary -> Codex feasibility/design draft -> Claude S/M/L options -> owner picks) are documented in the proposal but **not automated yet**: for a new feature, run `/concept-brief` and get the owner's choice first. Never send anything to Grok from this command.

## 0. Preflight (stop with NOT RUN if any fails)
- `git branch --show-current` is a feature branch (not `main`/`master`/detached); record working-tree state and the base (default `main`, or the `--base` given).
- The implementation for this ID exists and `rojo build` passes (`C:/Users/aston/tools/rojo/rojo.exe build -o build/check.rbxl`). If build fails: FAIL, fix first.
- Codex CLI: `C:/Users/aston/.cursor/extensions/openai.chatgpt-*/bin/windows-x86_64/codex.exe` (not on PATH; resolve the current folder with Glob). Check `--version`. If missing or not logged in: NOT RUN, tell the human.
- **Codex budget: at most 4 Codex calls per ID** in total (planning included) on the $20 plan. Count calls already recorded for this ID in `review_feedback/` and `progress.md`. If the budget is spent, stop and ask the human.
- At most two agents active: do not start Codex while another agent (Cursor Codex, a subagent) is working on the same ID or files.

## 1. Review round (repeat at most 3 times)
1. Run Codex in a **fresh, read-only** session that sees only the diff and the repository (no design draft, no Claude reasoning, no progress.md claims in the prompt). Use plain `codex exec` with the instructions on stdin - **not** the `review` subcommand, because `review --commit/--base` refuses a custom prompt (`error: the argument '--commit <SHA>' cannot be used with '[PROMPT]'`, observed 2026-11-22) and the project rules would be lost:
   ```bash
   "<codex.exe>" exec -s read-only --ephemeral -o review_feedback/<ID>_codex_r<N>.md - < <scratchpad>/codex_prompt_<ID>_r<N>.txt
   ```
   Write the prompt file in the scratchpad (not in the repo). It must contain: the feature ID; the exact target to inspect (`git show <sha>`, `git diff <base>...HEAD`, and/or `git diff` + `git status` for uncommitted fixes - say which); the rules to check against (`HANDOFF.md` incl. table D, `AGENTS.md`, `CLAUDE.md`, `harness/HARNESS_CODEX.md`, `docs/SPEC.md` and the relevant `docs/*.md`); the focus areas: Luau server authority, RemoteEvent trust boundaries, state transitions, DataStore safety, regressions, 9-12-year-old safety, frozen-spec (G1/G1b) changes, `passes` untouched, hook/guard bypasses; "do not edit, create or delete any file"; and the output format: findings with severity (blocker/major/minor), file:line, problem, reproduction, suggested fix, then a verdict PASS/FAIL, separating verified facts from assumptions. The guard refuses any Codex launch without `-s read-only` or with bypass/auto-approve/trust flags; never work around it.
   Before and after the call, record `git rev-parse HEAD`, `git status --porcelain`, a hash of `git diff` and hashes of untracked files; any difference other than the `-o` file means the read-only boundary failed - stop and report.
2. Save the result **verbatim** (the `-o` file) and update `review_feedback/latest.json` in the existing format (source `codex-cli`, round N, verdict, findings). Do not edit or soften Codex's text.
3. Claude fixes blocker/major findings on the same branch (scope of this ID only), reruns `rojo build`, `py -3 .claude/hooks/test_guard.py` if `.claude/` changed, and the affected Studio MCP checks per `/playtest-evidence` rules (save-target gate first). Minor findings: fix or list as follow-up with a reason.
4. If the verdict is PASS with no blocker/major left: go to 2. If not and N < 3: next round. If round 3 still has blocker/major: **stop** and report to the human with the open findings.

A Codex CLI review run by Claude is still a Codex review, but it is the same model that may have drafted the design: record that limitation in the review file header. It never replaces gate G4 or human Play.

## 2. Hand back to the human (always stop here)
- Prepend to `progress.md`: ID, files changed, each round's verdict and finding counts, rebuild/test results as **PASS / FAIL / NOT RUN** with evidence, Codex calls used (n/4), and 5 items for the human to check in Studio Play.
- Tell the human what remains theirs: commit/push (HANDOFF table D), PR (`/pr-draft <ID>`), 2-4-player Local Server, phone, G4 and merge.
- Never commit, push, open/merge a PR, start PUBLIC, enable purchases/ads, or set `passes:true`.
