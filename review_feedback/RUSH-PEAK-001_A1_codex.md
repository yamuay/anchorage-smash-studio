# RUSH-PEAK-001 A1 Codex レビュー（2026-12-25）

- 対象: `git diff 4800111...ccafb1f`（digest b53cddf1…5449 一致）
- 道具: `scripts/run-codex-review.ps1`（gpt-6.2-sol・reasoning medium・read-only）。PC の結果ファイル sha256 07c4df36…d7fd（PC の一時フォルダ）。Codex 1/10 回
- 判定: **FAIL**（P1 1・P2 1）

## 原文

- P1 — src/server/RushService.luau:66, :203, :366 — A return to 1× can still trigger the gong. Both expiry paths use inPlay(player, false) to decide whether the round ran its full time. At BodyScale == 1, that check returns true while BodySizing == true. The scale-change listener at line 450 clears banked points and the first goal but leaves the round active. Reproduction: Return to 1× just before expiry while still in town with street combat active. Keep BodySizing true through the first expiry check, either the periodic step() or a late add(). The server sends full = true and the HUD plays bell. Suggested fix: Record a confirmed early return to 1× on the server for that round and suppress full on both expiry paths. Preserve the existing timing and scoring behavior during size transitions.
- P2 — src/client/RushHud.luau:62, :187 — The widened rush card can overlap the mission panel. place() checks the original width W when deciding whether to move below the panel. Stars add 78 points to wantW. Reproduction: With MissionBottom set and SmashTimer visible, position the panel's left edge between the original and widened card's right edges at the current scale. The card remains beside the panel and extends into it. Suggested fix: Compute the screen-clamped width before the collision check and use that width when stars are visible.
- ほかの観点（指摘なし）: 3 こ目は cheer だけ・bell は end の full だけ・BLAST やみんなでの送り直しで星はふえない・点の二重なし・ほかの子へは送らない・PEAK OFF で前と同じ

## 直し

- P1: その回の間に 1 倍にもどり始めたら（BodyScale ≦ 1）、その回の `full` をゴング用には付けない（`s.shrunkRound`）。点・秒・行動の記録 rushDone は前と同じ
- P2: 星を出している間は、画面に合わせたあとの広がった札のはばでミッションのパネルとの重なりを見る（星が無い時は前と同じ W）
