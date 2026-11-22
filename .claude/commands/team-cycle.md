---
description: OPS-002 team cycle for one feature ID. Only the review loop is automated - Claude runs Codex through the trusted launcher (max 3 rounds, max 4 Codex calls per ID), fixes findings, and always hands back to the human.
argument-hint: <feature-id> [--base <branch>]
---

Run the team cycle for feature ID **$ARGUMENTS** (exactly one ID). Roles and limits: `docs/proposals/ROLE_REVISION_2026-11-22.md` (approved 2026-11-22), `HANDOFF.md`, `AGENTS.md`.

**Stage status (OPS-002):** only the Codex review loop below is automated. Planning (Grok critique of a sanitized summary -> Codex feasibility/design draft -> Claude S/M/L options -> owner picks) is run manually: for a new feature, run `/concept-brief` and get the owner's choice first. **Never send anything to Grok from this command.** Grok never substitutes for this review unless the owner says so for a specific run, and even then it is recorded as "Grok critique, not the Codex review".

**Independence limits (write them into every review record):** (1) Codex may be the same model that drafted the design; (2) Claude writes the prompt; (3) a read-only Codex session can still read drafts and notes on disk. So this is a Codex review, not a fully independent one, and it never replaces G4 or human Play.

**Human handback (every terminal outcome uses this, with its actual status: PASS / FAIL / STOPPED / NOT RUN):** report the attempt IDs, the reviewed SHA/diff digest, verdicts, open findings, any unreviewed Claude fixes, test results, Codex calls used (n/4), then the human-only list: commit/push (HANDOFF table D), PR (`/pr-draft <ID>`), 2-4-player Local Server, phone, G4 Play acceptance, merge, PUBLIC; Claude never sets `passes:true`.

## 0. Preflight (stop with NOT RUN -> handback if any fails)
- `git branch --show-current` is a feature branch (not `main`/`master`/detached); record working-tree state and the base (default `main`, or the `--base` given).
- The implementation for this ID exists and `rojo build` passes (path in `docs/ENV_SETUP.md`). If build fails: FAIL, fix first.
- At most two agents active: do not start Codex while another agent (Cursor Codex, Grok, a subagent) works on the same ID or files. If the working tree changes in files you did not touch, stop.

## 1. Review round (at most 3 rounds, at most 4 Codex calls per ID including failed ones)
1. **Reserve the attempt before launching.** Read the Codex call log for this ID in `progress.md`. Attempts are numbered `<ID>-A<n>`; every launch counts (failed, rate-limited, argument errors). If `n > 4`, stop -> handback. Otherwise append `<ID>-A<n>` with time, the review target and its digest (step 3), and "launching" **before** the launch. The launcher additionally creates `%TEMP%/anchorage-codex-review/<ID>-A<n>.reserved` with an exclusive create, so the same attempt number can never run twice.
2. **Snapshot before** with a byte-level manifest, written to the scratchpad (not the repo):
   - resolve Git's own paths with `git rev-parse --git-dir --git-common-dir` (works in linked worktrees); record `git rev-parse HEAD`, `git for-each-ref`, `git stash list`, and the SHA-256 of `config`, `HEAD`, `index`, `info/exclude` and every file under `hooks/` there;
   - SHA-256 of the bytes of every tracked, untracked **and ignored** file, enumerated NUL-delimited (`git ls-files -z -co --exclude-standard` plus `git ls-files -z -oi --exclude-standard --directory`, walking listed directories), and the list of tracked files that are deleted in the working tree (`git ls-files -z -d`). If any entry cannot be hashed, the snapshot is incomplete -> failed boundary check (stop -> handback).
3. **Launch only through the trusted launcher** (the guard refuses direct `codex`):
   ```bash
   powershell -NoProfile -ExecutionPolicy Bypass -File scripts/run-codex-review.ps1 -FeatureId <ID> -Attempt <n> -PromptFile <scratchpad>/codex_prompt_<ID>_A<n>.txt
   ```
   The launcher pins `gpt-6.2-sol`, `-s read-only`, `--ephemeral`, the repo as project dir, stdin prompt, a fresh GUID run directory outside the repo for result / stdout / stderr, no `CODEX_HOME`, and switches off user-level MCP servers (it stops if it cannot parse their definitions); it prints a JSON summary with exit code, SHA-256 hashes and any missing artifacts.
   **Review target.** Round 1 on committed work: `git diff <base>...<sha>`. **After any Claude fix** (which stays uncommitted under table D) the next round must review the fix itself: write an immutable patch of the working tree to the scratchpad (`git diff --binary <sha>` plus every untracked file of this ID as `git diff --no-index --binary NUL <file>`), record its SHA-256, and point Codex at that patch file. Otherwise hand back so the human can commit, and review the new SHA. Codex must print the SHA-256 of what it reviewed on its first line; Claude compares it with the recorded digest before recording any verdict (mismatch = NOT RUN).
   The prompt file (in the scratchpad) contains: the feature ID; the exact target (commit range or patch file) and its digest; the rules (`HANDOFF.md` incl. table D, `AGENTS.md`, `CLAUDE.md`, `harness/HARNESS_CODEX.md`, `docs/SPEC.md`, relevant `docs/*.md`); the focus areas (Luau server authority, RemoteEvent trust boundaries, state transitions, DataStore safety, regressions, 9-12-year-old safety, frozen-spec G1/G1b changes, `passes`, hook/guard bypasses); "do not edit, create or delete any file"; the output format (severity, file:line, problem, reproduction, fix, verdict PASS/FAIL, verified vs assumption). No design draft, no Claude reasoning, no progress.md claims.
4. **Snapshot after** (same manifest). Any difference -> boundary failure: still run step 5 (save the evidence) and then stop -> handback.
5. **Finalize every attempt (also on failure, limit, boundary failure or a launcher that printed no JSON):** record in `progress.md` the exit code (or "no JSON"), which artifacts exist and which are missing, and the hashes of the ones that exist. Then **save verbatim:** copy the result, stdout and stderr files unchanged to `review_feedback/<ID>_A<n>_codex.md` / `_stdout.log` / `_stderr.log`; record their SHA-256 (must equal the launcher's), the exit code and the reviewed SHA/digest in `progress.md` and `review_feedback/latest.json` (source `codex-cli`, model, attempt, verdict, findings, hashes). Do not edit or soften Codex's text. A failed or limited run is saved the same way and the round is NOT RUN.
6. **Protected-scope stop:** if any finding mentions G1/G1b, `docs/SPEC.md`, `feature_list.json`/`passes`, HANDOFF table D or PUBLIC, **or** a fix you would make touches those, stop -> handback. Do not fix inside the round.
7. Otherwise Claude fixes findings on the same branch (scope of this ID only), reruns `rojo build`, `py -3 .claude/hooks/test_guard.py` if `.claude/` changed, and the affected Studio MCP checks per `/playtest-evidence` rules (save-target gate first).
8. **Verdicts are bound to the reviewed SHA/digest.** A PASS is a PASS only for that digest. If Claude changes anything after the review (even a minor fix), the handback must say "PASS for <sha>; Claude changes after it are UNREVIEWED" and list them; a new round is needed to review them (if budget remains). If the verdict is FAIL and rounds/budget remain, go to step 1; after round 3, or when the budget is spent, stop -> handback.

## 2. Hand back to the human (always)
- Update the `progress.md` entry: attempts, digests, verdicts, finding counts, unreviewed changes, test results as **PASS / FAIL / NOT RUN** with evidence, Codex calls used (n/4), and 5 items for the human to check in Studio Play.
- Print the human handback above. Never commit, push, open/merge a PR, start PUBLIC, enable purchases/ads, or set `passes:true`.
