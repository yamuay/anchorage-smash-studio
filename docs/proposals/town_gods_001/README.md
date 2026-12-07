# TOWN-GODS-001 街を歩く神さま（2026-12-07）

## 何をしたか

- オーナーの別のゲーム「アンカレッジの神々のキック」の神さま 3 体（ガルーダ・クリシュナ・スサノオ）が、1/13 の街の 3 つの地区を歩く。
  - クリシュナ … 天神（d_tenjin）・強さ easy
  - ガルーダ … 博多（d_hakata）・強さ normal
  - スサノオ … 西・百道（d_west）・強さ hard
- 街のモンコンを着けた子が技を当てると、神さまが「勝負だ！」と言って、その子だけを相手に戦う。
  - 打つのは街のスパーと同じ SparCoach（黄色いふちと「！」の合図・すき・同じ技 2 回でガード）。1 発のダメージ・ふっとび・届く距離・発生・間かく（§8-SMASH）は変えない。
  - 勝負の組は街のスパーと同じ `SmashCombatService.setTownPair`（2 人だけが当たる・ほかの子の技は当たらない）。
  - 3 回 強くふっとばした方の勝ち（強さの決まりは街の戦いと同じ）。75 秒で回数を比べる。負けてもモンコンは外れない。何も保存しない。
  - おしまい（結果なし「またね」）: 子がモンコンを外した・街を出た・たおれた・60 studs より遠くに 3 秒（ふっとんでいる最中は数えない）・屋根の上などで 4 秒とどかない・水やラリーのコート。
  - 木やさくで近づけないときは、白いけむりで子の前へ出直す（手をふって少し待つ）。
  - 勝負のあと、神さまはおじぎ（ワイ）をして 4 秒休み、また歩きだす。同じ子と同じ神さまは 12 秒あけてから。
- 子ども向けの配慮: 神さまは「修行中の神さま」として、たおれる・消える・こわれる見せ方をしない（ふっとぶだけ）。言葉は「勝負」「まいった！ つよいね！」「まだまだ！ またおいで」など。武器を使う動きはない（スサノオの腰の刀は飾りのまま）。カーリーなど、こわい見た目になりやすい神さまは入れていない。
- 新しい通信（RemoteEvent）はない。だれと勝負するか・勝ち負けはサーバーが決める。

## 体（Blender → Roblox）

元: `C:\Users\aston\cursor\anchorage-the-world-cluster\Assets\Characters\`（Unity のリポジトリ・変えない）の
`Garuda Northern Soul Floor Combo.fbx`・`Krishna Breakdance Ending 2.fbx`・`Susanoo FBX.fbx`。

`assets/meshes/gods/make_god_r15.py`（coach/make_coach_r15.py と同じ作り方。名前・三角形の数・高さを引数に、色の画像は BSDF の Base Color の 1 枚）:

```
blender -b --factory-startup --python make_god_r15.py -- 22 "<元の FBX>" C:/tmp/gods_export <名前> 6000 <高さ>
```

（ガルーダ 5.6・クリシュナ 5.0・スサノオ 5.8 studs。書き出し先は C:/tmp/gods_export。FBX にユーザー名が入っていないことを確認ずみ）

| 神さま | Model | Decal → 画像 |
| --- | --- | --- |
| ガルーダ | 96787864619491 | 74585111599759 → 124182282564152 |
| クリシュナ | 106572848979829 | 132279288354304 → 131253332862953 |
| スサノオ | 134603995720851 | 75216970648780 → 137179756724021 |

どれもオーナーのアカウント・審査 Approved（2026-12-07）。Model と画像はいっしょに入れかえる。関節の位置は各 json の joints を Roblox の向き（x→-x, z→y, y→z）に直して `TownGodsService.luau` の JOINTS に書いた。

## コード

- `src/server/TownGodsService.luau`（新）: 生まれる所・歩く・勝負・おしまい・見張り。
- `src/server/CoachLook.luau`: `CoachLook.createLook(look)` を足した（コーチのガネーシャと同じ作り方で、ほかの体も作る）。
- `src/server/CoachDummy.luau`: `create(position, parent, opts)` の opts（look・名前札）。
- `src/server/SmashCombatService.luau`: 歩いている神さまを、街のモンコンの子の当たる相手に足す（`setWanderer`・`setWandererHook`）。組の知らせ先（`setTownHooks`）を 1 つから一覧に（街のスパーと神さまの 2 つ）。
- `src/server/TownSparService.luau`: 神さまと勝負中はコーチをよばない。
- `src/server/SparCoach.luau`: `guardText`（ガードのお知らせを神さまの名前で）。
- `src/server/FukuokaTown.luau`: `toWorld`・`LAND_TOP`。
- `src/shared/Config.luau`: `Config.TOWN_GODS`（`ENABLED = false` で街に神さまは出ない）。

## 確かめたこと（2026-12-07・ゲームの Studio・Rojo 34872 でブランチのコードを同期・1 人 Play）

| 確認 | 結果 |
| --- | --- |
| `rojo build`・かっこの確認・小 5 までの漢字 | PASS |
| 3 体が地区の地面に出て、歩く（12 秒で 6〜25 studs 動く）・名前札と「たたくと勝負！」 | PASS |
| 技を当てると「勝負だ！」・お知らせ「スサノオが勝負をうけた！ 3回ふっとばしたら勝ち！」 | PASS |
| 神さまが打ってくる（子のゲージが上がる） | PASS |
| 子の勝ち（スサノオ・クリシュナ）「まいった！ つよいね！」「スサノオに勝った！」・モンコンは着けたまま・のこり 3 にもどる | PASS |
| 子の負け（ガルーダ）「まだまだ！ またおいで」「ガルーダの勝ち！ もう一度ちょう戦しよう」 | PASS |
| 勝負のあと、起き上がってまた歩きだす（最初はねたままになった → 直した） | PASS |
| 同じ技 2 回のガードのお知らせが「スサノオ：…」になる | PASS |
| 街のコーチをよんでいるあいだは、神さまに当たらない・街のコーチのスパー クリアは今までどおり | PASS |
| スマホ表示（iPhone 16 のエミュレーター・横）: 名前札・お知らせの帯・ボタン | PASS |
| 出力にこの機能のエラーなし（`rbxassetid://203785492` の警告は前からある place の中身） | PASS |
| 2〜4 人・スマホ実機・夜 | NOT RUN（人の確認待ち） |

注意: 街のコーチのスパー クリアの確認で、Studio の Play の自分の記録に「やさしい」のクリアが保存された可能性がある（Studio の DataStore が使える設定のとき）。

## 残り・気になる点

- 1 体 6,000 三角形 × 3。地区ごとに 1 体なので、同時に見えるのはふつう 1 体。重さの測り直しは NOT RUN。
- 神さまは道を探さずまっすぐ歩き、ぶつかったら別の所へ向かう（建物の中には入らない）。
- 公開の環境で `InsertService:LoadAsset` が通るか: NOT RUN（作成者＝体験のオーナー。通らなければ R15 のマネキンで出る）。
