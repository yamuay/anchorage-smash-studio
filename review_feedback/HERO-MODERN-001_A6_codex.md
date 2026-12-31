dfc368d036dab63aacc7f40a9e0c625d93e38945ba189a30aa587c4326dcdd28

**HERO-MODERN-001 A6 — FIX-NEEDED.** All three A5 findings are fixed. Two checker gaps remain. I found no corresponding defect in the supplied assets.

### Round 5 findings

| Status | Severity and location | Evidence |
|---|---|---|
| **FIXED** | P2 · `assets/blender/hero_modern_check.py:13–23,37–39` | `shipped()` now projects indexed FBX faces directly. Reflecting the intermediate JSON no longer changes the footprint used for clearance. |
| **FIXED** | P2 · `scripts/check-hero-modern.py:137` | The checker requires increasing endpoint pairs before applying yaw. The A5 reversed-X example now fails even at 90°. |
| **FIXED** | P3 · `scripts/check-hero-modern.py:156` | Every matching manifest record must have `collision == "separate"`. Changing `hero_cityhall` to `mesh` now fails. |

All three fixes were verified by inspection. I did not execute the mutation cases.

### New findings

**P2 · `scripts/check-hero-modern.py:76–79,121` and `assets/blender/hero_modern_check.py:16–21` · Verified by inspection**

Both checkers treat FBX geometry coordinates as final placement coordinates. Neither reads the owning FBX Model’s transform. A translated mesh can therefore pass the bounds and clearance checks while its imported position differs from the colliders.

**Reproduction:** Change only one mesh Model’s `Lcl Translation` by 10 studs in a multi-mesh FBX. Update both recorded hashes. The vertices and polygon indices consumed by both checkers stay identical. The exact Studio import effect is unverified.

**Suggested fix:** Require the generator’s expected identity transforms and reject unsupported parent or geometric transforms, or resolve the transforms before calculating bounds and footprints. Use the same transformed vertices in both checkers.

**P3 · `scripts/check-hero-modern.py:121–132` · Verified by inspection**

The checker validates `min_studs` and `max_studs` but ignores `size_m`. The hand-over table can give the town integrator conflicting dimensions while the checker reports success.

**Reproduction:** Change `hero_cityhall.size_m[0]` from `117.0` to `1.0`. No checked field changes.

**Suggested fix:** Require three finite dimensions and compare them with the full FBX extents multiplied by 3.64, allowing for the generator’s two-decimal rounding. The generator calculates this field at `assets/blender/hero_modern_low.py:834–837`.

### Verification

**PASS** — The digest matched. HEAD was `ecbcbca3f9373a84f2099cf62f39fcf63a95c99c`, and `git apply --reverse --check` succeeded. I verified all 18 FBX hashes against the table and manifest, model IDs, collision modes, recorded triangle counts and new texture hashes. The records total **58,712 triangles**. `feature_list.json:1618` retains `passes:false`. The patch changes no Luau, networking, saves or player-visible text.

The manifest includes PLATEAU attribution, dataset URL, modification notice and license terms. I found no additional missing generator input, hard-coded personal path or contradiction in the A6 progress entry.

**NOT RUN** — Python and Blender were unavailable on PATH. I did not independently decode the FBX geometry, run the checkers or generators, or reproduce the clearance measurements. Studio MCP, Local Server multiplayer and physical-device tests were also not run.

**Verdict — FIX-NEEDED**