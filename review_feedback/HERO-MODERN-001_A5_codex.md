387d67e9ba8d3887ae9d142e7543946f5a6b8ad2c30fc4c409c5741d1876b4bb

**FIX-NEEDED.** A5 fixes three of the four A4 findings. The overlap checker still accepts some geometry changes that move the footprint. I also found two new ways the hand-over checker can accept invalid data.

### Round 4 findings

| Status | Finding | Evidence |
|---|---|---|
| **FIXED** | P2 · Removal identifiers | [hero_modern_assets.json:4759](/C:/Users/aston/cursor/anchorage-smash-studio/.claude/worktrees/town-light/assets/meshes/hero_modern/hero_modern_assets.json:4759) contains three bare IDs. The explanation moved to `remove_note`. [check-hero-modern.py:175](/C:/Users/aston/cursor/anchorage-smash-studio/.claude/worktrees/town-light/scripts/check-hero-modern.py:175) checks the exact list. |
| **PARTIAL** | P2 · Overlap input can differ from shipped geometry | [hero_modern_check.py:47](/C:/Users/aston/cursor/anchorage-smash-studio/.claude/worktrees/town-light/assets/blender/hero_modern_check.py:47) now uses referenced vertices and compares projected area. The original single-triangle substitution is addressed. Different footprints can still have identical bounds and area. See below. |
| **FIXED** | P2 · Empty collider lists | [check-hero-modern.py:134](/C:/Users/aston/cursor/anchorage-smash-studio/.claude/worktrees/town-light/scripts/check-hero-modern.py:134) requires a nonempty list for every kit except `hero_canal_g`, where it requires an empty list. |
| **FIXED** | P3 · Duplicate FBX geometry names | [check-hero-modern.py:79](/C:/Users/aston/cursor/anchorage-smash-studio/.claude/worktrees/town-light/scripts/check-hero-modern.py:79) rejects a repeated geometry name before dictionary assignment. |

### Remaining A4 finding

**P2 · [hero_modern_check.py:48–49](/C:/Users/aston/cursor/anchorage-smash-studio/.claude/worktrees/town-light/assets/blender/hero_modern_check.py:48) · Verified by inspection.** The checker compares bounds and summed absolute projected area, then measures roads and neighbors using the intermediate JSON. Reflect all referenced vertices of an asymmetric mesh across the midpoint of its X bounds using `x′ = minX + maxX − x`. This preserves the bounds, triangle count and absolute projected area while moving the footprint. The checker can therefore report clearance for a different shape. Compute the overlap directly from the indexed FBX faces. If the intermediate JSON also needs verification, compare the two projected unions by symmetric-difference area. The effect on a particular landmark’s clearance remains unverified.

### New findings

**P2 · [check-hero-modern.py:141–150](/C:/Users/aston/cursor/anchorage-smash-studio/.claude/worktrees/town-light/scripts/check-hero-modern.py:141) · Verified by inspection.** Rotated boxes bypass validation of their original dimensions. Reproduce with an interior box centered inside the mesh, `yaw = 90`, reversed X offsets `[0.01, -0.01]` and Z offsets `[-0.1, 0.1]` relative to its center. The calculated half-extents are positive because the checker takes absolute values of the products. [Town13.luau:77](/C:/Users/aston/cursor/anchorage-smash-studio/.claude/worktrees/town-light/src/server/Town13.luau:77) subtracts the original endpoints and gets a negative X size. Validate all three original intervals before rotation, then check the rotated bounds. I found no nonzero yaw in the supplied table.

**P3 · [check-hero-modern.py:153–156](/C:/Users/aston/cursor/anchorage-smash-studio/.claude/worktrees/town-light/scripts/check-hero-modern.py:153) · Verified by inspection.** The checker accepts a manifest collision mode that contradicts the hand-over instructions. Change `hero_cityhall` from `"collision": "separate"` to `"collision": "mesh"` in memory. All existing comparisons still pass. Require `collision == "separate"` for all 18 records and include the `hero_canal_g` empty-list exception in that check. All 18 current records use `separate`.

### Verification

**PASS** — The digest matches the author’s record. HEAD was `ecbcbca3f9373a84f2099cf62f39fcf63a95c99c`, and `git apply --reverse --check` succeeded. I verified all 18 FBX hashes against the table and manifest, plus model IDs, collision modes and recorded triangle counts. The records total **58,712 triangles**, with **8,700** for the canal. `feature_list.json:1618` retains `passes:false`. The patch changes no Luau, networking, saves or player-visible text.

The mesh records include PLATEAU attribution, the dataset URL, a modification notice and license terms. I found no hard-coded personal path or additional missing generator input in the scripts inspected. The reported aggregate triangle counts agree with the records. The claim at `progress.md:19` that all A4 findings are resolved overstates the geometry check.

**NOT RUN** — Python and Blender were unavailable on PATH. I did not execute the checkers, mutation cases or rebuilds, independently decode FBX geometry, verify texture hashes, or reproduce the overlap measurements. Studio MCP, Local Server multiplayer and physical-device tests were also not run.

**Verdict — FIX-NEEDED**