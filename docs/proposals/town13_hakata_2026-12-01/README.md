# TOWN-021 新しい街の博多の町・走る舁き山・季節の行事（2026-12-01）

計画: [TOWN_REPLACE_2026-12-01.md](../TOWN_REPLACE_2026-12-01.md)（4 章の分担・5 章の「同じクオリティ」の目安）。
区画: `Town13Layout.LOTS` の **hakataOld**（x -150〜-52・z 4〜48）と **nakasu**（x -50〜-43.5・z 4〜108）。この外に部品を置かない。

## 1. 並び（上から見た図）

![上から見た図](plan_top.png)

図の見方: 右 = 西（+x・天神の側）、下 = 南（+z）。青い線 = 区画・水色 = 那珂川と z 26 の橋・赤い線 = 舁き山のコース・黒い点 = 清道旗・
青い点 = 勢い水の水係・だいだいのわく = 行事の飾りの広さ（同じ場所の行事は日がちがう）。

| 場所 | 中身 |
|---|---|
| 中洲（川ぞい） | 屋台 10 台（客は東の通り側・夜にちょうちん）・柳 7 本・川のふちの手すり。z 26 の橋の着く所と、z 62〜78（中洲の行事）はあける |
| 商店街のアーケード | z 23〜29・x -84〜-58.4。すけた屋根（高さ 6）・柱 10 本・北と南の店 8 けん（看板は一般の言葉）。橋から東へまっすぐ続く（本物の川端の商店街と同じ考え） |
| お祭りの神社 | x -128〜-90・z 9〜44。朱の玉垣（0.9・ジャンプでこえられる）・西の大きな鳥居（商店街の出口）・北の門・拝殿と本殿（正面は西）・灯ろう 4・大きな木・清道旗 |
| 飾り山・舁き山の置物 | 神社の中（一年中・今の街と同じ）。本物の神社も飾り山を一年中出している |
| 町家（こわせる） | 神社の東 x -149〜-131.5。2 列 × 4 けん |
| 行事の広場 | A = 商店街の北・B = 商店街の南・P = 神社の中（北東）・N = 中洲の屋台の切れ目 |

## 2. 走る舁き山のコース

1 周 140.3 studs・43.5 秒・山 2 つ（今の街は 167 studs・49 秒）。行列の形・役の人・法被・かけ声・勢い水・人の前で止まる動きは、
クライアントの `TownYamakasa.luau` を**そのまま**使う（道すじの JSON だけ切りかえる）。

中洲の側の通りを南へ → 商店街の中を東へ → 鳥居をくぐって神社に入り、清道旗のまわりを回る（櫛田入りふう・ゆっくり）→ 北の門から出る → 北の通りを西へ。
車の道は区画の外なので、コースは車の道に入らない。

## 3. 季節の行事の場所（`src/shared/Town13Events.luau`）

| 場所 | 行事（日がかさならない） |
|---|---|
| A 商店街の北 | 玉せせり・どんたく・ほうじょうや・おくんち・すもうの九州場所 |
| B 商店街の南 | 十日えびす・クリスマス |
| P 神社の中 | せつぶん・さくらまつり・お月見・とうみょう |
| N 中洲の川ぞい | なかすの まつり（ちょうちんの列を川ぞいに z 方向へ）・夏の花火の看板 |
| 神社の中 | やまかさ の かざり山（一年中） |
| 今の街と同じ | お正月（ようこその門・広場）・夏の花火の光（海の上の空） |

同じ日に出る物（最大 3 つ）は重ならないことを台本が確かめる。

## 4. 見た目の部品（FBX・`assets/meshes/town13/`）

画像は**新しく作らない**。上げてある `hakata` の組（運河のまち・五重の塔の画像）を使う（置き場所は `real_hakata_kit.py` の文字とくらべて確かめる）。
FBX は画像なしの素材で書き出した（画像の場所・PC の名前は入っていない）。どれも **正面 = -Y・基準点 = 足もとのまん中**。

| FBX | 三角形 | 大きさ（studs・x × おく × 高さ） | 置く所（街の座標）と turn | おおう部品（当たりは Luau） |
|---|---|---|---|---|
| t13h_shrine | 444 | 13.0 × 17.2 × 8.6 | (-117.5, 26)・90（正面 = 西） | Shrine_Haiden・Shrine_Honden |
| t13h_torii_big | 276 | 13.5 × 0.8 × 7.8 | (-89, 26)・90 | Shrine_Torii |
| t13h_torii_gate | 276 | 8.7 × 0.8 × 7.1 | (-97, 9.2)・0 | Shrine_NorthGate |
| t13h_arcade | 608 | 29.6 × 15.0 × 7.1 | (-71.2, 26)・0 | Arcade と店 8 けん |
| t13h_machiya_a（+ Night_） | 88 + 12 | 8.8 × 9.2 × 5.6 | 町家 hk01・03・05・07 の中心・90 | 町家の体 |
| t13h_machiya_b（+ Night_） | 88 + 12 | 8.8 × 9.2 × 6.4 | 町家 hk02・04・06・08 の中心・90 | 町家の体 |

- turn: 0 = 正面が街の北（-z）。Roblox の `CFrame.Angles(0, rad(turn), 0)`。90 = 正面が西（+x）
- SHA-256: [upload_sha256.json](upload_sha256.json)（FBX は書き出すたびに時刻が入るので、同じ台本でも SHA は変わる）。三角形・外わく: [town13_hakata_kit.json](town13_hakata_kit.json)
- 閉じた形か: 全部 open 0・mixed 0
- 街に置いたときの三角形の合計: **2,404**（神社 444・鳥居 2 つ 552・アーケード 608・町家 8 けん 800）。新しい街の三角形が仮の上限をこえたので、アーケードの骨と町家の格子を減らした（前は 3,664）
- 置き場所: `ReplicatedStorage.Assets.Town13` か `Assets.Town13Hakata` に、FBX の名前で（MeshPart か Model）。無ければ、Luau の箱と円柱で見た目も作る
- 屋台と柳は、上げてあるくり返し部品（`Assets.TownProps` の yatai_a・yatai_b・willow）を使い回す（新しいアップロードなし）

| 神社 | 商店街 | 町家 |
|---|---|---|
| ![神社](t13h_shrine.jpg) | ![商店街](t13h_arcade.jpg) | ![町家](t13h_machiya.jpg) |

![全体](t13h_overview.jpg)

## 5. こわせる建物の一覧（TOWN-023 がまとめる）

見た目 = 街の直下の `Visual/Breakables/Brk_<id>`（Model）の中の部品 `Brk_<id>` と夜の窓 `Night_Brk_<id>`（どちらも属性 `TownId`）。
当たり = 区画のフォルダの `Town13_<id>`（属性 `TownId`）。機械で読める一覧は `town13_hakata_kit.json` と `Town13YamakasaLayout.json` の `breakables`（`{id, label, x0, x1, z0, z1, y0, y1}`・TOWN-020 の kit.json と同じ形）。
神社・鳥居・アーケードの店・屋台・舁き山はこわれない（店の当たりには属性 `Arcade = true`）。

| id | label | 四角 x0, x1, z0, z1 | 高さ |
|---|---|---|---|
| hk01 | 町家 | -149, -141, 5, 13 | 5.6 |
| hk02 | 町家 | -149, -141, 15, 23 | 6.4 |
| hk03 | 町家 | -149, -141, 29, 37 | 5.6 |
| hk04 | 町家 | -149, -141, 39, 47 | 6.4 |
| hk05 | 町家 | -139.5, -131.5, 5, 13 | 5.6 |
| hk06 | 町家 | -139.5, -131.5, 15, 23 | 6.4 |
| hk07 | 町家 | -139.5, -131.5, 29, 37 | 5.6 |
| hk08 | 町家 | -139.5, -131.5, 39, 47 | 6.4 |

同じ一覧は `Town13YamakasaLayout.json` の `breakables` にもある。

## 6. ほかの ID へのお願い

- **TOWN-019**: `.github/workflows/ci.yml` に `python scripts/gen-town13-yamakasa.py --check` を足す。FBX 6 つのアップロードと `Assets.Town13` への組みこみ。
  屋台のちょうちんの光の場所（`Config.WORLD_CLOCK.LANTERNS.points` に足す案）は `Town13Hakata.LANTERN_POINTS`（4 つ）
- **TOWN-023**: 見た目は TOWN-020 の #178 と同じ形で、街の直下の `Visual` に置く（メッシュ・屋台のちょうちん `Night_*`（属性 `NightLight = true`・`NightColor`）・柳の葉 `Season_Willow_*` = `Visual/Town13Hakata`、町家 = `Visual/Breakables/Brk_<id>`）。WorldClockService は直さなくてよい。夏の花火の `NightOnly` は今と同じ `Events` の中
- **TOWN-022**: 区画 hakataOld と nakasu には車の道を通さない（舁き山が走る）。z 26 の橋から東は、歩く人の商店街

## 7. 確かめたこと

| 項目 | 結果 |
|---|---|
| `python scripts/gen-town13-yamakasa.py --check`（区画の中・ほかの区画・水・Town13Town の建物・橋の着く所・行列・先走り・清道旗・勢い水・2 つの山の間・同じ日の行事・行事の看板） | PASS |
| 今の街の台本 `gen-town-yamakasa.py --check`・`gen-town13-town.py --check`（今の街は変えていない） | PASS |
| `rojo build`（Rojo 7.7.1） | PASS |
| `scripts/check-luau-brackets.py`・`scripts/check-kids-kanji.py` | PASS |
| Blender（pip の bpy 5.3.0）で FBX 6 つ・閉じた形・絵 4 枚 | PASS |
| luau-analyze（型の検査） | NOT RUN（クラウドに無い） |
| Studio の Play・スマホ表示・`ENABLED = true` の見た目・`WORLD_CLOCK.FORCE` で行事を 1 つずつ | NOT RUN（クラウドのスレッドは Studio を使わない。TOWN-019 の組みこみのあと） |
