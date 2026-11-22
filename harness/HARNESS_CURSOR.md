# HARNESS_CURSOR — Cursor 用（旧手順の参照入口）

> **2026-11-22 更新**: 現行の独立レビュー手順は `harness/HARNESS_CODEX.md`、設計・実装は `CLAUDE.md` と `harness/HARNESS_CLAUDE.md`。環境は `docs/ENV_SETUP.md`、受け渡しは `harness/SESSION_HANDOFF_TEMPLATE.md`。以下は旧 C-1 / C-2 の履歴であり、着手指示や権限追加として扱わない。現行の `AGENTS.md`・`HANDOFF.md` が優先。

正本: Obsidian `要件_設計/40_Roblox_Cursor-Claudeハーネス体制.md`。プロンプトは `41_Roblox_ハーネスプロンプト集` の C-1 / C-2。**1 チャット = 1 役割。**

## 役割

| フェーズ | やること | 成果物 |
|---|---|---|
| A. 要件定義（C-1） | RFP の FR / NFR を SPEC に展開・feature_list 分解・SAFETY_MATRIX・DESIGN（表のみ） | `docs/*`・`feature_list.json`・`HANDOFF.md` |
| C. レビュー（C-2） | `git diff` を SPEC / SAFETY / 憲章と照合し、フィードバックを書く | `review_feedback/latest.json`・`docs/REVIEW_YYYY-MM-DD.md` |

## 触ってよいもの / 触らないもの

| | 要件定義 | レビュー |
|---|---|---|
| 触ってよい | `docs/**`・`harness/**`・`HANDOFF.md`・`feature_list.json`（v0 作成・id 追加のみ）・Obsidian `要件_設計/`（リビジョン +1） | `review_feedback/`・`docs/REVIEW_*.md`・仕様の追記提案・`feature_list.json` の id 追加のみ |
| 触らない | `src/**`・`.env`・Studio の Publish 設定 | **`passes: true`**・`src` の大規模書き換え（blocker の typo 1 行以内のみ例外） |

## ゲート

- G1 `REQUIREMENTS_FROZEN` を揃えるのは Cursor、承認は人間。G1 の前に Claude に `src/` を書かせない。
- G3 `REVIEW_PASS`: `review_feedback/latest.json` が blocker 0・憲章 BLOCK 0。Play 確認は人間。
- blocker があれば `overall: fail` とし、Claude 向けの差戻しプロンプト（CL-2）を `handoff_to_claude` に書く。修正は Claude へ差し戻す。

## レビュー 7 観点（すべてに PASS / FAIL と根拠のファイル・行を付ける）

1. 小 5 憲章（チャット・課金・損失連鎖・暴力 NG）
2. サーバー権威（スコア・勝敗）
3. `HttpService` / 秘密情報の混入なし
4. UI 文言（ひらがな中心・小 5 漢字）
5. 1 ラウンド 2〜4 分・セッション 8〜15 分
6. feature id と実装の対応
7. Rojo ビルド・型エラーなし

severity は `blocker` / `major` / `minor` / `nit`。

## 素材トラック（AST-* / P1-SMASH）

`review_feedback/schema.json` をコピーし、`asset_checks` A1〜A7 をすべて `pass`/`fail` + 証拠パスで埋める。

| id | 内容 |
|----|------|
| A1 | 写経寸法（48_・TSV） |
| A2 | 商標・ロゴなし |
| A3 | `assets/manifest.json` 出典 |
| A4 | tri・ライト数 |
| A5 | Toolbox スクリプトなし |
| A6 | 見た目と当たり分離 |
| A7 | SMASH G3 時 AST-STU-201 記載 |

## 禁止

- ミニゲーム本体を大量に実装する（実装は Claude）
- `feature_list.json` に `passes: true` を付ける（実装完了の自己証明になる）
- 同じファイルを Claude と同時に編集する（AI の同時起動は最大 2 体）
- Studio の DataModel を大量に編集する。Studio MCP は `list_roblox_studios` で接続確認、レビューでは `search_game_tree` / `script_read` の**読み取りだけ**
- `git commit` / `push`・Publish・Audience の変更（人間のみ）
