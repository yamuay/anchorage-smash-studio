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
- 戦いはまだない。`RealBlockSpec.SIZE.COMBAT`（攻め 1.9・守り 1.3・モンコン中の 13 倍 25 秒 → 1 倍 40 秒・当てられて 8 秒）は数の置き場だけで、どこからも読まない
- このとき 3 段ジャンプ（`client/AirJump.luau`）も段階 A・B・C で動く（前は段階 J だけ）
- 街のふち（当たりの部品ぜんぶの外わくのすぐ外）に、見えない当たりだけのかべ（高さ 2000・`EdgeWall1〜4`・`server/init.server.luau` の `finish`）を立てる。13 倍で W を押したままジャンプしても、街の外へ落ちない。カメラのよけと 13 倍のあきの調べには入れない（CanQuery = false）。段階 J には立てない

### 本編に入れるときのフック（本編のコードは、この段では変えていない）

`SizeService.forceNormal(player)`（すぐ 1 倍へ）と `SizeService.setLocked(player, true/false)`（Player の属性 `RealBlockSizeLocked`。true の間は「いまは かえられないよ」で断る）を、次の所から呼ぶ:

| いつ | 本編の場所（2026-12-13 の main） | 呼ぶもの |
|---|---|---|
| 街からジムに入った | `Arena.inTown(位置)` が false になった時。今は `src/server/StreetFightService.luau` の 203 行目あたりで、毎回の見回りで `inTown` を見ている | `forceNormal` → `setLocked(true)`。街にもどったら `setLocked(false)` |
| ジムのコーチとのスパーを始める | `src/server/SmashMatchService.luau` の 324 行目 `SparCoach.start({...})` の直前 | `forceNormal` → `setLocked(true)`。スパーが終わったら `setLocked(false)` |
| 街のスパーを始める | `src/server/TownSparService.luau` の 340 行目 `startFight` の始め | 同じ |
| モンコンを着けた・外した（次の段） | `src/server/MongkolService.luau` | 25 秒・40 秒の時計（`SIZE.COMBAT`） |

リングの凍結値 S1〜S8 と今の街の FR-2C.8 は変えない（設計書 4 章）。本編に入れるときは SPEC に実寸の街の行を足し、オーナーの承認をもらってから。
