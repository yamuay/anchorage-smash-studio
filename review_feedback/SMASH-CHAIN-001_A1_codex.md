# SMASH-CHAIN-001 A1 Codex レビュー（93fa9b3）

PC の信頼された起動台本 `scripts/run-codex-review.ps1`（gpt-6.2-sol・reasoning medium・read-only）。判定 **FIX-NEEDED**: P0 0・P1 2・P2 1。全文は PC の `C:\tmp\smash-chain-20261225\codex_A1_result.md`（PC の作業フォルダが別のスレッドの変更中のため、ここには要旨）。

- **P1** `TownGiantService.luau:767` 着地が近くなった時、最終の道すじでぶつからないビルも「手前に落ちる」の分岐（dist <= chainAt）でこわせる。→ **直した**: 分岐をやめ、確定した道すじで当たる時だけ bodyHit する。
- **P1** `TownSmashService.luau:1014` firstInPath がほかの連鎖が予約したビルを外して探すので、手前の予約中のビルを通りぬけて奥のビルをこわせる（SmashCombatService:435 でかべ判定も飛ぶ）。→ **直した**: 予約中のビルも当たりに入れ、3 つ目の戻り値 free で「こわせるか」を返す。こわせない時は子はふつうのかべとして止まり、神さまはそのビルを選ばず前と同じに着地をさがす。
- **P2** `TownSmashService.luau:816` _chainDebug の履歴が ctx（owner の Player）をまるごと持ち、退出した子が残る。→ **直した**: 履歴は { kind・owner の名前・n・left } だけを持つ。
