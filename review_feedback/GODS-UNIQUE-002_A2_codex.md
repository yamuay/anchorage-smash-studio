# GODS-UNIQUE-002 Codex A2 レビュー（PR #447）

- 対象: `4a2d114...9909921`（A1 の P2 2 件の直し）。全体の範囲は `origin/main...9909921`
- 起動: `scripts/run-codex-review.ps1 -FeatureId GODS-UNIQUE-002 -Attempt 2`（gpt-6.2-sol・reasoning medium・read-only・ephemeral）
- 日時: 2026-12-26 14:58 JST
- 結果ファイルの sha256: 0b57c48d4db19604617f8e34b9a1225c1c6cf2229f239cd5480898621032e238

## 判定: PASS（コードを読んだだけのレビュー）

### A1 の指摘

- **P2-1 直っている。** 名簿 OFF のときは、`origin/main` と同じ順で先に `wanderSpots` を作り、そのあとで種類をひく。種類の一覧と並び方も前と同じ。`src/server/TownMinisService.luau:290,442–444`
- **P2-2 直っている。** 自分の仲間は 36 体を近い順に選ぶ対象から外し、仲間全員の種類の見本をたのむ。仲間が 37 体以上でも、クライアントがどの仲間を形で見せても見本がとどく。`src/server/TownMinisService.luau:315–340`

### 新しい指摘: P0〜P3 なし

- 重さ: 仲間は 1 人最大 500 体。2 秒ごとに子 1 人あたり最大 500 体を見て、だれの仲間でもない近くの神さまを近い順に並べる。たのむ種類は全員の分をまとめて重なりを消すので、`wantLooks` の呼び出しはサーバー全体で 1 回に最大 1 回・最大 116 種。`wantedLooks` は kit の最大 106 種までで、5 秒より古いものは次の回で消える。見本そのものは今の設定で最大 120 秒ほど残るので、たくさんの種類を仲間にしたときの端末の重さはまだ測っていない。`src/server/TownGodsService.luau:1502–1558`、`src/shared/Config.luau:1432,1689,1715`
- ほかの子の仲間の見本は、その子の体がある間、その子の分としてたのまれ、みんなで使う `TownGodLooks` に入る。
- 名簿 OFF のときは、たのむループがすぐ終わる。
- サーバーの権限と子どもの安全で、新しい問題はない。

## NOT RUN

Studio MCP（今回は Studio を使わない指示）・2 人以上の Local Server・実機。判定はコードを読んだ範囲だけ。
