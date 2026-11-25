# ステージの公開前の確認（GYM-103）— 2026-11-23

> ステージ再企画（`docs/proposals/STAGE_REDESIGN_2026-11-23.md`）の段階 5。Claude が確認できた範囲の記録。**公開の判断は人間**（`docs/PUBLISH_CHECKLIST.md`）。
> 法務とジムの確認は済んだと連絡があったが、結果の中身は未受領。この確認では名前・看板を外す変更はしていない。

## 1. 実在の名称・スポンサーらしき物

| 対象 | 結果 | 確認方法 |
|---|---|---|
| Blender の `Ring_Top_Real_Sponsor_Mat_Texture` | **名前だけ**。材質は単色のターコイズ（`Ring_FightMat_Turquoise`）。画像テクスチャ・文字オブジェクトは 0。ファイルは未保存の `Untitled.blend`（Cluster 版の配置） | Blender MCP（読み取りのみ）: 名前の検索・全材質の画像ノード・画像一覧・FONT オブジェクト |
| Studio の `ReplicatedStorage.Assets.GymLobby.Ring.Ring_Top_Real_Sponsor_Mat_Texture` | **名前だけ**の MeshPart（テクスチャなし）。Cluster 版（`SPAWN_HERE=false` の代替）の部品で、今の遊ぶ場所（図面ベースのジム）では**作られない**。プレイヤーには名前も見えない | Studio MCP（Edit）: 全サービスを走査 |
| リポジトリ内の「sponsor」 | 上の部品名への参照だけ（`StageColliderBuilder`・`Config` のコメント・`build_gymlobby.luau`「スポンサー画像なし」・`generate_st_a.py`）。スポンサーの画像・名前の文字列はない | `grep -i sponsor` |
| 画像・デカール | place にあるのは既定の `SpawnLocation.Decal`・`Baseplate.Texture` だけ（どちらも Play 時に消える）。SurfaceAppearance・ImageLabel は 0。MeshPart の TextureID は 0 | Studio MCP（Edit） |
| アップロードした素材 | MaterialVariant 9 つ（ambientCG・CC0）とアニメーション 13 個（自作）。出典は `assets/manifest.json`・`CombatMotionConfig.ANIMATION_IDS`。商標・ロゴなし | manifest |

**残る判断（人間）**: 部品名 `Ring_Top_Real_Sponsor_Mat_Texture` は内部の名前で公開されないが、気になるなら Cluster 版を使わなくなった時点で名前を変える（`StageColliderBuilder` が名前で探しているので、今は変えていない）。

## 2. 「ANCHORAGE」の表示

| 場所 | 内容 |
|---|---|
| ジムの正面の壁（外と中の両面） | `GymShell` の `FacadeSign`。ふつうのフォント（GothamBold）の文字「ANCHORAGE」だけ。ロゴ・商標の画像は使っていない。位置は図面の正面立面図どおり |
| 体験名・プレース名 | 体験名・プレース名とも `SMASH STUDIO`（版番号を付けない・2026-11-23 オーナーの指示。ANCHORAGE を含まない）。説明文の 1 行目に「ANCHORAGE の ジムで あそぶ…」 |
| （2026-11-25 追記） | オーナーの指示で、体験名・プレース名を `ANCHORAGE SMASH STUDIO`（ANCHORAGE を含む・番号なし）に改めた。番号は `docs/PLACE_VERSIONS.md` で管理する。上の行は 2026-11-23 の時点の記録 |
| 画面（HUD・看板） | 「ANCHORAGE」の文字なし（保護者向け・通報の看板は固定の文面） |

**残る判断（人間）**: 店名を出してよいか（法務・ジムの確認の結果に従う）。出さない場合は `GymShell` の `label.Text` と説明文を変えるだけで済む。

## 3. 動作の重さ（スマホ）

Studio（開発用 PC・デバイスシミュレーターなし）でのソロ Play・コーチと練習中の計測:

| 項目 | 値 | 目安 |
|---|---|---|
| 三角形の数（画面） | 約 31,000 | スマホでも軽い部類 |
| ドローコール | 56 | 少ない |
| パーツ | 327（うち MeshPart 149） | 少ない |
| 光源 | 8（影つき 3） | `LIGHT_SHADOWS_MAX = 3` を維持 |
| テクスチャのメモリ | 約 91 MB | 1024px の PBR 9 種。低メモリの端末では要確認 |
| ポスト効果 | 色補正・ブルーム（各 1） | 低性能端末では Roblox が画質を自動で下げる |

- **FPS は判定できない**: Studio のクライアントで約 15 FPS と出たが、Studio のウィンドウが前面でない状態（MCP 経由）の値で、実機の目安にならない。**NOT RUN: スマホ実機の FPS**（人間。Roblox のアプリで Shift+F5 相当の表示、または開発者コンソール）。
- 重かった場合に切る順番（案）: ブルーム → 色補正 → 影つきライト 3→1 → 写真素材の MaterialVariant（`GymPlan.SHELL_VARIANTS` を空に）。

## 4. この確認で直したもの

- コーチが当たってものけぞらなかった → サーバーがコーチの Animator でアップロード済みの「当たったとき」のアニメーションを再生する（`BodyMotion.play`）。Studio で、ジャブで軽いのけぞり・ハイキックで大きいのけぞりが再生されることを確認。
