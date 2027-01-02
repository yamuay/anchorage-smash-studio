# AI 使用量のローカル計測

Python 3.11 以上の標準ライブラリを使用。保存先は
`%LOCALAPPDATA%\anchorage-smash-studio\usage.sqlite3`。計測時の AI 呼び出しはない。
DB と CSV は手元で管理し、CSV はリポジトリ外の新規ファイルに出力する。

| 経路 | 記録のタイミング | 工程と機能 ID |
|---|---|---|
| Claude Code | Stop フックでメインの transcript を再集計。assistant の message.id ごとに最後の値を採用 | 既定 implementation。起動前に環境変数 AI_STAGE と AI_FEATURE_ID で指定可能 |
| Codex レビュー | run-codex-review.ps1 が終了時に exec --json の turn.completed を取り込む。結果本文は従来の result.md、stdout.log は JSONL | review、既存の -FeatureId |
| Grok | run-grok-critique.ps1 が終了時に result.json の usage を取り込む | planning、任意の -FeatureId |
| Codex 対話 | session コマンドでこのリポジトリの rollout の最新累積値を取り込む | --stage と --feature で指定 |

PowerShell での例。工程は design / implementation / review / planning から選ぶ。

```powershell
$env:AI_FEATURE_ID = 'OPS-004'
$env:AI_STAGE = 'implementation'
# Codex の現在のスレッドで実行。別のシェルでは session の後に rollout ファイルを指定
python scripts/ai_usage.py session --feature OPS-004 --stage implementation
python scripts/ai_usage.py csv "$env:LOCALAPPDATA\anchorage-smash-studio\usage-01.csv"
```

サービスとセッション ID ごとに1行。工程ごとにセッションを分ける。
ID がない起動失敗時などはログの絶対パスから UUID を生成する。
欠測は NULL（CSV は空欄）。usage_available はいずれかのトークン値がある場合に 1。
Codex の input_tokens はキャッシュ読み込みを含む。サービス間でキャッシュを一律に加算しない。
複数モデルのセッションではモデルを空欄とする。
起動スクリプトではプロセスの経過時間と終了コードを記録する。
対話では最初の時刻から最終観測までの時間に待ち時間も含み、終了結果は不明。
Claude のサイドチェーン、Stop 到達前の中断、計測失敗時には漏れがあり得る。

検証は `python scripts/test_ai_usage.py` と `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/test-launchers.ps1`。
2027-01-02 の確認環境では Claude Code 2.1.353 は模擬のみ。
Codex 0.180.0-alpha.5.1 は対話ログ、Grok 1.0.92 は既存の OPS-002 R1 の保存 JSON で確認。
各レビュー・企画 CLI の新規実行は未検証。
