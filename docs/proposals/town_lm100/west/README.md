# TOWN-LM100 west 組 — 組みこむスレッドへの申し送り

作る: `python3 assets/blender/lm100_west_kit.py -- assets/meshes/lm100 preview`（pip の bpy 5.3.0、25 か所で 約 4 分。preview なしなら数十秒）。
1 か所だけ作り直す: `... -- assets/meshes/lm100 preview only=atago,genko`（json は残りを引きつぐ）。

## できた物

- `assets/meshes/lm100/lm_<id>.fbx`（大きい所は `_a`・`_b`・`_c`）: 1 つの FBX = 1 つの MeshPart。名前も同じ。
- `assets/meshes/lm100/lm100_west_kit.json`: 1 か所ごとの三角形・大きさ・SHA-256・閉じた形の検査・画像の組（set）。
- `assets/meshes/lm100/lm100_west_colliders.json`: 当たり（`Town13Colliders.json` と同じ形。`Town13.luau` の `addColliders` にそのまま渡せる）。1 か所 10 個まで。
- `docs/proposals/town_lm100/preview/lm_<id>.jpg`: 見本の絵（25 枚を 1 枚にした `west/contact_sheet_west.jpg` もある）。

## 約束

- 基準点 = 底のまん中（原点）。正面 = −Y（`Town13.luau` の向きで、turn 0 なら正面が −z）。高さ 0 = その場所の地面。
- 海に入る物（島・浜・港・桟橋）は高さ 0 = 海の面。海の底は −2 まで（海の面より下はかくれる前提）。
  - 島: lm_nokonoshima・lm_genkaijima。海べ: lm_marizon・lm_odo・lm_ikinomatsubara・lm_nagatare・lm_imazu・lm_umizuri・lm_outlet（+Y が海）・lm_meinohama（高さ 0 = 岸壁、+Y が海）。
- 画像の組（MeshPart ごとに 1 つの SurfaceAppearance）:
  - `dazaifu`（town13_dazaifu の 4 枚・上げ済み）: 山・島・公園・神社・遺跡・浜
  - `station`（station の 4 枚・上げ済み）: 総合図書館・西新・わたし場・アウトレット・海づり公園・大学
  - `hakata`（hakata の 4 枚・上げ済み）: 海の上の白い館・池や川や湖の水（`_b`）
  - `plain`（画像なし・MeshPart.Color）: lm_hanahata_b (236,120,170)・lm_hibaru_c (250,190,205)・lm_momiji_b (214,72,40)・lm_nokonoshima_b (240,150,190)。
    さくら・もみじは、今の `Season_Sakura_*`・`Season_Maple_*` と同じしくみで季節の色にしてもよい。
- 置き場所（`scripts/gen-town13-lm100.py` の `SEA_SPLIT`）: 海づり公園・海の上の白い館は、岸（−Y のはし）だけ陸に置き、橋から先は海の上。
  わたし場は待合所と広場が陸、桟橋と船が海の上（Blender の y がしきいの値より +Y を海の上としてさがす。2026-12-10 決定）。
- 新しい画像はない。FBX に画像の場所・PC の場所は入っていない。
- `assets/manifest.json` には、アップロードしたときに入れる（ほかの組の PR とぶつからないよう、この PR では足していない）。

## 当たりの考え方

- 建物: 屋根まで箱。屋根に乗れる。
- 山・島（油山・背振山・能古島・玄界島・愛宕・小戸・長垂）: 高さの段ごとの円柱（ケーキの段）。見た目の山はだとは 1 段ぶんずれる所がある。
  宝満山（TOWN-030）のように、くさびで山はだに合わせた当たりにするなら、`lm100_west_kit.py` の `terrain_grid` の格子をそのまま使える（10 個の約束をこえるので、するなら組みこみのスレッドで決める）。
- 木・柵・柱のあと・リヤカー・鳥・牛は当たりなし（見た目だけ）。

## 三角形

合計 約 6.3 万（25 か所）。いちばん多いのは 油山・背振山・玄界島・生の松原（各 3,600〜3,900）。くわしくは `lm100_west_kit.json`。
遠い山（油山・背振山・曲渕ダム）は、StreamingEnabled で遠くのときに読みこまない／遠景にする想定（PLAN 5 章）。
