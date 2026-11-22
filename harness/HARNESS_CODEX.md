# HARNESS_CODEX — 独立レビュー

2026-11-22。`AGENTS.md`・`HANDOFF.md`・`docs/AI_TEAM_WORKFLOW.md` が上位ルール。Cursor は実行環境、レビュー担当は Codex。

## 開始

1. `HANDOFF.md`・`docs/SPEC.md`・`docs/SAFETY_MATRIX.md`・対象 feature を読む。`progress.md` の主張（PASS など）は判断の根拠にしない（実装者の自己申告のため。OPS-002）。Claude が `/team-cycle` で起動した場合は、指示文が示す差分とダイジェストだけを対象にし、最初の行にレビューした対象の SHA-256 を書く。
2. `harness/SESSION_HANDOFF_TEMPLATE.md` による対象 ID、承認範囲、base/head SHA、未コミット差分、証拠を確認。過去の `latest.json` を今回の合格根拠にしない。
3. PR があれば実際の PR 差分を読む。ローカルでは `git status --short`、`git diff <base>...<head>`、`git diff`、`git diff --cached` と未追跡ファイルを確認する。base/head は引き継ぎの値に置き換える。対象が曖昧なら判定を保留し、確認できる範囲を記す。
4. 実装者の説明だけで判断せず、周辺コードと呼出元も確認。レビュー中は実装ファイルを編集しない。自身が作った変更は別のレビュー担当へ渡す。

## 観点

- G1/G1b: 180 秒、3 ストック、FFA 2〜4、ソロコーチ、FightReady、結果。旧ロビー等の復活なし。
- サーバー権威、Remote 引数・頻度、試合の状態遷移、退出・再参加、観戦の攻撃/被弾防止。
- DataStore 保存先・例外・再試行、既存データへの影響。保存を伴うテスト条件は `docs/PUBLISH_CHECKLIST.md`。
- カメラ・HUD・タッチ操作、性能、端末と複数人の証拠。静的なライト数の確認を実機性能 PASS にしない。
- 子どもの安全、自由チャット・課金・未承認リンク・個人情報・秘密情報の混入。
- 素材を変える場合は出典・権利・Toolbox スクリプト・見た目と当たりの分離。ジム寸法は Vault 52 と `docs/GYM_FLOORPLAN_SPEC.md`、ST-B はその台帳を照合。
- 計測変更は指標の分母・取得条件・プライバシー、新機能は承認済み仮説と凍結への影響。

## 出力と差戻し

`docs/REVIEW_YYYY-MM-DD_<ID>.md` に、対象 SHA、範囲、重大度、ファイル・行、再現条件、影響、具体的な修正案、検証不足を書く。指摘なしでも未実施テストを明記する。

Codex はファイルを書かない。結果の保存（`review_feedback/` と `latest.json`）は Claude が原文のまま行う（`/team-cycle`）。人間が Codex を起動して手で保存する場合も含め、既存形式の `review_feedback/latest.json` を更新するときは、`schema.json` は **JSON Schema ではなくサンプル**として使う。`git_ref` を実際の SHA にし、作業差分を含む場合は明記する。`blocker / major / minor / nit` を用い、blocking 指摘がある間は `overall: fail`、証拠不足は `pending` または `conditional`。`handoff_to_claude` に対象と再検証を記す。

テストは **PASS / FAIL / NOT RUN**。Rojo build、Studio MCP、Local Server 2〜4 人、スマホ実機を分ける。build は型検査でもゲーム受入でもない。Studio MCP は接続と読み取りだけを行い、Play 実行は Claude / 人間へ引き継ぐ。

`passes:true`、commit、push、PR 公開、merge、PUBLIC は行わない。G4 は人間の受入。レビュー結果だけでゲートを進めない。
