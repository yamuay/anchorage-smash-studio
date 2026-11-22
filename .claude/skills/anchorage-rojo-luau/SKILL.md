---
name: anchorage-rojo-luau
description: Rojo 7.7.1 project layout and Luau conventions for ANCHORAGE SMASH STUDIO. Use when creating, moving or editing .luau files, default.project.json, Config values, or when checking a build.
---

# Rojo layout and Luau conventions (ANCHORAGE SMASH STUDIO)

## Where code lives (`default.project.json`)
| Folder | Becomes | Put here |
|---|---|---|
| `src/shared` | `ReplicatedStorage.Shared` | Config, types, Remotes, shared data (GymPlan, Arena, MaterialCatalog). No secrets, no server-only logic. |
| `src/server` | `ServerScriptService.Server` | Services and world builders. Entry: `Main.server.luau`. |
| `src/client` | `StarterPlayer.StarterPlayerScripts.Client` | UI, camera, HUD, motion. Entry: `Main.client.luau`. |

- `*.server.luau` / `*.client.luau` are Scripts/LocalScripts; plain `*.luau` are ModuleScripts. One entry script per side; new code is a module required from the entry.
- Do not add new top-level mappings to `default.project.json` without saying why in the report.
- Tunable values go in `src/shared/Config.luau`. Do not change `SMASH.COMBAT.KB_SCALE`, `REACH` or cooldowns until the human's Play notes ask for it (HANDOFF.md).
- Asset builders (`assets/studio/*.luau`) run in Studio via MCP, not through Rojo.

## Do not restore
The legacy lobby, shadow boxing, power bag and entrance sequence were removed on 2026-11-19 by the owner. Never bring back their code, Config keys (`LEGACY_LOBBY`, `SPAWN_IN_CLUSTER`) or UI buttons.

## Luau style used here
- `local X = game:GetService("X")` at the top; `require` shared modules via `ReplicatedStorage:WaitForChild("Shared")`.
- Comments in plain Japanese, short; keep the existing comment that names the feature ID (e.g. `P1-SMASH-002`).
- Prefer `task.wait/spawn/delay` over `wait/spawn/delay`. Disconnect connections and clear per-player tables on leave.
- Add `--!strict` and type annotations to new modules when practical; do not mass-convert existing files in an unrelated change.
- Use `pcall` around anything that can fail at runtime (DataStore, asset loads).

## Checks
1. `rojo build -o build/check.rbxl` (or `C:/Users/aston/tools/rojo/rojo.exe build ...`) must pass. Report PASS/FAIL with the output; never claim a build you did not run.
2. If Studio is open and Rojo is connected, read Output with `get_console_output` after the change. Studio MCP solo checks are not gameplay acceptance; multi-player and phone stay UNVERIFIED.
3. One feature ID per branch; never edit on `main`. Never set `passes:true` in `feature_list.json`.
