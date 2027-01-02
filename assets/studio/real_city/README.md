# 地図どおりの福岡（TOWN-REALMAP-001）の組み立て

コードは `src/server/RealCity.luau` が読みます。街の形は place の `Workspace.Fukuoka` と `ServerStorage.RealCity` に入っていて、Git にはありません。無い place では今までの街が出ます。

地図のデータから作った数字（扉と名所の場所・車と電車の道すじ・線路の中心・運河の水の形）も、コードや公開する版に入れません。この PC の作業フォルダの `DATA`（配る時は `serve/data/`）に JSON で置き、組み立ての時に place へ入れます。`REALMAP.ENABLED = false` の版には、place にこの街を入れないかぎり、どれも入りません。

## もとのデータ（Git に入れない）

### つないだ街の検証用の写し（EXPAND-AREAS-003）

`Later` 分割済みの同じ回の `city.rbxm`、`kit.rbxm`（`Areas.ohashi` と `Areas.arae` を含む）、`mats.rbxm` がそろっていれば、ローカルでプレースを作れる。
リポジトリ直下に `build` を作り、`build/centres.json` に RealLinkMap.GEO の全6キーを用意する。
各値は `lat`（緯度）、`lon`（経度）、`elevation`（標高 m）の数値を持つオブジェクト。
大橋・荒江は店舗住所を国土地理院の住所検索で照合し、各地点の標高は[国土地理院の標高タイル](https://maps.gsi.go.jp/development/elevation.html)から取る。座標・標高・パック・出力は Git に入れない。

### 地形と建物の組み立て

`link_ground.py` は NumPy と Pillow を使う。[国土地理院の標高タイル](https://maps.gsi.go.jp/development/ichiran.html) の DEM5A（ズーム 15）、欠測時の DEM10B（ズーム 14）を PNG のまま `build/tiles/X_Y.png` に置く。不足時は必要な URL を表示する。

同じパックの `store_area_ohashi.fbx` と `store_area_arae.fbx` を用意する。Blender 5.3.1、Rojo 7.7.1、Lune 0.11.2 で確認。出力先のプレースは毎回新しい名前にする。

```sh
python scripts/plateau/real_city/link_ground.py build/centres.json build/tiles build/ground
python scripts/plateau/real_city/link_town.py build/centres.json build/vector build/ground
blender --background --factory-startup --python-exit-code 1 --python assets/blender/link_ring_boxes.py -- path/to/pack build/ground
rojo build -o build/code.rbxl
lune run scripts/plateau/real_city/preview.luau path/to/pack build/code.rbxl build/centres.json build/relief.rbxl build/ground
```

1 地区 500 m 四方、10 m 間隔の OBJ（前方 −Z、上 Y、単位 m、地区中心の基準標高が原点）を軽量化し、地形の頂点と遠景の当たりを `ServerStorage.RealCity` の `LinkSurface_*` 属性に入れる。欠測がある場合は組み立てを停止する。最後の引数を省略すると従来の平地版になる。コードの同期だけでは属性は入らない。

- 大橋・荒江では既存の車道・歩道・白線の4分割に合わせて、全頂点から4方向の勾配を近似する。遠景の建物は簡略な箱で、外周道路を横切る部分を除く。追加の当たりだけは半径120 m で読み込み、160 m でしまう。
- ほかの4地区では広場を水平に造成し、格子の各軸の勾配を18%以内に抑える。建物、入口、道と地面で同じ頂点表を参照する。各三角面を歩行用の板とくさびで再現する。
- 4 地区の実際の道と建物は `link_town.py` が[国土地理院最適化ベクトルタイル](https://github.com/gsi-cyberjapan/optimal_bvmap)（ズーム 16、PBF のまま `build/vector/X_Y.pbf`）から `<地区>_town.json` に作る。足りないタイルは URL をまとめて表示して止まる。`preview.luau` が `LinkTown_*` 属性に入れ、`RealLinkTown.luau` が地形の上に並べる。JSON が無い地区は、今までのコードの仮の町になる。
  - 建物は外接の箱で、高さは種別と広さからの目安。高速道路・トンネル・壁の無い屋根は置かない。1 地区 700 軒まで（`--limit`）を、道に近い順に残す。
  - 広場・着く所・一周の道・4 つの出口への道には建物を置かない（`Town13Expanded.REAL_KEEP` と `RealConnected`）。
  - 歩道・路側線・窓・戸は、近づいた時だけ端末の中で作る（`RealLinkDetails`）。
  - 道具だけの確かめは `python scripts/test-link-town.py`（作り物のタイル。地図のデータは使わない）。
- Studio の写しで両ジムの Fallback が false になることを確認する。6地区へのワープ直後、坂の頂点、広場、橋、道路と地区の両端を徒歩で確かめる。外周を往復して当たりの出し入れ、複数人と実機のフレーム時間も確認する。

### 出典

- 西鉄・JR・新幹線・都市高速の線（REAL-RAIL-HWY-001）: 国土交通省 国土数値情報 鉄道データ N02-24・高速道路時系列データ N06-24（CC BY 4.0）を加工。線は `src/shared/RealLinesData.luau`。高架は place に保存せず、始まる時に `RealLinesBuild` が置く。
- 国土交通省 3D都市モデル PLATEAU 福岡市 令和6年度（建物・道路）
- 国土地理院 標高タイル
- 国土地理院最適化ベクトルタイル（4 地区の道と建物。置いた place では「遊び方」の出典の 2 行目が変わる）

どれも公式の配布場所から取ります。遊ぶ人への説明文に「…を加工して作成」と書きます。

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

### 大橋・荒江のジムを中心に半径1kmを組み立てる

国土交通省「3D都市モデル福岡市（2024年度）」の建物と道路を加工して作成。© Project PLATEAU / MLIT, CC BY 4.0。

1. [配布表](https://raw.githubusercontent.com/pixelx-jp/plateau-bridge/main/distribution/index.json) の福岡市 40130・2024 年版を取得し、SHA256 を照合する。Python に zstandard、duckdb、Shapely 2、numpy を用意する。
2. 店舗と標高表を用意したあとに次を実行する。道路の取得元は [PLATEAU 交通モデル](https://api.plateauview.mlit.go.jp/datacatalog/mvt/40130-tran-lod1-2024/tilejson.json)。取得済みのタイルだけを使うときは --download を外す。

```powershell
python scripts/plateau/extract_bundle.py build/plateau-40130.tar.zst build
python scripts/plateau/real_city/store_district.py build/centres.json build/buildings.parquet build/roads build/ground --download
```

3. 上の preview.luau の第5引数を build/ground にする。写しの ServerStorage 直下に Plateau_ohashi と Plateau_arae がそろうことを確認。両フォルダは RealCity と一緒に扱う。片方の表しかない場合は組み立てを停止する。両方を省くと従来の配置に戻る。地図から作成した表・タイル・place は Git 対象外。
4. 中央の店舗パックを優先。周辺の建物は実測高と外形から直方体に近似する。道路は地面に沿わせ、北端は街との接続用に標高を調整する。半径1kmの円の外側の四隅は歩行用の余白。
5. Studio で街の南端に沿って各地区の出入口を確認する。乾いた地面と高低差の条件を満たす最大3か所ずつを開く。両側から歩けるか、ワープ直後の衝突、再訪時の再生成を確認する。

### 6地区の隣接配置（EXPAND-AREAS-004）

2027-01-02 オーナーの指定で、6地区間の緯度経度をゲーム上の位置には使わない。緯度経度は地図の抽出元の指定だけに使用。天神・博多の街の南側に西から糸島、荒江、大橋、春日、那珂川、糟屋を並べ、各区画の北端と街、左右の隣接境界の隙間を160 studs（44.8m）に揃える。入口の幅は市街の干渉・段差に合わせ、地区間は通常120 studs幅。外周の地形高さを揃え、既存店舗、内部の地物、1km圏のデータ、ワープIDは保持する。拡張パック不在・店舗パック不在の場合も配置はコンパクト。以前の遠景パックが別地区へはみ出す場合は重ねない。

確認用 place は手元で既存の正しい地図パックへ最新版コードを組み込む。ローカルの歩行プローブ付きコピーを公開しない。新しい地図素材のアップロードは不要。人間による実機・Play受入とゲーム公開の判定は従来どおり。
