# HANDOFF — ANCHORAGE SMASH STUDIO

> 役割分担の正本は Obsidian `要件_設計/40_Roblox_Cursor-Claudeハーネス体制.md`。ここはその**現在地**だけを書く。

## 現在のフェーズ

```yaml
phase: implementation        # requirements → requirements_frozen → implementation → review → playtest
requirements_frozen: true    # G1 2026-11-18 + G1b SMASH 凍結（Obsidian 47 → SPEC FR-2C・§8-SMASH）
last_updated: 2026-11-18T23:10
implementation_track: asset-first
```

### Play 既定（人間の決定 2026-11-18 夜）

| 項目 | 値 | 意味 |
|------|-----|------|
| `WORLD_CLUSTER.ENABLED` | **true** | Cluster ジム（GymLobby・コライダー・FightReady） |
| `WORLD_CLUSTER.LEGACY_LOBBY` | **true** | **旧ロビーも作る**（シャドー・パワーバッグ・入場・従来 HUD ボタン） |
| `WORLD_CLUSTER.SPAWN_IN_CLUSTER` | **true** | **出現はジム入口**（旧ロビー床に出ない） |
| `SMASH.SHOW_READY_HIGHLIGHT` | **true** | FightReady 時の **ゴールド輪郭を残す** |
| `GYM_PLAN.SPAWN_HERE` | **true**（GYM-005・人間が推奨案で進める指示 2026-11-18） | **図面ベースのジムが遊ぶ場所**。出現はリングの南の床・FightReady/モンコン台はそのリング・Cluster 版（z=400）は作らない。旧ロビーは残り、HUD のボタンで行ける。`false` で従来（旧ロビー＋Cluster 版） |

土曜で「旧ロビーだけ」にしたいとき: `ENABLED=false`（従来どおり）または `SPAWN_IN_CLUSTER=false` で旧スポーン。

| ゲート | 状態 | 署名 |
|---|---|---|
| G0 事業合意 | 未確認（36 事業計画の MVP 合意） | 人間 |
| G1 REQUIREMENTS_FROZEN | **承認済**（2026-11-18。`progress.md`「G1 承認記録」・Vault 39 リビジョン 6） | 人間 |
| G1b SMASH 凍結 | **承認済**（2026-11-18。Vault `47_スマブラ型_実装前凍結仕様` リビジョン 2） | 人間 |
| G2 IMPLEMENTATION_READY | **達成**（`ENV_SETUP`・`assets/`・`rojo build`・**Studio MCP 接続**・`studio_id` 記入済） | 人間+Cursor 2026-11-18 |
| G3 REVIEW_PASS | Cursor CL-2 PASS。**MCP Play**で #1〜3・DataStore OFF OK（`docs/PLAYTEST_MCP_2026-11-18.md`）。入場・実機は人間 | Cursor 2026-11-18 |
| G4 PLAYTEST_OK | 未達 | 人間 |

### G1 前倒しの記録

- 2026-11-17: 人間が「土曜（2026-11-21）に子どもたちへ実装成果を見せたい」として、Claude に実装を指示した。
- 通常は G1（SPEC・SAFETY_MATRIX の確定）の後にだけ `src/` を書く。今回は人間の明示の指示として前倒しした。
- 2026-11-18: **G1 正式承認**（人間指示・チャット）。SPEC §8 を MVP 凍結値とする。Vault 39 FR-2A.1 を 9 ステップ定義に追随（リビジョン 6）。
- **G1 の外に残すもの**: Studio Play・rojo build（G2/G3）、保護者看板の法務確定、音声 ID、Creator Dashboard 通報説明、Creator の年齢設定。§8 **#2 CD 0.8 秒は人間凍結済**（2026-11-18）。#1 近接・#6 クリア点・シャドー体感は Play で微調整可（Config のみ）。
- `feature_list.json` の `passes` はすべて `false` のまま。Studio での Play 確認は人間が行う。
- 2026-11-18: 設計が変わった（Obsidian 43「Cluster 体験パリティ設計」）。MVP は SHADOW STUDIO と POWER BAG（SandbagGame.cs パリティ）。SMASH 対戦は Phase 2。`feature_list.json` は 41 の新しい一覧（P1-BAG-001/002・P1-SHADOW-001）に差し替え、実装をやり直した。
- **2026-11-18 G1b**: スマブラ対戦を最優先。凍結正本 `obsidian/…/47_スマブラ型_実装前凍結仕様.md`。Claude は **P1-SMASH-001 から 1 id ずつ**。M1 ではバッグ・シャドー・ロッカーに触れない。受入は **2 Body Play / MCP**。

### 設計の引き継ぎ（人間の決定 2026-11-18 夜）

- **設計も Claude が担当する**。設計図面 `ANCHORAGE-Nagahama_20210803.pdf` を正本に、リアルなジムを素材から作って配置し、そこで遊ぶスマブラの設計・実装・レビュー・ブラッシュアップを進める。
- 設計正本: Vault `アンカレ・スマブラ/要件_設計/` の **52（ジム設計図面起点）・53（引き継ぎ・ジム版スマブラ・ハーネス）**。リポ: `assets/design/gym_plan.json`・`docs/GYM_FLOORPLAN_SPEC.md`。**建築の寸法は図面が正**（Vault 48 の Cluster 版は対戦ルール・UI・ST-B の台帳として有効）。
- バックログ: `GYM-001`（設計データ化）・`GYM-002`（躯体・独立レビュー pass）は完了、`GYM-003`（照明）・`GYM-004`（設備プロップ）は完了（独立レビュー fail→修正済み）、`GYM-005`（配置統合・子どもが喜べる遊び）は実装済みで独立レビュー待ち → `GYM-006` 品質。`P1-SMASH-002`（たたかい）・`003`（試合）・`004`（俯瞰カメラ・結果画面・コーチダミー）は 2026-11-19 の人間の指示で実装済み（独立レビュー・Studio 確認済み・`passes` は人間の Play 確認後）。図面ベースのジムは `Config.GYM_PLAN`（ORIGIN z=800・`SPAWN_HERE` 既定 **true**）。**Rojo のプラグインは Studio で Connect し直す必要がある**（サーバーが一度止まり、私が起動し直したため。`progress.md` GYM-005 参照）。
- **レビューは独立させる**（同じモデルが設計と実装を兼ねるため）: 文脈を渡さない別エージェントがコードと設計ノートだけを読み、`review_feedback/latest.json` に書く。`passes: true` は人間の Play 確認後のみ（変わらず）。

## 編集権限表

| フェーズ | 担当 | 触ってよいもの | 触らないもの |
|---|---|---|---|
| A. 要件定義・設計（**2026-11-18 夜から Claude**。Cursor は任意） | Claude / Cursor Agent | `docs/**`・`harness/**`・`HANDOFF.md`・`feature_list.json`（v0 作成・id 追加のみ）・Obsidian `要件_設計/` | `src/**`・Studio の rbxl・Publish |
| B. 実装 | Claude Code | `src/**`・`default.project.json`・`feature_list.json` の `passes` のみ（人間の Play 確認後）・`progress.md` | Obsidian 本文の無承認改変・`.env`・Audience |
| C. レビュー（**独立エージェント**。Cursor は任意で追加） | 独立サブエージェント / Cursor Agent | `review_feedback/`・`docs/REVIEW_*.md`・仕様の追記提案・`feature_list.json` の id 追加のみ | **`passes: true` を書かない**・`src` の大規模修正（typo 1 行以内のみ例外） |
| D. 承認・公開 | 人間 | Studio・Creator Dashboard・`git commit`/`push` | — |

- AI の同時起動は**最大 2 体**。同じファイルを Cursor と Claude が同時に編集しない。
- 同じ feature id を 2 セッションで並行実装しない。

## 環境

| 項目 | 値 |
|---|---|
| Rojo | **7.7.1**（`C:\Users\aston\tools\rojo\rojo.exe`・`progress.md` 参照） |
| `rojo build` | **PASS**（2026-11-18） |
| Studio MCP の studio_id | **`cdd89aa2-7eaf-4f35-8ec5-d1812d53fa73`**（2026-11-18 夜・再起動ごとに変わる。旧 `96aa49cd-…`） |
| Roblox Place / Universe ID | **placeId: 99163873058291**・**universeId: 10777313547**・表示名 **SMASH STUDIO**（Studio `game.Name`・2026-11-18） |

## Claude の編集範囲（G2 確定）

```text
src/**
assets/**
default.project.json
progress.md（追記）
feature_list.json（passes のみ・人間 Play 後）
docs/ASSET_FIRST_PIPELINE.md（MaterialVariant 表など実装結果の追記可）
```

## 参照する Vault ノート

`obsidian/プロジェクト/アンカレ・マーケティング/ワールド/` 配下。

- **スマブラ実装順**: `アンカレ・スマブラ/要件_設計/49_素材起点_アンカレ・スマブラ実装設計.md`
- **スマブラ凍結**: `アンカレ・スマブラ/要件_設計/47_スマブラ型_実装前凍結仕様.md`

共有（アンカレ・ザ・ワールド）:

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

## 次の一手（2026-11-18 素材起点）

正本: Obsidian `アンカレ・スマブラ/要件_設計/49_素材起点_アンカレ・スマブラ実装設計.md`  
リポ短縮: `docs/ASSET_FIRST_PIPELINE.md`

1. **Claude**: **AST-MAT-001** → **AST-LIT-201** → MESH-101/102 → **AST-STU-201** → **AST-INT-201**
2. プロンプト: `harness/PROMPT_CL_ASSET_ST_A.md`
3. **Claude**: `41` **CL-1** → **P1-SMASH-001**〜004（AST-INT-201 後。G1b 不変）
4. **Cursor**: 各 AST / SMASH 後に **C-2**（七観点 + 49_ 素材観点 A1〜A7）
5. **人間**: Studio Play・G3 承認（SMASH M1 完了には **AST-STU-201** 必須）
6. **Play 既定**（上の表）: Play すると**図面ベースのジムのリングの南**に出る（`GYM_PLAN.SPAWN_HERE=true`）。同じワールドに旧ロビー（シャドー・バッグ・入場）もあり、ボタンで行ける。`WORLD_CLUSTER` の `ENABLED`・`SPAWN_IN_CLUSTER` は `SPAWN_HERE=false` のときだけ効く。
7. **土曜（2026-11-21）**: 旧体験を見せる＝既定のまま（`LEGACY_LOBBY=true`）。旧ロビーだけにしたいとき `ENABLED=false`、ジムだけにしたいとき `LEGACY_LOBBY=false`。
8. **P1-SMASH-001 の人間待ちは推奨案で反映済み**（文言は現状維持・リング 40 studs 超で FightReady OFF・「ロビーへ」は出現場所に合わせる）。残りは凍結 47/48 の正しいモンコン文言の確認と、次 id（P1-MOTION-001 推奨）の選択。詳細は `progress.md` 先頭。

## 撤去（2026-11-19）

- 人間の指示で、旧ロビー・入場・シャドー・パワーバッグを撤去した（`progress.md` 参照）。遊びは図面ベースのジムの「たたかい・試合・コーチ」のみ。ロッカーは残し、入場ガウン・マスクは外した。解禁は試合を 1 回終えると。Cluster 版（`SPAWN_HERE=false` の代替）は残してある。
