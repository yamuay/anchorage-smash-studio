# 環境整備の引き継ぎ — Codex → Claude

2026-11-22 JST。人間の選択: **Claude で仕上げる。Codex は診断結果を引き継ぐ。** この記録の作成後、Codex は編集を終了する。

## 対象

- 作業ブランチ: `chore/claude-ops-setup-20261122`
- 診断時 HEAD: `2ae181e85b27b803635ae7a83692424b9df65c0d`
- 目的: 新体制の環境・運用の同期。ゲームコード・凍結仕様・受入フラグの変更なし。
- Codex は commit / stage / push / PR 公開を行っていない。現在の staged 変更は別セッションの操作として保持する。
- 作業中に `.claude/`、`.gitignore`、`.cursor/rules/roblox-dev.mdc`、`CLAUDE.md`、`HANDOFF.md`、`progress.md` などの並行更新を検出。共通ファイルの編集を停止した。`progress.md` には Grok 名義の環境確認記録もある。現在の差分を確認し、同じファイルの同時編集を避けて仕上げる。

## Codex が追加した成果物

- `scripts/check-environment.ps1`: ローカル診断。JSON 結果、JST 時刻、branch/HEAD、Rojo バージョン・任意 build、共通 MCP 設定の比較。秘密の値は出力しない。インストール・Git 書き込み・Studio 起動や操作なし。
- `docs/ENV_CHECK_2026-11-22.json`: 実行結果。**PASS 12 / NOT RUN 6 / FAIL 0**。
- `harness/HARNESS_CODEX.md`: 独立レビューの手順。
- `harness/SESSION_HANDOFF_TEMPLATE.md`: 対象 SHA と証拠を分ける受け渡し書式。
- `.github/pull_request_template.md`: 人間が使う PR 本文の書式。

共通文書への Codex の変更: `AGENTS.md`・`CLAUDE.md`・`HANDOFF.md` の入口リンク、両ハーネスの同期、`harness/RESUME.md` の古い着手・公開指示の整理、`docs/ENV_SETUP.md` の更新。Cursor ルールも更新したが、その後別セッションによる変更を確認している。いずれも現在の内容を優先して差分を統合し、他の変更を巻き戻さない。

## 実際の確認

| 確認 | 結果 | 根拠・制限 |
|---|---|---|
| Rojo 7.7.1 / build | PASS | JSON に一時 rbxl のパスと出力。ゲーム受入・型検査ではない |
| MCP の共通起動設定 | PASS | `.mcp.json` と `.cursor/mcp.json` の Roblox / Blender。省略された stdio・空 args/env を正規化して比較 |
| PowerShell 構文 | PASS | PowerShell Parser のエラー 0 |
| 差分の空白チェック | PASS | `git diff --check` と `git diff --cached --check`。CRLF 変換の警告のみ |
| src / SPEC / feature_list / MCP 設定の差分 | PASS | 確認時 `git diff HEAD --name-only -- src docs/SPEC.md feature_list.json .mcp.json .cursor/mcp.json` は空 |
| Blender 実行ファイル確認 | NOT RUN | アクセス拒否。未導入・設定不良とは断定しない |
| Studio MCP 接続・Play | NOT RUN | **Codex のこのセッション**にはツール未提供。別セッションの MCP 証拠とは分ける |
| Local Server / 実機 | NOT RUN | 今回は未実施 |
| 独立レビュー | NOT RUN | 自分の環境変更は独立レビューしていない。`.claude/` の hooks / permissions のレビューも未実施 |

## Claude が仕上げる点

1. **実行コマンドを修正**: この Windows では通常の `powershell -NoProfile -File ...` が実行ポリシーで止まった。次のコマンドは実行済み・終了コード 0。`docs/ENV_SETUP.md` の 2 つの診断コマンドに反映する。永続的な実行ポリシー変更はしていない。

   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\check-environment.ps1
   powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\check-environment.ps1 -Build
   ```

   `-ExecutionPolicy Bypass` はこのプロセスだけに適用する。

2. **現在地の統合**: `HANDOFF.md` の環境表と `progress.md` の別セッションの記録には Studio MCP 接続、Rojo プラグイン未接続、Assistant 版ずれが記載されている。`docs/ENV_SETUP.md` の Codex 未確認記録と併記し、担当・時点・証拠を区別する。Codex の NOT RUN を別担当の FAIL と解釈しない。
3. **変更範囲の確認**: `.claude/` の staged 変更と本書の追加物を見て、重複手順・リンクを統合。`CLAUDE.md` の Codex 入口リンクが別変更とともに staged になっている可能性がある。staged/unstaged 両方を見る。
4. **引き継ぎ先の分離**: 環境整備の独立レビューは未完了。人間の Play 受入や PUBLIC は進めない。必要な最終レビューは編集を終えた対象 SHA/差分で別途依頼する。

凍結仕様、`passes:false`、PRIVATE、人間による Git 操作を維持する。
