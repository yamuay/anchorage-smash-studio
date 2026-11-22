---
description: Blender -> FBX -> Roblox asset pipeline for one AST-/GYM- feature ID, with owner confirmation before any upload. Records PASS / FAIL / NOT RUN.
argument-hint: <AST-xxx | GYM-xxx feature-id>
---

Run the asset pipeline for feature ID **$ARGUMENTS** (exactly one `AST-` or `GYM-` ID; refuse anything else or more than one).

Read `HANDOFF.md`, `feature_list.json` (entry for this ID only), `assets/manifest.json` and the existing generator/builder for this ID before doing anything. Scope is `assets/**` and `progress.md`; do not edit `src/**`, `docs/SPEC.md` or `feature_list.json`.

1. **Preflight** (stop and report NOT RUN with the reason if any check fails):
   - `git branch --show-current` is a feature branch, not `main`/`master`/detached. Note the working-tree state; do not overwrite unrelated uncommitted files.
   - Studio: call `list_roblox_studios` now and use the fresh `studio_id` (never a copied UUID); `get_studio_state` must be **Edit**. Record studio_id, placeId and timestamp.
   - Blender: `get_addon_status` (up_to_date, protocol match) and `get_scene_info`. If either server is missing or errors, tell the owner exactly what to do (open Blender -> N panel / Blender MCP -> Start MCP Server; open Studio on the target place) and stop.
   - Studio MCP Permissions must allow the `assets` folder the builder reads; if the owner has not approved it, ask and stop.
2. **Generate in Blender**: run or minimally modify the generator under `assets/meshes/**` (e.g. `assets/meshes/gym/generate_gym_props.py`, `assets/meshes/st_a/generate_st_a.py`) via `execute_blender_code` (asks each time), then export FBX next to it. Keep geometry in the script so the mesh is reproducible; do not hand-edit the scene without writing it back to the script.
3. **Measure**: re-import the exported FBX (or read the evaluated mesh) and record size in metres and studs (1 stud = 0.28 m) and triangle count. Compare against `assets/design/*.json` / the feature's acceptance; a mismatch is FAIL and goes back to step 2. Use `look` for a visual check.
4. **Originality gate** (before any upload): the asset must be original - no logos, trademarks, brand names, Nintendo or any other third-party IP, no AI-generated or downloaded meshes unless the owner has approved the source. Every texture needs `source.license` and `source.url`/author in the manifest. Rename suspicious scene objects (e.g. "Sponsor") before export.
5. **Upload only after the owner confirms in chat** (state file, size, tri count, and that it passed step 4). Uploads and `open_cloud_invoke` always ask; never upload on your own.
6. **Manifest**: add/update the entry in `assets/manifest.json` (id, feature_id, path, size_m, size_studs, tri_count, source {author, license, generator}, `rbxassetid://...`). Validate JSON.
7. **Build in Studio (Edit mode only)**: run the matching `assets/studio/*.luau` builder (e.g. `build_gym_props.luau`, `build_gymlobby.luau`) via `execute_luau` (asks). Do not start Play and do not `save_place` unless the owner asks.
8. **Evidence**: `screen_capture` of the result, `get_console_output` for warnings/errors, `inspect_instance` on the built model (part count, sizes, Anchored/CanCollide).
9. **Record**: prepend to `progress.md` the ID, changed files, each step's result as **PASS / FAIL / NOT RUN** with evidence, and 5 items the human should check in Studio Play. Never set `passes:true`; that needs human Play acceptance.

Finish by listing what the human must do: Play check of the 5 items, commit/push (HANDOFF table D), and `/pr-draft $ARGUMENTS` when ready.
