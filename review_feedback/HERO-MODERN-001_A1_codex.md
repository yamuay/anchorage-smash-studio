6dca98c9fba36144c53abbc95806512df8eecdca22ca64dd1f73213b89a4de4d

**P2 · Verified — [hero_modern_assets.json:1873](assets/meshes/hero_modern/hero_modern_assets.json:1873)**  
The canal handover note says to destroy two MeshParts together. The table, manifest and FBX contain three. A consumer following the note would leave `hero_canal_pave` behind. Reproduce by comparing the note with `hero_canal.meshes` and the three FBX polygon arrays, which contain 4,267, 4,152 and 281 triangles. Update the note to include all three and have the town importer enumerate `meshes`.

**P2 · Verified by inspection — [check-hero-modern.py:40](scripts/check-hero-modern.py:40)**  
The checker takes the expected inventory from the table itself. It also trusts the declared triangle count and accepts any existing texture set. Reproduce in memory by removing `hero_station` from `kits`, changing its set to `herogravel`, or changing its triangle count to `1` in both the table and manifest. Each mutation independently escapes detection. Require the exact 18 kits, compare against the manifest in both directions, and derive mesh names, bounds and triangle counts from the FBX. Validate texture assignments against the generator’s material mapping.

**P2 · Verified by inspection — [hero_modern_check.py:23](assets/blender/hero_modern_check.py:23)**  
The footprint checker silently skips missing mesh files and accepts any remaining geometry. Reproduce by withholding `hero_canal_pave.json` while keeping the main and brick meshes. The missing surface contributes no overlap and triggers no missing-file error. Require every mesh listed for each checked kit before calculating intersections. Report the four kits outside the checker’s 14-kit list separately.

**P2 · Verified by inspection — [check-hero-modern.py:65](scripts/check-hero-modern.py:65)**  
Any nonzero `yaw` disables all collider containment checks, including height. Reproduce by setting a city hall box’s `yaw` to `1` and `y` to `[100,101]`. The interval is ordered, so the checker accepts a collider far above the roof. Always check height and test the rotated horizontal corners using Town13’s center-based rotation.

**P3 · Verified — [progress.md:14](progress.md:14)**  
The log claims a repository-only rebuild, but the ground generator requires four external `geo_*_*.json` tiles. Reproduce by following [hero_ground_layout.py:9](assets/blender/hero_ground_layout.py:9) with only the supplied design directory. Document which stages reused `grounds.json` and baked images, and which ran from source. The checker’s `OK` also permits up to 0.5 m² of overlap per comparison. Record the measured values or qualify the zero-overlap claim.

**PASS** — The patch hash matches, HEAD is `ecbcbca`, `passes` is false, and the patch changes no Luau or player-visible text. Independent FBX decoding confirmed 18 matching hashes and 58,712 triangles, including 8,700 for the canal. I found no hard-coded personal path or missing PLATEAU credit in the new model records.

**NOT RUN** — Both Python checkers and the generator rebuild. Python was unavailable on PATH. The mutation reproductions above are static findings. Studio MCP, Local Server multiplayer and physical-device tests were also not run.

**Verdict — FIX-NEEDED**