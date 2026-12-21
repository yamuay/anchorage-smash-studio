## 目的と範囲

- Feature ID / 作業 ID:
- 問題と変更後の動作:
- 承認済み範囲 / 凍結仕様への影響:
- 大きな変更の市場調査・観察・S/M/L 提案 / 人間の選択（該当時）:

## 検証

実行したものだけ PASS / FAIL を記入。未実施は NOT RUN と理由を残す。

| 確認 | 結果 | コマンド・操作 / 証拠 / 対象バージョン |
|---|---|---|
| 環境 / 静的チェック | NOT RUN | |
| Rojo build | NOT RUN | |
| Studio MCP | NOT RUN | 保存先・テストアカウント条件も記載 |
| Local Server 2〜4 人 | NOT RUN | |
| スマホ表示（Studio のエミュレーター・横向き） | NOT RUN | 端末名と画面の大きさ。手順は `docs/harness/EXAMPLE_ROBLOX.md`「スマホ表示で確かめる」 |
| スマホ実機 | NOT RUN | |

## 独立レビューと受入

- Codex レビュー / 対象 SHA / blocking 指摘の解消根拠:
- 残る制限 / リスク / 戻し方:
- Grok 批評（任意・実施時のみ）:
- 人間の Play 受入: PENDING
- 人間の merge 判断: PENDING
- PUBLIC: この PR とは別に `docs/PUBLISH_CHECKLIST.md` に従い人間が判断・操作

`passes:true` は人間の Play 承認後のみ。レビュー PASS とゲーム受入は別。受け入れは公開する版ごと（確認の台本の全数が FAIL 0 ＋ 人間の公開・`docs/harness/STUDIO_ORG.md` 5 章）。PR の公開・commit・push・merge は人間が行う。
