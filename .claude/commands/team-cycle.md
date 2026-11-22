---
description: OPS-002 team cycle for one feature ID. Currently only the review loop is automated - Claude runs Codex read-only review (max 3 rounds, max 4 Codex calls per ID), fixes findings, and stops for the human at commit/push/Play/merge.
argument-hint: <feature-id> [--base <branch>]
---

Run the team cycle for feature ID **$ARGUMENTS** (exactly one ID). Roles and limits: `docs/proposals/ROLE_REVISION_2026-11-22.md` (approved 2026-11-22), `HANDOFF.md`, `AGENTS.md`.

**Stage status (OPS-002):** only the Codex review loop below is automated. Planning (Grok critique of a sanitized summary -> Codex feasibility/design draft -> Claude S/M/L options -> owner picks) is run manually: for a new feature, run `/concept-brief` and get the owner's choice first. **Never send anything to Grok from this command.** Grok never substitutes for this review unless the owner says so for a specific run, and even then it is recorded as "Grok critique, not the Codex review".

**Human-only list (print it on every exit of this command, including NOT RUN, budget stop, boundary failure, frozen-spec stop and round-3 stop):** commit/push (HANDOFF table D), PR (`/pr-draft <ID>`), 2-4-player Local Server, phone, G4 Play acceptance, merge, PUBLIC; Claude never sets `passes:true`.

## 0. Preflight (stop with NOT RUN if any fails)
- `git branch --show-current` is a feature branch (not `main`/`master`/detached); record working-tree state and the base (default `main`, or the `--base` given).
- The implementation for this ID exists and `rojo build` passes (`<rojo.exe> build -o build/check.rbxl`, path in `docs/ENV_SETUP.md`). If build fails: FAIL, fix first.
- Codex CLI: `<user home>/.cursor/extensions/openai.chatgpt-*/bin/windows-x86_64/codex.exe` (not on PATH; resolve the current folder with Glob). Check `--version`. If missing or not logged in: NOT RUN, tell the human.
- At most two agents active: do not start Codex while another agent (Cursor Codex, Grok, a subagent) is working on the same ID or files. If the working tree changes in files you did not touch, stop and ask the human.

## 1. Review round (repeat at most 3 times)
1. **Budget check before every launch.** Count the Codex calls already recorded for this ID in `progress.md` and `review_feedback/` (every launch counts: failed, rate-limited and argument-error runs too). If `recorded + 1 > 4`, stop and ask the human. Otherwise **append the call to `progress.md` first** (ID, round N, time, command) and only then launch.
2. **Snapshot before:** `git rev-parse HEAD`, `git status --porcelain --ignored`, hashes of `git diff` and `git diff --cached`, and hashes of untracked files.
3. Run Codex in a **fresh, read-only** session with the instructions on stdin - **not** the `review` subcommand (`review --commit/--base` refuses a custom prompt, observed 2026-11-22; the guard also refuses `review`, `resume`, `fork`):
   ```bash
   "<codex.exe>" exec -m gpt-6.2-sol -s read-only --ephemeral -o <scratchpad>/<ID>_codex_r<N>.md - < <scratchpad>/codex_prompt_<ID>_r<N>.txt
   ```
   - **Model: always `-m gpt-6.2-sol`** (owner 2026-11-22: "次回から実行モデルを sol に"; the user-config default `gpt-6-astra` hit the $20-plan limit after ~94k tokens in OPS-002 R1). Do not change `~/.codex/config.toml`; `-c`/`--profile` stay forbidden by the guard.
   - `-o` points to the **scratchpad**, not the repo, so the repository must stay byte-identical; Claude copies the file into `review_feedback/` afterwards.
   - The prompt file lives in the scratchpad. It must contain: the feature ID; the exact target (`git show <sha>`, `git diff <base>...HEAD`, and/or `git diff` + `git status` for uncommitted fixes - say which); the rules (`HANDOFF.md` incl. table D, `AGENTS.md`, `CLAUDE.md`, `harness/HARNESS_CODEX.md`, `docs/SPEC.md`, relevant `docs/*.md`); the focus areas (Luau server authority, RemoteEvent trust boundaries, state transitions, DataStore safety, regressions, 9-12-year-old safety, frozen-spec G1/G1b changes, `passes` untouched, hook/guard bypasses); "do not edit, create or delete any file"; the output format (severity blocker/major/minor, file:line, problem, reproduction, suggested fix, verdict PASS/FAIL, verified vs assumption). No design draft, no Claude reasoning, no progress.md claims. State in the record that Codex can still read drafts on disk and is the same model that may have drafted the design (not fully independent).
   - Never work around a guard refusal.
4. **Snapshot after** (same items). Any difference at all means the read-only boundary failed: stop, report to the human, print the human-only list.
5. **Save verbatim:** copy the `-o` bytes unchanged to `review_feedback/<ID>_codex_r<N>.md`, record their SHA-256, and update `review_feedback/latest.json` in the existing format (source `codex-cli`, model, round N, verdict, findings, the SHA-256 of the raw file). Do not edit or soften Codex's text. If the run failed or hit the usage limit, save the log the same way and mark the round NOT RUN.
6. **Frozen-spec stop:** if any finding names G1, G1b, `docs/SPEC.md`, `feature_list.json` / `passes`, HANDOFF table D or PUBLIC, do **not** fix it inside the round: stop, hand it to the human, print the human-only list.
7. Otherwise Claude fixes blocker/major findings on the same branch (scope of this ID only), reruns `rojo build`, `py -3 .claude/hooks/test_guard.py` if `.claude/` changed, and the affected Studio MCP checks per `/playtest-evidence` rules (save-target gate first). Minor findings: fix or list as follow-up with a reason.
8. If the verdict is PASS with no blocker/major left: go to 2. If not and N < 3 (and the budget allows): next round. If round 3 still has blocker/major: **stop**, report the open findings, print the human-only list.

A Codex CLI review run by Claude is still a Codex review with the limits above. It never replaces gate G4 or human Play.

## 2. Hand back to the human (always stop here)
- Update the `progress.md` entry for this ID: files changed, each round's verdict and finding counts, rebuild/test results as **PASS / FAIL / NOT RUN** with evidence, Codex calls used (n/4), and 5 items for the human to check in Studio Play.
- Print the human-only list above.
- Never commit, push, open/merge a PR, start PUBLIC, enable purchases/ads, or set `passes:true`.
