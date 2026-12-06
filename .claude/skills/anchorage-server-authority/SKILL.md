---
name: anchorage-server-authority
description: Server-authority, RemoteEvent trust and DataStore safety rules for this Roblox/Luau game. Use when editing src/server, src/shared/Remotes.luau, PlayerData, combat, match, FightReady or anything a client sends to the server.
---

# Server authority and data safety (ANCHORAGE SMASH STUDIO)

The server owns all game truth: hits, damage/knockback, stocks, match phase, results, unlocks, saved data. The client only sends **intent** (`src/shared/Remotes.luau` header, `docs/DESIGN.md` §3).

## RemoteEvents
Current client -> server remotes (all created by the server in `ReplicatedStorage.SmashRemotes`):

| Remote | Args | Server must check |
|---|---|---|
| `RequestAction` | `action: string` | type is string, value in an allow-list |
| `SetLoadout` | `categoryId, colorId: string` | both strings, exist in `LoadoutTypes`, unlocked for this player |
| `ToggleFightReady` | `intent: "toggle" \| "sync"` | value in set; player near the ring per server position; phase allows it |
| `CombatAttack` | `technique`, `gestureId?` | technique in `C.COOLDOWN` keys; per-player cooldown on server; attacker alive, in match, not a spectator. Combos (P2-COMBO-001) are decided by the server only, from the gestures it accepted (`ComboBook`, server-only); never accept a combo id from the client |
| `ShowMove` | `id: string` | id in the show-move allow-list, or a combo id the player has already landed (`PlayerData.hasCombo`); unknown and not-yet-landed ids are dropped the same silent way; outside a match only. District calls (TOWN-004) are decided by the server only: the district comes from the character position (`TownDistricts`, server-only table of rectangles, moves and call text); never accept a district id or a "call happened" flag from the client |
| `AnchorP` | `intent: "buy"`, `key: string` | ANCHOR-P-001: intent is "buy", key is a string ≤ 60 that names a priced color in `LoadoutTypes` (`priceOf`); per-player 1 s limit and one buy at a time; balance, price and "not owned yet" are decided inside the same `UpdateAsync` write (`PlayerData.buy` → `AnchorPLedger.apply`), never from the client. Points are added only by server events with ids (`PlayerData.addAp`) |

Rules for any new or changed remote:
1. Treat every argument as hostile: check `typeof`, length, allowed values, NaN/inf for numbers. Reject silently (optionally `warn` once), never error the server.
2. Never accept positions, hit targets, damage, scores, results or timestamps from the client. Compute them on the server from server state.
3. Rate-limit per player on the server (see `lastAttack` in `SmashCombatService.luau`). Client-side cooldowns are cosmetic only.
4. Check the player's state (phase, alive, spectator, character exists) before acting.
5. Server -> client remotes (`CombatEvent`, `Motion`, `SmashState`, `ProfileSync`, `Ui`) send only what the client needs to show; nothing private about other players.
6. Clean up per-player tables on `PlayerRemoving`.
7. Add the new remote to `NAMES` with an arg comment, and to the table above.

## DataStore (`src/server/PlayerData.luau`)
- Save only loadout, progress (clears) and flags. Nothing else; never personal data. Key is `"u_" .. UserId`.
- Keep `version` in the profile and migrate old versions on load; never drop unknown fields silently.
- If load failed, do not save over the player's data (`canSave`). Wrap every call in `pcall`, retry with backoff, and keep the game playable without saving.
- Prefer `UpdateAsync` for changes that read-modify-write; respect request budgets; save on leave and `BindToClose`.
- **Studio writes to the production DataStore.** `save` runs on leave and on Play stop even without a match. Before any Play that can save, follow `docs/PUBLISH_CHECKLIST.md` "保存を伴うプレイテスト" (test account / isolated store); otherwise stay in Edit mode and record NOT RUN.
- Renaming `STORE_NAME` resets everyone's data: owner approval only.

## Before you finish
Run `rojo build`, then list in the report each remote/DataStore path you touched and how it is validated. This is a Claude pre-check; the Codex review still covers server authority and RemoteEvent trust (CLAUDE.md step 5).
