a82668d65b3601a65b23deebd64df326f51c40a031b28f789affd72eee446d39

## Round 1 findings

| Finding | Status | A2 evidence |
|---|---|---|
| Partial lighting updates persist | **FIXED** | `src/client/TownLook.luau:130` checks all five world-clock properties, including both ambient colours and exposure. |
| Particles survive effects OFF or town exit | **FIXED** | `src/client/TownAir.luau:169` disables emission and calls `Clear()` once when the emitter was enabled. |
| Partial streaming leaves stale rooftop props | **PARTIAL** | `src/client/TownAir.luau:112` clears the roof when `r.on` leaves. Lines 249–274 allow rays to hit any building part but record only `base` as the support. Removing a different part that actually supported a prop leaves it floating. |
| Removing a tinted leaf loses its original colour | **FIXED** | `src/client/TownAir.luau:86` restores the baseline only if the tint still matches, then removes the `lit` entry. `unwatch()` calls it before deleting the record at line 101. |
| Camera loss skips leaf cleanup | **FIXED** | `src/client/TownAir.luau:313` restores lit leaves without a camera. Lines 416–420 call that cleanup when the camera or town phase disappears. |

## New findings

### P2 · `src/client/TownAir.luau:274` — An empty roof can permanently block retries

`buildRoof()` caches the folder even when every ray misses or fails the surface-normal check. `updateRoofs()` then skips that building because `roofs[id]` exists. Streaming in more parts does not invalidate the empty result.

**Reproduction** — Stream in a collidable building part with no qualifying upward-facing surface under the sampled rays. Let one build finish, then add a flat roof with the same `TownId` while keeping the first part in range. The folder stays empty.

**Suggested fix** — If no props were created, destroy the folder, set `retryAt[id]`, and return before caching. Invalidate the retry delay when a qualifying part arrives.

**Evidence** — Verified by static inspection of lines 235–275 and 293–296. The streaming sequence is an assumption.

### P3 · `src/client/TownLook.luau:184` — A blast can blur the gym after the camera leaves town

`pulse()` checks the last sampled phase. The camera check runs every 0.25 seconds, and `restore()` leaves the active blur tween running. A notice arriving just after the camera moves to the gym can start a fresh 0.35-second blur there. Turning effects off mid-pulse also leaves the tween running.

**Reproduction** — Move the camera from town to the gym immediately after a town check, then deliver the blast notice before the next check. Alternatively, turn light effects off during a pulse.

**Suggested fix** — Check the current camera position before starting a pulse. Cancel the tween, zero the blur size and disable it on town exit or when effects turn off.

**Evidence** — Verified by static inspection of `TownLook.luau:26`, `:100`, `:184` and `:237`. Event timing and perceived discomfort remain unverified.

`feature_list.json` retains `passes:false`. The five gym values in `SkyLight.base()` match the removed server assignments. The new client parts disable collision, touch and queries. The manifest records asset licences. Asset provenance, low-end performance and visual comfort remain unverified.

Rojo build, Studio MCP simulation, Local Server multiplayer and physical-phone tests were all **NOT RUN**.

**Verdict — FIX-NEEDED**