# HARNESS_CLAUDE — Claude Code 用（実装）

正本: Obsidian `40_Roblox_Cursor-Claudeハーネス体制`・`49_素材起点_アンカレ・スマブラ実装設計`（アンカレ・スマブラ）。現行の役割と制約は `AGENTS.md`・`CLAUDE.md`・`HANDOFF.md`・`docs/AI_TEAM_WORKFLOW.md`。素材用プロンプトは対象 AST-* の指示があるときだけ使い、完了済み作業を再開しない。

## 設計の統合と実装（2026-11-22 OPS-002 で改訂。旧: 2026-11-18 夜「設計も担当する」）

- 設計の正本は Vault `アンカレ・スマブラ/要件_設計/` の 52・53（設計図面起点のジムと、ジム版スマブラ・ハーネス体制）。**設計の変更はノートのリビジョンを上げて `progress.md` に残す**。凍結値（G1/G1b）を変えるときだけ人間の承認を取る。
- Vault は `アンカレ・スマブラ/要件_設計/` の追記・改訂を Claude が行ってよい。**他のワールドのノート（アンカレ・ザ・ワールド等）は改変しない**。
- 実装後は **Codex のレビュー**を通す（`/team-cycle`・`scripts/run-codex-review.ps1`）。Codex には差分と仕様だけを渡し、設計の下書きや Claude の考え・`progress.md` の主張は渡さない（`harness/SESSION_HANDOFF_TEMPLATE.md` は人間が Codex を起動するときの受け渡し用）。独立性の限界は 3 つ: 同じモデルが設計の下書きもしうる・指示文は Claude が書く・ディスク上の下書きは読める。Claude 自身の点検を独立レビューと呼ばない。観点は `harness/HARNESS_CODEX.md`。`feature_list.json` の `passes` は書かない（人間が G4 後）。
- 図面の個人情報（設計者・店舗の住所・電話・メール・捺印）は転記しない。店のロゴ・商標のテクスチャは使わない。

## 始める前に

1. `HANDOFF.md` を読み、`phase` が実装できる状態か確かめる。**`requirements_frozen: true`（G1）でなければ `src/` を書かない。**
   人間が作成・選択した feature ブランチであることを `git branch --show-current` で確認し、`git status --short` で他の作業を把握する。main では実装しない。環境確認は `docs/ENV_SETUP.md`。
2. `progress.md`・`feature_list.json`・`docs/SPEC.md`・`docs/DESIGN.md`・`review_feedback/latest.json`（前回の差戻し）を読む。
3. **今回の feature id を 1 つ宣言する。1 セッション = 1 id。** 他の id に手を伸ばさない。
4. 編集範囲をチャットで宣言し直す: `src/**`・`assets/**`・`default.project.json`（素材 id のとき）。
5. `rojo serve` が動いていて、人間が Studio を Connect していること。Studio MCP を使うなら `list_roblox_studios` で `studio_id` を固定する。
   まず利用可能なツールを確認し、上記ツールがない場合は対応する読み取りツールで対象を確認する。ツール未提供なら接続と Play は NOT RUN。保存を伴う Play 前は `docs/PUBLISH_CHECKLIST.md` の保存先・テストアカウント条件を満たす。

## 編集してよいもの

- `src/**`（`client` / `server` / `shared`）・`default.project.json`
- `progress.md`（完了時に追記）
- `feature_list.json` の `passes` だけ。**`true` にするのは、人間が Studio で Play 確認した後だけ。Claude 単独では `true` にしない。**

## 触らないもの

Obsidian 本文（無承認の改変）・`.env`・Studio の rbxl / rbxlx・`docs/SPEC.md`（凍結後。変更は人間に提案する）・Audience / Publish・merge・`main`/`master` への push・force push・rebase・reset・tag（feature ブランチでの commit・push・PR の作成は 2026-11-22 の表 D 改訂で Claude も可）。

## 守る規約

| 規約 | 理由 |
|---|---|
| ゲームロジックの真実は **server**。スコア・勝敗はサーバー集計、client は表示と入力だけ | チート耐性 |
| `shared` に型・定数 | 責務分離 |
| `HttpService` を使わない（MVP） | 小 5 安全・審査 |
| TextChat は無効または定型文のみ。自由テキストを扱うコードを書かない | 憲章 |
| 画面文言はひらがな中心・小 5 までの漢字。**道場**は使わない（**スタジオ**） | RFP |
| 課金・Robux・外部 URL ボタン・損失で引き留める仕掛けを作らない | 憲章 |
| 本名・学校・SNS ID を扱う DataStore を作らない | 個人情報 |
| API キー・Webhook・秘密を Luau に書かない | 漏えい |
| 他社 IP・人気ワールドの模倣をしない。音・素材はライセンスのあるものだけ | 権利 |
| Loadout は見た目だけ。能力値・スコア・勝率を変えない | Pay-to-win 禁止（FR-5） |

## 終わるとき

- `progress.md` に **id・変更ファイル・人間が Play で見る 5 項目**を追記する。
- Studio 確認手順を 5 行で出力する。
- `harness/SESSION_HANDOFF_TEMPLATE.md` を使って Codex への受け渡しを作る。build・Studio MCP・Local Server・スマホ実機を PASS / FAIL / NOT RUN で分け、証拠と未検証項目を書く。人間の PR 用書式は `.github/pull_request_template.md`。
- 差戻し（CL-2）のときは `review_feedback/latest.json` の blocker / major だけを直し、解消の根拠を `progress.md` に書く。`passes` は触らない。
