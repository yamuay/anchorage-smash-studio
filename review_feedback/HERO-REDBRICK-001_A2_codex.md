38e8ddd601aba57cb1a7ea721a42b7f3bde4a6eed1e450d771072c1b8fcbc968

## Round-one findings

**P2 · FIXED — Invisible steps with stale or partial assets.** [Town13.luau](/C:/Users/aston/cursor/anchorage-smash-studio/.claude/worktrees/town-light/src/server/Town13.luau:306)

With the old `redbrick_b` template, `Pair` is absent and the code skips all five trim-dependent steps. With only the new wall or only the trim, placement falls back to visible collider boxes. With both templates, it places both meshes and all ten colliders. Verified by static control flow. Studio reproduction **NOT RUN**.

**P2 · FIXED — FBX export overwrote the collider kit with an incompatible report.** [hero_redbrick_low.py](/C:/Users/aston/cursor/anchorage-smash-studio/.claude/worktrees/town-light/assets/blender/hero_redbrick_low.py:363)

The exporter now writes `hero_redbrick` with `min_studs`, `max_studs`, `colliders`, and `meshes`. The checked-in kit’s ten colliders match `Town13Colliders.json` exactly. Verified by inspecting the writer and reader and comparing JSON. Blender export and full regeneration **NOT RUN**.

## New finding

**P2 · A single imported mesh can fill both template slots.** [build_town13.luau](/C:/Users/aston/cursor/anchorage-smash-studio/.claude/worktrees/town-light/assets/studio/build_town13.luau:337)

The builder loads the same model twice. If it contains only one `MeshPart`, the single-mesh fallback accepts it even when its name misses the requested mesh. Both templates can therefore come from the same geometry. The current size check should catch the mismatch and preserve the old folder, but it depends on dimensions and cannot detect two same-sized substitutes.

**Reproduction.** Run the builder with a wall-only model and inspect `source` during the trim iteration. It selects the wall before the size check.

**Suggested fix.** Require exact mesh names for both redbrick entries. Retain the single-mesh fallback for existing standalone assets.

**Verified** by static inspection of the selection and size checks. A duplicate reaching the live folder is hypothetical. Studio reproduction **NOT RUN**.

## Other checks

- **PASS** — The patch reverse-check succeeded at `f0f0422`. All eight binary hashes match the manifest, and each record lists `CC0-1.0`. The kit reports 2,036 wall triangles and 19,366 trim triangles, totaling 21,402. `passes` remains `false`.
- **PASS** — Both parts use `Brk_redbrick` and the same pivot target. The smash service collects both in `visuals`, passes that list to hit effects, and iterates it for removal and restoration. The landmark retains its ID, position and rotation. The updated rectangle agrees with the kit bounds.
- **PASS** — The generator loads the combined bounds through `REMADE`, covering the redbrick entries omitted by its strict module regex. The wall’s empty metalness string flows directly to `MetalnessMap`. No Luau syntax issue surfaced in static inspection.
- **NOT RUN** — Luau compilation, Blender export, full Python regeneration, Studio MCP, Local Server multiplayer, and physical-device testing. Python was unavailable. I verified the triangle counts from the kit only. Flash rendering and low-end phone performance remain unverified.

**Verdict — FIX-NEEDED**