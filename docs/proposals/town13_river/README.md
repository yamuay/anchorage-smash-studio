# TOWN-032 博多駅・キャナルシティ・中洲の屋台・柳橋の市場を実物らしく（2026-12-02）

- オーナーの言葉（2026-12-02 13:12 JST）: 「以下のランドマークも、新しい福岡の街として実物のように並列で追加・ブラッシュアップしてください。重複するものは外してよいです。」
  このスレッドの受け持ちは、JR博多駅・博多シティ、キャナルシティ博多、中洲屋台街、柳橋連合市場の 4 つ（コーディネーターの分担）
- 計画: [TOWN_REPLACE_2026-12-01.md](../TOWN_REPLACE_2026-12-01.md) の 7 章（共通の決まり・画像の組・重さ）
- 台本: `assets/blender/town13_river_kit.py`（形と書き出し）・`assets/blender/town13_river_preview.py`（確かめる絵だけ）。
  クラウドの `pip install bpy==5.3.0` で、`python3 -c "import bpy, runpy, sys; sys.argv = ['x', '--', '<出力>', 'preview']; runpy.run_path('assets/blender/town13_river_kit.py', run_name='__main__')"`
- コード: 新しい `src/server/Town13River.luau`（市場と中洲の道を置く・市場の当たり）
- アップロード・Studio の操作・マージ・公開はしていない（TOWN-019 の PC のスレッドがする）

## 1. 何をしたか（4 つ）

| 場所 | 今 | この PR |
|---|---|---|
| 博多駅・博多シティ | `station_b`（TOWN-018 段階 J で、公開の数字から作り直した 16 か所の 1 つ。高さ 60 m・L 字・大時計・波の大屋根・屋上の庭） | **形は変えない**（同じ `station` の画像の組を、車・天神の大きなビル・2 つならんだ塔も使うので、変えると全部上げ直しになる）。**新しく夜の灯り `Night_station_b`**: まん中の大きなガラス・1〜2 階の店のガラス・南のはしの出窓・大時計の面だけ、夕方と夜に光る |
| キャナルシティ | `canal_b`（曲がった段の建物・運河・円い舞台・橋 2 本・ホテル。屋根とテラスが白い大きな板に見えた） | **作り直し（同じ名前・外わく・基準点・向き・高さ）**: 段ごとのテラスのふちに白い手すり（運河を見おろすバルコニーの形）・テラスは石だたみ、屋上は灰色に・屋上に明かりとりのガラス・円い舞台をかこむ 3 段の客席・噴水の柱を 7 本に。**新しく夜の灯り `Night_canal_b`**（1 階の店と屋上のガラス） |
| 中洲の屋台 | 屋台 10 台・柳 7 本・手すり（TOWN-028 の `t13h_yatai_*`・Town13Hakata.luau） | 屋台はそのまま。**新しく川ぞいの道 `t13n_walk`**: 石だたみ・古い形の街灯 6 本（夜に光る `Night_t13n_walk`）・川を向いたベンチ 4 つ。キャナルの中洲がわの 1 階の店も夜に光るので、屋台の夜の川ぞいが明るくなる |
| 柳橋の市場 | なし | **新しく `t13y_market`**（那珂川の西の岸・天神がわ。実物も柳橋のたもと）: 両側に店 8 けんずつ（店先・色のちがう 2 階の窓・テントのひさし・魚や野菜の台・字のない看板の板）・まん中の歩ける通り・低いアーケードの屋根と明かりとり・両はしの門と赤ちょうちん。夜の灯り（屋根の下の明かりの帯 2 本・門のちょうちん） |

### 置く場所（街の座標）

| 部品 | 場所・向き | だれが置く |
|---|---|---|
| `canal_b` | 今のまま（`Town13Town.json` の canal: x −64.7・z 108.5・turn 180） | FBX を入れかえるだけ |
| `Night_canal_b`・`Night_station_b` | `canal_b`・`station_b` と同じ場所と向き | **TOWN-019 へのお願い**: `Town13.luau` のランドマークの所でも `putNight` を呼ぶ（間のビルと同じ形・名前は `Night_Brk_<id>`） |
| `t13y_market`（+ `Night_t13y_market`） | x −20・z 59.25・turn 0（外わく x −31〜−9・z 55〜63.5。コーディネーターと決めた空き地。ほかのスレッドの予約・道・車の道すじ・こわせる家・くり返し部品と重ならないことを計算で確かめた） | `Town13River.luau` |
| `t13n_walk`（+ `Night_t13n_walk`） | x −46.75・z 56・turn 0（区画 nakasu の中だけ。屋台・柳・手すり・z 26 の橋はよけた） | `Town13River.luau` |

向き: どれも正面 = FBX の −Y・基準点 = 足もとのまん中。turn 0 で FBX の +X = 街の +x・−Y = 街の −z（`Town13Hakata.luau` の `placeMesh` と、神社の turn 90 の注意書き「Blender の x = 街の z − 26」と同じ）。

**気づいたこと**: `town13_hakata_kit.py` の確かめる絵の `put()`（Blender の y = −街の z・回す角度 180 − turn）は、左右が反対の絵になる（ゲームの置き方は正しい。絵だけ）。この PR の絵は、y = 街の z・回す角度 turn にして、ゲームと同じ向きで撮った。

## 2. 重さ（FBX を数えた三角形・`town13_river_kit.json`）

| 部品 | 三角形 | 上限（台本の assert） | 画像の組 | 外わく（studs） |
|---|---|---|---|---|
| `canal_b`（作り直し） | 2,248（前 1,664） | 2,600 | hakata | 28.572 × 59.726 × 14.011（前と同じ） |
| `Night_canal_b` | 126 | 260 | なし | |
| `Night_station_b` | 334 | 360 | なし | 65.994 × 30.884 × 14.78（`station_b` の中） |
| `t13y_market` | 1,132 | 1,500 | hakata | 22.6 × 8.5 × 6.22 |
| `Night_t13y_market` | 120 | 120 | なし | |
| `t13n_walk` | 660 | 700 | hakata | 6.1 × 104.0 × 5.95 |
| `Night_t13n_walk` | 48 | 60 | なし | |
| **合計** | **4,668**（入れかえる前の `canal_b` 1,664 を引くと **正味 +3,004**） | このスレッドの分 約 4,000 | | |

- 閉じた形の検査: 夜の板以外は、開いた辺 0・向きのちがう辺 0・裏返し 0（`town13_river_kit.json` の `open_edges` など）。夜の板は外向きの開いた板（7 章の決まりでよい物）。`Night_t13y_market` だけは閉じた形
- 画像: 新しい画像なし。hakata の組の置き場所は `town13_hakata_kit.py` の `CELLS`・`SUB`（そのファイルが `real_hakata_kit.py` とくらべて確かめている）。station の組の置き場所は `real_station_kit.py` の文字とくらべて確かめた
- FBX に PC や人の名前・`/root`・`/home`・`/tmp`・画像の場所は入っていない（文字をさがした）
- SHA-256: `upload_sha256.json`（FBX は書き出すたびに時刻で SHA が変わる。上げるときは、この PR の FBX を使う）

## 3. 当たり

- `canal_b`・`station_b`: 変えない（`Town13Colliders.json` のまま）。見た目の外わく・高さは前と同じ。足した手すり（高さ 1.1 m = 0.3 studs）・客席・屋上のガラスは見た目だけ
- 柳橋の市場（新しい・`Town13River.luau`）: 店の列 2 つ（x −31〜−9・高さ 3.6・z 55.15〜57.25 と 61.25〜63.35）と屋根の板（高さ 5.6〜5.9）の 3 つ。通り（はば 4）は歩ける。屋根の上にも乗れる。台・ひさし・柱・門は見た目だけ
- 中洲の道: 当たりなし（見た目だけ。屋台・柳・手すりの当たりは Town13Hakata のまま）
- メッシュがまだ無いとき: 市場は箱で見た目も作る（当たりはいつも同じ）。道は何も作らない

## 4. 絵（Blender の Cycles・24 回・画像は上げてある組のリポジトリの控え。子どもの目安の箱は高さ 5）

まわりの建物・柳・家は、場所だけの目安の箱。夜の絵の光る強さは、絵のための仮の数（ゲームでは WorldClockService が、ほかの建物の窓と同じ色の Neon にする）。

| 見え方 | 絵 |
|---|---|
| キャナル 上から（前・後） | ![](compare_canal_overview.jpg) |
| キャナル 運河の中（前・後） | ![](compare_canal_in.jpg) |
| キャナル 円い舞台と客席（前・後） | ![](compare_canal_sun.jpg) |
| 中洲の川から（前・後） | ![](compare_canal_nakasu_side.jpg) |
| 中洲の川ぞいの道 | ![](nakasu_walk.jpg) |
| 柳橋の市場 上から | ![](market_overview.jpg) |
| 柳橋の市場の通り（スマホの横長・目の高さ） | ![](market_alley_phone.jpg) |
| 博多駅（遠く） | ![](station_far.jpg) |
| 地区の遠景（スマホの横長） | ![](area_far_phone.jpg) |
| 夜の中洲 | ![](night_nakasu.jpg) |
| 夜の市場 | ![](night_market.jpg) |
| 夜の博多駅 | ![](night_station.jpg) |
| 夜の運河 | ![](night_canal_in.jpg) |

## 5. 数字のもと（2026-12-02 に読んだ。文章だけ・写真は使わない）

- キャナルシティ博多: 中央に約 180 m の運河・噴水のショー・ホテル 2 つ・映画館・劇場（福岡市の観光サイト crossroadfukuoka.jp/spot/12311）。敷地 約 34,500 m²・地上 13 階・運河をまねた池がまん中・1996 年 4 月 20 日開業（福岡市の再開発のページ）
- 柳橋連合市場: はば 1 m ほどの細い通りに魚の店がならぶ・明太子・野菜・和菓子・昆布・干物・漬物（crossroadfukuoka.jp/spot/12640）。那珂川にかかる柳橋のたもと・魚の店が多く、肉・乾物・八百屋・食堂も（tabi-mag.jp/fu0118）
- 中洲の屋台: 那珂川ぞいと清流公園に屋台がならぶ（ウォーカープラス 2017 年 6 月の記事）
- 博多駅: TOWN-018 段階 J の数（`real_station_kit.py` の先頭）をそのまま使う

自分で決めた数（設計値）: 1 章の表のとおり。市場の通りのはばは、実物（1 m ほど）より広い 4 studs（約 15 m）にした（ゲームで歩けるように）。市場の長さ 22 studs（約 80 m）・店の数（両側 8 けんずつ）・屋根の高さも設計値。

**権利のための決まり**: 会社・施設・店の名前、ロゴ、看板の字、写真は使っていない。キャナルシティは設計した人がいる建物なので、前の版と同じ「曲がった段の建物・運河・円い舞台」という一般の特ちょうまでにした。一般に公開する前に見直す。

## 6. 確かめたこと（PASS / FAIL / NOT RUN）

| 項目 | 結果 |
|---|---|
| 台本が最後まで動き、三角形の上限と閉じた形の assert を通る | PASS |
| 柳橋の市場の場所が、ほかのスレッドの予約・`Town13Town.json`・車の道すじ・くり返し部品・ほかの JSON の点と重ならない（計算） | PASS |
| `scripts/check-luau-brackets.py`・`check-kids-kanji.py`・`gen-town13-*.py --check`（town・smash・props・yamakasa・traffic） | PASS |
| Luau をまねの Instance で動かす | NOT RUN |
| `rojo build` | NOT RUN（クラウドに Rojo なし。CI で動く） |
| Studio での見た目・当たりとのずれ・重さ・夜・スマホ表示（Galaxy A06・iPhone 16） | NOT RUN（TOWN-019 の PC のスレッド） |

## 7. TOWN-019（PC のスレッド）へのお願い

1. アップロード（5 個）: `assets/meshes/real_block/canal_b.fbx`（入れかえ）・`Night_canal_b.fbx`・`Night_station_b.fbx`・`assets/meshes/town13/t13y_market.fbx`（`t13y_market` と `Night_t13y_market` の 2 つの部品）・`t13n_walk.fbx`（`t13n_walk` と `Night_t13n_walk`）。画像は上げてある hakata の組（夜の部品は画像なし・`plain = true`）
2. `assets/studio/build_town13.luau` に行を足す・直す（min / max は `town13_river_kit.json`）: `canal_b`（model だけ入れかえ・min/max は同じ）・`Night_canal_b`・`Night_station_b`・`t13y_market`・`Night_t13y_market`・`t13n_walk`・`Night_t13n_walk`
3. `src/server/Town13.luau`: `Town13.AREAS` に `"Town13River"` を足す。ランドマークの所で `if shown then putNight(library, l.kit, l.id, base, visual) end` を足す（`Night_canal_b`・`Night_station_b` のため。部品の無いランドマークは今と同じ）
4. 重さ: このスレッドの分は正味 +3,004（約 4,000 まで）。Studio で測った数を progress.md へ
