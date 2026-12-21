---
description: Stage 4 gate (docs/harness/STUDIO_ORG.md) - plan and run the regression shelf qa/regression/ and report PASS / FAIL / NOT RUN. Use "release" before every publish.
argument-hint: <feature-id | release>
---

Run QA for **$ARGUMENTS**.

1. **Preconditions.** Feature branch (or, for `release`, the commit that will be saved to the place). `rojo build` first; if it fails, stop and report FAIL. Follow the save-target and test-account rule of `docs/PUBLISH_CHECKLIST.md` before any Play, exactly as `/playtest-evidence` does.
2. **Plan.** Delegate to the `qa-planner` subagent with the feature ID and range (or `release`). For `release` every script in `qa/regression/` is selected.
3. **New scripts.** Save the planner's drafts as `qa/regression/QA-<next number>-<slug>.md` on this branch (a new player-facing feature adds at least one). Update the table in `qa/regression/README.md`.
4. **Run.** Delegate to the `playtest-recorder` subagent, one script at a time, giving it the script file and the confirmed save target. Scripts whose tool is "人" are not run: report them NOT RUN.
5. **Report** one table: 台本 ID | 結果 (PASS / FAIL / NOT RUN) | 証拠 (log line, screenshot, command) | 版／SHA. Then: FAIL count, NOT RUN list with reasons, and the human-only list (2-4-player Local Server, physical phone, fun). Add one dated row to each run script's 記録 table.
6. **Gate.** Stage 4 passes only with FAIL = 0. A FAIL goes back to implementation on the same branch; do not edit `src/**` inside this command. This is AI evidence from 1-player Studio checks: it is not human Play and never sets `passes`. For `release`, FAIL = 0 is one of the three conditions of per-version acceptance (`docs/harness/STUDIO_ORG.md` chapter 5): hand the owner the NOT RUN list with the result; the owner publishing that version is the acceptance, and the publish row in `docs/PLACE_VERSIONS.md` records where this result is.
