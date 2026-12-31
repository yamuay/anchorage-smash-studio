987a2265acd9a682bdcd49c0f338d4ee99fb710c1e621cc66e482d1655eb4c80

## P2 · Partial or stale assets leave invisible steps

**[Town13.luau](/C:/Users/aston/cursor/anchorage-smash-studio/.claude/worktrees/town-light/src/server/Town13.luau:304)** — The wall alone sets `shown` and increments the landmark count. The code ignores the trim placement result and installs all ten invisible colliders, including five steps whose geometry belongs to the trim. The old single-mesh asset uses the same wall key, so it also gets invisible steps. With only trim available, the code skips it and displays the fallback boxes.

**Reproduction** — Build with the old `Assets.Town13`, then repeat with only the new `redbrick_b`. In both cases, inspect the entrance for five solid boxes with no visible steps.

**Fix** — Check both templates before cloning. Distinguish the legacy model from a partial new installation using a version attribute or distinct template key. Use the original five colliders for the legacy model and a complete visible fallback for an incomplete pair.

**Verified** by static control flow and comparison with the baseline collider JSON. Studio reproduction is **NOT RUN**.

## P2 · Regenerating the FBX can overwrite the collider kit

**[hero_redbrick_low.py](/C:/Users/aston/cursor/anchorage-smash-studio/.claude/worktrees/town-light/assets/blender/hero_redbrick_low.py:358)** — The exporter writes a mesh report to `hero_redbrick_kit.json`. The report lacks the `hero_redbrick` object and its `min_studs`, `max_studs`, and `colliders` fields required by [gen-town13-town.py](/C:/Users/aston/cursor/anchorage-smash-studio/.claude/worktrees/town-light/scripts/gen-town13-town.py:127).

**Reproduction** — Export into `assets/meshes/town13`, then run the town generator. It will fail with `KeyError: 'hero_redbrick'`.

**Fix** — Give the mesh report a separate filename and include a reproducible step that generates the checked-in kit, or have the exporter emit the required kit schema directly.

**Verified** by comparing the writer and reader. Blender and generator execution are **NOT RUN**.

The patch reverse-check passed against the working tree at `f0f0422`. All eight asset hashes matched the manifest, which records CC0-1.0 for each. The ten colliders match the kit exactly, and the first five match the baseline. `passes` remains `false`. Static inspection confirms both main parts enter the same smash, flash, and restore lists. Studio MCP, Local Server multiplayer, and physical-device tests are **NOT RUN**.

**Verdict — FIX-NEEDED**