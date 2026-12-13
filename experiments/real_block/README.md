# 実物大の街の試作（TOWN-018）— 今のゲームには入らない

計画: [docs/proposals/REAL_TENJIN_BLOCK_2026-12-01.md](../../docs/proposals/REAL_TENJIN_BLOCK_2026-12-01.md)

- ここのコードは **`default.project.json` に入っていない**。今のゲーム（place 99163873058291）には入らない
- 動くのは、Workspace の属性 `RealBlockTest = true` で、**(1)** Studio で開いた PlaceId 0 のローカルのファイル、または **(2)** オーナーが認めた非公開の実機テスト用の place（その番号を属性 `RealBlockPhonePlaceId` に書く・**Git には書かない**）のときだけ。今のゲームの place では、必ず止まる（計画の 16 章）
- `client/` は、その place で重さを画面に出す（保存も送信もしない）。体験を作る・公開のボタンを押すのは、OK のあとにオーナーがする
- 今の街のモジュール・属性（`Town*`・`Hall*`・`Traffic*`）・保存・Remote は使わない

- 2026-12-01 に、試作のファイルを開いただけで Rojo のプラグインが今のゲームのサーバー（ポート 34872）へ自動でつながり、**ゲームのコードがこの place に入った**（Play はしていない・`src/` は変わっていない）。次の 3 つで防ぐ:
  1. `default.project.json` の `servePlaceIds`（今のゲームの place だけ）。2026-12-01 に Rojo を起動し直し、試作のファイル（PlaceId 0）を開くと、プラグインが「つなげる place ではない」と断ることを確かめた（自動でつながる場合。手で Connect を押した場合は NOT RUN）。**試作の place では Connect を押さない**
  2. 試作のサーバーと、部品を読みこむスクリプトは、ゲームのコード（`Server`・`Shared`・`Client`）があると止まる。ゲームのコードそのものは止められないので、**見つけたら Play しない**
  3. 開いたら、いちばん先に下の 3 を確かめる
- ゲームのコードが入っていたら、**つながったまま消さない**（両方向の同期だと、PC の元のファイルが消えるおそれがある）。保存せずに Studio を閉じる

## 使い方（段階 A・B）

1. `rojo build experiments/real_block/real_block.project.json -o build/real_block.rbxl`（`build/` は Git に入らない）
2. **できたローカルのファイルだけ**を別の Studio で開く（今のゲームを開いている Studio の place に入れない・公開しない）
3. **Play の前に確かめる**: `game.PlaceId` が 0・`ServerScriptService.Server`／`ReplicatedStorage.Shared`／`StarterPlayerScripts.Client` が無い・Rojo のプラグインがつながっていない。1 つでもちがえば、保存せずに閉じる
4. Edit で `assets/studio/build_real_block.luau` を流す（窓の部品を読みこみ、`ReplicatedStorage.RealBlockAssets` を作る）
5. Play で測る。Workspace の属性 `RealBlockStage` が `B`（今の設定）なら建物 1 棟と通り、`A` なら段階 A の測る台、`C` なら段階 C の約 50 m の通り（新しい部品がないときは、ない部品を知らせて、ほかを組み立てる）、`J` なら 1/13 の、ランドマークとビルを飛び回る街（3 段ジャンプつき。先に Edit で `assets/studio/build_real_landmarks.luau` も流す。軽いビルの部品がないときは色の箱が出る・計画の 20・21 章）。窓の数は Workspace の属性 `RealBlockColumns`・`RealBlockRows`（境界に入る数まで。A は 15 列 × 10 行、B は 14 列 × 9 行。多いときは、へらして警告を出す）

- 窓が灰色のまま（画像が出ない）で、Output に画像の読みこみの失敗が出ていたら、**保存せずに Studio を開き直して**、3 からやり直す（2026-12-01 は、これで出た。原因は、失敗した読みこみが残っていたことだと思われるが、確かめていない）
- 重さを測るときは、`Lighting.GlobalShadows` が true（今のゲームと同じ）で、同じ視点で 8 秒以上待ってから、条件を交ごに 3 回くり返す。**影の数は、始めのうちふえ続ける**ので、1 回だけの値で比べない

## 1 倍と 13 倍の切りかえ（METAVERSE-SIZE-001・段階 A・B・C だけ）

設計書「実寸の福岡メタバース 設計案」の 3 章・6 章の 1（Ryota 2026-12-13「1倍と13倍の2段階でよいです」・「小から始めて中へ」）。結果は計画の 43 章。

- ボタン「大きく／小さく」（スマホはジャンプのボタンの左上・パソコンは右下で Q）。大きくなるのは 1.5 秒、小さくなるのは 1 秒
- **決めるのはサーバー**（`server/SizeService.luau`）。クライアントは `RealBlock.RealBlockSize` に `"toggle"` の 1 語だけを送る。連打は 0.6 秒に 1 回まで・変わっている間は受けない
- 大きくなる前に、サーバーが足もとを固定して 13 倍の体のあきを調べる（`shared/SizeRules.luau`）。入らなければ断り、ボタンが灰色で「ここでは せまいよ」。調べる四角のはばは、かべに当たる部品（HumanoidRootPart・胴）のはば × 1.3。腕は数えない（13 倍の腕まではば 46 studs は、実寸の車道 40 studs に入らないため）
- 13 倍: 歩く速さ 57.6（1 倍の 3.6 倍）・ジャンプ 93.6 studs（体に合わせて 13 倍。3 段ジャンプも同じ高さずつ）・カメラの遠さも 13 倍
- 地面のゆれは本人の画面だけ（`Humanoid.CameraOffset`）。足音は 13 倍の人ごとに Audio API（`AudioPlayer` → `AudioEmitter`）で、120 studs から 900 studs までで小さくなる。音は Roblox に入っている `rbxasset://sounds/action_jump_land.mp3`（アップロードなし）
- 歩く体はみんな当たりの組 `RealBlockWalkers` で、おたがいにすりぬける
- **アニメーションの直し**: ScaleTo で 13 倍にすると、関節（AnimationConstraint）のアニメーションの移動が 13 × 13 倍になり、足が床の下に沈んだ。どのクライアントも、大きさが 1 でない体の関節の移動だけを、毎コマ大きさで割っている（`client/SizeClient.luau`）。Roblox がこれを直したら外す
- 戦いは下の「HP と戦い」（METAVERSE-HP-001）
- 足音は、根っこ（HumanoidRootPart）の水平の速さ（8 studs/秒より上）と、足の下の床（下向きのレイ）で決める。ほかの人の 13 倍でも鳴る（Codex PR #337 P2。前は MoveDirection で、ほかの人の画面では 0 のままだった）
- アニメーションの直しは、Animator が評価したコマだけ。前のコマにこちらが書いた Transform と同じなら、そのコマは割らない（Codex PR #337 P2。評価を省いたコマで 2 回割っていた）
- このとき 3 段ジャンプ（`client/AirJump.luau`）も段階 A・B・C で動く（前は段階 J だけ）
- 街のふち（当たりの部品ぜんぶの外わくのすぐ外）に、見えない当たりだけのかべ（高さ 2000・`EdgeWall1〜4`・`server/init.server.luau` の `finish`）を立てる。13 倍で W を押したままジャンプしても、街の外へ落ちない。カメラのよけと 13 倍のあきの調べには入れない（CanQuery = false）。段階 J には立てない

## HP と戦い（METAVERSE-HP-001・段階 A・B・C だけ）

設計書の 6 章の 3（Ryota 2026-12-13 13:19「オッケーです。進めて。ジムを出ると、プレイヤーは1倍サイズから始まるようにして」）。決めるのはサーバー（`server/FightService.luau`）。数は `RealBlockSpec.FIGHT`。**本編の SmashCombatService・今の街・リングは使わない・変えない**。

- 「たたかう」ボタン（パソコンは R）を着けた人どうしだけ当たる。着けた人の頭の上に赤い輪（本編のモンコンのかわり）。技は パンチ（Z）・キック（X）・ハイキック（C）。数字は本編の `Config.COMBAT` を写した値
- HP 100 はサーバーの別の値（Player の属性 `RealBlockHP`）。`Humanoid.Health` はさわらない。自分の HP は左上の緑の帯（たたかう中だけ）、相手の HP は最後に打ち合った相手の頭の上に 5 秒（自分の画面だけ）
- ダメージ = 技の数字 × 自分の攻め ÷ 相手の守り（1 倍 1.0 / 1.0・13 倍 攻め 1.9 / 守り 1.3）。ふっとびは本編の P2-FLY-001 の式（街の値）で、ゲージのかわりに 100 − HP、それに「攻め ÷ 守り」（1.3 まで）をかける
- 技がとどく距離 = 本編の REACH × 打つ人の大きさ ＋ 1 ×（相手の大きさ − 1）。13 倍は技の出始めが 0.45 秒おそい
- たたかう中の 13 倍は 25 秒まで → そのあと 40 秒は 1 倍。「大きく」ボタンのまわりの 12 この点で見せる（数字は出さない）。当てられて 8 秒と、たたかう中の相手が技のとどく所にいる間は大きくなれない（「いまは 大きく なれないよ」）。この 2 つは、自分がたたかうを外していても調べ、8 秒は UserId ごとに持つ（「やめる→大きく→たたかう」や入り直しですりぬけない）
- 足もとねらい: 1 倍の子が 13 倍のひざ（体の高さの 3 割）より下に 6 秒で 3 回当てると、相手は 1 秒よろけて 1 倍にもどる（そのあと 40 秒は 1 倍）。足のまわりの黄色い輪が 1・2・3 とふえる。よろけのあとの歩く速さは、よろける前の値ではなく、いまの大きさのふつうの速さ（`SizeService.restoreMotion`）にもどす（縮む途中は速さが一時 0 なので）
- HP 0（ひと休み）: 本人の画面だけ「ひと休み！」、みんなには白いけむりだけ。2 秒で出現場所へ（`LoadCharacter`・新しい体は 1 倍）、たたかうは外れ、3 秒は当たらない。ひと休みさせた子は、その相手に 180 秒当てられない。守られた子には「もう一回」のボタン（押すと解ける）。守りは UserId ごとに持ち、どちらかが出て入り直しても消えない（外れるのは 180 秒か「もう一回」だけ）
- 回復: 街なかではしない。出現場所のまわり（半径 30 studs の「あんしん区画」・地面の緑の点線）でたたかうを外すと 3 秒で 100。あんしん区画では、だれも当たらず、大きくなれない
- 命中のときにも、サーバーが あんしん区画・たたかう・守り・もどったあとの 3 秒 を確かめる。名前・数・順位は、だれにも送らない
- **ジムの出口**: 出現場所の西 23 studs の門（「ジムの出口」の札）。中にいる間は 1 倍（13 倍でも、大きくなる途中でも、すぐ 1 倍）で、大きくなれない。試作の place にはジムがないので、ここを「ジムから街へ出た所」として確かめる
- 2 人の確かめ: `tests/hp_test.server.luau` と `tests/hp_test.client.luau`（`real_block.project.json` には入らない）。使うときだけ place に入れ、Edit から `StudioTestService:ExecuteMultiplayerTestAsync(2, "hp-test")`。保存の前に消す

### 本編に入れるときのフック（本編のコードは、この段では変えていない）

**ジムを出たら 1 倍から**（Ryota 2026-12-13）: `SizeService.resetNow(player)`（すぐ 1 倍・大きくなる途中も取り消す）を、本編の次の所から呼ぶ。

| いつ | 本編の場所（2026-12-13 の main） |
|---|---|
| ジムの扉・ホールから街へ出た | `src/server/StreetFightService.luau` の 203 行目あたりの見回りで、`inTown(player)` が false → true に変わった時（`Arena.inTown`。ホールは `FukuokaTown.luau` の 412 行目の決まりで街に入らない） |
| ひと休みでもどった・出直した | 出現場所はジムの前なので、体が新しくなる（`CharacterAdded`）時に 1 倍から。HP 0 では `Humanoid.Health` を 0 にせず `LoadCharacter` |

ほかに、`SizeService.forceNormal(player)`（すぐ 1 倍へ）と `SizeService.setLocked(player, true/false)`（Player の属性 `RealBlockSizeLocked`。true の間は「いまは かえられないよ」で断る）を、次の所から呼ぶ:

| いつ | 本編の場所（2026-12-13 の main） | 呼ぶもの |
|---|---|---|
| 街からジムに入った | `Arena.inTown(位置)` が false になった時。今は `src/server/StreetFightService.luau` の 203 行目あたりで、毎回の見回りで `inTown` を見ている | `forceNormal` → `setLocked(true)`。街にもどったら `setLocked(false)` |
| ジムのコーチとのスパーを始める | `src/server/SmashMatchService.luau` の 324 行目 `SparCoach.start({...})` の直前 | `forceNormal` → `setLocked(true)`。スパーが終わったら `setLocked(false)` |
| 街のスパーを始める | `src/server/TownSparService.luau` の 340 行目 `startFight` の始め | 同じ |
| モンコンを着けた・外した（次の段） | `src/server/MongkolService.luau` | 25 秒・40 秒の時計（`SIZE.COMBAT`） |

リングの凍結値 S1〜S8 と今の街の FR-2C.8 は変えない（設計書 4 章）。本編に入れるときは SPEC に実寸の街の行を足し、オーナーの承認をもらってから。
