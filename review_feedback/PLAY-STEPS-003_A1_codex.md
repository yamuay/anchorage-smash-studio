REVIEWED-SHA256: d97d113acadca63ae00332f0fe41e10c9f4db33e11e41679713e0aba93018824

- **P1 must fix — VERIFIED — `scripts/playlog/Code.gs:450–470`**. The receiver can write fewer than five visits and permanently lose a failed write. Three valid long rows can exceed 4,000 characters and trigger an early flush. With 60 recent batch IDs and five maximum-length rows, the serialized state exceeds 8,500 characters. The receiver then saves an empty pending list and marks the batch as seen before the sheet write succeeds. Reproduce by forcing `setValues()` to throw for that batch, then retrying the same ID. The receiver returns `dup` with no pending rows to recover. Store pending rows in bounded chunks, retain them until the sheet write succeeds, and flush only once at least five rows have accumulated.

- **P2 should fix — VERIFIED — `scripts/playlog/Code.gs:511`**. The purge now deletes a ten-column range even on a legacy six-column grid. Reproduce with a steps sheet trimmed to six columns, an expired row, and `STEPS_DETAIL = false`. The range extends beyond the grid, so deletion can fail until a detailed batch expands it. Limit the purge range to the available columns and test retention on both sheet widths.

- **P2 should fix — VERIFIED — `src/server/PlayTrackService.luau:256–274`**. The flow reports a cut before any transition has been lost. With exactly 39 changes, entry 39 becomes `other` followed by the actual state at the same second. With 40 changes, the log drops change 39 even though all 40 fit. Retain the first 40 changes intact. On change 41, replace entries 39 and 40 with the cut marker at change 39’s time and the latest state. Test 39, 40, and 41 changes.

- **P2 should fix — VERIFIED — `scripts/playlog/Code.gs:352–360`**. The receiver accepts contradictory first-destruction data. Submit `s5:0,s10:0,s15:0,s20:0,s30:0,first:999` with `rushEnd:full`, or a positive `s5` with no `first`. Both pass. The `> 999` check cannot fire because the regex already limits the value to three digits. Validate `first` against the first rush duration and cumulative buckets, accounting for the server flooring fractional seconds.

**Checked and found fine**

- The four fields use server-side state, scoring callbacks, and existing marks. I found no added personal data, cross-tab key, client input, RemoteEvent, analytics event name, or player-specific logging. The legacy `last` and `steps` checks still accept arbitrary alphanumeric labels, so the strict vocabulary guarantee applies only to the new columns.
- The new columns reject formulas, spaces, Japanese text, unknown labels, and partial detail rows. Mixed rows receive blank padding, and the receiver adds headers when it first writes detailed rows.
- I traced all `finish()` callers, both `PlayerRemoving` orders, later rounds, and the shutdown hook. The first reason is latched, the stated priority is implemented, and shutdown probing passes `leaving = false`. Actual shutdown callback ordering remains unverified.
- Direct and blast scoring feed cumulative buckets after the triggering destruction. Later buckets retain the final count. Repeated marks increment counts before first-time deduplication. Two-second polling adds bounded local state and sends no new request.
- `STEPS_DETAIL = false` sends six fields. An expanded sheet keeps four blank cells for legacy rows. `STEPS = false` suppresses steps, and Studio sending requires `IN_STUDIO`. The five-row batch cap also applies with detail disabled.
- I found no changes to gameplay scoring, rush duration, guidance, saving, G1/G1b, hooks, or guards. The new feature has `passes: false`.

**Evidence** — Raw diff hash PASS. Receiver and Luau tests, Studio MCP, Local Server multiplayer, and physical-device tests NOT RUN. The repository uses `src/shared/Config.luau`, `docs/SAFETY_MATRIX.md`, and `feature_list.json` for the corresponding files named in the request.

VERDICT: FAIL