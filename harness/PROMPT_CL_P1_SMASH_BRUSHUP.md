# Claude Code — P1-SMASH-001 ブラッシュアップ（CL-2 差戻し）

**1 チャット = 1 役割 = 本プロンプトのみ。** `passes: true` は書かない。Obsidian Vault 本文は触らない。

## コンテキスト

- Cursor レビュー: `docs/REVIEW_2026-11-18_P1-SMASH-001.md`・`review_feedback/latest.json`（overall **fail**・blocker 1）
- 実装済: `FightReadyService.luau`・`SmashHud.luau`・`Remotes`・`Main` 配線・WorldBuilder のジム既定
- 未実装: **P1-MOTION-001**（今回やらない。触るなと言われたファイルは触らない）

## 人間の決定（2026-11-18 夜・Cursor 反映済み）

1. **ジムを主＋旧ロビーも含める**: `ENABLED=true`・`LEGACY_LOBBY=true`・`SPAWN_IN_CLUSTER=true`（HANDOFF 参照）。**既定は変えない。**
2. モンコン文言: **未決**（`Config.SMASH.TEXT` は現状維持。変えるなら人間が文言を指定）
3. **FightReadyMark**: **残す**（`SHOW_READY_HIGHLIGHT=true` 済み）

## あなたがやること（このセッション・小さく）

### A. ドキュメント整合（必須）

1. `progress.md` 先頭に **200 字以内**で現状の既定 Config を書く。P1-SMASH-001 節の「ENABLED 既定 false」など**古い記述を修正**。
2. `HANDOFF.md` に「Play 既定＝ジム」「土曜に旧体験が要るとき `LEGACY_LOBBY=true`」を 3 行追加。

### B. FightReady  polish（仕様内）

1. **離リング時の挙動**: 人間が「離れたら OFF」を選んでいれば、`FightReadyService` で `horizontalDistanceToRing > RADIUS+TOL` のとき `setReady(false)`（`RunService.Heartbeat` または既存距離チェックに統合。サーバー権威のまま）。
2. 人間が Highlight **削除**を選んでいれば `FightReadyMark` 関連を削除。未決なら **Config.SMASH.SHOW_READY_HIGHLIGHT = true/false** で切替（既定は現状 true）。
3. `MongkhonStand` が無いときの `warn` は 1 回だけ（連続 warn しない）。

### C. UX  nit（progress 記載）

1. 保護者看板: `WorldBuilder.buildClusterBoards` で、スポーン前方左・**HUD（左中央）と重ならない**よう位置 or `SurfaceGui` サイズを調整（定数は `Config` かファイル先頭に 1 箇所）。
2. スポーン直後カメラがガラス外になる件: **コードで強制カメラは書かない**。`progress.md` に「Play でスポーン向きを確認」と注記だけでよい。

### D. やらないこと

- **P1-SMASH-002**（ヒットボックス）・**P1-MOTION-001**
- `ENABLED`/`LEGACY_LOBBY` の**勝手な既定変更**
- `docs/SPEC.md` の大改訂（Cursor が人間決定後にやる）
- `save_place`・Publish・`passes: true`

## 完了報告フォーマット（progress 先頭に追記）

```markdown
## P1-SMASH-001 ブラッシュアップ — Claude YYYY-MM-DD

- 変更ファイル: （リスト）
- 人間待ち: （Config 既定・文言・Highlight の未決項目）
- Studio Play: （自分がやったこと／人間 5 項目は未変更ならその旨）
- 次: P1-MOTION-001 か P1-SMASH-002（人間指示待ち）
```

## 検証

```bash
C:\Users\aston\tools\rojo\rojo.exe build default.project.json -o %TEMP%\brushup.rbxl
```

Studio Play: Rojo Connect 済みで F5。FightReady ON/OFF・Prompt・リング距離・LEGACY_LOBBY=true で旧ボタン復帰を**どちらか一方**試す。

---

## 別プロンプト: P1-MOTION-001（次セッション用・今は実行しない）

```text
feature id: P1-MOTION-001 のみ。正本: docs/COMBAT_MOTION_PLAY.md と Vault 51_。
CombatMotionConfig / client+server CombatMotion、ShadowStep・BagHit に gestureId、
ShadowUI・BagUI から打撃メニューボタンを外し StrikeInput（クリック・キー・パッド）を実装。
BodyMotion はフォールバック。WorldBuilder・Config 既定・FightReady は触らない。
1 セッション 1 id。rojo build PASS。progress に 5 項目（LEGACY_LOBBY=true でシャドー・バッグ確認）。
```

（上記は次チャット用。本セッションでは P1-SMASH-001 ブラッシュアップに集中すること。）