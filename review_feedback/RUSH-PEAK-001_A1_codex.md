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

## GitHub Codex（e04e682）

- P2 — 縮小の開始時点で、その回のゴングを抑止する（SizeService.change は縮みの始めに BodySizing を立て、BodyScale = 1 は 1 秒後）→ 90d7884 で直した。90d7884 の GitHub Codex は指摘なし

## A2（4800111...e04e682・digest 9f0cb61d…1f7a）: PASS・P2 1

- P2 — src/server/RushService.luau:459 — Returning to 1× after the deadline can suppress a full-round gong. The BodyScale listener checks whether st.endAt exists, but the server can retain an expired deadline until its next 0.5-second check. … Suggested fix: Require os.clock() < st.endAt when setting shrunkRound.

## A3（4800111...90d7884・digest ef8e783b…32d2）: PASS・P2 1

- P2 — src/server/RushService.luau:182, :457–458, :469–470 — A completed rush can lose its gong. Let the deadline pass, then start shrinking before the next server check … Record whether shrinking began before endAt and use that timestamped decision for the gong in both expiry paths. Preserve the existing rushDone logic.
- 直し: 終わりの時の BodySizing は見ない。小さくなり始めた（または 1 倍になった）のが endAt より前の時だけ、その回のゴングを止める
- Codex は 3/10 回。全文は PC の一時フォルダ（result sha256: A1 07c4df36…d7fd・A2 28eef44e…c604・A3 3bea9bee…d3a）。この文書は抜き書き
