68ec06b563648b052ab9797379af2d8aef053d4af6fa17daa1644e994b887534

## Round 3 findings

| Finding | Status | A4 evidence |
|---|---|---|
| Partial lighting updates persist | **FIXED** | `src/client/TownLook.luau:127–148` checks all five server-controlled values and reapplies the preset on drift. |
| Particles survive effects OFF or town exit | **FIXED** | `src/client/TownAir.luau:174–181,333–341,436–450` disables emission, clears particles and disables beams. |
| Partial streaming leaves floating rooftop props | **FIXED** | `src/client/TownAir.luau:117–124,263–265,318–328` tracks actual ray hits, clears roofs when supports leave and hides props when supports lose collision. |
| Removing a tinted leaf loses its original colour | **FIXED** | `src/client/TownAir.luau:91–107` restores the baseline before dropping the record if the applied tint still matches. |
| Camera loss skips leaf cleanup | **FIXED** | `src/client/TownAir.luau:333–341,434–441` clears active effects and restores leaves when the camera or phase disappears. |
| An empty roof permanently blocks retries | **FIXED** | `src/client/TownAir.luau:74,240–245,280–286,305–310` schedules retries and resets the delay when parts arrive. |
| A blast can blur the gym after town exit | **FIXED** | `src/client/TownLook.luau:255–264` checks the live camera and effects setting every heartbeat before the polling guard. |
| A streamed-in upper storey leaves props inside the building | **PARTIAL** | `src/client/TownAir.luau:74–76,305–310` marks cached roofs dirty and budgets rebuilds. Lines 259–265 still start rays relative to the largest footprint, which can put the origin below the upper storey. |
| Late lighting effects miss the current phase | **PARTIAL** | `src/client/TownLook.luau:79–85,116–125` detects newly seen instances, but retains removed instances in `saved` until town exit. A returning instance can bypass reapplication. |

## New findings

### P2 · `src/client/TownAir.luau:260–263` · Roof rays can start below the highest floor

`solidPart()` chooses the largest collidable, queryable footprint. `buildRoof()` starts each downward ray one base diagonal above that part’s centre. A dirty rebuild can therefore hit the same lower slab again.

**Reproduction.** Start with a 20 × 1 × 20 slab centred at Y=0. After props appear, add an 18 × 1 × 18 slab at Y=40 with the same matching `TownId`. The ray starts near Y=28.3 and travels downward, missing the upper slab.

**Suggested fix.** Compute the highest world-space bound across the building’s loaded parts. Cast from above that bound through the lowest bound, keeping the existing rebuild budget.

**Evidence.** Verified statically at `src/client/TownAir.luau:214–223,259–265`. Production building dimensions and streaming order are assumptions.

### P3 · `src/client/TownLook.luau:79–85` · Removed lighting targets stay cached and can return with gym values

`setAll()` restores obsolete targets but keeps their entries in `saved`. `drifted()` treats membership in `saved` as proof that a target already has its town preset. Repeated replacements also retain references to every previous instance until exit.

**Reproduction.** In town, detach Sky A, insert Sky B and wait one check. A receives its original values. Remove B and reattach A without changing phase or the five lighting values. A remains on its gym skybox because `saved[A]` still exists.

**Suggested fix.** After restoring an instance absent from `all`, remove its `saved` entry. For instances still targeted, discard restored property entries that the current preset no longer controls.

**Evidence.** Verified statically at `src/client/TownLook.luau:76–99,112,121–125,145–148`. Same-instance reinsertion in production is an assumption.

## Verification

- **PASS** — SHA-256 matches the supplied digest. The reverse check against working-tree text at `a2e61fd` passed. `feature_list.json:1602` retains `passes:false`.
- **PASS** — Static inspection confirms `SkyLight.base()` preserves the five previous gym assignments. Cosmetic parts disable collision, touch and queries. All 13 new manifest records specify `CC0-1.0`.
- **NOT RUN** — PNG content and provenance verification, Rojo build, Studio MCP simulation, Local Server multiplayer and physical-phone tests. The patch contains binary placeholders. Low-end performance and visual comfort remain unverified.

**Verdict — FIX-NEEDED**