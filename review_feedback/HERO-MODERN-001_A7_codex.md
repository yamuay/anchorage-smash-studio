582d11685a45b97fd5a6f5210b7bc1612189d7062a2e2bb1fde7262aa3debe94

**Verdict — FIX-NEEDED.** Both A6 reproductions are addressed. Two checker gaps remain. I found no corresponding defect in the supplied assets.

### Round 6 findings

- **FIXED · P2 · `scripts/check-hero-modern.py:75–83`, `assets/blender/hero_modern_check.py:15–16`** — The shared FBX reader now rejects any Model with `Lcl Translation`, including the A6 example of moving one mesh by 10 studs. It requires a Mesh Model with only the expected 180° local rotation among the checked transform properties. Both checkers use this reader. **Verified by inspection.**
- **FIXED · P3 · `scripts/check-hero-modern.py:143–144`** — The checker now compares all three `size_m` dimensions with the full FBX extents multiplied by 3.64. Changing `hero_cityhall.size_m[0]` from `117.0` to `1.0` exceeds the 0.02 m tolerance and fails. **Verified by inspection.**

### New findings

**P2 · `scripts/check-hero-modern.py:75–91,129`, `assets/blender/hero_modern_check.py:16` · FBX Model names can disagree with the hand-over table**

The shared reader checks the Model’s transform but takes mesh names exclusively from Geometry records. It ignores the connections between them. A renamed Model can pass both checks even when its name differs from the name the town integrator uses to select a texture set.

**Reproduction** — In `hero_canal.fbx`, change only the Model name `hero_canal_brick` to `hero_canal_wrong`, preserving the byte length. Update the table and manifest hashes. The checked Geometry names, bounds, transforms and footprints stay identical.

**Suggested fix** — Resolve each Geometry-to-Model connection and require one matching Mesh Model per table entry. Reject missing, duplicate or disconnected owners.

**Verified by inspection.** Whether Studio exposes the renamed Model as the MeshPart name is an assumption pending import testing.

**P3 · `scripts/check-hero-modern.py:174–190` · Two distinct texture maps can share one asset ID**

The checker compares each channel’s ID with its manifest row and hashes the local PNG. It only checks ID uniqueness for models. Two different PNGs can therefore pass with the same Roblox image ID, leaving the integrator with one image for both channels.

**Reproduction** — Set `heromodern.normal` to the `heromodern.color` ID `130673434901123` and make the same change in the normal map’s manifest row. Keep both PNGs and hashes intact. All current image comparisons still succeed.

**Suggested fix** — Track image IDs against SHA-256 values across all six sets and reject any ID associated with different file contents.

**Verified by inspection.** I found no such mismatch in the supplied new image records.

### Verification

**PASS** — The patch digest matched, reverse application checked cleanly, and HEAD was `d9d67ae` with parent `ecbcbca`. I verified the 18 FBX and 14 new PNG hashes against the manifest, plus the FBX hashes, model IDs and triangle counts against the table. The records total **58,712 triangles** across **32 meshes**. `hero_canal` records 8,700 triangles. All other parts are within 6,000. `feature_list.json:1618` retains `passes: false`. The commit changes no `src` files or player-visible text.

The mesh records include PLATEAU attribution, the dataset URL, a modification notice and license terms. I found no additional missing generator input, hard-coded personal path or contradiction in the new `progress.md` entry.

**NOT RUN** — Python and Blender were unavailable on PATH. I did not run the checkers, mutations or generators, independently decode FBX geometry, or reproduce clearance measurements. Studio MCP, Local Server multiplayer and physical-device tests were also not run.