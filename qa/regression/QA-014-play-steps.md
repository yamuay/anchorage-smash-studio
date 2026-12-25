# QA-014 行動の記録の 1 行に、様子のならび・ラッシュ終了理由・ラッシュの破壊・回数が正しく入る

> 確認の台本。1 項目 1 ファイル。だれが回しても同じ結果になるように書く。

- **もとの作業 ID:** PLAY-STEPS-003
- **確かめること（ゴール）:** 遊んだ回の行動の記録に足す 4 項目（様子のならび・はじめてのラッシュの終わった理由・ラッシュの破壊の累計・技とビルの回数）が、サーバーが見た事どおりに作られ、名前・UserId・国・座標が入らず、`STEPS_DETAIL = false` で前と同じ 6 項目にもどる。遊びの点・ラッシュの秒・案内は変わらない
- **前の準備:** 作業ブランチを Rojo で Studio に入れる。**Play の前に `docs/PUBLISH_CHECKLIST.md` の「保存を伴うプレイテスト」で保存先とアカウントを確かめる**（行動の記録そのものは保存しないが、体験・ランクは保存される）。確かめる間だけ `Config.PLAY_TRACK.IN_STUDIO = true`（Studio に回を作るため。Roblox の解析は Studio の分を受け取らない）。`Config.PLAY_LOG.IN_STUDIO` は **false のまま**（シートへは送らない）。終わったら `PLAY_TRACK.IN_STUDIO` を false にもどす（コミットしない）
- **道具:** AI（Studio MCP の 1 人 Play と、サーバーでの `execute_luau`）。クラウドの機械の確かめは `python scripts/test-playsteps.py`・`python scripts/test-playlog.py`・`node scripts/playlog/test-steps.js scripts/playlog/Code.gs`

## 手順

1. 機械の確かめ: 上の 3 つのテストを回す（すべて all ok／FAIL なし）
2. `STEPS_DETAIL = false` で Play → サーバーで `require(ServerScriptService.Server.PlayTrackService)._peek(player)` が nil（何も集めていない）。`PlayLogService._steps()` の行が増えていない（Studio では送らない）
3. `STEPS_DETAIL = true` で Play（`PLAY_LOG.IN_STUDIO = false` のまま）→ 1 分遊んでも `PlayLogService._steps()` が空（Studio 既定では送らない）
4. はじめての体験（光る輪のビル 5 こ）→ 13 倍で街 → 1 倍、の順に動き、`_peek(player).flow` を見る
5. 体験のあと、ビルをこわしてラッシュを始め、30 秒こわし続ける → `_peek(player)` の rushEnd が `full`、rushHits が 5・10・15・20・30 秒で へらずに増え、rushFirst が入る
6. 新しい入室（Play を止めて始め直す）でラッシュを始め、とちゅうで「小さく」（Q）で 1 倍にもどる → rushEnd が `shrink`。`_peek` の 2 つ目の戻り値（その回の印のならび）に rushDone が無い（rushDone は今までどおり時間いっぱいの時だけ）
7. 新しい入室でラッシュを始め、ラッシュの最中に `_peek(player, true)` → rushEnd が `quit`（出て行った時の決め方）
8. `_peek(player)` の中身と、Studio の出力ログに、名前・UserId・表示名・国・座標が無い
9. ラッシュの点（「○点！」）・ラッシュの秒（1 回目 30 秒）・はじめての案内の文が、main の版と同じ

## 合格の条件

- 1: 3 つのテストが all ok
- 2: `_peek` が nil。3: 1 分のあいだ `_steps()` の行も束も 0
- 4: flow が `gym:…,try:…,town13:…,town1:…` のように、変わった時だけ増える（同じ様子が続く間に同じ英字が続けて並ばない）。40 こをこえない
- 5: rushEnd = full・rushHits の 5 つの数がへらない・rushFirst が 30 以下
- 6: rushEnd = shrink・rushDone の印なし
- 7: rushEnd = quit
- 8: 名前・UserId・国・座標の文字が無い
- 9: 点・秒・文が前と同じ。エラー（赤い字）0

## AI では確かめられないこと（NOT RUN として残す）

- シートへの実際の書きこみ（オーナーが Apps Script の新しい版を公開してから。公開したゲームのサーバーからだけ書かれる）
- 2 人以上（街の 1 対 1 で終わる pair・同時のラッシュ）・スマホ実機

## 記録

| 日付 | 版／SHA | 結果（PASS / FAIL / NOT RUN） | 証拠 | 回した役 |
|---|---|---|---|---|
| 2026-12-25 | claude/play-steps-003 | 手順 1 PASS（クラウド）・2〜9 NOT RUN（PC の Studio 待ち） | test-playsteps 14・test-playlog 102・test-steps 30 項目 ok | Claude（クラウド） |
| 2026-12-25 | 1e19b80（Codex A3 PASS は faa8b49） | 手順 1 PASS（PC・一部）・2〜9 NOT RUN | test-steps.js 39 項目 ok・表のそろい 4 項目 ok・test-playsteps.luau 15 項目 ok（7fb53a0・Studio の Edit で実行）。Studio はべつのスレッドの Rojo（34872・sync-chain の写し）につながっていて、配信元を切りかえる手順（その Rojo を止める）が auto mode で止められたので、Play はしていない | Claude（PC） |
