# 打撃「ならうプレイ」— 実装正本（短縮）

Vault 詳細: `obsidian/…/アンカレ・スマブラ/要件_設計/51_パンチキック_エモート同期プレイ設計.md`

## 要点

- **やめる**: シャドー／バッグの **打撃成功用 UI ボタン**を主入力にすること
- **やる**: 入力（クリック・キー・ストライクパッド）→ **クライアントで CombatMotion を先に再生** → `ShadowStep` / `BagHit`（`gestureId` 付き）
- **入場 FR-6**: `PlayEmote`（cheer / wave / dance2）はそのまま

## モジュール

| ファイル | 役割 |
|----------|------|
| `src/shared/CombatMotionConfig.luau` | 技 ID・任意 AnimationId・フォールバック |
| `src/client/CombatMotion.luau` | ローカル再生・送信前チェック |
| `src/server/BodyMotion.luau` | 他プレイヤー向け: `Motion`（userId・技）を全クライアントへ送るだけ |

既存 `BodyMotion.luau` は、動きを再生せず「だれがどの技か」を全クライアントへ送るだけ（Remote `Motion`）に変えた（下の「実装メモ」）。

## 入力（MVP）

| 技 | PC | モバイル |
|----|-----|----------|
| jab / punch | 左クリック or Z | 画面の「ジャブ（パンチ）」ボタン |
| kick | X（バッグは E も） | 画面の「キック」ボタン |
| guard | C | 画面の「ガード」ボタン |

スマホは画面のボタンがストライクパッドの代わり（常に出る）。パソコンで従来のボタンも出すかは `Config.INPUT.ALLOW_FALLBACK_STRIKE_BUTTONS`（既定 true）。左クリックは `Config.INPUT.CLICK_JAB`。

`Config.INPUT.ALLOW_FALLBACK_STRIKE_BUTTONS` で従来ボタンを任意表示。

## Remote

- `ShadowStep(technique, gestureId)`
- `BagHit(technique, gestureId)`

サーバー: 既存検証 + `CombatMotion.play` で複製。

## feature id

**P1-MOTION-001**（Shadow/Bag UI 改修より先）

## SPEC 差分（未コミット・要 Cursor 反映）

- FR-2A.1 / FR-2B.1: 成功・加点は「打撃エモート + 正しい技」
- §8 #9: ボタン単体成功を削除

## 実装メモ（2026-11-19・P1-MOTION-001）

- 新しい R15 キャラクターは関節が `Motor6D` ではなく **`AnimationConstraint`**（C0 は読み取り専用・Transform はアニメーションが毎フレーム上書き）。従来の「C0 を回す」方式では**何も動かない**ことが分かったので、`KeyframeSequence` を実行時に作って `Animator` で再生する方式にした（`src/client/CombatMotion.luau`。外部のアニメーション素材は使わない）。どちらのキャラクターにも効く。
- 自分は入力のその場で先に再生。他の人はサーバーの `Motion`（userId・技）を受けて、各クライアントがその人のキャラクターで再生する。自分宛ての知らせは、同じ技を直前に先行再生していれば重ねない。
- `gestureId`（`ShadowStep`・`BagHit`・`CombatAttack` の第 2 引数）は許可リストの検査だけ。技の判定・得点・当たりは今までどおり `technique` とサーバーが決める。
- 色のついた UI パネル（`UI.frame`）は `Active=true`：空白のクリックが世界（ジャブ）へ通らない。
