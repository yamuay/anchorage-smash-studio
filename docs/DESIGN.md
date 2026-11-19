# DESIGN — 技術設計（表のみ・コードは書かない）

> 状態: **素材起点追記（2026-11-18）。** L1〜L3 アセット層と SMASH モジュール分離。Vault `49_`・`docs/ASSET_FIRST_PIPELINE.md`。
> Luau の正本は Rojo + Git。ゲームロジックの真実は **server**。

## 1. Rojo のマッピング

`default.project.json` のとおり。

| Rojo の入口（`src/`） | Studio での置き場 | 役割 |
|---|---|---|
| `src/shared` | `ReplicatedStorage.Shared` | 型・定数・設定（両側が読む。ロジックの真実は置かない） |
| `src/server` | `ServerScriptService.Server` | **ゲームの真実**: スコア・勝敗・Loadout 保存・入場シーンの同期 |
| `src/client` | `StarterPlayer.StarterPlayerScripts.Client` | 入力・UI・演出（表示と入力だけ） |

## 2. モジュールの責務（要確認 — 実装前に確定）

| 場所 | モジュール（案） | 責務 | 関連 feature id |
|---|---|---|---|
| shared | Config | 定数（1 ラウンドの長さ・並列入場人数など） | 全般 |
| shared | LoadoutTypes | Loadout の型・カテゴリ ID・色 ID（下の §4） | P0-GEAR-001〜003 |
| server | LobbyService | スポーン・チュートリアルの進行・ミニゲーム入口 | P0-LOBBY-001/002 |
| server | LoadoutService | Loadout の検証・DataStore 保存・アバターへの反映 | P0-GEAR-001〜003 |
| server | EntranceShowService | 入場シーンの進行・並列入場の位置同期 | P1-ENT-001/002 |
| server | BagGame | POWER BAG: 近接・クールダウン・得点・60 秒セッション・結果（点は保存しない） | P1-BAG-001/002 |
| server | ShadowStudio | SHADOW STUDIO: 3 周 9 ステップの進行・完了フラグ（§8-8） | P1-SHADOW-001 |
| server | EnvironmentLighting | Realistic・Atmosphere（**AST-LIT-201**。既存） | AST-LIT-201 |
| server | LobbyShell | ロビー不透明壁・天井灯（**AST-LIT-201**。既存） | AST-LIT-201 |
| server | GymLobbyLoader | `ReplicatedStorage.Assets.GymLobby` を clone・PivotTo | AST-STU-201 |
| server | StageColliderBuilder | リング床・KillPlane・観戦席・モンコン Prompt 用 **透明当たりのみ** | AST-INT-201・P1-SMASH-001〜003 |
| server | FukuokaDioramaLoader | `Assets.FukuokaDiorama` clone・ST-B 写経 | AST-STU-301・AST-INT-301 |
| server | FightReadyService | FightReady トグル・ProximityPrompt 連動 | P1-SMASH-001 |
| server | SmashMatchService | 180 秒タイマー・ストック・結果集計（002 と分割可） | P1-SMASH-003 |
| server | SmashCombatService | Hitbox・バンプ・KB・リングアウト（サーバー権威） | P1-SMASH-002 |
| server | BodyMotion | パンチ・キック・ガードの見た目の動き（得点に関係しない） | P1-BAG-001・P1-SHADOW-001 |
| server | SafetyService | TextChat 設定の確認・定型文のみの強制 | SAFETY-001 |
| client | LobbyUI / LockerUI / EntranceUI / MiniGameUI | 表示と入力だけ | 各 id |

要確認: クライアントとサーバーのモジュール名・分割の粒度（実装者と合意）。

## 3. Remotes 一覧（実装済み。`ReplicatedStorage.SmashRemotes` の RemoteEvent）

クライアントから届く値は**意図**だけとし、スコア・勝敗の**生値は受け取らない**。サーバーは必ず検証する。定義は `src/shared/Remotes.luau`。

| 名前 | 方向 | 引数 | サーバーの検証 | 関連 id |
|---|---|---|---|---|
| RequestAction | C→S | action（文字列） | 許可リスト（sync・enterShow・startShadow・goShadow・goBag・toLobby・lockerOpen・lockerClose・coach・keepGear・fightGear）以外は捨てる。アクションごとに 0.3 秒に 1 回まで。状態（lobby／show／bag／shadow）を確認 | P0-LOBBY-002・P1-ENT-001・P1-SHADOW-001 |
| SetLoadout | C→S | categoryId・colorId（文字列） | `LoadoutTypes` の許可リストにあり、解禁済みの色だけ。0.15 秒に 1 回まで。拒否したら保存データを送り直す | P0-GEAR-001〜003 |
| SkipShow | C→S | なし | 入場中の本人だけ。0.3 秒に 1 回まで | P1-ENT-001 |
| BagHit | C→S | technique（"punch"／"kick"） | 文字列の検査・バッグから水平に 12 studs 以内（近接 8＋余裕 4）・クールダウン 0.8 秒（厳守）・セッション中のみ。**時刻・点は受け取らない** | P1-BAG-001 |
| ShadowStep | C→S | technique（"jab"／"kick"／"guard"） | 文字列の検査・おてほんの間は無視・今のステップと違えば「こっちだよ」を返すだけ | P1-SHADOW-001 |
| ProfileSync | S→C | snapshot（loadout・clears・bestScore・introSeen） | — | P0-GEAR-002 |
| ShowEvent | S→C | event・data（joined／walk／emote／spot／hero／finish／skipped） | — | P1-ENT-001〜002 |
| BagEvent | S→C | event・data（session／hit／end／closed） | — | P1-BAG-001/002 |
| ShadowEvent | S→C | event・data（start／step／hint／stepDone／complete／closed） | — | P1-SHADOW-001 |
| Ui | S→C | event・data（notice／openLocker） | — | P0-LOBBY-002 |
| ToggleFightReady | C→S | intent（"toggle"／"sync"） | リング近傍のみ（READY_RADIUS＋許容）・0.5 秒に 1 回（Config.SMASH.READY_TOGGLE_INTERVAL）・サーバーが FightReady 確定 | P1-SMASH-001 |
| SmashState | S→C | snapshot（phase・idleText・ready・readyCount・ringCenter・radius。003 以降に timeLeft・参加者の stocks を足す） | — | P1-SMASH-001〜004 |
| CombatEvent | S→C | event・data（stats＝gauge・stocks／hit／ringoutCredit／ringout／eliminated。003 以降に respawn・matchEnd） | — | P1-SMASH-002〜003 |
| CombatAttack | C→S | technique（"jab"／"frontKick"／"smashKick"） | 許可リスト・PlayerState が lobby・FightReady 必須・冷却（Config.SMASH.COMBAT.COOLDOWN）。当たりはサーバーが決める（両者マットの上・REACH・前方） | P1-SMASH-002 |

## 4. Gear Loadout のデータ形

見た目だけ。**能力値・スコア・勝率に影響させない。**

| フィールド | 型（案） | 内容 | 検証 |
|---|---|---|---|
| version | 数値 | データ形のバージョン（移行用） | サーバーが付ける |
| gloves | 色 ID | グローブ（3 色以上） | 許可リストにある ID だけ |
| kickPants | 色 ID | キックパンツ（3 色以上） | 同上 |
| anklePads | 色 ID | アンクルサポーター（2 色以上） | 同上 |
| mouthguard | 色 ID | モンコン（2 色以上） | 同上 |
| entranceRobe | 色 ID | 入場ガウン（2 色以上） | 同上 |
| entranceMask | 色 ID | 入場マスク（2 色以上。モンコンとは別） | 同上 |

- 初期値: 全員同じスターター装備（FR-5.8）。
- 保存先: DataStore（要確認: キー名・保存タイミング・失敗時の扱い）。
- 解禁: ミニゲームクリア等の無料解禁だけ。解禁済みの一覧は進行データ（要確認）に持つ。
- 入れないもの: 本名・学校・SNS ID・自由入力の文字列。

## 5. 入場シーンの同期（要確認）

| 項目 | 内容 |
|---|---|
| 並列入場 | 最大 4 人。位置はサーバー同期 |
| スキップ | 本人だけ飛ばせるか・他の人の演出に影響するか（要確認） |
| エモート | 定型 2〜3 種（定義は shared の定数） |

## 6. セキュリティ

| 項目 | 方針 |
|---|---|
| サーバー権威 | スコア・勝敗・進行・解禁はサーバーが確定。クライアントの値を信じない |
| 秘密情報 | Luau に API キー・Webhook・秘密を書かない |
| HttpService | MVP では使わない |
| TextChat | 無効または定型文のみ（SAFETY-001） |

## 7. Studio で人間が行う作業（要確認）

スポーン・コライダー・ライト・UI レイアウト・ロッカールームの配置・TextChat 設定の確認。Studio の配置は Rojo 管理外（差分が分断されるのでメモを `progress.md` に残す）。

## 撤去の記録（2026-11-19・人間の指示）

初期実装の **旧ロビー・入場（EntranceShow/UI）・シャドー（ShadowStudio/UI）・パワーバッグ（BagGame/UI）は撤去した**。この文書の FR-1（ロビー）・FR-2A/2B（バッグ・シャドー）・FR-6（入場）・§2 画面遷移・RequestAction の goShadow/goBag/enterShow/toLobby/startShadow/coach/keepGear/fightGear・Remote の SkipShow/BagHit/ShadowStep/ShowEvent/BagEvent/ShadowEvent・`Config.WORLD_CLUSTER` の LEGACY_LOBBY/SPAWN_IN_CLUSTER の記述は、**撤去済みの履歴**として読む。今の遊びは、図面ベースのジム（Vault 52/53）の「たたかい・試合・コーチ」だけ。ロッカー（着せ替え）は残した（装備は戦闘の 4 種。入場ガウン・マスクは外した）。装備の解禁は「試合（コーチとの練習も）を 1 回終える」で（`PlayerData.addClear`）。
