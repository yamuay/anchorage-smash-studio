c389d9475699839f410736044645de0b3383cb8eeaebde799f9706179a41f092

**FIX-NEEDED.** All three round 3 findings are fixed. I found one defect in the hand-over table and three ways the checkers can accept malformed inputs.

### Round 3 findings

| Finding | Status | Evidence |
|---|---|---|
| P2 · Truncated mesh and kit bounds | **FIXED** | `scripts/check-hero-modern.py:122` requires exactly three finite numbers for each bound. The previous `[]` reproduction fails before comparison. |
| P2 · Small projected triangles omitted | **FIXED** | `assets/blender/hero_modern_check.py:33` retains projections above 0.000001 m². All six 0.009 m² triangles from round 3 now contribute to the union. |
| P3 · Incomplete PLATEAU credit and license | **FIXED** | `scripts/check-hero-modern.py:22–23,152` compares both full strings. I verified that all 18 manifest records match, including the dataset URL and modification notice. |

### New findings

1. **P2 · `assets/meshes/hero_modern/hero_modern_assets.json:4760` · Verified data defect, assumed consumer impact.** The first `remove` entry includes a Japanese explanation inside the identifier. An exact lookup for `lm_cityhall_g` returns no match, so a future importer using the list directly would leave the hedge in place despite `progress.md:13`. Reproduce by testing whether `remove` contains the exact string `lm_cityhall_g`. Store the bare ID and move the explanation to a separate note. Validate all three removal IDs.

2. **P2 · `assets/blender/hero_modern_check.py:29–35` · Verified by inspection.** The overlap checker calculates bounds from every vertex but builds the footprint from indexed triangles. In memory, replace every triangle in a single-mesh kit with copies of one nonvertical triangle clear of roads and neighbors. Keep the vertex array and triangle count intact. The original bounds still pass, and the union contains only one triangle. Require the referenced vertices to reproduce the bounds and compare the triangle geometry with the shipped FBX before reporting overlap results.

3. **P2 · `scripts/check-hero-modern.py:131–146` · Verified by inspection.** An empty collider list bypasses every collision check. Set `hero_cityhall.colliders` to `[]` in memory. Its three boxes disappear, yet the manifest’s `separate` collision entry still passes. Require colliders for kits that need them and explicitly allow the intentional empty list for `hero_canal_g` documented by `assets/blender/hero_modern_low.py:381`.

4. **P3 · `scripts/check-hero-modern.py:78` · Verified by inspection.** The FBX parser overwrites geometries with duplicate names. Insert a second geometry with the same name before the original and refresh the table and manifest hashes. The original overwrites the duplicate, hiding its triangles from the budget check. Reject duplicate names before assigning to `out` and count every geometry record.

### Verification

**PASS** — HEAD was `ecbcbca3f9373a84f2099cf62f39fcf63a95c99c`. The patch passed `git apply --reverse --check`. I independently decoded all 18 FBX polygon-index arrays and confirmed **58,712 triangles**, including **8,700** for the canal and at most **5,394** for every other kit. All 18 FBX hashes, model IDs and triangle totals matched the table and manifest. The texture hash comparison reported no mismatches. `feature_list.json:1618` retains `passes:false`. The patch changes no Luau, networking, saves or player-visible text.

The generator and `Town13.luau:75–82` agree on box and cylinder field conventions. I found no hard-coded personal path or additional required external generation input in the reviewed scripts. I found no repository evidence contradicting the reported rebuild or overlap measurements.

**NOT RUN** — Python was unavailable on PATH. I did not execute the checkers, mutation cases, Blender rebuilds, Studio MCP, Local Server multiplayer or physical-device tests. Per-mesh bounds, rotated collider containment and the overlap measurements remain independently unverified.

**Verdict — FIX-NEEDED**