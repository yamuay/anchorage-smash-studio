# TOWN-030 宝満山の山そのものを、実物らしく作り直す（2026-12-02）

Ryota さんの依頼（2026-12-02 13:07 JST）「宝満山の山自体も、新しい福岡の街として実物のように追加・ブラッシュアップ」の、山の地形の分。
竈門神社の上宮・下宮は TOWN-031、空港は TOWN-029 が作る。

## なにを変えたか

| | 前（TOWN-020・026） | 後（TOWN-030） |
|---|---|---|
| 山の形 | 9 段の段々（ケーキの形）。段のふちは石がき | 標高データから作った、続いた山はだ。南（太宰府）から見ると三角に近い山（実物と同じ） |
| 尾根と谷 | 段の大きさのでこぼこだけ | 方向ごとの標高の比で、尾根は高く・谷は低く。東おく（奥の壁の側）に仏頂山の尾根の「肩」 |
| 山はだの絵 | 岩はだ＋段の上の草 | すそは草・山はだは森・てっぺんのまわりと所どころは花こう岩（画像の組 dazaifu の今のマス。画像は変えていない。1 マス = 6 studs の大きさではる） |
| 石段 | 段ごとのまっすぐな板 8 本 | 下宮の台のうしろ → 南西の尾根 → てっぺんの -z の側まで、尾根にそって曲がる 16 本 |
| 下宮の場所 | 1 段目の上のお社 | 石がきの丸い台（半径 8.6・高さ 5）。登り口の石段は台の前（-z）・鳥居は坂の下の地面 |
| 木 | 32 本 | 54 本（すぎ・ひのきのような針葉樹 46・もみじ 8） |
| てっぺん | 高さ 45・中心 (100, 224)・小さなお社・鳥居・岩 2 つ | 高さと中心は同じ（平ら 半径 6.5）。お社・鳥居・岩は外した（竈門神社 TOWN-031 の上宮が、自分の岩と当たりつきで建てる）。札は石段の着く所の横へ |

山の大きさ（ふもとのふち）は、前の 1 段目の形より外へ出さない（電車と車の道 `scripts/gen-town13-traffic.py` が前の形 `HomanShape.json` でよけているため。前の表は変えていない）。
下宮の台だけ、200 度の向きで前の形より約 1.5 studs 外へ出る（そこは道・線路・建物なし。CI の配置チェックはすべて OK）。

## 標高データ

- AWS Open Data「Terrain Tiles」（Mapzen / Tilezen の terrarium 形式・ズーム 14・1 画素 約 8 m）。出典の一覧: https://github.com/tilezen/joerd/blob/master/docs/attribution.md
- 国土地理院の標高タイルは、クラウドからも PC の作業場からも届かなかった（2026-12-02・403）ので、こちらを使った。数字（高さ）だけを使い、絵や写真は使っていない。
- 山頂の標高（このデータ）864 m（実物は 829 m。データの細かさのちがい）。よこ 1 stud = 50 m、たては実物の約 3 倍（よこを区画に入れるため。段々の山と同じ高さ 45）。
- 向き: 実物の「山頂 → 竈門神社の下宮」（南西）が、街の下宮の台の向き（200 度）に来るように回した（回した角度 356.6 度＝ほぼ実物の東西南北のまま）。太宰府の境内から見ると、実物と同じ顔が見える。

作り方: `python3 -I assets/blender/dem_homan13.py <PNG のフォルダ>`（PNG は `https://s3.amazonaws.com/elevation-tiles-prod/terrarium/14/<x>/<y>.png`、x 14132〜14136・y 6567〜6571 の 25 枚）
→ `src/shared/HomanShape13.json`（当たりと見た目が同じ表）と `assets/blender/homan13_fine.json`（見た目だけの細かい高さ）。

## 当たり（src/server/Town13Dazaifu.luau の homan()）

- 山はだ = 24 方向 × 9 輪の点の三角形。1 つの三角形 = くさび 2 つ・あつさ 4（ふっとびで山の中へぬけないように厚め）。768 くさび＋てっぺんの平ら 48 くさび（前の段々は 432 くさび）。
- 三角形の分け方は `dem_homan13.py` の `Surface` と同じ（四角 (j,i)-(j,i+1)-(j+1,i+1)-(j+1,i) を対角線 (j,i)-(j+1,i+1) で分ける）。
- 見た目のメッシュは、当たりの面から -0.35〜+0.6 の中（足が少しめりこむ・浮いて見えない）。
- いちばん急な当たりの面 63.4 度。プレイヤーの `Humanoid.MaxSlopeAngle` はゲームの中で変えていない（初期値 89 度）ので、どこでも歩いて登れる。石段は 21〜53 度。
- 下宮の台の中（ふちの 0.2 外まで）で、山はだが台の上に出る高さ: 0.0（出る三角形の点を下げて確かめた）。
- 新しい部品の名前: `Homan_Slope1〜8`・`Homan_Summit`・`Homan_ShimoguPad`・`Homan_Stair1〜16`。残した名前: `Homan_EntryRamp`・`Homan_Torii`（坂の下へ動かした）・`Sign_*`（`Sign_Summit` は石段の着く所の横へ）・`Homan_Tree`・`Homan_TreeTrunk`・`FarHill_*`。外した: `MountainShrine`・`Summit_Shrine`・`Summit_ShrineRoof`・`Summit_Rock1/2`（竈門神社 TOWN-031 の願い）。
- 宝満山のやぶ（TownProps の bush 50 こ）は、`HomanShape13.json` の `bushes`（新しい山はだの高さ）で置く。`TownPropsLayout.json` は変えていない。

## 竈門神社（TOWN-031）との約束（新しい街の座標 = z + 24）

| | x | z | 高さ | 大きさ | 正面 |
|---|---|---|---|---|---|
| てっぺん（上宮） | 100 | 224 | 45 | 平ら 半径 6.5 | -z（石段が着く側） |
| 下宮の台 | 50.62 | 206.03 | 5 | 半径 8.6（下宮は 8.35 まで使う） | -x（太宰府の側） |

`HomanShape13.json` の `for_shrines_new_town` にも同じ数字を書いた。前のお社・灯ろう・てっぺんのお社・鳥居・岩は、見た目も当たりも外した。石段は南西からてっぺんの -z の側（新しい街でおよそ x 98.1・z 218.8）に着き、札 `Sign_Summit` はその横（およそ x 103・z 218）。

## FBX と三角形

| ファイル | 三角形 | SHA-256 | |
|---|---|---|---|
| `assets/meshes/town13/town13_dazaifu.fbx` | 16,966（山 `Town13_Dazaifu_Main_2` 7,380） | `93fb63a9e2536023a610ffdc8c816cef655f3bd2785ad662d4221635e283ffe7` | 上げ直しが要る |
| `assets/meshes/town13/town13_dazaifu_season.fbx` | 2,288 | `9546281e7afce1b19166bf785f4cc9d153d9ad09f9d289da4dcedcec8064ce4a` | 上げ直しが要る |
| `town13_dazaifu_landmark.fbx`・`town13_dazaifu_breakables.fbx` | 変えていない | 変えていない | 上げ直し不要 |
| 画像 `town13_dazaifu_{color,normal,roughness,metalness}.png` | — | 変えていない | 上げ直し不要 |

太宰府と宝満山の合計 23,344 → **23,782**（+438・上限 27,000 の中）。閉じた形の検査（開いた辺・裏返し 0）は全部 OK。

## 見本の絵（左 = 前・右 = 後。Cycles・CPU・同じ光とカメラ）

- `compare_homan_far.jpg` 遠くから
- `compare_homan_from_dazaifu.jpg` 太宰府の境内から
- `compare_homan_shimogu.jpg` 下宮の台・鳥居・石段の始まり
- `compare_homan_stair.jpg` 石段
- `compare_homan_top.jpg` てっぺん
- `compare_homan_side.jpg` 奥（仏頂山の尾根の側）から
- `compare_homan_phone.jpg` スマホのよこ画面（19.5:9）の画角。石段・木・てっぺんの子ども（5 studs）が見分けられる

描き方: `DAZAIFU_PREVIEW=1 DAZAIFU_SHOTS=homan_far,... python3 assets/blender/town13_dazaifu_kit.py -- <出力> 1024`（カメラは `docs/proposals/town13_dazaifu_v2/preview_scene.py` に 4 つ足した）。

## まだしていないこと

- Roblox Studio での確認（登る・ふっとび・スマホのエミュレーター）: NOT RUN（クラウドのスレッドはアップロードと Studio をしない）。
- Luau は CI のかっこの検査と rojo build だけ（クラウドで luau の実行は止められた）。
