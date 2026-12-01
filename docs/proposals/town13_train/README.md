# TOWN-024 電車・新幹線・高架と駅の見た目（2026-12-02）

計画: `docs/proposals/TOWN_REPLACE_2026-12-01.md` の 7 章。オーナーの言葉（12/2 7:15 JST）「town13_view.rbxl 見た目オッケーです。乗り物やその他のランドマークも実物と同じクオリティにブラッシュアップして」。

- 台本: `assets/blender/town13_train_kit.py`（クラウドの pip の bpy 5.3.0 で実行。街の .blend は使わない）
- 部品: `assets/meshes/town13/veh_train_<種類>_<head|mid>.fbx` と `..._Window.fbx`（16 個）
- 高架と駅: `src/server/TownTraffic.luau`（新しい街のときだけ、見た目の部品を足す。線路・当たり・坂・時刻は変えない）
- 数字の表: `town13_train_kit.json`（三角形は FBX を読み直して数えた。SHA-256 はこのフォルダの FBX のもの）
- 絵: `preview_sheet.jpg`（左 = 今・右 = 作り直した後）と、1 枚ずつの `preview_*_before.jpg` / `preview_*_after.jpg`

## 作った物

| 種類（コードの名前） | 見た目（形は自分で決めた一般的な形） | 色（今の箱と同じ組み合わせ） |
|---|---|---|
| `jr` | 通勤電車。先頭は顔の上半分が黒い窓まわり、下は赤。横は片がわ 3 つのドア・窓・赤い帯。台車 2 つ・床下の機械・屋根の冷房、中間はたたんだパンタグラフ | `silver` ＋ `red` |
| `nishitetsu`（大濠の線） | 同じ通勤電車の形。紺と赤の 2 本の帯が顔までまわる | `silver` ＋ `navy` ＋ `red` |
| `omuta`（大牟田線ふう） | 同じ通勤電車の形。うすいグリーンの車体に赤い帯と細い白の線 | `green` ＋ `red` ＋ `white` |
| `shinkansen` | 先頭は長さ 3.4 の、なめらかにしぼった鼻（7 つの輪）と、黒い運転席の窓。小さな窓がならぶ。すそのカバーの下に台車 | `white` ＋ `blue` |

- 4 種類とも、先頭（`_head`）と中間（`_mid`）。うしろの顔は、同じ `_head` をクライアントが反対に向ける（`+Y` のはしにほろ）
- 前の行き先の表示は、`sign`（字のないオレンジの点）
- **会社のロゴ・名前・路線名・会社ならではの塗り分けや顔の形は写していない。** 色は、今の箱（`src/client/TownTraffic.luau` の `makeTrainCar`）で決まっていた組み合わせだけ。新幹線ふうの鼻は、実在の車両の特ちょうのある形（くちばしの形など）を写さず、輪をしぼっただけの形
- 権利について迷う所（公開の前に見直す）: `jr` の「赤い顔に黒い窓まわり」は、今の箱の色（赤い前の顔）を形にした物で、実在の車両の模様に近づけてはいない。気になるときは、顔を銀にして帯だけにできる（`LOOKS["jr"]["face"] = None` で作り直す）

## 約束（7 章）との照らし合わせ

| 約束 | 結果 |
|---|---|
| 名前 `veh_<種類>_head` / `_mid`、`_Window`（夜の窓）。電車に `_Paint` はない | PASS |
| 正面 = Blender の -Y、基準点 = 車体の長さ・横はばのまん中で、レールの上（z = 0） | PASS（`min_studs` / `max_studs` は下の表） |
| 大きさ 2.4 × 8.0（新幹線ふう 2.4 × 10.0）・高さ 2.5・出っぱり 0.1 まで | PASS（はば ±1.225、ドアの窓の板は ±1.24。前の明かり 0.04・ほろ 0.1。高さ 2.48〜2.5） |
| 三角形: 先頭 700・中間 400（本体＋窓） | PASS（先頭 400〜460・中間 256〜380） |
| 閉じた形（開いた辺 0・向きのちがう辺 0・裏返し 0）。窓の板だけ外向きの開いた板 | PASS（json の `open_edges`・`flipped_edges`・`inverted` がすべて 0） |
| 画像の組は 025 の `vehicle`。UV は置き場所の中 | PASS（`CELLS` は PR #189 の `vehicle_cells.json` と同じ。台本は、その json があればちがいを止める） |
| FBX に PC や人の名前・`/root`・`/home`・画像の場所なし | PASS（書き出しのあとに台本が調べる。画像は書き出しの後につなぐ） |
| 当たり・動き・時刻・数字・id は変えない | PASS（Luau の当たりのある部品の大きさ・場所は変えていない） |

## 部品の表（三角形・外わく・SHA-256）

外わくは基準点から見た studs（Blender の向き: x = 横・y = 長さ〔前が −〕・z = 高さ）。

| 部品 | FBX | 三角形 | min | max | SHA-256 |
|---|---|---|---|---|---|
| `veh_jr_head` | `veh_train_jr_head.fbx` | 364 | (-1.225, -4.04, 0.027) | (1.225, 4.1, 2.48) | `0b9da077469152581c83d1926c951356a027dcae95a03bead0db06d6732e01e5` |
| `veh_jr_head_Window` | `veh_train_jr_head_Window.fbx` | 36 | (-1.24, -3.45, 1.36) | (1.24, 3.75, 1.88) | `b9b78dc4598af4d7231557f7e14359a3a847134c4f6c89391d175ffd4674f730` |
| | **`veh_jr_head` 合計** | **400 / 700** | | | PASS |
| `veh_jr_mid` | `veh_train_jr_mid.fbx` | 328 | (-1.225, -4.1, 0.027) | (1.225, 4.1, 2.5) | `d61860c900c77bbda5ca6a14f4ab5978b20da09ce59ec92084c4717717ec301a` |
| `veh_jr_mid_Window` | `veh_train_jr_mid_Window.fbx` | 36 | (-1.24, -3.75, 1.36) | (1.24, 3.75, 1.88) | `9c583bb37ff637c0db2d6249e5f781394920ee9674deb643c3ebfe44793668bb` |
| | **`veh_jr_mid` 合計** | **364 / 400** | | | PASS |
| `veh_nishitetsu_head` | `veh_train_nishitetsu_head.fbx` | 388 | (-1.225, -4.04, 0.027) | (1.225, 4.1, 2.48) | `374a06d84dbd8c6e69497e65331d989d6649547d3943f3d19c780d3f6dc03b6d` |
| `veh_nishitetsu_head_Window` | `veh_train_nishitetsu_head_Window.fbx` | 36 | (-1.24, -3.45, 1.36) | (1.24, 3.75, 1.88) | `e8f5d3aee09910194ec956904297c618dedb6378c2f592d054b777b8e047bde4` |
| | **`veh_nishitetsu_head` 合計** | **424 / 700** | | | PASS |
| `veh_nishitetsu_mid` | `veh_train_nishitetsu_mid.fbx` | 344 | (-1.225, -4.1, 0.027) | (1.225, 4.1, 2.5) | `ec94e38b6225ac700d6dfe506edd8d7341ef27738423dda8795b861d391cf4a1` |
| `veh_nishitetsu_mid_Window` | `veh_train_nishitetsu_mid_Window.fbx` | 36 | (-1.24, -3.75, 1.36) | (1.24, 3.75, 1.88) | `21ee2bed98673aa29f5b1d709141452a0baf4f5ae3499070b3c5e0c4247bcd57` |
| | **`veh_nishitetsu_mid` 合計** | **380 / 400** | | | PASS |
| `veh_omuta_head` | `veh_train_omuta_head.fbx` | 388 | (-1.225, -4.04, 0.027) | (1.225, 4.1, 2.48) | `f9187f0810780ad5f95aa42278bec12c3ffa9435e0f10534062ebb6455157a57` |
| `veh_omuta_head_Window` | `veh_train_omuta_head_Window.fbx` | 36 | (-1.24, -3.45, 1.36) | (1.24, 3.75, 1.88) | `2b8898eb03e75bd55d7a32cd5669a89dc4401dc9749fd1a3e8fb354ed5f8ff35` |
| | **`veh_omuta_head` 合計** | **424 / 700** | | | PASS |
| `veh_omuta_mid` | `veh_train_omuta_mid.fbx` | 344 | (-1.225, -4.1, 0.027) | (1.225, 4.1, 2.5) | `05a677101262ccbced76feaf318f65efb4eb23a3bccff5379e52600797b45e12` |
| `veh_omuta_mid_Window` | `veh_train_omuta_mid_Window.fbx` | 36 | (-1.24, -3.75, 1.36) | (1.24, 3.75, 1.88) | `2e9323a8618c2a16cac039c74df69fd73f72f0c779207607bc5898c87fb5ecaf` |
| | **`veh_omuta_mid` 合計** | **380 / 400** | | | PASS |
| `veh_shinkansen_head` | `veh_train_shinkansen_head.fbx` | 432 | (-1.225, -5, 0.06) | (1.225, 5.1, 2.42) | `c880e188f6a36599fc01d0ed44c9a673fe91f211e0f58e1c50a4e4ddac34c0b6` |
| `veh_shinkansen_head_Window` | `veh_train_shinkansen_head_Window.fbx` | 28 | (-1.24, -1.005, 1.3) | (1.24, 4.405, 1.7) | `cfe9bbf5746d119903f8fb78c742693f6a007fbdd8c52e3d1cb7fe8a62d9ce09` |
| | **`veh_shinkansen_head` 合計** | **460 / 700** | | | PASS |
| `veh_shinkansen_mid` | `veh_train_shinkansen_mid.fbx` | 216 | (-1.225, -5.1, 0.06) | (1.225, 5.1, 2.5) | `1d82676025054e3998cac472c0bdaf06401d64416436ebf405fd2929061ac98c` |
| `veh_shinkansen_mid_Window` | `veh_train_shinkansen_mid_Window.fbx` | 40 | (-1.24, -4.405, 1.3) | (1.24, 4.405, 1.7) | `2807eccff04b6b6f778521a5ac6dd43ff9eaca3d4f3081949ae292b0461e5931` |
| | **`veh_shinkansen_mid` 合計** | **256 / 400** | | | PASS |

FBX は書き出しの時刻が入るので、同じ台本でも作るたびに SHA-256 が変わる（形と三角形は同じ）。

### 街全体での数（`Town13TrafficLayout.json` の電車 8 本・先頭 16・中間 8）

| 物 | 数 | 三角形 |
|---|---|---|
| 先頭（jr 6・nishitetsu 4・omuta 4・shinkansen 2） | 16 | 6,712（上限 11,200） |
| 中間（jr 3・nishitetsu 2・omuta 2・shinkansen 1） | 8 | 2,868（上限 3,200） |
| **電車の合計** | 24 | **9,580**（上限 14,400） |

## 組みこみ（TOWN-019 の PC のスレッドへ）

- 画像の組: `vehicle`（025 の 4 枚。PR #189 の 1 回目の版の SHA-256 に合わせた UV）。**本体（`veh_○○_head` / `_mid`）だけに `SurfaceAppearance`**。`_Window` は画像なし（クライアントが色と光り方を決める）
- `build_town13.luau` の `MODULES` のように、1 つの FBX = 1 つの MeshPart。`min` / `max` は上の表（Blender の向き）
- 受け口は `src/client/TownTraffic.luau` の `addMesh`（`Assets.Town13` の `veh_<種類>_head` など）。今の数字（`carLen`・`carW`・`carH`・すきま）のまま入る
- 予備: 面には頂点の色も付けてある（画像なしで入れたときに、今の色で見える）。`SurfaceAppearance` を付けると、頂点の色は使われない
- 025 が置き場所（`CELLS`）を動かしたら、この台本の `CELLS` を同じにして作り直す（台本が `docs/proposals/town13_vehicle/vehicle_cells.json` とくらべて止まる）

## 高架と駅（`src/server/TownTraffic.luau`・新しい街だけ）

足した物（どれも当たりなし・影なし・レイに当たらない。`Town13Layout.ENABLED = false` の今の街では作らない）:

| 部品の名前 | 中身 | 数（今の道すじ） |
|---|---|---|
| `DeckGirder` | 橋げたの下の腹（はば −1.6・高さ 0.8）。箱げたに見せる | 4 |
| `ParapetCap` | 手すりの上のふち（外がわへ少し出す。内がわは電車に近づけない） | 8 |
| `PillarFooting` | 陸の柱の根もと（1.9 × 0.3 × 1.9）。海の柱には付けない | 35 |
| `ContactWire` | 線路ごとの架線（橋げたの上 2.85。電車の屋根 2.5 とホームの屋根 7.55 の間） | 8 |
| `CatenaryMast` ＋ `CatenaryArm` | 架線の柱と腕（18 studs ごと・橋げたの左がわの外。駅のホームの所はよける） | 22 本（44 部品） |
| `PlatformEdgeLine` ＋ `PlatformTactile` | ホームのふちの白い線と、黄色い帯（ホームの上の面に、うすく重ねる） | 16 |
| `PlatformPost` | 屋根の中の柱（今の両はしの柱の間に 2 本ずつ） | 16 |
| `RoofFascia` | 屋根のふちの帯 | 8 |

- 合計 139 部品・約 1,668 三角形（上限 +3,000）
- 架線の柱は、博多駅のうしろの高架では南がわ（z 62.25・区画 `jr` の中、駅のビルの反対がわ）。天神の高架と大濠の線の柱は、のりかえの通路（二日市駅）の反対がわ
- 前からあること（直していない）: 手すりの内の面（中心から 2.7）と電車の横はば（2.8）が、高さ 0.6 までで 0.1 重なる。手すりは当たりがあるので変えていない

## 確かめたこと

| 確かめたこと | 結果 |
|---|---|
| 台本を流して 16 個の FBX ができる・三角形の上限 | PASS |
| 閉じた形・向き・裏返しの検査 | PASS |
| FBX に名前・場所の文字がない | PASS |
| 作り直す前と後の絵（近く 4 種類・遠く・駅） | PASS（`preview_sheet.jpg`。高架と駅は、Luau と同じ数字で Blender にならべた物） |
| `python scripts/check-luau-brackets.py` | PASS |
| `python scripts/check-kids-kanji.py` | PASS |
| `python scripts/gen-town13-traffic.py --check` | PASS（道すじは変えていない） |
| Luau の型の検査・`rojo build` | NOT RUN（クラウドに rojo と luau がない。CI の Rojo build にまかせる） |
| Roblox へのアップロード・Studio での見た目・当たりとのずれ・重さ・夜・スマホ表示（Galaxy A06・iPhone 16） | NOT RUN（PC のスレッドがする） |
