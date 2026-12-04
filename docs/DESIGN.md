# DESIGN — 技術設計（表のみ・コードは書かない）

> 状態: **2026-11-19 同期（実装と一致）。** モジュール表・Remotes 表は `src/` と `Main.server.luau` の現状。旧ロビー・シャドー・バッグ・入場は撤去済み（末尾の「撤去の記録」）。Vault `49_`・52・53・`docs/ASSET_FIRST_PIPELINE.md`。
> Luau の正本は Rojo + Git。ゲームロジックの真実は **server**。

## 1. Rojo のマッピング

`default.project.json` のとおり。

| Rojo の入口（`src/`） | Studio での置き場 | 役割 |
|---|---|---|
| `src/shared` | `ReplicatedStorage.Shared` | 型・定数・設定（両側が読む。ロジックの真実は置かない） |
| `src/server` | `ServerScriptService.Server` | **ゲームの真実**: ふっとび・ストック・試合・順位・FightReady・Loadout 保存・解禁 |
| `src/client` | `StarterPlayer.StarterPlayerScripts.Client` | 入力・UI・演出（表示と入力だけ） |

## 2. モジュールの責務（`src/` に実在するものだけ・2026-11-19）

起動の配線は `src/server/Main.server.luau`（`SafetyService.apply` → `PlayerData.init` → `GearService.init` → `WorldBuilder.build` → `FightReadyService.init` → `SmashCombatService.init` → `SmashMatchService.init`）。クライアントは `src/client/Main.client.luau`。

| 場所 | モジュール | 責務 | 関連 feature id |
|---|---|---|---|
| shared | Config | 数値・座標・文言（`GYM_PLAN`・`WORLD_CLUSTER`・`SMASH`・`INPUT`・`HELP_UI`・`REPORT_UI`・看板文言） | 全般 |
| shared | Remotes | RemoteEvent の定義（§3） | 全般 |
| shared | LoadoutTypes | Loadout の型・戦闘 4 カテゴリ・色・解禁（§4） | P0-GEAR-001/002 |
| shared | GymPlan | 図面から起こしたジムのデータ（壁・柱・開口・プロップの座標） | GYM-001/002 |
| shared | Arena | どちらのジムが遊ぶ場所か（`planPrimary`・リング・出現場所の基準） | GYM-005 |
| shared | CombatMotionConfig | 技 ID → 動き・許可リスト | P1-MOTION-001 |
| shared | MaterialCatalog | MaterialVariant 名の定数（ロジックなし・コードからはまだ参照されていない） | AST-MAT-001 |
| server | SafetyService | TextChat 無効の確認・設定 | SAFETY-001 |
| server | PlayerData | 保存（DataStore `SmashStudioProfile_v1`）・`clears`・`addClear`（試合 1 回で解禁）・`ProfileSync` | P0-GEAR-002 |
| server | GearService | 戦闘 4 カテゴリの部品をキャラに溶接（見た目だけ） | P0-GEAR-001 |
| server | PlayerState | 今の状態の表。現在は常に `lobby`（たたかいは lobby の人だけ。将来の状態のために残した） | — |
| server | WorldBuilder | 世界の組み立て（ジム躯体・照明・看板・出現場所）。`SPAWN_HERE=false` のとき Cluster 版 | GYM-005・AST-INT-201 |
| server | EnvironmentLighting | Realistic・Atmosphere | AST-LIT-201 |
| server | GymShell / GymProps / GymLights / GymArena | 図面ベースのジム: 躯体・設備プロップ・照明（実光源 8 灯以下）・モンコン台と遊び・リング印 | GYM-002〜005 |
| shared / server | WorldClock / WorldClockService / TownEvents | 福岡の「今」（サーバーの時計を日本の時間に直す）で、季節・時間帯（朝・昼・夕方・夜）・季節の行事を決める。時間帯で空と光・ジムの実光源の強さ・街の窓の灯り・屋台のちょうちんの光を切りかえ、行事の期間は飾り（山笠の飾り山と舁き山）を置く。見た目だけ。クライアントの時計・新しい Remote・保存は無い。数字は `Config.WORLD_CLOCK`（`ENABLED = false` で今までどおり） | TOWN-006 |
| server | TownScenery | 福岡の街の景色の仕上げ（海・池・川の色分け・浜の白い波・広場の床の道しるべの帯・湾の向こうの島の影）。見た目だけ（当たりなし）。数字は `Config.FUKUOKA_TOWN.SCENERY`。空の雲は `EnvironmentLighting`（`Config.LIGHTING.CLOUDS`） | TOWN-005 |
| server | GymDecor | ジムの作り込みの部品（壁の縦の目地・巾木・棚のグローブとミット・時計・ラウンドタイマー・観葉植物・給水機・ストレッチのマット・窓ぎわの明るい帯・リングのエプロンの帯）。見た目だけ（当たりなし・レイに当たらない・影なし）。位置は `GymPlan.DECOR`。`Config.GYM_PLAN.DECOR = false` で出さない | GYM-104 |
| server | GymLobbyLoader / StageColliderBuilder | Cluster 版の `GymLobby` clone・当たり専用 Part（`SPAWN_HERE=false` の代替） | AST-STU-201・AST-INT-201 |
| server | FightReadyService | FightReady トグル・ProximityPrompt・リングから離れたら OFF・`SmashState` 配信 | P1-SMASH-001 |
| server | SmashCombatService | 当たり・バンプ・ふっとび・リングアウト・ストック（サーバー権威） | P1-SMASH-002 |
| server | SmashMatchService | 180 秒・FFA 2〜4・観戦席・順位・結果・次の試合 | P1-SMASH-003/004 |
| server | CoachDummy | 1 人のときのコーチ（常に FightReady・攻撃しない・人数に数えない） | P1-SMASH-004 |
| server | BodyMotion | 「だれがどの技か」を `Motion` で全員へ伝える・向きを合わせる（動き自体は client） | P1-MOTION-001 |
| client | Main.client | 起動・`ProfileSync` 受信・`sync` 要求 | — |
| client | ClientState / UI | 状態の写し・画面部品（大きいボタン・ひらがな） | — |
| client | Hud | 下の「ロッカー」「あそびかた」「つうほう」・お知らせ（`Ui` の `notice`） | P0-SAFETY-002 |
| client | LockerUI | 戦闘 4 カテゴリの着せ替え（試合中は開けない） | P0-GEAR-001 |
| client | SmashHud | モンコン（FightReady）ボタン・ジャブ J／キック K／スマッシュ L・ゲージ・ストック・タイマー | P1-SMASH-001〜003 |
| client | SmashCamera | 試合に出ているあいだだけ俯瞰の固定カメラ | P1-SMASH-004 |
| client | SmashResult | 結果の画面（ナイスファイト！・もういちど・さんぽ） | P1-SMASH-004 |
| client | CombatMotion | `KeyframeSequence` を実行時に作って `Animator` で再生（自分は入力のその場・他人は `Motion` を受けて） | P1-MOTION-001 |

**撤去済み・存在しない**: LobbyService・LoadoutService（案のまま実装されず `PlayerData`/`GearService` が担う）・EntranceShow(Service)・BagGame・ShadowStudio・LobbyShell・FukuokaDioramaLoader（ST-B。P1-SMASH-005 で作る予定）・EntranceUI・BagUI・ShadowUI。

## 3. Remotes 一覧（実装済み。`ReplicatedStorage.SmashRemotes` の RemoteEvent・全 9 本）

クライアントから届く値は**意図**だけとし、スコア・勝敗の**生値は受け取らない**。サーバーは必ず検証する。定義は `src/shared/Remotes.luau`。

| 名前 | 方向 | 引数 | サーバーの検証 | 関連 id |
|---|---|---|---|---|
| RequestAction | C→S | action（文字列） | `Main.server` の `ACTIONS` 許可リスト（**`sync` だけ**）以外は捨てる。0.3 秒に 1 回まで。保存データを送り直す | P0-GEAR-002 |
| SetLoadout | C→S | categoryId・colorId（文字列） | `LoadoutTypes` の許可リストにあり、解禁済みの色だけ。0.15 秒に 1 回まで。拒否したら保存データを送り直す | P0-GEAR-001/002 |
| ToggleFightReady | C→S | intent（"toggle"／"sync"） | リング近傍のみ（READY_RADIUS＋許容）・0.5 秒に 1 回（`Config.SMASH.READY_TOGGLE_INTERVAL`）・試合の参加ゲート（5 人目・観戦中は拒否）・サーバーが FightReady 確定 | P1-SMASH-001/003 |
| CombatAttack | C→S | technique（"jab"／"frontKick"／"smashKick"）・gestureId（任意の文字列） | 許可リスト・PlayerState が lobby・FightReady 必須・冷却（`COMBAT.COOLDOWN`）。当たりはサーバーが決める（両者マットの上・REACH・前方）。gestureId は許可リストの検査だけ | P1-SMASH-002・P1-MOTION-001 |
| ProfileSync | S→C | snapshot（loadout・clears・introSeen。`introSeen` はもう使われない名残。landed＝当てたことのある技の印。combos＝当てたことのあるコンビの一覧〔id・name・steps・secret。本人にだけ・当てたコンビだけ・全部の数は送らない。P2-COMBO-001〕。calls＝聞いたことのある街のかけ声の一覧〔id・name・call。本人にだけ・聞いたかけ声だけ。TOWN-004〕） | — | P0-GEAR-002・P2-COMBO-001・TOWN-004 |
| Ui | S→C | event・data（**`notice` だけ**。文字列） | — | 全般 |
| SmashState | S→C | snapshot（phase・idleText・ready・readyCount・ringCenter・radius ＋ 試合の phase／endsAt／duration／fighters／participants／eliminated） | — | P1-SMASH-001〜004 |
| CombatEvent | S→C | event・data（stats＝gauge・stocks・maxStocks／hit／ringoutCredit＝ringouts・gesture（当てた技の id。ふっとばした本人にだけ・P2-FINISH-001）／ringout／matchEnd＝rank・total・ringouts・bumps・record（best・first・combo＝はじめて当てたコンビの名前・P2-COMBO-001）／combo＝name・call・first・secret（サーバーが決めたコンビの名前と号令。当てた本人にだけ・P2-COMBO-001）／comboLight＝position・gold（コンビが当たった場所の短い光。全員へ。だれのコンビか・名前・id は送らない・P2-COMBO-001）／districtCall＝call・first（サーバーが位置から決めた地区のかけ声の文。出した本人にだけ・TOWN-004）／districtLight＝position・light（かけ声の場所と光の種類。全員へ。だれのかけ声か・地区の id・技の id・文は送らない・TOWN-004）） | — | P1-SMASH-002〜004・P2-FINISH-001・P2-COMBO-001・TOWN-004 |
| Motion | S→C | userId・technique（打撃の動き。見た目だけ） | — | P1-MOTION-001 |

撤去した Remote（2026-11-19）: SkipShow・BagHit・ShadowStep・ShowEvent・BagEvent・ShadowEvent。撤去した RequestAction の値: enterShow・startShadow・goShadow・goBag・toLobby・lockerOpen・lockerClose・coach・keepGear・fightGear。

## 4. Gear Loadout のデータ形（戦闘の 4 カテゴリ。入場ガウン・マスクは 2026-11-19 に撤去）

見た目だけ。**能力値・スコア・勝率に影響させない。**

| フィールド | 型（案） | 内容 | 検証 |
|---|---|---|---|
| version | 数値 | データ形のバージョン（移行用） | サーバーが付ける |
| gloves | 色 ID | グローブ（3 色以上） | 許可リストにある ID だけ |
| kickPants | 色 ID | キックパンツ（3 色以上） | 同上 |
| anklePads | 色 ID | アンクルサポーター（2 色以上） | 同上 |
| mouthguard | （廃止） | マウスピース。LOCKER-SPIN-001（オーナー 2026-12-04「口の中で見えないので不要」）でロッカーから外した。保存データに残っていても読みこみで消える | 同上 |

- 初期値: 全員同じスターター装備（FR-5.8）。
- 保存先: DataStore `SmashStudioProfile_v1`・キー `u_<UserId>`・20 秒ごと＋退出時。使えないとき（API Services OFF 等）は待たずに入れて、その回は保存しない（SPEC §8 #18）。
- 解禁: **試合（コーチとの練習も）を 1 回終えると `clears` +1**（`PlayerData.addClear`）。無料解禁だけ。進行データは `clears`（数）で持ち、`LoadoutTypes.isUnlocked(entry, clears)` で判定。
- 入れないもの: 本名・学校・SNS ID・自由入力の文字列。

## 5. 入場シーンの同期【撤去 2026-11-19】

入場シーンは撤去した（旧 `EntranceShow`・`ShowEvent`・`SkipShow`）。再開するときは P1-ENT-001/002（deferred）から設計し直す。

## 6. セキュリティ

| 項目 | 方針 |
|---|---|
| サーバー権威 | スコア・勝敗・進行・解禁はサーバーが確定。クライアントの値を信じない |
| 秘密情報 | Luau に API キー・Webhook・秘密を書かない |
| HttpService | MVP では使わない（`src/` に無いことを grep で確認済み） |
| TextChat | 無効または定型文のみ（SAFETY-001） |

## 7. Studio で人間が行う作業（要確認）

ジム・照明・看板・コライダーは**実行時にコードが作る**（Rojo 管理）。Studio に保存されるのは `ReplicatedStorage.Assets.GymProps`（Blender 由来のプロップのテンプレート）など Rojo 管理外のものだけ（差分が分断されるのでメモを `progress.md` に残す）。TextChat 設定は place の保存設定でも無効にしてある（保存バージョン 60）。

## 撤去の記録（2026-11-19・人間の指示）

初期実装の **旧ロビー・入場（EntranceShow/UI）・シャドー（ShadowStudio/UI）・パワーバッグ（BagGame/UI）は撤去した**。この文書の FR-1（ロビー）・FR-2A/2B（バッグ・シャドー）・FR-6（入場）・§2 画面遷移・RequestAction の goShadow/goBag/enterShow/toLobby/startShadow/coach/keepGear/fightGear・Remote の SkipShow/BagHit/ShadowStep/ShowEvent/BagEvent/ShadowEvent・`Config.WORLD_CLUSTER` の LEGACY_LOBBY/SPAWN_IN_CLUSTER の記述は、**撤去済みの履歴**として読む。今の遊びは、図面ベースのジム（Vault 52/53）の「たたかい・試合・コーチ」だけ。ロッカー（着せ替え）は残した（装備は戦闘の 4 種。入場ガウン・マスクは外した）。装備の解禁は「試合（コーチとの練習も）を 1 回終える」で（`PlayerData.addClear`）。
