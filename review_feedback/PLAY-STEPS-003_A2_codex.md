REVIEWED-SHA256: 631ee6922c8097b40e3aae2e39d10bfd75e250cb58f7211ed07ea3619c8b2566

- **P2 should fix · VERIFIED · `scripts/playlog/Code.gs:346,364–378`** — The receiver still accepts a first destruction after the first rush has ended. With `FIRST_SECONDS = 30`, submit an otherwise valid row with `rushEnd:"full"` and `rush:"s5:0,s10:0,s15:0,s20:0,s30:0,first:30"`. The receiver accepts it, and `scripts/playlog/test-steps.js` explicitly expects acceptance. The server checks `now >= s.endAt` before scoring, so a first hit at or after 30 seconds is impossible for this round. Use the configured first-round duration as an exclusive upper bound and reject `first >= 30` under the current configuration. Keep the existing equality handling for intermediate buckets, where a hit exactly on the boundary counts.

- **P2 should fix · VERIFIED · `scripts/playlog/Code.gs:396–402`** — Detailed rows still allow name-like strings in the original columns. Submit an otherwise valid ten-field row with `last:"Ryota123"` and `steps:"Ryota123:5"`. Both values pass the generic alphanumeric checks and reach the sheet. The new `flow` allowlist blocks the same string. Apply the server’s state and action allowlists to `last` and `steps` on detailed rows, preserving legacy six-field compatibility. Add a test that puts the name in a stored field. The current extra-key test only checks discarded properties.

**Checked and found fine**

- Both raw diff hashes matched the supplied values. The round-two diff hashed to `c047c6ef5946a52d7c83b888aaaea571dd611250e45614ef152a9e70bb5456c2`.
- The receiver now splits long ASCII state into 8,000-character properties, reloads pending rows, waits for five fresh rows before shuffling, and bounds purge width to the available columns. Mixed six- and ten-field writes pad correctly. The new fields reject formulas, whitespace, Japanese text and unknown labels.
- Flow retains all 40 entries before cutting on transition 41. Subsequent changes update the final slot. The two-second sampler sends no requests and keeps bounded per-player state.
- Both normal `finish()` paths, both removal-handler orders, later rounds and the shutdown hook preserve the first recorded reason. The scoring and blast paths exclude the triggering destruction. Attack and building counts increment before first-mark deduplication.
- The sender rebuilds the row from server values. I found no added personal identifiers, cross-tab key, client input, RemoteEvent, analytics event name, gameplay change, player-facing text, G1/G1b change or guard bypass. `passes` remains `false`.
- `STEPS_DETAIL = false` sends six fields. A six-column sheet stays six columns until detailed rows arrive. An already expanded sheet retains its headers and writes four blank cells for legacy rows. `STEPS = false` and the Studio gate suppress step sends.

**NOT RUN** — Automated suites, live Apps Script, Studio MCP, Local Server multi-client and physical-device tests. Findings are based on static code-path review.

VERDICT: PASS