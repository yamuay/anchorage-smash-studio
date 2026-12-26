# GODS-UNIQUE-002 Codex A1 レビュー（PR #447）

- 対象: `origin/main`（2a79d59）...`39aea81`
- 起動: `scripts/run-codex-review.ps1 -FeatureId GODS-UNIQUE-002 -Attempt 1`（gpt-6.2-sol・reasoning medium・read-only・ephemeral）
- 日時: 2026-12-26 14:54 JST
- 結果ファイルの sha256: 75189acdf3bcacffb11052f8609738421018f5f1cca652cad625cfafefaf953f
- 見てもらった所: wantLooks のサーバーの守りと重さ・見本の後かたづけ・名簿 OFF で前と同じか・require の順番・そのほかの回帰と子どもの安全

## 判定: FAIL（P0・P1 なし、P2 2 件、P3 なし）

### P2-1 名簿 OFF でも、歩く先と種類が前と変わる

`src/server/TownMinisService.luau:438–439`（前は `origin/main:363`）

前は `wanderSpots` が乱数を使ってから種類をひいていた。今は `pick` を先にひくので、同じ種で OFF にもどしても、歩く先と種類にわり当てる乱数が変わる。候補の採否で回数が変われば、後のむれの置き場所もずれる。

直し方（Codex の案）: `local spots = wanderSpots(spot, rng, door)` を `pick` の前に置き、`addMini` に `spots` をわたす。ON のときも同じ順で抽選を残せる。

### P2-2 仲間が多いと、画面で形を出す神さまの見本がとどかないことがある

`src/server/TownMinisService.luau:316–330`、`src/client/TownMinis.luau:333–363`

サーバーは自分の仲間を全員きょり 0 として並べ、ほかの子の仲間はのぞく。クライアントは持ち主までのきょりと仲間の並び番号で順位を決める。仲間が 36 体をこえると、サーバーが選ぶ先頭 36 体の種類と、PC が形で出す種類がずれる。その神さまの大きい神さまが遠く、ほかのたのみもなければ、立ち止まっていても一部が光の玉のままになる。

直し方（Codex の案）: サーバーでも近くのほかの子の仲間を候補に入れ、クライアントと同じ、決まった並び番号ときょりの式で順位を決める。

### そのほかの確認（指摘なし）

- サーバーの守り・重さ: id を直接わたす RemoteEvent はない。`KIT_DEFS` にある id だけ受け付け、`wantedLooks` は最大 106 種。2 秒ごとに子 1 人あたり最大 500 体を見てソートする。人数が多いときの時間は測っていない。
- 見本の後かたづけ: 最後のたのみから 5 秒で対象から外れ、大きい神さまからも要らなければ `far` が 2 ずつふえ、`KEEP = 120` でこわす。またたのまれると `far` は 0 にもどる。短い往復での作ってこわすのくり返しや、表のふえすぎはない。
- 初期化・OFF・安全: `KIT_DEFS` はモジュールを読むときに作られ、`Main` は `TownGodsService` を先に初期化する。循環 require はない。OFF のときは前の 10 体を使い、`wantLooksLoop` はすぐ終わる。子どもの安全の追加指摘なし。

## 1 人 Play の確認（Claude・2026-12-26 14:30〜14:50 JST・39aea81）

Rojo 34873 の写し（C:/tmp/sync-godstag-6a8b548）を origin/main とちがい 0 にしてから #447 の 2 ファイルを重ね、1 人 Play を 1 回。終わったあと写しを main にもどし、ちがい 0・Studio の Edit も main のコードにもどったことを確かめた。place は保存していない。

| 項目 | 結果 |
| --- | --- |
| CrowdState / 置き終わるまで | PASS（done・5.9 秒・500 体） |
| `Workspace.TownMinis` の K の種類 | PASS（116 種・1 柱 4〜5 体） |
| `ReplicatedStorage.TownGodLooks` の見本の数 | 始め 106 → 動いた後 107〜109 |
| 子のまわりで形で出る 36 体 | PASS（36 体すべてちがう神さま。ガンガー・シーター・ヴァラーハ・オモイカネなど新しい体をふくむ） |
| `_give(player, 50)`（Play 中の Script から本物のモジュールで） | PASS（仲間 50 体・49 種類・画面に「仲間 50体」） |
| クライアントの p95（仲間 50 体のとき） | PC 19.1 ms・Galaxy A06 横 18.1 ms・iPhone 16 横 19.0 ms |
| エラー / warn | TownMinisService・TownGodsService の warn やエラーなし（出たのは ContentId の読みこみ失敗のログと、私の調べ用コマンドの 1 回のエラーだけ） |
| 写真 | C:/tmp/gods_export/minis_1.jpg（まわりの小さい神さま）・minis_2.jpg（仲間 50 体） |

NOT RUN: 2〜4 人の Local Server・実機（スマホ）・人数が多いときのサーバーの重さ。
