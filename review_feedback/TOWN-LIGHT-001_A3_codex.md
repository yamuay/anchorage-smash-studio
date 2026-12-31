157244d9053eb5cc390b11a75990ff12d01543064aeb99c481f89a3930ab3082

## Round 2 findings

| Finding | Status | Evidence |
|---|---|---|
| Partial lighting updates persist | **FIXED** | `src/client/TownLook.luau:116–142` checks all five server-controlled properties and reapplies the preset on drift. |
| Particles survive effects OFF or town exit | **FIXED** | `src/client/TownAir.luau:171–178,329,431–445` disables emission, clears existing particles and disables beams. |
| Partial streaming leaves floating rooftop props | **FIXED** | `src/client/TownAir.luau:115–116,262,314–322` records each actual ray hit, clears the roof when a support leaves and hides props when a support loses collision. |
| Removing a tinted leaf loses its original colour | **FIXED** | `src/client/TownAir.luau:88–104,201` restores the baseline before removing the record, provided the leaf still has the applied tint. |
| Camera loss skips leaf cleanup | **FIXED** | `src/client/TownAir.luau:328–335,431–436` clears active effects and restores lit leaves when the camera or town phase disappears. |
| An empty roof permanently blocks retries | **FIXED** | `src/client/TownAir.luau:74,276–283,302` discards empty builds, schedules a retry and clears the delay when another part arrives. |
| A blast can blur the gym after town exit | **PARTIAL** | `src/client/TownLook.luau:194–197` checks the live camera before starting. Lines 248–258 still put cancellation behind the 0.25-second polling interval. Start a pulse just after a check, then leave town or switch effects off. Up to 0.25 seconds of the 0.35-second pulse can remain visible. Move the active-pulse cancellation check before the polling guard. **Verified statically**, visual impact untested. |

## New findings

### P2 · `src/client/TownAir.luau:74` — A successful early build can leave props inside a streamed-in upper storey

`watch()` clears the retry delay when a building part arrives, but `updateRoofs()` skips any building with a cached roof at line 302. If the initial rays hit a lower slab, adding a higher roof never triggers a rebuild. The original supports can remain present and collidable, so the removal and hiding checks also leave the props in place.

**Reproduction** — Stream in a flat lower slab, let props appear, then stream in a higher slab covering the same footprint with the same `TownId`. Keep both slabs in range. The props stay on the lower slab.

**Suggested fix** — Mark the building dirty when a new potential support arrives. Coalesce arrivals and rebuild dirty roofs within the existing `PER_CHECK` budget.

**Evidence** — Verified by static inspection of `src/client/TownAir.luau:66–75,251–263,299–322`. The streaming order is an assumption.

### P3 · `src/client/TownLook.luau:139` — Late lighting effects can miss the entire current phase

`targets()` skips absent effects. Once `shown` matches the phase, `apply()` checks only the five `Lighting` properties. A Sky, Atmosphere, BloomEffect, SunRaysEffect or Clouds instance that arrives or is replaced later can retain its gym settings until the next phase change or town re-entry.

**Reproduction** — Enter town without a Sky, then add one while keeping the phase and five lighting values stable. The town skybox stays unapplied.

**Suggested fix** — Invalidate the cached targets when relevant children of Lighting or Terrain change. Reapply on the next check and drop removed instances from `saved`.

**Evidence** — Verified by static inspection of `src/client/TownLook.luau:51–72,116–143`. Late arrival or replacement in production is an assumption.

## Verification

The patch hash matched the supplied digest. The reverse check against the working tree at `a2e61fd` **PASS**ed for all text changes. The patch contains binary placeholders for 13 PNGs, so I could not verify their contents against the patch. All 13 manifest entries record `CC0-1.0`. Asset provenance remains unverified.

`feature_list.json` retains `passes:false`. `SkyLight.base()` preserves the five previous server assignments. The new cosmetic parts disable collision, touch and queries.

Rojo build, Studio MCP simulation, Local Server multiplayer and physical-phone tests were **NOT RUN**. Low-end performance and visual comfort remain unverified.

**Verdict — FIX-NEEDED**