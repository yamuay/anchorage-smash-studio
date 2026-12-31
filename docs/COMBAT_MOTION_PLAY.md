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

## P1-MOTION-002 — キックボクシングの技を増やす（2026-11-23）

> オーナーの指示（2026-11-23 08:17 JST）「パンチはジャブ、ストレート、フック、アッパー、ワンツー、その他コンビネーションも追加。キックはミドル、ロー、ハイ、前蹴り、膝蹴りを追加。エモートもそれぞれのアクションに合わせる」。

**凍結値は変えない**: 強さの区分は今までどおり 3 つ（`jab`・`frontKick`・`smashKick`）。ダメージ・ふっとび・届く距離・発生・連打の間隔（G1b S8・`Config.SMASH.COMBAT`）はそのままで、区分ごとに「見た目の技」（gesture）を増やした。技ごとに強さを変える場合は G1b の正式な改訂が要る（今回はしない）。

| ボタン（区分） | 出る技（続けて押すと順に） | 当たる瞬間 |
|---|---|---|
| パンチ J（jab） | ジャブ（左）→ ストレート（右）→ フック（左の横）→ アッパー（右の下から）※オーナーの指示 2026-11-23 | 0.08 秒 |
| キック K（frontKick） | ローキック → ミドルキック → まえげり。相手がすぐ近く（4 studs 内）なら ひざげり | 0.15 秒 |
| ハイキック L（smashKick） | ハイキック | 0.3 秒 |

- 0.9 秒（`COMBO_WINDOW`）より間があくと最初に戻る。コンビネーション名を画面の上に出す: ワンツー／ワンツー・フック／フルコンビネーション／ワンツー・ロー／ワンツー・ハイ／ワンツー・ひざ／ジャブ・ハイ／フック・ロー／ロー・ハイ／キックコンビネーション（`CombatMotionConfig.COMBOS`）。
- 当たった人は のけぞる（軽い・重い）。見た目だけ。コーチは体のつくりが違うので動かない。
- **サーバー権威**: クライアントは `(technique, gesture)` を送る。サーバーは `CombatMotionConfig.gestureFor` で「gesture がその区分に入っているか」を許可リストで確かめ、合わなければ捨てる。当たり・ゲージは technique だけで決める。動きは `Motion(userId, gesture)` で全員に伝え、各クライアントが再生する。
- クライアントの連打の間隔をサーバーの `COOLDOWN` に合わせた（受け付けられない入力で動きやコンビネーションが進まない）。
- 動きのキーフレームは `src/client/CombatMotionSpecs.luau`（関節の向きは Studio で手足の位置を測って確かめた）。ひじ打ちは入れない。

### 公開環境の動き（アニメーション素材・2026-11-23）

- Codex A1 の blocker: `RegisterKeyframeSequence` の一時 ID は Studio の中でしか使えない。オーナーの承認（「アニメーションはアップロードしてよいです」）で、技 9 種と当たったときの動き 2 種を Animation 素材としてアップロードした（作成者はオーナーのアカウント・審査はすべて Approved）。ID は `CombatMotionConfig.ANIMATION_IDS`。
- 元データは `assets/animations/src/<名前>/<名前>.model.json`（Rojo の形式）と `assets/animations/<名前>.rbxm`。`CombatMotionSpecs.luau` を変えたら `python scripts/gen-animation-models.py` で作り直し、**新しくアップロードして ID を差し替える**（同じ ID は自動では変わらない）。
- ID が無い動きは Studio の中だけ一時 ID で再生し、公開環境では動かない（当たり・画面の表示はそのまま）。起動時に `ContentProvider:PreloadAsync` で先に読み込む。
- クライアントの連打の間隔をサーバーと同じ数え方（どの区分でも最後の攻撃から `COOLDOWN[区分]`）にした（Codex A1 #6）。

## P1-MOTION-005 — 動きを本物のキックボクシングに近づける（2026-11-29）

> オーナーの指示（2026-11-29・コーディネーター経由）: パンチとキックの動きの質が低い。実際のキックボクシングに近づける。左右（ジャブ左・ストレート右・フック左・アッパー右）・コンボ・ダメージは今のまま。

- **変えたのは見た目だけ**。当たる瞬間（0.08・0.15・0.3 秒）・連打の間隔・届く距離・強さ・技の順番・Remote・保存は変えていない。いちばん伸びるキーを `WINDUP` と同じ時刻に置いた。
- **作り方**: `scripts/combat_motion_poses.py` に、キーごとの腰の場所と向き・胸の向き・手足の行き先を書き、関節の角度を計算する（逆運動学）。結果は `src/client/CombatMotionStrikes.luau`（手で書きかえない）。足を床に付けたまま腰を回すため。
- **技の形**: 構えから始まり構えで終わる。パンチは腰 → 肩の順に回し、打たない手はほおの横。ストレートとアッパーは後ろ足、フックは前足のかかとを返す。回し蹴りは軸足のつま先を開き、腰を回しきり、上体を後ろへ逃がして、ひざをたたんで戻る。前蹴りはひざをかかえてから押す。ひざ蹴りは引きよせて腰を前へ。ひじ打ちは入れない・ひざ蹴りは胴の高さまで。
- **構え**: 技のあと `STANCE_HOLD`（1.2 秒）だけ構えを続ける（`stance` は全身・`stanceMove` は歩いているとき用で胸から上だけ）。技より弱い優先度で下に流しておき、技が終わると構えが見える。礼・ガッツポーズなどのときは止める。
- **歩きながらのパンチ**: 足の動き（`jabLegs` など 4 個）を別にし、動いているときは出さない。キックは今までどおり全身。
- **戻りのなめらかさ**: キーの 3 つ目が `"S"` なら `CubicV2`・`InOut`。打つところは同じ速さ（`"L"`）。
- **作り直す手順**: `python scripts/combat_motion_poses.py` → `python scripts/gen-animation-models.py` → オーナーの承認のあとアップロード → `ANIMATION_IDS` を差し替える。2026-11-29 に 15 個をアップロードし（審査はすべて Approved）、ID を差し替えた。前の技 9 種の ID は `ANIMATION_IDS` の各行に書いてある。

## MOTION-BIO-001 — 打つ・当たる・吹っ飛ぶ動きを、敵も味方も同じ 12 の要素で作り直す（2026-12-31）

> オーナーの指示（2026-12-31）「パンチやキックのエモートや吹っ飛びも敵味方関係なく以下のようにブラッシュアップしてください」と 12 の要素。

**変えたのは見た目だけ**。当たる秒（0.08・0.15・0.3）・連打の間隔・強さ・飛ぶ距離・動けない秒・保存・画面の文は変えない。

| 要素 | この作りでは |
|---|---|
| Motion Capture | **本物の記録は使っていない**（使ってよいと確かめられたデータが無かった）。代わりに、回しげりの研究の順番（腰 → ひざ → 足首）に合わせて計算した |
| Biomechanics / Kinetic Chain | 足 → 腰 → 胸 → 手足の順に、時間をずらして動かす（`CHAIN` の lead） |
| Inverse Kinematics | 1 秒 40 コマで手足の行き先から関節を計算。ゲームの中では `client/CombatIK`（IKControl）が足と手足の先を少し直す |
| Hip Rotation / Weight Transfer | 腰の向きと場所をキーごとに決め、打つ前にためて、打つ時に前の足へ移す |
| Foot Pivot / Foot Planting | つま先の付け根を軸にかかとを返す（`Plant`）。付けた足は動かさない |
| Joint Constraints | ひじ・ひざ・足首・首・腰は `LIMITS` の中だけ |
| Follow-through | 当たったあとも腰と胸が少し回る。吹っ飛びは、頭と手足がおくれてついてくる |
| Animation Blending | 動きごとのつなぎの秒（`fadeOf`）。神さまは腰から先に、ひじを最後につなぐ（`GodShadow.chain`） |
| Guard Recovery | どの技・のけぞり・着地も、構えの形で終わる |

- **データは 1 つ**: `scripts/combat_motion_poses.py` → `CombatMotionStrikes.luau`。プレイヤー・コーチ・ナカマルは Animation 素材、大きな神さま・小さい神さまは `client/MotionClips` で同じデータを読む。大はにわは部品が 6 つだけなので、同じ考え方の動きをコードで書いた（ひねっても足は地面の同じ所）。
- **吹っ飛び**: 動けない時間が 0.35 秒以上なら、前から = `flyBack`・後ろから = `flyFront`・回る時 = `flyTuck`。操作がもどると `land`（ひざで受けてガードへ）。短い時は `hitLight`・`hitHeavy` だけ。
- **CombatIK**: 自分と、カメラの近くの 4 体まで。大きな体（2 倍より大きい）は使わない。頭はねらわない。`CombatMotionConfig.IK.ENABLED = false` で切れる。
- **数の確認**: `python scripts/test-combat-motion.py`（足のすべり・床へのめりこみ・当たる秒・動く順番・関節のはんい・コマの間のとび・終わりの構え）。
