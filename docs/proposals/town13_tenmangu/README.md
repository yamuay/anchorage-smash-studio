# TOWN-036 太宰府天満宮の作り直しと、春日神社（春日市）の追加（2026-12-02）

- オーナーの言葉（2026-12-02 13:12 JST）: 「以下のランドマークも、新しい福岡の街として実物のように並列で追加・ブラッシュアップしてください。重複するものは外してよいです。」の一覧のうち、「太宰府天満宮（学問の総本宮）」と「春日大社（古社・神楽）」
- **読み方**: 一覧は福岡の名所なので、「春日大社」は春日市の **春日神社**（奈良の春日大社から神を迎えた古い社）と読んだ。「神楽」は、神楽をまう舞台（神楽殿）を置くことで表した。竈門神社・宝満山は別のスレッド（TOWN-030・031）
- 決めること（小学 5 年生ならどうするか）: 春日の御池は「歩いて入れるあさい池」・神楽殿の舞台は「上にのぼれる高さ」にした

## 作った物

| ファイル | Model | 中身 | 三角形 |
|---|---|---|---|
| `assets/meshes/town13/t13d_tenmangu.fbx` | `Town13Tenmangu` | 楼門・本殿・回廊（作り直し）、志賀社・手水舎・絵馬堂・本殿のうしろの楠 3 本（足した） | 3,380 |
| `assets/meshes/town13/t13k_kasuga.fbx` | `Town13Kasuga` | 春日神社: 石の鳥居・参道と灯ろう・御池・神楽殿・石段・上の段（石がき）・拝殿・春日造の本殿と瑞垣・若宮社・楠 3 本 | 2,340 |
| **合計** | | 置きかえる `Town13DazaifuLandmark`（1,868）を引いて **正味 +3,852**（上限 4,000 を台本が確かめる） | 5,720 |

- 台本: `assets/blender/town13_tenmangu_kit.py`（クラウドの pip の bpy 5.3.0 で動かした）。三角形・外わく・SHA-256・当たりの箱は `assets/meshes/town13/t13d_kit.json`
- SHA-256: `t13d_tenmangu.fbx` = `afa719dc33d4003f7bc97a8bf6824a5e315a3e55e3f9d6bed335876f0f27ae24`・`t13k_kasuga.fbx` = `993f93a5e6ea091bb5c446dcc991fae7172af877111d6a561dc6f8baf22a7cb2`（FBX は書き出しの時刻が入るので、台本を動かし直すと値は変わる）
- **画像は新しく作らない**。上げ済みの画像の組 **dazaifu**（TOWN-026 の 4 枚）をそのまま使う。台本が、置き場所（cells）が `town13_dazaifu_kit.json` と同じかを確かめる
- どの形も閉じている（開いた辺 0・裏返し 0。台本が確かめる）。基準点 = 街の基準点の目印 `Origin_Marker_<Model>`（今の Town13Dazaifu などと同じ）
- 区画: 天満宮 = `LOTS.dazaifu` の中（x −5.85〜41.75・z 195.6〜271.6）。春日 = 区画の外の空き地 **x −72〜−46.5・z 163〜268**（コーディネーターに予約済み。東長寺 z 131〜155・空港・博多の町とは重ならない）。どちらも台本が確かめる
- 紋・お札・名前の看板・ロゴ・写真なし。さい銭箱・額も字なし

## 実物に近づけた所（数字のもと）

- 太宰府天満宮（観光庁 多言語解説文 R5-00333 など・文章だけ）: 本殿は 5 間の正面に丸い柱・まわりに縁と朱の高欄・木の階段・向拝の丸い屋根と檜皮葺。楼門は 1 階の朱の柱・2 階の縁と高欄・組物の帯・正面だけ下の屋根（正面から 2 重・うしろから 1 重）。回廊は境内の側に朱の柱がならぶ。橋をわたった左に志賀社（色をぬらない小さな古い社）と手水舎、池の東に絵馬堂、本殿のうしろに楠の大木
- 春日神社（公式 kasugajinjya.jp「由緒」「春日の婿押し」）: 768 年に大和の春日から神を迎えた・1696 年に社殿を「境内上段」へ引き上げた → 石がきの上の段に拝殿と本殿／若宮社（末社）／藩主が奉献した石灯ろう → 灯ろう／婿押しの「御池」→ 参道の左の池。**本殿の形（春日造・朱）、拝殿の瓦の入母屋、神楽殿の形と場所は、ふつうの神社の形からの推測**（実物の寸法・配置は未確認）。公開の前に見直す

## 見本の絵（左 = 前・右 = 後。同じ光・同じカメラ）

`compare_tenmangu_far.jpg`・`compare_tenmangu_romon.jpg`・`compare_tenmangu_honden.jpg`・`compare_tenmangu_emado.jpg`・`compare_kasuga_far.jpg`・`compare_kasuga_pond.jpg`・`compare_kasuga_haiden.jpg`、スマホの横画面（844 × 390・戦うときの高さのカメラ）`compare_phone_tenmangu.jpg`・`compare_phone_kasuga.jpg`。春日の「前」は何もない地面。
かき方: `TENMANGU_PREVIEW=1 python3 assets/blender/town13_tenmangu_kit.py -- <出力>`（`preview_tenmangu.py`・Cycles CPU・まわりは上げ済みの `town13_dazaifu.fbx`）。Studio のスマホ表示（デバイスのまね）は PC のスレッドで確かめる（このスレッドでは NOT RUN）

## 当たり

- 天満宮の楼門・本殿・回廊の当たりは、`src/server/Town13Dazaifu.luau` のまま（変えていない・宝満山の TOWN-030 がこのファイルを直しているので、さわらない）
- 新しい当たり 51 個（春日 35・天満宮に足した物 16）は、新しい `src/server/Town13Kasuga.luau` が作る（数は `t13d_kit.json` の colliders と同じことを台本が確かめる）。メッシュがあれば見えない箱、無ければ色つきの箱（春日だけ。天満宮の足し物は、新しい本殿のメッシュがあるときだけ作る）
- お社・鳥居はこわれない（`Brk_` ではない）。新しい Remote・保存・遊びはない

## TOWN-019 へのお願い（アップロードと組みこみ）

1. `t13d_tenmangu.fbx` を上げて、Model の名前を **`Town13DazaifuLandmark`** にして、`Assets.Town13` の今の `Town13DazaifuLandmark` と置きかえる（Luau は変えなくてよい。画像は dazaifu の 4 枚をはる）
2. `t13k_kasuga.fbx` を上げて、`Assets.Town13` に Model **`Town13Kasuga`** として置く（画像は dazaifu の 4 枚）
3. `src/server/Town13.luau` の `Town13.AREAS` に `"Town13Kasuga"` を足す（ファイルは 019 のもの）
4. `Town13Layout.LOTS` に `kasuga = { owner = "TOWN-036", rect = { x0 = -72, x1 = -46.5, z0 = 163, z1 = 268 } }` を足す（そこに木や家を置く台本があれば、よけてもらう）
5. 春日の参道は南の道（`ROADS.south` z 156〜163）の x −61〜−57 から北へのびる。南の道の車がこの前で止まる必要はない（参道は道の外）
6. Studio で、楼門・本殿・回廊が今の当たりと合っていること、春日の石段（0.3 ずつ 5 段）と神楽殿にのぼれること、スマホ表示（Galaxy A06・iPhone 16）を確かめる

## 確かめたこと

| 項目 | 結果 |
|---|---|
| Blender の台本（形・閉じた形・三角形・区画・画像の置き場所・Luau の表） | PASS |
| `rojo build default.project.json` | PASS |
| `python scripts/check-kids-kanji.py` | PASS（見える字は足していない） |
| Luau の型の検査（luau-analyze） | NOT RUN（クラウドに入っていない） |
| Studio・スマホ表示・2〜4 人 | NOT RUN（アップロードのあと、PC のスレッドと人の Play で） |
