REVIEWED-SHA256: e72a13d842b6f623d99a730e3dda7bd2a6ab641dcfee55721f45c7b50e22e19e

| A5 finding | A6 status | Result |
|---|---|---|
| Reward and wave-heal approval | NOT FIXED | FR-2C.57 still records the owner decision as pending. |
| Oversized placement probe | FIXED | The overlap column is now 2,000 studs tall and covers the mini’s body height. |
| Recruitment after attack entitlement expires | NOT FIXED | Impact still skips the existing server-side attack eligibility check. |
| Arrival timing during fights and target changes | NOT FIXED | New batches still use a cached foe position and retain their old deadline on a switch. |
| First-run protection window | NOT FIXED | The intro foe is excluded, but the owner’s crowd can attack other foes during the intro window. |
| Collider timeout and startup measurement | PARTLY | QA now waits long enough and records startup time. It still lacks a dedicated missing-collider case. |
| Phone ground-ray and rendering cost | NOT FIXED | The seven-model phone pool cap remains. The client still permits ten ground rays per frame, and physical-device performance remains unverified. |

### Findings

- **P1 · `docs/SPEC.md:87` · VERIFIED.** The owner’s decision on direct-hit defeat credit and crowd-assisted wave healing is still pending. **Reproduction** Read the approval note in FR-2C.57. **Suggested fix** Record the owner’s decision on both clauses and reconcile the row with the canonical specification before merge.

- **P2 · `src/server/TownMinisService.luau:367` · VERIFIED.** A normal swing can recruit after the player loses their sole server-side attack entitlement during windup. The callback checks the original body, health, town positions and `BodySizing`. The combat path also checks whether the player is still eligible to attack. **Reproduction** Accept a swing beside wild minis, then remove the player’s sole entitlement before impact while keeping the same living body in town. **Suggested fix** Reuse the server’s attack eligibility check at recruitment impact so either valid entitlement still qualifies.

- **P2 · `src/server/TownMinisService.luau:325`, `src/server/TownMinisService.luau:415` · VERIFIED.** New recruits estimate travel using a foe position that can lag by up to 120 studs. Switching foes leaves pending batch deadlines tied to the previous target, and the new engagement timer starts from the owner even if allies are still near the old foe. Damage can start while allies are visibly charging. **Reproduction** Recruit while a retained foe moves roughly 100 studs farther away. Then repeat with two foes on opposite sides of the owner and have the first become untargetable during the charge. Compare the first HP drop with arrival. **Suggested fix** Refresh the destination and recalculate travel from each batch’s estimated position to the current attack formation when the target moves materially or changes.

- **P2 · `src/server/TownMinisService.luau:469`, `src/server/TownGiantService.luau:1507` · VERIFIED.** Clearing `GiantTry` lets the player’s crowd resume attacking resident gods during the first-foe handoff and protection window. **Reproduction** Give a first-run player allies, put a resident god in range, and watch `CrowdFoe` and the resident’s HP as `GiantTry` clears. **Suggested fix** Gate crowd selection and damage on the existing server-side intro protection window.

- **P2 · `src/client/TownMinis.luau:374` · ASSUMPTION.** The combined cost of ground queries, model updates and rendering remains unmeasured on a low-end phone. **Reproduction** On a physical Galaxy A06, compare frame-time p95 with zero and 500 allies while crossing several districts, then inspect retained models after release. **Suggested fix** Profile against QA-013’s 33 ms budget and reduce ground sampling if it contributes to a miss.

- **P3 · `src/server/TownGiantService.luau:1737` · VERIFIED.** Crowd hits assign a target directly, bypassing the foe’s eight-second `gaveUp` cooldown. A foe that just abandoned a blocked route can immediately resume the same chase. **Reproduction** Put a 13× crowd owner beyond a low obstacle that blocks the foe’s route while leaving the crowd’s chest-to-center ray clear. Observe target assignment after the foe gives up. **Suggested fix** Use the existing target-acquisition checks when a crowd hit provokes a foe.

- **P3 · `src/server/TownMinisService.luau:168` · VERIFIED.** The probe fixes the near-ground gap, but above 2,001 studs only the center ray checks clearance. **Reproduction** Put a collidable plate 2,100 studs above a flat candidate, overlapping the footprint edge and missing the center ray. **Suggested fix** Add a second adjoining overlap probe within the engine size limit if the full 2,600-stud column is required.

- **P3 · `qa/regression/QA-013-gods-crowd.md:12`, `src/server/TownMinisService.luau:561` · VERIFIED.** The 700-second window can now catch `failedColliders`, but both prescribed runs use places expected to produce colliders. `CrowdStartSeconds` starts when the feature task starts, which excludes earlier server initialization. **Reproduction** Run the two normal cases, then run with collider generation disabled and compare a Play-to-terminal stopwatch with the published attributes. **Suggested fix** Add a deliberate missing-collider case that checks for `failedColliders` and zero placements. Record wall time from Play alongside the feature’s startup and scatter timers.

Ownership, targeting, HP and reward credit remain server-side. Crowd damage adds no direct-hit credit. `PlayerRemoving` releases immediately. Leaving town or losing the living root clears the target on the next tick and starts the six-second release timer. Observed `BodySizing` suppresses recruitment and clears the target. The diff adds no player damage, RemoteEvent, crowd persistence, child tracking, monetization or external links. Existing G1/G1b values, `feature_list.json` and hooks and guards are outside the diff. The merged head preserves main’s navigation configuration and the seven feature runtime files match `817a304`.

**Evidence.** Both hashes and both `git diff --check` runs **PASS**. The implementer reported `done`, 500 placements, 0.6 s scatter time, 5.6 s feature startup and no feature errors in solo Studio Play on `817a304` with baked colliders. Rojo build, independent Studio MCP Play, generated-collider placement, Local Server multiplayer and physical-phone tests were **NOT RUN** in this review.

VERDICT: FAIL