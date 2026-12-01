# TOWN-025 車・バス・飛行機と、画像の組 vehicle（2026-12-02）

計画: `docs/proposals/TOWN_REPLACE_2026-12-01.md` の 7 章。台本: `assets/blender/town13_vehicle_kit.py`。

## 画像の組 vehicle（TOWN-024 の電車・新幹線も使う）

- 4 枚: `assets/textures/town13/vehicle_color.png`・`vehicle_normal.png`・`vehicle_roughness.png`・`vehicle_metalness.png`（1024 × 1024・RGB）
- 置き場所の表: 台本の `CELLS`（同じ中身を `vehicle_cells.json` にも書いた）。数は **1024 のときの画素 `(x, y, はば, 高さ)`・左下が 0**（Blender の UV と同じ向き。UV = `(x + u·はば) / 1024, (y + v·高さ) / 1024`）
- まわり 16 画素（`GUTTER`）を、となりの色でのばしてある。置き場所どうしは 32 画素以上はなれている。使わない所は、つやなしの灰色（色 0.55・つや 0.8・金属 0）
- `TILED`（`silver`・`roof`・`plane_skin`・`wing`・`rubber`・`under`）はくり返してはってよい。ほかは UV を置き場所の中（0〜1）におさめる
- 写真・文字・ロゴ・外の素材なし。全部、台本の計算のもよう
- 見本: `vehicle_cells.png`（色の画像に、置き場所の名前とわくを描いた物。わくは見本だけで、画像には入っていない）

| 置き場所 | 中身 | 主に使う物 |
|---|---|---|
| `silver` | ステンレスの車体（横のすじ 12 本・金属） | JR ふう・西鉄ふうの電車（024） |
| `bus_side` | 白に、このゲームのオリジナルの赤い波の帯と細い赤の線・すその黒いふち。u = 0 が前 | バスの横（片がわに 1 回はる） |
| `roof` | 灰色の屋根・板のつぎ目 | バス・電車の屋根 |
| `plane_skin` | 白・板のつぎ目 | 飛行機の胴体 |
| `wing` | うすい灰色・つぎ目 | 飛行機のつばさ |
| `grille` | 黒のあみ（横の板 5 本・銀のふち） | 車の前 |
| `plate` | 白い板・ふちだけ（字なし） | 車・バスのナンバーの場所 |
| `sign` | オレンジの点（字なし） | バス・電車の行き先の表示 |
| `step` | 黒いゴムのすじ | バスのステップ・電車の幌 |
| `white` `ivory` `green` `red` `navy` `blue` `black` `yellow` | 1 色の塗り（`green` = 大牟田線ふうのうすいグリーン 186,226,204） | 車体・帯（024 も） |
| `rubber` | タイヤのみぞ | タイヤの外まわり |
| `wheel` | ホイール（まん中が軸・5 本のスポーク・外がわはタイヤの横） | タイヤの横の丸い面 |
| `chrome` | めっき | バンパーのふち・取っ手 |
| `under` | 床下・台車のこい灰色 | 車の下・電車の床下 |
| `engine` | 金属の灰色・すじ 2 本 | 飛行機のエンジンの外がわ |
| `headlamp` / `taillamp` | 前の明かり（反射板 2 つ）・うしろの赤い明かり | 全部 |
| `glass_dark` | こい色のガラス | 窓のメッシュを分けない所・電車の顔 |
| `metal` | 灰色の金属 | パンタグラフ・脚・台車のわく |
| `intake` | エンジンの入口（ファンの羽） | 飛行機のエンジンの前（丸い面に 1 回） |
| `silver_paint` | 銀色の塗り | 車のふち・ホイールのふた |

電車の色の組み合わせの例（024 が決める）: JR ふう = `silver` ＋ `red`、西鉄ふう = `silver` ＋ `navy` ＋ `red`、大牟田線ふう = `green` ＋ `red` ＋ `white`、新幹線ふう = `white` ＋ `blue`。会社ならではの模様にはしない。

### SHA-256（1 回目の版）

| ファイル | SHA-256 |
|---|---|
| vehicle_color.png | 3f47a863c983eb3c2ab60b26736e46846ec0b65cd8704b2dcde57717885adcd2 |
| vehicle_normal.png | 55cbf9af01698fb06c5cad699a43a666c45023eaa064f8656d76fa2a57e855d2 |
| vehicle_roughness.png | 02325bdcfb1accccf213728596a50788380f95f1c2845aaa7e739bd2d69719c8 |
| vehicle_metalness.png | f9fff46aac1e812ef80bbb3f642d90c614087114f35e73711816ae93a6a8d175 |

台本の乱数は固定（`default_rng(1313)`）なので、同じ bpy なら同じ画像になる。置き場所（`CELLS`）を動かすときは、024 と 019 に知らせる（置き場所の中の絵だけを直すときは、UV は変わらない）。
