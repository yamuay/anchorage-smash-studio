# RESUME — 中断からの再開

2026-11-22 に運用手順を同期。既存のゲーム作業は人間の Play 確認待ち。自動再開や定期実行が設定済みであるとは限らない。本書は既存タスクの再開メモであり、新しい明示指示を無視する根拠にはしない。

```yaml
status: waiting_human
last_updated: 2026-11-22
scope: 既存実装の人間Play確認待ち。新規機能・凍結変更・PUBLICの承認なし
```

## 再開時

1. 新しい指示があれば、既存の承認範囲と照合して対象を切り分ける。指示なしの再開では `waiting_human` / `done` の作業を勝手に進めない。
2. `HANDOFF.md`・`AGENTS.md`・最新の `progress.md`・対象差分を読む。過去の `review_feedback/latest.json` は記載 SHA の結果であり、後続変更の独立レビュー合格ではない。
3. 人間が選択したブランチ・作業差分・1 件の feature ID を確認。環境診断は `docs/ENV_SETUP.md`。Studio 未接続でも許可済みのローカル作業は進め、未実施検証を NOT RUN にする。
4. Claude → Codex → Claude の受け渡しは `harness/SESSION_HANDOFF_TEMPLATE.md`。承認済み範囲の区切りで本書と `progress.md` を更新する。

## 現在の記録

- GYM-001〜005、P1-SMASH-002〜004、P1-MOTION-001 と旧ロビー等の撤去は実装済み。詳細とその時点の検証は `progress.md`。
- 11/22 にスマホ横向き UI 調整と試合関連 4 件の修正が記録されている。Studio エミュレーター・ソロ Play の証拠を、実機・複数人検証と混同しない。
- `docs/PUBLISH_CHECKLIST.md` には保存バージョン 65、表示名 r60、PRIVATE、Creator Hub の Minimal 確認が記録されている。現在値を必要とする操作では再確認する。API の UNSPECIFIED だけで年齢適合を断定しない。
- `passes` は人間の Play 受入待ち。完了済みの 002〜004 を「001 の承認後に未着手から開始」としてやり直さない。

## 次の担当と未完了

1. **Codex（レビュー依頼時）**: 11/22 の実装差分について対象 base/head を特定し、独立レビュー。実装者の検証メモだけで合格にしない。
2. **人間**: Local Server 2〜4 人で試合、退出、結果、観戦、UI を確認。スマホ実機で横向き・操作・ロッカー・結果画面を確認。保存を伴う場合は `docs/PUBLISH_CHECKLIST.md` の保存先・専用テストアカウント条件を守る。
3. **人間**: 公開前の看板確認、画像、対象年齢アクセス、PDCA 準備などを同チェックリストで判断。merge と PUBLIC は別の人間の操作。
4. **Claude（新しい指示がある場合のみ）**: Play 結果に基づく調整、P1-SMASH-005、GYM-006 の未実施項目等。承認範囲・凍結への影響を確認してから着手。

## 維持する制約

- G1/G1b・既存 Play 既定を維持し、旧ロビー・シャドー・パワーバッグ・入場を復活させない。
- `passes:true` は人間の Play 承認後のみ。commit・push・PR 公開・merge・PUBLIC は人間が行う。
- 保存・公開権限を自動で拡張しない。過去の Open Cloud 操作は今後の操作の包括的許可ではない。
- 図面の個人情報・秘密情報を外部へ渡さない。Vault の編集範囲は `HANDOFF.md` と当該 Vault のルールを守る。
- 同時 AI は最大 2 体。同じファイル・ID を並行編集しない。有料 API・定期実行・自動連携は別途設定と承認が必要。
