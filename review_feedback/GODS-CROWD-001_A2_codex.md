REVIEWED-SHA256: 61523323efe980e089b5838f02a81fdfa8f7e3feb45616be7e1e81665780237d

## A1 findings

| A1 finding | Status | A2 result |
|---|---|---|
| P1 · Unparented overlap probe | FIXED | The bounds query no longer depends on a probe part. Placement count on A2 is unverified. |
| P1 · Crowd-only defeat credit | FIXED | Crowd hits no longer add to `g.hitters`. Wave-clear healing still follows a separate path. |
| P1 · Crowd damage to the first-run foe | FIXED | `g.intro` is excluded from both selection and damage. |
| P2 · Recruitment after windup and through walls | PARTLY | Recruitment adds a wall ray. The callback still uses the current character and skips the impact-time eligibility check. |
| P2 · Damage before allies arrive | PARTLY | New recruits wait on a timer. Damage still uses an estimate that omits their travel to the actual attack formation. |
| P2 · Size transitions and cross-floor damage | PARTLY | `BodySizing` clears the target on the next tick. Target selection still uses a generic height band and has no wall check. |
| P2 · Scattering before colliders are ready | PARTLY | The server waits for `CollideSeconds`. QA-013 still uses a fixed sleep, and collider failure leaves placement waiting indefinitely. |

## Findings

- **P1 · VERIFIED · `src/server/TownGiantService.luau:1663`**  
  Crowd damage goes through solid cover and across roof levels that the foe’s own attack treats as separate. Selection checks horizontal distance and a 30-stud height band, while the foe’s grounded rooftop check can use 12 studs. `crowdHit` does not check reachability either. **Reproduction:** Bring a recruited crowd and a town Mongkol to the opposite side of a solid wall from a foe in range. Watch `CrowdFoe` and `Hp` through the wall. Repeat on adjacent roof levels 13–30 studs apart. **Suggested fix:** Reuse the foe-specific level check and require a clear route for both initial and retained targets. Apply the same gate before damage.

- **P1 · VERIFIED · `docs/SPEC.md:87`, `progress.md:28`**  
  A2 changes FR-2C.57’s reward eligibility to direct-hit-only. The change log attributes that specific decision to Claude and separately records that changing the row is the owner’s decision. **Reproduction:** Compare the reward clause in `git diff b51eb09..b258aee -- docs/SPEC.md` with the A2 progress entry. **Suggested fix:** Obtain and record the owner’s decision for the exact reward rule, then align FR-2C.57 with the canonical specification and implementation.

- **P2 · VERIFIED · `src/server/TownMinisService.luau:268`**  
  A delayed swing can recruit after the player loses town combat eligibility or changes character. The listener receives only the player and technique, then calculates reach from the current body. **Reproduction:** Start a swing beside wild minis and remove the town Mongkol before impact. In a controlled test, replace the character during the same delay. **Suggested fix:** Capture the original character when the swing is accepted, pass it to the recruitment listener, and recheck town combat eligibility and size-transition state at impact.

- **P2 · VERIFIED · `src/server/TownMinisService.luau:233`, `src/server/TownMinisService.luau:372`**  
  Recruitment readiness measures home-to-owner distance, while engagement measures owner-to-foe distance once. Neither measures travel to the client’s actual attack slots. A retained foe can move without resetting the timer, and the first eligible tick applies damage for the full tick interval. **Reproduction:** Settle a large crowd, acquire a moving foe at the edge of range, and compare the first HP drop with the arrival of the outer ranks. Repeat after recruiting during an active fight. **Suggested fix:** Derive readiness from each group’s travel to its attack formation, refresh it when the target moves materially or changes, and apply damage only for elapsed time after arrival.

- **P2 · VERIFIED · `src/server/TownGiantService.luau:606`, `src/server/TownGiantService.luau:1702`**  
  A crowd-only wave clear still triggers a full heal for eligible town players, including idle players with no direct hits. The `g.hitters` fix protects per-foe credit, while wave-clear healing uses a separate eligibility check. **Reproduction:** Have the crowd finish the last wave foe while a damaged player wearing the town Mongkol has landed no hits that wave. Check that player’s HP when the wave clears. **Suggested fix:** Track direct participation for wave-clear healing and preserve the shared wave announcement.

- **P2 · VERIFIED · `src/server/TownMinisService.luau:125`, `src/server/TownMinisService.luau:217`, `qa/regression/QA-013-gods-crowd.md:12`**  
  Placement can accept groups of one through seven, and spacing is checked only within each group. The new bounds query can reject open space inside a mesh’s bounds, while the center sky ray can miss an overhang above the footprint’s edges. The capped scan can publish fewer than 500, and QA’s fixed sleep cannot distinguish slow startup, failed collider generation, and partial placement. **Reproduction:** On a fresh A2 server with unbaked colliders, time scatter through `CrowdTotal` and inspect the count, group sizes, spacing, and clearance near mesh edges. With collider generation disabled, verify that `CrowdTotal` remains unset. **Suggested fix:** Expose a terminal placement status, have QA wait for it with a deadline, enforce group size and spacing during sampling, and check overhead clearance across the footprint. Record A2 startup cost and the final count.

- **P2 · ASSUMPTION · `src/client/TownMinis.luau:139`, `src/client/TownMinis.luau:361`**  
  The phone draw cap limits active models, but the per-kind pools retain each kind’s peak allocation. A following crowd can also run 10 ground rays per rendered frame. The combined memory and frame-time cost on a low-end phone is unmeasured. **Reproduction:** On a physical low-end phone, visit several districts and run with 500 allies. Compare frame-time p95 and retained instance counts before and after release. **Suggested fix:** Cap the total pool and time-budget or reuse ground samples if the trace exceeds the phone budget.

- **P3 · VERIFIED · `review_feedback/GODS-CROWD-001_A1_stderr.log:8`**  
  The patch includes a raw review transcript containing a local workspace path, private place identifiers, and unrelated repository output. It also causes `git diff --check` to fail. **Reproduction:** Run `git diff --check 3a0da9b...b258aee` and inspect the added transcript. **Suggested fix:** Keep the concise A1 findings in the PR and retain the raw transcript in the launcher’s per-attempt output location outside the repository.

Both requested hashes matched. The review covers the pinned commits. The local `origin/main` has since advanced. The diff adds no RemoteEvent, crowd persistence, player damage, chat, external links, monetization, or child tracking. It leaves existing frozen G1/G1b rows, `feature_list.json`, and hooks and guards untouched. Ownership and damage are server-side. Leaving town or having no living root clears the target at the next tick and starts the six-second release timer. `PlayerRemoving` releases immediately.

**Evidence for A2:** `git diff --check` **FAIL** on the committed transcript and **PASS** with the raw logs excluded. Rojo build, Studio MCP Play, Local Server multiplayer, and physical-phone tests were **NOT RUN** in this review. QA-013’s recorded Play results are from earlier commits.

VERDICT: FAIL