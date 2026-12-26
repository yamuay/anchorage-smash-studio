REVIEWED-SHA256: ef871a7beb194ca835037f34acac4b762f67b4ef10192e62d36aae91e5ce0c3b

**P3 nit · [Config.luau](/C:/Users/aston/cursor/anchorage-smash-studio/src/shared/Config.luau:2570) · VERIFIED**  
The comment says the first matching reason in `STEPS_RUSH_END` wins, but the list puts `shrink` ahead of `pair`, `noBody`, `unequip` and `leaveTown`. To reproduce, trace a player who is both paired and back at normal scale. `whyOut()` correctly returns `pair`, while the comment predicts `shrink`. Reorder the list to match the approved priority or describe it as an allowlist and point to `whyOut()` for precedence.

**Checks**

- **PASS** — Both raw diff hashes matched. The Apps Script mock tests passed against the files at `faa8b49`.
- **PASS** — The server excludes hits after 30 seconds from both `first` and cumulative counts. The receiver requires `first` exactly when `s30` is positive and rejects `first` above 30. The triggering destruction is excluded, and later buckets retain the final count for short rushes.
- **PASS** — The detailed-row `last` and `steps` allowlists match `stateOf()` and all 22 `PLAY_TRACK.ACTS` keys. The Python check compares the state list with Config. I checked `stateOf()` separately. Legacy six-field rows retain their broader validation.
- **PASS** — Checked formula rejection, field lengths, mixed rows, header expansion, five-row shuffling, 8,000-character property chunks for ASCII data and 180-day deletion. I found no new personal data, shared row identifier or client-supplied field.
- **PASS** — Traced `finish()` callers, first-round guards, both `PlayerRemoving` handler orders and the shutdown probe. The first recorded reason wins. Shutdown passes `leaving = false` and does not itself assign `quit`.
- **PASS** — Flow storage stops at 40 entries with one cut marker and the latest state. Sampling adds no network send. Detail-off sends six fields, steps-off suppresses steps, and Studio sending remains gated. The five-row batch cap also applies with detail off.
- **PASS** — No scoring, rush-duration, saving, RemoteEvent, analytics-name, G1/G1b or guard changes found. `passes` remains `false`.
- **NOT RUN** — Python and Luau tests, live Apps Script, Studio MCP, Local Server multi-client and physical-device tests. Handler ordering and shutdown were reviewed statically.

VERDICT: PASS