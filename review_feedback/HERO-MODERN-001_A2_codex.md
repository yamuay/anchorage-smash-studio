54e283353a65bc9b7c11f36a1e4af4e0a855548b34456ab49bffcaaffb5555fb

**Verdict — FIX-NEEDED.** The supplied assets passed the checks I ran. Both checkers still accept incorrect inputs, and the progress log overstates neighbor coverage.

### Round 1 findings

1. **FIXED · P2 · Verified** — [hero_modern_assets.json:1873](assets/meshes/hero_modern/hero_modern_assets.json:1873). The canal note now names all three meshes, including `hero_canal_pave`. I compared the note with the table and decoded FBX geometry. All three agree. No further fix needed.

2. **FIXED · P2 · Verified by inspection** — [check-hero-modern.py:18](scripts/check-hero-modern.py:18), [lines 91 onward](scripts/check-hero-modern.py:91). The checker now requires the 18 named kits, compares manifest paths in both directions, decodes FBX geometry and checks the material mapping. Removing `hero_station`, assigning it `herogravel`, or changing both declared triangle counts to `1` now reaches a failure condition. No further fix needed for those cases.

3. **FIXED · P2 · Verified by inspection** — [hero_modern_check.py:25](assets/blender/hero_modern_check.py:25). Withholding `hero_canal_pave.json` now adds it to `lost`, increments the failure count and produces a nonzero exit. The checker also lists the four untested kits. No further fix needed for missing files.

4. **FIXED · P2 · Verified by inspection** — [check-hero-modern.py:125](scripts/check-hero-modern.py:125). The checker rotates horizontal extents around the box center and checks height against Blender Z. Setting a city hall box to `yaw=1` and `y=[100,101]` now fails containment. This agrees with [Town13.luau:72](src/server/Town13.luau:72). No further fix needed for that case.

5. **PARTIAL · P3 · Verified** — [progress.md:14](progress.md:14). Line 15 now identifies the external ground tiles, reused inputs and skipped baking stages. The overlap claim still counts 12 kits with neighbor evidence. Exclude `removed_now` buildings as the checker does and only **8** kits have retained neighbors. Report the eight comparisons, four empty neighbor sets and two unavailable sets separately. Qualify `0.00` as rounded output with a 0.05 m² failure threshold.

### New findings

1. **P2 · Verified by inspection** — [check-hero-modern.py:141](scripts/check-hero-modern.py:141). The checker collects all nonempty image IDs into one set, losing their material and channel assignments. Swap `heromodern.color` and `heromodern.normal` at [hero_modern_assets.json:5](assets/meshes/hero_modern/hero_modern_assets.json:5). The same IDs and hashes pass, while the importer receives the wrong maps. Validate each required set and channel against its expected manifest path and ID, including which channels allow `null`.

2. **P2 · Verified by inspection** — [check-hero-modern.py:117](scripts/check-hero-modern.py:117). The checker compares FBX bounds only at kit level. For example, set both bounds of `hero_canal_pave` to `[0,0,0]` while retaining the kit bounds. The ordering check passes despite incorrect placement data. Compare each mesh’s three minima and maxima with its own decoded vertices using the export tolerance.

3. **P2 · Verified by inspection** — [hero_modern_check.py:28](assets/blender/hero_modern_check.py:28). An existing mesh file with `{"v":[],"t":[]}` passes the presence check and contributes no polygons. Supply that content for every mesh of a checked kit and the empty footprint reports zero intersection. Reject empty vertex or triangle arrays, validate indices and triangle counts against the exported geometry, and fail if the combined footprint is empty.

4. **P3 · Verified by inspection** — [hero_modern_check.py:23](assets/blender/hero_modern_check.py:23). An empty neighbor union produces a numeric zero, so the report makes an empty comparison look like measured clearance. Reproduce with `marizon`, `kokusai`, `shipgarden` and `shipgarden_g`. Print the retained-neighbor count and distinguish empty sets from measured results. This also addresses the evidence gap in [progress.md:14](progress.md:14).

### Verification

**PASS** — The hash matches the supplied digest. HEAD is `ecbcbca`, and the patch passed `git apply --reverse --check` against the working tree. Independent FBX decoding confirmed **58,712 triangles** across 18 kits, including **8,700** for the canal and at most **5,394** elsewhere. Per-mesh bounds matched within 0.001 studs. All 18 model hashes and 21 image hashes matched the manifest. The current image assignments matched their filenames. The model records include PLATEAU attribution, source URL and license. I found no hard-coded personal path in the patch. `passes` remains `false`. The patch changes no Luau, networking, saves or player-visible text.

**NOT RUN** — Both Python checkers, generator rebuilds, Studio MCP, Local Server multiplayer and physical-device tests. The mutation examples above are static reproductions. I could not independently confirm the reported overlap measurements or rebuild results.