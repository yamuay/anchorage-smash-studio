---
description: Gate D4 - build check plus supported Studio MCP solo checks, recorded as PASS / FAIL / NOT RUN.
argument-hint: <feature-id>
---

Collect playtest evidence for feature ID **$ARGUMENTS**.

1. Preconditions: on a feature branch (not `main`); `rojo build` first. Run `C:/Users/aston/tools/rojo/rojo.exe build -o build/check.rbxl` (or `rojo build` if on PATH) and record the exact command and result. If it fails, stop and report FAIL; do not playtest broken code.
2. Delegate to the `playtest-recorder` subagent with the feature ID, what the feature changed (one paragraph), and which scenarios are relevant. Remind it: the save-target and test-account conditions in `docs/PUBLISH_CHECKLIST.md` apply before any scenario that writes saved data (match completion, gear unlock). If you do not know the answer, ask the human instead of letting it guess.
3. Return the evidence table from `docs/AI_TEAM_WORKFLOW.md` filled with PASS / FAIL / NOT RUN only, each with method, exact actions, log/screenshot reference and limitation. Add the build result.
4. List what the human must still do: 2-4-player Local Server, physical phone HUD/input, and whether it is fun. State plainly that this is solo-MCP evidence, not gameplay acceptance, and that `passes` stays `false`.

Do not edit `src/**` in this command. A FAIL goes back to implementation as a separate step on the same branch.
