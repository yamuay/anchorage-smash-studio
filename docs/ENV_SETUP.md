# 開発環境 — Claude 実装 / Codex レビュー

更新: 2026-11-22。新体制の入口は `docs/AI_TEAM_WORKFLOW.md`。この手順はローカルの診断と手動引き継ぎを整えるもので、自動連携・公開・受入を有効化しない。

## 毎セッションの確認

リポジトリのルートで PowerShell から実行する。

```powershell
git branch --show-current
git status --short
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\check-environment.ps1
# ビルドも行う場合（出力先は一意な一時ファイル）
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\check-environment.ps1 -Build
```

`-ExecutionPolicy Bypass` は、この実行 1 回のプロセスだけに効く。この PC の通常の実行ポリシーでは `-File` が止まるため付けている。永続的な設定は変えない（2026-11-22 に Codex が確認）。

診断はインストール、Git 書き込み、サーバー起動、Studio 操作を行わない。JSON に確認時刻（JST）・branch・HEAD・各結果を出力する。FAIL があれば終了コード 1。終了コード 0 でも NOT RUN が残りうるため、結果の各行を見る。パスへのアクセス拒否は「未確認」とし、「未導入」と断定しない。

人間が作成・選択した feature ブランチで、承認済みの 1 ID だけを扱う。他の未コミット変更を保護する。新しいブランチ・commit・push・PR 公開・merge は `HANDOFF.md` 表 D に従い人間が行う。

## 起動と接続

| 対象 | 設定・確認 | 検証できる範囲 |
|---|---|---|
| Rojo | `rokit.toml` の 7.7.1。PATH に無ければ `C:\Users\aston\tools\rojo\rojo.exe` | バージョン、build。Studio 素材・型・実際の遊びは別 |
| Claude 側 MCP 設定（正本） | `.mcp.json`: `Roblox_Studio` / `blender` / `clusterControl` | 4 つの設定の正本。`py -3 scripts/check-mcp-sync.py` で他の 3 つと名前・コマンド・引数を比べる。クライアントでの有効化・実接続は別 |
| Codex 側 MCP 設定 | `.codex/config.toml`: 上記 3 件（読み取り専用のツールだけ `enabled_tools` で公開） | プロジェクトが `~/.codex/config.toml` で trusted のときだけ読まれる。書き込み・入力系のツールは Codex に出さない（追加はオーナー承認）。Codex での実接続は NOT RUN |
| Cursor 側 MCP 設定 | `.cursor/mcp.json`: 上記 3 件 | Cluster は ST-B の実測が必要なときだけ |
| Grok 側 MCP 設定 | `.grok/config.toml`: `Roblox_Studio` / `blender` / `clusterControl` | `grok mcp doctor` でプロセス起動と handshake。Blender 本体の N パネル接続と Cluster の実測は別 |
| Studio | placeId `99163873058291` / universeId `10777313547` | 現在の対象は実接続時に読み直す |
| Codex | `AGENTS.md` → `harness/HARNESS_CODEX.md` | このセッションで使えるツールを確認。Cursor 設定の存在だけで Codex からの MCP 接続済みとしない |

Rojo がまだ起動していないときに限り、ルートで次を実行する。既存プロセスは停止・二重起動せず、対象を確認する。

```powershell
& "$env:USERPROFILE\tools\rojo\rojo.exe" serve default.project.json
```

Studio の Rojo プラグインで人間が Connect する。Play 中は同期されない場合があるため、コード変更の反映を確認してから次の Play に進む（`progress.md` 11/22 の記録）。

MCP を使う担当は、まずクライアントに実際に提供されたツールを確認する。`list_roblox_studios` 等の読み取りツールで対象と新しい `studio_id` を取得し、取得日時を証拠に記す。過去の UUID をコピーして使わない。Studio 起動、ランチャーの存在、設定一致は接続成功の証拠にならない。ツール未提供の場合は NOT RUN とし、使用中のクライアントで設定の有効化・再接続を確認する。

Claude Code では Studio / Blender MCP の読み取りツールを `.claude/settings.json` で許可し、`execute_luau`・Play 開始停止・アップロード・`execute_blender_code`（FBX 書き出しを含む）は毎回確認にしている。Blender → FBX → Studio の手順は `/asset-pipeline <ID>`（アップロードはオーナー確認後のみ）。Blender は N パネルの Blender MCP で Start MCP Server を押してから接続する。

MCP の 4 つの設定（2026-11-22 OPS-002 で整理・Codex R2 で更新）: 正本は `.mcp.json`。`.cursor/mcp.json`・`.grok/config.toml`・`.codex/config.toml` に同じ 3 サーバーを置き、`py -3 scripts/check-mcp-sync.py` で一致と Codex の公開ツールを確認する（ユーザー全体の Codex/Grok の設定は WARN として表示するだけで変えない）。書き込み・入力系のツール（`execute_luau`・`multi_edit`・`start_stop_play`・`save_place`・アップロード／生成・`open_cloud_invoke`・`execute_blender_code`・`cluster_click/drag/key`）は、Claude では毎回確認（`.claude/settings.json` の ask）、Codex には出さない。Codex には Studio と Blender の読み取りツールだけを出し、clusterControl は読み取りのツールでも一時ファイルを書くので無効にした。Claude は Codex と Grok を直接起動しない（guard で拒否）。起動は `scripts/run-codex-review.ps1`（モデル・読み取り専用・結果の保存先・環境・ユーザー全体の MCP の無効化を固定）と `scripts/run-grok-critique.ps1`（空のフォルダ・`GROK_*_MCPS_ENABLED=false`・1 ターン・`# SANITIZED SUMMARY` の要約だけ）からだけ。Grok をリポジトリで対話的に開くと `.claude/settings.json` の allow/ask/deny と `.claude/hooks` を読み込む（331 ルール）。ユーザー全体の `[ui] permission_mode` が `always-approve` だと確認なしでツールが動くので `default` にする（2026-11-22 オーナーが変更済み）。Studio を操作する担当は同時に 1 人（AI は同時に 2 つまで）。

CI（2026-11-22 追加）: `.github/workflows/ci.yml`（GitHub Actions・Windows）が PR と main への push のたびに `test_guard.py`・`check-mcp-sync.py`・`rojo build`（Rojo 7.7.1）を動かす。Studio の Play・Local Server・スマホは CI では確かめられない（人間が確認）。workflow ファイルを push するには gh のログインに `workflow` の権限が要る（`gh auth refresh -h github.com -s workflow`）。private リポジトリなので Actions の無料枠（Windows は 2 倍で数える）を使う。

## 日常の受け渡し

1. Claude: `CLAUDE.md`・`harness/HARNESS_CLAUDE.md` と承認済み ID を確認して設計・実装。大きな変更は市場調査・S/M/L 案・人間の選択が先。
2. Claude: build と対応ツールでの検証を記録。保存を伴う Play は `docs/PUBLISH_CHECKLIST.md` の保存先・テストアカウント条件を先に確認する。
3. `harness/SESSION_HANDOFF_TEMPLATE.md` を埋める。人間が Git 操作・PR 公開を行い、Codex が対象 SHA と実差分を独立レビューする。PR 前のローカルレビューは未コミット差分も明記。
4. Claude が指摘を修正し、対象の検証を再実行。人間が Local Server・実機・G4 を判断する。

PR 本文は `.github/pull_request_template.md`。Grok は企画のときに伏せた要約で批評する（標準で行い、オーナーは飛ばせる）。実装とレビューのサイクルは Grok なしでも止まらない。プラグイン間の自動受け渡し、有料 API、定期実行、GitHub 自動レビューはこの整備では有効化していない。

## 環境整備時の証拠（2026-11-22）

診断スクリプトの結果は [ENV_CHECK_2026-11-22.json](ENV_CHECK_2026-11-22.json)（12:12 JST、`check-environment.ps1 -Build`、終了コード 0）。ローカル診断であり、独立レビューでもゲーム受入でもない。作業ツリーは未コミットが残っている（診断は 29 件）。

| 確認 | 結果 |
|---|---|
| feature ブランチ `chore/claude-ops-setup-20261122` | PASS |
| `.mcp.json` と `.cursor/mcp.json` の Roblox_Studio / blender | PASS（定義を揃えた。`clusterControl` は Cursor と Grok） |
| Grok `.grok/config.toml` の 3 サーバー | PASS。`grok mcp doctor` で Roblox_Studio 39 tools、blender 15 tools、clusterControl 5 tools。handshake まで。Blender の N パネルと Cluster 実測は **NOT RUN** |
| Rojo 7.7.1 と `rojo build` | PASS |
| Studio プロセス / `rojo` プロセス | PASS（プロセスの存在まで） |
| Studio MCP の読み取り | PASS。place `99163873058291`、universe `10777313547`、Edit、`studio_id` `41145d72-2aa7-413b-bc42-b368164c8a44`。Play は **NOT RUN** |
| Rojo プラグインの同期 | **未接続**。`http://localhost:34872/api/rojo` の `placeId` は空。人間が Connect |
| Assistant プラグイン | コンソールが版ずれ（`3e3e2ca` → `c45ba58`）を出し、Studio の再起動を求めている |
| Blender / clusterControl の実接続 | **NOT RUN**（実行ファイルと設定ファイルはある） |
| Local Server 2〜4 人・スマホ・Codex レビュー | **NOT RUN** |
| `.claude/hooks/test_guard.py` | ALL PASS |

**上の表の担当・時点・証拠（混ぜない）**

| 行 | 担当 | 時点 | 証拠 |
|---|---|---|---|
| ブランチ・MCP 設定の一致・Rojo 7.7.1 と build・プロセスの存在 | Codex（`scripts/check-environment.ps1`） | 2026-11-22 12:12 JST | `ENV_CHECK_2026-11-22.json` |
| Studio MCP の読み取り・Rojo プラグイン未接続・Assistant の版ずれ | Grok セッション | 2026-11-22（時刻は `progress.md` に無し） | `progress.md` の「環境の現在地」。`studio_id` は再起動で無効 |
| `.claude/hooks/test_guard.py` ALL PASS（66 ケース） | Claude | 2026-11-22 | `py -3 .claude/hooks/test_guard.py` の出力 |

Codex 側の「Studio MCP 接続・Play: NOT RUN」は、Codex のセッションにツールが無かったことを示す。Grok セッションの Studio MCP 読み取り PASS とは矛盾しない（別の担当の別の確認）。`.claude/` の hooks・権限と環境整備の変更自体は、独立レビュー（Codex）が **未実施**。

`HANDOFF.md` の環境表が上の `studio_id` の現在地。再起動したら取り直す。Studio は本番 DataStore `SmashStudioProfile_v1` に書く。既知の `rbxassetid://203785492` はリポ外。

以前の G2 達成と Play 記録は `HANDOFF.md`・`progress.md` に残る。現行ゲームは図面ジムの対戦・コーチ練習。AST-MAT-001 からの再着手、撤去済み機能の復活、`passes:true` への変更は環境整備に含めない。
