# HANDOFF — ANCHORAGE SMASH STUDIO

> 役割分担の正本は Obsidian `要件_設計/40_Roblox_Cursor-Claudeハーネス体制.md`。ここはその**現在地**だけを書く。

## 作業環境の入口（2026-11-22）

- 新体制の運用: `docs/AI_TEAM_WORKFLOW.md`。環境診断・起動手順: `docs/ENV_SETUP.md`。
- Claude は `CLAUDE.md`・`harness/HARNESS_CLAUDE.md`、Codex は `harness/HARNESS_CODEX.md`。受け渡し: `harness/SESSION_HANDOFF_TEMPLATE.md`。
- 11/22 の実装・Studio 検証の最新記録は `progress.md`、公開前の状態は `docs/PUBLISH_CHECKLIST.md`。下記 11/19 の記録と `review_feedback/latest.json` は、後続差分の独立レビュー済みを意味しない。
- 本環境整備は PUBLIC の権限・凍結仕様・G4 を変更しない。**表 D は 2026-11-22 にオーナーの指示で改訂**（Claude が feature ブランチで commit・push・PR の作成まで行う。merge・main・G4・PUBLIC は人間）。
- **役割改訂 OPS-002（人間の決定 2026-11-22、`docs/proposals/ROLE_REVISION_2026-11-22.md`）**: 企画の批評は Grok（伏せた要約のみ）、実現性と設計の下書き・独立レビューは Codex（読み取り専用）、統合・実装・修正・Studio と Blender の作業は Claude、承認は人間。自動化はまずレビューの段階だけ（`/team-cycle <ID>`）。表 D・凍結仕様・G4 は変えない。Obsidian 40 の役割表への反映はオーナーが行う。

## 現在のフェーズ

```yaml
phase: implementation        # requirements → requirements_frozen → implementation → review → playtest
requirements_frozen: true    # G1 2026-11-18 + G1b SMASH 凍結（Obsidian 47 → SPEC FR-2C・§8-SMASH）
last_updated: 2026-11-19T17:00
implementation_track: asset-first
```

### Play 既定（人間の決定。2026-11-19 の撤去後の現状・コードの真実は `Config.luau` と `Main.server.luau`）

| 項目 | 値 | 意味 |
|------|-----|------|
| `GYM_PLAN.ENABLED` | **true** | 図面ベースのジム（GymShell・GymProps・GymLights・GymArena）を ORIGIN z=800 に置く |
| `GYM_PLAN.SPAWN_HERE` | **true** | **図面ベースのジムが遊ぶ場所**。出現はリングの南の床・FightReady／モンコン台／ふっとび判定の基準はそのリング。`false` にすると Cluster 版（`WORLD_CLUSTER`・z=400）が遊ぶ場所になる（代替として残してある） |
| `WORLD_CLUSTER.ENABLED` | true（`SPAWN_HERE=true` のときは Cluster 版を**作らない**） | `SPAWN_HERE=false` のときだけ効く代替。ジム設計の台帳（Vault 48）として座標を残している |
| `SMASH.SHOW_READY_HIGHLIGHT` | **true** | FightReady 時のゴールド輪郭を残す（人間の決定） |
| `LEGACY_LOBBY`・`SPAWN_IN_CLUSTER` | **撤去 2026-11-19**（Config から削除済み） | 旧ロビー（シャドー・パワーバッグ・入場・従来 HUD ボタン）ごと撤去。**戻さない**（人間の決定） |
| `SMASH.COMBAT.KB_SCALE` | 1.6 | 遊び心地の調整用（凍結外）。**人間の Play 結果が出るまで数値を変えない**。REACH も同様 |
| 公開 | **PRIVATE** | 年齢レーティング・PUBLIC は Creator Hub／人間（Claude は PUBLIC にしない） |

現在の遊び: Play → 図面ジムのリングの南に出る → リング脇の緑ボタンでモンコン（FightReady）→ 2 人以上で 180 秒の試合（FFA 2〜4・ストック 3）／1 人なら 3 秒でコーチと練習 → 結果の画面 → 装備の解禁（試合を 1 回終えると）。下のボタンは「ロッカー」「あそびかた」「とうほう」。観戦席（ストック 0 の人）は歩けて、攻撃・被弾はなし。

| ゲート | 状態 | 署名 |
|---|---|---|
| G0 事業合意 | 未確認（36 事業計画の MVP 合意） | 人間 |
| G1 REQUIREMENTS_FROZEN | **承認済**（2026-11-18。`progress.md`「G1 承認記録」・Vault 39 リビジョン 6） | 人間 |
| G1b SMASH 凍結 | **承認済**（2026-11-18。Vault `47_スマブラ型_実装前凍結仕様` リビジョン 2） | 人間 |
| G2 IMPLEMENTATION_READY | **達成**（`ENV_SETUP`・`assets/`・`rojo build`・**Studio MCP 接続**・`studio_id` 記入済） | 人間+Cursor 2026-11-18 |
| G3 REVIEW_PASS | 2026-11-18 の MCP Play は旧ロビー時点（`docs/PLAYTEST_MCP_2026-11-18.md`・歴史）。**2026-11-19 の現状**は独立レビュー（`docs/REVIEW_2026-11-19_P1-SMASH-002-004.md`）＋ Studio MCP ソロ Play。**2 人以上の Local Server 試合・スマホ実機は人間** | Claude 2026-11-19 |
| G4 PLAYTEST_OK | **版ごとの受け入れに置きかえ**（**2026-12-22 改訂**・オーナーがカードで「版ごとの受け入れに変える」: 受け入れは公開する版ごと。`docs/harness/STUDIO_ORG.md` 5 章）。公開する版ごとに、確認の台本の全数が FAIL 0 で、オーナーが公開したことを受け入れとする。記録は `docs/PLACE_VERSIONS.md` | 人間（公開）＋ QA 班（確認） |

### G1 前倒しの記録

- 2026-11-17: 人間が「土曜（2026-11-21）に子どもたちへ実装成果を見せたい」として、Claude に実装を指示した。
- 通常は G1（SPEC・SAFETY_MATRIX の確定）の後にだけ `src/` を書く。今回は人間の明示の指示として前倒しした。
- 2026-11-18: **G1 正式承認**（人間指示・チャット）。SPEC §8 を MVP 凍結値とする。Vault 39 FR-2A.1 を 9 ステップ定義に追随（リビジョン 6）。
- **G1 の外に残すもの**: Studio Play・rojo build（G2/G3）、保護者看板の法務確定、音声 ID、Creator Dashboard 通報説明、Creator の年齢設定。§8 **#2 CD 0.8 秒は人間凍結済**（2026-11-18）。#1 近接・#6 クリア点・シャドー体感は Play で微調整可（Config のみ）。
- `feature_list.json` の `passes` はすべて `false` のまま。Studio での Play 確認は人間が行う。**2026-12-22 から、公開の関門は `passes` ではなく版ごとの受け入れ**（G4 の行）。`passes` は機能ごとに人が遊んで確かめた印として残し、Claude は今までどおり書かない。
- 2026-11-18（歴史・**2026-11-19 に撤去**）: Obsidian 43 の MVP は SHADOW STUDIO と POWER BAG だったが、G1b でスマブラ対戦が最優先になり、2026-11-19 に旧ロビーごと撤去した。今の MVP は**ジム単体のスマブラ**（`docs/SPEC.md` 冒頭）。
- **2026-11-18 G1b**: スマブラ対戦を最優先。凍結正本 `obsidian/…/47_スマブラ型_実装前凍結仕様.md`。Claude は **P1-SMASH-001 から 1 id ずつ**。受入は **2 Body Play / MCP**（2 人 Local Server）。

### 設計の引き継ぎ（人間の決定 2026-11-18 夜）

- **設計の下書きは Codex、企画の批評は Grok、統合と実装は Claude が担当する**（人間の決定 2026-11-22、`docs/proposals/ROLE_REVISION_2026-11-22.md`。2026-11-18 夜の「設計も Claude」を置き換える）。設計図面 `ANCHORAGE-Nagahama_20210803.pdf` を正本とすることは変えない。図面を正本に、リアルなジムを素材から作って配置し、そこで遊ぶスマブラの設計・実装・レビュー・ブラッシュアップを進める。
- 設計正本: Vault `アンカレ・スマブラ/要件_設計/` の **52（ジム設計図面起点）・53（引き継ぎ・ジム版スマブラ・ハーネス）**。リポ: `assets/design/gym_plan.json`・`docs/GYM_FLOORPLAN_SPEC.md`。**建築の寸法は図面が正**（Vault 48 の Cluster 版は対戦ルール・UI・ST-B の台帳として有効）。
- バックログ: `GYM-001`〜`GYM-005`（設計データ・躯体・照明・設備プロップ・配置統合）は実装済み（`passes` は人間の Play 後）。`GYM-006`（質感・未配置設備）は見送り（遊びの面白さに効かないため・人間が気になったら指示）。`P1-SMASH-002`（たたかい）・`003`（試合）・`004`（俯瞰カメラ・結果画面・コーチダミー）・`P1-MOTION-001`（打撃の動き）は 2026-11-19 の人間の指示で実装済み（独立レビュー・Studio 確認済み・`passes` は人間の Play 確認後）。図面ベースのジムは `Config.GYM_PLAN`（ORIGIN z=800・`SPAWN_HERE` 既定 **true**）。Rojo のプラグインは、Rojo サーバーが止まったときは Studio で Connect し直す（`progress.md` GYM-005 参照）。
- **レビューは Codex（読み取り専用）**: Codex の新しいセッションが、設計の下書きや Claude の説明を渡されずに差分と仕様を読む。起動は Claude が信頼済みの起動スクリプト `scripts/run-codex-review.ps1` から行う（直接の `codex` 起動は guard で拒否・`review` サブコマンドは使わない）。Codex はファイルを書かず、結果を `review_feedback/` と `latest.json` に原文のまま保存するのは Claude（`/team-cycle`）。独立性の限界は 3 つ: 同じモデルが設計の下書きもしうる・指示文は Claude が書く・読み取り専用でもディスク上の下書きは読める。

## 編集権限表

| フェーズ | 担当 | 触ってよいもの | 触らないもの |
|---|---|---|---|
| A. 企画・設計（**2026-11-22 から: 批評 Grok・設計の下書き Codex・統合 Claude**。OPS-002） | Grok（伏せた要約のみ）/ Codex（読み取り専用）/ Claude | Grok・Codex は出力を返すだけ（ファイルは書かない）。Claude が `docs/**`・`harness/**`・`HANDOFF.md`・`feature_list.json`（id 追加のみ）・Obsidian `要件_設計/` に反映 | `src/**`・Studio の rbxl・Publish・凍結仕様 |
| B. 実装 | Claude Code | `src/**`・`default.project.json`・`progress.md` | Obsidian 本文の無承認改変・`.env`・Audience・`feature_list.json` の `passes`（人間が Play で確かめたあとに書く。OPS-002 で表記を guard に合わせた。2026-12-22 から公開の関門ではない） |
| C. レビュー（**Codex の独立セッション**。OPS-002） | Codex（`-s read-only`）/ 人間が起動する Codex | 出力のみ。`review_feedback/`・`docs/REVIEW_*.md` への保存は Claude が原文のまま行う | **`passes: true` を書かない**・`src` を変更しない |
| D. 承認・公開 | 人間 | Studio・Creator Dashboard・merge・G4・PUBLIC・`main` への反映（**2026-11-22 改訂**: feature ブランチの作成・`git add`/`commit`/`push`・PR の作成と本文の編集とコメントは Claude も行ってよい。**2026-11-23 追加改訂**（オーナー「PCコマンドもClaudeが実行するようにして」）: `git fetch origin`、作業ツリーがきれいなときの既存 feature ブランチへの `git switch`、feature ブランチへの `origin/main` や他の feature ブランチのマージ（`--abort`/`--continue` を含む）、競合解消後の `git commit --no-edit` も Claude が行ってよい。main/master への push・force push・main/master 上での commit とマージ・rebase・reset・tag・PR の merge/close/approve は人間だけ。guard と `.claude/settings.json` で強制） | — |

- AI の同時起動は**最大 2 体**。同じファイルを Cursor と Claude が同時に編集しない。
- 同じ feature id を 2 セッションで並行実装しない。

## 環境

詳細と確認手順は `docs/ENV_SETUP.md`（2026-11-22）。`studio_id` は再起動ごとに変わる。

| 項目 | 値 |
|---|---|
| Rojo | **7.7.1**（`C:\Users\aston\tools\rojo\rojo.exe`）。2026-11-22 に serve は応答 200。**Studio プラグインは未接続**（人間が Connect） |
| `rojo build` | **PASS**（2026-11-22） |
| Studio MCP の studio_id | **`41145d72-2aa7-413b-bc42-b368164c8a44`**（2026-11-22・Edit。再起動で無効。旧 `cdd89aa2-…`） |
| Roblox Place / Universe ID | **placeId: 99163873058291**・**universeId: 10777313547**（2026-11-22 MCP で再確認） |
| 注意 | Assistant プラグインの版ずれ警告あり。Studio の再起動が要る。本番 DataStore に Studio から書く |

## Claude の編集範囲（G2 確定）

```text
src/**
assets/**
default.project.json
progress.md（追記）
（`feature_list.json` の `passes` は人間が Play で確かめたあとに書く。Claude は書かない・OPS-002。公開の関門は版ごとの受け入れ・2026-12-22）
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

## 次の一手（2026-11-19 更新・撤去後）

正本: Vault `アンカレ・スマブラ/要件_設計/` の 53（rev 4）・54。リポ: `docs/REVIEW_2026-11-19_Cursor_実装状況.md`・`docs/REVIEW_2026-11-19_P1-SMASH-002-004.md`・`progress.md` 先頭。

1. **人間**: **Local Server 2 人以上で試合を Play**（KB の感触・UI の重なり・観戦席・4 人の窮屈さ）。メモをチャットに貼る → 別セッション `BRUSHUP-2026-11-19`（`harness/PROMPT_CL_2026-11-19_DOC_SYNC.md` 末尾。`KB_SCALE`／`REACH`／`COOLDOWN` と 2 人目参加時の案内 1 文だけ）。
2. **人間（公開前）**: 年齢レーティング（Creator Hub アンケート）・スマホ実機 UI・保護者看板の法務確認。Claude は PUBLIC にしない（`docs/PUBLISH_CHECKLIST.md`）。
3. **人間**: 観戦席の歩行を「このまま歩ける」か「固定」にするか（現状は歩ける・攻撃被弾なし）。
4. **Claude（指示があれば）**: `P1-SMASH-005`（ST-B ジオラマ。Studio 計測の実測値が要る）・`GYM-006`（質感）。**勝手には進めない**。
5. `passes: true` は人間が Play 確認したあとだけ（変わらず。ただし 2026-12-22 から、公開の関門は版ごとの受け入れ）。

## 撤去（2026-11-19）

- 人間の指示（「初期実装のロビー、入場、シャドウ、パワーバッグは外してしまってよいです」）で、旧ロビー・入場・シャドー・パワーバッグを撤去した（`progress.md` 参照）。遊びは図面ベースのジムの「たたかい・試合・コーチ」のみ。ロッカーは残し、入場ガウン・マスクは外した。解禁は試合を 1 回終えると。Cluster 版（`SPAWN_HERE=false` の代替）は残してある。
