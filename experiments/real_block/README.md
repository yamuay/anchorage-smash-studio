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
