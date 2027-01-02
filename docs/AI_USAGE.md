# AI 使用量の計測と Google スプレッドシート連携

## 自動集計

既存の Windows 計測タスクがログオン中に毎分 SQLite を確認し、集計が変わった時だけ
Google Sheets に反映する。初回は過去の記録も含む。専用シートの4タブは自動更新用。
独自のメモや数式は別タブに置く。タブ名と列の構成は維持する。入力列の見出しは「入力合計（キャッシュ含む）」とする。

- 日次集計・月次集計は「集計軸」で全体、AIサービス、モデル、機能ID、開発工程を選ぶ。
  同じ使用量を各軸で表示しているため、異なる軸を合算しない。
- 日次明細・月次明細は4項目の組み合わせ別。複数の条件を同時に絞り込める。
- 日付は日本時間。Codex 対話は累積値の差分を観測時刻・モデルごとに配分する。
  Claude はメッセージ単位。単発のレビュー・企画や時系列が残っていない旧データは
  開始日に計上する。判別できない項目は未設定・不明として残す。
  トークンの空欄は欠測。取得できた値のみを集計する。入力は Codex の入力（既にキャッシュ込み）と Claude/Grok の非キャッシュ入力＋読込＋書込を統一した値。三要素のどれかが欠測ならその記録の入力合計は空欄となる。キャッシュ列は入力の内訳であり、入力合計に再加算しない。
- セッション単位の日別内訳を SQLite 上で置換し、全期間の集計を1度の batchUpdate で
  書き換える。通信失敗時は成功済みのハッシュを進めず次回再送する。
  Google に送る使用量データは期間、分類、トークン数のみ。セッション ID はローカルに限定する。

### 導入と確認

この PC は設定済み。Google 接続にはこの Windows ユーザーの clasp の既存の
default 認証（drive.file）を使う。接続先 ID は DB と同じフォルダーの
`sheet.json`、最終成功時のハッシュは `sheet.last`。認証情報や設定ファイルを Git に入れない。
再インストールは下記の最初のコマンド。新規環境では計測 DB にログが入った後に
最後の引数を `create` にして一度だけ実行する。別のシートが新規作成される。

```powershell
powershell -NoProfile -File scripts/install-ai-usage.ps1
$sync = Join-Path $env:LOCALAPPDATA 'anchorage-smash-studio\usage_sheets.py'
python -I $sync verify
```

`verify` は4タブのセルをローカルの再集計と比較する。計測が進行中なら次回同期後に再確認する。
シートの手動編集を復旧する場合は `force` で全タブを再送できる。
リポジトリから手動で scan を実行する場合も、同期には SQLite と同じデータフォルダーを明示して渡す。
模擬テストでは DB と設定フォルダーを両方とも一時フォルダーに隔離し、実際の Sheets 通信は行わない。
認証失効時は clasp の認証を更新する。同期停止はタスクを止めて
`sheet.json` を別名で退避し、タスクを再開する。ローカルの計測だけが継続する。

## ローカル計測

Python 3.11 以上の標準ライブラリを使用。保存先は
`%LOCALAPPDATA%\anchorage-smash-studio\usage.sqlite3`。計測時の AI 呼び出しはない。
DB と CSV は手元で管理し、CSV はリポジトリ外の新規ファイルに出力する。

| 経路 | 記録のタイミング | 工程と機能 ID |
|---|---|---|
| Claude Code | Stop フックでメインの transcript を再集計。assistant の message.id ごとに最後の値を採用 | 既定 implementation。起動前に環境変数 AI_STAGE と AI_FEATURE_ID で指定可能 |
| Codex レビュー | run-codex-review.ps1 が終了時に exec --json の turn.completed を取り込む。結果本文は従来の result.md、stdout.log は JSONL | review、既存の -FeatureId |
| Grok | run-grok-critique.ps1 が終了時に result.json の usage を取り込む | planning、任意の -FeatureId |
| Codex 対話 | Windows タスクが毎分、このリポジトリ直下で開始した対話の累積値を自動更新 | 不明なら NULL。既存の工程と機能 ID を保持 |

### Codex 対話の自動計測

この PC では登録済み。追加操作は不要。Windows のタスク
`AnchorageSmashStudio-AiUsage` がログオン中に一般ユーザー権限で実行される。
初回は既存の対象ログも取り込む。以降はファイルサイズと更新日時で変更を判定する。
対象は `%CODEX_HOME%\sessions`（既定 `%USERPROFILE%\.codex\sessions`）の
rollout で、開始ディレクトリがこのリポジトリのルートと一致するもの。分岐元のある
対話は除外する。ログの書き込み直後は次回の計測で反映される場合がある。
終了時刻と成否は推測しない。DB の snapshots にはセッション ID、サイズ、更新時刻だけを記録する。

別の Windows PC への導入時とスクリプト更新時は
`powershell -NoProfile -File scripts/install-ai-usage.ps1` を実行する。
タスクは DB と同じフォルダーに設置した Python のコピーを使用する。
解除は同じコマンドに `-Remove` を付ける。DB は残る。

PowerShell での例。工程は design / implementation / review / planning から選ぶ。

```powershell
$env:AI_FEATURE_ID = 'OPS-004'
$env:AI_STAGE = 'implementation'
# 任意で現在のスレッドに工程と機能 ID を補う場合のみ
python scripts/ai_usage.py session --feature OPS-004 --stage implementation
python scripts/ai_usage.py csv "$env:LOCALAPPDATA\anchorage-smash-studio\usage-01.csv"
```

Claude・Codex はサービスとセッション ID ごとに1行。Grok の新しいランチャー起動は実行ディレクトリの GUID を起動 ID として1行にし、同じ実行の再取り込みを重複計上しない。旧 JSON のセッション単位の記録は維持する。
ID がない起動失敗時などはログの絶対パスから UUID を生成する。
欠測は NULL（CSV は空欄）。usage_available はいずれかのトークン値がある場合に 1。
SQLite の runs は各サービスの生のトークン定義を維持する。Codex の input_tokens はキャッシュ読み込みを含み、Claude/Grok は別枠。Sheets の集計時に入力を正規化する。Grok の grok_invocations は追加テーブル（旧 DB の変更・削除なし）で、起動 ID、出力形式、提供元セッション ID、入力合計、計算合計、提供元合計、推論、費用 ticks、CLI時間、欠測フラグを保持する。推論は出力の内数。費用は定額の追加請求額ではない。
複数モデルのセッションではモデルを空欄とする。
起動スクリプトではプロセスの経過時間と終了コードを記録する。
対話では最初の時刻から最終観測までの時間に待ち時間も含み、終了結果は不明。
Claude のサイドチェーン、Stop 到達前の中断、計測失敗時には漏れがあり得る。

検証は `python scripts/test_ai_usage.py` と `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/test-launchers.ps1`。
2027-01-02 の確認環境では Claude Code 2.1.353 は模擬のみ。
Codex 0.180.0-alpha.5.1 は対話ログ、Grok 1.0.92 は既存の OPS-002 R1 の保存 JSON で確認。
各レビュー・企画 CLI の新規実行は未検証。

### Grok の実測と追加検証

2027-01-02 に Grok CLI 1.0.92 の streaming-json 最終 end で入力15,877、キャッシュ読込1,664、書込0、出力75、合計17,616、推論74、112,322,400 USD ticks を実測（ユーザー提供）。既定ランチャーは互換性のため JSON のまま。JSON のルートまたは streaming-json の最終 end/error だけを採用し、途中 usage やモデル別内訳は足さない。中断時に最終イベントがなければ欠測。streaming-messages-json は未実測のため全ゼロの使用量・費用ゼロ・時間ゼロを欠測として扱う。個別モデルや再開・フォーク時の提供元累積仕様は未検証。

ローカルの起動 ID を使って再取り込む場合は `python scripts/ai_usage.py grok <path> --run-id <UUID>`（同一起動は同じ UUID）。JSON 旧記録には既存のセッション ID を使い、無指定のストリームはパスから安定 ID を生成する。同じファイルを移動して再取り込む場合は明示 ID を使う。生の本文やパスは計測DB・Sheetsに保存しない。参照: https://github.com/xai-org/grok-build/blob/main/crates/codegen/xai-grok-pager/docs/user-guide/14-headless-mode.md
