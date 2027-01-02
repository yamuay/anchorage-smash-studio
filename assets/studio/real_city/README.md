# 地図どおりの福岡（TOWN-REALMAP-001）の組み立て

コードは `src/server/RealCity.luau` が読みます。街の形は place の `Workspace.Fukuoka` と `ServerStorage.RealCity` に入っていて、Git にはありません。無い place では今までの街が出ます。

地図のデータから作った数字（扉と名所の場所・車と電車の道すじ・線路の中心・運河の水の形）も、コードや公開する版に入れません。この PC の作業フォルダの `DATA`（配る時は `serve/data/`）に JSON で置き、組み立ての時に place へ入れます。`REALMAP.ENABLED = false` の版には、place にこの街を入れないかぎり、どれも入りません。

## もとのデータ（Git に入れない）

### つないだ街の検証用の写し（EXPAND-AREAS-003）

`Later` 分割済みの同じ回の `city.rbxm`、`kit.rbxm`（`Areas.ohashi` と `Areas.arae` を含む）、`mats.rbxm` がそろっていれば、ローカルでプレースを作れる。
リポジトリ直下に `build` を作り、`build/centres.json` に RealLinkMap.GEO の全6キーを用意する。
各値は `lat`（緯度）、`lon`（経度）、`elevation`（標高 m）の数値を持つオブジェクト。
大橋・荒江は店舗住所を国土地理院の住所検索で照合し、各地点の標高は[国土地理院の標高タイル](https://maps.gsi.go.jp/development/elevation.html)から取る。座標・標高・パック・出力は Git に入れない。

```sh
rojo build -o build/code.rbxl
lune run scripts/plateau/real_city/preview.luau path/to/pack build/code.rbxl build/centres.json build/connected.rbxl
```

Rojo 7.7.1 / Lune 0.11.2 を使用。出力は毎回新しいファイル名にする。各地区は中心の標高に合わせた水平面で、接続路は両端の高さを補間する。
Studio で写しを開き、両ジムの Fallback が false、裏側の遠景の下に地面があること、全ての出口を徒歩で通れることを確認する。

### 地形の試作

`link_ground.py` は NumPy と Pillow を使う。[国土地理院の標高タイル](https://maps.gsi.go.jp/development/ichiran.html) の DEM5A（ズーム 15）、欠測時の DEM10B（ズーム 14）を PNG のまま `build/tiles/X_Y.png` に置く。不足時は必要な URL を表示する。

```sh
python scripts/plateau/real_city/link_ground.py build/centres.json build/tiles build/ground
```

出力は 1 地区 500 m 四方、10 m 間隔、最大 5,000 三角形の OBJ。Blender の読み込みは前方 −Z、上 Y、単位 m。地区中心の基準標高が原点。地形に道路と建物の高さを合わせるための作業用で、上の検証用プレースにはまだ入らない。

### 出典

- 国土交通省 3D都市モデル PLATEAU 福岡市 令和6年度（建物・道路）
- 国土地理院 標高タイル

どちらも公式の配布場所から取ります。遊ぶ人への説明文に「…を加工して作成」と書きます。

## 部品を作る（`scripts/plateau/real_city/`）

作業フォルダの中で動かした道具の写しです。もとのデータと途中のファイルが無いと、ここだけでは動きません。`REPO` にリポジトリの場所、`DATA` に上の JSON を置く場所を入れます。

- 読み取り: `parse.py`・`dem.py`・`crop.py`・`plan.py`
- 建物と区画: `geo2.py`・`outline.py`・`cells.py`・`bldmesh.py`・`tex.py`・`pack.py`・`packkit2.py`
- 遠くの形: `far2.py`・`far3.py`
- 地面・木・線路・道すじ: `ground.py`・`look*.py`・`trees.py`・`rl*.py`・`tr*.py`・`canalwater.py`
- 名所の表: `lm3.py`（`DATA/landmarks.json`。`landmarks.luau` が読む）

`DATA` の中: `places.json`（扉と名所の一覧）・`traffic.json`・`landmarks.json`・`lm4.json`・`rail_line.json`・`canalwater.json`。

## place に組む（Studio の編集画面・自分の写し）

もう組んだ place に、扉・名所・道すじの表だけを入れ直す時は `data.luau`。はじめから組む時は `pre.luau` → `landmarks.luau` → `asm.luau` → `look.luau` → `rail.luau` → `water.luau`。コードをそろえるのは `code.luau`（`mk.py` と `srv.py` が、この PC の中だけで配ります）。

## 4 つのジムを入れる（STORE-GYMS-001）

組み終わった写しに `stores.luau` を 1 回流します。長浜のビル（キテラタウン福岡長浜）と博多のビルを置き、ジムがキテラの屋上に来るように街をまるごと動かし、大橋・荒江のまわりの町を `ServerStorage.RealCity.Areas` に作ります。何度流しても同じです。

表は `scripts/plateau/real_city/stores.py` が作る `stores.json`（`serve/data/`）です。ビルの形の台本・町の形・場所の数字・入れかえる建物の番号は、地図のデータから作ったので Git に入れません。

街が動くので、本番に入れる時は `pack.luau` で街一式の 3 つのファイルを作り直して上げ直します。

## 本番に入れる

`pack.luau`（写しの街一式を 3 つのファイルにまとめる）→ 上げる → `place.luau`（1 回で入れる）。ふだんの公開に混ざっていないかは `clean.luau` で見る。順番と決まりは [docs/REALMAP_RELEASE.md](../../../docs/REALMAP_RELEASE.md)。

## 上げた部品

| 部品 | 番号 |
|---|---|
| 色つきの地面 | 122264470272218 |
| 線路 | 120861701141784 |
| 遠くの形 / 画像 | 72373300946307 / 119891115529137 |
| 木 / 画像 | 118518789988610 / 88585026435698 |
| 区画 | 128752399839961・101227535656558・73772144483030・87434595901871・103481942466148・132860379991140・92199322712882・92697697751069 |
| 4 つのジムの画像（色・でこぼこ・ざらつき・金属） | 130825852795930・116627248711896・78767706800061・72731972828558 |
| キテラ / 博多 / 大橋 / 荒江のビル | 132407429644378 / 137512098243037 / 73172374643468 / 74101204937284 |
| 大橋 / 荒江のまわりの町 | 128882897305466 / 73004164030613 |

名所の番号は `assets/meshes/hero_modern/hero_modern_assets.json` です。
