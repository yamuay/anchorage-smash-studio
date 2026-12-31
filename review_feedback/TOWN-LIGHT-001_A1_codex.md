70d3c330ac3814f48805168f7c1ae22eb8bf70d04ed08704cb0ad7cc2ad0e43d

The hash matches the author’s record. My tool returned different code for the same working-tree files across reads. I used the immutable patch to resolve those discrepancies. The full working-tree comparison remained unverified.

### P2 · [TownLook.luau:121](src/client/TownLook.luau:121) — Partial lighting updates can persist in town

`drifted()` checks only `ClockTime` and `Brightness`. A later write to `Ambient`, `OutdoorAmbient`, or `ExposureCompensation` alone leaves the camera showing a mix of gym and town values until the phase changes or the camera re-enters town.

**Reproduction** — Stay in town at night. After the preset settles, reapply only the gym’s `OutdoorAmbient` on the client. Wait through several 0.25-second checks. The incorrect value persists.

**Suggested fix** — Compare all five properties owned by the world clock against the active preset, using appropriate numeric and colour tolerances. Reapply on any mismatch.

**Evidence** — Verified by static inspection. Whether server replication delivers the writes separately is an assumption.

### P2 · [TownAir.luau:152](src/client/TownAir.luau:152) — Particles remain visible after light effects are turned off

`hideFx()` disables emission but leaves existing particles alive for up to eight seconds. They can also remain visible when the camera leaves town.

**Reproduction** — Let particles accumulate in town, then turn light effects off while keeping the camera still. Existing particles continue drifting and fading.

**Suggested fix** — Call `motes:Clear()` when transitioning from enabled to disabled, including on town exit. Avoid repeating it every 0.1 seconds while effects are off.

**Evidence** — Verified by static inspection of `hideFx()` and the configured 5–8 second lifetime. Visual timing was not measured.

### P2 · [TownAir.luau:98](src/client/TownAir.luau:98) — A partially streamed building can permanently lose its rooftop props

Removing the supporting part clears the roof only when the building’s entire part list becomes empty. If another part remains, line 290 hides the folder but retains the old support reference. The cached roof then blocks construction on a replacement support.

**Reproduction** — Build a roof on part A while part B shares its `TownId`. Remove A, leave B in range, then add a replacement A with the same ID. The cached roof still points to the removed instance.

**Suggested fix** — Invalidate the roof when `unwatch()` removes `roofs[id].on`, even if other parts remain. Let the existing build budget select a new support.

**Evidence** — Verified by static inspection for the stated removal sequence. Partial streaming of these buildings was not verified in Studio.

### P3 · [TownAir.luau:89](src/client/TownAir.luau:89) — Removing a tinted leaf loses its original colour

`unwatch()` discards the leaf’s baseline without restoring its colour. If the same instance returns, `watch()` records the tint as its new baseline. Repeated removal and reinsertion can compound the tint.

**Reproduction** — Face the sun until a nearby leaf is tinted. Reparent it out of town and back, then turn away. Compare its colour with the original.

**Suggested fix** — Before removing the record, restore `base` if the current colour still equals `rec.set`. Remove the part from `lit` at the same time.

**Evidence** — Verified by static inspection for same-instance reparenting. Whether streaming reuses the instance is an assumption.

### P3 · [TownAir.luau:401](src/client/TownAir.luau:401) — Losing the camera skips leaf cleanup

When `CurrentCamera` is nil, the inactive branch clears `active` and skips `updateLeaves(nil, camera)`. If the camera returns in the gym, subsequent checks skip cleanup because `active` is already false. Tinted leaves and their `lit` entries persist.

**Reproduction** — While leaves are tinted, let one air update observe a nil camera, then restore the camera in the gym. Inspect the previously tinted parts.

**Suggested fix** — Extract a camera-independent leaf restoration function and call it unconditionally when deactivating town effects.

**Evidence** — Verified by static inspection. A camera gap lasting through an update is an assumption.

The patch keeps `passes:false`. The five `SkyLight.base()` values match the removed server assignments. I found no added collision, touch, or query participation on the client-created parts. The manifest includes licence records, but asset provenance was not independently verified.

Rojo build, Studio MCP simulation, Local Server multiplayer, and physical-phone testing were all **NOT RUN**. Low-end performance and visual comfort remain unverified.

**Verdict — FIX-NEEDED**