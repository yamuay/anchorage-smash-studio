---
description: Gate D4 - build check plus supported Studio MCP solo checks, recorded as PASS / FAIL / NOT RUN.
argument-hint: <feature-id>
---

Collect playtest evidence for feature ID **$ARGUMENTS**.

1. Preconditions: on a feature branch (not `main`); `rojo build` first. Run `C:/Users/aston/tools/rojo/rojo.exe build -o build/check.rbxl` (or `rojo build` if on PATH) and record the exact command and result. If it fails, stop and report FAIL; do not playtest broken code.
2. **Save-target gate first.** Starting and stopping Play alone can write the production profile (`PlayerData.save` runs `SetAsync` on leave and server close, even when nothing changed), so the save target and test account must be confirmed before ANY Play, not only before match-completion or gear-unlock scenarios. Ask the human which DataStore and account will be used; compare with `docs/PUBLISH_CHECKLIST.md`. If it is unknown or the creator account, do not start Play: report every Play scenario as NOT RUN (save target / test account not confirmed) and stop after read-only Edit-mode checks.
3. Delegate to the `playtest-recorder` subagent with the feature ID, what the feature changed (one paragraph), which scenarios are relevant, and the confirmed save target / test account. Never let it guess these.
4. Return the evidence table from `docs/AI_TEAM_WORKFLOW.md` filled with PASS / FAIL / NOT RUN only, each with method, exact actions, log/screenshot reference and limitation. Add the build result.
5. List what the human must still do: 2-4-player Local Server, physical phone HUD/input, and whether it is fun. State plainly that this is solo-MCP evidence, not gameplay acceptance, and that `passes` stays `false`.

Do not edit `src/**` in this command. A FAIL goes back to implementation as a separate step on the same branch.
