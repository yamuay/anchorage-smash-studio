321eaca5fe60e5f83fb4b5490522e5fc211a8fbab1f4ad81be3d77800323b27a

## Round 4 findings

| Finding | Status | A5 evidence |
|---|---|---|
| P2 · Roof rays start below the highest floor | **FIXED** | `src/client/TownAir.luau:261–268` computes upper and lower bounds across all loaded parts and casts through the full height. |
| P3 · Removed lighting targets stay cached and can return with gym values | **PARTIAL** | `src/client/TownLook.luau:79–89` now discards restored properties and empty records. The Sky A → B → A reproduction is fixed. Lines 125–129 still check only for additions, so removal without replacement can skip cleanup. |

**Remaining P3 · `src/client/TownLook.luau:125–129`** — Remove the active Sky during a photo-sky phase without inserting a replacement. Keep the phase and five server-controlled values stable. `drifted()` sees no new target, so `setAll()` never runs. The detached Sky stays cached and terrain clouds remain disabled even though `targets()` no longer requests that override. Compare `saved` against the current targets in both directions, including removed properties. **Verified statically.** The timing of Sky removal in production is an assumption.

## New findings

**P3 · `src/client/TownAir.luau:415–425` — Initial scan can register parts that already left town.** The scan yields every 2,000 descendants. While it waits, move a yet-to-be-scanned `Season_` part to another folder in Workspace. `unwatch()` runs, then the stale snapshot registers the part again because it still has a parent. The town listener can no longer observe its removal, and the client can tint it outside the town model. Check `d:IsDescendantOf(town)` before calling `watch()` on snapshot entries. **Verified statically.** Reparenting during the scan is an assumption.

## Verification

- **PASS** — SHA-256 matched. The non-PNG patch passed the reverse check against the working tree. `passes:false` is present. `SkyLight.base()` preserves the five gym assignments. Cosmetic parts disable collision, touch and queries. All 13 new asset records specify `CC0-1.0`.
- **NOT RUN** — PNG content and provenance checks, Rojo build, Studio MCP simulation, Local Server multiplayer and physical-phone tests. Low-end performance and visual comfort remain unverified.

**Verdict — FIX-NEEDED**