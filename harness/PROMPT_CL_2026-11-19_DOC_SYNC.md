# Claude — 2026-11-19 ドキュメント同期 + メタ整理（Cursor レビュー反映）

**1 チャット = 本プロンプトのみ。** `passes: true` は書かない。G1b 凍結数値は変えない。

## コンテキスト（必読）

1. `HANDOFF.md`・`progress.md` 先頭（2026-11-19 撤去・P1-SMASH-002〜004・MOTION 実装済み）
2. `docs/REVIEW_2026-11-19_Cursor_実装状況.md`
3. Obsidian `54_Cursor実装レビュー_2026-11-19.md`（あれば）
4. `src/server/Main.server.luau`（現状の配線の真実）
5. Vault `53_Claude設計引き継ぎ` rev 4

**今回の feature id**: `META-2026-11-19-DOC`（`feature_list.json` に id を足してよい。`passes` は触らない）

## 人間の決定（変えない）

- 遊ぶ場所: `Config.GYM_PLAN.SPAWN_HERE = true`（図面ジム）
- 旧ロビー・シャドー・バッグ・入場: **撤去済み**（戻さない）
- 観戦: 歩ける・攻撃被弾なし（53 の解釈のまま）
- `KB_SCALE`: 遊び心地調整用（凍結外）。Play 前に数値変更しない（人間の Play 結果待ち）
- 公開: PRIVATE・年齢は Creator Hub（Claude は PUBLIC にしない）

## やること（このセッション）

### A. ドキュメント同期（必須）

| ファイル | 内容 |
|----------|------|
| `HANDOFF.md` | Play 既定表を現状に合わせる。`LEGACY_LOBBY`・旧 HUD ボタンの記述を削除または「撤去 2026-11-19」に統一。「次の一手」を更新 |
| `docs/SPEC.md` | MVP を **ジム単体スマブラ** に読み替え。Bag/Shadow/入場の表は「撤去・deferred」と明記。§8-SMASH は維持 |
| `docs/DESIGN.md` | モジュール表・Remotes 表を **実装と一致**（`Main.server` の `ACTIONS`、存在するモジュールだけ） |
| `progress.md` 先頭 | 本セッション 5 行追記 |

### B. レビュー資産（必須）

1. 文脈を渡さない **独立レビュー** 1 回: 対象 P1-SMASH-002〜004 + 撤去 diff + GYM-005。観点は `harness/HARNESS_CLAUDE.md` 七観点 + B1〜B6
2. 結果を `review_feedback/latest.json`（`schema.json` 準拠）と `docs/REVIEW_2026-11-19_P1-SMASH-002-004.md` に書く
3. blocker/major が **コード上実在するものだけ** 直す（1 セッションで終わる範囲）

### C. コードの軽い整理（任意・小さく）

- `PlayerState`: コメントと実使用を揃える（削除 or `SmashMatchService.phase` 連動のどちらか 1 つ。挙動は変えない）
- `feature_list.json`: 撤去済み P1-BAG/P1-SHADOW/P1-ENT に `notes: "撤去 2026-11-19"` を追加（id は削除しない）

### D. やらないこと

- P1-SMASH-005（ST-B）・GYM-006 質感の大作業
- `KB_SCALE` / `REACH` の勝手な調整
- `save_place`・PUBLIC・`passes: true`
- Vault 52・47 の凍結本文の改変（53 に追記するなら rev を上げる）

## 検証

```bash
C:\Users\aston\tools\rojo\rojo.exe build default.project.json -o %TEMP%\doc-sync.rbxl
```

Studio MCP: F5 でエラーなし・ジム出現・モンコン・ソロ練習が従来どおり。

## 完了報告（progress 先頭）

- id: META-2026-11-19-DOC
- 変更ファイル一覧
- 独立レビュー overall と直した major
- **人間が Play で見る 5 項目**（2 人試合を必須に含める）

---

## 別セッション用: Play 後ブラッシュアップ（人間が Play メモを渡したときだけ）

```text
feature id: BRUSHUP-2026-11-19（1 セッション）
前提: 人間が Local Server 2〜4 人 Play のメモ（KB の感触・UI 重なり・観戦・4 人の窮屈さ）をチャットに貼る
やること: Config.SMASH.COMBAT の KB_SCALE / REACH / COOLDOWN のみ、メモに書かれた範囲で調整。
          2 人目参加時の notice 1 文追加（文言は Config.SMASH.TEXT）
          独立レビュー → progress 追記
やらない: 凍結 DAMAGE/KB 数値（6/8/10/14/18/28）の変更、ジムスケール変更（要人間承認）
```