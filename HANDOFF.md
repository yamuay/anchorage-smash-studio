# HANDOFF — ANCHORAGE SMASH STUDIO

> 役割分担の正本は Obsidian `要件_設計/40_Roblox_Cursor-Claudeハーネス体制.md`。ここはその**現在地**だけを書く。

## 現在のフェーズ

```yaml
phase: implementation        # requirements → requirements_frozen → implementation → review → playtest
requirements_frozen: true    # 2026-11-17 人間（プロデューサー）の指示で前倒し。下の「G1 前倒しの記録」を読むこと
last_updated: 2026-11-17
```

| ゲート | 状態 | 署名 |
|---|---|---|
| G0 事業合意 | 未確認（36 事業計画の MVP 合意） | 人間 |
| G1 REQUIREMENTS_FROZEN | **前倒し**（人間の指示。SPEC の「要確認」は実装の仮決めで埋めた。SPEC §8 に一覧） | 人間（口頭の指示）。Cursor の確認は未 |
| G2 IMPLEMENTATION_READY | 未達（`rojo serve` + Studio Connect 未確認） | 人間 |
| G3 REVIEW_PASS | 未達（Cursor のレビュー待ち） | Cursor がレポート、人間が Play 確認 |
| G4 PLAYTEST_OK | 未達 | 人間 |

### G1 前倒しの記録

- 2026-11-17: 人間が「土曜（2026-11-21）に子どもたちへ実装成果を見せたい」として、Claude に実装を指示した。
- 通常は G1（SPEC・SAFETY_MATRIX の確定）の後にだけ `src/` を書く。今回は人間の明示の指示として前倒しした。
- 前倒しのため、**SPEC・SAFETY_MATRIX の人の判定は未了**。Cursor はレビューで SPEC §8（仮決め一覧）と SAFETY_MATRIX を実装と突き合わせ、直すべき点を `review_feedback/latest.json` に書く。
- `feature_list.json` の `passes` はすべて `false` のまま。Studio での Play 確認は人間が行う。

## 編集権限表

| フェーズ | 担当 | 触ってよいもの | 触らないもの |
|---|---|---|---|
| A. 要件定義 | Cursor Agent | `docs/**`・`harness/**`・`HANDOFF.md`・`feature_list.json`（v0 作成・id 追加のみ）・Obsidian `要件_設計/` | `src/**`・Studio の rbxl・Publish |
| B. 実装 | Claude Code | `src/**`・`default.project.json`・`feature_list.json` の `passes` のみ（人間の Play 確認後）・`progress.md` | Obsidian 本文の無承認改変・`.env`・Audience |
| C. レビュー | Cursor Agent | `review_feedback/`・`docs/REVIEW_*.md`・仕様の追記提案・`feature_list.json` の id 追加のみ | **`passes: true` を書かない**・`src` の大規模修正（typo 1 行以内のみ例外） |
| D. 承認・公開 | 人間 | Studio・Creator Dashboard・`git commit`/`push` | — |

- AI の同時起動は**最大 2 体**。同じファイルを Cursor と Claude が同時に編集しない。
- 同じ feature id を 2 セッションで並行実装しない。

## 環境

| 項目 | 値 |
|---|---|
| Rojo | 7.x（`rokit.toml` で固定。最初は 7.7.1・`rokit install` で入るか未確認） |
| `rojo init` | 未実行。`default.project.json` は同等の最小構成を手書きした（`rojo serve` で動作確認が要る） |
| Studio MCP の studio_id | **未設定**（`list_roblox_studios` で確認して書く） |
| Roblox Place / Universe ID | **未設定**（人間が Creator Dashboard で確認して書く） |

## Claude の編集範囲（G2 で確定して書く）

```text
未確定。G1・G2 の後、ここに「編集してよいパス」を書く。
既定: src/** と default.project.json のみ（このリポジトリのルートからの相対）。
```

## 参照する Vault ノート

`obsidian/プロジェクト/アンカレ・マーケティング/ワールド/アンカレ・ザ・ワールド/要件_設計/` 配下。

- `36_Roblox小5向け事業計画`
- `37_ClaudeでRoblox実装ワークフロー`
- `38_Roblox開発用語集`
- `39_Roblox_アンカレッジ_キック体験_RFP`（FR / NFR の元）
- `40_Roblox_Cursor-Claudeハーネス体制`（役割・ゲートの元）
- `41_Roblox_ハーネスプロンプト集`（C-0／C-1／C-2／CL-1／CL-2）
- 調査メモ `2026-11/2026-11-17_Roblox開発環境構築`（§6.6 Studio MCP）

openclaw（隣のリポジトリ `../openclaw/`）側の制約: `docs/game/小5スマホ体制/KIDS_GAME_CHARTER.md`・`SAFETY_MATRIX.md`・`RELEASE_CHECKLIST.md`。

## 正本の置き場

- 企画・要件: Obsidian が先。凍結（G1）後は `docs/SPEC.md` へ凍結版をコピーし、以後の変更は Obsidian のリビジョンを上げてから突き合わせる。
- 実装の真実: このリポジトリ（Git）。
- Obsidian と `docs/SPEC.md` の二重正本を曖昧にしない。食い違ったら人間に確認する。

## 次の一手

1. Cursor で C-1（要件定義）: `docs/SPEC.md` を完成させ、ミニゲーム 1 本目（KICK FLOW 型か POWER BAG 型）を冒頭で 1 つに決める。
2. `SAFETY_MATRIX.md` を憲章と突き合わせ、人間が判定を書く。
3. G1 を人間が承認 → `requirements_frozen: true` にする。
