bda3bfbd100eb6e941a81bc005481a1592636f04d91d9f21cc7d2d62a7214118

**FIX-NEEDED** — Both checkers still accept malformed inputs. I found no corresponding defect in the supplied assets.

### Round 2 findings

| Finding | Status | Evidence |
|---|---|---|
| P2 · Texture channel swaps | **FIXED** | `scripts/check-hero-modern.py:155–164` now resolves each set and channel to its expected PNG path, then compares the ID and hash. Swapping color and normal fails the ID comparison. |
| P2 · Incorrect per-mesh bounds | **PARTIAL** | `scripts/check-hero-modern.py:120` compares each mesh with decoded FBX vertices. The original `[0,0,0]` example fails, but truncated arrays still pass. See finding 1. |
| P2 · Empty geometry | **FIXED** | `assets/blender/hero_modern_check.py:29–35` rejects empty arrays, invalid indices, incorrect kit triangle totals and empty combined footprints. |
| P3 · Empty neighbor sets reported as zero | **FIXED** | `assets/blender/hero_modern_check.py:23–24,38–39` distinguishes missing data, no retained buildings and measured intersections. `progress.md:14` reports eight measured, four empty and two unavailable, with rounding and the failure threshold. |

All four assessments are verified by inspection. I did not run the Python mutation cases.

### New and remaining findings

1. **P2 · `scripts/check-hero-modern.py:120,124` · Verified by inspection.** Both bounds checks use `zip`, which stops at the shortest input. Set `hero_canal_pave.min_studs` and `max_studs` to `[]` in memory. Both `all()` calls see zero comparisons and pass, leaving the importer without placement coordinates. Require exactly three finite numbers in every mesh and kit bound before comparing all three axes.

2. **P2 · `assets/blender/hero_modern_check.py:33–37` · Verified by inspection.** The checker drops projected triangles of 0.01 m² or less before measuring total overlap. Six adjacent 0.009 m² triangles entirely on a road contribute 0.054 m², enough to fail, yet all six disappear. Keep another large triangle off the road so the footprint stays nonempty. The road check then reports zero. Union all positive-area projections before applying the 0.05 m² threshold. I verified that the station FBX contains 32 small positive-area projections. Whether any hide an actual overlap is unverified.

3. **P3 · `scripts/check-hero-modern.py:147` · Verified by inspection.** The attribution check accepts the word `PLATEAU` alone. Replace a model’s attribution with `PLATEAU` and remove its license. The check still passes. Require a nonempty license and validate the dataset credit, source URL and modification notice against the package’s expected attribution.

### Verification

**PASS** — HEAD is `ecbcbca` except for a transcription error in my earlier update. The patch passed `git apply --reverse --check`. I independently decoded **58,712 triangles** across 18 FBX files. The canal has **8,700**, and the largest other kit has **5,394**. All 18 FBX hashes matched the table and manifest, and all 21 referenced image hashes matched the manifest. The model records contain PLATEAU credit and license information. I found no hard-coded personal path. `feature_list.json:1618` retains `passes:false`. The patch changes no Luau, networking, saves or player-visible text.

**NOT RUN** — Python checkers, generator rebuilds, Studio MCP, Local Server multiplayer and physical-device tests. I could not independently confirm the overlap or rebuild results in `progress.md`, or verify every FBX bound and collider numerically. The external ground tiles and baked intermediates remain documented rebuild exceptions.

**Verdict — FIX-NEEDED**