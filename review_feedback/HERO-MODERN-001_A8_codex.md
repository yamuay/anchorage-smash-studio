6cff4968daa222d745f3fa532c8356fa4a5887e53f64b959246fdbbb763702e1

## Round 7 findings

- **FIXED · P2 · `scripts/check-hero-modern.py:74–100`, `assets/blender/hero_modern_check.py:12–16`** — The shared reader now resolves each Geometry’s `OO` connection and requires exactly one owner with the same name. Renaming only the `hero_canal_brick` Model to `hero_canal_wrong` now raises `ValueError` in both checkers. Verified by inspection.
- **FIXED · P3 · `scripts/check-hero-modern.py:184–197`** — The checker now tracks image IDs against file digests across all six sets. Assigning the color ID to the normal map in both records now fails when the PNG hashes differ. Verified by inspection.

## New findings

**P2 · `scripts/check-hero-modern.py:74–100`, `assets/blender/hero_modern_check.py:16–23` — Both checkers accept nested mesh transforms.** The reader checks Geometry-to-Model ownership but ignores each Model’s parent. A child mesh can inherit another 180° rotation while both checkers continue to use its raw vertices. This can invalidate placement and road-clearance results.

**Reproduction:** In `hero_canal.fbx`, change the `OO` connection from the brick Model to root `0` so it points to the main canal Model instead. Update the FBX hashes in the table and manifest. Geometry ownership, names, local rotations and raw bounds still satisfy the checks.

**Suggested fix:** Require every Mesh Model to have exactly one `OO` parent equal to root `0`, matching the flat export convention. **Verified by inspection.** Studio’s handling of the altered hierarchy remains unverified.

**P3 · `scripts/check-hero-modern.py:126,148,200–201`, `assets/meshes/hero_modern/hero_modern_assets.json:4747` — A retired model ID can bypass the exclusion check.** The checker compares JSON values by type, while the manifest comparison converts the model ID to text.

**Reproduction:** Set `hero_cityhall.model` to the JSON string `"119728457015189"` and its manifest ID to `rbxassetid://119728457015189`. The retired list contains that ID as an integer. The manifest comparison succeeds and the set intersection misses it.

**Suggested fix:** Require positive JSON integers for model IDs and retired IDs before checking uniqueness and exclusion. **Verified by inspection.** I found no such mismatch in the supplied table.

## Verification

**PASS** — The patch digest matched, reverse application checked cleanly, and HEAD was `d9d67ae` with parent `ecbcbca`. All 18 FBX and 14 new PNG hashes matched the manifest. The table totals 58,712 triangles. `feature_list.json:1618` retains `passes: false`. The patch changes no Luau or player-visible text.

The mesh records include the PLATEAU dataset URL, attribution, modification notice and license terms. I found no additional missing generator input, hard-coded personal path or repository evidence contradicting the new `progress.md` entry.

**NOT RUN** — Python and Blender were unavailable on PATH. I did not execute the checkers, mutations or generators, independently verify FBX geometry and collider bounds, or reproduce the clearance measurements. Studio MCP, Local Server multiplayer and physical-device tests were also not run.

**Verdict — FIX-NEEDED**